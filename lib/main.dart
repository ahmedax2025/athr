import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'features/prayer.dart';
import 'features/khatma.dart';
import 'features/hisn.dart';
import 'features/mushaf_reader.dart';

const emerald = Color(0xFF263B49);
const green = Color(0xFF597480);
const gold = Color(0xFFA9B8BD);
const cream = Color(0xFFFAF8F3);

void main() => runApp(const AthrApp());

class AthrApp extends StatelessWidget {
  const AthrApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'أثر لا ينقطع',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: emerald,
          fontFamily: 'Cairo',
          colorScheme: ColorScheme.fromSeed(seedColor: green, brightness: Brightness.dark,
            primary: gold, surface: green)),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl, child: child!),
        home: const MemorialGate(),
      );
}

class MemorialGate extends StatefulWidget {
  const MemorialGate({super.key});

  @override
  State<MemorialGate> createState() => _MemorialGateState();
}

class _MemorialGateState extends State<MemorialGate> {
  bool? showWelcome;
  int prayers = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => showWelcome = prefs.getBool('show_memorial') ?? true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (showWelcome == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!showWelcome!) return const HomePage();
    const heading = TextStyle(color: gold, fontFamily: 'Amiri',
      fontWeight: FontWeight.bold);
    return Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, bounds) =>
      Center(child: FittedBox(fit: BoxFit.scaleDown,
        child: SizedBox(width: 390, height: 1020,
          child: Column(children: [
            const SizedBox(height: 14),
            const Align(alignment: Alignment.centerLeft,
              child: Padding(padding: EdgeInsets.only(left: 28),
                child: Icon(Icons.brightness_5_outlined, color: gold, size: 25))),
            const SizedBox(height: 10),
            const Icon(Icons.auto_awesome, color: gold, size: 29),
            const Text('أَثَرٌ لَا يَنْقَطِعُ', style: TextStyle(color: gold,
              fontFamily: 'Amiri', fontSize: 31, fontWeight: FontWeight.bold)),
            const Text('ذِكْرَى طَيِّبَةٌ، وَدُعَاءٌ لَا يَنْقَطِعُ',
              style: TextStyle(color: cream, fontSize: 12)),
            const SizedBox(height: 12),
            Container(width: 360, height: 315,
              decoration: BoxDecoration(color: const Color(0xFF354E5B),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: gold, width: 1),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .26),
                  blurRadius: 22, offset: const Offset(0, 10))]),
              child: Center(child: ClipRRect(borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/memorial/father.webp',
                  width: 270, height: 305, fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.favorite_border,
                    color: gold, size: 80))))),
            const SizedBox(height: 9),
            const Text('صَدَقَةٌ جَارِيَةٌ', style: TextStyle(color: gold,
              fontFamily: 'Amiri', fontSize: 23, fontWeight: FontWeight.bold)),
            const Text('على روح المغفور له بإذن الله',
              style: TextStyle(color: cream, fontSize: 15)),
            const Text('عبدالوكيل عبدالسيد محمد',
              style: TextStyle(color: gold, fontFamily: 'Amiri',
                fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7),
            Container(width: 344, height: 128, padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: const Color(0xFF304753),
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: gold.withValues(alpha: .5))),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [Icon(Icons.menu_book, color: gold, size: 20),
                  Text('اللهم اغفر له وارحمه وعافه واعف عنه، وأكرم نزله\nووسع مدخله',
                    textAlign: TextAlign.center, style: TextStyle(
                      color: cream, fontSize: 13, height: 1.5))])),
            const SizedBox(height: 7),
            const Text('دعوة من القلب', style: heading),
            const SizedBox(height: 8),
            Semantics(button: true, label: 'اللهم ارحمه واغفر له، $prayers من ثلاث ضغطات',
              child: InkWell(
                key: const Key('memorial-heart'),
                customBorder: const CircleBorder(),
                onTap: () => setState(() {
                  prayers++;
                  if (prayers >= 3) showWelcome = false;
                }),
                child: SizedBox(width: 112, height: 100,
                  child: Stack(alignment: Alignment.center, children: [
                    AnimatedScale(scale: prayers.isOdd ? 1.10 : 1,
                      duration: const Duration(milliseconds: 190),
                      curve: Curves.easeOutBack,
                      child: Icon(prayers == 0 ? Icons.favorite_border : Icons.favorite,
                        size: 108, color: gold)),
                    Text('اللهم ارحمه\nواغفر له',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: prayers == 0 ? cream : emerald,
                        fontFamily: 'Amiri',
                        fontSize: 17, fontWeight: FontWeight.bold)),
                  ])))),
            Text('$prayers/3', style: const TextStyle(color: gold,
              fontSize: 22, fontWeight: FontWeight.bold)),
            const Text('اضغط على القلب 3 مرات للدخول إلى أبواب الخير',
              style: TextStyle(color: cream, fontSize: 11)),
            const SizedBox(height: 9),
            const Text('قرآن كريم  ·  حصن المسلم  ·  ختمات جماعية',
              style: TextStyle(color: cream, fontSize: 10)),
            const SizedBox(height: 8),
          ])))))));
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const sections = <({String title, String detail, IconData icon, Widget? page})>[
      (title: 'القرآن الكريم', detail: 'مصحف 604 صفحة', icon: Icons.menu_book, page: MushafEntryPage()),
      (title: 'حصن المسلم', detail: 'أذكار يومك', icon: Icons.auto_stories, page: HisnPage()),
      (title: 'الختمات الجماعية', detail: 'اقرأوا معًا', icon: Icons.groups, page: KhatmaPage()),
      (title: 'فك كرب', detail: 'قيد الإعداد', icon: Icons.volunteer_activism, page: null),
      (title: 'السبحة', detail: 'ذكر وطمأنينة', icon: Icons.radio_button_checked, page: TasbihPage()),
      (title: 'مواقيت الصلاة', detail: 'اعرف موعدها', icon: Icons.mosque, page: PrayerPage()),
    ];
    const ink = Color(0xFF263B49);
    const paper = Color(0xFFFAF8F3);
    const stone = Color(0xFFE3DFD5);
    const blue = Color(0xFF597480);
    void open(Widget? page) {
      if (page == null) {
        _unavailable(context, 'هذا القسم قيد الاستعادة.');
        return;
      }
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
    }
    Widget tile(int i, {bool dark = false}) => Expanded(child: _RevealTile(index: i,
      child: Material(color: dark ? ink : stone, borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias, child: InkWell(onTap: () => open(sections[i].page),
          child: Padding(padding: const EdgeInsets.all(10), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(sections[i].icon, color: dark ? paper : ink, size: 25),
              const Spacer(),
              FittedBox(fit: BoxFit.scaleDown, child: Text(sections[i].title,
                style: TextStyle(color: dark ? paper : ink, fontSize: 17, fontWeight: FontWeight.bold))),
              FittedBox(fit: BoxFit.scaleDown, child: Text(sections[i].detail,
                style: TextStyle(color: dark ? paper : ink, fontSize: 11))),
            ]))))));
    return Scaffold(backgroundColor: paper, body: SafeArea(child: LayoutBuilder(
      builder: (context, bounds) => Center(child: FittedBox(fit: BoxFit.scaleDown,
        child: SizedBox(width: 390, height: 780, child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: Text('أثر لا ينقطع', style: TextStyle(
                color: ink, fontFamily: 'Amiri', fontSize: 30, fontWeight: FontWeight.bold))),
              IconButton(tooltip: 'التنبيهات', color: ink, icon: const Icon(Icons.notifications_none),
                onPressed: () => _unavailable(context, 'مركز التنبيهات قيد الاستعادة.')),
              IconButton(tooltip: 'الإعدادات', color: ink, icon: const Icon(Icons.settings_outlined),
                onPressed: () => open(const AppSettingsPage())),
            ]),
            const SizedBox(height: 8),
            Container(height: 208, decoration: BoxDecoration(color: ink,
              borderRadius: BorderRadius.circular(24)), clipBehavior: Clip.antiAlias,
              child: Row(children: [
                SizedBox(width: 145, height: double.infinity, child: Image.asset(
                  'assets/memorial/father.webp', fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const Icon(Icons.favorite_border, color: paper))),
                const Expanded(child: Padding(padding: EdgeInsets.all(13), child: Column(
                  mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('صَدَقَةٌ جَارِيَةٌ', style: TextStyle(color: gold, fontSize: 13)),
                    SizedBox(height: 8),
                    Text('على روح المغفور له بإذن الله', style: TextStyle(color: paper, fontSize: 12)),
                    Text('عبدالوكيل عبدالسيد محمد', style: TextStyle(color: paper,
                      fontFamily: 'Amiri', fontSize: 23, height: 1.25, fontWeight: FontWeight.bold)),
                    SizedBox(height: 12),
                    Text('اللهم اغفر له وارحمه', style: TextStyle(color: paper, fontSize: 13)),
                  ]))),
              ])),
            const SizedBox(height: 12),
            Material(color: blue, borderRadius: BorderRadius.circular(16), clipBehavior: Clip.antiAlias,
              child: InkWell(onTap: () => open(const MushafReader(resume: true)),
                child: const Padding(padding: EdgeInsets.all(14), child: Row(children: [
                  Icon(Icons.auto_stories_outlined, color: paper, size: 28),
                  SizedBox(width: 12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('وردك اليوم', style: TextStyle(color: paper, fontSize: 18, fontWeight: FontWeight.bold)),
                    Text('أكمل من آخر صفحة قرأتها', style: TextStyle(color: paper, fontSize: 12)),
                  ])),
                  Icon(Icons.arrow_back, color: paper),
                ])))),
            const SizedBox(height: 10),
            const Text('أبواب الخير', style: TextStyle(color: ink, fontFamily: 'Amiri',
              fontSize: 25, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Expanded(flex: 12, child: Row(children: [tile(0, dark: true), const SizedBox(width: 9), tile(2)])),
            const SizedBox(height: 9),
            Expanded(flex: 10, child: Row(children: [tile(5), const SizedBox(width: 9), tile(1), const SizedBox(width: 9), tile(4)])),
            const SizedBox(height: 9),
            Expanded(flex: 9, child: Row(children: [tile(3), const SizedBox(width: 9),
              Expanded(child: Material(color: stone, borderRadius: BorderRadius.circular(18),
                child: InkWell(borderRadius: BorderRadius.circular(18),
                  onTap: () => _unavailable(context, 'بيانات التواصل قيد الاستعادة.'),
                  child: const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.mail_outline, color: ink), Text('تواصل معنا', style: TextStyle(color: ink)),
                  ])))))])),
            const SizedBox(height: 10),
            TextButton(onPressed: () => showDialog<void>(context: context, builder: (ctx) =>
              AlertDialog(title: const Text('دعوة من القلب'), content: const Text('اللهم اغفر له وارحمه وعافه واعف عنه'),
                actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('آمين'))])),
              child: const Text('♡  ادعُ له', style: TextStyle(color: ink))),
          ])))))));
  }
}

