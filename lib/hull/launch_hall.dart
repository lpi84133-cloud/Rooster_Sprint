import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_assets.dart';
import '../core/app_theme.dart';
import '../curtain/alarm_promo.dart';
import '../curtain/content_curtain.dart';
import '../curtain/no_signal_view.dart';
import '../model/herald_reply.dart';
import '../model/run_mode.dart';
import '../relay/alarm_relay.dart';
import '../relay/campaign_scout.dart';
import '../relay/config_herald.dart';
import '../relay/pulse_sensor.dart';
import '../relay/spur_store.dart';
import '../screens/main_menu.dart';

// ============================================================
// LAUNCH HALL — loading screen + gray/native decision engine
// ============================================================
// Only startup screen the user sees.  Renders the orientation-aware
// loading artwork with a horizontal progress track, animated "Loading..."
// caption and live percentage while it resolves the attribution + gate,
// then routes to either the WebView (gray) or the native memory game
// (white).
//
// [FIRST-LAUNCH UX INVARIANT — do not weaken]
// If the device is offline on the FIRST launch (OneLink install with
// mobile data disabled) the router short-circuits into _toOffline()
// BEFORE AppsFlyer.ignite() is awaited.  Retry rebuilds the whole
// pipeline from LaunchHall.initState.
// ============================================================

class LaunchHall extends StatefulWidget {
  const LaunchHall({
    super.key,
    required this.store,
    required this.pulseSensor,
    required this.scout,
    required this.herald,
    required this.alarmRelay,
  });

  final SpurStore store;
  final PulseSensor pulseSensor;
  final CampaignScout scout;
  final ConfigHerald herald;
  final AlarmRelay alarmRelay;

  @override
  State<LaunchHall> createState() => _LaunchHallState();
}

