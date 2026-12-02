import 'package:flutter/material.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import 'mushaf_reader.dart';

class DailyWirdPage extends StatefulWidget {
  const DailyWirdPage({super.key});

  @override
  State<DailyWirdPage> createState() => _DailyWirdPageState();
}

class _DailyWirdPageState extends State<DailyWirdPage> {
  final settings = AppSettingsController.instance;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final now = DateTime.now();
        final todayPages = settings.wirdPagesOn(now);
        final goal = settings.wirdGoalPages;
        final ratio = (todayPages / goal).clamp(0.0, 1.0);
        final weeklyPages = settings.wirdPagesRange(7, today: now);
        final monthlyPages = settings.wirdPagesRange(30, today: now);
        final streak = settings.wirdStreak(today: now);
        final scheme = Theme.of(context).colorScheme;

        return Scaffold(
          appBar: AppBar(title: const Text('وردك اليومي وإحصائياته')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SatinCard(
                  darkAccent: true,
                  padding: const EdgeInsets.all(20),
                  child: Row(
                    children: [
                      AnimatedProgressRing(
                        progress: ratio,
                        size: 92,
                        strokeWidth: 8,
                        trackColor: Colors.white.withValues(alpha: 0.16),
                        progressColor: AthrPalette.goldLight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$todayPages',
                              style: const TextStyle(
                                color: AthrPalette.inkDark,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'من $goal',
                              style: const TextStyle(
                                color: AthrPalette.goldLight,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              todayPages >= goal
                                  ? 'أتممت ورد اليوم، بارك الله لك'
                                  : 'متابعة الورد اليومي',
                              style: const TextStyle(
                                color: AthrPalette.goldLight,
                                fontFamily: 'Amiri',
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'آخر موضع: الصفحة ${settings.lastMushafPage} من 604',
                              style: const TextStyle(
                                color: AthrPalette.inkDark,
                                fontSize: 13.5,
                              ),
                            ),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AthrPalette.gold,
                                foregroundColor: AthrPalette.petroleumDeep,
                              ),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const MushafReader(resume: true),
                                ),
                              ),
                              icon: const Icon(Icons.menu_book_rounded, size: 18),
                              label: const Text('أكمل وردك الآن'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _statTile(context, 'سلسلة الأيام', '$streak يوم', Icons.local_fire_department_outlined),
                    const SizedBox(width: 10),
                    _statTile(context, 'آخر 7 أيام', '$weeklyPages صفحة', Icons.date_range_outlined),
                    const SizedBox(width: 10),
                    _statTile(context, 'آخر 30 يومًا', '$monthlyPages صفحة', Icons.calendar_month_outlined),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'تحديد الهدف اليومي (عدد الصفحات)',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'لا تُحسب الصفحة الواحدة مرتين في نفس اليوم',
                          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [2, 4, 10, 20].map((pages) {
                            final selected = goal == pages;
                            return ChoiceChip(
                              label: Text('$pages صفحات'),
                              selected: selected,
                              onSelected: (_) => settings.setWirdGoalPages(pages),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Text('هدف مخصص:'),
                            Expanded(
                              child: Slider(
                                value: goal.toDouble().clamp(1, 40),
                                min: 1,
                                max: 40,
                                divisions: 39,
                                label: '$goal صفحة',
                                onChanged: (v) =>
                                    settings.setWirdGoalPages(v.round()),
                              ),
                            ),
                            Text(
                              '$goal ص',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'سجل القراءة في آخر 7 أيام',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 128,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: List.generate(7, (idx) {
                              final date = now.subtract(Duration(days: 6 - idx));
                              final count = settings.wirdPagesOn(date);
                              final frac = (count / goal).clamp(0.08, 1.0);
                              final met = count >= goal;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        '$count',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: met
                                              ? AthrPalette.success
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      AnimatedContainer(
                                        duration: AthrDurations.medium,
                                        height: 70 * frac,
                                        width: 22,
                                        decoration: BoxDecoration(
                                          color: met
                                              ? AthrPalette.petroleum
                                              : AthrPalette.gold.withValues(alpha: 0.45),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        HijriDate.weekdayArabic(date).substring(0, 3),
                                        style: const TextStyle(fontSize: 10),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: SwitchListTile(
                    title: const Text('تذكير يومي بالورد'),
                    subtitle: Text(
                      settings.wirdReminderEnabled
                          ? 'يومياً الساعة ${settings.wirdReminderTime.format(context)}'
                          : 'تنبيه هادئ لقراءة وردك في وقت محدد',
                    ),
                    value: settings.wirdReminderEnabled,
                    onChanged: (v) async {
                      await settings.setWirdReminder(v);
                      if (v && context.mounted) {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: settings.wirdReminderTime,
                        );
                        if (picked != null) {
                          await settings.setWirdReminder(true, time: picked);
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statTile(
    BuildContext context,
    String label,
    String value,
    IconData icon,
  ) {
    return Expanded(
      child: SatinCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        child: Column(
          children: [
            Icon(icon, color: AthrPalette.goldDark, size: 22),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
