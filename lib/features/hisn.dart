import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart' show emerald, green, gold, cream;

class HisnEntry {
  const HisnEntry(this.id, this.chapter, this.reference, this.arabic);
  final String id, chapter, reference, arabic;
  int get chapterNumber => int.tryParse(chapter.split(' · ').first) ?? 0;
  String get chapterTitle => HisnCorpus.chapterNames[chapterNumber] ?? 'الباب $chapterNumber';
}

class HisnCorpus {
  static const chapterNames = <int, String>{
    1: 'أذكار الاستيقاظ من النوم',
    2: 'دعاء ُلبْس الثوب',
    3: 'دعاء ُلبْس الثوب الجديد',
    4: 'الدعاء لمن لبس ثوبا جديدا',
    5: 'ما يقول إذا وضع ثوبه',
    6: 'دعاء دخول الخلاء',
    7: 'دعاء الخروج من الخلاء',
    8: 'الذكر قبل الوضوء',
    9: 'الذكر بعد الفراغ من الوضوء',
    10: 'الذكر عند الخروج من المنزل',
    11: 'الذكر عند دخول المنزل',
    12: 'دعاء الذهاب إلى المسجد',
    13: 'دعاء دخول المسجد',
    14: 'دعاء الخروج من المسجد',
    15: 'أذكار الآذان',
    16: 'دعاء الاستفتاح',
    17: 'دعاء الركوع',
    18: 'دعاء الرفع من الركوع',
    19: 'دعاء السجود',
    20: 'دعاء الجلسة بين السجدتين',
    21: 'دعاء سجود التلاوة',
    22: 'التشهد',
    23: 'الصلاة على النبي بعد التشهد',
    24: 'الدعاء بعد التشهد الأخير قبل السلام',
    25: 'الأذكار بعد السلام من الصلاة',
    26: 'دعاء صلاة الاستخارة',
    27: 'أذكار الصباح والمساء',
    28: 'أذكار النوم',
    29: 'الدعاء إذا تقلب ليلاً',
    30: 'دعاء الفزع في النوم و من بُلِيَ بالوحشة',
    31: 'ما يفعل من رأى الرؤيا أو الحلم',
    32: 'دعاء قنوت الوتر',
    33: 'الذكر عقب السلام من الوتر',
    34: 'دعاء الهم والحزن',
    35: 'دعاء الكرب',
    36: 'دعاء لقاء العدو و ذي السلطان',
    37: 'دعاء من خاف ظلم السلطان',
    38: 'الدعاء على العدو',
    39: 'ما يقول من خاف قوما',
    40: 'دعاء من أصابه وسوسة في الإيمان',
    41: 'دعاء قضاء الدين',
    42: 'دعاء الوسوسة في الصلاة و القراءة',
    43: 'دعاء من استصعب عليه أمر',
    44: 'ما يقول ويفعل من أذنب ذنبا',
    45: 'دعاء طرد الشيطان و وساوسه',
    46: 'الدعاء حينما يقع ما لا يرضاه أو ُ غلب على أمره',
    48: 'ما يعوذ به الأولاد',
    49: 'الدعاء للمريض في عيادته',
    50: 'فضل عيادة المريض',
    51: 'دعاء المريض الذي يئس من حياته',
    52: 'تلقين المحتضر',
    53: 'دعاء من أصيب بمصيبة',
    54: 'الدعاء عند إغماض الميت',
    55: 'الدعاء للميت في الصلاة عليه',
    57: 'دعاء التعزية',
    58: 'الدعاء عند إدخال الميت القبر',
    59: 'الدعاء بعد دفن الميت',
    60: 'دعاء زيارة القبور',
    61: 'دعاء الريح',
    62: 'دعاء الرعد',
    63: 'من أدعية الاستسقاء',
    64: 'الدعاء إذا نزل المطر',
    65: 'الذكر بعد نزول المطر',
    66: 'من أدعية الاستصحاء',
    67: 'دعاء رؤية الهلال',
    68: 'الدعاء عند إفطار الصائم',
    69: 'الدعاء قبل الطعام',
    70: 'الدعاء عند الفراغ من الطعام',
    71: 'دعاء الضيف لصاحب الطعام',
    72: 'التعريض بالدعاء لطلب الطعام أو الشراب',
    73: 'الدعاء إذا أفطر عند أهل بيت',
    74: 'دعاء الصائم إذا حضر الطعام ولم يفطر',
    75: 'ما يقول الصائم إذا سابه أحد',
    76: 'الدعاء عند رؤية باكورة الثمر',
    77: 'دعاء العطاس',
    78: 'ما يقال للكافر إذا عطس فحمد الله',
    79: 'الدعاء للمتزوج',
    80: 'دعاء المتزوج و شراء الدابة',
    81: 'الدعاء قبل إتيان الزوجة',
    82: 'دعاء الغضب',
    83: 'دعاء من رأى مبتلى',
    84: 'ما يقال في المجلس',
    85: 'كفارة المجلس',
    87: 'الدعاء لمن صنع إليك معروفا',
    88: 'ما يعصم الله به من الدجال',
    89: 'الدعاء لمن قال إني أحبك في الله',
    90: 'الدعاء لمن عرض عليك ماله',
    91: 'الدعاء لمن أقرض عند القضاء',
    95: 'دعاء الركوب',
    96: 'دعاء السفر',
    98: 'دعاء دخول السوق',
    99: 'الدعاء إذا تعس المركوب',
    100: 'دعاء المسافر للمقيم',
    101: 'دعاء المقيم للمسافر',
    102: 'التكبير و التسبيح في سير السفر',
    103: 'دعاء المسافر إذا أسحر',
    104: 'الدعاء إذا نزل مترلا في سفر أو غيره',
    105: 'ذكر الرجوع من السفر',
    106: 'ما يقول من أتاه أمر يسره أو يكرهه',
    107: 'فضل الصلاة على النبي صلى الله عليه و سلم',
    108: 'إفشاء السلام',
    109: 'كيف يرد السلام على الكافر إذا سلم',
    110: 'الدُّعاءُ عِنْدَ سَمَاعِ صِياحِ الدِّيكِ ونَهِيقِ الْحِمَارِ',
    111: 'دعاء نباح الكلاب بالليل',
    112: 'الدعاء لمن سببته',
    113: 'ما يقول المسلم إذا مدح المسلم',
    115: 'كيف يلبي المحرم في الحج أو العمرة ؟',
    116: 'التكبير إذا أتى الركن الأسود',
    117: 'الدعاء بين الركن اليماني والحجر الأسود',
    118: 'دعاء الوقوف على الصفا والمروة',
    119: 'الدعاء يوم عرفة',
    120: 'الذكر عند المشعر الحرام',
    121: 'التكبير عند رمي الجمار مع كل حصاة',
    122: 'دعاء التعجب والأمر السار',
    123: 'ما يفعل من أتاه أمر يسره',
    124: 'ما يقول من أحس وجعا في جسده',
    126: 'ما يقال عند الفزع',
    127: 'ما يقول عند الذبح أو النحر',
    129: 'الاستغفار و التوبة',
    130: 'فضل التسبيح و التحميد، و التهليل، و التكبير',
    131: 'كيف كان النبي يسبح؟',
    132: 'من أنواع الخير والآداب الجامعة',
  };
  HisnCorpus._(this.entries);
  final List<HisnEntry> entries;
  static Future<HisnCorpus>? _cached;
  static Future<HisnCorpus> load() => _cached ??= _read();

