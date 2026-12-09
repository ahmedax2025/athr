import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import 'notifications.dart';

const trackedPrayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

String prayerDayKey(DateTime day) => dayKey(day);

class PrayerJournal {
  PrayerJournal(this.prefs);
  final SharedPreferences prefs;

  String _key(DateTime day, String prayer) =>
      'prayer_${prayerDayKey(day)}_$prayer';

  bool completed(DateTime day, String prayer) =>
      prefs.getBool(_key(day, prayer)) ?? false;

  Future<void> setCompleted(DateTime day, String prayer, bool value) async {
    if (!trackedPrayers.contains(prayer)) {
      throw ArgumentError.value(prayer, 'prayer');
    }
    await prefs.setBool(_key(day, prayer), value);
  }

  int count(DateTime day) =>
      trackedPrayers.where((p) => completed(day, p)).length;

  List<int> lastSevenDays(DateTime today) => List.generate(
        7,
        (i) => count(
          DateTime(today.year, today.month, today.day)
              .subtract(Duration(days: 6 - i)),
        ),
      );

  int perfectDaysInMonth(int year, int month) {
    final daysInMonth = DateUtils.getDaysInMonth(year, month);
    var total = 0;
    for (var d = 1; d <= daysInMonth; d++) {
      if (count(DateTime(year, month, d)) == 5) total++;
    }
    return total;
  }

  int totalInLastDays(DateTime today, int days) {
    var sum = 0;
    final base = DateTime(today.year, today.month, today.day);
    for (var i = 0; i < days; i++) {
      sum += count(base.subtract(Duration(days: i)));
    }
    return sum;
  }

