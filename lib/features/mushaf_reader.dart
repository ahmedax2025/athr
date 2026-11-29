import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, green, gold, cream;
import 'quran.dart';

class MushafEntryPage extends StatelessWidget {
  const MushafEntryPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('القرآن الكريم')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
      Card(color: green, child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
        const Icon(Icons.menu_book, color: gold, size: 58),
        const Text('المصحف العثماني', style: TextStyle(color: cream, fontSize: 26,
          fontWeight: FontWeight.bold)),
        const Text('قراءة وطمأنينة في كل صفحة', style: TextStyle(color: gold)),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: () => Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => const MushafReader(resume: true))),
          icon: const Icon(Icons.auto_stories), label: const Text('افتح المصحف')),
      ]))),
      const SizedBox(height: 16),
      _action(context, 'فهرس السور', Icons.format_list_numbered, const SurahIndexPage()),
      _action(context, 'الأجزاء', Icons.layers, const JuzIndexPage()),
      _action(context, 'آخر قراءة', Icons.history, const MushafReader(resume: true)),
      _action(context, 'قراءة النص العثماني', Icons.text_fields, const QuranPage()),
    ])));

  Widget _action(BuildContext context, String title, IconData icon, Widget page) =>
    Card(color: green, child: ListTile(leading: Icon(icon, color: gold),
      title: Text(title, style: const TextStyle(color: cream)),
      trailing: const Icon(Icons.chevron_left, color: gold),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page))));
}

class SurahIndexPage extends StatefulWidget {
  const SurahIndexPage({super.key});
  @override
  State<SurahIndexPage> createState() => _SurahIndexPageState();
}
class _SurahIndexPageState extends State<SurahIndexPage> {
  String query = '';
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('فهرس السور')),
    body: FutureBuilder<QuranCorpus>(future: QuranCorpus.load(), builder: (context, snapshot) {
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final surahs = snapshot.data!.surahs.where((s) =>
        s.name.contains(query) || '${s.number}' == query).toList();
      return Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: TextField(
          decoration: const InputDecoration(hintText: 'اسم السورة أو رقمها',
            prefixIcon: Icon(Icons.search)),
          onChanged: (value) => setState(() => query = value.trim()))),
        Expanded(child: ListView.builder(itemCount: surahs.length, itemBuilder: (context, i) {
          final s = surahs[i];
          final page = qcf.getPageNumber(s.number, 1);
          return Card(color: green, child: ListTile(
            leading: CircleAvatar(backgroundColor: gold,
              child: Text('${s.number}', style: const TextStyle(color: emerald))),
            title: Text('سورة ${s.name}', style: const TextStyle(color: cream)),
            subtitle: Text('${s.count} آية · الصفحة $page', style: const TextStyle(color: gold)),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(
              builder: (_) => MushafReader(initialPage: page)))));
        })),
      ]);
    }));
}

class JuzIndexPage extends StatelessWidget {
  const JuzIndexPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('الأجزاء')),
    body: FutureBuilder<String>(
      future: rootBundle.loadString('assets/quran/juz_boundaries.json'),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final boundaries = jsonDecode(snapshot.data!) as List;
        return ListView.builder(itemCount: 30, itemBuilder: (context, i) {
      final start = boundaries[i] as List;
      final page = qcf.getPageNumber(start[0] as int, start[1] as int);
      return Card(color: green, child: ListTile(
        leading: CircleAvatar(backgroundColor: gold,
          child: Text('${i + 1}', style: const TextStyle(color: emerald))),
        title: Text('الجزء ${i + 1}', style: const TextStyle(color: cream)),
        subtitle: Text('الصفحة $page', style: const TextStyle(color: gold)),
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(
          builder: (_) => MushafReader(initialPage: page)))));
    });
      }));
}

class MushafReader extends StatefulWidget {
  const MushafReader({super.key, this.initialPage, this.resume = false});
  final int? initialPage;
  final bool resume;
  @override
  State<MushafReader> createState() => _MushafReaderState();
}
class _MushafReaderState extends State<MushafReader> {
  PageController? controller;
  SharedPreferences? prefs;
  int page = 1;
  double scale = 1;
  bool eyeComfort = true;
  bool dark = false;
  bool bookmarked = false;

