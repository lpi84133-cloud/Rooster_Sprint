import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_assets.dart';
import '../core/app_theme.dart';
import '../game/game_item.dart';

/// Phases of a single round.
///  * [preview]  – items are shown face-up so the player can memorize them.
///  * [choosing] – items are face-down; the player must recall the safe one.
///  * [revealed] – the choice is shown and its effect applied.
enum RoundPhase { preview, choosing, revealed }

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  static const int startingLives = 3;
  static const int maxLives = 5;

  final Random _rng = Random();

  late int _lives;
  late int _score;
  late int _round;
  late String _background;
  late List<GameItem> _items;
  late int _previewMs;

  int? _chosenIndex;
  RoundPhase _phase = RoundPhase.preview;
  bool _gameOver = false;
  String _message = '';
  Timer? _previewTimer;
  Timer? _nextRoundTimer;

  @override
  void initState() {
    super.initState();
    _resetGame();
  }

  void _resetGame() {
    _previewTimer?.cancel();
    _nextRoundTimer?.cancel();
    _lives = startingLives;
    _score = 0;
    _round = 1;
    _gameOver = false;
    _startRound();
  }

  /// The memorization window shrinks as rounds progress, so success depends on
  /// attention and memory rather than pure luck.
  int _previewMsForRound(int round) {
    return (2200 - (round - 1) * 130).clamp(900, 2200);
  }

  void _startRound() {
    _previewTimer?.cancel();
    _nextRoundTimer?.cancel();
    _chosenIndex = null;
    _phase = RoundPhase.preview;
    _previewMs = _previewMsForRound(_round);
    _background =
        AppAssets.backgrounds[(_round - 1) % AppAssets.backgrounds.length];
    _items = _buildRoundItems();
    _message = 'Round $_round · Memorize the items!';
    if (mounted) setState(() {});

    _previewTimer = Timer(Duration(milliseconds: _previewMs), () {
      if (!mounted) return;
      setState(() {
        _phase = RoundPhase.choosing;
        _message = 'Which one is safe? Trust your memory!';
      });
    });
  }

  /// Three distinct items, always including at least one safe item so a round
  /// is never a guaranteed loss.
  List<GameItem> _buildRoundItems() {
    final chosen = <GameItem>[];
    final safe = ItemCatalog.good[_rng.nextInt(ItemCatalog.good.length)];
    chosen.add(safe);

    final pool = List<GameItem>.from(ItemCatalog.all)
      ..removeWhere((e) => e.id == safe.id);
    pool.shuffle(_rng);
    chosen.addAll(pool.take(2));
    chosen.shuffle(_rng);
    return chosen;
  }

  void _choose(int index) {
    if (_phase != RoundPhase.choosing || _gameOver) return;
    final item = _items[index];
    setState(() {
      _chosenIndex = index;
      _phase = RoundPhase.revealed;
      _score += item.scoreDelta;
      _lives = (_lives + item.lifeDelta).clamp(0, maxLives);
      _message = item.resultMessage;
    });

    _nextRoundTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      if (_lives <= 0) {
        _endGame();
      } else {
        setState(() => _round++);
        _startRound();
      }
    });
  }

  Future<void> _endGame() async {
    setState(() => _gameOver = true);
    final prefs = await SharedPreferences.getInstance();
    final best = prefs.getInt('best_score') ?? 0;
    if (_score > best) {
      await prefs.setInt('best_score', _score);
    }
  }

  @override
  void dispose() {
    _previewTimer?.cancel();
    _nextRoundTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 500),
            child: Image.asset(
              _background,
              key: ValueKey(_background),
              fit: BoxFit.cover,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black87, Colors.black26, Colors.black87],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHud(),
                const SizedBox(height: 6),
                _buildMessage(),
                const SizedBox(height: 8),
                _buildPreviewCountdown(),
                const Spacer(),
                _buildCards(),
                const Spacer(),
                _buildHero(),
                const SizedBox(height: 8),
              ],
            ),
          ),
          if (_gameOver)
            _GameOverOverlay(
              score: _score,
              round: _round,
              onPlayAgain: () => setState(_resetGame),
              onMenu: () => Navigator.of(context).pop(),
            ),
        ],
      ),
    );
  }

  Widget _buildHud() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          _HudChip(icon: Icons.stars_rounded, label: '$_score'),
          const Spacer(),
          _HudChip(icon: Icons.flag_rounded, label: 'Round $_round'),
          const Spacer(),
          _LivesRow(lives: _lives, maxLives: maxLives),
        ],
      ),
    );
  }

  Widget _buildMessage() {
    Color color = Colors.white;
    if (_phase == RoundPhase.revealed && _chosenIndex != null) {
      final item = _items[_chosenIndex!];
      color = item.outcome == ItemOutcome.bad
          ? const Color(0xFFFF6B6B)
          : AppColors.gold;
    } else if (_phase == RoundPhase.preview) {
      color = AppColors.gold;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Text(
          _message,
          key: ValueKey(_message),
          textAlign: TextAlign.center,
          style: AppText.body(17, color: color, weight: FontWeight.w800),
        ),
      ),
    );
  }

  /// A shrinking bar shown during the memorize phase.
  Widget _buildPreviewCountdown() {
    final show = _phase == RoundPhase.preview;
    return SizedBox(
      height: 8,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Center(
          child: show
              ? TweenAnimationBuilder<double>(
                  key: ValueKey('countdown_$_round'),
                  tween: Tween(begin: 1, end: 0),
                  duration: Duration(milliseconds: _previewMs),
                  builder: (context, value, _) {
                    return FractionallySizedBox(
                      widthFactor: 0.5,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 6,
                          backgroundColor: Colors.black38,
                          valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                        ),
                      ),
                    );
                  },
                )
              : const SizedBox.shrink(),
        ),
      ),
    );
  }

  Widget _buildCards() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: List.generate(_items.length, (i) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _ItemCard(
                item: _items[i],
                phase: _phase,
                isChosen: _chosenIndex == i,
                onTap: () => _choose(i),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildHero() {
    return Image.asset(
      AppAssets.hero,
      height: 120,
      fit: BoxFit.contain,
    );
  }
}

class _HudChip extends StatelessWidget {
  const _HudChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.gold, size: 18),
          const SizedBox(width: 6),
          Text(label, style: AppText.body(15, weight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _LivesRow extends StatelessWidget {
  const _LivesRow({required this.lives, required this.maxLives});
  final int lives;
  final int maxLives;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        maxLives,
        (i) => Icon(
          i < lives ? Icons.favorite : Icons.favorite_border,
          color: i < lives ? const Color(0xFFFF5A4D) : Colors.white38,
          size: 20,
        ),
      ),
    );
  }
}

