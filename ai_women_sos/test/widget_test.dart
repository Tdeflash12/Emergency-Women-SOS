import 'package:ai_women_sos/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('shows safety dashboard', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();

    await tester.pumpWidget(SafetySosApp(preferences: preferences));

    expect(find.text('AI Emergency SOS'), findsOneWidget);
    expect(find.text('Emergency SOS'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Working Actions'), findsOneWidget);
  });
}
