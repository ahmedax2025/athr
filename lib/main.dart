import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
        home: const HomePage(),
      );
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    const sections = <({String title, IconData icon, Widget? page})>[
      (title: 'القرآن الكريم', icon: Icons.menu_book, page: null),
      (title: 'حصن المسلم', icon: Icons.auto_stories, page: null),
      (title: 'السبحة', icon: Icons.radio_button_checked, page: TasbihPage()),
      (title: 'مواقيت الصلاة', icon: Icons.mosque, page: null),
      (title: 'الختمات الجماعية', icon: Icons.groups, page: null),
      (title: 'فك كرب', icon: Icons.volunteer_activism, page: null),
    ];
    return Scaffold(body: SafeArea(child: LayoutBuilder(builder: (context, size) {
      final compact = size.maxHeight < 680;
      return Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(children: [
          Row(children: [
            const Expanded(child: Text('أثر لا ينقطع', style: TextStyle(
              color: gold, fontSize: 24, fontWeight: FontWeight.bold))),
            IconButton(tooltip: 'وردك اليوم', onPressed: () => _unavailable(context,
              'وردك اليوم يحتاج إلى نسخة سليمة من بيانات المصحف.'),
              icon: const Icon(Icons.bookmark, color: gold)),
            IconButton(tooltip: 'الإشعارات', onPressed: () => _unavailable(context,
              'إعداد الإشعارات يتطلب ربط Firebase والتحقق من الأذونات.'),
              icon: const Icon(Icons.notifications_outlined)),
          ]),
          SizedBox(height: compact ? 6 : 14),
          Container(width: double.infinity, padding: EdgeInsets.all(compact ? 12 : 20),
            decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(22),
              border: Border.all(color: gold.withValues(alpha: .7))),
            child: const Column(children: [Text('صدقة جارية على روح المغفور له بإذن الله',
              textAlign: TextAlign.center, style: TextStyle(color: cream)),
              Text('عبدالوكيل عبدالسيد محمد', textAlign: TextAlign.center,
                style: TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.bold))])),
          SizedBox(height: compact ? 6 : 16),
          Expanded(child: GridView.builder(physics: const NeverScrollableScrollPhysics(),
            itemCount: sections.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10,
              childAspectRatio: 1.6),
            itemBuilder: (context, i) => InkWell(
              onTap: () { final page = sections[i].page;
                if (page == null) { _unavailable(context,
                  'هذا القسم يحتاج إلى بياناته الأصلية والتحقق منها قبل تشغيله.'); return; }
                Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
              },
              child: Container(decoration: BoxDecoration(color: green,
                borderRadius: BorderRadius.circular(18), border: Border.all(color: gold)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(sections[i].icon, color: gold, size: compact ? 26 : 34),
                  Text(sections[i].title, textAlign: TextAlign.center,
                    style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
                ])))),
          )),
          TextButton(onPressed: () => _unavailable(context,
            'التواصل يحتاج إلى بيانات الاتصال المعتمدة.'),
            child: const Text('تواصل معنا', style: TextStyle(color: gold))),
        ]));
    })));
  }
}

void _unavailable(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('السبحة')),
    body: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      DropdownButton<String>(value: phrase, items: phrases.map((p) => DropdownMenuItem(
        value: p, child: Text(p))).toList(), onChanged: (p) {
          if (p == null) return;
          setState(() { phrase = p; count = prefs?.getInt('tasbih_$p') ?? 0; });
          prefs?.setString('tasbih_phrase', p);
        }),
      const SizedBox(height: 25),
      Semantics(button: true, label: 'التسبيح، العدد $count', child: InkWell(
        onTap: () => _change(1), borderRadius: BorderRadius.circular(120),
        child: Container(width: 210, height: 210, alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: green,
            border: Border.all(color: gold, width: 3)),
          child: Text('$count', style: const TextStyle(fontSize: 64, color: gold))))),
      const SizedBox(height: 20),
      Text('الهدف: $goal'),
      Wrap(spacing: 10, children: [33, 100, 1000].map((n) => ChoiceChip(
        label: Text('$n'), selected: goal == n,
        onSelected: (_) { setState(() => goal = n); prefs?.setInt('tasbih_goal', n); })).toList()),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        TextButton(onPressed: () => _change(-1), child: const Text('تراجع')),
        TextButton(onPressed: () => _change(-count), child: const Text('تصفير')),
      ]),
    ])));
}
