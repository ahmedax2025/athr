import 'package:athr_la_yanqati/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('compact Arabic home fits a small phone without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const AthrApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('memorial-heart')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('memorial-heart')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('memorial-heart')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('وردك اليوم'), findsOneWidget);
    expect(find.text('عبدالوكيل عبدالسيد محمد'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-memorial-heart')));
    await tester.pump();
    expect(find.text('اللهم ارحمه'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsOneWidget);
    expect(find.text('حصن المسلم'), findsOneWidget);
    expect(find.text('السبحة الإلكترونية'), findsOneWidget);
    expect(find.text('مواقيت الصلاة'), findsOneWidget);
    expect(find.text('متابعة الصلاة'), findsOneWidget);
    expect(find.text('الختمات الجماعية'), findsOneWidget);
    expect(find.text('فك كرب'), findsOneWidget);
    expect(find.text('تواصل معنا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
