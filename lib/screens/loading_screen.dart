import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../core/app_theme.dart';
import 'main_menu.dart';

/// First screen shown on launch.
///
/// Requirements handled here:
///  * Works in both portrait and landscape (uses the matching art).
///  * A horizontal progress bar that fills left -> right, starting empty and
///    only becoming completely full right before the app moves on.
///  * "Loading" text with animated dots ABOVE the bar and the percentage
///    number BELOW the bar, both perfectly in sync with the bar.
///  * Guaranteed to reach exactly 100% (never stalls at 97%) and finishes in
///    well under 10 seconds.
///  * On the horizontal art the bar is smaller and the whole block is centered.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  static const Duration _tick = Duration(milliseconds: 100);

  final Random _rng = Random();
  Timer? _timer;
  double _progress = 0; // 0..100
  int _ticks = 0;
  bool _navigated = false;
  bool _assetsPrecached = false;

  @override
  void initState() {
    super.initState();
    _startProgress();
    WidgetsBinding.instance.addPostFrameCallback((_) => _precacheAssets());
  }

  void _startProgress() {
    _timer = Timer.periodic(_tick, (timer) {
      if (!mounted) return;
      setState(() {
        _ticks++;
        if (_progress < 100) {
          _progress = (_progress + _stepFor(_progress)).clamp(0, 100).toDouble();
        }
      });
      if (_progress >= 100) {
        timer.cancel();
        _finish();
      }
    });
  }

  /// Variable, staged speed. It is always > 0 so the bar can never freeze
  /// (e.g. the classic "stuck at 97%" bug), yet it still looks like it loads
  /// in phases.
  double _stepFor(double p) {
    final double base;
    if (p < 25) {
      base = 2.4; // quick start
    } else if (p < 60) {
      base = 1.8; // steady middle
    } else if (p < 88) {
      base = 1.2; // slows down
    } else {
      base = 2.6; // final push to a full bar right before launch
    }
    return base + _rng.nextDouble() * 1.4;
  }

  Future<void> _precacheAssets() async {
    if (_assetsPrecached) return;
    _assetsPrecached = true;
    final assets = <String>[
      ...AppAssets.backgrounds,
      AppAssets.hero,
      AppAssets.logo,
      AppAssets.coin,
      AppAssets.gong,
      AppAssets.feather,
      AppAssets.crow,
      AppAssets.trap,
      AppAssets.guardian,
      AppAssets.column,
      AppAssets.verticalNotifications,
      AppAssets.horizontalNotifications,
    ];
    for (final path in assets) {
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {
        // Ignore: the game still loads the image lazily if precache fails.
      }
    }
  }

  Future<void> _finish() async {
    if (_navigated) return;
    _navigated = true;
    // Hold the full bar for a beat so the user sees 100% before we move on.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondary) => const MainMenu(),
        transitionsBuilder: (context, anim, secondary, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _dots {
    final count = (_ticks ~/ 4) % 4;
    return '.' * count;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      body: OrientationBuilder(
        builder: (context, orientation) {
          final isPortrait = orientation == Orientation.portrait;
          final size = MediaQuery.of(context).size;
          final image = isPortrait
              ? AppAssets.verticalLoading
              : AppAssets.horizontalLoading;

          final bar = _LoadingBlock(
            progress: _progress,
            dots: _dots,
            barWidth: isPortrait ? size.width * 0.74 : size.width * 0.6,
            compact: !isPortrait,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(image, fit: BoxFit.cover),
              // Subtle dark gradient at the bottom so text stays readable.
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.center,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Colors.black54],
                  ),
                ),
              ),
              // Portrait: sit in the lower third. Landscape: move well below
              // the centered logo so the bar never overlaps it.
              Align(
                alignment:
                    isPortrait ? const Alignment(0, 0.78) : const Alignment(0, 0.72),
                child: bar,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The stacked block: "Loading" (top) -> progress bar -> "NN%" (bottom).
class _LoadingBlock extends StatelessWidget {
  const _LoadingBlock({
    required this.progress,
    required this.dots,
    required this.barWidth,
    required this.compact,
  });

  final double progress;
  final String dots;
  final double barWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final percent = progress.round();
    final barHeight = compact ? 22.0 : 22.0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Top label.
        Text('Loading$dots', style: AppText.title(compact ? 20 : 26)),
        SizedBox(height: compact ? 10 : 16),
        // The bar itself.
        _ProgressBar(
          width: barWidth,
          height: barHeight,
          value: progress / 100.0,
        ),
        SizedBox(height: compact ? 8 : 12),
        // Bottom percentage number, always in sync with the bar.
        Text('$percent%', style: AppText.body(compact ? 16 : 20)),
      ],
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.width,
    required this.height,
    required this.value,
  });

  final double width;
  final double height;
  final double value; // 0..1

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: radius,
        color: Colors.black.withValues(alpha: 0.55),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.9), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(2.5),
        child: Align(
          alignment: Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Fill grows left -> right; only fully full when value == 1.
              return AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                curve: Curves.easeOut,
                width: constraints.maxWidth * value.clamp(0.0, 1.0),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: const LinearGradient(
                    colors: [
                      AppColors.ember,
                      AppColors.deepGold,
                      AppColors.gold,
                    ],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.gold.withValues(alpha: 0.6),
                      blurRadius: 8,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
