import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hull/rooster_shell.dart';
import 'relay/alarm_relay.dart';
import 'relay/campaign_scout.dart';
import 'relay/config_herald.dart';
import 'relay/masked_client.dart';
import 'relay/pulse_sensor.dart';
import 'relay/spur_store.dart';

// ============================================================
// main.dart — Rooster Sprint bootstrap
// ============================================================
// Wiring order (do NOT rearrange without reading the guide):
//   1. WidgetsFlutterBinding — required before any plugin call.
//   2. Firebase.initializeApp + AppCheck — wrapped in try/catch because a
//      broken Firebase config must never block startup (falls back to the
//      game).
//   3. Orientation whitelist — loading + WebView rotate freely; the game
//      re-locks to portrait inside LaunchHall._goNative.
//   4. Status bar transparent + light icons — the artwork goes edge-to-edge.
//   5. roosterNet.prime() — builds the forged device UA used by BOTH the
//      config gate call and the WebView.  Must run BEFORE any relay is
//      constructed.
//   6. SpurStore.warmUp() — reads SharedPreferences into memory so the
//      first frame of LaunchHall can decide the route synchronously.
//   7. Relays are constructed but not `boot()`-ed here; AlarmRelay and
//      CampaignScout are ignited inside LaunchHall once the UI is up.
// ============================================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase is optional — a missing / broken google-services.json must
  // never crash startup; the app just routes to the native game.
  //
  // ⚠️ FirebaseAppCheck is intentionally NOT activated here.  Without a
  // pre-registered debug token OR a Play-Integrity-signed release build
  // FCM's server refuses install registration with the error message
  // "Application install not found" — which is exactly the failure the
  // manager reported on 2026-07-10.  Re-enable App Check ONLY once the
  // Firebase console has the corresponding provider configured; keep the
  // activation call in a separate boot() branch so a token misconfig
  // never blocks push delivery again.
  try {
    await Firebase.initializeApp();
    if (kDebugMode) debugPrint('[main] Firebase initialized');
  } catch (e, st) {
    if (kDebugMode) debugPrint('[main] Firebase init failed: $e\n$st');
  }

  await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
  ));

  await roosterNet.prime();

  final SpurStore store = SpurStore();
  await store.warmUp();

  final PulseSensor pulseSensor = PulseSensor();
  final CampaignScout scout = CampaignScout();
  final ConfigHerald herald = ConfigHerald(store);
  final AlarmRelay alarmRelay = AlarmRelay(store);

  runApp(RoosterShell(
    store: store,
    pulseSensor: pulseSensor,
    scout: scout,
    herald: herald,
    alarmRelay: alarmRelay,
  ));
}
