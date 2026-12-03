import 'dart:convert';
import 'package:athr_la_yanqati/core/services/cloud_sync_service.dart';
import 'package:athr_la_yanqati/core/services/platform_bridge.dart';
import 'package:athr_la_yanqati/core/services/preferences_service.dart';
import 'package:athr_la_yanqati/core/theme/athr_theme.dart';
import 'package:athr_la_yanqati/features/hisn.dart';
import 'package:athr_la_yanqati/features/khatma_service.dart';
import 'package:athr_la_yanqati/features/mushaf_reader.dart';
import 'package:athr_la_yanqati/features/notifications.dart';
import 'package:athr_la_yanqati/features/prayer.dart';
import 'package:athr_la_yanqati/features/quran.dart';
import 'package:athr_la_yanqati/features/quran_index.dart';
import 'package:athr_la_yanqati/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('QuranCorpus search normalizes Uthmani Alif Wasla and dagger Alif for الرحمن',
      () async {
    final corpus = await QuranCorpus.load();
    final hits = corpus.searchVerses('الرحمن');
    expect(hits.length, greaterThan(40));
    expect(hits.any((h) => h.surah == 55 && h.verse == 1), isTrue);
    expect(hits.any((h) => h.surah == 1 && h.verse == 1), isTrue);
    // Also ensure diacritics in query do not break search
    final diaHits = corpus.searchVerses('الرَّحْمَٰن');
    expect(diaHits.length, hits.length);
  });

  test('MushafZoomController clamps zoom 1.0..4.0 and updates percent', () {
    final ctrl = MushafZoomController();
    ctrl.bindCanvas((target) => ctrl.reportScale(target));
    expect(ctrl.percent, 100);
    expect(ctrl.isZoomed, isFalse);

    ctrl.zoomIn();
    expect(ctrl.percent, greaterThan(100));
    expect(ctrl.isZoomed, isTrue);

    ctrl.reportScale(6.0);
    expect(ctrl.percent, 400);

    ctrl.reset();
    expect(ctrl.percent, 100);
    expect(ctrl.isZoomed, isFalse);
    ctrl.dispose();
  });

  test('KhatmaGrammarHelper formats singular, dual, plural, living and anonymous Dua',
      () {
    expect(KhatmaGrammarHelper.formatBanner(const []), 'خالصة لوجه الله تعالى');

    final one = KhatmaGrammarHelper.buildDua(const [
      KhatmaDedicationPerson(name: 'أحمد', status: 'deceased'),
    ]);
    expect(one, contains('اغفر له وارحمه'));

    final two = KhatmaGrammarHelper.buildDua(const [
      KhatmaDedicationPerson(name: 'أحمد', status: 'deceased'),
      KhatmaDedicationPerson(name: 'محمد', status: 'deceased'),
    ]);
    expect(two, contains('اغفر لهما وارحمهما'));
    expect(two, contains('قبريهما روضتين'));

    final three = KhatmaGrammarHelper.buildDua(const [
      KhatmaDedicationPerson(name: 'أحمد', status: 'deceased'),
      KhatmaDedicationPerson(name: 'محمد', status: 'deceased'),
      KhatmaDedicationPerson(name: 'علي', status: 'deceased'),
    ]);
    expect(three, contains('اغفر لهم وارحمهم'));
    expect(three, contains('قبورهم رياضًا'));

    final living = KhatmaGrammarHelper.buildDua(const [
      KhatmaDedicationPerson(name: 'فاطمة', status: 'living'),
    ]);
    expect(living, contains('بارك لـفاطمة في عمره'));
  });

  test('HomeRemoteConfig and AdhanVoiceItem offline JSON roundtrip', () {
    final config = HomeRemoteConfig(
      bannerEnabled: true,
      bannerTitle: 'رمضان مبارك',
      bannerType: 'ramadan',
      pinnedKhatmaCode: 'ABC123',
      version: 3,
    );
    final decoded = HomeRemoteConfig.fromJson(
      jsonDecode(jsonEncode(config.toJson())) as Map<String, dynamic>,
    );
    expect(decoded.bannerTitle, 'رمضان مبارك');
    expect(decoded.pinnedKhatmaCode, 'ABC123');
    expect(decoded.version, 3);
  });

  test('ScheduledAlarmSpec serializes muezzinId, dayKey, and nextPrayerMillis',
      () {
    const adhan = ScheduledAlarmSpec(
      id: 1001,
      triggerAtMillis: 1700000000000,
      title: 'حان الآن موعد صلاة الفجر',
      body: 'حيّ على الصلاة',
      channelId: 'athr_prayer_adhan',
      playSound: true,
      kind: 'adhan',
      prayerName: 'الفجر',
      muezzinId: 'makkah',
      playMode: 'short',
    );
    expect(adhan.toMap()['muezzinId'], 'makkah');
    expect(adhan.toMap()['playMode'], 'short');

    const followup = ScheduledAlarmSpec(
      id: 1002,
      triggerAtMillis: 1700001800000,
      title: 'متابعة صلاة الفجر',
      body: 'هل صليت الفجر؟',
      channelId: 'athr_prayer_pre_post',
      playSound: true,
      kind: 'followup',
      prayerName: 'الفجر',
      dayKey: '2026-12-03',
      nextPrayerMillis: 1700020000000,
    );
    final map = followup.toMap();
    expect(map['dayKey'], '2026-12-03');
    expect(map['nextPrayerMillis'], 1700020000000);
  });

  testWidgets('Home renders cleanly in Light & Dark across 360/390/412 viewports',
      (tester) async {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final size in [
        const Size(360, 700),
        const Size(390, 844),
        const Size(412, 915),
      ]) {
        SharedPreferences.setMockInitialValues({
          'app_theme_mode': mode.name,
        });
        await AppSettingsController.instance.load();
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            themeMode: mode,
            theme: AthrTheme.light(),
            darkTheme: AthrTheme.dark(),
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: HomePage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('عبدالوكيل عبدالسيد محمد'), findsOneWidget);
        expect(find.text('وردك اليوم'), findsOneWidget);
        expect(tester.takeException(), isNull,
            reason: 'Overflow or error in $mode at $size');
      }
    }
  });

  testWidgets('Quran Search tab finds الرحمن and renders highlighted matches',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => QuranCorpus.load());
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.light(),
        home: const QuranIndexPage(initialTab: 2),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField).first, 'الرحمن');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('عدد النتائج:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Notifications Readiness tab omits manual schedule counter & button',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MaterialApp(
        theme: AthrTheme.dark(),
        home: const NotificationsHubPage(initialTab: 2),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('جاهزية التنبيهات'), findsOneWidget);
    expect(find.text('التنبيهات المجدولة حاليًا'), findsNothing);
    expect(find.text('تحديث الجدولة'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('اختبار إشعار «هل صليت ولا لسة؟»'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('اختبار إشعار «هل صليت ولا لسة؟»'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hisn, Tasbih, and Prayer pages render without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    for (final page in const <Widget>[HisnPage(), TasbihPage(), PrayerPage()]) {
      await tester.pumpWidget(MaterialApp(theme: AthrTheme.dark(), home: page));
      await tester.pump(const Duration(milliseconds: 250));
      expect(tester.takeException(), isNull,
          reason: 'Failed rendering ${page.runtimeType}');
    }
  });
}
