import 'package:flutter/material.dart';

import '../core/app_assets.dart';
import '../env/rooster_core.dart';
import '../relay/alarm_relay.dart';
import '../relay/pulse_sensor.dart';
import '../relay/spur_store.dart';
import '../ui/ember_button.dart';
import 'content_curtain.dart';

/// Push opt-in promo shown once before the WebView (gray mode) unless the
/// user already granted / denied permissions or the cooldown is still hot.
///
/// Layout rule (per TZ): the action stack is horizontally centered against
/// the SCREEN width and the landscape variant deliberately omits SafeArea
/// — the display-cutout inset otherwise pushes the Accept pill off-axis
/// which reads as broken.  The vertical variant keeps the buttons wider so
/// the "Accept" label breathes at 20pt.
class AlarmPromo extends StatelessWidget {
  const AlarmPromo({
    super.key,
    required this.store,
    required this.alarmRelay,
    required this.pulseSensor,
    required this.contentLink,
  });

  final SpurStore store;
  final AlarmRelay alarmRelay;
  final PulseSensor pulseSensor;
  final String contentLink;

  Future<void> _accept(BuildContext context) async {
    final bool granted = await alarmRelay.askPermission();
    if (!granted) {
      await store.writeInviteCooldown(_cooldownTarget());
    }
    if (context.mounted) _forward(context);
  }

  Future<void> _skip(BuildContext context) async {
    await store.writeInviteCooldown(_cooldownTarget());
    if (context.mounted) _forward(context);
  }

  int _cooldownTarget() =>
      DateTime.now().millisecondsSinceEpoch ~/ 1000 +
      RoosterCore.pushInviteCooldown;

  void _forward(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ContentCurtain(
          link: contentLink,
          store: store,
          alarmRelay: alarmRelay,
          pulseSensor: pulseSensor,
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
        ? AppAssets.horizontalNotifications
        : AppAssets.verticalNotifications;

    // Skip is a full pill matching Accept 1:1 — same width, height, gradient
    // and border.  User-visible requirement: no lone underlined text button.
    final double actionWidth =
        landscape ? size.width * 0.34 : size.width * 0.66;

    final Widget actions = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        EmberPillButton(
          label: 'Accept',
          compact: landscape,
          width: actionWidth,
          onTap: () => _accept(context),
        ),
        SizedBox(height: landscape ? 10 : 16),
        EmberPillButton(
          label: 'Skip',
          compact: landscape,
          width: actionWidth,
          onTap: () => _skip(context),
        ),
      ],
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
          // No SafeArea wrapper — see class doc.  Buttons are centered against
          // the screen so the display-cutout inset can't shift them.
          Positioned(
            left: 0,
            right: 0,
            bottom: size.height * (landscape ? 0.06 : 0.09),
            child: Center(child: actions),
          ),
        ],
      ),
    );
  }
}
