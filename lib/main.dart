import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'features/prayer.dart';
import 'features/khatma.dart';
import 'features/hisn.dart';
import 'features/mushaf_reader.dart';

const emerald = Color(0xFF062E2A);
const green = Color(0xFF105849);
const gold = Color(0xFFD6B36A);
const cream = Color(0xFFF5EDDA);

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
      Center(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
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
            Container(width: double.infinity, height: 340,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(color: const Color(0xFF155647),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: gold, width: 1),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .26),
                  blurRadius: 22, offset: const Offset(0, 10))]),
              child: ClipRRect(borderRadius: BorderRadius.circular(18),
                child: SizedBox.expand(child: Image.asset('assets/memorial/father.webp',
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(child: Icon(Icons.favorite_border,
                    color: gold, size: 80)))))),
            const SizedBox(height: 9),
            const Text('صَدَقَةٌ جَارِيَةٌ', style: TextStyle(color: gold,
              fontFamily: 'Amiri', fontSize: 23, fontWeight: FontWeight.bold)),
            const Text('على روح المغفور له بإذن الله',
              style: TextStyle(color: cream, fontSize: 15)),
            const Text('عبدالوكيل عبدالسيد محمد',
              style: TextStyle(color: gold, fontFamily: 'Amiri',
                fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7),
            Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              decoration: BoxDecoration(color: const Color(0xFF125044),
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
    return Scaffold(body: Stack(children: [
      const Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(
        gradient: RadialGradient(center: Alignment(-.7, -.85), radius: 1.4,
          colors: [Color(0xFF135244), Color(0xFF07372F), emerald])))),
      Positioned(top: -160, left: -105, child: _HomeOrnament(size: 330)),
      Positioned(bottom: -150, right: -115, child: _HomeOrnament(size: 300)),
      SafeArea(child: LayoutBuilder(builder: (context, size) {
      // Scale the composition as one unit so the home never needs scrolling.
      final scale = (size.maxWidth / 390).clamp(.72, 1.12);
      final heightScale = (size.maxHeight / 850).clamp(.60, 1.05);
      final cardHeight = 160.0 * heightScale;
      final sectionHeight = 106.0 * heightScale;
      final compactTiles = sectionHeight < 90;
      const border = BorderSide(color: Color(0xFFB99957), width: .85);
      BoxDecoration card([double radius = 22]) => BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF1C6A54), Color(0xFF0C4A3C), Color(0xFF07352D)]),
        borderRadius: BorderRadius.circular(radius),
        border: Border.fromBorderSide(border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .27),
          blurRadius: 24, offset: const Offset(0, 11)),
          BoxShadow(color: gold.withValues(alpha: .08), blurRadius: 15)]);
      void open(Widget? page) {
        if (page == null) {
          _unavailable(context, 'هذا القسم قيد الاستعادة بعد التحقق من بياناته الأصلية.');
          return;
        }
        Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
      }
      return Padding(padding: EdgeInsets.symmetric(horizontal: 16 * scale),
        child: Column(children: [
          SizedBox(height: 38 * heightScale, child: Row(children: [
            const Icon(Icons.auto_awesome, color: gold, size: 20),
            const SizedBox(width: 8),
            const Expanded(child: Text('أثر لا ينقطع', style: TextStyle(
              color: gold, fontSize: 21, fontWeight: FontWeight.bold))),
            IconButton(tooltip: 'الإعدادات', icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
                builder: (_) => const AppSettingsPage()))),
          ])),
          SizedBox(height: 9 * heightScale),
          InkWell(onTap: () => _unavailable(context, 'مركز التنبيهات قيد الاستعادة.'),
            child: Container(height: 61 * heightScale, decoration: card(),
              padding: const EdgeInsets.symmetric(horizontal: 15), child: Row(children: [
                const Icon(Icons.notifications_active_outlined, color: gold),
                const SizedBox(width: 12),
                const Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('مركز التنبيهات', style: TextStyle(color: cream, fontWeight: FontWeight.bold)),
                    Text('الصلاة • حصن المسلم • الدعاء • الختمات',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cream, fontSize: 11)),
                  ])),
                const Icon(Icons.chevron_left, color: gold),
              ]))),
          SizedBox(height: 10 * heightScale),
          Container(height: cardHeight, width: double.infinity,
            decoration: card(), padding: const EdgeInsets.all(7),
            child: Row(children: [
              Container(padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(border: Border.all(color: gold, width: 1.2),
                  borderRadius: BorderRadius.circular(18)),
                child: ClipRRect(borderRadius: BorderRadius.circular(14),
                  child: Image.asset('assets/memorial/father.webp', width: cardHeight * .72,
                    height: cardHeight - 22, fit: BoxFit.cover))),
              const SizedBox(width: 10),
              Expanded(child: FittedBox(fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.star, color: gold, size: 15),
                  const Text('صَدَقَةٌ جَارِيَةٌ', style: TextStyle(color: gold,
                    fontSize: 17, fontWeight: FontWeight.bold)),
                  const Text('على روح المغفور له بإذن الله', style: TextStyle(color: cream)),
                  const Text('عبدالوكيل عبدالسيد محمد', style: TextStyle(
                    color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
                  const Text('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ',
                    style: TextStyle(color: cream)),
                ]))),
            ])),
          SizedBox(height: 10 * heightScale),
          Container(height: 108 * heightScale, width: double.infinity,
            decoration: card(), padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Row(children: [Icon(Icons.auto_stories, color: gold),
                SizedBox(width: 8), Text('وردك اليوم', style: TextStyle(
                  color: cream, fontSize: 21, fontWeight: FontWeight.bold))]),
              InkWell(onTap: () => open(const MushafReader(resume: true)),
                child: const Padding(padding: EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [Icon(Icons.menu_book, color: gold, size: 19),
                    SizedBox(width: 8), Expanded(child: Text('أكمل من آخر صفحة قرأتها',
                      style: TextStyle(color: cream))),
                    CircleAvatar(radius: 15, backgroundColor: gold,
                      child: Icon(Icons.play_arrow, color: emerald, size: 19))]))),
            ])),
          SizedBox(height: 10 * heightScale),
          const Align(alignment: Alignment.centerRight,
            child: Text('أبواب الخير', style: TextStyle(
              color: cream, fontFamily: 'Amiri',
              fontSize: 26, fontWeight: FontWeight.bold))),
          SizedBox(height: 7 * heightScale),
          SizedBox(height: sectionHeight * 2 + 8, child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(), itemCount: sections.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8,
              mainAxisExtent: sectionHeight),
            itemBuilder: (_, i) => _RevealTile(index: i,
              child: InkWell(borderRadius: BorderRadius.circular(18),
              onTap: () => open(sections[i].page),
              child: Container(decoration: card(18), padding: const EdgeInsets.all(4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: (compactTiles ? 26 : 37) * scale,
                    height: (compactTiles ? 26 : 37) * scale,
                    decoration: BoxDecoration(color: gold.withValues(alpha: .16),
                      shape: BoxShape.circle, border: Border.all(
                        color: gold.withValues(alpha: .35))),
                    child: Icon(sections[i].icon, color: gold,
                      size: (compactTiles ? 17 : 23) * scale)),
                  SizedBox(height: compactTiles ? 2 : 5),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(sections[i].title,
                    textAlign: TextAlign.center, style: const TextStyle(
                      color: cream, fontFamily: 'Amiri',
                        fontSize: 18, fontWeight: FontWeight.bold))),
                  if (!compactTiles) FittedBox(fit: BoxFit.scaleDown,
                    child: Text(sections[i].detail,
                      textAlign: TextAlign.center, style: const TextStyle(
                        color: gold, fontSize: 10))),
                ])))))),
          SizedBox(height: 9 * heightScale),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: () => _unavailable(context,
              'الدعاء قيد الاستعادة.'), child: const Text('♡  ادعُ له'))),
            const SizedBox(width: 9),
            Expanded(child: FilledButton(onPressed: () => _unavailable(context,
              'بيانات التواصل قيد الاستعادة.'), child: const Text('تواصل معنا'))),
          ]),
          const Spacer(),
          const Text('اللَّهُمَّ اجْعَلْ هَذَا الْعَمَلَ نُورًا وَرَحْمَةً لَهُ',
            maxLines: 1, style: TextStyle(color: gold, fontSize: 12)),
          SizedBox(height: 5 * heightScale),
        ]));
      })),
    ]));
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
              colors: [Color(0xFF19705B), Color(0xFF0E5143), emerald]),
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
                        ? [const Color(0xFFD7B875), const Color(0xFFBA9048)]
                        : [const Color(0xFF135B4B), emerald]),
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
