import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import 'charity.dart';
import 'mushaf_reader.dart';
import 'tasbih.dart';

/// Luxury Post-Adhan Dua Sheet shown automatically after Adhan or on demand.
Future<void> showPostAdhanDuaSheet(
  BuildContext context, {
  String? prayerTitle,
}) async {
  const dua =
      'اللَّهُمَّ رَبَّ هَٰذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، '
      'آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ.';
  const hadithNote =
      'قال رسول الله ﷺ: «مَنْ قَالَ حِينَ يَسْمَعُ النِّدَاءَ ... حَلَّتْ لَهُ شَفَاعَتِي يَوْمَ الْقِيَامَةِ» — رواه البخاري';

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 18),
      child: SatinCard(
        darkAccent: true,
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  color: AthrPalette.gold.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AthrPalette.goldLight.withValues(alpha: 0.65),
                  ),
                ),
                child: Text(
                  prayerTitle != null && prayerTitle.isNotEmpty
                      ? '✦ دعاء بعد $prayerTitle ✦'
                      : '✦ دعاء ما بعد الأذان ✦',
                  style: const TextStyle(
                    color: AthrPalette.goldLight,
                    fontFamily: 'Amiri',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AthrPalette.goldLight.withValues(alpha: 0.55),
                  width: 1.2,
                ),
              ),
              child: const Text(
                dua,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AthrPalette.inkDark,
                  fontFamily: 'Amiri',
                  fontSize: 22.5,
                  fontWeight: FontWeight.bold,
                  height: 1.9,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hadithNote,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AthrPalette.goldLight.withValues(alpha: 0.9),
                fontSize: 12,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AthrPalette.gold,
                      foregroundColor: AthrPalette.petroleumDeep,
                    ),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.pop(ctx);
                      if (context.mounted) {
                        showAthrSnack(context, 'اللهم آمين · تقبّل الله منك');
                      }
                    },
                    icon: const Icon(Icons.favorite_rounded, size: 18),
                    label: const Text(
                      'آمين',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'نسخ الدعاء',
                  style: IconButton.styleFrom(
                    foregroundColor: AthrPalette.goldLight,
                    side: BorderSide(
                      color: AthrPalette.goldLight.withValues(alpha: 0.55),
                    ),
                  ),
                  onPressed: () {
                    Clipboard.setData(const ClipboardData(text: dua));
                    Navigator.pop(ctx);
                    if (context.mounted) {
                      showAthrSnack(context, 'تم نسخ دعاء ما بعد الأذان');
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                ),
                const SizedBox(width: 4),
                IconButton.outlined(
                  tooltip: 'مشاركة الدعاء',
                  style: IconButton.styleFrom(
                    foregroundColor: AthrPalette.goldLight,
                    side: BorderSide(
                      color: AthrPalette.goldLight.withValues(alpha: 0.55),
                    ),
                  ),
                  onPressed: () => PlatformBridge.shareText(
                    'دعاء ما بعد الأذان:\n$dua\n— تطبيق أثر لا ينقطع',
                  ),
                  icon: const Icon(Icons.share_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Interactive Friday Sunnah Checklist Page.
class FridaySunnahPage extends StatefulWidget {
  const FridaySunnahPage({super.key});

  @override
  State<FridaySunnahPage> createState() => _FridaySunnahPageState();
}

class _FridaySunnahPageState extends State<FridaySunnahPage> {
  static const _items = <(String id, String title, String subtitle)>[
    (
      'ghusl',
      'الغسل والتطيب ولبس أحسن الثياب',
      'سنة مؤكدة يوم الجمعة قبل الذهاب إلى الصلاة',
    ),
    (
      'early',
      'التبكير إلى المسجد والإنصات للخطبة',
      'من راح في الساعة الأولى فكأنما قرّب بدنة',
    ),
    (
      'kahf',
      'قراءة سورة الكهف',
      'أضاء له من النور ما بين الجمعتين',
    ),
    (
      'salawat',
      'الإكثار من الصلاة على النبي ﷺ',
      'أكثروا عليّ من الصلاة يوم الجمعة وليلة الجمعة',
    ),
    (
      'dua_hour',
      'تحري ساعة الاستجابة قبل المغرب',
      'ساعة لا يوافقها عبد مسلم يسأل الله شيئًا إلا أعطاه إياه',
    ),
    (
      'deceased',
      'الدعاء للوالدين وأموات المسلمين',
      'اللهم اغفر لعبدالوكيل عبدالسيد محمد ولجميع موتى المسلمين',
    ),
  ];

  final Set<String> _done = {};
  bool _loading = true;

  String get _weekKey {
    final now = DateTime.now();
    // Group by current week (Friday-based)
    final diffToFri = (now.weekday - DateTime.friday) % 7;
    final fri = now.subtract(Duration(days: diffToFri));
    return 'friday_sunnah_${dayKey(fri)}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_weekKey) ?? const [];
    if (mounted) {
      setState(() {
        _done
          ..clear()
          ..addAll(saved);
        _loading = false;
      });
    }
  }

  Future<void> _toggle(String id) async {
    HapticFeedback.selectionClick();
    setState(() {
      if (_done.contains(id)) {
        _done.remove(id);
      } else {
        _done.add(id);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_weekKey, _done.toList());
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _done.length / _items.length;
    return Scaffold(
      appBar: AppBar(title: const Text('سنن يوم الجمعة المبارك')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SatinCard(
                    darkAccent: true,
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        AnimatedProgressRing(
                          progress: ratio,
                          size: 74,
                          strokeWidth: 7,
                          trackColor: Colors.white.withValues(alpha: 0.16),
                          progressColor: AthrPalette.goldLight,
                          child: Text(
                            '${_done.length}/${_items.length}',
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'جمعة مباركة · سنن النور',
                                style: TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontFamily: 'Amiri',
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _done.length == _items.length
                                    ? 'أتممت جميع سنن الجمعة، تقبّل الله منك!'
                                    : 'تابع سنن الجمعة خطوة بخطوة بلمسة واحدة.',
                                style: TextStyle(
                                  color: AthrPalette.inkDark
                                      .withValues(alpha: 0.88),
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final item in _items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SatinCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        onTap: () => _toggle(item.$1),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _done.contains(item.$1),
                              activeColor: AthrPalette.goldDark,
                              onChanged: (_) => _toggle(item.$1),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.$2,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14.5,
                                      decoration: _done.contains(item.$1)
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    item.$3,
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            if (item.$1 == 'kahf')
                              TextButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => const MushafReader(
                                      initialPage: 293,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.menu_book_rounded,
                                    size: 16),
                                label: const Text('اقرأ'),
                              ),
                            if (item.$1 == 'salawat')
                              TextButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => const TasbihPage(),
                                  ),
                                ),
                                icon: const Icon(Icons.touch_app_rounded,
                                    size: 16),
                                label: const Text('سبّح'),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// Simple & accurate Zakat Calculator (Cash, Gold, Silver minus Debts).
class ZakatCalculatorPage extends StatefulWidget {
  const ZakatCalculatorPage({super.key});

  @override
  State<ZakatCalculatorPage> createState() => _ZakatCalculatorPageState();
}

class _ZakatCalculatorPageState extends State<ZakatCalculatorPage> {
  final _cashCtrl = TextEditingController();
  final _goldGramsCtrl = TextEditingController();
  final _goldPriceCtrl = TextEditingController(text: '4200');
  final _silverGramsCtrl = TextEditingController();
  final _silverPriceCtrl = TextEditingController(text: '55');
  final _debtsCtrl = TextEditingController();

  @override
  void dispose() {
    _cashCtrl.dispose();
    _goldGramsCtrl.dispose();
    _goldPriceCtrl.dispose();
    _silverGramsCtrl.dispose();
    _silverPriceCtrl.dispose();
    _debtsCtrl.dispose();
    super.dispose();
  }

  double _val(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '')) ?? 0.0;

  @override
  Widget build(BuildContext context) {
    final cash = _val(_cashCtrl);
    final goldGrams = _val(_goldGramsCtrl);
    final goldPrice = _val(_goldPriceCtrl);
    final silverGrams = _val(_silverGramsCtrl);
    final silverPrice = _val(_silverPriceCtrl);
    final debts = _val(_debtsCtrl);

    final totalAssets =
        cash + (goldGrams * goldPrice) + (silverGrams * silverPrice);
    final netZakatable = (totalAssets - debts).clamp(0.0, double.infinity);
    final nisabGold = 85.0 * (goldPrice > 0 ? goldPrice : 4200.0);
    final reachedNisab = netZakatable >= nisabGold && netZakatable > 0;
    final zakatDue = reachedNisab ? netZakatable * 0.025 : 0.0;

    return Scaffold(
      appBar: AppBar(title: const Text('حاسبة الزكاة والصدقة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'مقدار الزكاة المستحقة (2.5%)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AthrPalette.goldLight,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${zakatDue.toStringAsFixed(2)} ج.م',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AthrPalette.inkDark,
                      fontSize: 30,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: (reachedNisab
                                ? AthrPalette.success
                                : AthrPalette.gold)
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        reachedNisab
                            ? 'بلغ النصاب (85 جم ذهب ≈ ${nisabGold.toStringAsFixed(0)} ج.م) ✓'
                            : 'النصاب: 85 جم ذهب عيار 24 (≈ ${nisabGold.toStringAsFixed(0)} ج.م)',
                        style: const TextStyle(
                          color: AthrPalette.goldLight,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SatinCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _numField(_cashCtrl, 'المدخرات والنقد والودائع (ج.م)'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _numField(_goldGramsCtrl, 'الذهب (بالجرام)'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _numField(_goldPriceCtrl, 'سعر الجرام (ج.م)'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _numField(_silverGramsCtrl, 'الفضة (بالجرام)'),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _numField(_silverPriceCtrl, 'سعر الجرام (ج.م)'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _numField(_debtsCtrl, 'الديون والالتزامات الحالية (تُخصم)'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const CharityPage()),
              ),
              icon: const Icon(Icons.volunteer_activism_rounded),
              label: const Text('ساهم بزكاتك أو صدقتك في «فك كرب»'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _numField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
      ),
    );
  }
}

/// Personal Quran Khatma Planner (15 / 30 / 60 days) synced with Daily Wird.
class PersonalKhatmaPlanPage extends StatefulWidget {
  const PersonalKhatmaPlanPage({super.key});

  @override
  State<PersonalKhatmaPlanPage> createState() => _PersonalKhatmaPlanPageState();
}

class _PersonalKhatmaPlanPageState extends State<PersonalKhatmaPlanPage> {
  final settings = AppSettingsController.instance;
  late int _days;

  @override
  void initState() {
    super.initState();
    _days = settings.personalKhatmaDays;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        const totalPages = 604;
        final currentPage = settings.lastMushafPage.clamp(1, totalPages);
        final remainingPages = (totalPages - currentPage).clamp(0, totalPages);
        final pagesPerDay = (totalPages / _days).ceil().clamp(1, totalPages);
        final pagesPerPrayer = (pagesPerDay / 5).ceil().clamp(1, 50);
        final progress = (currentPage / totalPages).clamp(0.0, 1.0);
        final estDaysLeft = (remainingPages / pagesPerDay).ceil();
        final finishDate = DateTime.now().add(Duration(days: estDaysLeft));

        return Scaffold(
          appBar: AppBar(title: const Text('خطة ختم القرآن الفردية')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SatinCard(
                  darkAccent: true,
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      AnimatedProgressRing(
                        progress: progress,
                        size: 86,
                        strokeWidth: 8,
                        trackColor: Colors.white.withValues(alpha: 0.16),
                        progressColor: AthrPalette.goldLight,
                        child: Text(
                          '${(progress * 100).round()}%',
                          style: const TextStyle(
                            color: AthrPalette.inkDark,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'ختمة في $_days يوم',
                              style: const TextStyle(
                                color: AthrPalette.goldLight,
                                fontFamily: 'Amiri',
                                fontSize: 23,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'وصلت إلى الصفحة $currentPage من 604\n'
                              'متبقي $remainingPages صفحة (≈ $estDaysLeft يوم)',
                              style: TextStyle(
                                color:
                                    AthrPalette.inkDark.withValues(alpha: 0.9),
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SatinCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'اختر مدة الختمة المناسبة لك',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final d in const [15, 30, 45, 60])
                            ChoiceChip(
                              label: Text('ختم في $d يوم'),
                              selected: _days == d,
                              onSelected: (_) => setState(() => _days = d),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Slider(
                        value: _days.toDouble().clamp(7, 120),
                        min: 7,
                        max: 120,
                        divisions: 113,
                        label: '$_days يوم',
                        onChanged: (v) => setState(() => _days = v.round()),
                      ),
                      const Divider(height: 20),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.menu_book_rounded,
                            color: AthrPalette.goldDark),
                        title: Text('وردك اليومي المطلوب: $pagesPerDay صفحة'),
                        subtitle: Text(
                          'بمعدل ~$pagesPerPrayer صفحات بعد كل صلاة مفروضة',
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.event_available_rounded,
                            color: AthrPalette.goldDark),
                        title: Text(
                          'تاريخ الإتمام المتوقع: ${HijriDate.formatGregorian(finishDate)}',
                        ),
                        subtitle: Text(HijriDate.formatHijri(finishDate)),
                      ),
                      const SizedBox(height: 10),
                      FilledButton.icon(
                        onPressed: () async {
                          await settings.setPersonalKhatmaDays(_days);
                          await settings.setWirdGoalPages(pagesPerDay);
                          if (context.mounted) {
                            showAthrSnack(
                              context,
                              'تم اعتماد خطة $_days يوم ($pagesPerDay صفحة يوميًا)',
                            );
                          }
                        },
                        icon: const Icon(Icons.check_circle_rounded),
                        label: const Text('اعتماد الخطة كورد يومي'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const MushafReader(resume: true),
                          ),
                        ),
                        icon: const Icon(Icons.auto_stories_rounded),
                        label: const Text('أكمل القراءة من المصحف الآن'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
