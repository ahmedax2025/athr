import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_mini_player.dart';
import 'daily_wird.dart';
import 'mushaf_reader.dart';
import 'quran.dart';
import 'quran_radio.dart';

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
  final TextEditingController _surahCtrl = TextEditingController();
  final TextEditingController _verseCtrl = TextEditingController();
  String _surahQuery = '';
  String _surahPlaceFilter = 'all'; // all, makkah, madinah
  String _verseQuery = '';
  List<QuranSearchHit> _verseHits = [];
  QuranCorpus? _corpus;

  @override
  void initState() {
    super.initState();
    QuranCorpus.load().then((c) {
      if (!mounted) return;
      setState(() => _corpus = c);
      if (_verseCtrl.text.trim().isNotEmpty) {
        _runVerseSearch(_verseCtrl.text);
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _surahCtrl.dispose();
    _verseCtrl.dispose();
    super.dispose();
  }

  void _runVerseSearch(String raw) {
    final trimmed = raw.trim();
    final norm = QuranCorpus.normalizeForSearch(trimmed);
    setState(() {
      _verseQuery = norm;
      if (norm.length < 2 || _corpus == null) {
        _verseHits = [];
      } else {
        _verseHits = _corpus!.searchVerses(trimmed);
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
          bottomNavigationBar: const AthrMiniPlayerBar(),
          appBar: AppBar(
            title: const Text('فهرس القرآن الكريم'),
            actions: [
              IconButton(
                tooltip: 'راديو القرآن الكريم',
                icon: const Icon(Icons.radio_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const QuranRadioPage(),
                  ),
                ),
              ),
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
    final normalizedQuery = QuranCorpus.normalizeForSearch(_surahQuery);
    final lastPage = settings.lastMushafPage;
    final lastSurah =
        (qcf.getPageData(lastPage).first['surah'] as num).toInt();

    final surahs = List.generate(114, (index) {
      final num = index + 1;
      final name = qcf.getSurahNameArabic(num);
      final count = _corpus != null
          ? _corpus!.surahs[index].count
          : qcf.getVerseCount(num);
      final isMakkah = qcf.getPlaceOfRevelation(num) == 'Makkah';
      final place = isMakkah ? 'مكية' : 'مدنية';
      final startPage = qcf.getPageNumber(num, 1);
      return (
        number: num,
        name: name,
        count: count,
        place: place,
        isMakkah: isMakkah,
        page: startPage,
      );
    }).where((s) {
      if (_surahPlaceFilter == 'makkah' && !s.isMakkah) return false;
      if (_surahPlaceFilter == 'madinah' && s.isMakkah) return false;
      if (normalizedQuery.isEmpty) return true;
      return QuranCorpus.normalizeForSearch(s.name).contains(normalizedQuery) ||
          '${s.number}' == _surahQuery;
    }).toList();

    const quickSurahs = <(String label, int surahNum)>[
      ('البقرة', 2),
      ('الكهف', 18),
      ('يس', 36),
      ('الرحمن', 55),
      ('الواقعة', 56),
      ('الملك', 67),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TextField(
            controller: _surahCtrl,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'ابحث باسم السورة أو رقمها (1 - 114)',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _surahQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _surahCtrl.clear();
                        setState(() => _surahQuery = '');
                      },
                    )
                  : null,
            ),
            onChanged: (v) => setState(() => _surahQuery = v.trim()),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          child: Row(
            children: [
              ChoiceChip(
                label: const Text('الكل (114)', style: TextStyle(fontSize: 12)),
                selected: _surahPlaceFilter == 'all',
                onSelected: (_) => setState(() => _surahPlaceFilter = 'all'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('مكية (86)', style: TextStyle(fontSize: 12)),
                selected: _surahPlaceFilter == 'makkah',
                onSelected: (_) =>
                    setState(() => _surahPlaceFilter = 'makkah'),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('مدنية (28)', style: TextStyle(fontSize: 12)),
                selected: _surahPlaceFilter == 'madinah',
                onSelected: (_) =>
                    setState(() => _surahPlaceFilter = 'madinah'),
              ),
              const SizedBox(width: 10),
              for (final q in quickSurahs) ...[
                ActionChip(
                  avatar: const Icon(
                    Icons.bolt_rounded,
                    size: 14,
                    color: AthrPalette.goldDark,
                  ),
                  label: Text(q.$1, style: const TextStyle(fontSize: 12)),
                  onPressed: () => _openPage(qcf.getPageNumber(q.$2, 1)),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AthrPalette.gold.withValues(alpha: 0.45),
                width: 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: ListView.separated(
              itemCount: surahs.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                thickness: 0.8,
                color: AthrPalette.gold.withValues(alpha: 0.28),
              ),
              itemBuilder: (context, i) {
                final s = surahs[i];
                final isCurrent = s.number == lastSurah;
                final isDark = Theme.of(context).brightness == Brightness.dark;
                final rowBg = isCurrent
                    ? (isDark
                        ? AthrPalette.petroleumMid
                        : const Color(0xFFE7DEC9))
                    : (i.isEven
                        ? (isDark
                            ? AthrPalette.surfaceDark
                            : AthrPalette.paperLight)
                        : (isDark
                            ? AthrPalette.canvasDark
                            : const Color(0xFFEEE6D6)));
                const sideBg = AthrPalette.petroleumDeep;

                return Material(
                  color: rowBg,
                  child: InkWell(
                    onTap: () => _openPage(s.page),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Right dark strip: Surah number
                          Container(
                            width: 46,
                            color: isCurrent
                                ? AthrPalette.petroleum
                                : sideBg,
                            alignment: Alignment.center,
                            child: Text(
                              '${s.number}',
                              style: TextStyle(
                                color: isCurrent
                                    ? AthrPalette.goldLight
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          // Center: Surah Name (Amiri)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  'سورة ${s.name}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: 23,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? (isCurrent
                                            ? AthrPalette.goldLight
                                            : AthrPalette.inkDark)
                                        : AthrPalette.inkLight,
                                    height: 1.2,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Verses count ("آياتها\n42")
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 6,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'آياتها',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: isDark
                                        ? AthrPalette.inkMutedDark
                                        : AthrPalette.inkMutedLight,
                                  ),
                                ),
                                Text(
                                  '${s.count}',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? AthrPalette.inkDark
                                        : AthrPalette.inkLight,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Makki (Kaaba) / Madani (Nabawi Dome) icon + label
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size(22, 22),
                                  painter: _RevelationPlacePainter(
                                    isMakkah: s.isMakkah,
                                    isDark: isDark,
                                  ),
                                ),
                                Text(
                                  s.place,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: isDark
                                        ? AthrPalette.inkMutedDark
                                        : AthrPalette.inkMutedLight,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Left dark strip: Page number
                          Container(
                            width: 50,
                            color: isCurrent
                                ? AthrPalette.petroleum
                                : sideBg,
                            alignment: Alignment.center,
                            child: Text(
                              '${s.page}',
                              style: TextStyle(
                                color: isCurrent
                                    ? AthrPalette.goldLight
                                    : Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.5,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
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
        final doneCount = settings.soloJuzCompleted.length;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
              child: SatinCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    AnimatedProgressRing(
                      progress: doneCount / 30.0,
                      size: 40,
                      strokeWidth: 4,
                      child: Text(
                        '$doneCount',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        doneCount == 30
                            ? 'الحمد لله، أتممت الأجزاء الثلاثين كاملة'
                            : 'الأجزاء المكتملة: $doneCount من 30 جزءًا · اختر جزءًا للقراءة المركزة',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                itemCount: 30,
                itemBuilder: (context, i) {
                  final juzNum = i + 1;
                  final start = boundaries[i] as List;
                  final surahNum = start[0] as int;
                  final verseNum = start[1] as int;
                  final startPage = qcf.getPageNumber(surahNum, verseNum);
                  final isDone = settings.soloJuzCompleted.contains(juzNum);
                  final savedPage = settings.soloJuzSavedPage(juzNum);

                  return Card(
                    child: ListTile(
                      leading: _SurahOctagonBadge(
                        number: juzNum,
                        completed: isDone,
                      ),
                      title: Text(
                        'الجزء ${arabicJuzOrdinals[i]}',
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        'يبدأ من سورة ${qcf.getSurahNameArabic(surahNum)} · الآية $verseNum'
                        '${savedPage != null && !isDone ? ' · آخر صفحة: $savedPage' : ''}',
                      ),
                      trailing: isDone
                          ? const Icon(
                              Icons.verified_rounded,
                              color: AthrPalette.success,
                            )
                          : Text(
                              'ص $startPage',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AthrPalette.goldDark,
                              ),
                            ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => SoloJuzReader(juz: juzNum),
                        ),
                      ),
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

  Widget _buildSearchTab() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: TextField(
            controller: _verseCtrl,
            decoration: InputDecoration(
              hintText: 'ابحث بكلمة، جزء من آية، أو اسم سورة (مثل: الرحمن)...',
              prefixIcon: const Icon(Icons.manage_search_rounded),
              suffixIcon: _verseCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _verseCtrl.clear();
                        _runVerseSearch('');
                      },
                    )
                  : null,
            ),
            onChanged: _runVerseSearch,
          ),
        ),
        if (_verseQuery.length >= 2)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                _verseHits.length >= 120
                    ? 'عرض أول 120 نتيجة مطابقة'
                    : 'عدد النتائج: ${_verseHits.length}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isDark
                          ? AthrPalette.goldLight
                          : AthrPalette.petroleum,
                    ),
              ),
            ),
          ),
        Expanded(
          child: _corpus == null
              ? const Center(child: CircularProgressIndicator())
              : _verseQuery.length < 2
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'اكتب حرفين على الأقل للبحث في القرآن الكريم بالكامل دون إنترنت.\nيدعم البحث مع التشكيل وبدونه ومعالجة الهمزات والألف.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : _verseHits.isEmpty
                      ? const Center(child: Text('لم يُعثر على نتائج مطابقة'))
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          itemCount: _verseHits.length,
                          itemBuilder: (context, i) {
                            final hit = _verseHits[i];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: SatinCard(
                                onTap: () => _openPage(hit.page),
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'سورة ${hit.surahName} · الآية ${hit.verse}',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: isDark
                                                ? AthrPalette.goldLight
                                                : AthrPalette.petroleum,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AthrPalette.gold
                                                .withValues(alpha: 0.16),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            'صفحة ${hit.page}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    _highlightedVerseText(context, hit),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _highlightedVerseText(BuildContext context, QuranSearchHit hit) {
    final baseStyle = TextStyle(
      fontFamily: 'Amiri',
      fontSize: 20,
      height: 1.75,
      color: Theme.of(context).colorScheme.onSurface,
    );
    if (hit.matchStart < 0 ||
        hit.matchEnd <= hit.matchStart ||
        hit.matchEnd > hit.text.length) {
      return Text(hit.text, style: baseStyle);
    }
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: hit.text.substring(0, hit.matchStart)),
          TextSpan(
            text: hit.text.substring(hit.matchStart, hit.matchEnd),
            style: TextStyle(
              backgroundColor: AthrPalette.gold.withValues(alpha: 0.34),
              color: Theme.of(context).brightness == Brightness.dark
                  ? AthrPalette.goldLight
                  : AthrPalette.petroleumDeep,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(text: hit.text.substring(hit.matchEnd)),
        ],
      ),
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
  const _SurahOctagonBadge({required this.number, this.completed = false});
  final int number;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 44,
      height: 44,
      child: CustomPaint(
        painter: _OctagonStarPainter(completed: completed),
        child: Center(
          child: Text(
            '$number',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 13,
              color: completed
                  ? AthrPalette.petroleumDeep
                  : isDark
                      ? AthrPalette.goldLight
                      : AthrPalette.petroleumDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _OctagonStarPainter extends CustomPainter {
  const _OctagonStarPainter({this.completed = false});
  final bool completed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = math.min(size.width, size.height) * 0.44;
    final fill = Paint()
      ..color = completed
          ? AthrPalette.goldLight
          : AthrPalette.gold.withValues(alpha: 0.22)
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
  bool shouldRepaint(covariant _OctagonStarPainter oldDelegate) =>
      oldDelegate.completed != completed;
}

class _RevelationPlacePainter extends CustomPainter {
  const _RevelationPlacePainter({
    required this.isMakkah,
    required this.isDark,
  });

  final bool isMakkah;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (isMakkah) {
      // Kaaba cube with gold Kiswah band
      final body = Paint()..color = const Color(0xFF1A1E20);
      final gold = Paint()..color = AthrPalette.gold;
      final border = Paint()
        ..color = isDark ? AthrPalette.goldLight : const Color(0xFF3A3A3A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0;

      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.14, h * 0.16, w * 0.72, h * 0.70),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(rect, body);
      canvas.drawRRect(rect, border);
      canvas.drawRect(
        Rect.fromLTWH(w * 0.14, h * 0.30, w * 0.72, h * 0.13),
        gold,
      );
      canvas.drawRect(
        Rect.fromLTWH(w * 0.44, h * 0.56, w * 0.12, h * 0.28),
        gold,
      );
    } else {
      // Green Dome of Al-Masjid an-Nabawi
      final dome = Paint()..color = const Color(0xFF2B6F5B);
      final base = Paint()..color = AthrPalette.petroleum;
      final gold = Paint()..color = AthrPalette.gold;

      final domePath = Path()
        ..moveTo(w * 0.18, h * 0.58)
        ..quadraticBezierTo(w * 0.50, h * 0.08, w * 0.82, h * 0.58)
        ..close();
      canvas.drawPath(domePath, dome);
      canvas.drawCircle(Offset(w * 0.50, h * 0.14), w * 0.055, gold);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * 0.58, w * 0.72, h * 0.28),
          const Radius.circular(2),
        ),
        base,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RevelationPlacePainter oldDelegate) =>
      oldDelegate.isMakkah != isMakkah || oldDelegate.isDark != isDark;
}