class _LaunchHallState extends State<LaunchHall>
    with TickerProviderStateMixin {
  double _progress = 0.03;
  bool _routed = false;
  late final AnimationController _dots;
  late final AnimationController _tick;

  // Background ticker so the bar keeps moving even while awaits are in
  // flight — user requirement: the bar must NEVER freeze at 97 %.
  double _minTarget = 0.03;

  @override
  void initState() {
    super.initState();
    _dots = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _tick = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 20),
    )..addListener(_bumpFromTicker);
    _tick.forward();

    widget.alarmRelay.onTokenRotated = _repostToken;
    _drive();
  }

  @override
  void dispose() {
    widget.alarmRelay.onTokenRotated = null;
    _dots.dispose();
    _tick.dispose();
    super.dispose();
  }

  // ── Progress helpers ──

  void _bumpFromTicker() {
    // Linear creep towards the current async milestone target.  This lets
    // the bar breathe even while a slow HTTPS call is in flight, so it
    // does not visually stall.
    final double tickerValue = _tick.value * 0.95; // never reaches 100% alone
    if (tickerValue > _progress && tickerValue < _minTarget + 0.05) {
      if (mounted) setState(() => _progress = tickerValue);
    }
  }

  void _lift(double value) {
    _minTarget = value;
    if (value > _progress && mounted) setState(() => _progress = value);
  }

  Future<void> _snapTo(double value) async {
    // Animate cleanly to the final value in the last leg before routing.
    const int steps = 18;
    final double from = _progress;
    for (int i = 1; i <= steps; i++) {
      if (!mounted) return;
      final double t = i / steps;
      setState(() => _progress = from + (value - from) * t);
      await Future<void>.delayed(const Duration(milliseconds: 22));
    }
  }

  // ── Router ──

  Future<void> _drive() async {
    await widget.alarmRelay.boot();
    _lift(0.18);

    switch (widget.store.readMode()) {
      case RunMode.native:
        await _goNative(initialLift: 0.4);
        break;
      case RunMode.web:
        await _resumeWeb();
        break;
      case RunMode.unset:
        await _firstRun();
        break;
    }
  }

  Future<void> _firstRun() async {
    if (!await widget.pulseSensor.isReachable()) {
      _toOffline();
      return;
    }
    _lift(0.4);

    await widget.scout.ignite();
    await Future.wait<void>(<Future<void>>[
      widget.scout.awaitInstallData(),
      widget.scout.awaitDeepLink(),
    ]);
    _lift(0.72);

    final HeraldReply reply = await _ask();
    if (reply.allowed && reply.hasLink) {
      await widget.store.writeMode(RunMode.web);
      await _snapTo(1.0);
      await _settle();
      _toWeb(reply.link!);
    } else {
      await widget.store.writeMode(RunMode.native);
      await _goNative(initialLift: 0.86);
    }
  }

  Future<void> _resumeWeb() async {
    if (!await widget.pulseSensor.isReachable()) {
      await _snapTo(1.0);
      _toOffline();
      return;
    }
    _lift(0.4);

    // A pending push link wins over everything.
    final String? pending = await widget.store.takePendingLink();
    if (pending != null) {
      await _snapTo(1.0);
      await _settle();
      _toWeb(pending);
      return;
    }

    final String? cached = await widget.store.readCachedLink();

    await widget.scout.ignite();
    await Future.wait<void>(<Future<void>>[
      widget.scout.awaitInstallData(seconds: 10),
      widget.scout.awaitDeepLink(),
    ]);
    _lift(0.72);

    final HeraldReply reply = await _ask();
    await _snapTo(1.0);
    await _settle();

    if (reply.allowed && reply.hasLink) {
      _toWeb(reply.link!);
    } else if (cached != null) {
      _toWeb(cached);
    } else {
      _toOffline();
    }
  }

  Future<HeraldReply> _ask() async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.scout.assembleGateBody(
      locale: locale,
      pushToken: widget.alarmRelay.token,
    );
    return widget.herald.query(body);
  }

  void _repostToken(String token) async {
    final String locale = Platform.localeName.replaceAll('-', '_');
    final Map<String, dynamic> body = await widget.scout.assembleGateBody(
      locale: locale,
      pushToken: token,
    );
    widget.herald.query(body);
  }

  Future<void> _settle() =>
      Future<void>.delayed(const Duration(milliseconds: 320));

  Future<void> _goNative({required double initialLift}) async {
    _lift(initialLift);
    // The native game is portrait-only.
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await _warmGameArt();
    await _snapTo(1.0);
    await _settle();
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const MainMenu()),
    );
  }

  Future<void> _warmGameArt() async {
    for (final String path in AppAssets.allGameArt) {
      if (!mounted) return;
      try {
        await precacheImage(AssetImage(path), context);
      } catch (_) {}
    }
  }

  void _toWeb(String link) {
    if (_routed || !mounted) return;
    _routed = true;
    if (widget.store.shouldOfferPushInvite()) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AlarmPromo(
            store: widget.store,
            alarmRelay: widget.alarmRelay,
            pulseSensor: widget.pulseSensor,
            contentLink: link,
          ),
        ),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ContentCurtain(
            link: link,
            store: widget.store,
            alarmRelay: widget.alarmRelay,
            pulseSensor: widget.pulseSensor,
          ),
        ),
      );
    }
  }

  void _toOffline() {
    if (_routed || !mounted) return;
    _routed = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalView(
          onRetryBuild: (_) => LaunchHall(
            store: widget.store,
            pulseSensor: widget.pulseSensor,
            scout: widget.scout,
            herald: widget.herald,
            alarmRelay: widget.alarmRelay,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final bool landscape =
        MediaQuery.of(context).orientation == Orientation.landscape;

    final String bg = landscape
        ? AppAssets.horizontalLoading
        : AppAssets.verticalLoading;

    final Widget bar = _LoadBar(
      progress: _progress,
      dots: _dots,
      barWidth: landscape ? size.width * 0.62 : size.width * 0.74,
      compact: landscape,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF1A0E08),
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            bg,
            fit: BoxFit.cover,
            width: size.width,
            height: size.height,
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.center,
                end: Alignment.bottomCenter,
                colors: <Color>[Colors.transparent, Color(0x88000000)],
              ),
            ),
          ),
          // Bar block: vertical → bottom third, horizontal → slightly higher
          // so the "Rooster Sprint" logo baked into the artwork breathes.
          Align(
            alignment:
                landscape ? const Alignment(0, 0.72) : const Alignment(0, 0.78),
            child: bar,
          ),
        ],
      ),
    );
  }
}

class _LoadBar extends StatelessWidget {
  const _LoadBar({
    required this.progress,
    required this.dots,
    required this.barWidth,
    required this.compact,
  });

  final double progress;
  final AnimationController dots;
  final double barWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final int percent = (progress.clamp(0.0, 1.0) * 100).round();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AnimatedBuilder(
          animation: dots,
          builder: (BuildContext context, _) {
            final int n = (dots.value * 4).floor() % 4;
            return Text(
              'Loading${'.' * n}',
              style: AppText.title(compact ? 22 : 26),
            );
          },
        ),
        SizedBox(height: compact ? 8 : 12),
        _ProgressTrack(
          value: progress,
          width: barWidth,
          height: 22,
        ),
        SizedBox(height: compact ? 6 : 10),
        Text(
          '$percent%',
          style: AppText.body(compact ? 16 : 18, color: const Color(0xFFF9C24B)),
        ),
      ],
    );
  }
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({
    required this.value,
    required this.width,
    required this.height,
  });

  final double value;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0x99000000),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFFF9C24B).withValues(alpha: 0.85),
            width: 2,
          ),
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: (width - 4) * value.clamp(0.0, 1.0),
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Color(0xFFF9C24B),
                  Color(0xFFE8901F),
                  Color(0xFFE8551F),
                ],
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x66FFAA33),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
