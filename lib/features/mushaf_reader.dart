import 'dart:async';
import 'dart:convert';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import '../core/services/ayah_pronunciation_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_share_card.dart';
import 'ayah_tafsir_sheet.dart';
import 'daily_wird.dart';
import 'quran.dart';
import 'quran_audio.dart';
import 'quran_index.dart';

const arabicJuzOrdinals = <String>[
  'الأول',
  'الثاني',
  'الثالث',
  'الرابع',
  'الخامس',
  'السادس',
  'السابع',
  'الثامن',
  'التاسع',
  'العاشر',
  'الحادي عشر',
  'الثاني عشر',
  'الثالث عشر',
  'الرابع عشر',
  'الخامس عشر',
  'السادس عشر',
  'السابع عشر',
  'الثامن عشر',
  'التاسع عشر',
  'العشرون',
  'الحادي والعشرون',
  'الثاني والعشرون',
  'الثالث والعشرون',
  'الرابع والعشرون',
  'الخامس والعشرون',
  'السادس والعشرون',
  'السابع والعشرون',
  'الثامن والعشرون',
  'التاسع والعشرون',
  'الثلاثون',
];

/// Coordinates pinch/double-tap/floating-bar zoom state (100% - 400%) across
/// continuous Mushaf, Solo Juz Reader, and Group Khatma Juz Reader.
class MushafZoomController extends ChangeNotifier {
  double _scale = 1.0;
  double get scale => _scale;
  int get percent => (_scale * 100).round();
  bool get isZoomed => _scale > 1.04;

  void Function(double targetScale)? _applyScaleCallback;

  void bindCanvas(void Function(double targetScale) applyScale) {
    _applyScaleCallback = applyScale;
  }

  void unbindCanvas(void Function(double targetScale) applyScale) {
    if (_applyScaleCallback == applyScale) {
      _applyScaleCallback = null;
    }
  }

  void reportScale(double scale) {
    final clamped = scale.clamp(1.0, 4.0);
    if ((clamped - _scale).abs() > 0.01) {
      _scale = clamped;
      notifyListeners();
    }
  }

  void zoomIn() {
    final next = (_scale + 0.35).clamp(1.0, 4.0);
    _applyScaleCallback?.call(next);
  }

  void zoomOut() {
    final next = (_scale - 0.35).clamp(1.0, 4.0);
    _applyScaleCallback?.call(next);
  }

  void reset() {
    _applyScaleCallback?.call(1.0);
  }
}

/// Compact auto-hiding floating zoom pill matching Deep Petroleum + Champagne Gold.
class MushafZoomFloatingBar extends StatelessWidget {
  const MushafZoomFloatingBar({
    super.key,
    required this.zoomController,
    required this.visible,
    required this.fullscreen,
    required this.onToggleFullscreen,
    required this.onInteraction,
  });

