import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athr_la_yanqati/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home and tasbih counter respond to taps', (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.text('عبدالوكيل عبدالسيد محمد'), findsOneWidget);
    await tester.tap(find.text('السبحة الإلكترونية'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tasbih-tap')));
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
