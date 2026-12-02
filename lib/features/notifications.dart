import 'package:adhan/adhan.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';
import 'prayer.dart';
import 'prayer_tracking.dart';

class NotificationScheduler {
  const NotificationScheduler._();

  static Future<int> rescheduleFromCurrentSettings() async {
    if (!PlatformBridge.isAndroid) return 0;
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettingsController.instance;
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);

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

    for (var dayOffset = 0; dayOffset < 3; dayOffset++) {
      final date = now.add(Duration(days: dayOffset));
      final pt = PrayerTimes(coords, DateComponents.from(date), params);
      final map = <(String, DateTime)>[
        ('الفجر', pt.fajr),
        ('الظهر', pt.dhuhr),
        ('العصر', pt.asr),
        ('المغرب', pt.maghrib),
        ('العشاء', pt.isha),
      ];

      for (final (name, time) in map) {
        if (settings.isPrayerAdhanEnabled(name) && time.isAfter(now)) {
          specs.add(
            ScheduledAlarmSpec(
              id: idSeq++,
              triggerAtMillis: time.millisecondsSinceEpoch,
              title: 'حان الآن موعد صلاة $name',
              body: 'حيّ على الصلاة · أثر لا ينقطع',
              channelId: 'athr_prayer_adhan',
              playSound: true,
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
                playSound: false,
              ),
            );
          }
        }
        if (settings.postPrayerReminder) {
          final postTime = time.add(const Duration(minutes: 30));
          if (postTime.isAfter(now)) {
            specs.add(
              ScheduledAlarmSpec(
                id: idSeq++,
                triggerAtMillis: postTime.millisecondsSinceEpoch,
                title: 'هل أدّيت صلاة $name؟',
                body: 'تذكير لطيف لمتابعة صلاتك اليومية',
                channelId: 'athr_prayer_pre_post',
                playSound: false,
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
        final t = pt.fajr.add(const Duration(minutes: 25));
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
        final t = pt.asr.add(const Duration(minutes: 25));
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
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 3, vsync: this, initialIndex: widget.initialTab);
  final settings = AppSettingsController.instance;
  AndroidDiagnosticsStatus _diag = AndroidDiagnosticsStatus.unsupported();
  bool _loadingDiag = true;

  @override
  void initState() {
    super.initState();
    _refreshDiagnostics();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _refreshDiagnostics() async {
    setState(() => _loadingDiag = true);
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
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('مركز التنبيهات والأذان'),
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: AthrPalette.goldLight,
            labelColor: AthrPalette.goldLight,
            unselectedLabelColor: AthrPalette.inkDark.withValues(alpha: 0.72),
            tabs: const [
              Tab(text: 'الإشعارات'),
              Tab(text: 'الأذان والتذكير'),
              Tab(text: 'التشخيص'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabs,
          children: [
            _buildNoticesTab(),
            _buildAdhanSettingsTab(),
            _buildDiagnosticsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildNoticesTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SatinCard(
          darkAccent: true,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: AthrPalette.goldLight,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'حالة التنبيهات المحلية',
                      style: TextStyle(
                        color: AthrPalette.goldLight,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      _diag.platformSupported
                          ? 'مجدول حاليًا ${_diag.scheduledCount} تنبيه قادم للصلاة والورد والأذكار'
                          : 'التنبيهات المجدولة تعمل على جهاز Android الفعلي',
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'الإشعارات العامة والتوجيهات',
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
                      title: Text('لا يمكن عرض الإشعارات العامة حاليًا'),
                    ),
                  );
                }
                if (!snap.hasData) return const AthrSkeletonCard();
                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Card(
                    child: ListTile(
                      leading: Icon(Icons.mark_email_read_outlined),
                      title: Text('لا توجد إشعارات منشورة حاليًا'),
                      subtitle: Text('ستظهر هنا إشعارات الإدارة والختمات عند نشرها'),
                    ),
                  );
                }
                return Column(
                  children: docs.map((doc) {
                    final d = doc.data();
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.campaign_outlined,
                            color: AthrPalette.goldDark),
                        title: Text(d['title'] as String? ?? 'إشعار'),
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

  Widget _buildAdhanSettingsTab() {
    const muezzins = <({String id, String name, String note})>[
      (id: 'system', name: 'نغمة النظام الافتراضية', note: 'جاهزة محليًا على الجهاز'),
      (
        id: 'afasy',
        name: 'مشاري راشد العفاسي',
        note: 'ملف الأذان الكامل غير مرفق حاليًا — يستخدم صوت النظام عند الأذان',
      ),
      (
        id: 'makkah',
        name: 'أذان الحرم المكي',
        note: 'ملف الأذان الكامل غير مرفق حاليًا — يستخدم صوت النظام عند الأذان',
      ),
      (
        id: 'minshawi',
        name: 'محمد صديق المنشاوي',
        note: 'يتطلب ملفًا صوتيًا مرخصًا — يعمل بنغمة النظام حاليًا',
      ),
    ];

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
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await PlatformBridge.playFeedbackTone(
                          kind: 'adhan_preview',
                        );
                        if (mounted) {
                          showAthrSnack(context, 'تمت معاينة نغمة التنبيه');
                        }
                      },
                      icon: const Icon(Icons.volume_up_outlined, size: 18),
                      label: const Text('معاينة'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final m in muezzins)
                  RadioListTile<String>(
                    value: m.id,
                    groupValue: settings.muezzinId,
                    title: Text(m.name),
                    subtitle: Text(m.note, style: const TextStyle(fontSize: 11.5)),
                    onChanged: (v) {
                      if (v != null) settings.setMuezzinId(v);
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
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
                title: const Text('تذكير بعد الصلاة (30 دقيقة)'),
                subtitle: const Text('تذكير لطيف لتسجيل صلاتك'),
                value: settings.postPrayerReminder,
                onChanged: (v) async {
                  await settings.setPostPrayerReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              SwitchListTile(
                title: const Text('تذكير قيام الليل'),
                subtitle: Text(
                  settings.nightPrayerReminder
                      ? 'الساعة ${settings.nightPrayerTime.format(context)}'
                      : 'معطّل',
                ),
                value: settings.nightPrayerReminder,
                onChanged: (v) async {
                  final initialTime = settings.nightPrayerTime;
                  await settings.setNightPrayerReminder(v);
                  if (v && mounted) {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: initialTime,
                    );
                    if (picked != null) {
                      await settings.setNightPrayerReminder(true, time: picked);
                    }
                  }
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              SwitchListTile(
                title: const Text('تذكير الورد اليومي'),
                subtitle: Text(
                  settings.wirdReminderEnabled
                      ? 'الساعة ${settings.wirdReminderTime.format(context)}'
                      : 'معطّل',
                ),
                value: settings.wirdReminderEnabled,
                onChanged: (v) async {
                  await settings.setWirdReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              SwitchListTile(
                title: const Text('تذكير أذكار الصباح'),
                value: settings.morningAdhkarReminder,
                onChanged: (v) async {
                  await settings.setMorningAdhkarReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
              SwitchListTile(
                title: const Text('تذكير أذكار المساء'),
                value: settings.eveningAdhkarReminder,
                onChanged: (v) async {
                  await settings.setEveningAdhkarReminder(v);
                  await NotificationScheduler.rescheduleFromCurrentSettings();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDiagnosticsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_loadingDiag) const LinearProgressIndicator(),
        _diagTile(
          title: 'إذن الإشعارات (Android 13+ / 15)',
          ok: _diag.notificationsEnabled,
          subtitle: _diag.platformSupported
              ? (_diag.notificationsEnabled ? 'مفعّل' : 'غير مفعّل')
              : 'متاح على Android فقط',
          actionLabel: _diag.notificationsEnabled ? 'الإعدادات' : 'طلب الإذن',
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
              ? 'مسموح لجدولة مواقيت الصلاة بدقة'
              : 'قد تتأخر التنبيهات في وضع السكون إذا لم يُمنح الإذن',
          actionLabel: 'فتح الإعداد',
          onAction: () async {
            await PlatformBridge.openExactAlarmSettings();
            _refreshDiagnostics();
          },
        ),
        _diagTile(
          title: 'استثناء تحسين البطارية',
          ok: _diag.ignoringBatteryOptimizations,
          subtitle: _diag.ignoringBatteryOptimizations
              ? 'التطبيق مستثنى من قيود الخلفية'
              : 'تُقيّد بعض واجهات الشركات (مثل Honor / Huawei / Xiaomi) التنبيهات في الخلفية',
          actionLabel: 'إدارة البطارية',
          onAction: () async {
            await PlatformBridge.openBatteryOptimizationSettings();
            _refreshDiagnostics();
          },
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.alarm_on_outlined),
            title: const Text('التنبيهات المجدولة حاليًا'),
            subtitle: Text('عدد المنبهات النشطة: ${_diag.scheduledCount}'),
            trailing: FilledButton(
              onPressed: () async {
                final n =
                    await NotificationScheduler.rescheduleFromCurrentSettings();
                await _refreshDiagnostics();
                if (mounted) {
                  showAthrSnack(context, 'تمت إعادة جدولة $n تنبيه');
                }
              },
              child: const Text('تحديث الجدولة'),
            ),
          ),
        ),
        const SizedBox(height: 12),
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
                    : 'تعذر الإرسال على هذه المنصة أو لم يُمنح إذن الإشعارات',
              );
            }
          },
          icon: const Icon(Icons.send_rounded),
          label: const Text('إرسال تنبيه تجريبي الآن'),
        ),
        const SizedBox(height: 12),
        Text(
          'ملاحظة شفافة: يعمل التطبيق بأعلى دقة تسمح بها صلاحيات النظام، مع إعادة جدولة التنبيهات تلقائيًا عند إعادة تشغيل الهاتف أو تغير المنطقة الزمنية، غير أن قيود الشركة المصنعة للهاتف قد تؤثر على الخلفية ما لم يُستثنَ التطبيق من توفير الطاقة.',
          style: Theme.of(context).textTheme.bodySmall,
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
