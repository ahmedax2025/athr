import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:athr_la_yanqati/main.dart';

void main() {
  testWidgets('home and tasbih counter respond to taps', (tester) async {
    await tester.pumpWidget(const AthrApp());
    expect(find.text('عبدالوكيل عبدالسيد محمد'), findsOneWidget);
    await tester.tap(find.text('السبحة'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
    await tester.tap(find.byType(InkWell).last);
    await tester.pump();
    expect(find.text('1'), findsOneWidget);
  });
}
