import 'package:athr_la_yanqati/features/hisn.dart';
import 'package:athr_la_yanqati/features/prayer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Hisn chapter opens its first dhikr directly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => HisnCorpus.load());
    await tester.pumpWidget(const MaterialApp(home: HisnPage()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('أذكار الاستيقاظ من النوم'), findsOneWidget);
    await tester.tap(find.text('أذكار الاستيقاظ من النوم'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('الذكر 1 من 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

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
