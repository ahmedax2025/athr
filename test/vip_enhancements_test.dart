import 'package:athr_la_yanqati/core/services/ayah_pronunciation_service.dart';
import 'package:athr_la_yanqati/core/services/sleep_timer_service.dart';
import 'package:athr_la_yanqati/core/theme/athr_theme.dart';
import 'package:athr_la_yanqati/core/utils/hijri_occasions.dart';
import 'package:athr_la_yanqati/core/widgets/athr_share_card.dart';
import 'package:athr_la_yanqati/features/hifz_mode.dart';
import 'package:athr_la_yanqati/features/prophets_stories.dart';
import 'package:athr_la_yanqati/features/qibla_compass.dart';
import 'package:athr_la_yanqati/features/quran.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('QiblaMath computes accurate Cairo bearing and distance to Kaaba', () {
    final bearing = QiblaMath.bearingDegrees(30.0444, 31.2357);
    final distance = QiblaMath.distanceKm(30.0444, 31.2357);
    expect(bearing, inInclusiveRange(130.0, 142.0));
    expect(distance, inInclusiveRange(1200.0, 1360.0));
  });

  test('HijriOccasions detects Monday/Thursday voluntary fasting and Friday',
      () {
    // 2026-12-07 is a Monday
    final monday = HijriOccasions.forDate(DateTime(2026, 12, 7));
    expect(monday, isNotNull);
    expect(monday!.isFastingDay, isTrue);

    // 2026-12-04 is a Friday
    final friday = HijriOccasions.forDate(DateTime(2026, 12, 4));
    expect(friday, isNotNull);
    expect(friday!.title, contains('جمعة'));
  });

  test('AudioSleepTimer starts and cancels cleanly', () {
    final timer = AudioSleepTimer.instance;
    timer.start(const Duration(minutes: 15));
    expect(timer.isActive, isTrue);
    expect(timer.remaining.inMinutes, greaterThanOrEqualTo(14));
    timer.cancel();
    expect(timer.isActive, isFalse);
  });

  testWidgets('QiblaCompassPage renders cleanly without overflow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: QiblaCompassPage(
            latitude: 30.0444,
            longitude: 31.2357,
            locationLabel: 'القاهرة',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('اتجاه القبلة'), findsOneWidget);
    expect(find.text('القاهرة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('HifzModePage loads surah and increments repetition counter',
      (tester) async {
    await tester.runAsync(() => QuranCorpus.load());
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: HifzModePage(initialSurah: 1),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    expect(find.text('وضع الحفظ والمراجعة'), findsOneWidget);
    expect(find.textContaining('0 / 5'), findsOneWidget);
    await tester.tap(find.textContaining('أتممت تكرارًا'));
    await tester.pump();
    expect(find.textContaining('1 / 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Khatma certificate share sheet opens cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Builder(
            builder: (ctx) => Scaffold(
              body: ElevatedButton(
                onPressed: () => showKhatmaCertificateSheet(
                  ctx,
                  khatmaTitle: 'ختمة الوالد',
                  completedDateLabel: '1 رجب 1448 هـ',
                  participantsCount: 15,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('شهادة إتمام ختمة القرآن الكريم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('QiblaMath.shortestDelta wraps angles across 0/360 cleanly', () {
    expect(QiblaMath.shortestDelta(350, 10), closeTo(20, 0.01));
    expect(QiblaMath.shortestDelta(10, 350), closeTo(-20, 0.01));
    expect(QiblaMath.shortestDelta(136, 136), closeTo(0, 0.01));
  });

  testWidgets('ProphetsStoriesPage renders all 4 audio categories cleanly',
      (tester) async {
    expect(prophetStoryCatalog.length, 30);
    expect(seerahCatalog.length, 15);
    expect(sahabaCatalog.length, 13);
    expect(tawasheehCatalog.length, 7);
    expect(
      AyahPronunciationPlayer.verseAudioUrl(2, 255, 'Husary_128kbps'),
      'https://everyayah.com/data/Husary_128kbps/002255.mp3',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: const Directionality(
          textDirection: TextDirection.rtl,
          child: ProphetsStoriesPage(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('المكتبة الصوتية والقصص'), findsOneWidget);
    expect(find.text('المقدمة وبداية الخلق'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
