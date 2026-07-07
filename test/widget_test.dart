import 'package:flutter_test/flutter_test.dart';

import 'package:rooster_sprint/main.dart';

void main() {
  testWidgets('App boots into the loading screen', (WidgetTester tester) async {
    await tester.pumpWidget(const RoosterSprintApp());
    // The loading label should be visible on the first frame.
    expect(find.textContaining('Loading'), findsOneWidget);
  });
}