  @override
  void initState() {
    super.initState();
    _start();
  }
  Future<void> _start() async {
    final p = await SharedPreferences.getInstance();
    final initial = (widget.initialPage ?? (widget.resume ? p.getInt('mushaf_page') : 1) ?? 1)
      .clamp(1, 604);
    if (!mounted) return;
    setState(() { prefs = p; page = initial; controller = PageController(initialPage: initial - 1);
      eyeComfort = p.getBool('mushaf_eye_comfort') ?? true;
      dark = p.getBool('mushaf_dark') ?? false;
      bookmarked = p.getInt('mushaf_bookmark') == initial; });
  }
  @override
  void dispose() { controller?.dispose(); super.dispose(); }
  void _go(int next) {
    if (next < 1 || next > 604) return;
    controller?.jumpToPage(next - 1);
  }
  @override
  Widget build(BuildContext context) {
    final currentController = controller;
    final surah = (qcf.getPageData(page).first['surah'] as num).toInt();
    final paper = dark ? const Color(0xFF1E1E1E) :
      eyeComfort ? const Color(0xFFF1E7D0) : const Color(0xFFFFFBF2);
    final ink = dark ? cream : const Color(0xFF302B24);
    return Scaffold(backgroundColor: paper,
      appBar: AppBar(backgroundColor: emerald,
        titleSpacing: 0,
        title: Text('سورة ${qcf.getSurahNameArabic(surah)}', maxLines: 1,
          overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
        actions: [
          IconButton(tooltip: 'القائمة', icon: const Icon(Icons.menu_book_outlined, size: 20),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
              builder: (_) => const MushafEntryPage()))),
          IconButton(tooltip: 'راحة العين', icon: Icon(
            eyeComfort ? Icons.visibility : Icons.visibility_outlined, size: 20,
            color: eyeComfort ? gold : cream),
            onPressed: () { setState(() => eyeComfort = !eyeComfort);
              prefs?.setBool('mushaf_eye_comfort', eyeComfort); }),
          IconButton(tooltip: 'الوضع الليلي', icon: Icon(Icons.nightlight_round,
            size: 20, color: dark ? gold : cream),
            onPressed: () { setState(() => dark = !dark);
              prefs?.setBool('mushaf_dark', dark); }),
          IconButton(tooltip: 'حفظ علامة الصفحة', icon: Icon(
            bookmarked ? Icons.bookmark : Icons.bookmark_border, size: 20,
            color: bookmarked ? gold : cream),
            onPressed: () { prefs?.setInt('mushaf_bookmark', page);
              setState(() => bookmarked = true); }),
        ]),
      body: currentController == null ? const Center(child: CircularProgressIndicator()) :
        SafeArea(child: Column(children: [
          Expanded(child: qcf.PageviewQuran(controller: currentController,
            initialPageNumber: page, sp: scale,
            theme: dark ? qcf.QcfThemeData.dark() : qcf.QcfThemeData(
              pageBackgroundColor: paper, verseTextColor: ink,
              verseNumberColor: const Color(0xFF967C59),
              basmalaColor: ink, headerTextColor: ink),
            onPageChanged: (value) { setState(() { page = value;
              bookmarked = prefs?.getInt('mushaf_bookmark') == value; });
              prefs?.setInt('mushaf_page', value); })),
          ColoredBox(color: paper, child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            IconButton(tooltip: 'الصفحة السابقة', icon: Icon(Icons.chevron_right, color: ink),
              onPressed: page > 1 ? () => _go(page - 1) : null),
            PopupMenuButton<double>(tooltip: 'تكبير أو تصغير',
              onSelected: (value) => setState(() => scale = value),
              itemBuilder: (_) => const [
                PopupMenuItem(value: .85, child: Text('خط أصغر')),
                PopupMenuItem(value: 1.0, child: Text('الحجم الطبيعي')),
                PopupMenuItem(value: 1.15, child: Text('خط أكبر')),
              ],
              child: Padding(padding: const EdgeInsets.all(12),
                child: Text('$page / 604', style: TextStyle(color: ink)))),
            IconButton(tooltip: 'الصفحة التالية', icon: Icon(Icons.chevron_left, color: ink),
              onPressed: page < 604 ? () => _go(page + 1) : null),
          ])),
        ])));
  }
}
