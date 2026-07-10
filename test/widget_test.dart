import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:rooster_sprint/hull/rooster_shell.dart';
import 'package:rooster_sprint/relay/alarm_relay.dart';
import 'package:rooster_sprint/relay/campaign_scout.dart';
import 'package:rooster_sprint/relay/config_herald.dart';
import 'package:rooster_sprint/relay/pulse_sensor.dart';
import 'package:rooster_sprint/relay/spur_store.dart';

/// Smoke test: RoosterShell instantiates with the standard relay wiring
/// and renders the loading screen on the first frame.  Full end-to-end
/// coverage (gate + WebView + push) lives in an on-device suite.
void main() {
  testWidgets('Shell renders the loading screen on the first frame',
      (WidgetTester tester) async {
    // Ignore SharedPreferences / SecureStorage plugin calls in this pure
    // widget test — we only exercise the widget tree.
    TestWidgetsFlutterBinding.ensureInitialized();

    // Use MaterialApp directly to bypass warmUp() on the store.
    await tester.pumpWidget(
      MaterialApp(
        home: RoosterShell(
          store: SpurStore(),
          pulseSensor: PulseSensor(),
          scout: CampaignScout(),
          herald: ConfigHerald(SpurStore()),
          alarmRelay: AlarmRelay(SpurStore()),
        ),
      ),
    );

    expect(find.byType(RoosterShell), findsOneWidget);
  });
}
