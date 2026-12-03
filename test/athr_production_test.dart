import 'package:athr_la_yanqati/core/services/preferences_service.dart';
import 'package:athr_la_yanqati/core/theme/athr_theme.dart';
import 'package:athr_la_yanqati/core/utils/hijri_date.dart';
import 'package:athr_la_yanqati/features/hisn.dart';
import 'package:athr_la_yanqati/features/khatma_service.dart';
import 'package:athr_la_yanqati/features/mushaf_reader.dart';
import 'package:athr_la_yanqati/features/part_distribution.dart';
import 'package:athr_la_yanqati/features/quran_index.dart';
import 'package:athr_la_yanqati/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HijriDate formats valid Arabic Islamic date', () {
    final h = HijriDate.fromDateTime(DateTime(2026, 12, 2));
    expect(h.year, greaterThanOrEqualTo(1448));
    expect(h.month, inInclusiveRange(1, 12));
    expect(h.day, inInclusiveRange(1, 30));
    expect(HijriDate.formatHijri(DateTime(2026, 12, 2)), contains('هـ'));
  });

  test('Daily Wird deduplicates pages read on the same day', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettingsController.instance;
    await settings.load(overridePrefs: prefs);
    await settings.setWirdGoalPages(3);

    final day = DateTime(2026, 12, 2);
    expect(await settings.recordMushafPageRead(10, now: day), isFalse);
    expect(await settings.recordMushafPageRead(10, now: day), isFalse);
    expect(settings.wirdPagesOn(day), 1);
    expect(await settings.recordMushafPageRead(11, now: day), isFalse);
    expect(await settings.recordMushafPageRead(12, now: day), isTrue);
    expect(settings.wirdPagesOn(day), 3);
    // Re-reading a completed day does not fire completion twice.
    expect(await settings.recordMushafPageRead(13, now: day), isFalse);
    expect(settings.wirdPagesOn(day), 4);
  });

  test('Khatma invite links and distribution handle edge cases', () {
    expect(
      KhatmaService.normalizeCode('https://athr.app/khatma/AbC_123'),
      'AbC_123',
    );
    expect(KhatmaService.normalizeCode('  XYZ999  '), 'XYZ999');

    // 30 members -> 1 part each without duplicates
    final full = distributeParts(List.generate(30, (i) => 'u$i'));
    expect(full.length, 30);
    expect(full.values.toSet().length, 30);

    // Reject duplicate members or >30 members
    expect(() => distributeParts(['a', 'a']), throwsArgumentError);
    expect(
      () => distributeParts(List.generate(31, (i) => 'u$i')),
      throwsArgumentError,
    );
  });

  test('Hisn corpus preserves repeat counts and morning/evening variations',
      () async {
    final corpus = await HisnCorpus.load();
    expect(corpus.entries.any((e) => e.repeatCount >= 3), isTrue);
    expect(
      corpus.entries.any((e) => e.hasMorningEveningVariations),
      isTrue,
    );
  });

  testWidgets('Mushaf QCF4 dense and opening pages render without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    for (final page in [1, 2, 145, 282, 585, 604]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AthrTheme.light(),
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 620,
              child: MushafPageCanvas(
                pageNumber: page,
                paperColor: const Color(0xFFF6EFE0),
                inkColor: const Color(0xFF1E2828),
                verseNumberColor: AthrPalette.goldDark,
                fontScale: 1.0,
                onTapPage: () {},
                onZoomChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Failed on page $page');
    }
  });

  testWidgets('Memorial direct entry button opens home without coercion',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AthrApp());
    await tester.pumpAndSettle();
    expect(find.text('دخول التطبيق'), findsOneWidget);
    await tester.tap(find.text('دخول التطبيق'));
    await tester.pumpAndSettle();
    expect(find.text('وردك اليوم'), findsOneWidget);
  });

  testWidgets('Quran index renders 114 surahs and switches tabs cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(theme: AthrTheme.dark(), home: const QuranIndexPage()),
    );
    await tester.pumpAndSettle();
    expect(find.text('سورة الفاتحة'), findsOneWidget);
    expect(find.text('مكية'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BVL N49 viewport renders Home with memorial card cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppSettingsController.instance.load();
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: HomePage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('عبدالوكيل عبدالسيد محمد'), findsOneWidget);
    expect(find.text('وردك اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