  static Future<HisnCorpus> _read() async {
    final raw = jsonDecode(await rootBundle.loadString('assets/hisn/catalogue.json'))
      as Map<String, dynamic>;
    final chapters = {for (final c in raw['chapters'] as List)
      c['id'] as String: '${c['number']} · ${c['title']}'};
    final entries = <HisnEntry>[];
    for (final item in raw['entries'] as List) {
      final entry = item as Map<String, dynamic>;
      final variations = entry['variations'] as List?;
      final steps = variations == null ? entry['steps'] as List? ?? []
        : (variations.first as Map)['steps'] as List? ?? [];
      final texts = <String>[];
      for (final step in steps) {
        for (final i in (step['items'] as List? ?? [])) {
          final dua = i['dua'];
          if (dua is Map && dua['arabic'] is String) texts.add(dua['arabic'] as String);
        }
      }
      final arabic = texts.where((s) => s.trim().isNotEmpty).join('\n\n');
      if (arabic.isEmpty) continue; // Instruction-only entries have no Arabic text.
      entries.add(HisnEntry(entry['id'] as String,
        chapters[entry['chapterId']] ?? '', '${entry['sourceReference']}', arabic));
    }
    if ((raw['chapters'] as List).length != 132 || (raw['entries'] as List).length != 267 ||
        entries.length != 230) {
      throw const FormatException('Hisn corpus validation failed');
    }
    return HisnCorpus._(entries);
  }
}