class _RevealTile extends StatelessWidget {
  const _RevealTile({required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 330 + index * 65),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) => Opacity(opacity: value,
      child: Transform.translate(offset: Offset(0, (1 - value) * 12),
        child: child)),
    child: child);
}

class _HomeOrnament extends StatelessWidget {
  const _HomeOrnament({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) => IgnorePointer(child: Container(
    width: size, height: size,
    decoration: BoxDecoration(shape: BoxShape.circle,
      border: Border.all(color: gold.withValues(alpha: .10), width: 1.5)),
    child: Padding(padding: const EdgeInsets.all(25), child: Container(
      decoration: BoxDecoration(shape: BoxShape.circle,
        border: Border.all(color: gold.withValues(alpha: .07), width: 1.5))))));
}

void _unavailable(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class AppSettingsPage extends StatefulWidget {
  const AppSettingsPage({super.key});
  @override
  State<AppSettingsPage> createState() => _AppSettingsPageState();
}

class _AppSettingsPageState extends State<AppSettingsPage> {
  bool showMemorial = true;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => showMemorial = prefs.getBool('show_memorial') ?? true);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('الإعدادات')),
    body: SafeArea(child: ListView(children: [
      SwitchListTile(
        title: const Text('عرض شاشة الدعاء عند فتح التطبيق'),
        subtitle: const Text('يمكنك تغيير هذا الاختيار في أي وقت'),
        value: showMemorial,
        onChanged: (value) async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('show_memorial', value);
          if (mounted) setState(() => showMemorial = value);
        }),
    ])));
}

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});
  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  static const defaults = ['سبحان الله', 'الحمد لله', 'الله أكبر',
    'لا إله إلا الله', 'اللهم صل على محمد'];
  String phrase = defaults.first;
  List<String> phrases = [...defaults];
  int count = 0;
  int goal = 33;
  int total = 0;
  SharedPreferences? prefs;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final value = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      prefs = value;
      phrases = [...defaults, ...(value.getStringList('tasbih_custom') ?? [])];
      phrase = value.getString('tasbih_phrase') ?? defaults.first;
      if (!phrases.contains(phrase)) phrase = defaults.first;
      count = value.getInt('tasbih_$phrase') ?? 0;
      goal = value.getInt('tasbih_goal') ?? 33;
      total = value.getInt('tasbih_total') ?? 0;
    });
  }

  void _change(int amount) {
    if (amount < 0 && count == 0) return;
    setState(() {
      count = (count + amount).clamp(0, 2147483647);
      if (amount > 0) total += amount;
    });
    prefs?.setInt('tasbih_$phrase', count);
    if (amount > 0) prefs?.setInt('tasbih_total', total);
  }

  Future<void> _addPhrase() async {
    final input = TextEditingController();
    final added = await showDialog<String>(context: context, builder: (dialog) =>
      AlertDialog(title: const Text('إضافة ذكر خاص'),
        content: TextField(controller: input, maxLength: 500, maxLines: 3,
          decoration: const InputDecoration(hintText: 'اكتب الذكر كاملًا')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog),
            child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialog, input.text.trim()),
            child: const Text('إضافة')),
        ]));
    input.dispose();
    if (!mounted || added == null || added.isEmpty) return;
    if (phrases.contains(added)) {
      setState(() { phrase = added; count = prefs?.getInt('tasbih_$added') ?? 0; });
      return;
    }
    setState(() { phrases.add(added); phrase = added; count = 0; });
    prefs?.setStringList('tasbih_custom', phrases.skip(defaults.length).toList());
    prefs?.setString('tasbih_phrase', added);
  }

  void _setGoal(int value) {
    setState(() => goal = value);
    prefs?.setInt('tasbih_goal', value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    appBar: AppBar(backgroundColor: emerald,
      title: const Text('السبحة الإلكترونية', style: TextStyle(
        color: cream, fontFamily: 'Amiri',
        fontWeight: FontWeight.bold, fontSize: 26))),
    body: SafeArea(child: LayoutBuilder(builder: (context, bounds) {
      final compact = bounds.maxHeight < 680;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: Colors.white,
            border: Border.all(color: gold),
            borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            IconButton.filled(tooltip: 'إضافة ذكر خاص', onPressed: _addPhrase,
              icon: const Icon(Icons.add)),
            const SizedBox(width: 9),
            Expanded(child: DropdownButton<String>(
              isExpanded: true, value: phrase, underline: const SizedBox.shrink(),
              dropdownColor: cream,
              style: const TextStyle(color: emerald, fontFamily: 'Amiri',
                fontSize: 21, fontWeight: FontWeight.bold),
              items: phrases.map((p) => DropdownMenuItem(
                value: p, child: Text(p, maxLines: 1,
                  overflow: TextOverflow.ellipsis))).toList(),
              onChanged: (p) {
                if (p == null) return;
                setState(() { phrase = p; count = prefs?.getInt('tasbih_$p') ?? 0; });
                prefs?.setString('tasbih_phrase', p);
              })),
          ])),
        const SizedBox(height: 12),
        Container(height: compact ? 410 : 500, width: double.infinity,
          padding: const EdgeInsets.all(17),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF597480), Color(0xFF354E5B), emerald]),
            border: Border.all(color: gold, width: 1.4),
            borderRadius: BorderRadius.circular(29),
            boxShadow: [BoxShadow(color: emerald.withValues(alpha: .2),
              blurRadius: 22, offset: const Offset(0, 12))]),
          child: Column(children: [
            Text(phrase, maxLines: compact ? 2 : 4,
              overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
              style: const TextStyle(color: cream, fontFamily: 'Amiri',
                fontSize: 24, height: 1.45, fontWeight: FontWeight.bold)),
            const Spacer(),
            Semantics(button: true, label: 'التسبيح، العدد $count',
              child: InkWell(key: const Key('tasbih-tap'),
                onTap: () => _change(1),
                customBorder: const CircleBorder(),
                child: AnimatedContainer(duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  width: compact ? 210 : 245, height: compact ? 210 : 245,
                  decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: LinearGradient(begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: goal > 0 && count >= goal
                        ? [const Color(0xFFE3DFD5), const Color(0xFFA9B8BD)]
                        : [const Color(0xFF354E5B), emerald]),
                    border: Border.all(color: gold, width: 2.5),
                    boxShadow: [BoxShadow(color: gold.withValues(alpha: .17),
                      blurRadius: 22)]),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.auto_awesome, color: gold, size: 20),
                      AnimatedSwitcher(duration: const Duration(milliseconds: 130),
                        transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                        child: Text('$count', key: ValueKey(count),
                          style: TextStyle(color: goal > 0 && count >= goal
                            ? emerald : cream, fontSize: 65,
                            fontWeight: FontWeight.bold))),
                      Text(goal == 0 ? 'عدّ مفتوح' : 'الهدف: $goal',
                        style: TextStyle(color: goal > 0 && count >= goal
                          ? emerald : gold)),
                    ])))),
            const Spacer(),
            const Text('المس الدائرة للتسبيح',
              style: TextStyle(color: gold, fontSize: 14)),
          ])),
        const SizedBox(height: 15),
        Row(children: [33, 100, 1000, 0].map((n) =>
          Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
            child: ChoiceChip(label: Text(n == 0 ? 'مفتوح' : '$n'),
              selected: goal == n, onSelected: (_) => _setGoal(n),
              selectedColor: gold, backgroundColor: emerald,
              labelStyle: TextStyle(color: goal == n ? emerald : cream))))).toList()),
        const SizedBox(height: 10),
        Center(child: Text('✦  إجمالي التسبيحات: $total',
          style: const TextStyle(color: emerald, fontWeight: FontWeight.bold))),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: () => _change(-1), child: const Text('تراجع')),
          TextButton(onPressed: () async {
            final reset = await showDialog<bool>(context: context, builder: (dialog) =>
              AlertDialog(title: const Text('تصفير السبحة؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('إلغاء')),
                  FilledButton(onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('تصفير')),
                ]));
            if (reset == true && mounted) _change(-count);
          }, child: const Text('تصفير')),
        ]),
      ]);
    })));
}
