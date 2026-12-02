import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'daily_wird.dart';
import 'mushaf_reader.dart';
import 'quran.dart';

class QuranIndexPage extends StatefulWidget {
  const QuranIndexPage({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  State<QuranIndexPage> createState() => _QuranIndexPageState();
}

class _QuranIndexPageState extends State<QuranIndexPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs =
      TabController(length: 4, vsync: this, initialIndex: widget.initialTab);
  final settings = AppSettingsController.instance;
  String _surahQuery = '';
  String _verseQuery = '';
  List<Map<String, dynamic>> _verseHits = [];

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _runVerseSearch(String raw) {
    final normalized = qcf.normalise(raw.trim());
    setState(() {
      _verseQuery = raw.trim();
      if (normalized.length < 2) {
        _verseHits = [];
      } else {
        final res = qcf.searchWords(normalized);
        _verseHits = List<Map<String, dynamic>>.from(res['result'] as List);
      }
    });
  }

  void _openPage(int page) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => MushafReader(initialPage: page),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final lastPage = settings.lastMushafPage;
        final lastSurah = (qcf.getPageData(lastPage).first['surah'] as num).toInt();

        return Scaffold(
          appBar: AppBar(
            title: const Text('فهرس القرآن الكريم'),
            actions: [
              IconButton(
                tooltip: 'اذهب إلى صفحة',
                icon: const Icon(Icons.pin_outlined),
                onPressed: () => _showPageJumpDialog(context),
              ),
              IconButton(
                tooltip: 'وردك اليومي',
                icon: const Icon(Icons.track_changes_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const DailyWirdPage()),
                ),
              ),
            ],
            bottom: TabBar(
              controller: _tabs,
              indicatorColor: AthrPalette.goldLight,
              labelColor: AthrPalette.goldLight,
              unselectedLabelColor: AthrPalette.inkDark.withValues(alpha: 0.72),
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              tabs: const [
                Tab(text: 'السور (114)'),
                Tab(text: 'الأجزاء (30)'),
                Tab(text: 'بحث الآيات'),
                Tab(text: 'العلامات'),
              ],
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: SatinCard(
                  darkAccent: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const MushafReader(resume: true),
                    ),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: AthrPalette.gold,
                        foregroundColor: AthrPalette.petroleumDeep,
                        child: Icon(Icons.auto_stories_rounded),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'استكمال القراءة',
                              style: TextStyle(
                                color: AthrPalette.goldLight,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              'سورة ${qcf.getSurahNameArabic(lastSurah)} · الصفحة $lastPage من 604',
                              style: const TextStyle(
                                color: AthrPalette.inkDark,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_left_rounded,
                        color: AthrPalette.goldLight,
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _buildSurahTab(),
                    _buildJuzTab(),
                    _buildSearchTab(),
                    _buildBookmarksTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSurahTab() {
    final normalizedQuery = qcf.normalise(_surahQuery);
    return FutureBuilder<QuranCorpus>(
      future: QuranCorpus.load(),
      builder: (context, snapshot) {
        final surahs = List.generate(114, (index) {
          final num = index + 1;
          final name = qcf.getSurahNameArabic(num);
          final count = snapshot.hasData
              ? snapshot.data!.surahs[index].count
              : qcf.getVerseCount(num);
          final place = qcf.getPlaceOfRevelation(num) == 'Makkah' ? 'مكية' : 'مدنية';
          final startPage = qcf.getPageNumber(num, 1);
          return (
            number: num,
            name: name,
            count: count,
            place: place,
            page: startPage,
          );
        }).where((s) {
          if (normalizedQuery.isEmpty) return true;
          return qcf.normalise(s.name).contains(normalizedQuery) ||
              '${s.number}' == _surahQuery;
        }).toList();

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'ابحث باسم السورة أو رقمها (1 - 114)',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _surahQuery = v.trim()),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: surahs.length,
                itemBuilder: (context, i) {
                  final s = surahs[i];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: _SurahOctagonBadge(number: s.number),
                      title: Text(
                        'سورة ${s.name}',
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AthrPalette.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              s.place,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${s.count} آية'),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'ص ${s.page}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: AthrPalette.goldDark,
                            ),
                          ),
                          const Icon(Icons.chevron_left_rounded, size: 18),
                        ],
                      ),
                      onTap: () => _openPage(s.page),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildJuzTab() {
    return FutureBuilder<String>(
      future: rootBundle.loadString('assets/quran/juz_boundaries.json'),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final boundaries = jsonDecode(snapshot.data!) as List;
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: 30,
          itemBuilder: (context, i) {
            final start = boundaries[i] as List;
            final surahNum = start[0] as int;
            final verseNum = start[1] as int;
            final startPage = qcf.getPageNumber(surahNum, verseNum);
            return Card(
              child: ListTile(
                leading: _SurahOctagonBadge(number: i + 1),
                title: Text(
                  'الجزء ${i + 1}',
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Text(
                  'يبدأ من سورة ${qcf.getSurahNameArabic(surahNum)} · الآية $verseNum',
                ),
                trailing: Text(
                  'ص $startPage',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AthrPalette.goldDark,
                  ),
                ),
                onTap: () => _openPage(startPage),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSearchTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'اكتب كلمة أو جملة من القرآن الكريم...',
              prefixIcon: Icon(Icons.manage_search_rounded),
            ),
            onChanged: _runVerseSearch,
          ),
        ),
        Expanded(
          child: _verseQuery.length < 2
              ? const Center(
                  child: Text('اكتب حرفين على الأقل للبحث في الآيات'),
                )
              : _verseHits.isEmpty
                  ? const Center(child: Text('لم يُعثر على نتائج مطابقة'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      itemCount: _verseHits.length,
                      itemBuilder: (context, i) {
                        final hit = _verseHits[i];
                        final surah = (hit['suraNumber'] as num).toInt();
                        final verse = (hit['verseNumber'] as num).toInt();
                        final page = qcf.getPageNumber(surah, verse);
                        final text = qcf.getVerse(surah, verse);
                        return Card(
                          child: ListTile(
                            title: Text(
                              text,
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 19,
                                height: 1.7,
                              ),
                            ),
                            subtitle: Text(
                              'سورة ${qcf.getSurahNameArabic(surah)} · الآية $verse · صفحة $page',
                              style: const TextStyle(
                                color: AthrPalette.goldDark,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onTap: () => _openPage(page),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildBookmarksTab() {
    final marks = settings.bookmarks;
    if (marks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'لا توجد علامات مرجعية محفوظة بعد.\nاضغط على أيقونة العلامة أو اضغط مطولًا على أي آية داخل المصحف لإضافة علامة.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: marks.length,
      itemBuilder: (context, i) {
        final bm = marks[i];
        final surahName = qcf.getSurahNameArabic(bm.surah);
        return Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AthrPalette.petroleum,
              child: Icon(Icons.bookmark_rounded, color: AthrPalette.goldLight),
            ),
            title: Text(
              bm.label ??
                  (bm.verse != null
                      ? 'سورة $surahName · الآية ${bm.verse}'
                      : 'سورة $surahName'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text('الصفحة ${bm.page} من 604'),
            trailing: IconButton(
              tooltip: 'حذف العلامة',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => settings.removeBookmark(bm),
            ),
            onTap: () => _openPage(bm.page),
          ),
        );
      },
    );
  }

  Future<void> _showPageJumpDialog(BuildContext context) async {
    final ctrl = TextEditingController();
    final page = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الانتقال إلى صفحة'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'رقم الصفحة (1 - 604)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final n = int.tryParse(ctrl.text.trim());
              if (n != null && n >= 1 && n <= 604) {
                Navigator.pop(ctx, n);
              }
            },
            child: const Text('انتقال'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (page != null && mounted) _openPage(page);
  }
}

class _SurahOctagonBadge extends StatelessWidget {
  const _SurahOctagonBadge({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: CustomPaint(
        painter: _OctagonStarPainter(),
        child: Center(
          child: Text(
            '$number',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: AthrPalette.petroleumDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _OctagonStarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.44;
    final fill = Paint()
      ..color = AthrPalette.gold.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = AthrPalette.goldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final path = Path();
    for (var i = 0; i < 8; i++) {
      final angle = (i * math.pi / 4) - math.pi / 8;
      final pt = Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, fill);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