class HisnPage extends StatefulWidget {
  const HisnPage({super.key});
  @override
  State<HisnPage> createState() => _HisnPageState();
}

class _HisnPageState extends State<HisnPage> {
  String query = '';
  SharedPreferences? prefs;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => prefs = p); });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4E9D3),
    body: FutureBuilder<HisnCorpus>(future: HisnCorpus.load(), builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('تعذر التحقق من بيانات حصن المسلم'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final all = snapshot.data!.entries;
      final grouped = <int, List<HisnEntry>>{};
      for (final entry in all) {
        grouped.putIfAbsent(entry.chapterNumber, () => []).add(entry);
      }
      final chapters = grouped.keys.toList()..sort();
      final visible = chapters.where((number) {
        final title = HisnCorpus.chapterNames[number] ?? 'الباب $number';
        return title.contains(query) || '$number' == query ||
          grouped[number]!.any((entry) => entry.arabic.contains(query));
      }).toList();
      return Column(children: [
        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
          decoration: const BoxDecoration(color: Color(0xFF073B32)),
          child: SafeArea(bottom: false, child: Column(children: [
            Row(children: [IconButton(icon: const Icon(Icons.arrow_forward, color: cream),
              onPressed: () => Navigator.pop(context)),
              const Expanded(child: Text('حصن المسلم', textAlign: TextAlign.center,
                style: TextStyle(color: cream, fontSize: 24))),
              const SizedBox(width: 48)]),
            const SizedBox(height: 10),
            const Icon(Icons.menu_book, size: 31, color: gold),
            const Text('حصن المسلم من أذكار الكتاب والسنة',
              textAlign: TextAlign.center, style: TextStyle(color: cream,
                fontSize: 18, fontWeight: FontWeight.bold)),
            const Text('متاح كاملًا دون إنترنت', style: TextStyle(color: gold)),
          ]))),
        Padding(padding: const EdgeInsets.all(14), child: TextField(
          style: const TextStyle(color: emerald),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search, color: emerald),
            hintText: 'ابحث عن باب أو ذكر', hintStyle: const TextStyle(color: Colors.grey),
            filled: true, fillColor: Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none)),
          onChanged: (value) => setState(() => query = value.trim()))),
        Expanded(child: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          itemCount: visible.length, itemBuilder: (context, i) {
          final number = visible[i];
          final title = HisnCorpus.chapterNames[number] ?? 'الباب $number';
          final entries = grouped[number]!;
          return Padding(padding: const EdgeInsets.only(bottom: 9),
            child: Card(color: Colors.white, elevation: 2,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19),
                side: const BorderSide(color: gold, width: .8)),
              child: ListTile(contentPadding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 5),
                leading: const Icon(Icons.menu_book, color: emerald),
                title: Text(title, textAlign: TextAlign.right,
                  style: const TextStyle(color: emerald, fontFamily: 'NotoNaskhArabic',
                    fontSize: 23, fontWeight: FontWeight.bold)),
                subtitle: Text('${entries.length} ذكر', style: const TextStyle(color: emerald)),
                trailing: const Icon(Icons.chevron_left, color: emerald),
                onTap: () => Navigator.push(context, MaterialPageRoute<void>(
                  builder: (_) => HisnChapterPage(title: title, entries: entries))))));
        })),
        TextButton(onPressed: () => launchUrl(Uri.parse('https://opendua.org/licence/data')),
          child: const Text('بيانات OpenDua v0.0.4 · CC BY 4.0',
            style: TextStyle(color: emerald))),
      ]);
    }));
}

class HisnChapterPage extends StatelessWidget {
  const HisnChapterPage({super.key, required this.title, required this.entries});
  final String title;
  final List<HisnEntry> entries;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title, style: const TextStyle(
      fontFamily: 'NotoNaskhArabic', fontSize: 25))),
    body: ListView.builder(padding: const EdgeInsets.all(16),
      itemCount: entries.length, itemBuilder: (context, i) {
      final entry = entries[i];
      return Card(color: green, child: ListTile(
        title: Text(entry.arabic, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: cream, fontFamily: 'NotoNaskhArabic',
            fontSize: 23)),
        subtitle: Text('الذكر ${i + 1} من ${entries.length}',
          style: const TextStyle(color: gold)),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(
          builder: (_) => HisnReader(entry: entry, entries: entries)))));
    }));
}