/// A card that shows its item during the preview / reveal phases and a
/// face-down "mystery" back while the player is choosing.
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.phase,
    required this.isChosen,
    required this.onTap,
  });

  final GameItem item;
  final RoundPhase phase;
  final bool isChosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final showFront =
        phase == RoundPhase.preview || phase == RoundPhase.revealed;
    final bad = item.outcome == ItemOutcome.bad;

    Color accent = AppColors.gold;
    if (phase == RoundPhase.revealed) {
      accent = bad ? const Color(0xFFFF5A4D) : AppColors.gold;
    }

    final dim = phase == RoundPhase.revealed && !isChosen ? 0.5 : 1.0;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: dim,
        child: AspectRatio(
          aspectRatio: 0.72,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: showFront
                    ? [
                        Colors.black.withValues(alpha: 0.30),
                        Colors.black.withValues(alpha: 0.68),
                      ]
                    : [AppColors.crimson.withValues(alpha: 0.85), AppColors.night],
              ),
              border: Border.all(
                color: isChosen ? accent : accent.withValues(alpha: 0.6),
                width: isChosen ? 3.5 : 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: (isChosen ? accent : Colors.black)
                      .withValues(alpha: isChosen ? 0.7 : 0.5),
                  blurRadius: isChosen ? 16 : 8,
                ),
              ],
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: anim,
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: showFront
                  ? _CardFront(item: item, key: const ValueKey('front'))
                  : const _CardBack(key: ValueKey('back')),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.help_outline_rounded,
              size: 46, color: AppColors.gold.withValues(alpha: 0.95)),
          const SizedBox(height: 8),
          Text('?', style: AppText.title(30)),
        ],
      ),
    );
  }
}

class _CardFront extends StatelessWidget {
  const _CardFront({super.key, required this.item});
  final GameItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Image.asset(item.asset, fit: BoxFit.contain),
          ),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(
              item.name,
              style: AppText.body(13, weight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({
    required this.score,
    required this.round,
    required this.onPlayAgain,
    required this.onMenu,
  });

  final int score;
  final int round;
  final VoidCallback onPlayAgain;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.72),
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          decoration: BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.gold, width: 2),
            boxShadow: const [
              BoxShadow(color: Colors.black, blurRadius: 24),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('GAME OVER', style: AppText.title(30)),
              const SizedBox(height: 18),
              Text('Final Score', style: AppText.body(16, color: Colors.white70)),
              const SizedBox(height: 4),
              Text('$score', style: AppText.title(48)),
              const SizedBox(height: 8),
              Text('Reached round $round',
                  style: AppText.body(14, color: Colors.white70)),
              const SizedBox(height: 26),
              GoldButton(
                label: 'PLAY AGAIN',
                icon: Icons.replay_rounded,
                width: double.infinity,
                onTap: onPlayAgain,
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: onMenu,
                child: Text('BACK TO MENU',
                    style: AppText.body(15, color: AppColors.gold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