  final MushafZoomController zoomController;
  final bool visible;
  final bool fullscreen;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsController.instance;
    return AnimatedBuilder(
      animation: Listenable.merge([zoomController, settings]),
      builder: (context, _) {
        final duration = AthrMotion.duration(
          context,
          AthrDurations.fast,
          userOverride: settings.reduceMotion,
        );
        return IgnorePointer(
          ignoring: !visible,
          child: AnimatedOpacity(
            opacity: visible ? 1.0 : 0.0,
            duration: duration,
            child: Material(
              color: AthrPalette.petroleumDeep.withValues(alpha: 0.94),
              elevation: 8,
              borderRadius: BorderRadius.circular(AthrRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AthrRadius.pill),
                  border: Border.all(
                    color: AthrPalette.goldLight.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _pillIconBtn(
                      tooltip: 'تكبير',
                      icon: Icons.add_rounded,
                      onPressed: zoomController.scale < 3.98
                          ? () {
                              onInteraction();
                              zoomController.zoomIn();
                            }
                          : null,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '${zoomController.percent}%',
                        style: const TextStyle(
                          color: AthrPalette.goldLight,
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    _pillIconBtn(
                      tooltip: 'تصغير',
                      icon: Icons.remove_rounded,
                      onPressed: zoomController.scale > 1.02
                          ? () {
                              onInteraction();
                              zoomController.zoomOut();
                            }
                          : null,
                    ),
                    if (zoomController.isZoomed)
                      _pillIconBtn(
                        tooltip: 'الحجم الطبيعي',
                        icon: Icons.fit_screen_rounded,
                        onPressed: () {
                          onInteraction();
                          zoomController.reset();
                        },
                      ),
                    _pillIconBtn(
                      tooltip: settings.mushafKeepZoom
                          ? 'إلغاء تثبيت نسبة التكبير'
                          : 'الاحتفاظ بالتكبير عند التقليب',
                      icon: settings.mushafKeepZoom
                          ? Icons.push_pin_rounded
                          : Icons.push_pin_outlined,
                      active: settings.mushafKeepZoom,
                      onPressed: () {
                        onInteraction();
                        settings.setMushafKeepZoom(!settings.mushafKeepZoom);
                      },
                    ),
                    _pillIconBtn(
                      tooltip: fullscreen ? 'إظهار الأشرطة' : 'ملء الشاشة',
                      icon: fullscreen
                          ? Icons.fullscreen_exit_rounded
                          : Icons.fullscreen_rounded,
                      onPressed: () {
                        onInteraction();
                        onToggleFullscreen();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _pillIconBtn({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    bool active = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      iconSize: 18,
      color: active
          ? AthrPalette.gold
          : onPressed == null
              ? AthrPalette.inkDark.withValues(alpha: 0.35)
              : AthrPalette.goldLight,
      icon: Icon(icon),
      onPressed: onPressed,
    );
  }
}

/// Entry hub for Quran tools (Mushaf, Index, Audio, Daily Wird, Bookmarks, Text Mode).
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
                const SizedBox(height: 12),
                const MushafMiniAudioBar(),
                const SizedBox(height: 10),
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
                      'الاستماع والتلاوات',
                      Icons.headphones_rounded,
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => QuranAudioPage(initialSurah: null),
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
                  ],
                ),
                const SizedBox(height: 12),
                SatinCard(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const QuranPage(resume: true),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.text_fields_rounded),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'القراءة بالنص العثماني المتصل',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Icon(Icons.chevron_left_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SatinCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            color: isDark ? AthrPalette.goldLight : AthrPalette.petroleum,
            size: 27,
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Primary 604-page Madani Mushaf reader with authentic QCF4 fonts,
/// animated 100%-400% zoom, floating zoom bar, fullscreen toggle,
/// multiple bookmarks, eye-comfort/night palettes, and inline mini audio bar.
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
  final MushafZoomController _zoomCtrl = MushafZoomController();
  PageController? _pageController;
  int _page = 1;
  bool _fullscreen = true;
  bool _isZoomed = false;
  bool _zoomBarVisible = false;
  Timer? _zoomHideTimer;
  double? _brightness;

  @override
  void initState() {
    super.initState();
    _syncSystemUi();
    _init();
  }

  void _syncSystemUi() {
    try {
      if (_fullscreen) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    } catch (_) {}
  }

  void _scheduleZoomBarHide() {
    _zoomHideTimer?.cancel();
    _zoomHideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _zoomBarVisible = false);
    });
  }

  void _touchOverlay() {
    setState(() => _zoomBarVisible = true);
    _scheduleZoomBarHide();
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
    _zoomHideTimer?.cancel();
    _zoomCtrl.dispose();
    _pageController?.dispose();
    if (_brightness != null) {
      PlatformBridge.setReaderBrightness(null);
    }
    try {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {}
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
        final isNight = paperStyle == 'night' || paperStyle == 'serenity';
        final paperColor = switch (paperStyle) {
          'night' => const Color(0xFF0E1D21),
          'serenity' => const Color(0xFF1F323E),
          'white' => const Color(0xFFFFFDF8),
          _ => const Color(0xFFF6EFE0),
        };
        final inkColor =
            isNight ? const Color(0xFFF4EBDD) : const Color(0xFF1E2828);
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
                                    if (settings.hapticsEnabled) {
                                      HapticFeedback.selectionClick();
                                    }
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
                                    zoomController: _zoomCtrl,
                                    onTapPage: () {
                                      setState(() {
                                        _fullscreen = !_fullscreen;
                                        _zoomBarVisible = !_fullscreen;
                                      });
                                      _syncSystemUi();
                                      if (!_fullscreen) {
                                        _scheduleZoomBarHide();
                                      }
                                    },
                                    onZoomChanged: (zoomed) {
                                      if (zoomed != _isZoomed && mounted) {
                                        setState(() => _isZoomed = zoomed);
                                      }
                                      if (mounted) _touchOverlay();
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
                            if (!_fullscreen) ...[
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: MushafMiniAudioBar(),
                              ),
                              const SizedBox(height: 56),
                            ],
                          ],
                        ),
                ),
              ),

              // Auto-hiding Floating Zoom Control Pill (only shown when zoomed so it never crowds reading or audio bar)
              Positioned(
                bottom: _fullscreen ? 22 : 128,
                left: 0,
                right: 0,
                child: Center(
                  child: MushafZoomFloatingBar(
                    zoomController: _zoomCtrl,
                    visible: _isZoomed && _zoomBarVisible,
                    fullscreen: _fullscreen,
                    onInteraction: _scheduleZoomBarHide,
                    onToggleFullscreen: () {
                      setState(() => _fullscreen = !_fullscreen);
                      _touchOverlay();
                    },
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 36,
                            ),
                            tooltip: 'تفسير وآيات الصفحة ومشاركتها',
                            color: AthrPalette.goldLight,
                            icon: const Icon(
                              Icons.auto_stories_outlined,
                              size: 19,
                            ),
                            onPressed: () => showPageTafsirSheet(
                              context,
                              pageNumber: _page,
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 36,
                            ),
                            tooltip: 'الاستماع لهذه السورة',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.headphones_rounded, size: 19),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    QuranAudioPage(initialSurah: firstSurah),
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 36,
                            ),
                            tooltip: 'تبديل إلى النص المتصل',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.text_fields_rounded, size: 19),
                            onPressed: () => settings.setMushafMode('text'),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 36,
                            ),
                            tooltip: bookmarked ? 'إزالة العلامة' : 'حفظ علامة',
                            color: bookmarked
                                ? AthrPalette.goldLight
                                : AthrPalette.inkDark,
                            icon: Icon(
                              bookmarked
                                  ? Icons.bookmark_rounded
                                  : Icons.bookmark_border_rounded,
                              size: 20,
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
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 34,
                              minHeight: 36,
                            ),
                            tooltip: 'إعدادات العرض والسطوع',
                            color: AthrPalette.inkDark,
                            icon: const Icon(Icons.tune_rounded, size: 19),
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
      isScrollControlled: true,
      builder: (ctx) => AnimatedBuilder(
        animation: AyahPronunciationPlayer.instance,
        builder: (ctx, _) {
          final player = AyahPronunciationPlayer.instance;
          final key = '${surah}_$verse';
          final isThisPlaying = player.activeKey == key && player.isPlaying;
          final isThisLoading = player.activeKey == key && player.isLoading;

          return SafeArea(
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
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: ayahReciters
                        .map(
                          (r) => ChoiceChip(
                            label: Text(r.name),
                            selected: player.reciterId == r.id,
                            onSelected: (_) => player.selectReciter(r.id),
                          ),
                        )
                        .toList(),
                  ),
                  if (player.error != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      player.error!,
                      style: const TextStyle(
                        color: AthrPalette.danger,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AthrPalette.petroleum,
                      foregroundColor: AthrPalette.goldLight,
                    ),
                    onPressed: isThisLoading
                        ? null
                        : () => player.playVerse(surah, verse),
                    icon: isThisLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AthrPalette.goldLight,
                            ),
                          )
                        : Icon(
                            isThisPlaying
                                ? Icons.pause_circle_filled_rounded
                                : Icons.volume_up_rounded,
                            size: 20,
                          ),
                    label: Text(
                      isThisPlaying
                          ? 'إيقاف نطق الآية'
                          : 'استمع لنطق الآية (${player.currentReciter.name})',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          showAthrShareCardSheet(
                            context,
                            heading: 'سورة $surahName',
                            body: verseText,
                            reference: 'سورة $surahName · الآية $verse',
                          );
                        },
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text('بطاقة مشاركة'),
                      ),
                      OutlinedButton.icon(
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
      );
        },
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
                      _paperChip('كريمي', 'cream'),
                      const SizedBox(width: 6),
                      _paperChip('أبيض', 'white'),
                      const SizedBox(width: 6),
                      _paperChip('بترولي', 'serenity'),
                      const SizedBox(width: 6),
                      _paperChip('ليلي', 'night'),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('الاحتفاظ بنسبة التكبير عند تقليب الصفحات'),
                    value: settings.mushafKeepZoom,
                    onChanged: settings.setMushafKeepZoom,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('حجم الخط الأساسي'),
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
                  const SizedBox(height: 4),
                  const Text(
                    'اسحب بإصبعين للتكبير حتى 400%، أو اضغط مرتين للتقريب السريع، واضغط ضغطة واحدة لملء الشاشة.',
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

/// Offline bounded Solo Juz Reader (does not auto-advance into next Juz,
/// keeps independent reading position, supports 400% zoom, and opens a
/// celebration screen upon completing the Juz or all 30 Juz).
class SoloJuzReader extends StatefulWidget {
  const SoloJuzReader({super.key, required this.juz});
  final int juz;

  @override
  State<SoloJuzReader> createState() => _SoloJuzReaderState();
}

class _SoloJuzReaderState extends State<SoloJuzReader> {
  final settings = AppSettingsController.instance;
  final MushafZoomController _zoomCtrl = MushafZoomController();
  PageController? _pageController;
  int _startPage = 1;
  int _endPage = 21;
  int _startSurah = 1;
  int _startVerse = 1;
  int _endSurah = 2;
  int _endVerse = 141;
  int _currentPage = 1;
  bool _ready = false;
  bool _isZoomed = false;
  bool _fullscreen = false;
  bool _zoomBarVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _loadJuzBounds();
  }

  Future<void> _loadJuzBounds() async {
    if (!settings.isLoaded) await settings.load();
    final raw = jsonDecode(
      await rootBundle.loadString('assets/quran/juz_boundaries.json'),
    ) as List;
    final start = raw[widget.juz - 1] as List;
    final nextStart = raw[widget.juz] as List;
    final corpus = await QuranCorpus.load();

    final sSurah = start[0] as int;
    final sVerse = start[1] as int;
    final nextSurah = nextStart[0] as int;
    final nextVerse = nextStart[1] as int;

    // Resolve inclusive end Surah & end Verse
    int eSurah;
    int eVerse;
    if (nextSurah > 114) {
      eSurah = 114;
      eVerse = corpus.surahs[113].count;
    } else if (nextVerse > 1) {
      eSurah = nextSurah;
      eVerse = nextVerse - 1;
    } else {
      eSurah = nextSurah - 1;
      eVerse = corpus.surahs[eSurah - 1].count;
    }

    final pStart = qcf.getPageNumber(sSurah, sVerse);
    final pEnd = qcf.getPageNumber(eSurah, eVerse);
    final saved = (settings.soloJuzSavedPage(widget.juz) ?? pStart).clamp(
      pStart,
      pEnd,
    );

    if (!mounted) return;
    setState(() {
      _startPage = pStart;
      _endPage = pEnd;
      _startSurah = sSurah;
      _startVerse = sVerse;
      _endSurah = eSurah;
      _endVerse = eVerse;
      _currentPage = saved;
      _pageController = PageController(initialPage: saved - pStart);
      _ready = true;
    });
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _zoomBarVisible = false);
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _zoomCtrl.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  Future<void> _confirmComplete() async {
    final jOrdinal = arabicJuzOrdinals[widget.juz - 1];
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('إتمام الجزء $jOrdinal'),
        content: Text(
          'هل أتممت قراءة الجزء $jOrdinal كاملًا؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('متابعة القراءة'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('أتممت قراءة الجزء'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await settings.markSoloJuzCompleted(widget.juz);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => SoloJuzCompletionPage(
          completedJuz: widget.juz,
          allThirtyDone: settings.soloJuzCompleted.length >= 30,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNight = settings.mushafPaper == 'night';
    final paperColor = isNight
        ? const Color(0xFF0E1D21)
        : settings.mushafPaper == 'white'
            ? const Color(0xFFFFFDF8)
            : const Color(0xFFF6EFE0);
    final inkColor =
        isNight ? const Color(0xFFF4EBDD) : const Color(0xFF1E2828);
    final jOrdinal = arabicJuzOrdinals[widget.juz - 1];
    final total = (_endPage - _startPage + 1).clamp(1, 604);
    final step = (_currentPage - _startPage + 1).clamp(1, total);
    final progress = (step / total).clamp(0.0, 1.0);
    final atEnd = _currentPage >= _endPage;

    return Scaffold(
      backgroundColor: paperColor,
      appBar: _fullscreen
          ? null
          : AppBar(
              title: Text('الجزء $jOrdinal'),
              actions: [
                IconButton(
                  tooltip: isNight ? 'ورق كريمي' : 'الوضع الليلي للمصحف',
                  icon: Icon(
                    isNight ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  ),
                  onPressed: () =>
                      settings.setMushafPaper(isNight ? 'cream' : 'night'),
                ),
              ],
            ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Stack(
                children: [
                  Column(
                    children: [
                      if (!_fullscreen) ...[
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 4,
                          color: AthrPalette.gold,
                          backgroundColor:
                              AthrPalette.petroleum.withValues(alpha: 0.14),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'الجزء $jOrdinal · صفحة $step من $total',
                                style: TextStyle(
                                  color: inkColor,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12.5,
                                ),
                              ),
                              Text(
                                '${(progress * 100).round()}%',
                                style: const TextStyle(
                                  color: AthrPalette.goldDark,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.rtl,
                          child: PageView.builder(
                            controller: _pageController,
                            physics: _isZoomed
                                ? const NeverScrollableScrollPhysics()
                                : const PageScrollPhysics(),
                            itemCount: total,
                            onPageChanged: (idx) {
                              final p = _startPage + idx;
                              setState(() => _currentPage = p);
                              settings.saveSoloJuzPage(widget.juz, p);
                            },
                            itemBuilder: (context, idx) => MushafPageCanvas(
                              pageNumber: _startPage + idx,
                              paperColor: paperColor,
                              inkColor: inkColor,
                              verseNumberColor: isNight
                                  ? AthrPalette.goldLight
                                  : AthrPalette.goldDark,
                              fontScale: settings.mushafScale,
                              zoomController: _zoomCtrl,
                              allowedSurahStart: _startSurah,
                              allowedVerseStart: _startVerse,
                              allowedSurahEnd: _endSurah,
                              allowedVerseEnd: _endVerse,
                              onTapPage: () {
                                setState(() {
                                  _fullscreen = !_fullscreen;
                                  _zoomBarVisible = true;
                                });
                                _scheduleHide();
                              },
                              onZoomChanged: (z) {
                                if (z != _isZoomed && mounted) {
                                  setState(() => _isZoomed = z);
                                }
                                if (mounted) {
                                  setState(() => _zoomBarVisible = true);
                                  _scheduleHide();
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                      if (!_fullscreen)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: paperColor,
                            border: Border(
                              top: BorderSide(
                                color: AthrPalette.gold.withValues(alpha: 0.35),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              OutlinedButton(
                                onPressed: step > 1
                                    ? () =>
                                        _pageController?.jumpToPage(step - 2)
                                    : null,
                                child: const Text('السابق'),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: atEnd
                                        ? AthrPalette.gold
                                        : AthrPalette.petroleum,
                                    foregroundColor: atEnd
                                        ? AthrPalette.petroleumDeep
                                        : AthrPalette.inkDark,
                                  ),
                                  onPressed: _confirmComplete,
                                  icon: const Icon(
                                    Icons.check_circle_outline,
                                    size: 18,
                                  ),
                                  label: const Text('أتممت قراءة الجزء'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: step < total
                                    ? () => _pageController?.jumpToPage(step)
                                    : null,
                                child: const Text('التالي'),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  Positioned(
                    bottom: _fullscreen ? 16 : 64,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: MushafZoomFloatingBar(
                        zoomController: _zoomCtrl,
                        visible: _zoomBarVisible || _isZoomed,
                        fullscreen: _fullscreen,
                        onInteraction: _scheduleHide,
                        onToggleFullscreen: () => setState(() {
                          _fullscreen = !_fullscreen;
                          _zoomBarVisible = true;
                          _scheduleHide();
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class SoloJuzCompletionPage extends StatelessWidget {
  const SoloJuzCompletionPage({
    super.key,
    required this.completedJuz,
    required this.allThirtyDone,
  });

  final int completedJuz;
  final bool allThirtyDone;

  @override
  Widget build(BuildContext context) {
    final currentName = arabicJuzOrdinals[(completedJuz - 1).clamp(0, 29)];
    final hasNext = completedJuz < 30;
    final nextName =
        hasNext ? arabicJuzOrdinals[completedJuz.clamp(0, 29)] : '';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          allThirtyDone ? 'هنيئًا لك ختم القرآن' : 'إتمام الجزء $currentName',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const HeaderCrestEmblem(size: 62),
                  const SizedBox(height: 12),
                  Text(
                    allThirtyDone
                        ? 'الحمد لله الذي بنعمته تتم الصالحات\nأتممت قراءة القرآن الكريم كاملًا (30 جزءًا)'
                        : 'هنيئًا لك إتمام الجزء $currentName من القرآن الكريم',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AthrPalette.goldLight,
                      fontFamily: 'Amiri',
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'تقبّل الله منك تلاوتك، وجعل القرآن ربيع قلبك، ونور صدرك، ورفعةً لدرجاتك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AthrPalette.inkDark,
                      fontFamily: 'Amiri',
                      fontSize: 19,
                      height: 1.7,
                    ),
                  ),
                  if (allThirtyDone) ...[
                    const Divider(color: AthrPalette.gold, height: 28),
                    const Text(
                      'اللَّهُمَّ ارْحَمْنَا بِالْقُرْآنِ وَاجْعَلْهُ لَنَا إِمَامًا وَنُورًا وَهُدًى وَرَحْمَةً، '
                      'وَارْزُقْنَا تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ، '
                      'وَاغْفِرْ لِوَالِدِنَا عَبْدِ الْوَكِيلِ عَبْدِ السَّيِّدِ مُحَمَّدٍ وَارْحَمْهُ.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AthrPalette.goldLight,
                        fontFamily: 'Amiri',
                        fontSize: 17.5,
                        height: 1.8,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (hasNext)
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AthrPalette.gold,
                  foregroundColor: AthrPalette.petroleumDeep,
                  minimumSize: const Size(double.infinity, 52),
                ),
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => SoloJuzReader(juz: completedJuz + 1),
                  ),
                ),
                icon: const Icon(Icons.auto_stories_rounded),
                label: Text('متابعة قراءة الجزء $nextName'),
              ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.layers_outlined),
              label: const Text('العودة إلى فهرس الأجزاء'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Calibrated Madani QCF4 page renderer supporting smooth animated Pinch &
/// Double-Tap zoom up to 400% (4.0x) and optional persistent zoom across pages.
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
    this.zoomController,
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
  final MushafZoomController? zoomController;
  final void Function(int surah, int verse)? onLongPressVerse;
  final int? allowedSurahStart;
  final int? allowedVerseStart;
  final int? allowedSurahEnd;
  final int? allowedVerseEnd;

  @override
  State<MushafPageCanvas> createState() => _MushafPageCanvasState();
}

class _MushafPageCanvasState extends State<MushafPageCanvas>
    with SingleTickerProviderStateMixin {
  final TransformationController _txController = TransformationController();
  late final AnimationController _animCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  Animation<Matrix4>? _matrixAnim;
  Offset _doubleTapOrigin = Offset.zero;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _txController.addListener(_notifyZoom);
    _animCtrl.addListener(() {
      if (_matrixAnim != null) {
        _txController.value = _matrixAnim!.value;
      }
    });
    widget.zoomController?.bindCanvas(_animateToScale);
    if (AppSettingsController.instance.mushafKeepZoom &&
        (widget.zoomController?.scale ?? 1.0) > 1.04) {
      final keep = widget.zoomController!.scale;
      _txController.value = Matrix4.identity()..scale(keep);
    }
  }

  @override
  void didUpdateWidget(covariant MushafPageCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.zoomController != widget.zoomController) {
      oldWidget.zoomController?.unbindCanvas(_animateToScale);
      widget.zoomController?.bindCanvas(_animateToScale);
    }
  }

  void _notifyZoom() {
    final scale = _txController.value.getMaxScaleOnAxis();
    widget.zoomController?.reportScale(scale);
    final zoomed = scale > 1.04;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
    widget.onZoomChanged(zoomed);
  }

  void _animateToScale(double targetScale, {Offset? focal}) {
    final clamped = targetScale.clamp(1.0, 4.0);
    Matrix4 targetMatrix;
    if (clamped <= 1.02) {
      targetMatrix = Matrix4.identity();
    } else {
      final origin = focal ??
          Offset(
            (context.size?.width ?? 360) / 2,
            (context.size?.height ?? 600) / 2,
          );
      final x = -origin.dx * (clamped - 1);
      final y = -origin.dy * (clamped - 1);
      targetMatrix = Matrix4.identity()
        ..translate(x, y)
        ..scale(clamped);
    }
    _matrixAnim = Matrix4Tween(
      begin: _txController.value,
      end: targetMatrix,
    ).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutCubic),
    );
    _animCtrl.forward(from: 0);
  }

  void _handleDoubleTap() {
    final currentScale = _txController.value.getMaxScaleOnAxis();
    if (currentScale > 1.08) {
      _animateToScale(1.0);
    } else {
      _animateToScale(2.25, focal: _doubleTapOrigin);
    }
  }

  @override
  void dispose() {
    widget.zoomController?.unbindCanvas(_animateToScale);
    _animCtrl.dispose();
    _txController.removeListener(_notifyZoom);
    _txController.dispose();
    super.dispose();
  }

  bool _isVerseAllowed(int surah, int verse) {
    if (widget.allowedSurahStart != null && widget.allowedVerseStart != null) {
      if (surah < widget.allowedSurahStart!) return false;
      if (surah == widget.allowedSurahStart! &&
          verse < widget.allowedVerseStart!) {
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
        transformationController: _txController,
        minScale: 1.0,
        maxScale: 4.0,
        panEnabled: _isZoomed,
        boundaryMargin: _isZoomed ? const EdgeInsets.all(24) : EdgeInsets.zero,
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
