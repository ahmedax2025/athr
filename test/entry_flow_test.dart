import 'package:athr_la_yanqati/features/prayer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Prayer times start with an explicitly labelled default city',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(home: PrayerPage()));
    await tester.pumpAndSettle();
    expect(find.text('القاهرة افتراضيًا · اختر مدينتك'), findsOneWidget);
    expect(find.text('الشروق'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