  /// Consecutive days ending today (or yesterday if today not finished yet) with all 5 prayers completed.
  int perfectStreak(DateTime today) {
    var day = DateTime(today.year, today.month, today.day);
    if (count(day) < 5) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (streak < 365 && count(day) == 5) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

class PrayerTrackingPage extends StatefulWidget {
  const PrayerTrackingPage({super.key});

  @override
  State<PrayerTrackingPage> createState() => _PrayerTrackingPageState();
}

class _PrayerTrackingPageState extends State<PrayerTrackingPage>
    with WidgetsBindingObserver {
  final settings = AppSettingsController.instance;
  PrayerJournal? _journal;
  DateTime _selectedDay = DateTime.now();
  DateTime _calendarMonth =
      DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _init(reload: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _init({bool reload = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (reload) await prefs.reload();
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    if (mounted) setState(() => _journal = PrayerJournal(prefs));
  }

  Future<void> _togglePrayer(String prayer, bool next) async {
    final j = _journal;
    if (j == null) return;
    await j.setCompleted(_selectedDay, prayer, next);
    if (settings.hapticsEnabled) HapticFeedback.selectionClick();
    if (settings.soundEnabled) PlatformBridge.playFeedbackTone();
    if (mounted) setState(() {});
  }

  Future<void> _sendGentleReminder(String prayer) async {
    await PlatformBridge.sendTestNotification(
      title: 'تذكير لطيف بصلاة $prayer',
      body: 'تقبّل الله طاعتك — يمكنك تسجيل صلاتك بلمسة واحدة متى صليت.',
      channelId: 'athr_prayer_pre_alert',
    );
    if (mounted) {
      showAthrSnack(context, 'تم إرسال تذكير لطيف لصلاة $prayer');
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = _journal;
    final today = DateTime.now();
    final scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('متابعة الصلاة اليومية')),
        body: j == null
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Daily Completion Summary Ring Card
                    SatinCard(
                      darkAccent: true,
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 68,
                                height: 68,
                                child: CircularProgressIndicator(
                                  value: j.count(_selectedDay) / 5.0,
                                  strokeWidth: 7,
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.14),
                                  valueColor: const AlwaysStoppedAnimation(
                                    AthrPalette.goldLight,
                                  ),
                                ),
                              ),
                              Text(
                                '${j.count(_selectedDay)} / 5',
                                style: const TextStyle(
                                  color: AthrPalette.inkDark,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  j.count(_selectedDay) == 5
                                      ? 'تقبّل الله صلاتك وأدام خشوعك'
                                      : 'متابعة هادئة وملهمة لصلواتك',
                                  style: const TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontFamily: 'Amiri',
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${HijriDate.formatHijri(_selectedDay, adjustment: settings.hijriAdjustment)}\nمحفوظة محليًا بخصوصية تامة · الخمس فروض فقط',
                                  style: TextStyle(
                                    color: AthrPalette.inkDark
                                        .withValues(alpha: 0.84),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Weekly & Monthly Prayer + Wird Streak Analytics Card
                    Builder(
                      builder: (ctx) {
                        final pStreak = j.perfectStreak(today);
                        final weekPrayers = j.totalInLastDays(today, 7);
                        final monthPrayers = j.totalInLastDays(today, 30);
                        final wStreak = settings.wirdStreak(today: today);
                        final weekWird =
                            settings.wirdPagesRange(7, today: today);
                        final monthWird =
                            settings.wirdPagesRange(30, today: today);
                        return SatinCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.insights_rounded,
                                    color: AthrPalette.goldDark,
                                    size: 20,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'إحصائيات المواظبة (الصلوات والورد)',
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 19,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.local_fire_department_rounded,
                                      label: 'سلسلة الصلاة',
                                      value: '$pStreak يوم',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.calendar_view_week_rounded,
                                      label: 'آخر 7 أيام',
                                      value: '$weekPrayers/35',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.calendar_month_rounded,
                                      label: 'آخر 30 يوم',
                                      value: '$monthPrayers/150',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.auto_stories_rounded,
                                      label: 'سلسلة الورد',
                                      value: '$wStreak يوم',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.menu_book_rounded,
                                      label: 'ورد الأسبوع',
                                      value: '$weekWird ص',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _miniStatBox(
                                      ctx,
                                      icon: Icons.workspace_premium_rounded,
                                      label: 'ورد الشهر',
                                      value: '$monthWird ص',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 10),

                    // Fixed Follow-up Policy Card (on/off only)
                    Card(
                      child: SwitchListTile(
                        secondary: const Icon(
                          Icons.notifications_active_outlined,
                          color: AthrPalette.petroleum,
                        ),
                        title: const Text('متابعة الصلاة بعد الأذان (٣٠ دقيقة)'),
                        subtitle: const Text(
                          'إشعار يسألك «هل صليت ولا لسة؟» بأزرار «صليت الحمدلله» و«لا لسة» مباشرة من الإشعار دون فتح التطبيق.',
                          style: TextStyle(fontSize: 12),
                        ),
                        value: settings.postPrayerReminder,
                        onChanged: (v) async {
                          await settings.setPostPrayerReminder(v);
                          await NotificationScheduler
                              .rescheduleFromCurrentSettings();
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Day Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'اليوم السابق',
                          onPressed: () => setState(() {
                            _selectedDay = DateTime(
                              _selectedDay.year,
                              _selectedDay.month,
                              _selectedDay.day - 1,
                            );
                          }),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                        Text(
                          '${HijriDate.weekdayArabic(_selectedDay)} · ${prayerDayKey(_selectedDay)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        IconButton(
                          tooltip: 'اليوم التالي',
                          onPressed:
                              prayerDayKey(_selectedDay) == prayerDayKey(today)
                                  ? null
                                  : () => setState(() {
                                        _selectedDay = DateTime(
                                          _selectedDay.year,
                                          _selectedDay.month,
                                          _selectedDay.day + 1,
                                        );
                                      }),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // 5 Prayer Rows
                    for (final prayer in trackedPrayers) ...[
                      Builder(
                        builder: (context) {
                          final done = j.completed(_selectedDay, prayer);
                          return Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: done
                                        ? AthrPalette.petroleum
                                        : AthrPalette.gold
                                            .withValues(alpha: 0.18),
                                    child: Icon(
                                      done
                                          ? Icons.check_rounded
                                          : Icons.mosque_outlined,
                                      color: done
                                          ? AthrPalette.goldLight
                                          : AthrPalette.petroleum,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          prayer,
                                          style: const TextStyle(
                                            fontFamily: 'Amiri',
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          done
                                              ? 'صليت الحمد لله'
                                              : 'في انتظار التسجيل',
                                          style: TextStyle(
                                            color: done
                                                ? AthrPalette.success
                                                : scheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'إرسال تذكير لطيف الآن',
                                    onPressed: () =>
                                        _sendGentleReminder(prayer),
                                    icon: const Icon(
                                      Icons.notifications_none_rounded,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: done
                                          ? AthrPalette.success
                                          : AthrPalette.petroleum,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                    ),
                                    onPressed: () =>
                                        _togglePrayer(prayer, !done),
                                    child: Text(
                                      done ? 'تمت ✓' : 'صليت الحمد لله',
                                      style: const TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Weekly Summary
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ملخص الأسبوع الأخير',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: List.generate(7, (i) {
                                final date =
                                    today.subtract(Duration(days: 6 - i));
                                final c = j.count(date);
                                return Expanded(
                                  child: Column(
                                    children: [
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: c == 5
                                              ? AthrPalette.petroleum
                                              : c > 0
                                                  ? AthrPalette.gold
                                                      .withValues(alpha: 0.35)
                                                  : scheme.outline
                                                      .withValues(alpha: 0.2),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '$c',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              color: c == 5
                                                  ? AthrPalette.goldLight
                                                  : scheme.onSurface,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        HijriDate.weekdayArabic(date)
                                            .substring(0, 3),
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Monthly Calendar
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                IconButton(
                                  onPressed: () => setState(() {
                                    _calendarMonth = DateTime(
                                      _calendarMonth.year,
                                      _calendarMonth.month - 1,
                                    );
                                  }),
                                  icon:
                                      const Icon(Icons.chevron_right_rounded),
                                ),
                                Flexible(
                                  child: Text(
                                    '${HijriDate.gregorianMonthNames[_calendarMonth.month - 1]} ${_calendarMonth.year} · مكتملة 5/5: ${j.perfectDaysInMonth(_calendarMonth.year, _calendarMonth.month)} يوم',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => setState(() {
                                    _calendarMonth = DateTime(
                                      _calendarMonth.year,
                                      _calendarMonth.month + 1,
                                    );
                                  }),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _buildMonthGrid(context, j),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildMonthGrid(BuildContext context, PrayerJournal journal) {
    final daysCount = DateUtils.getDaysInMonth(
      _calendarMonth.year,
      _calendarMonth.month,
    );
    final scheme = Theme.of(context).colorScheme;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: daysCount,
      itemBuilder: (context, idx) {
        final day = DateTime(_calendarMonth.year, _calendarMonth.month, idx + 1);
        final count = journal.count(day);
        final selected = prayerDayKey(day) == prayerDayKey(_selectedDay);
        final bg = count == 5
            ? AthrPalette.petroleum
            : count > 0
                ? AthrPalette.gold.withValues(alpha: 0.28)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.4);
        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _selectedDay = day),
          child: Container(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? AthrPalette.goldDark : Colors.transparent,
                width: selected ? 1.8 : 0,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${idx + 1}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: count == 5 ? AthrPalette.inkDark : scheme.onSurface,
                  ),
                ),
                if (count > 0 && count < 5)
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 9,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _miniStatBox(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? AthrPalette.petroleumDeep.withValues(alpha: 0.55)
            : AthrPalette.gold.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AthrPalette.gold.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 18,
            color: isDark ? AthrPalette.goldLight : AthrPalette.petroleum,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 10.5,
                ),
          ),
        ],
      ),
    );
  }
}
