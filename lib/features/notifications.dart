import 'package:adhan/adhan.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'charity.dart';
import 'hisn.dart';
import 'khatma.dart';
import 'khatma_service.dart';
import 'mushaf_reader.dart';
import 'prayer.dart';
import 'prayer_tracking.dart';

class NotificationScheduler {
  const NotificationScheduler._();

  static Future<int> rescheduleFromCurrentSettings() async {
    if (!PlatformBridge.isAndroid) return 0;
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettingsController.instance;
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    final cloud = AthrCloudSync.instance;

    final savedCity = prefs.getString('prayer_city');
    final savedLat = prefs.getDouble('prayer_lat');
    final savedLng = prefs.getDouble('prayer_lng');
    final method =
        PrayerCalculator.methodFromKey(prefs.getString('prayer_method'));
    final params = PrayerCalculator.buildParams(method, settings);

    Coordinates coords;
    if (savedCity != null && cities.containsKey(savedCity)) {
      final c = cities[savedCity]!;
      coords = Coordinates(c.$1, c.$2);
    } else if (savedLat != null && savedLng != null) {
      coords = Coordinates(savedLat, savedLng);
    } else {
      final c = cities['القاهرة']!;
      coords = Coordinates(c.$1, c.$2);
    }

    final now = DateTime.now();
    final specs = <ScheduledAlarmSpec>[];
    var idSeq = 1000;

    for (var dayOffset = 0; dayOffset < 5; dayOffset++) {
      final date = now.add(Duration(days: dayOffset));
      final pt = PrayerTimes(coords, DateComponents.from(date), params);
      final tomorrowPt = PrayerTimes(
        coords,
        DateComponents.from(date.add(const Duration(days: 1))),
        params,
      );
      final map = <(String, DateTime, DateTime)>[
        ('الفجر', pt.fajr, pt.dhuhr),
        ('الظهر', pt.dhuhr, pt.asr),
        ('العصر', pt.asr, pt.maghrib),
        ('المغرب', pt.maghrib, pt.isha),
        ('العشاء', pt.isha, tomorrowPt.fajr),
      ];
      final dk = prayerDayKey(date);

      for (final (name, time, nextTime) in map) {
        final chosenVoice = name == 'الفجر' && settings.fajrMuezzinId != null
            ? settings.fajrMuezzinId!
            : settings.muezzinId;
        final audioPath = cloud.localAdhanPathFor(chosenVoice);

        if (settings.isPrayerAdhanEnabled(name) && time.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: time.millisecondsSinceEpoch,
              title: 'حان الآن موعد صلاة $name',
              body: 'حيّ على الصلاة · أثر لا ينقطع',
              channelId: 'athr_prayer_adhan',
              playSound: true,
              kind: 'adhan',
              prayerName: name,
              audioPath: audioPath,
              muezzinId: chosenVoice,
              playMode: settings.adhanPlayMode,
            ),
          );
        }

        if (name == 'الفجر' && settings.fajrVerseReminder) {
          final verseTime =
              time.subtract(Duration(minutes: settings.fajrVerseMinutes));
          if (verseTime.isAfter(now)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: verseTime.millisecondsSinceEpoch,
                title: 'قيام الليل والفجر · تذكرة قرآنية',
                body:
                    '﴿تَتَجَافَىٰ جُنُوبُهُمْ عَنِ الْمَضَاجِعِ يَدْعُونَ رَبَّهُمْ خَوْفًا وَطَمَعًا وَمِمَّا رَزَقْنَاهُمْ يُنفِقُونَ﴾ · بصوت الشيخ ناصر القطامي',
                channelId: 'athr_prayer_pre_alert',
                playSound: true,
                kind: 'fajr_verse',
                prayerName: 'الفجر',
                audioPath: 'raw://fajr_tahajjud_qatami',
                playMode: 'full',
              ),
            );
          }
        }

        if (settings.prePrayerMinutes > 0) {
          final preTime =
              time.subtract(Duration(minutes: settings.prePrayerMinutes));
          if (preTime.isAfter(now)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: preTime.millisecondsSinceEpoch,
                title: 'اقترب موعد صلاة $name',
                body: 'تبقى ${settings.prePrayerMinutes} دقيقة على الأذان',
                channelId: 'athr_prayer_pre_alert',
                playSound: true,
                kind: 'pre_prayer',
                prayerName: name,
              ),
            );
          }
        }

        if (settings.postPrayerReminder) {
          final postTime = time.add(const Duration(minutes: 30));
          if (postTime.isAfter(now) && postTime.isBefore(nextTime)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: postTime.millisecondsSinceEpoch,
                title: 'متابعة صلاة $name',
                body: 'تقبّل الله طاعتك — هل صليت $name؟',
                channelId: 'athr_prayer_pre_alert',
                playSound: true,
                kind: 'followup',
                prayerName: name,
                playMode: settings.adhanPlayMode,
                dayKey: dk,
                nextPrayerMillis: nextTime.millisecondsSinceEpoch,
              ),
            );
          }
        }
        if (settings.autoSilentMinutes > 0 && time.isAfter(now)) {
          final silentStart = time.add(const Duration(minutes: 2));
          final silentEnd =
              silentStart.add(Duration(minutes: settings.autoSilentMinutes));
          if (silentStart.isAfter(now)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: silentStart.millisecondsSinceEpoch,
                title: 'وضع الصامت وقت صلاة $name',
                body: '',
                channelId: 'athr_prayer_pre_alert',
                playSound: false,
                kind: 'dnd_enable',
                prayerName: name,
              ),
            );
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: silentEnd.millisecondsSinceEpoch,
                title: 'إعادة الصوت بعد صلاة $name',
                body: '',
                channelId: 'athr_prayer_pre_alert',
                playSound: false,
                kind: 'dnd_restore',
                prayerName: name,
              ),
            );
          }
        }
      }

      if (settings.nightPrayerReminder) {
        final DateTime t;
        if (settings.nightPrayerAutoLastThird) {
          final nightDuration = tomorrowPt.fajr.difference(pt.maghrib);
          t = tomorrowPt.fajr.subtract(
            Duration(seconds: (nightDuration.inSeconds / 3).round()),
          );
        } else {
          t = DateTime(
            date.year,
            date.month,
            date.day,
            settings.nightPrayerTime.hour,
            settings.nightPrayerTime.minute,
          );
        }
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'الثلث الأخير من الليل · قيام الليل والوتر',
              body: 'ينزل ربنا تبارك وتعالى إلى السماء الدنيا — ركعات ودعاء لا يُرد',
              channelId: 'athr_prayer_pre_alert',
              playSound: true,
              kind: 'pre_prayer',
            ),
          );
        }
      }

      if (settings.salawatReminderHours > 0 && dayOffset < 2) {
        const adhkarMessages = [
          'اللهم صلّ وسلّم وبارك على نبينا محمد ﷺ',
          'سبحان الله وبحمده، سبحان الله العظيم',
          'أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه',
          'لا حول ولا قوة إلا بالله العلي العظيم',
          'اللهم صلّ على محمد وعلى آل محمد كما صليت على إبراهيم',
        ];
        var msgIdx = dayOffset * 4;
        for (var h = 9; h <= 21; h += settings.salawatReminderHours) {
          final t = DateTime(date.year, date.month, date.day, h, 0);
          if (t.isAfter(now)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: t.millisecondsSinceEpoch,
                title: 'ذكر وصلاة على النبي ﷺ',
                body: adhkarMessages[msgIdx % adhkarMessages.length],
                channelId: 'athr_wird_hisn',
                playSound: settings.salawatPlaySound,
              ),
            );
            msgIdx++;
          }
        }
      }

      if (settings.wirdReminderEnabled) {
        final t = DateTime(
          date.year,
          date.month,
          date.day,
          settings.wirdReminderTime.hour,
          settings.wirdReminderTime.minute,
        );
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'موعد وردك اليومي',
              body: 'لا تجعل يومك يمضي دون نصيبك من كتاب الله',
              channelId: 'athr_wird_hisn',
              playSound: false,
            ),
          );
        }
      }

      if (settings.morningAdhkarReminder) {
        final t = DateTime(
          date.year,
          date.month,
          date.day,
          settings.morningAdhkarTime.hour,
          settings.morningAdhkarTime.minute,
        );
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'أذكار الصباح',
              body: 'حصّن يومك بذكر الله من حصن المسلم',
              channelId: 'athr_wird_hisn',
              playSound: false,
            ),
          );
        }
      }

      if (settings.eveningAdhkarReminder) {
        final t = DateTime(
          date.year,
          date.month,
          date.day,
          settings.eveningAdhkarTime.hour,
          settings.eveningAdhkarTime.minute,
        );
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'أذكار المساء',
              body: 'أمسينا وأمسى الملك لله — افتح حصن المسلم',
              channelId: 'athr_wird_hisn',
              playSound: false,
            ),
          );
        }
      }

      if (settings.fridayKahfReminder && date.weekday == DateTime.friday) {
        final t = DateTime(
          date.year,
          date.month,
          date.day,
          settings.fridayKahfTime.hour,
          settings.fridayKahfTime.minute,
        );
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'سنن يوم الجمعة وسورة الكهف ﷺ',
              body: 'الغسل، التطيب، قراءة سورة الكهف، الإكثار من الصلاة على النبي ﷺ وساعة الاستجابة',
              channelId: 'athr_wird_hisn',
              playSound: true,
            ),
          );
        }
      }

    }

    return PlatformBridge.scheduleAlarms(specs);
  }
}

