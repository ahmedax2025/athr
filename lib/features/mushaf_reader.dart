import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'daily_wird.dart';
import 'quran.dart';
import 'quran_index.dart';

/// Entry hub for Quran tools (Mushaf, Index, Daily Wird, Bookmarks, Text Mode).
class MushafEntryPage extends StatelessWidget {
  const MushafEntryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsController.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final page = settings.lastMushafPage;
        final surah = (qcf.getPageData(page).first['surah'] as num).toInt();
        final wirdToday = settings.wirdPagesOn(DateTime.now());
        final wirdGoal = settings.wirdGoalPages;

        return Scaffold(
          appBar: AppBar(title: const Text('القرآن الكريم')),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SatinCard(
                  darkAccent: true,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      const HeaderCrestEmblem(size: 54),
                      const SizedBox(height: 8),
                      const Text(
                        'المصحف العثماني الشريف',
                        style: TextStyle(
                          color: AthrPalette.goldLight,
                          fontFamily: 'Amiri',
                          fontSize: 27,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'مصحف المدينة المنورة · 604 صفحة · قراءة دون إنترنت',
                        style: TextStyle(
                          color: AthrPalette.inkDark.withValues(alpha: 0.85),
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AthrPalette.gold,
                          foregroundColor: AthrPalette.petroleumDeep,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const MushafReader(resume: true),
                          ),
                        ),
                        icon: const Icon(Icons.auto_stories_rounded),
                        label: Text(
                          'متابعة القراءة · سورة ${qcf.getSurahNameArabic(surah)} (ص $page)',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.05,
                  children: [
                    _hubTile(
                      context,
                      'فهرس السور',
                      Icons.menu_book_outlined,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranIndexPage(initialTab: 0),
                        ),
                      ),
                    ),
                    _hubTile(
                      context,
                      'الأجزاء (30)',
                      Icons.layers_outlined,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranIndexPage(initialTab: 1),
                        ),
                      ),
                    ),
                    _hubTile(
                      context,
                      'بحث الآيات',
                      Icons.manage_search_rounded,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranIndexPage(initialTab: 2),
                        ),
                      ),
                    ),
                    _hubTile(
                      context,
                      'العلامات (${settings.bookmarks.length})',
                      Icons.bookmarks_outlined,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranIndexPage(initialTab: 3),
                        ),
                      ),
                    ),
                    _hubTile(
                      context,
                      'وردك اليوم',
                      Icons.track_changes_rounded,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const DailyWirdPage(),
                        ),
                      ),
                    ),
                    _hubTile(
                      context,
                      'النص المتصل',
                      Icons.text_fields_rounded,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const QuranPage(resume: true),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                SatinCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const DailyWirdPage()),
                  ),
                  child: Row(
                    children: [
                      AnimatedProgressRing(
                        progress: (wirdToday / wirdGoal).clamp(0.0, 1.0),
                        size: 56,
                        strokeWidth: 5.5,
                        child: Text(
                          '$wirdToday/$wirdGoal',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'تقدم الورد اليومي',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              wirdToday >= wirdGoal
                                  ? 'أتممت ورد اليوم والحمد لله'
                                  : 'تبقى ${(wirdGoal - wirdToday).clamp(0, wirdGoal)} صفحات لإتمام هدفك اليومي',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_left_rounded),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _hubTile(
    BuildContext context,
    String title,
    IconData icon,
    VoidCallback onTap,
  ) {
    return SatinCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AthrPalette.petroleum, size: 28),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary 604-page Madani Mushaf reader using authentic QCF4 fonts,
/// non-clipping responsive fitting, pinch/double-tap zoom, fullscreen toggle,
/// multiple bookmarks, eye-comfort/night palettes, and optional continuous text.
class MushafReader extends StatefulWidget {
  const MushafReader({
    super.key,
    this.initialPage,
    this.resume = false,
  });

  final int? initialPage;
  final bool resume;

  @override
  State<MushafReader> createState() => _MushafReaderState();
}

class _MushafReaderState extends State<MushafReader> {
  final settings = AppSettingsController.instance;
  PageController? _pageController;
  int _page = 1;
  bool _fullscreen = false;
  bool _isZoomed = false;
  double? _brightness;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (!settings.isLoaded) await settings.load();
    final initial = (widget.initialPage ??
            (widget.resume ? settings.lastMushafPage : 1))
        .clamp(1, 604);
    if (!mounted) return;
    setState(() {
      _page = initial;
      _pageController = PageController(initialPage: initial - 1);
    });
    _recordRead(initial);
  }

  Future<void> _recordRead(int page) async {
    final completedGoal = await settings.recordMushafPageRead(page);
    if (completedGoal && mounted) {
      showAthrSnack(context, 'ما شاء الله، أتممت وردك اليومي لهذا اليوم');
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    if (_brightness != null) {
      PlatformBridge.setReaderBrightness(null);
    }
    super.dispose();
  }

  void _goToPage(int target) {
    final clamped = target.clamp(1, 604);
    _pageController?.jumpToPage(clamped - 1);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        if (settings.mushafMode == 'text') {
          final currentSurah =
              (qcf.getPageData(_page).first['surah'] as num).toInt();
          return QuranPage(
            initialSurah: currentSurah,
            onSwitchToMushaf: () => settings.setMushafMode('qcf'),
          );
        }

        final paperStyle = settings.mushafPaper;
        final isNight = paperStyle == 'night';
        final paperColor = switch (paperStyle) {
          'night' => const Color(0xFF101F23),
          'white' => const Color(0xFFFFFDF8),
          _ => const Color(0xFFF6EFE0),
        };
        final inkColor =
            isNight ? const Color(0xFFF1E9DA) : const Color(0xFF1E2828);
        final verseNumberColor =
            isNight ? AthrPalette.goldLight : AthrPalette.goldDark;

        final pageRanges = qcf.getPageData(_page);
        final firstSurah = (pageRanges.first['surah'] as num).toInt();
        final firstVerse = (pageRanges.first['start'] as num).toInt();
        final juz = qcf.getJuzNumber(firstSurah, firstVerse);
        final bookmarked = settings.isPageBookmarked(_page);
        final wirdToday = settings.wirdPagesOn(DateTime.now());
        final wirdGoal = settings.wirdGoalPages;

        return Scaffold(
          backgroundColor: paperColor,
          body: Stack(
            children: [
              // Main page viewer
              Positioned.fill(
                child: SafeArea(
                  top: !_fullscreen,
                  bottom: !_fullscreen,
                  child: _pageController == null
                      ? const Center(child: CircularProgressIndicator())
                      : Column(
                          children: [
                            if (!_fullscreen) const SizedBox(height: 54),
                            Expanded(
                              child: Directionality(
                                textDirection: TextDirection.rtl,
                                child: PageView.builder(
                                  controller: _pageController,
                                  physics: _isZoomed
                                      ? const NeverScrollableScrollPhysics()
                                      : const PageScrollPhysics(),
                                  itemCount: qcf.totalPagesCount,
                                  onPageChanged: (idx) {
                                    final nextPage = idx + 1;
                                    setState(() => _page = nextPage);
                                    _recordRead(nextPage);
                                  },
                                  itemBuilder: (context, idx) =>
                                      MushafPageCanvas(
                                    pageNumber: idx + 1,
                                    paperColor: paperColor,
                                    inkColor: inkColor,
                                    verseNumberColor: verseNumberColor,
                                    fontScale: settings.mushafScale,
                                    onTapPage: () => setState(
                                      () => _fullscreen = !_fullscreen,
                                    ),
                                    onZoomChanged: (zoomed) {
                                      if (zoomed != _isZoomed && mounted) {
                                        setState(() => _isZoomed = zoomed);
                                      }
                                    },
                                    onLongPressVerse: (surah, verse) =>
                                        _showVerseSheet(
                                      context,
                                      surah: surah,
                                      verse: verse,
                                      page: idx + 1,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (!_fullscreen) const SizedBox(height: 56),
                          ],
                        ),
                ),
              ),

              // Top Toolbar
              AnimatedPositioned(
                duration: AthrMotion.duration(
                  context,
                  AthrDurations.fast,
                  userOverride: settings.reduceMotion,
                ),
                top: _fullscreen ? -120 : 0,
                left: 0,
                right: 0,
                child: Material(
                  color: AthrPalette.petroleumDeep,
                  child: SafeArea(
                    bottom: false,
                    child: SizedBox(
                      height: 54,
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'رجوع',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.arrow_forward_rounded),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const QuranIndexPage(),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'سورة ${qcf.getSurahNameArabic(firstSurah)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'الجزء ${juz > 0 ? juz : 1} · صفحة $_page',
                                    style: TextStyle(
                                      color: AthrPalette.inkDark
                                          .withValues(alpha: 0.78),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'تبديل إلى النص المتصل',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.text_fields_rounded, size: 20),
                            onPressed: () => settings.setMushafMode('text'),
                          ),
                          IconButton(
                            tooltip: bookmarked ? 'إزالة العلامة' : 'حفظ علامة',
                            color: bookmarked
                                ? AthrPalette.goldLight
                                : AthrPalette.inkDark,
                            icon: Icon(
                              bookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              size: 21,
                            ),
                            onPressed: () {
                              settings.toggleBookmark(
                                page: _page,
                                surah: firstSurah,
                              );
                              if (settings.hapticsEnabled) {
                                HapticFeedback.selectionClick();
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'إعدادات العرض والسطوع',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.tune_rounded, size: 20),
                            onPressed: () => _showDisplaySheet(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Bar
              AnimatedPositioned(
                duration: AthrMotion.duration(
                  context,
                  AthrDurations.fast,
                  userOverride: settings.reduceMotion,
                ),
                bottom: _fullscreen ? -120 : 0,
                left: 0,
                right: 0,
                child: Material(
                  color: paperColor.withValues(alpha: 0.96),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: AthrPalette.gold.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'الصفحة السابقة',
                              color: inkColor,
                              onPressed:
                                  _page > 1 ? () => _goToPage(_page - 1) : null,
                              icon: const Icon(Icons.chevron_right_rounded),
                            ),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _showPageSliderSheet(context),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$_page / 604',
                                      style: TextStyle(
                                        color: inkColor,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      'ورد اليوم: $wirdToday / $wirdGoal',
                                      style: TextStyle(
                                        color: verseNumberColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'فهرس السور والأجزاء',
                              color: inkColor,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const QuranIndexPage(),
                                ),
                              ),
                              icon: const Icon(Icons.menu_book_outlined, size: 20),
                            ),
                            IconButton(
                              tooltip: 'الصفحة التالية',
                              color: inkColor,
                              onPressed: _page < 604
                                  ? () => _goToPage(_page + 1)
                                  : null,
                              icon: const Icon(Icons.chevron_left_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showVerseSheet(
    BuildContext context, {
    required int surah,
    required int verse,
    required int page,
  }) async {
    if (settings.hapticsEnabled) HapticFeedback.mediumImpact();
    final verseText = qcf.getVerse(surah, verse);
    final surahName = qcf.getSurahNameArabic(surah);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'سورة $surahName · الآية $verse (صفحة $page)',
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                verseText,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 21,
                  height: 1.75,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: '$verseText\n[سورة $surahName: $verse]',
                        ),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        showAthrSnack(context, 'تم نسخ الآية الكريمة');
                      }
                    },
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: const Text('نسخ الآية'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await settings.addBookmark(
                        MushafBookmark(
                          page: page,
                          surah: surah,
                          verse: verse,
                          label: 'سورة $surahName · الآية $verse',
                          createdAt: DateTime.now(),
                        ),
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        showAthrSnack(context, 'تم حفظ العلامة المرجعية');
                      }
                    },
                    icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                    label: const Text('حفظ علامة'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final shared = await PlatformBridge.shareText(
                        '$verseText\n— سورة $surahName، الآية $verse',
                      );
                      if (!shared) {
                        await Clipboard.setData(
                          ClipboardData(
                            text: '$verseText\n— سورة $surahName، الآية $verse',
                          ),
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.share_outlined, size: 18),
                    label: const Text('مشاركة'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDisplaySheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AnimatedBuilder(
          animation: settings,
          builder: (ctx, _) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'إعدادات صفحة المصحف',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  const Text('نمط الورق'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _paperChip('كريمي مريح', 'cream'),
                      const SizedBox(width: 8),
                      _paperChip('ورق أبيض', 'white'),
                      const SizedBox(width: 8),
                      _paperChip('وضع ليلي', 'night'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('حجم الخط داخل الصفحة'),
                      Text('${(settings.mushafScale * 100).round()}%'),
                    ],
                  ),
                  Slider(
                    value: settings.mushafScale,
                    min: 0.88,
                    max: 1.15,
                    divisions: 9,
                    onChanged: (v) => settings.setMushafScale(v),
                  ),
                  if (PlatformBridge.isAndroid) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('سطوع القارئ'),
                        TextButton(
                          onPressed: () {
                            setModalState(() => _brightness = null);
                            PlatformBridge.setReaderBrightness(null);
                          },
                          child: const Text('تلقائي'),
                        ),
                      ],
                    ),
                    Slider(
                      value: _brightness ?? 0.65,
                      min: 0.15,
                      max: 1.0,
                      onChanged: (v) {
                        setModalState(() => _brightness = v);
                        PlatformBridge.setReaderBrightness(v);
                      },
                    ),
                  ],
                  const SizedBox(height: 6),
                  const Text(
                    'اسحب بإصبعين للتكبير، أو اضغط مرتين للتقريب، واضغط ضغطة واحدة لإخفاء الأشرطة.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _paperChip(String label, String style) {
    final selected = settings.mushafPaper == style;
    return Expanded(
      child: ChoiceChip(
        label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        selected: selected,
        onSelected: (_) => settings.setMushafPaper(style),
      ),
    );
  }

  Future<void> _showPageSliderSheet(BuildContext context) async {
    var tempPage = _page.toDouble();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الانتقال السريع — الصفحة ${tempPage.round()}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                Slider(
                  value: tempPage,
                  min: 1,
                  max: 604,
                  divisions: 603,
                  onChanged: (v) => update(() => tempPage = v),
                ),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _goToPage(tempPage.round());
                  },
                  child: const Text('اذهب إلى الصفحة'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Custom calibrated Madani QCF4 page renderer with InteractiveViewer zoom,
/// double-tap zoom, zero line clipping, and non-stretched typography.
class MushafPageCanvas extends StatefulWidget {
  const MushafPageCanvas({
    super.key,
    required this.pageNumber,
    required this.paperColor,
    required this.inkColor,
    required this.verseNumberColor,
    required this.fontScale,
    required this.onTapPage,
    required this.onZoomChanged,
    this.onLongPressVerse,
    this.allowedSurahStart,
    this.allowedVerseStart,
    this.allowedSurahEnd,
    this.allowedVerseEnd,
  });

  final int pageNumber;
  final Color paperColor;
  final Color inkColor;
  final Color verseNumberColor;
  final double fontScale;
  final VoidCallback onTapPage;
  final ValueChanged<bool> onZoomChanged;
  final void Function(int surah, int verse)? onLongPressVerse;
  final int? allowedSurahStart;
  final int? allowedVerseStart;
  final int? allowedSurahEnd;
  final int? allowedVerseEnd;

  @override
  State<MushafPageCanvas> createState() => _MushafPageCanvasState();
}

class _MushafPageCanvasState extends State<MushafPageCanvas> {
  final TransformationController _zoomController = TransformationController();
  Offset _doubleTapOrigin = Offset.zero;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _zoomController.addListener(_notifyZoom);
  }

  void _notifyZoom() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.04;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
    widget.onZoomChanged(zoomed);
  }

  @override
  void dispose() {
    _zoomController.removeListener(_notifyZoom);
    _zoomController.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentScale = _zoomController.value.getMaxScaleOnAxis();
    if (currentScale > 1.08) {
      _zoomController.value = Matrix4.identity();
    } else {
      const targetScale = 2.05;
      final x = -_doubleTapOrigin.dx * (targetScale - 1);
      final y = -_doubleTapOrigin.dy * (targetScale - 1);
      _zoomController.value = Matrix4.identity()
        ..translate(x, y)
        ..scale(targetScale);
    }
  }

  bool _isVerseAllowed(int surah, int verse) {
    if (widget.allowedSurahStart != null && widget.allowedVerseStart != null) {
      if (surah < widget.allowedSurahStart!) return false;
      if (surah == widget.allowedSurahStart! && verse < widget.allowedVerseStart!) {
        return false;
      }
    }
    if (widget.allowedSurahEnd != null && widget.allowedVerseEnd != null) {
      if (surah > widget.allowedSurahEnd!) return false;
      if (surah == widget.allowedSurahEnd! && verse > widget.allowedVerseEnd!) {
        return false;
      }
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.pageNumber;
    final ranges = qcf.getPageData(page);
    final pageFont = 'QCF_P${page.toString().padLeft(3, '0')}';

    // Reference QCF font size at standard ~392dp page width.
    final qcfBase = _canonicalPageFontSize(page) * widget.fontScale;
    final isOpeningSpread = page == 1 || page == 2;
    final spans = <InlineSpan>[];

    for (final range in ranges) {
      final surah = (range['surah'] as num).toInt();
      final start = (range['start'] as num).toInt();
      final end = (range['end'] as num).toInt();

      for (var v = start; v <= end; v++) {
        if (!_isVerseAllowed(surah, v)) continue;

        if (v == 1) {
          spans.add(
            WidgetSpan(
              child: _MushafSurahCartouche(
                surahNumber: surah,
                inkColor: widget.inkColor,
                accentColor: widget.verseNumberColor,
                paperColor: widget.paperColor,
              ),
            ),
          );
          if (page != 1 && page != 187) {
            spans.add(
              TextSpan(
                text: ' ﱁ  ﱂﱃﱄ\n',
                style: TextStyle(
                  fontFamily: 'QCF_P001',
                  package: 'qcf_quran',
                  fontSize: 22.5 * widget.fontScale,
                  color: widget.inkColor,
                  height: 1.65,
                ),
              ),
            );
          }
        }

        final full = qcf.getVerseQCF(surah, v, verseEndSymbol: true);
        final endsWithNewline = full.endsWith('\n');
        final bodyText = qcf.getVerseQCF(surah, v, verseEndSymbol: false);
        final glyph = qcf.getVerseNumberQCF(surah, v);
        final firstBreak = v == ranges.first['start'] &&
                bodyText.length > 1 &&
                !bodyText.startsWith('\n')
            ? '${bodyText.substring(0, 1)}\u200A${bodyText.substring(1)}'
            : bodyText;

        LongPressGestureRecognizer? recognizer;
        if (widget.onLongPressVerse != null) {
          recognizer = LongPressGestureRecognizer()
            ..onLongPress = () => widget.onLongPressVerse!(surah, v);
        }

        spans.add(
          TextSpan(
            text: firstBreak,
            recognizer: recognizer,
            children: [
              TextSpan(
                text: glyph,
                style: TextStyle(
                  fontFamily: pageFont,
                  package: 'qcf_quran',
                  color: widget.verseNumberColor,
                ),
              ),
              if (endsWithNewline) const TextSpan(text: '\n'),
            ],
          ),
        );
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTapPage,
      onDoubleTapDown: (d) => _doubleTapOrigin = d.localPosition,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _zoomController,
        minScale: 1.0,
        maxScale: 3.2,
        panEnabled: _isZoomed,
        child: Container(
          color: widget.paperColor,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Center(
            child: FittedBox(
              fit: BoxFit.contain,
              child: Container(
                width: 416,
                height: 676,
                padding: EdgeInsets.symmetric(
                  horizontal: isOpeningSpread ? 24 : 12,
                  vertical: isOpeningSpread ? 36 : 12,
                ),
                decoration: isOpeningSpread
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: widget.verseNumberColor.withValues(alpha: 0.75),
                          width: 2,
                        ),
                      )
                    : null,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.noScaling,
                  ),
                  child: Center(
                    child: Text.rich(
                      TextSpan(children: spans),
                      locale: const Locale('ar'),
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: pageFont,
                        package: 'qcf_quran',
                        fontSize: qcfBase,
                        color: widget.inkColor,
                        height: isOpeningSpread ? 2.15 : 1.96,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  double _canonicalPageFontSize(int page) {
    if (page == 1 || page == 2) return 24.5;
    if (page == 145 || page == 585) return 21.6;
    if (const {523, 532, 533, 577}.contains(page)) return 21.5;
    if (page == 116 || page == 156) return 22.3;
    if (const {
      34, 50, 56, 57, 269, 368, 372, 376, 409, 435, 444, 448, 527, 535, 565,
      566, 568, 569, 574, 575, 578, 581, 584, 587, 589, 590, 592, 593,
    }.contains(page)) {
      return 21.8;
    }
    if (const {371, 446, 447, 567, 576}.contains(page)) return 21.7;
    return 22.0;
  }
}

class _MushafSurahCartouche extends StatelessWidget {
  const _MushafSurahCartouche({
    required this.surahNumber,
    required this.inkColor,
    required this.accentColor,
    required this.paperColor,
  });

  final int surahNumber;
  final Color inkColor;
  final Color accentColor;
  final Color paperColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 14),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Center(
        child: Text(
          'surah${surahNumber.toString().padLeft(3, '0')}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: qcf.SurahFontHelper.fontFamily,
            package: 'qcf_quran',
            fontSize: 27,
            color: inkColor,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
