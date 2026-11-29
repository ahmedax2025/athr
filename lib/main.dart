import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'features/quran.dart';
import 'features/prayer.dart';
import 'features/khatma.dart';
import 'features/hisn.dart';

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
    if (showWelcome == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!showWelcome!) return const HomePage();
    return Scaffold(body: SafeArea(child: Column(children: [
        const SizedBox(height: 18),
        const Text('أثر لا ينقطع', style: TextStyle(color: gold, fontSize: 29, fontWeight: FontWeight.bold)),
        const Spacer(),
        Flexible(flex: 7, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ClipRRect(borderRadius: BorderRadius.circular(28), child: Image.asset(
            'assets/memorial/father.png', fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Center(child: Icon(Icons.favorite_border, color: gold, size: 100)))))),
        const Spacer(),
        const Text('صدقة جارية على روح المغفور له بإذن الله',
          textAlign: TextAlign.center, style: TextStyle(color: cream, fontSize: 16)),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text(
          'عبدالوكيل عبدالسيد محمد', textAlign: TextAlign.center,
          style: TextStyle(color: gold, fontSize: 24, fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        const Text('اللهم اغفر له وارحمه', style: TextStyle(color: cream, fontSize: 20)),
        const SizedBox(height: 12),
        Semantics(button: true, label: 'ادع له، $prayers من ثلاث ضغطات', child: IconButton(
          iconSize: 65, color: gold,
          icon: Icon(prayers == 0 ? Icons.favorite_border : Icons.favorite),
          onPressed: () {
            if (prayers == 2) {
              setState(() => showWelcome = false);
            } else {
              setState(() => prayers++);
            }
          })),
        Text('اضغط على القلب للدعاء  ${prayers.clamp(0, 3)}/3',
          style: const TextStyle(color: cream)),
        const SizedBox(height: 12),
        TextButton(onPressed: () => setState(() => showWelcome = false),
          child: const Text('الدخول إلى التطبيق')),
        const SizedBox(height: 12),
      ])));
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const sections = <({String title, IconData icon, Widget? page})>[
      (title: 'القرآن الكريم', icon: Icons.menu_book, page: QuranPage()),
      (title: 'حصن المسلم', icon: Icons.auto_stories, page: HisnPage()),
      (title: 'السبحة', icon: Icons.radio_button_checked, page: TasbihPage()),
      (title: 'مواقيت الصلاة', icon: Icons.mosque, page: PrayerPage()),
      (title: 'الختمات الجماعية', icon: Icons.groups, page: KhatmaPage()),
      (title: 'فك كرب', icon: Icons.volunteer_activism, page: null),
    ];
    return Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, size) {
      // Scale the composition as one unit so the home never needs scrolling.
      final scale = (size.maxWidth / 390).clamp(.72, 1.12);
      final heightScale = (size.maxHeight / 850).clamp(.60, 1.05);
      final cardHeight = 160.0 * heightScale;
      final sectionHeight = 106.0 * heightScale;
      const border = BorderSide(color: gold, width: .8);
      BoxDecoration card([double radius = 22]) => BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF176854), Color(0xFF093E35), Color(0xFF062E2A)]),
        borderRadius: BorderRadius.circular(radius),
        border: Border.fromBorderSide(border),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .22),
          blurRadius: 18, offset: const Offset(0, 8))]);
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
            const Expanded(child: Text('Athr La Yanqati', style: TextStyle(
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
            decoration: card(), padding: const EdgeInsets.all(6),
            child: FittedBox(fit: BoxFit.scaleDown, child: SizedBox(
              width: size.maxWidth - 60, child: Column(mainAxisSize: MainAxisSize.min,
              children: [
              const Text('صَدَقَةٌ جَارِيَةٌ', style: TextStyle(
                color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              const Text('على روح المغفور له بإذن الله',
                style: TextStyle(color: cream, fontSize: 13)),
              const Text('عبدالوكيل عبدالسيد محمد',
                maxLines: 1, style: TextStyle(color: gold, fontSize: 18,
                  fontWeight: FontWeight.bold)),
              const SizedBox(height: 3),
              Container(width: double.infinity, padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(border: Border.all(color: gold.withValues(alpha: .6)),
                  borderRadius: BorderRadius.circular(14)),
                child: const Text('اللَّهُمَّ اغْفِرْ لَهُ وَارْحَمْهُ', textAlign: TextAlign.center,
                  style: TextStyle(color: cream, fontSize: 14))),
            ])))),
          SizedBox(height: 10 * heightScale),
          Container(height: 108 * heightScale, width: double.infinity,
            decoration: card(), padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Row(children: [Icon(Icons.auto_stories, color: gold),
                SizedBox(width: 8), Text('وردك اليوم', style: TextStyle(
                  color: cream, fontSize: 21, fontWeight: FontWeight.bold))]),
              InkWell(onTap: () => open(const QuranPage(resume: true)),
                child: const Padding(padding: EdgeInsets.symmetric(vertical: 7),
                  child: Row(children: [Icon(Icons.menu_book, color: gold, size: 19),
                    SizedBox(width: 8), Expanded(child: Text('متابعة القرآن',
                      style: TextStyle(color: cream))),
                    Icon(Icons.chevron_left, color: gold)]))),
            ])),
          SizedBox(height: 10 * heightScale),
          const Align(alignment: Alignment.centerRight,
            child: Text('أبواب الخير', style: TextStyle(
              color: cream, fontSize: 23, fontWeight: FontWeight.bold))),
          SizedBox(height: 7 * heightScale),
          SizedBox(height: sectionHeight * 2 + 8, child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(), itemCount: sections.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8,
              mainAxisExtent: sectionHeight),
            itemBuilder: (_, i) => InkWell(onTap: () => open(sections[i].page),
              child: Container(decoration: card(18), padding: const EdgeInsets.all(4),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(sections[i].icon, color: gold, size: 28 * scale),
                  const SizedBox(height: 7),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(sections[i].title,
                    textAlign: TextAlign.center, style: const TextStyle(
                      color: cream, fontSize: 15, fontWeight: FontWeight.bold))),
                ]))))),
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
    })));
  }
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
  static const phrases = ['سبحان الله', 'الحمد لله', 'الله أكبر', 'لا إله إلا الله'];
  String phrase = phrases.first;
  int count = 0;
  int goal = 33;
  SharedPreferences? prefs;

  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    final value = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() { prefs = value; phrase = value.getString('tasbih_phrase') ?? phrases.first;
      count = value.getInt('tasbih_$phrase') ?? 0; goal = value.getInt('tasbih_goal') ?? 33; });
  }
  void _change(int value) { setState(() => count = (count + value).clamp(0, 2147483647));
    prefs?.setInt('tasbih_$phrase', count); }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    appBar: AppBar(backgroundColor: emerald,
      title: const Text('السبحة الإلكترونية', style: TextStyle(color: cream))),
    body: SafeArea(child: Padding(padding: const EdgeInsets.all(16),
      child: Column(children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: Colors.white,
            border: Border.all(color: gold), borderRadius: BorderRadius.circular(20)),
          child: DropdownButton<String>(isExpanded: true, value: phrase,
            dropdownColor: cream, style: const TextStyle(color: emerald, fontSize: 20),
            items: phrases.map((p) => DropdownMenuItem(value: p, child: Text(p))).toList(),
            onChanged: (p) {
              if (p == null) return;
              setState(() { phrase = p; count = prefs?.getInt('tasbih_$p') ?? 0; });
              prefs?.setString('tasbih_phrase', p);
            })),
        const SizedBox(height: 12),
        Expanded(child: Container(width: double.infinity,
          decoration: BoxDecoration(color: green, border: Border.all(color: gold),
            borderRadius: BorderRadius.circular(27)),
          child: Column(children: [
            const Spacer(),
            Semantics(button: true, label: 'التسبيح، العدد $count', child: InkWell(
              onTap: () => _change(1), customBorder: const CircleBorder(),
              child: Container(width: 220, height: 220,
                decoration: BoxDecoration(shape: BoxShape.circle,
                  border: Border.all(color: gold, width: 2.5)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(phrase, style: const TextStyle(color: gold, fontSize: 26,
                    fontWeight: FontWeight.bold)),
                  Text('$count', style: const TextStyle(color: cream, fontSize: 60,
                    fontWeight: FontWeight.bold)),
                  Text('الهدف: $goal', style: const TextStyle(color: gold)),
                ])))),
            const Spacer(),
            const Padding(padding: EdgeInsets.only(bottom: 17),
              child: Text('اضغط على الدائرة للتسبيح',
                style: TextStyle(color: gold))),
          ]))),
        const SizedBox(height: 14),
        Wrap(spacing: 7, children: [33, 100, 1000].map((n) => ChoiceChip(
          label: Text('$n'), selected: goal == n,
          onSelected: (_) { setState(() => goal = n);
            prefs?.setInt('tasbih_goal', n); })).toList()),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          TextButton(onPressed: () => _change(-1), child: const Text('تراجع')),
          TextButton(onPressed: () async {
            final reset = await showDialog<bool>(context: context, builder: (dialog) =>
              AlertDialog(title: const Text('تصفير السبحة؟'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('إلغاء')),
                  FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('تصفير')),
                ]));
            if (reset == true && mounted) _change(-count);
          }, child: const Text('تصفير')),
        ]),
      ]))));
}
