import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import 'admin.dart';
import 'charity.dart';
import 'contact.dart';
import 'hisn.dart';
import 'khatma.dart';
import 'memorial.dart';
import 'mushaf_reader.dart';
import 'notifications.dart';
import 'prayer.dart';
import 'prayer_tracking.dart';
import 'settings.dart';
import 'tasbih.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final settings = AppSettingsController.instance;
  PrayerScheduleSnapshot? _prayer;
  int _trackedToday = 0;
  DateTime _now = DateTime.now();
  Timer? _ticker;
  int _homeHeartTaps = 0;

  @override
  void initState() {
    super.initState();
    _refreshDashboardData();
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
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _refreshDashboardData() async {
    if (!settings.isLoaded) await settings.load();
    final snap = await PrayerCalculator.loadCurrentSnapshot(nowOverride: _now);
    final prefs = await SharedPreferences.getInstance();
    final tracked = PrayerJournal(prefs).count(_now);
    if (mounted) {
      setState(() {
        _prayer = snap;
        _trackedToday = tracked;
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
          final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    ).then((_) => _refreshDashboardData());
  }

  String _formatClock(DateTime time) =>
      '${(time.hour % 12 == 0 ? 12 : time.hour % 12).toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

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
      animation: settings,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
        final wirdToday = settings.wirdPagesOn(_now);
        final wirdGoal = settings.wirdGoalPages;
        final snap = _prayer;
        final remaining = snap == null
            ? Duration.zero
            : snap.nextPrayerTime.difference(_now);

        return Scaffold(
          backgroundColor:
              isDark ? AthrPalette.canvasDark : AthrPalette.canvasLight,
          body: Column(
            children: [
              _buildCurvedHeader(context),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compactScroll =
                        constraints.maxHeight < 470 || textScale > 1.18;

                    if (compactScroll) {
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                        child: Column(
                          children: [
                            _buildDateWirdBar(context, wirdToday, wirdGoal),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 162,
                              child: _buildPrayerSplitCard(snap, remaining),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(height: 106, child: _buildBentoRow1()),
                            const SizedBox(height: 9),
                            SizedBox(height: 86, child: _buildBentoRow2()),
                            const SizedBox(height: 9),
                            SizedBox(height: 98, child: _buildBentoRow3()),
                          ],
                        ),
                      );
                    }

                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                      child: Column(
                        children: [
                          _buildDateWirdBar(context, wirdToday, wirdGoal),
                          const SizedBox(height: 8),
                          Expanded(
                            flex: 32,
                            child: _buildPrayerSplitCard(snap, remaining),
                          ),
                          const SizedBox(height: 8),
                          Expanded(flex: 21, child: _buildBentoRow1()),
                          const SizedBox(height: 7),
                          Expanded(flex: 16, child: _buildBentoRow2()),
                          const SizedBox(height: 7),
                          Expanded(flex: 19, child: _buildBentoRow3()),
                        ],
                      ),
                    );
                  },
                ),
              ),
              _buildBottomDock(context),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCurvedHeader(BuildContext context) {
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
              height: 92,
              child: CustomPaint(
                painter: MosqueSilhouettePainter(
                  color: Colors.black.withValues(alpha: 0.16),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _headerCircleButton(
                          tooltip: 'التنبيهات والأذان',
                          icon: Icons.notifications_none_rounded,
                          onTap: () => _open(const NotificationsHubPage()),
                        ),
                        const Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  HeaderCrestEmblem(size: 30),
                                  Text(
                                    'أثر لا ينقطع',
                                    style: TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 25,
                                      fontWeight: FontWeight.bold,
                                      height: 1.05,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        _headerCircleButton(
                          tooltip: 'الإعدادات',
                          icon: Icons.settings_outlined,
                          onTap: () => _open(const AppSettingsPage()),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AthrPalette.gold.withValues(alpha: 0.42),
                        ),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => _open(
                              const MemorialGate(previewOnly: true),
                            ),
                            child: Hero(
                              tag: 'father-portrait',
                              child: Container(
                                width: 68,
                                height: 82,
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
                                          .withValues(alpha: 0.22),
                                      blurRadius: 12,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(15.5),
                                  child: Image.asset(
                                    'assets/memorial/father_portrait.jpg',
                                    fit: BoxFit.cover,
                                    alignment: Alignment.topCenter,
                                    errorBuilder: (_, _, _) => const Icon(
                                      Icons.favorite_border,
                                      color: AthrPalette.inkDark,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'صدقة جارية على روح المغفور له بإذن الله',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AthrPalette.inkDark
                                        .withValues(alpha: 0.88),
                                    fontSize: 10.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _showQuickDuaDialog(context),
                                  child: const Text(
                                    'عبدالوكيل عبدالسيد محمد',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      height: 1.15,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'اللهم اغفر له وارحمه واجعل قبره روضة من رياض الجنة',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AthrPalette.inkDark
                                        .withValues(alpha: 0.82),
                                    fontFamily: 'Amiri',
                                    fontSize: 11.5,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    InkWell(
                                      key: const Key('home-memorial-heart'),
                                      borderRadius: BorderRadius.circular(999),
                                      onTap: () {
                                        if (settings.hapticsEnabled) {
                                          HapticFeedback.lightImpact();
                                        }
                                        setState(() => _homeHeartTaps++);
                                      },
                                      child: AnimatedScale(
                                        scale: _homeHeartTaps.isOdd ? 1.12 : 1.0,
                                        duration: AthrMotion.duration(
                                          context,
                                          AthrDurations.fast,
                                          userOverride: settings.reduceMotion,
                                        ),
                                        curve: Curves.easeOutBack,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _homeHeartTaps > 0
                                                ? AthrPalette.gold
                                                    .withValues(alpha: 0.22)
                                                : Colors.white
                                                    .withValues(alpha: 0.08),
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(
                                              color: AthrPalette.goldLight
                                                  .withValues(alpha: 0.68),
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
                                                color: AthrPalette.goldLight,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 5),
                                              AnimatedSwitcher(
                                                duration: AthrMotion.duration(
                                                  context,
                                                  AthrDurations.fast,
                                                  userOverride:
                                                      settings.reduceMotion,
                                                ),
                                                child: Text(
                                                  _homeHeartTaps > 0
                                                      ? 'اللهم ارحمه'
                                                      : 'ادعُ له',
                                                  key: ValueKey(
                                                    _homeHeartTaps > 0,
                                                  ),
                                                  style: const TextStyle(
                                                    color:
                                                        AthrPalette.goldLight,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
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
                                              .withValues(alpha: 0.8),
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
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
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: AthrPalette.goldLight, size: 20),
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
    final hijri = HijriDate.formatHijri(
      _now,
      adjustment: settings.hijriAdjustment,
    );
    final greg = HijriDate.formatGregorian(_now);

    return SatinCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      borderRadius: AthrRadius.pill,
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            color: AthrPalette.petroleum,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hijri,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 11.5,
                  ),
                ),
                Text(
                  '$greg · ورد اليوم $wirdToday/$wirdGoal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Material(
            color: AthrPalette.petroleum,
            borderRadius: BorderRadius.circular(AthrRadius.pill),
            child: InkWell(
              borderRadius: BorderRadius.circular(AthrRadius.pill),
              onTap: () => _open(const MushafReader(resume: true)),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.auto_stories_rounded,
                      color: AthrPalette.goldLight,
                      size: 16,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'وردك اليوم',
                      style: TextStyle(
                        color: AthrPalette.inkDark,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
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
          // Right side in RTL: 6 compact prayer rows
          Expanded(
            flex: 11,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: entries.isEmpty
                    ? const [Center(child: CircularProgressIndicator())]
                    : entries.map((e) {
                        final isNext = e.$1 == nextName;
                        return Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isNext
                                  ? AthrPalette.petroleum
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _prayerMiniIcon(e.$1),
                                  size: 13,
                                  color: isNext
                                      ? AthrPalette.goldLight
                                      : (isDark
                                          ? AthrPalette.goldLight
                                          : AthrPalette.petroleum),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    e.$1,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isNext
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: isNext
                                          ? AthrPalette.inkDark
                                          : null,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatClock(e.$2),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: isNext
                                        ? AthrPalette.goldLight
                                        : null,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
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

          // Left side in RTL: Atmospheric Mosque + Next Prayer + Countdown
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
                      height: 82,
                      child: CustomPaint(
                        painter: MosqueSilhouettePainter(
                          color: Colors.black.withValues(alpha: 0.28),
                          accentColor:
                              AthrPalette.goldLight.withValues(alpha: 0.55),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Text(
                                'الصلاة القادمة',
                                style: TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                nextName,
                                style: const TextStyle(
                                  color: AthrPalette.inkDark,
                                  fontFamily: 'Amiri',
                                  fontSize: 27,
                                  fontWeight: FontWeight.bold,
                                  height: 1.05,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'الوقت المتبقي',
                                style: TextStyle(
                                  color: AthrPalette.inkDark
                                      .withValues(alpha: 0.8),
                                  fontSize: 10.5,
                                ),
                              ),
                              Text(
                                _formatCountdown(remaining),
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: [FontFeature.tabularFigures()],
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

  Widget _buildBentoRow1() {
    return Row(
      children: [
        Expanded(
          child: _bentoSquareTile(
            title: 'القرآن الكريم',
            kind: FeatureArtworkKind.quran,
            onTap: () => _open(const MushafEntryPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: 'حصن المسلم',
            kind: FeatureArtworkKind.hisn,
            onTap: () => _open(const HisnPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: 'السبحة الإلكترونية',
            kind: FeatureArtworkKind.tasbih,
            darkAccent: true,
            onTap: () => _open(const TasbihPage()),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoRow2() {
    return Row(
      children: [
        Expanded(
          child: _bentoWideTile(
            title: 'مواقيت الصلاة',
            kind: FeatureArtworkKind.prayerTimes,
            onTap: () => _open(const PrayerPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoWideTile(
            title: 'متابعة الصلاة',
            subtitle: '$_trackedToday/5 اليوم',
            kind: FeatureArtworkKind.prayerTrack,
            onTap: () => _open(const PrayerTrackingPage()),
          ),
        ),
      ],
    );
  }

  Widget _buildBentoRow3() {
    return Row(
      children: [
        Expanded(
          child: _bentoSquareTile(
            title: 'الختمات الجماعية',
            kind: FeatureArtworkKind.khatma,
            onTap: () => _open(const KhatmaPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: 'فك كرب',
            kind: FeatureArtworkKind.charity,
            onTap: () => _open(const CharityPage()),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _bentoSquareTile(
            title: 'تواصل معنا',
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('دعوة من القلب'),
        content: const Text(
          'اللهم اغفر لعبدك عبدالوكيل عبدالسيد محمد وارحمه وعافه واعف عنه وأكرم نزله ووسع مدخله واجعل قبره روضة من رياض الجنة.',
          style: TextStyle(fontFamily: 'Amiri', fontSize: 18, height: 1.65),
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
                'تشخيص الأذان والتنبيهات',
                Icons.health_and_safety_outlined,
                const NotificationsHubPage(initialTab: 2),
              ),
              _moreItem(
                ctx,
                'لوحة الإدارة',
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
