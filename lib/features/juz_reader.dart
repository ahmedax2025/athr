import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';
import 'mushaf_reader.dart';
import 'quran.dart';

class _JuzBounds {
  const _JuzBounds({
    required this.startPage,
    required this.endPage,
    required this.startSurah,
    required this.startVerse,
    required this.endSurah,
    required this.endVerse,
    required this.verses,
  });

  final int startPage;
  final int endPage;
  final int startSurah;
  final int startVerse;
  final int endSurah;
  final int endVerse;
  final List<(int, Verse)> verses;
}

/// Strictly bounded Juz reader for Group Khatmas.
/// Supports both authentic Madani QCF pages (clamped to the Juz range) and
/// Uthmani verse-bounded reading, preserving position independently per
/// khatma+part without polluting or reading pages outside the assigned Juz.
class JuzReader extends StatefulWidget {
  const JuzReader({
    super.key,
    required this.code,
    required this.part,
    this.khatmaTitle = '',
    this.dedicatedTo,
    this.dedications = const [],
    this.onAllCompleted,
  });

  final String code;
  final int part;
  final String khatmaTitle;
  final String? dedicatedTo;
  final List<KhatmaDedicationPerson> dedications;
  final VoidCallback? onAllCompleted;

  @override
  State<JuzReader> createState() => _JuzReaderState();
}

class _JuzReaderState extends State<JuzReader> {
  final settings = AppSettingsController.instance;
  final MushafZoomController _zoomCtrl = MushafZoomController();
  late final Future<_JuzBounds> _boundsFuture = _loadBounds();
  PageController? _pageController;
  int _currentMushafPage = 1;
  int _textPage = 0;
  bool _useTextMode = false;
  bool _submitting = false;
  bool _isZoomed = false;
  bool _fullscreen = false;
  static const _versesPerPage = 12;

  String get _mushafPosKey => 'khatma_${widget.code}_${widget.part}_mushaf_page';
  String get _textPosKey => 'khatma_${widget.code}_${widget.part}_position';

  Future<_JuzBounds> _loadBounds() async {
    final corpus = await QuranCorpus.load();
    final raw = jsonDecode(
      await rootBundle.loadString('assets/quran/juz_boundaries.json'),
    ) as List;
    final boundaries =
        raw.map((item) => ((item as List)[0] as int, item[1] as int)).toList();
    if (boundaries.length != 31 || widget.part < 1 || widget.part > 30) {
      throw const FormatException('Juz boundaries invalid');
    }
    final start = boundaries[widget.part - 1];
    final nextStart = boundaries[widget.part];

    final verses = <(int, Verse)>[];
    for (var surah = start.$1;
        surah <= (nextStart.$1 == 115 ? 114 : nextStart.$1);
        surah++) {
      for (final verse in corpus.verses[surah - 1]) {
        if (surah == start.$1 && verse.number < start.$2) continue;
        if (surah == nextStart.$1 && verse.number >= nextStart.$2) break;
        verses.add((surah, verse));
      }
    }

    final firstTuple = verses.first;
    final lastTuple = verses.last;
    final startPage = qcf.getPageNumber(firstTuple.$1, firstTuple.$2.number);
    final endPage = qcf.getPageNumber(lastTuple.$1, lastTuple.$2.number);

    final prefs = await SharedPreferences.getInstance();
    final savedMushaf =
        (prefs.getInt(_mushafPosKey) ?? startPage).clamp(startPage, endPage);
    final maxTextPage = ((verses.length - 1) ~/ _versesPerPage).clamp(0, 999);
    final savedText = (prefs.getInt(_textPosKey) ?? 0).clamp(0, maxTextPage);

    if (mounted) {
      setState(() {
        _currentMushafPage = savedMushaf;
        _textPage = savedText;
        _pageController = PageController(initialPage: savedMushaf - startPage);
      });
    }

    return _JuzBounds(
      startPage: startPage,
      endPage: endPage,
      startSurah: firstTuple.$1,
      startVerse: firstTuple.$2.number,
      endSurah: lastTuple.$1,
      endVerse: lastTuple.$2.number,
      verses: verses,
    );
  }