class HisnReader extends StatefulWidget {
  const HisnReader({super.key, required this.entry, this.entries});
  final HisnEntry entry;
  final List<HisnEntry>? entries;
  @override
  State<HisnReader> createState() => _HisnReaderState();
}

class _HisnReaderState extends State<HisnReader> {
  int count = 0;
  int index = 0;
  double fontSize = 30;
  bool favourite = false;

  List<HisnEntry> get entries => widget.entries ?? [widget.entry];
  HisnEntry get current => entries[index];

  @override
  void initState() {
    super.initState();
    index = entries.indexWhere((entry) => entry.id == widget.entry.id);
    if (index < 0) index = 0;
    _loadFavourite();
  }

  Future<void> _loadFavourite() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => favourite = p.getBool('hisn_fav_${current.id}') ?? false);
  }

  void _move(int next) {
    if (next < 0 || next >= entries.length) return;
    setState(() { index = next; count = 0; favourite = false; });
    _loadFavourite();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: emerald,
    appBar: AppBar(title: Text(current.chapterTitle,
      style: const TextStyle(fontFamily: 'NotoNaskhArabic', fontSize: 25)),
      actions: [
        IconButton(tooltip: 'نسخ الذكر', icon: const Icon(Icons.copy),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: current.arabic));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('تم نسخ الذكر')));
            }
          }),
        IconButton(tooltip: 'المفضلة',
          icon: Icon(favourite ? Icons.favorite : Icons.favorite_border),
          onPressed: () async {
            final p = await SharedPreferences.getInstance();
            await p.setBool('hisn_fav_${current.id}', !favourite);
            if (mounted) setState(() => favourite = !favourite);
          }),
      ]),
    body: SafeArea(child: Column(children: [
      Text('الذكر ${index + 1} من ${entries.length}',
        style: const TextStyle(color: gold, fontSize: 18,
          fontWeight: FontWeight.bold)),
      Expanded(child: Padding(padding: const EdgeInsets.all(14),
        child: Container(width: double.infinity, padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF115847), Color(0xFF073B32)]),
            border: Border.all(color: gold, width: 1.5),
            borderRadius: BorderRadius.circular(29)),
          child: Column(children: [
            const Text('✦  حِصْنُ الْمُسْلِمِ  ✦',
              style: TextStyle(color: gold, fontFamily: 'NotoNaskhArabic',
                fontSize: 23, fontWeight: FontWeight.bold)),
            Expanded(child: Center(child: SingleChildScrollView(child: Text(
              current.arabic, textAlign: TextAlign.center,
              style: TextStyle(color: cream, fontFamily: 'NotoNaskhArabic',
                fontSize: fontSize, height: 1.75))))),
            const Divider(color: gold),
            Text('حصن المسلم · رقم ${current.reference}',
              style: const TextStyle(color: gold,
                fontFamily: 'NotoNaskhArabic', fontSize: 18)),
          ])))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(tooltip: 'تصغير الخط',
          onPressed: () => setState(() => fontSize = (fontSize - 2).clamp(22, 40)),
          icon: const Icon(Icons.remove, color: gold)),
        Text(count > 0 ? 'أتممت الذكر' : 'اضغط بعد القراءة',
          style: const TextStyle(color: gold)),
        IconButton(tooltip: 'تكبير الخط',
          onPressed: () => setState(() => fontSize = (fontSize + 2).clamp(22, 40)),
          icon: const Icon(Icons.add, color: gold)),
      ]),
      OutlinedButton.icon(onPressed: () => setState(() => count = 1),
        icon: Icon(count > 0 ? Icons.check_circle : Icons.check, color: gold),
        label: const Text('أتممت الذكر', style: TextStyle(color: gold)),
        style: OutlinedButton.styleFrom(side: const BorderSide(color: gold),
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 17))),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(child: OutlinedButton(onPressed: index + 1 < entries.length
          ? () => _move(index + 1) : null, child: const Text('التالي'))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton(onPressed: index > 0
          ? () => _move(index - 1) : null, child: const Text('السابق'))),
      ]),
      const SizedBox(height: 18),
    ])));
}
