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
                channelId: 'athr_prayer_pre_post',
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
                channelId: 'athr_prayer_pre_post',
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
      }

      if (settings.nightPrayerReminder) {
        final t = DateTime(
          date.year,
          date.month,
          date.day,
          settings.nightPrayerTime.hour,
          settings.nightPrayerTime.minute,
        );
        if (t.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: t.millisecondsSinceEpoch,
              title: 'قيام الليل والوتر',
              body: 'ركعات في جوف الليل ودعاء لا يُرد',
              channelId: 'athr_prayer_pre_post',
              playSound: false,
            ),
          );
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
              title: 'سورة الكهف والصلاة على النبي ﷺ',
              body: 'نور ما بين الجمعتين — لا تنسَ قراءة سورة الكهف اليوم',
              channelId: 'athr_wird_hisn',
              playSound: false,
            ),
          );
        }
      }

    }

    return PlatformBridge.scheduleAlarms(specs);
  }
}

class NotificationsHubPage extends StatefulWidget {
  const NotificationsHubPage({super.key, this.initialTab = 0});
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
    return AnimatedBuilder(
      animation: Listenable.merge([settings, cloud]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('مركز التنبيهات والأذان'),
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: AthrPalette.goldLight,
            labelColor: AthrPalette.goldLight,
            unselectedLabelColor: AthrPalette.inkDark.withValues(alpha: 0.72),
            tabs: [
              Tab(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('الإشعارات'),
                    if (cloud.unreadInboxCount > 0) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AthrPalette.goldLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${cloud.unreadInboxCount}',
                          style: const TextStyle(
                            color: AthrPalette.petroleumDeep,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Tab(text: 'الأذان والتذكير'),
              const Tab(text: 'جاهزية التنبيهات'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            _buildNoticesTab(),
            _buildAdhanSettingsTab(),
            _buildReadinessTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticesTab() {
    final inbox = cloud.inbox;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'صندوق الوارد الشخصي',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            if (cloud.unreadInboxCount > 0)
              TextButton.icon(
                onPressed: () => cloud.markAllInboxRead(),
                icon: const Icon(Icons.done_all_rounded, size: 17),
                label: const Text('تحديد الكل كمقروء'),
              ),
          ],
        ),
        if (inbox.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.inbox_outlined),
              title: Text('صندوق الوارد فارغ حاليًا'),
              subtitle: Text('ستظهر هنا إشعارات الختمات وتنبيهات التطبيق'),
            ),
          )
        else
          for (final item in inbox.take(30))
            Card(
              child: ListTile(
                onTap: () => _openNoticeTarget(item),
                leading: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      backgroundColor: AthrPalette.petroleum.withValues(
                        alpha: item.read ? 0.08 : 0.16,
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
                    fontWeight: item.read ? FontWeight.normal : FontWeight.bold,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.body.isNotEmpty) Text(item.body),
                    const SizedBox(height: 2),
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
        const SizedBox(height: 18),
        const Text(
          'الإعلانات والتوجيهات العامة',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.cloud_off_outlined),
                  title: const Text('الإشعارات السحابية غير متصلة حاليًا'),
                  subtitle: Text(
                    initSnap.data ?? 'تعمل التنبيهات المحلية دون إنترنت.',
                  ),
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
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('لا يمكن عرض الإعلانات العامة حاليًا'),
                    ),
                  );
                }
                if (!snap.hasData) return const AthrSkeletonCard();
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.mark_email_read_outlined),
                      title: Text('لا توجد إعلانات منشورة حاليًا'),
                    ),
                  );
                }
                return Column(
                  children: docs.map((doc) {
                    final d = doc.data();
                    return Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.campaign_outlined,
                          color: AthrPalette.goldDark,
                        ),
                        title: Text(d['title'] as String? ?? 'إعلان'),
                        subtitle: Text(d['body'] as String? ?? ''),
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
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Text(
                  'تفعيل تنبيه الأذان لكل صلاة',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),
              for (final p in trackedPrayers)
                SwitchListTile(
                  title: Text(p),
                  value: settings.isPrayerAdhanEnabled(p),
                  onChanged: (v) async {
                    await settings.setPrayerAdhanEnabled(p, v);
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                    _refreshDiagnostics();
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Voice Selection, Offline Cache & Fajr Specialization
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'صوت المؤذن',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
                for (final v in voices) _voiceTile(v),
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
        ),
        const SizedBox(height: 10),

        // Reminders & Custom Times
        Card(
          child: Column(
            children: [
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
              _timeReminderTile(
                title: 'تذكير قيام الليل والوتر',
                enabled: settings.nightPrayerReminder,
                time: settings.nightPrayerTime,
                onChanged: (v, picked) async {
                  await settings.setNightPrayerReminder(v, time: picked);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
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

  Widget _voiceTile(AdhanVoiceItem v) {
    final progress = cloud.downloadProgressFor(v.id);
    final isDownloading = progress != null;
    final hasRemote = v.effectiveUrl.startsWith('https://');
    final cached = v.isCachedOffline;
    final statusText = !hasRemote
        ? (v.attribution.isNotEmpty ? v.attribution : 'نغمة النظام المدمجة')
        : cached
            ? 'محمّل للاستماع دون إنترنت ✓'
            : 'يستخدم نغمة النظام لحين التحميل';

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              value: v.id,
              groupValue: settings.muezzinId,
              title: Text(v.name, style: const TextStyle(fontSize: 14)),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(statusText, style: const TextStyle(fontSize: 11.5)),
                  if (isDownloading)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: LinearProgressIndicator(value: progress),
                    ),
                ],
              ),
              onChanged: (val) async {
                if (val == null) return;
                await settings.setMuezzinId(val);
                if (hasRemote && !cached) {
                  await cloud.downloadAdhanVoice(val, silent: false);
                }
                await NotificationScheduler.rescheduleFromCurrentSettings();
              },
            ),
          ),
          if (hasRemote && !isDownloading)
            IconButton(
              tooltip: cached ? 'حذف النسخة المحفوظة' : 'تحميل الآن',
              icon: Icon(
                cached
                    ? Icons.delete_outline_rounded
                    : Icons.download_for_offline_outlined,
                color: cached ? AthrPalette.success : AthrPalette.petroleum,
              ),
              onPressed: () async {
                if (cached) {
                  await cloud.deleteLocalAdhanVoice(v.id);
                } else {
                  final p = await cloud.downloadAdhanVoice(v.id, silent: false);
                  if (mounted && p == null) {
                    showAthrSnack(context, 'تعذر تحميل ملف الأذان حاليًا');
                  }
                }
                await NotificationScheduler.rescheduleFromCurrentSettings();
              },
            ),
        ],
      ),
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

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loadingDiag) const LinearProgressIndicator(),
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
    return Card(
      child: ListTile(
        leading: Icon(
          ok ? Icons.verified_rounded : Icons.warning_amber_rounded,
          color: ok ? AthrPalette.success : AthrPalette.warning,
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: TextButton(onPressed: onAction, child: Text(actionLabel)),
      ),
    );
  }
}
