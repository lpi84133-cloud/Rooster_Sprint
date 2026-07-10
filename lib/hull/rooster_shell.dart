import 'package:flutter/material.dart';

import '../core/app_theme.dart';
import '../env/rooster_core.dart';
import '../relay/alarm_relay.dart';
import '../relay/campaign_scout.dart';
import '../relay/config_herald.dart';
import '../relay/pulse_sensor.dart';
import '../relay/spur_store.dart';
import 'launch_hall.dart';

/// Root widget.  Owns the long-lived relays and hands them to the router.
///
/// The MaterialApp title is deliberately sourced from RoosterCore.displayName
/// so it stays in sync with the Play Console listing and the manifest's
/// `android:label`.
class RoosterShell extends StatelessWidget {
  const RoosterShell({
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
  Widget build(BuildContext context) {
    return MaterialApp(
      title: RoosterCore.displayName,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: false,
        scaffoldBackgroundColor: AppColors.night,
        fontFamily: AppText.fontFamily,
      ),
      home: LaunchHall(
        store: store,
        pulseSensor: pulseSensor,
        scout: scout,
        herald: herald,
        alarmRelay: alarmRelay,
      ),
    );
  }
}