class NotificationsHubPage extends StatefulWidget {
  const NotificationsHubPage({super.key, this.initialTab = 2});
  final int initialTab;

  @override
  State<NotificationsHubPage> createState() => _NotificationsHubPageState();
}

class _NotificationsHubPageState extends State<NotificationsHubPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs =
      TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
  final settings = AppSettingsController.instance;
  final cloud = AthrCloudSync.instance;
  AndroidDiagnosticsStatus _diag = AndroidDiagnosticsStatus.unsupported();
  bool _loadingDiag = true;
  bool _previewing = false;
  bool _testCountdownActive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshDiagnostics();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDiagnostics();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refreshDiagnostics() async {
    if (mounted) setState(() => _loadingDiag = true);
    final status = await PlatformBridge.getDiagnostics();
    if (mounted) {
      setState(() {
        _diag = status;
        _loadingDiag = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: Listenable.merge([settings, cloud]),
      builder: (context, _) => Scaffold(
        body: Column(
          children: [
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AthrPalette.petroleumDeep,
                    AthrPalette.petroleum,
                  ],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(26),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AthrPalette.petroleumDeep.withValues(alpha: 0.24),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.maybePop(context),
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              color: AthrPalette.inkDark,
                              size: 20,
                            ),
                          ),
                          const Expanded(
                            child: Text(
                              'مركز التنبيهات والأذان',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: AthrPalette.inkDark,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'تحديث',
                            onPressed: _refreshDiagnostics,
                            icon: const Icon(
                              Icons.refresh_rounded,
                              color: AthrPalette.goldLight,
                              size: 21,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AthrPalette.gold.withValues(alpha: 0.25),
                          ),
                        ),
                        child: TabBar(
                          controller: _tabs,
                          dividerColor: Colors.transparent,
                          indicatorSize: TabBarIndicatorSize.tab,
                          indicator: BoxDecoration(
                            color: isDark
                                ? AthrPalette.gold
                                : AthrPalette.goldLight,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          labelColor: AthrPalette.petroleumDeep,
                          labelStyle: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12.5,
                          ),
                          unselectedLabelColor:
                              AthrPalette.inkDark.withValues(alpha: 0.82),
                          tabs: [
                            Tab(
                              height: 36,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Flexible(
                                    child: Text(
                                      'الإشعارات',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (cloud.unreadInboxCount > 0) ...[
                                    const SizedBox(width: 5),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AthrPalette.petroleumDeep,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${cloud.unreadInboxCount}',
                                        style: const TextStyle(
                                          color: AthrPalette.goldLight,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const Tab(height: 36, text: 'الأذان والتذكير'),
                            const Tab(height: 36, text: 'جاهزية التنبيهات'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabs,
                children: [
                  _buildNoticesTab(),
                  _buildAdhanSettingsTab(),
                  _buildReadinessTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticesTab() {
    final inbox = cloud.inbox;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        SatinCard(
          darkAccent: true,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AthrPalette.goldLight.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AthrPalette.goldLight.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: AthrPalette.goldLight,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'صندوق الوارد الشخصي',
                      style: TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      cloud.unreadInboxCount > 0
                          ? 'لديك ${cloud.unreadInboxCount} إشعارات غير مقروءة'
                          : 'جميع إشعاراتك محدثة ومقروءة',
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.78),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (cloud.unreadInboxCount > 0)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: AthrPalette.goldLight,
                  ),
                  onPressed: () => cloud.markAllInboxRead(),
                  icon: const Icon(Icons.done_all_rounded, size: 17),
                  label: const Text('قراءة الكل', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (PlatformBridge.isAndroid) ...[
          Builder(
            builder: (context) {
              final d = _diag;
              final allReady = d.notificationsEnabled &&
                  d.exactAlarmAllowed &&
                  d.ignoringBatteryOptimizations;
              return SatinCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                borderColor: allReady
                    ? AthrPalette.success.withValues(alpha: 0.45)
                    : AthrPalette.warning.withValues(alpha: 0.72),
                onTap: () => _tabs.animateTo(2),
                child: Row(
                  children: [
                    Icon(
                      allReady
                          ? Icons.verified_rounded
                          : Icons.warning_amber_rounded,
                      color:
                          allReady ? AthrPalette.success : AthrPalette.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            allReady
                                ? 'جاهزية التنبيهات والأذان مكتملة ✓'
                                : 'تحتاج التنبيهات لتفعيل إذن لضمان دقة الأذان',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            allReady
                                ? 'الإشعارات والمنبهات الدقيقة واستثناء البطارية مفعّلة'
                                : 'اضغط هنا لفتح «جاهزية التنبيهات» وإتمام الإعداد',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_left_rounded,
                      color:
                          allReady ? AthrPalette.success : AthrPalette.warning,
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 12),
        ],
        if (inbox.isEmpty)
          const SatinCard(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.inbox_outlined, color: AthrPalette.goldDark),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'صندوق الوارد فارغ حاليًا',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'ستظهر هنا إشعارات الختمات وتنبيهات التطبيق',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          for (final item in inbox.take(30))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: SatinCard(
                padding: EdgeInsets.zero,
                onTap: () => _openNoticeTarget(item),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  leading: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AthrPalette.petroleum.withValues(
                            alpha: item.read ? 0.08 : 0.16,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _iconForRoute(item.route),
                          color: item.read
                              ? AthrPalette.inkMutedLight
                              : AthrPalette.petroleum,
                        ),
                      ),
                      if (!item.read)
                        const Positioned(
                          right: -2,
                          top: -2,
                          child: CircleAvatar(
                            radius: 5,
                            backgroundColor: AthrPalette.goldDark,
                          ),
                        ),
                    ],
                  ),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontWeight:
                          item.read ? FontWeight.w500 : FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(item.body),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        _formatNoticeDate(item.createdAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  trailing: item.route != null
                      ? const Icon(Icons.chevron_left_rounded)
                      : null,
                ),
              ),
            ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'الإعلانات والتوجيهات العامة',
            style: TextStyle(
              fontFamily: 'Amiri',
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ),
        const SizedBox(height: 8),
        FutureBuilder<String?>(
          future: KhatmaService.instance == null
              ? KhatmaService.initialize()
              : Future.value(null),
          builder: (context, initSnap) {
            if (initSnap.connectionState == ConnectionState.waiting) {
              return const AthrSkeletonCard();
            }
            final service = KhatmaService.instance;
            if (service == null) {
              return SatinCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.cloud_off_outlined),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'الإشعارات السحابية غير متصلة حاليًا',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            initSnap.data ?? 'تعمل التنبيهات المحلية دون إنترنت.',
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: service.db
                  .collection('notifications')
                  .where('published', isEqualTo: true)
                  .limit(20)
                  .snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return const SatinCard(
                    padding: EdgeInsets.all(14),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.info_outline),
                      title: Text('لا يمكن عرض الإعلانات العامة حاليًا'),
                    ),
                  );
                }
                if (!snap.hasData) return const AthrSkeletonCard();
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const SatinCard(
                    padding: EdgeInsets.all(14),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.mark_email_read_outlined,
                        color: AthrPalette.goldDark,
                      ),
                      title: Text('لا توجد إعلانات منشورة حاليًا'),
                    ),
                  );
                }
                return Column(
                  children: docs.map((doc) {
                    final d = doc.data();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SatinCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AthrPalette.gold.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.campaign_outlined,
                              color: AthrPalette.goldDark,
                            ),
                          ),
                          title: Text(
                            d['title'] as String? ?? 'إعلان',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(d['body'] as String? ?? ''),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            );
          },
        ),
      ],
    );
  }

  void _openNoticeTarget(InAppNoticeItem item) {
    cloud.markInboxRead(item.id);
    switch (item.route) {
      case 'khatma':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const KhatmaPage()),
        );
        break;
      case 'charity':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const CharityPage()),
        );
        break;
      case 'quran':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const MushafEntryPage()),
        );
        break;
      case 'hisn':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const HisnPage()),
        );
        break;
      case 'prayer':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const PrayerPage()),
        );
        break;
    }
  }

  IconData _iconForRoute(String? route) => switch (route) {
        'khatma' => Icons.menu_book_rounded,
        'charity' => Icons.volunteer_activism_rounded,
        'quran' => Icons.auto_stories_rounded,
        'hisn' => Icons.shield_moon_outlined,
        'prayer' => Icons.mosque_outlined,
        _ => Icons.notifications_none_rounded,
      };

  String _formatNoticeDate(DateTime dt) =>
      '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')} · ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  Widget _buildAdhanSettingsTab() {
    final voices = cloud.adhanVoices;
    final selectedVoice = voices.firstWhere(
      (v) => v.id == settings.muezzinId,
      orElse: () => voices.first,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        SatinCard(
          darkAccent: true,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AthrPalette.goldLight.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AthrPalette.goldLight.withValues(alpha: 0.45),
                      ),
                    ),
                    child: const Icon(
                      Icons.mosque_outlined,
                      color: AthrPalette.goldLight,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'إعدادات الأذان والمؤذن',
                          style: TextStyle(
                            color: AthrPalette.inkDark,
                            fontFamily: 'Amiri',
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${selectedVoice.name} · ${settings.adhanPlayMode == 'short' ? 'أذان مختصر' : 'أذان كامل'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AthrPalette.goldLight.withValues(alpha: 0.92),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SatinCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'تفعيل تنبيه الأذان لكل صلاة',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Text(
                    'اضغط للتبديل',
                    style: TextStyle(
                      fontSize: 11,
                      color: AthrPalette.goldDark.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final prayer in trackedPrayers)
                    Builder(
                      builder: (context) {
                        final enabled = settings.isPrayerAdhanEnabled(prayer);
                        return FilterChip(
                          selected: enabled,
                          showCheckmark: false,
                          avatar: Icon(
                            enabled
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_off_outlined,
                            size: 16,
                            color: enabled
                                ? AthrPalette.petroleumDeep
                                : AthrPalette.inkMutedLight,
                          ),
                          label: Text(
                            prayer,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: enabled ? AthrPalette.petroleumDeep : null,
                            ),
                          ),
                          selectedColor: AthrPalette.goldLight,
                          backgroundColor: AthrPalette.petroleum
                              .withValues(alpha: 0.08),
                          side: BorderSide(
                            color: enabled
                                ? AthrPalette.goldDark
                                : AthrPalette.gold.withValues(alpha: 0.25),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          onSelected: (v) async {
                            await settings.setPrayerAdhanEnabled(prayer, v);
                            await NotificationScheduler
                                .rescheduleFromCurrentSettings();
                            _refreshDiagnostics();
                          },
                        );
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Voice Selection, Offline Cache & Fajr Specialization
        SatinCard(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'صوت المؤذن',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_previewing)
                          OutlinedButton.icon(
                            onPressed: () async {
                              await PlatformBridge.stopAdhanPlayback();
                              if (mounted) setState(() => _previewing = false);
                            },
                            icon: const Icon(Icons.stop_rounded, size: 18),
                            label: const Text('إيقاف'),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: () async {
                              setState(() => _previewing = true);
                              await PlatformBridge.previewAdhanAudio(
                                audioPath: cloud.localAdhanPathFor(
                                  selectedVoice.id,
                                ),
                                muezzinId: selectedVoice.id,
                                playMode: settings.adhanPlayMode,
                              );
                            },
                            icon: const Icon(Icons.volume_up_outlined, size: 18),
                            label: const Text('معاينة'),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'full',
                      label: Text('أذان كامل'),
                    ),
                    ButtonSegment(
                      value: 'short',
                      label: Text('أذان مختصر'),
                    ),
                  ],
                  selected: {settings.adhanPlayMode},
                  onSelectionChanged: (s) async {
                    await settings.setAdhanPlayMode(s.first);
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                  },
                ),
                const SizedBox(height: 6),
                Text(
                  'يحترم التشغيل وضع الصامت وعدم الإزعاج في هاتفك تلقائيًا.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Divider(height: 20),
                DropdownButtonFormField<String>(
                  value: voices.any((v) => v.id == settings.muezzinId)
                      ? settings.muezzinId
                      : voices.first.id,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'اختر صوت المؤذن (${voices.length} مؤذنًا)',
                  ),
                  items: [
                    for (final v in voices)
                      DropdownMenuItem(
                        value: v.id,
                        child: Text(
                          v.isCachedOffline ? '${v.name} ✓' : v.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) async {
                    if (val == null) return;
                    await settings.setMuezzinId(val);
                    final chosen = voices.firstWhere(
                      (v) => v.id == val,
                      orElse: () => voices.first,
                    );
                    if (chosen.effectiveUrl.startsWith('https://') &&
                        !chosen.isCachedOffline) {
                      await cloud.downloadAdhanVoice(val, silent: false);
                    }
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                  },
                ),
                const SizedBox(height: 8),
                _selectedVoiceStatusTile(selectedVoice),
                const Divider(height: 20),
                DropdownButtonFormField<String>(
                  value: settings.fajrMuezzinId ?? '',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'مؤذن خاص لصلاة الفجر (اختياري)',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('نفس المؤذن العام'),
                    ),
                    for (final v in voices)
                      DropdownMenuItem(value: v.id, child: Text(v.name)),
                  ],
                  onChanged: (v) async {
                    await settings.setFajrMuezzinId(
                      v == null || v.isEmpty ? null : v,
                    );
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                  },
                ),
              ],
            ),
          ),
        const SizedBox(height: 10),

        // Reminders & Custom Times
        SatinCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Text(
                  'التذكيرات الذكية ومتابعة الصلاة',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              ListTile(
                title: const Text('التنبيه قبل الصلاة'),
                subtitle: Text(
                  settings.prePrayerMinutes == 0
                      ? 'معطّل'
                      : 'قبل الأذان بـ ${settings.prePrayerMinutes} دقيقة',
                ),
                trailing: DropdownButton<int>(
                  value: settings.prePrayerMinutes,
                  underline: const SizedBox.shrink(),
                  items: const [0, 5, 10, 15, 20, 30]
                      .map(
                        (m) => DropdownMenuItem(
                          value: m,
                          child: Text(m == 0 ? 'معطّل' : '$m د'),
                        ),
                      )
                      .toList(),
                  onChanged: (v) async {
                    if (v == null) return;
                    await settings.setPrePrayerMinutes(v);
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                  },
                ),
              ),
              SwitchListTile(
                title: const Text('متابعة الصلاة بعد الأذان (٣٠ دقيقة)'),
                subtitle: const Text(
                  'يسألك من الإشعار مباشرة: «هل صليت ولا لسة؟» باختياري «صليت الحمدلله» أو «لا لسة» للتذكير بعد ١٥ د دون فتح التطبيق',
                ),
                value: settings.postPrayerReminder,
                onChanged: (v) async {
                  await settings.setPostPrayerReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              SwitchListTile(
                title: const Text('تذكير قبل صلاة الفجر'),
                subtitle: Text(
                  'تذكير صوتي قبل أذان الفجر بـ ${settings.fajrVerseMinutes} دقيقة',
                ),
                value: settings.fajrVerseReminder,
                onChanged: (v) async {
                  await settings.setFajrVerseReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              if (settings.fajrVerseReminder)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      const Text('قبل الفجر بـ:', style: TextStyle(fontSize: 12.5)),
                      const SizedBox(width: 8),
                      DropdownButton<int>(
                        value: [5, 10, 15, 20, 30]
                                .contains(settings.fajrVerseMinutes)
                            ? settings.fajrVerseMinutes
                            : 15,
                        underline: const SizedBox.shrink(),
                        items: const [5, 10, 15, 20, 30]
                            .map((m) => DropdownMenuItem(value: m, child: Text('$m د')))
                            .toList(),
                        onChanged: (v) async {
                          if (v == null) return;
                          await settings.setFajrVerseReminder(true, minutes: v);
                          await NotificationScheduler.rescheduleFromCurrentSettings();
                        },
                      ),
                      const Spacer(),
                      OutlinedButton.icon(
                        onPressed: () async {
                          setState(() => _previewing = true);
                          await PlatformBridge.previewAdhanAudio(
                            audioPath: 'raw://fajr_tahajjud_qatami',
                            playMode: 'full',
                          );
                        },
                        icon: const Icon(Icons.volume_up_outlined, size: 16),
                        label: const Text('معاينة الآية', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  ),
                ),
              _timeReminderTile(
                title: 'تذكير قيام الليل والوتر',
                enabled: settings.nightPrayerReminder,
                time: settings.nightPrayerTime,
                onChanged: (v, picked) async {
                  await settings.setNightPrayerReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              if (settings.nightPrayerReminder)
                SwitchListTile(
                  dense: true,
                  title: const Text('حساب الثلث الأخير من الليل تلقائيًا'),
                  subtitle: const Text(
                    'يُحسب تلقائيًا بين المغرب والفجر حسب مدينتك',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: settings.nightPrayerAutoLastThird,
                  onChanged: (v) async {
                    await settings.setNightPrayerAutoLastThird(v);
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                  },
                ),
              const Divider(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'تذكير الصلاة على النبي ﷺ والأذكار الدورية',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final h in const [0, 1, 2, 3])
                          ChoiceChip(
                            label: Text(h == 0 ? 'معطّل' : 'كل $h س'),
                            selected: settings.salawatReminderHours == h,
                            onSelected: (_) async {
                              await settings.setSalawatReminderHours(h);
                              await NotificationScheduler
                                  .rescheduleFromCurrentSettings();
                            },
                          ),
                      ],
                    ),
                    if (settings.salawatReminderHours > 0)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text('تشغيل صوت لطيف مع تذكير الأذكار'),
                        value: settings.salawatPlaySound,
                        onChanged: (v) async {
                          await settings.setSalawatPlaySound(v);
                          await NotificationScheduler
                              .rescheduleFromCurrentSettings();
                        },
                      ),
                  ],
                ),
              ),
              const Divider(height: 12),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'الوضع الصامت التلقائي وقت الصلاة (في المسجد)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'يكتم الرنين بعد الأذان بدقيقتين ويعيده تلقائيًا بعد انتهاء الصلاة.',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(fontSize: 11.5),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final m in const [0, 15, 20, 30])
                          ChoiceChip(
                            label: Text(m == 0 ? 'معطّل' : '$m دقيقة'),
                            selected: settings.autoSilentMinutes == m,
                            onSelected: (_) async {
                              if (m > 0) {
                                final ok =
                                    await PlatformBridge.hasDndPolicyAccess();
                                if (!ok && mounted) {
                                  showAthrSnack(
                                    context,
                                    'يرجى السماح لتطبيق أثر بالتحكم في وضع عدم الإزعاج',
                                  );
                                  await PlatformBridge.openDndPolicySettings();
                                }
                              }
                              await settings.setAutoSilentMinutes(m);
                              await NotificationScheduler
                                  .rescheduleFromCurrentSettings();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 12),
              _timeReminderTile(
                title: 'تذكير الورد القرآني اليومي',
                enabled: settings.wirdReminderEnabled,
                time: settings.wirdReminderTime,
                onChanged: (v, picked) async {
                  await settings.setWirdReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              _timeReminderTile(
                title: 'تذكير أذكار الصباح',
                enabled: settings.morningAdhkarReminder,
                time: settings.morningAdhkarTime,
                onChanged: (v, picked) async {
                  await settings.setMorningAdhkarReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              _timeReminderTile(
                title: 'تذكير أذكار المساء',
                enabled: settings.eveningAdhkarReminder,
                time: settings.eveningAdhkarTime,
                onChanged: (v, picked) async {
                  await settings.setEveningAdhkarReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              _timeReminderTile(
                title: 'تذكير سورة الكهف يوم الجمعة',
                enabled: settings.fridayKahfReminder,
                time: settings.fridayKahfTime,
                onChanged: (v, picked) async {
                  await settings.setFridayKahfReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _selectedVoiceStatusTile(AdhanVoiceItem v) {
    final progress = cloud.downloadProgressFor(v.id);
    final isDownloading = progress != null;
    final hasRemote = v.effectiveUrl.startsWith('https://');
    final cached = v.isCachedOffline;
    final statusText = !hasRemote
        ? (v.attribution.isNotEmpty ? v.attribution : 'نغمة النظام المدمجة')
        : cached
            ? 'محمّل للاستماع دون إنترنت ✓'
            : 'سيتم التحميل أو استخدام نغمة النظام احتياطيًا';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                statusText,
                style: TextStyle(
                  fontSize: 12,
                  color: cached ? AthrPalette.success : null,
                  fontWeight: cached ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
            if (hasRemote && !isDownloading)
              TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                icon: Icon(
                  cached
                      ? Icons.delete_outline_rounded
                      : Icons.download_for_offline_outlined,
                  size: 18,
                  color: cached ? AthrPalette.danger : AthrPalette.petroleum,
                ),
                label: Text(
                  cached ? 'حذف النسخة' : 'تحميل الآن',
                  style: TextStyle(
                    fontSize: 12,
                    color: cached ? AthrPalette.danger : null,
                  ),
                ),
                onPressed: () async {
                  if (cached) {
                    await cloud.deleteLocalAdhanVoice(v.id);
                  } else {
                    final p =
                        await cloud.downloadAdhanVoice(v.id, silent: false);
                    if (mounted && p == null) {
                      showAthrSnack(context, 'تعذر تحميل ملف الأذان حاليًا');
                    }
                  }
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
          ],
        ),
        if (isDownloading)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: LinearProgressIndicator(value: progress),
          ),
      ],
    );
  }

  Widget _timeReminderTile({
    required String title,
    required bool enabled,
    required TimeOfDay time,
    required Future<void> Function(bool value, TimeOfDay? picked) onChanged,
  }) {
    return ListTile(
      title: Text(title),
      subtitle: InkWell(
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: time,
          );
          if (picked != null) {
            await onChanged(true, picked);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.access_time_rounded,
                size: 14,
                color: enabled ? AthrPalette.goldDark : Colors.grey,
              ),
              const SizedBox(width: 4),
              Text(
                enabled ? 'الساعة ${time.format(context)} (اضغط للتعديل)' : 'معطّل',
                style: TextStyle(
                  fontSize: 12.5,
                  color: enabled ? null : Theme.of(context).hintColor,
                ),
              ),
            ],
          ),
        ),
      ),
      trailing: Switch(
        value: enabled,
        onChanged: (v) async {
          TimeOfDay? picked;
          if (v && mounted) {
            picked = await showTimePicker(context: context, initialTime: time);
          }
          await onChanged(v, picked);
        },
      ),
    );
  }

  Widget _buildReadinessTab() {
    final chosenVoice = cloud.adhanVoices.firstWhere(
      (v) => v.id == settings.muezzinId,
      orElse: () => cloud.adhanVoices.first,
    );
    final audioReady =
        chosenVoice.effectiveUrl.isEmpty || chosenVoice.isCachedOffline;
    final checksPassed = (_diag.notificationsEnabled ? 1 : 0) +
        (_diag.exactAlarmAllowed ? 1 : 0) +
        (_diag.ignoringBatteryOptimizations ? 1 : 0) +
        (audioReady ? 1 : 0);

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
      children: [
        if (_loadingDiag) const LinearProgressIndicator(),
        SatinCard(
          darkAccent: true,
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AthrPalette.goldLight.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AthrPalette.goldLight.withValues(alpha: 0.5),
                  ),
                ),
                child: Center(
                  child: Text(
                    '$checksPassed/4',
                    style: const TextStyle(
                      color: AthrPalette.goldLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'جاهزية الأذان والتنبيهات الفورية',
                      style: TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 18.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      checksPassed == 4
                          ? 'جميع الأذونات والملفات جاهزة للعمل بدقة ✓'
                          : 'أكمل البنود المتبقية لضمان عدم تأخر الأذان',
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.8),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _diagTile(
          title: 'إذن الإشعارات (Android 13+ / 15)',
          ok: _diag.notificationsEnabled,
          subtitle: _diag.platformSupported
              ? (_diag.notificationsEnabled
                  ? 'مفعّل — التنبيهات ستظهر في وقتها'
                  : 'غير مفعّل — اضغط لمنح الإذن')
              : 'متاح على Android فقط',
          actionLabel: _diag.notificationsEnabled ? 'الإعدادات' : 'منح الإذن',
          onAction: () async {
            if (!_diag.notificationsEnabled) {
              await PlatformBridge.requestNotificationPermission();
            } else {
              await PlatformBridge.openNotificationSettings();
            }
            _refreshDiagnostics();
          },
        ),
        _diagTile(
          title: 'المنبهات الدقيقة (Exact Alarms)',
          ok: _diag.exactAlarmAllowed,
          subtitle: _diag.exactAlarmAllowed
              ? 'مسموح لجدولة الأذان بالدقيقة'
              : 'قد تتأخر التنبيهات في وضع السكون إذا لم يُمنح الإذن',
          actionLabel: 'فتح الإعداد',
          onAction: () async {
            await PlatformBridge.openExactAlarmSettings();
            _refreshDiagnostics();
          },
        ),
        _diagTile(
          title: 'استثناء توفير البطارية',
          ok: _diag.ignoringBatteryOptimizations,
          subtitle: _diag.ignoringBatteryOptimizations
              ? 'التطبيق مستثنى من قيود الخلفية'
              : 'قد توقف بعض الواجهات (Honor / Huawei / Xiaomi / Samsung) الأذان في الخلفية',
          actionLabel: 'استثناء الآن',
          onAction: () async {
            await PlatformBridge.openBatteryOptimizationSettings();
            _refreshDiagnostics();
          },
        ),
        _diagTile(
          title: 'جاهزية ملف صوت الأذان المختار',
          ok: audioReady,
          subtitle: audioReady
              ? 'المؤذن (${chosenVoice.name}) جاهز للعمل دون إنترنت'
              : 'صوت (${chosenVoice.name}) غير محمّل بعد وسيستخدم نغمة النظام احتياطيًا',
          actionLabel: audioReady ? 'متاح ✓' : 'تحميل الآن',
          onAction: () async {
            if (!audioReady) {
              await cloud.downloadAdhanVoice(chosenVoice.id, silent: false);
              await NotificationScheduler.rescheduleFromCurrentSettings();
            }
          },
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () async {
            final ok = await PlatformBridge.sendTestNotification(
              title: 'تنبيه تجريبي — أثر لا ينقطع',
              body: 'قناة الإشعارات تعمل بنجاح على جهازك.',
            );
            if (mounted) {
              showAthrSnack(
                context,
                ok
                    ? 'تم إرسال إشعار تجريبي إلى شريط الإشعارات'
                    : 'تعذر الإرسال — تأكد من تفعيل إذن الإشعارات',
              );
            }
          },
          icon: const Icon(Icons.notifications_active_outlined),
          label: const Text('إرسال إشعار تجريبي الآن'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await PlatformBridge.scheduleTestAdhanIn10s(
              audioPath: cloud.localAdhanPathFor(settings.muezzinId),
              muezzinId: settings.muezzinId,
              playMode: settings.adhanPlayMode,
            );
            if (mounted) {
              setState(() => _testCountdownActive = ok);
              showAthrSnack(
                context,
                ok
                    ? 'سيعمل أذان الاختبار بعد ١٠ ثوانٍ (يمكنك تصغير التطبيق للتجربة)'
                    : 'تعذر جدولة اختبار الأذان على هذا الجهاز',
              );
            }
          },
          icon: const Icon(Icons.play_circle_outline_rounded),
          label: const Text('اختبار الأذان الفعلي بعد ١٠ ثوانٍ'),
        ),
        if (_testCountdownActive) ...[
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () async {
              await PlatformBridge.stopAdhanPlayback();
              if (mounted) setState(() => _testCountdownActive = false);
            },
            icon: const Icon(Icons.stop_circle_outlined,
                color: AthrPalette.danger),
            label: const Text(
              'إيقاف أذان التجربة',
              style: TextStyle(color: AthrPalette.danger),
            ),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () async {
            final ok = await PlatformBridge.sendTestFollowupNotification(
              prayerName: 'الظهر',
            );
            if (mounted) {
              showAthrSnack(
                context,
                ok
                    ? 'وصل إشعار «هل صليت ولا لسة؟» بأزرار الاختيار المباشر في شريط الإشعارات'
                    : 'تعذر الإرسال — تأكد من تفعيل إذن الإشعارات',
              );
            }
          },
          icon: const Icon(Icons.fact_check_outlined),
          label: const Text('اختبار إشعار «هل صليت ولا لسة؟»'),
        ),
        const SizedBox(height: 12),
        Text(
          'تُجدول مواقيت الصلاة تلقائيًا عند كل فتح وتغيير إعداد وبعد إعادة تشغيل الجهاز.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _diagTile({
    required String title,
    required bool ok,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: SatinCard(
        padding: EdgeInsets.zero,
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          leading: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (ok ? AthrPalette.success : AthrPalette.warning)
                  .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              ok ? Icons.verified_rounded : Icons.warning_amber_rounded,
              color: ok ? AthrPalette.success : AthrPalette.warning,
            ),
          ),
          title:
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
          trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
        ),
      ),
    );
  }
}
