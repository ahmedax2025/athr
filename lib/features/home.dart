import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_logo.dart';
import '../core/widgets/athr_mini_player.dart';
import 'admin.dart';
import 'admin_app_controls.dart';
import 'charity.dart';
import 'contact.dart';
import 'custom_section_page.dart';
import 'hisn.dart';
import 'islamic_tools.dart';
import 'khatma.dart';
import 'memorial.dart';
import 'mushaf_reader.dart';
import 'notifications.dart';
import 'prayer.dart';
import 'prayer_tracking.dart';
import 'prophets_stories.dart';
import 'quran_index.dart';
import 'quran_radio.dart';
import 'settings.dart';
import 'tasbih.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, this.showHeartHint = false});
  final bool showHeartHint;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  final settings = AppSettingsController.instance;
  final cloud = AthrCloudSync.instance;
  PrayerScheduleSnapshot? _prayer;
  int _trackedToday = 0;
  DateTime _now = DateTime.now();
  Timer? _ticker;
  int _homeHeartTaps = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshDashboardData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.showHeartHint && cloud.memorialConfig.showHomeCard) {
        showAthrSnack(
          context,
          'لا تنسَ الضغط على القلب للدعاء للمغفور له بإذن الله',
        );
      }
      _checkPostAdhanDua();
    });
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final current = DateTime.now();
      final nextTime = _prayer?.nextPrayerTime;
      setState(() => _now = current);
      if (nextTime == null || !nextTime.isAfter(current)) {
        _refreshDashboardData();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshDashboardData(reloadPrefs: true);
      _checkPostAdhanDua();
    }
  }

  Future<void> _checkPostAdhanDua() async {
    final prayerTitle = await PlatformBridge.consumePostAdhanDua();
    if (!mounted || prayerTitle == null || prayerTitle.trim().isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AthrPalette.petroleumDeep,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AthrPalette.gold.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'دعاء ما بعد $prayerTitle',
                style: const TextStyle(
                  color: AthrPalette.goldLight,
                  fontFamily: 'Amiri',
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '«اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ»',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AthrPalette.inkDark,
                  fontFamily: 'Amiri',
                  fontSize: 18,
                  height: 1.75,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AthrPalette.gold,
                    foregroundColor: AthrPalette.petroleumDeep,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'آمين · إغلاق',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _refreshDashboardData({bool reloadPrefs = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (reloadPrefs) await prefs.reload();
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    await cloud.loadCached();
    await AppRemoteControls.instance.loadCached();
    unawaited(AppRemoteControls.instance.syncFromCloud());
    final snap = await PrayerCalculator.loadCurrentSnapshot(nowOverride: _now);
    final tracked = PrayerJournal(prefs).count(_now);
    final nextTime = snap.nextPrayerTime;
    final h12 = nextTime.hour % 12 == 0 ? 12 : nextTime.hour % 12;
    final formatted =
        '${h12.toString().padLeft(2, '0')}:${nextTime.minute.toString().padLeft(2, '0')} ${nextTime.hour >= 12 ? 'م' : 'ص'}';
    if (AppRemoteControls.instance.enableLockScreenBanner) {
      PlatformBridge.updatePrayerWidget(
        nextName: snap.nextPrayerName,
        nextTime: formatted,
        city: snap.locationLabel,
        hijriDate: HijriDate.formatHijri(
          _now,
          adjustment: settings.hijriAdjustment,
        ),
      );
    }
    if (mounted) {
      setState(() {
        _prayer = snap;
        _trackedToday = tracked;
      });
    }
    final pendingAdhan = await PlatformBridge.consumePendingPostAdhanPrayer();
    if (pendingAdhan != null && pendingAdhan.isNotEmpty && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showPostAdhanDuaSheet(context, prayerTitle: pendingAdhan);
        }
      });
    }
  }

  void _open(Widget page) {
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        transitionDuration: AthrMotion.duration(
          context,
          AthrDurations.medium,
          userOverride: settings.reduceMotion,
        ),
        pageBuilder: (_, _, _) => page,
        transitionsBuilder: (_, anim, _, child) {
          final curved =
              CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    ).then((_) => _refreshDashboardData());
  }

  Future<void> _toggleThemeQuick(BuildContext context) async {
    if (settings.hapticsEnabled) HapticFeedback.selectionClick();
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    await settings.setThemeMode(
      isCurrentlyDark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  String _formatClock(DateTime time) =>
      '${(time.hour % 12 == 0 ? 12 : time.hour % 12).toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  String _formatClockAmPm(DateTime time) =>
      '${_formatClock(time)} ${time.hour >= 12 ? 'م' : 'ص'}';

  String _formatCountdown(Duration d) {
    final safe = d.isNegative ? Duration.zero : d;
    final h = safe.inHours.toString().padLeft(2, '0');
    final m = (safe.inMinutes % 60).toString().padLeft(2, '0');
    final s = (safe.inSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  List<Color> _prayerSkyColors(String prayerName) => switch (prayerName) {
        'الفجر' => const [Color(0xFF1A3A48), Color(0xFF285566), Color(0xFF102A30)],
        'الظهر' => const [Color(0xFF214E58), Color(0xFF396F78), Color(0xFF14363C)],
        'العصر' => const [Color(0xFF28525A), Color(0xFF8C7A58), Color(0xFF15383E)],
        'المغرب' => const [Color(0xFF243B46), Color(0xFF7B5744), Color(0xFF122830)],
        _ => const [Color(0xFF0E2930), Color(0xFF19424B), Color(0xFF091B20)],
      };

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([settings, cloud]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
        final screenHeight = MediaQuery.sizeOf(context).height;
        final wirdToday = settings.wirdPagesOn(_now);
        final wirdGoal = settings.wirdGoalPages;
        final snap = _prayer;
        final remaining =
            snap == null ? Duration.zero : snap.nextPrayerTime.difference(_now);
        final homeCfg = cloud.homeConfig;

        return Scaffold(
          backgroundColor:
              isDark ? AthrPalette.canvasDark : AthrPalette.canvasLight,
          body: Column(
            children: [
              _buildCurvedHeader(
                context,
                compactHeight: screenHeight < 760,
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactScroll =
                        constraints.maxHeight < 290 || textScale > 1.35;
                    final showBanner = homeCfg.isBannerCurrentlyActive &&
                        constraints.maxHeight >= 460;

                    if (compactScroll) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Column(
                          children: [
                            if (homeCfg.isBannerCurrentlyActive) ...[
                              _buildRemoteBanner(homeCfg),
                              const SizedBox(height: 8),
                            ],
                            if (homeCfg.showWirdStrip) ...[
                              _buildDateWirdBar(context, wirdToday, wirdGoal),
                              const SizedBox(height: 9),
                            ],
                            if (homeCfg.showPrayerCard) ...[
                              SizedBox(
                                height: 158,
                                child: _buildPrayerSplitCard(snap, remaining),
                              ),
                              const SizedBox(height: 9),
                            ],
                            _buildGridSection(
                              homeCfg,
                              scrollableFallback: true,
                            ),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.fromLTRB(13, 7, 13, 7),
                      child: Column(
                        children: [
                          if (showBanner) ...[
                            _buildRemoteBanner(homeCfg),
                            const SizedBox(height: 6),
                          ],
                          if (homeCfg.showWirdStrip) ...[
                            _buildDateWirdBar(context, wirdToday, wirdGoal),
                            const SizedBox(height: 7),
                          ],
                          if (homeCfg.showPrayerCard) ...[
                            Expanded(
                              flex: 31,
                              child: _buildPrayerSplitCard(snap, remaining),
                            ),
                            const SizedBox(height: 7),
                          ],
                          Expanded(
                            flex: 56,
                            child: _buildGridSection(
                              homeCfg,
                              scrollableFallback: false,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const AthrMiniPlayerBar(),
              if (homeCfg.showBottomDock) _buildBottomDock(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRemoteBanner(HomeRemoteConfig cfg) {
    return SatinCard(
      darkAccent: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      borderRadius: AthrRadius.md,
      onTap: () {
        if (cfg.bannerUrl != null && cfg.bannerUrl!.startsWith('https://')) {
          launchUrl(
            Uri.parse(cfg.bannerUrl!),
            mode: LaunchMode.externalApplication,
          );
        } else if (cfg.pinnedKhatmaCode.isNotEmpty) {
          _open(KhatmaDetail(code: cfg.pinnedKhatmaCode));
        }
      },
      child: Row(
        children: [
          const Icon(
            Icons.auto_awesome_rounded,
            color: AthrPalette.goldLight,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              cfg.bannerBody.isNotEmpty
                  ? '${cfg.bannerTitle} · ${cfg.bannerBody}'
                  : cfg.bannerTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AthrPalette.inkDark,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (cfg.bannerUrl != null || cfg.pinnedKhatmaCode.isNotEmpty)
            const Icon(
              Icons.chevron_left_rounded,
              color: AthrPalette.goldLight,
              size: 18,
            ),
        ],
      ),
    );
  }

  Widget _buildGridSection(
    HomeRemoteConfig homeCfg, {
    required bool scrollableFallback,
  }) {
    final visible = homeCfg.sections.where((s) => s.visible).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final isDefaultEight = visible.length == 8 &&
        visible[0].id == 'quran' &&
        visible[1].id == 'hisn' &&
        visible[2].id == 'tasbih' &&
        visible[3].id == 'prayer_times' &&
        visible[4].id == 'prayer_tracking' &&
        visible[5].id == 'khatma' &&
        visible[6].id == 'charity' &&
        visible[7].id == 'contact';

    if (isDefaultEight) {
      if (scrollableFallback) {
        return Column(
          children: [
            SizedBox(height: 102, child: _buildBentoRow1(visible)),
            const SizedBox(height: 8),
            SizedBox(height: 82, child: _buildBentoRow2(visible)),
            const SizedBox(height: 8),
            SizedBox(height: 94, child: _buildBentoRow3(visible)),
          ],
        );
      }
      return Column(
        children: [
          Expanded(flex: 21, child: _buildBentoRow1(visible)),
          const SizedBox(height: 7),
          Expanded(flex: 16, child: _buildBentoRow2(visible)),
          const SizedBox(height: 7),
          Expanded(flex: 19, child: _buildBentoRow3(visible)),
        ],
      );
    }

    // Dynamic custom arrangement while respecting 3-2-3 luxury proportions
    final row1 = visible.take(3).toList();
    final row2 = visible.skip(3).take(2).toList();
    final row3 = visible.skip(5).toList();
    return Column(
      children: [
        if (row1.isNotEmpty)
          Expanded(
            flex: 21,
            child: _dynamicRow(row1, compactSquare: true),
          ),
        if (row2.isNotEmpty) ...[
          const SizedBox(height: 7),
          Expanded(
            flex: 16,
            child: _dynamicRow(row2, compactSquare: false),
          ),
        ],
        if (row3.isNotEmpty) ...[
          const SizedBox(height: 7),
          Expanded(
            flex: 19,
            child: _dynamicRow(row3, compactSquare: true),
          ),
        ],
      ],
    );
  }

  Widget _dynamicRow(
    List<HomeSectionConfig> items, {
    required bool compactSquare,
  }) {
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: compactSquare
                ? _bentoSquareTile(
                    title: items[i].title,
                    kind: _artworkForId(items[i].id),
                    darkAccent: items[i].darkAccent,
                    onTap: () => _openSection(items[i]),
                  )
                : _bentoWideTile(
                    title: items[i].title,
                    subtitle: items[i].id == 'prayer_tracking'
                        ? '$_trackedToday/5 اليوم'
                        : (items[i].subtitle.isNotEmpty
                            ? items[i].subtitle
                            : null),
                    kind: _artworkForId(items[i].id),
                    onTap: () => _openSection(items[i]),
                  ),
          ),
        ],
      ],
    );
  }

  FeatureArtworkKind _artworkForId(String id) => switch (id) {
        'quran' => FeatureArtworkKind.quran,
        'hisn' => FeatureArtworkKind.hisn,
        'tasbih' => FeatureArtworkKind.tasbih,
        'prayer_times' => FeatureArtworkKind.prayerTimes,
        'prayer_tracking' => FeatureArtworkKind.prayerTrack,
        'khatma' => FeatureArtworkKind.khatma,
        'charity' => FeatureArtworkKind.charity,
        _ => FeatureArtworkKind.contact,
      };

  void _openSection(HomeSectionConfig cfg) {
    if (cfg.externalUrl != null && cfg.externalUrl!.startsWith('https://')) {
      launchUrl(
        Uri.parse(cfg.externalUrl!),
        mode: LaunchMode.externalApplication,
      );
      return;
    }
    switch (cfg.id) {
      case 'quran':
        _open(const MushafEntryPage());
      case 'hisn':
        _open(const HisnPage());
      case 'tasbih':
        _open(const TasbihPage());
      case 'prayer_times':
        _open(const PrayerPage());
      case 'prayer_tracking':
        _open(const PrayerTrackingPage());
      case 'khatma':
        _open(const KhatmaPage());
      case 'charity':
        _open(const CharityPage());
      case 'contact':
        _open(const ContactPage());
      default:
        _open(CustomSectionPage(section: cfg));
    }
  }

  Widget _buildCurvedHeader(
    BuildContext context, {
    required bool compactHeight,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mem = cloud.memorialConfig;
    final portraitW = compactHeight ? 68.0 : 76.0;
    final portraitH = compactHeight ? 82.0 : 94.0;

    Widget buildPortrait() {
      final path = mem.localPhotoPath;
      if (path != null && File(path).existsSync()) {
        return Image.file(
          File(path),
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) => Image.asset(
            'assets/memorial/father_portrait.jpg',
            fit: BoxFit.cover,
            alignment: Alignment.topCenter,
          ),
        );
      }
      return Image.asset(
        'assets/memorial/father_portrait.jpg',
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        errorBuilder: (_, _, _) => const Icon(
          Icons.favorite_border,
          color: AthrPalette.inkDark,
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AthrPalette.petroleumDeep,
            AthrPalette.petroleum,
            AthrPalette.petroleumMid,
          ],
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Color(0x3307191D),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 94,
              child: CustomPaint(
                painter: MosqueSilhouettePainter(
                  color: Colors.black.withValues(alpha: 0.16),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  12,
                  4,
                  12,
                  compactHeight ? 7 : 11,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _headerCircleButton(
                              tooltip: 'التنبيهات والأذان',
                              icon: Icons.notifications_none_rounded,
                              onTap: () => _open(const NotificationsHubPage()),
                            ),
                            if (cloud.unreadInboxCount > 0)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: AthrPalette.goldLight,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(width: 6),
                        _headerCircleButton(
                          key: const Key('home-theme-toggle'),
                          tooltip: isDark ? 'الوضع النهاري' : 'الوضع الليلي',
                          icon: isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          onTap: () => _toggleThemeQuick(context),
                        ),
                        const Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AthrWordmark(
                                compact: true,
                                showCrest: true,
                              ),
                            ),
                          ),
                        ),
                        _headerCircleButton(
                          tooltip: 'البحث في القرآن',
                          icon: Icons.search_rounded,
                          onTap: () => _open(const QuranIndexPage(initialTab: 2)),
                        ),
                        const SizedBox(width: 6),
                        _headerCircleButton(
                          tooltip: 'الإعدادات',
                          icon: Icons.settings_outlined,
                          onTap: () => _open(const AppSettingsPage()),
                        ),
                      ],
                    ),
                    SizedBox(height: compactHeight ? 3 : 6),
                    // Elevated, distinctive Sadaqah Jariyah ribbon right under the logo
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: compactHeight ? 2.5 : 4,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AthrPalette.gold.withValues(alpha: 0.08),
                            AthrPalette.gold.withValues(alpha: 0.20),
                            AthrPalette.gold.withValues(alpha: 0.08),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AthrPalette.goldLight.withValues(alpha: 0.58),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 12,
                            color: AthrPalette.goldLight.withValues(alpha: 0.92),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              mem.charityLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AthrPalette.goldLight,
                                fontFamily: 'Amiri',
                                fontSize: compactHeight ? 11.2 : 12.2,
                                fontWeight: FontWeight.bold,
                                height: 1.15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.auto_awesome_rounded,
                            size: 12,
                            color: AthrPalette.goldLight.withValues(alpha: 0.92),
                          ),
                        ],
                      ),
                    ),
                    if (mem.showHomeCard) ...[
                      SizedBox(height: compactHeight ? 4 : 7),
                      InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => _open(const MemorialGate(previewOnly: true)),
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: compactHeight ? 6 : 9,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: AthrPalette.gold.withValues(alpha: 0.50),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.14),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              if (mem.showPhoto) ...[
                                Hero(
                                  tag: 'father-portrait',
                                  child: Container(
                                    width: portraitW,
                                    height: portraitH,
                                    padding: const EdgeInsets.all(2.5),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topRight,
                                        end: Alignment.bottomLeft,
                                        colors: [
                                          AthrPalette.goldLight,
                                          AthrPalette.goldDark,
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: AthrPalette.gold
                                              .withValues(alpha: 0.24),
                                          blurRadius: 12,
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(15.5),
                                      child: buildPortrait(),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 11),
                              ],
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () => _showQuickDuaDialog(context),
                                      child: Text(
                                        mem.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AthrPalette.goldLight,
                                          fontFamily: 'Amiri',
                                          fontSize: 19.5,
                                          fontWeight: FontWeight.bold,
                                          height: 1.15,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      mem.homePrayer,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AthrPalette.inkDark
                                            .withValues(alpha: 0.88),
                                        fontFamily: 'Amiri',
                                        fontSize: 12,
                                        height: 1.3,
                                      ),
                                    ),
                                    if (mem.showHeart) ...[
                                      const SizedBox(height: 5),
                                      Row(
                                        children: [
                                          InkWell(
                                            key: const Key('home-memorial-heart'),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            onTap: () {
                                              if (settings.hapticsEnabled) {
                                                HapticFeedback.lightImpact();
                                              }
                                              setState(() => _homeHeartTaps++);
                                            },
                                            child: AnimatedScale(
                                              scale: _homeHeartTaps.isOdd
                                                  ? 1.12
                                                  : 1.0,
                                              duration: AthrMotion.duration(
                                                context,
                                                AthrDurations.fast,
                                                userOverride:
                                                    settings.reduceMotion,
                                              ),
                                              curve: Curves.easeOutBack,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 3.5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: _homeHeartTaps > 0
                                                      ? AthrPalette.gold
                                                          .withValues(alpha: 0.24)
                                                      : Colors.white
                                                          .withValues(alpha: 0.08),
                                                  borderRadius:
                                                      BorderRadius.circular(999),
                                                  border: Border.all(
                                                    color: AthrPalette.goldLight
                                                        .withValues(alpha: 0.72),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      _homeHeartTaps > 0
                                                          ? Icons.favorite_rounded
                                                          : Icons
                                                              .favorite_border_rounded,
                                                      color:
                                                          AthrPalette.goldLight,
                                                      size: 14,
                                                    ),
                                                    const SizedBox(width: 5),
                                                    AnimatedSwitcher(
                                                      duration:
                                                          AthrMotion.duration(
                                                        context,
                                                        AthrDurations.fast,
                                                        userOverride:
                                                            settings.reduceMotion,
                                                      ),
                                                      child: Text(
                                                        _homeHeartTaps > 0
                                                            ? mem.heartButtonText
                                                            : 'ادعُ له',
                                                        key: ValueKey(
                                                          _homeHeartTaps > 0,
                                                        ),
                                                        style: const TextStyle(
                                                          color: AthrPalette
                                                              .goldLight,
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (_homeHeartTaps > 0) ...[
                                            const SizedBox(width: 6),
                                            Text(
                                              '($_homeHeartTaps)',
                                              style: TextStyle(
                                                color: AthrPalette.goldLight
                                                    .withValues(alpha: 0.85),
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCircleButton({
    Key? key,
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        key: key,
        color: Colors.white.withValues(alpha: 0.08),
        shape: CircleBorder(
          side: BorderSide(
            color: AthrPalette.goldLight.withValues(alpha: 0.40),
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8.5),
            child: Icon(icon, color: AthrPalette.goldLight, size: 19),
          ),
        ),
      ),
    );
  }

  Widget _buildDateWirdBar(
    BuildContext context,
    int wirdToday,
    int wirdGoal,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hijri = HijriDate.formatHijri(
      _now,
      adjustment: settings.hijriAdjustment,
    );
    final greg = HijriDate.formatGregorian(_now);

    return SatinCard(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      borderRadius: AthrRadius.pill,
      child: Row(
        children: [
          Icon(
            Icons.calendar_month_outlined,
            color: isDark ? AthrPalette.goldLight : AthrPalette.petroleum,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    hijri,
                    maxLines: 1,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11.5,
                    ),
                  ),
                ),
                const SizedBox(height: 1),
                Row(
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          greg,
                          maxLines: 1,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 10.5),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AthrPalette.gold.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '$wirdToday/$wirdGoal',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.bold,
                          color: isDark
                              ? AthrPalette.goldLight
                              : AthrPalette.petroleumDeep,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
            decoration: BoxDecoration(
              color: AthrPalette.petroleum.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AthrRadius.pill),
              border: Border.all(
                color: AthrPalette.gold.withValues(alpha: 0.35),
                width: 0.7,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (AppRemoteControls.instance.showStoriesCapsule)
                  Tooltip(
                    message: 'قصص الأنبياء والسيرة والصحابة',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _open(
                        const ProphetsStoriesPage(initialCategory: 'prophets'),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.podcasts_rounded,
                          color: isDark
                              ? AthrPalette.goldLight
                              : AthrPalette.petroleum,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                if (AppRemoteControls.instance.showTawasheehCapsule)
                  Tooltip(
                    message: 'التواشيح والابتهالات',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _open(
                        const ProphetsStoriesPage(initialCategory: 'tawasheeh'),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.music_note_rounded,
                          color: isDark
                              ? AthrPalette.goldLight
                              : AthrPalette.petroleum,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
                if (AppRemoteControls.instance.showRadioCapsule)
                  Tooltip(
                    message: 'راديو القرآن الكريم',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => _open(const QuranRadioPage()),
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.radio_rounded,
                          color: isDark
                              ? AthrPalette.goldLight
                              : AthrPalette.petroleum,
                          size: 14,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 3),
          Material(
            color: AthrPalette.petroleum,
            borderRadius: BorderRadius.circular(AthrRadius.pill),
            child: InkWell(
              borderRadius: BorderRadius.circular(AthrRadius.pill),
              onTap: () => _open(const MushafReader(resume: true)),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_stories_rounded,
                      color: AthrPalette.goldLight,
                      size: 13,
                    ),
                    SizedBox(width: 3),
                    Text(
                      'وردك اليوم',
                      style: TextStyle(
                        color: AthrPalette.inkDark,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrayerSplitCard(
    PrayerScheduleSnapshot? snap,
    Duration remaining,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final entries = snap?.entries ?? const <(String, DateTime)>[];
    final nextName = snap?.nextPrayerName ?? 'العصر';

    return SatinCard(
      padding: EdgeInsets.zero,
      onTap: () => _open(const PrayerPage()),
      child: Row(
        children: [
          Expanded(
            flex: 11,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: entries.isEmpty
                    ? const [Center(child: CircularProgressIndicator())]
                    : entries.map((e) {
                        final isNext = e.$1 == nextName;
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 0.5),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isNext
                                  ? AthrPalette.petroleum
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              border: isNext && isDark
                                  ? Border.all(
                                      color: AthrPalette.gold
                                          .withValues(alpha: 0.45),
                                      width: 0.7,
                                    )
                                  : null,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(
                                  _prayerMiniIcon(e.$1),
                                  size: 11.5,
                                  color: isNext
                                      ? AthrPalette.goldLight
                                      : (isDark
                                          ? AthrPalette.goldLight
                                          : AthrPalette.petroleum),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: AlignmentDirectional.centerStart,
                                    child: Text(
                                      e.$1,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        height: 1.05,
                                        fontWeight: isNext
                                            ? FontWeight.bold
                                            : FontWeight.w600,
                                        color: isNext
                                            ? AthrPalette.inkDark
                                            : null,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    _formatClock(e.$2),
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      height: 1.05,
                                      fontWeight: FontWeight.bold,
                                      color: isNext
                                          ? AthrPalette.goldLight
                                          : null,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
              ),
            ),
          ),
          Expanded(
            flex: 10,
            child: ClipRRect(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(AthrRadius.lg),
              ),
              child: Container(
                height: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: _prayerSkyColors(nextName),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 80,
                      child: CustomPaint(
                        painter: MosqueSilhouettePainter(
                          color: Colors.black.withValues(alpha: 0.28),
                          accentColor:
                              AthrPalette.goldLight.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.06),
                              Colors.black.withValues(alpha: 0.34),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AthrPalette.gold
                                      .withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AthrPalette.goldLight
                                        .withValues(alpha: 0.55),
                                    width: 0.7,
                                  ),
                                ),
                                child: const Text(
                                  'الصلاة القادمة',
                                  style: TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                nextName,
                                style: const TextStyle(
                                  color: AthrPalette.inkDark,
                                  fontFamily: 'Amiri',
                                  fontSize: 26,
                                  fontWeight: FontWeight.bold,
                                  height: 1.05,
                                ),
                              ),
                              if (snap != null) ...[
                                const SizedBox(height: 1),
                                Text(
                                  'الأذان ${_formatClockAmPm(snap.nextPrayerTime)}',
                                  style: TextStyle(
                                    color: AthrPalette.goldLight
                                        .withValues(alpha: 0.95),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                'الوقت المتبقي',
                                style: TextStyle(
                                  color: AthrPalette.inkDark
                                      .withValues(alpha: 0.88),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.36),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: AthrPalette.goldLight
                                        .withValues(alpha: 0.72),
                                    width: 1.0,
                                  ),
                                ),
                                child: Text(
                                  _formatCountdown(remaining),
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                    shadows: [
                                      Shadow(
                                        color:
                                            Colors.black.withValues(alpha: 0.5),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _prayerMiniIcon(String name) => switch (name) {
        'الفجر' => Icons.wb_twilight_rounded,
        'الشروق' => Icons.wb_sunny_outlined,
        'الظهر' => Icons.wb_sunny_rounded,
        'العصر' => Icons.sunny_snowing,
        'المغرب' => Icons.nights_stay_outlined,
        _ => Icons.nightlight_round,
      };

  Widget _buildBentoRow1(List<HomeSectionConfig> visible) {
    final s0 = visible[0];
    final s1 = visible[1];
    final s2 = visible[2];
    return Row(
      children: [
        Expanded(
          child: _bentoSquareTile(
            title: s0.title,
            kind: FeatureArtworkKind.quran,
            darkAccent: s0.darkAccent,
            onTap: () => _open(const MushafEntryPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: s1.title,
            kind: FeatureArtworkKind.hisn,
            darkAccent: s1.darkAccent,
            onTap: () => _open(const HisnPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: s2.title,
            kind: FeatureArtworkKind.tasbih,
            darkAccent: s2.darkAccent,
            onTap: () => _open(const TasbihPage()),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoRow2(List<HomeSectionConfig> visible) {
    final s3 = visible[3];
    final s4 = visible[4];
    return Row(
      children: [
        Expanded(
          child: _bentoWideTile(
            title: s3.title,
            kind: FeatureArtworkKind.prayerTimes,
            onTap: () => _open(const PrayerPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoWideTile(
            title: s4.title,
            subtitle: '$_trackedToday/5 اليوم',
            kind: FeatureArtworkKind.prayerTrack,
            onTap: () => _open(const PrayerTrackingPage()),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoRow3(List<HomeSectionConfig> visible) {
    final s5 = visible[5];
    final s6 = visible[6];
    final s7 = visible[7];
    return Row(
      children: [
        Expanded(
          child: _bentoSquareTile(
            title: s5.title,
            kind: FeatureArtworkKind.khatma,
            onTap: () => _open(const KhatmaPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: s6.title,
            kind: FeatureArtworkKind.charity,
            onTap: () => _open(const CharityPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: s7.title,
            kind: FeatureArtworkKind.contact,
            onTap: () => _open(const ContactPage()),
          ),
        ),
      ],
    );
  }

  Widget _bentoSquareTile({
    required String title,
    required FeatureArtworkKind kind,
    required VoidCallback onTap,
    bool darkAccent = false,
  }) {
    return SatinCard(
      darkAccent: darkAccent,
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: BespokeFeatureArtwork(
                  kind: kind,
                  size: 46,
                  darkSurface: darkAccent,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
                color: darkAccent ? AthrPalette.inkDark : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bentoWideTile({
    required String title,
    String? subtitle,
    required FeatureArtworkKind kind,
    required VoidCallback onTap,
  }) {
    return SatinCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: BespokeFeatureArtwork(kind: kind, size: 42),
              ),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AthrPalette.petroleum,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      subtitle,
                      style: const TextStyle(
                        color: AthrPalette.goldLight,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomDock(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AthrPalette.petroleumDeep,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Color(0x3307191D),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              _dockItem(
                label: 'المزيد',
                icon: Icons.grid_view_rounded,
                onTap: () => _showMoreSheet(context),
              ),
              _dockItem(
                label: 'القرآن',
                icon: Icons.auto_stories_outlined,
                onTap: () => _open(const MushafEntryPage()),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [
                            AthrPalette.goldLight,
                            AthrPalette.gold,
                          ],
                        ),
                        border: Border.all(
                          color: AthrPalette.petroleumDeep,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.home_rounded,
                        color: AthrPalette.petroleumDeep,
                        size: 20,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'الرئيسية',
                      style: TextStyle(
                        color: AthrPalette.goldLight,
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              _dockItem(
                label: 'الختمات',
                icon: Icons.groups_outlined,
                onTap: () => _open(const KhatmaPage()),
              ),
              _dockItem(
                label: 'الإعدادات',
                icon: Icons.settings_outlined,
                onTap: () => _open(const AppSettingsPage()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dockItem({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: AthrPalette.inkDark.withValues(alpha: 0.78),
                size: 20,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: AthrPalette.inkDark.withValues(alpha: 0.78),
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showQuickDuaDialog(BuildContext context) {
    final mem = cloud.memorialConfig;
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('دعوة من القلب'),
        content: Text(
          'اللهم اغفر لعبدك ${mem.name} وارحمه وعافه واعف عنه وأكرم نزله ووسع مدخله واجعل قبره روضة من رياض الجنة.',
          style: const TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 1.65),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('آمين'),
          ),
        ],
      ),
    );
  }

  Future<void> _showMoreSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            runSpacing: 4,
            children: [
              const Center(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'جميع أقسام أثر لا ينقطع',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              _moreItem(ctx, 'حصن المسلم', Icons.auto_stories, const HisnPage()),
              if (AppRemoteControls.instance.enablePersonalKhatmaPlan)
                _moreItem(
                  ctx,
                  'خطة ختم القرآن الفردية (15/30/60 يوم)',
                  Icons.event_note_rounded,
                  const PersonalKhatmaPlanPage(),
                ),
              if (AppRemoteControls.instance.enableFridaySunnah)
                _moreItem(
                  ctx,
                  'سنن يوم الجمعة المبارك',
                  Icons.mosque_rounded,
                  const FridaySunnahPage(),
                ),
              if (AppRemoteControls.instance.enableZakatCalculator)
                _moreItem(
                  ctx,
                  'حاسبة الزكاة والصدقة',
                  Icons.calculate_rounded,
                  const ZakatCalculatorPage(),
                ),
              ListTile(
                dense: true,
                leading: const Icon(
                  Icons.volunteer_activism_outlined,
                  color: AthrPalette.petroleum,
                ),
                title: const Text('دعاء ما بعد الأذان'),
                onTap: () {
                  Navigator.pop(ctx);
                  showPostAdhanDuaSheet(context);
                },
              ),
              _moreItem(
                ctx,
                'السبحة الإلكترونية',
                Icons.radio_button_checked,
                const TasbihPage(),
              ),
              _moreItem(
                ctx,
                'متابعة الصلاة',
                Icons.fact_check_outlined,
                const PrayerTrackingPage(),
              ),
              _moreItem(
                ctx,
                'فك كرب',
                Icons.volunteer_activism_outlined,
                const CharityPage(),
              ),
              _moreItem(
                ctx,
                'جاهزية التنبيهات والأذان',
                Icons.health_and_safety_outlined,
                const NotificationsHubPage(initialTab: 2),
              ),
              _moreItem(
                ctx,
                'لوحة الإدارة السحابية',
                Icons.admin_panel_settings_outlined,
                const AdminPage(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _moreItem(
    BuildContext sheetContext,
    String title,
    IconData icon,
    Widget page,
  ) {
    return ListTile(
      leading: Icon(icon, color: AthrPalette.petroleum),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: () {
        Navigator.pop(sheetContext);
        _open(page);
      },
    );
  }
}
