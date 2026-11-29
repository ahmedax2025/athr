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
      Container(padding: const EdgeInsets.all(25), decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight,
          end: Alignment.bottomLeft, colors: [Color(0xFF1C6A54), green, emerald]),
        borderRadius: BorderRadius.circular(28), border: Border.all(color: gold),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25),
          blurRadius: 22, offset: const Offset(0, 10))]),
        child: Column(children: [
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(
          color: gold.withValues(alpha: .13), shape: BoxShape.circle),
          child: const Icon(Icons.menu_book, color: gold, size: 54)),
        const SizedBox(height: 10),
        const Text('المصحف العثماني', style: TextStyle(color: cream, fontSize: 26,
          fontWeight: FontWeight.bold)),
        const Text('قراءة وطمأنينة في كل صفحة', style: TextStyle(color: cream)),
        const SizedBox(height: 16),
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: gold,
          foregroundColor: emerald, minimumSize: const Size(double.infinity, 48)),
          onPressed: () => Navigator.push(context,
          MaterialPageRoute<void>(builder: (_) => const MushafReader(resume: true))),
          icon: const Icon(Icons.auto_stories), label: const Text('افتح المصحف')),
      ])),
      const SizedBox(height: 13),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8,
        childAspectRatio: 1.12, children: [
          _action(context, 'فهرس السور', Icons.menu_book_outlined, const SurahIndexPage()),
          _action(context, 'الأجزاء', Icons.layers, const JuzIndexPage()),
          _action(context, 'الصفحات', Icons.article_outlined, const PageJumpPage()),
          _action(context, 'علاماتي', Icons.bookmark_border, const BookmarkPage()),
          _action(context, 'آخر قراءة', Icons.history, const MushafReader(resume: true)),
          _action(context, 'النص العثماني', Icons.text_fields, const QuranPage()),
        ]),
      const SizedBox(height: 12),
      FutureBuilder<SharedPreferences>(future: SharedPreferences.getInstance(),
        builder: (context, snapshot) {
          final page = (snapshot.data?.getInt('mushaf_page') ?? 1).clamp(1, 604);
          return InkWell(borderRadius: BorderRadius.circular(21),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(
              builder: (_) => const MushafReader(resume: true))),
            child: Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(
              color: green, borderRadius: BorderRadius.circular(21),
              border: Border.all(color: gold)), child: Row(children: [
                const CircleAvatar(backgroundColor: gold,
                  child: Icon(Icons.play_arrow, color: emerald)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [const Text('متابعة القراءة', style: TextStyle(color: gold,
                      fontWeight: FontWeight.bold)),
                    Text('الصفحة $page من 604', style: const TextStyle(color: cream)),
                    LinearProgressIndicator(value: page / 604,
                      color: gold, backgroundColor: emerald)])),
              ])));
        }),
    ])));

  Widget _action(BuildContext context, String title, IconData icon, Widget page) =>
    InkWell(borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
      child: Container(decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF155D4B), emerald]),
        borderRadius: BorderRadius.circular(18), border: Border.all(color: gold)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(icon, color: gold, size: 29), const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(title,
            style: const TextStyle(color: cream, fontWeight: FontWeight.bold))),
        ])));
}

class PageJumpPage extends StatelessWidget {
  const PageJumpPage({super.key});
  @override
  Widget build(BuildContext context) {
    final page = TextEditingController();
    return Scaffold(appBar: AppBar(title: const Text('اذهب إلى صفحة')),
      body: SafeArea(child: Padding(padding: const EdgeInsets.all(20),
        child: Column(children: [
          TextField(controller: page, keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'رقم الصفحة (1 إلى 604)')),
          const SizedBox(height: 14),
          FilledButton(onPressed: () {
            final number = int.tryParse(page.text);
            if (number == null || number < 1 || number > 604) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('اكتب رقم صفحة من 1 إلى 604')));
              return;
            }
            Navigator.pushReplacement(context, MaterialPageRoute<void>(
              builder: (_) => MushafReader(initialPage: number)));
          }, child: const Text('افتح الصفحة')),
        ]))));
  }
}

class BookmarkPage extends StatelessWidget {
  const BookmarkPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('علامتي')),
    body: FutureBuilder<SharedPreferences>(future: SharedPreferences.getInstance(),
      builder: (context, snapshot) {
        final page = snapshot.data?.getInt('mushaf_bookmark');
        if (page == null) return const Center(child: Text('لم تحفظ علامة بعد'));
        return Center(child: FilledButton.icon(icon: const Icon(Icons.bookmark),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => MushafReader(initialPage: page))),
          label: Text('افتح الصفحة $page')));
      }));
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
  // QCF multiplies its page-specific font size by sp; fit it to the viewport.
  double scale = .90;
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
      bookmarked = p.getInt('mushaf_bookmark') == initial;
      scale = (p.getDouble('mushaf_scale') ?? .90).clamp(.82, 1.0);
    });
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
          Expanded(child: LayoutBuilder(builder: (context, viewport) {
            // QcfPage uses MediaQuery.size for its inner scroll area.
            // Match that size to the space left by our bars, not the whole screen.
            final available = Size(viewport.maxWidth, viewport.maxHeight);
            final widthFactor = (available.width / 392.0).clamp(.86, 1.08);
            final lineFactor = (available.height / 760.0).clamp(.72, .90);
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(size: available,
                textScaler: TextScaler.noScaling),
              child: qcf.PageviewQuran(
                controller: currentController,
                initialPageNumber: page,
                sp: scale * widthFactor,
                h: lineFactor,
                theme: dark ? qcf.QcfThemeData.dark() : qcf.QcfThemeData(
                  pageBackgroundColor: paper, verseTextColor: ink,
                  verseNumberColor: const Color(0xFF967C59),
                  basmalaColor: ink, headerTextColor: ink),
                onPageChanged: (value) {
                  setState(() {
                    page = value;
                    bookmarked = prefs?.getInt('mushaf_bookmark') == value;
                  });
                  prefs?.setInt('mushaf_page', value);
                },
              ),
            );
          })),
          ColoredBox(color: paper, child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            IconButton(tooltip: 'الصفحة السابقة', icon: Icon(Icons.chevron_right, color: ink),
              onPressed: page > 1 ? () => _go(page - 1) : null),
            PopupMenuButton<double>(tooltip: 'تكبير أو تصغير',
              onSelected: (value) {
                setState(() => scale = value);
                prefs?.setDouble('mushaf_scale', value);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: .82, child: Text('خط أصغر')),
                PopupMenuItem(value: .90, child: Text('الحجم الطبيعي')),
                PopupMenuItem(value: 1.0, child: Text('خط أكبر')),
              ],
              child: Padding(padding: const EdgeInsets.all(12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$page / 604', style: TextStyle(color: ink,
                    fontWeight: FontWeight.bold)),
                  Text('حجم الخط', style: TextStyle(color: ink, fontSize: 10)),
                ]))),
            IconButton(tooltip: 'الصفحة التالية', icon: Icon(Icons.chevron_left, color: ink),
              onPressed: page < 604 ? () => _go(page + 1) : null),
          ])),
        ])));
  }
}