  @override
  void dispose() {
    _zoomCtrl.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  Future<void> _saveMushafPage(int page) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_mushafPosKey, page);
  }

  Future<void> _moveTextPage(int next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_textPosKey, next);
    if (mounted) setState(() => _textPage = next);
  }

  List<KhatmaDedicationPerson> get _effectiveDedications {
    if (widget.dedications.isNotEmpty) return widget.dedications;
    final legacy = (widget.dedicatedTo ?? '').trim();
    if (legacy.isNotEmpty) {
      return [KhatmaDedicationPerson(name: legacy, status: 'deceased')];
    }
    return const [];
  }

  Future<void> _finish(BuildContext context) async {
    if (_submitting) return;
    final recipients = _effectiveDedications;
    final dua = KhatmaGrammarHelper.buildDua(recipients);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, color: AthrPalette.goldDark),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'إتمام الجزء ${widget.part}',
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'تأكد من إتمام قراءة الجزء ${widget.part} كاملًا، ثم ادعُ بهذا الدعاء المبارك:',
                style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      AthrPalette.petroleumDeep,
                      AthrPalette.petroleum,
                    ],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AthrPalette.goldLight.withValues(alpha: 0.78),
                    width: 1.4,
                  ),
                ),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AthrPalette.gold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        '✦ دعاء إهداء ثواب التلاوة ✦',
                        style: TextStyle(
                          color: AthrPalette.goldLight,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      dua,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                        height: 1.85,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('العودة'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.check_circle_rounded, size: 18),
            label: const Text('أتممت الجزء'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final navigator = Navigator.of(context);
    setState(() => _submitting = true);
    try {
      final allDone = await KhatmaService.instance!
          .complete(widget.code, widget.part);
      if (mounted) {
        await navigator.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => JuzCompletionCelebrationPage(
              part: widget.part,
              khatmaTitle: widget.khatmaTitle,
              recipients: recipients,
              allDone: allDone,
              onAllCompleted: widget.onAllCompleted,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAthrSnack(context, KhatmaService.friendlyFirebaseError(e));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNight = settings.mushafPaper == 'night';
    final paperColor = isNight
        ? const Color(0xFF101F23)
        : const Color(0xFFF6EFE0);
    final inkColor =
        isNight ? const Color(0xFFF1E9DA) : const Color(0xFF1E2828);

    return Scaffold(
      backgroundColor: paperColor,
      appBar: AppBar(
        title: Text('الجزء ${widget.part}'),
        actions: [
          IconButton(
            tooltip: _useTextMode ? 'المصحف المصور' : 'النص المتصل',
            icon: Icon(
              _useTextMode ? Icons.menu_book_rounded : Icons.text_fields_rounded,
            ),
            onPressed: () => setState(() => _useTextMode = !_useTextMode),
          ),
        ],
      ),
      body: FutureBuilder<_JuzBounds>(
        future: _boundsFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('تعذر تحميل الجزء: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final b = snapshot.data!;
          final totalPages = b.endPage - b.startPage + 1;
          final currentIndex =
              (_currentMushafPage - b.startPage).clamp(0, totalPages - 1);
          final progress = _useTextMode
              ? ((_textPage + 1) /
                      ((b.verses.length + _versesPerPage - 1) ~/
                          _versesPerPage))
                  .clamp(0.0, 1.0)
              : ((currentIndex + 1) / totalPages).clamp(0.0, 1.0);
          final atEnd = _useTextMode
              ? (_textPage + 1) >=
                  ((b.verses.length + _versesPerPage - 1) ~/ _versesPerPage)
              : _currentMushafPage >= b.endPage;

          return SafeArea(
            child: Column(
              children: [
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 4,
                  color: AthrPalette.gold,
                  backgroundColor: AthrPalette.petroleum.withValues(alpha: 0.15),
                ),
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _useTextMode
                            ? 'الجزء ${widget.part} · ${(progress * 100).round()}%'
                            : 'الجزء ${widget.part} · صفحة ${currentIndex + 1} من $totalPages (ص $_currentMushafPage)',
                        style: TextStyle(
                          color: inkColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        'محدود بآيات الجزء فقط',
                        style: TextStyle(
                          color: AthrPalette.goldDark,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      _useTextMode
                          ? _buildTextReader(b, inkColor)
                          : _pageController == null
                              ? const Center(child: CircularProgressIndicator())
                              : Directionality(
                                  textDirection: TextDirection.rtl,
                                  child: PageView.builder(
                                    controller: _pageController,
                                    physics: _isZoomed
                                        ? const NeverScrollableScrollPhysics()
                                        : const PageScrollPhysics(),
                                    itemCount: totalPages,
                                    onPageChanged: (idx) {
                                      final page = b.startPage + idx;
                                      setState(() => _currentMushafPage = page);
                                      _saveMushafPage(page);
                                    },
                                    itemBuilder: (context, idx) =>
                                        MushafPageCanvas(
                                      pageNumber: b.startPage + idx,
                                      paperColor: paperColor,
                                      inkColor: inkColor,
                                      verseNumberColor: isNight
                                          ? AthrPalette.goldLight
                                          : AthrPalette.goldDark,
                                      fontScale: settings.mushafScale,
                                      zoomController: _zoomCtrl,
                                      allowedSurahStart: b.startSurah,
                                      allowedVerseStart: b.startVerse,
                                      allowedSurahEnd: b.endSurah,
                                      allowedVerseEnd: b.endVerse,
                                      onTapPage: () => setState(
                                        () => _fullscreen = !_fullscreen,
                                      ),
                                      onZoomChanged: (z) {
                                        if (z != _isZoomed && mounted) {
                                          setState(() => _isZoomed = z);
                                        }
                                      },
                                    ),
                                  ),
                                ),
                      if (!_useTextMode)
                        Positioned(
                          bottom: 10,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: MushafZoomFloatingBar(
                              zoomController: _zoomCtrl,
                              visible: _isZoomed || _fullscreen,
                              fullscreen: _fullscreen,
                              onInteraction: () {},
                              onToggleFullscreen: () => setState(
                                () => _fullscreen = !_fullscreen,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: paperColor,
                    border: Border(
                      top: BorderSide(
                        color: AthrPalette.gold.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: _useTextMode
                            ? (_textPage > 0
                                ? () => _moveTextPage(_textPage - 1)
                                : null)
                            : (currentIndex > 0
                                ? () => _pageController
                                    ?.jumpToPage(currentIndex - 1)
                                : null),
                        child: const Text('السابق'),
                      ),
                      if (atEnd)
                        FilledButton.icon(
                          onPressed: _submitting ? null : () => _finish(context),
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(_submitting ? 'جارٍ الحفظ...' : 'أتممت الجزء'),
                        )
                      else
                        FilledButton(
                          onPressed: _useTextMode
                              ? () => _moveTextPage(_textPage + 1)
                              : () =>
                                  _pageController?.jumpToPage(currentIndex + 1),
                          child: const Text('التالي'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTextReader(_JuzBounds b, Color inkColor) {
    final current =
        b.verses.skip(_textPage * _versesPerPage).take(_versesPerPage).toList();
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        for (final (_, verse) in current)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${verse.text} ﴿${verse.number}﴾',
              textAlign: TextAlign.justify,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: inkColor,
                fontFamily: 'Amiri',
                fontSize: 25,
                height: 1.9,
              ),
            ),
          ),
      ],
    );
  }
}

class JuzCompletionCelebrationPage extends StatelessWidget {
  const JuzCompletionCelebrationPage({
    super.key,
    required this.part,
    required this.khatmaTitle,
    required this.recipients,
    required this.allDone,
    this.onAllCompleted,
  });

  final int part;
  final String khatmaTitle;
  final List<KhatmaDedicationPerson> recipients;
  final bool allDone;
  final VoidCallback? onAllCompleted;

  @override
  Widget build(BuildContext context) {
    final banner = KhatmaGrammarHelper.formatBanner(recipients);
    final dua = KhatmaGrammarHelper.buildDua(recipients);

    return Scaffold(
      appBar: AppBar(title: Text('إتمام الجزء $part')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  const Icon(
                    Icons.workspace_premium_rounded,
                    color: AthrPalette.goldLight,
                    size: 56,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'هنيئًا لك هذا الأجر',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AthrPalette.goldLight,
                      fontFamily: 'Amiri',
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'أتممت بفضل الله قراءة الجزء $part'
                    '${khatmaTitle.isNotEmpty ? ' من ختمة «$khatmaTitle»' : ''}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AthrPalette.inkDark,
                      fontSize: 15,
                    ),
                  ),
                  if (recipients.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AthrPalette.gold.withValues(alpha: 0.14),
                        border: Border.all(
                          color: AthrPalette.goldLight.withValues(alpha: 0.72),
                          width: 1.2,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        banner,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AthrPalette.goldLight,
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AthrPalette.gold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AthrPalette.goldLight.withValues(alpha: 0.65),
                        ),
                      ),
                      child: const Text(
                        '✦ دعاء إهداء ثواب التلاوة ✦',
                        style: TextStyle(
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
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AthrPalette.goldLight.withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                    ),
                    child: Text(
                      dua,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 22.5,
                        fontWeight: FontWeight.bold,
                        height: 1.95,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AthrPalette.goldLight,
                          side: BorderSide(
                            color: AthrPalette.goldLight.withValues(alpha: 0.55),
                          ),
                        ),
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: dua));
                          showAthrSnack(context, 'تم نسخ الدعاء');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('نسخ الدعاء'),
                      ),
                    ],
                  ),
                  const Divider(color: AthrPalette.gold, height: 22),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    collapsedIconColor: AthrPalette.goldLight,
                    iconColor: AthrPalette.goldLight,
                    leading: const Icon(
                      Icons.info_outline_rounded,
                      size: 19,
                      color: AthrPalette.goldLight,
                    ),
                    title: const Text(
                      'فائدة علمية مختصرة',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: AthrPalette.inkDark,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          KhatmaGrammarHelper.scholarlyNote,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AthrPalette.inkDark.withValues(alpha: 0.82),
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (allDone)
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  onAllCompleted?.call();
                },
                icon: const Icon(Icons.celebration_rounded),
                label: const Text('انتقل إلى احتفال إتمام الختمة الكاملة'),
              )
            else
              FilledButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('العودة إلى الختمة الجماعية'),
              ),
          ],
        ),
      ),
    );
  }
}
