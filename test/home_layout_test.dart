import 'package:athr_la_yanqati/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('compact Arabic home fits a small phone without scrolling', (tester) async {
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
    await tester.pumpAndSettle();
    expect(find.text('أبواب الخير'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
