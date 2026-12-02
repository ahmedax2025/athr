import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'home.dart';

class MemorialGate extends StatefulWidget {
  const MemorialGate({super.key, this.previewOnly = false});
  final bool previewOnly;

  @override
  State<MemorialGate> createState() => _MemorialGateState();
}

class _MemorialGateState extends State<MemorialGate> {
  final settings = AppSettingsController.instance;

  bool? _showWelcome;
  int _prayers = 0;
  bool _dontShowAgain = false;

  static const _phrases = [
    'اضغط على القلب للدعاء له بالرحمة',
    'اللهم ارحمه برحمتك الواسعة',
    'اللهم اغفر له وأكرم نزله',
    'اللهم اجعل مثواه الفردوس الأعلى',
  ];

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    if (!settings.isLoaded) await settings.load();
    if (!mounted) return;
    setState(() {
      _showWelcome = widget.previewOnly ? true : settings.showMemorial;
      _dontShowAgain = !settings.showMemorial;
    });
  }

  Future<void> _enterApp() async {
    if (_dontShowAgain) {
      await settings.setShowMemorial(false);
    }
    if (!mounted) return;
    if (widget.previewOnly) {
      Navigator.pop(context);
    } else {
      setState(() => _showWelcome = false);
    }
  }

  void _tapHeart() {
    if (settings.hapticsEnabled) HapticFeedback.lightImpact();
    setState(() => _prayers = (_prayers + 1).clamp(0, 3));
    if (_prayers >= 3) {
      _enterApp();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showWelcome == null) {
      return const Scaffold(
        backgroundColor: AthrPalette.petroleumDeep,
        body: Center(
          child: CircularProgressIndicator(color: AthrPalette.goldLight),
        ),
      );
    }
    if (!_showWelcome! && !widget.previewOnly) {
      return const HomePage();
    }

    final reduce = AthrMotion.reduce(
      context,
      userOverride: settings.reduceMotion,
    );

    return Scaffold(
      backgroundColor: AthrPalette.petroleumDeep,
      body: Stack(
        children: [
          // Subtle deep petroleum atmospheric backdrop + geometric mosque silhouette
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AthrPalette.petroleumDeep,
                    AthrPalette.petroleum,
                    Color(0xFF0A2024),
                  ],
                ),
              ),
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  height: 180,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: MosqueSilhouettePainter(
                      color: Colors.black.withValues(alpha: 0.22),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final h = constraints.maxHeight;
                final compact = h < 740;

                Widget buildColumn({required bool bounded}) {
                  final portrait = Hero(
                    tag: 'father-portrait',
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            AthrPalette.petroleumMid,
                            AthrPalette.petroleumDeep,
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: AthrPalette.goldLight.withValues(alpha: 0.85),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(19),
                        child: AspectRatio(
                          aspectRatio: 0.86,
                          child: Image.asset(
                            'assets/memorial/father_portrait.jpg',
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.favorite_border,
                              color: AthrPalette.goldLight,
                              size: 64,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );

                  return Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: compact ? 6 : 12,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.previewOnly)
                              Align(
                                alignment: Alignment.centerRight,
                                child: IconButton(
                                  color: AthrPalette.goldLight,
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                            HeaderCrestEmblem(size: compact ? 30 : 42),
                            Text(
                              'أَثَرٌ لَا يَنْقَطِعُ',
                              style: TextStyle(
                                color: AthrPalette.goldLight,
                                fontFamily: 'Amiri',
                                fontSize: compact ? 23 : 28,
                                fontWeight: FontWeight.bold,
                                height: 1.08,
                              ),
                            ),
                            Text(
                              'ذِكْرَى طَيِّبَةٌ، وَدُعَاءٌ لَا يَنْقَطِعُ',
                              style: TextStyle(
                                color:
                                    AthrPalette.inkDark.withValues(alpha: 0.82),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: compact ? 6 : 10),
                        if (bounded)
                          Expanded(
                            child: Center(
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxHeight: 240),
                                child: portrait,
                              ),
                            ),
                          )
                        else
                          SizedBox(height: 170, child: portrait),
                        SizedBox(height: compact ? 6 : 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'صدقة جارية على روح المغفور له بإذن الله',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color:
                                    AthrPalette.inkDark.withValues(alpha: 0.90),
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AthrPalette.petroleumMid
                                    .withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color:
                                      AthrPalette.gold.withValues(alpha: 0.78),
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'عبدالوكيل عبدالسيد محمد',
                                  style: TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontFamily: 'Amiri',
                                    fontSize: compact ? 19 : 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 5 : 8),
                            Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: compact ? 5 : 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color:
                                      AthrPalette.gold.withValues(alpha: 0.36),
                                ),
                              ),
                              child: Text(
                                'اللهم اغفر له وارحمه وعافه واعف عنه، وأكرم نزله ووسع مدخله',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AthrPalette.inkDark,
                                  fontFamily: 'Amiri',
                                  fontSize: compact ? 13 : 14.5,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: compact ? 6 : 10),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedScale(
                              scale: reduce
                                  ? 1.0
                                  : (_prayers.isOdd ? 1.09 : 1.0),
                              duration: AthrMotion.duration(
                                context,
                                AthrDurations.fast,
                                userOverride: settings.reduceMotion,
                              ),
                              curve: Curves.easeOutBack,
                              child: Semantics(
                                button: true,
                                label:
                                    'اللهم ارحمه واغفر له، $_prayers من ثلاث ضغطات',
                                child: InkWell(
                                  key: const Key('memorial-heart'),
                                  customBorder: const CircleBorder(),
                                  onTap: _tapHeart,
                                  child: Container(
                                    width: compact ? 64 : 84,
                                    height: compact ? 64 : 84,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: _prayers > 0
                                          ? AthrPalette.gold
                                              .withValues(alpha: 0.16)
                                          : Colors.white
                                              .withValues(alpha: 0.05),
                                      border: Border.all(
                                        color: AthrPalette.goldLight
                                            .withValues(alpha: 0.65),
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          _prayers == 0
                                              ? Icons.favorite_border_rounded
                                              : Icons.favorite_rounded,
                                          size: compact ? 30 : 40,
                                          color: AthrPalette.goldLight,
                                        ),
                                        Text(
                                          '$_prayers/3',
                                          style: const TextStyle(
                                            color: AthrPalette.inkDark,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            AnimatedSwitcher(
                              duration: AthrMotion.duration(
                                context,
                                AthrDurations.fast,
                                userOverride: settings.reduceMotion,
                              ),
                              child: Text(
                                _prayers > 0
                                    ? '«اللهم ارحمه» · ${_phrases[_prayers]}'
                                    : _phrases[0],
                                key: ValueKey(_prayers),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontFamily: 'Amiri',
                                  fontSize: compact ? 14 : 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            SizedBox(height: compact ? 5 : 8),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AthrPalette.gold,
                                  foregroundColor: AthrPalette.petroleumDeep,
                                  padding: EdgeInsets.symmetric(
                                    vertical: compact ? 8 : 11,
                                  ),
                                ),
                                onPressed: _enterApp,
                                icon:
                                    const Icon(Icons.login_rounded, size: 18),
                                label: Text(
                                  widget.previewOnly
                                      ? 'العودة للتطبيق'
                                      : 'دخول التطبيق',
                                ),
                              ),
                            ),
                            if (!widget.previewOnly)
                              InkWell(
                                onTap: () => setState(
                                  () => _dontShowAgain = !_dontShowAgain,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: Checkbox(
                                          value: _dontShowAgain,
                                          activeColor: AthrPalette.goldLight,
                                          checkColor: AthrPalette.petroleumDeep,
                                          side: BorderSide(
                                            color: AthrPalette.inkDark
                                                .withValues(alpha: 0.7),
                                          ),
                                          onChanged: (v) => setState(
                                            () => _dontShowAgain = v ?? false,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'عدم إظهار هذه الشاشة مرة أخرى',
                                          style: TextStyle(
                                            color: AthrPalette.inkDark
                                                .withValues(alpha: 0.78),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }

                if (h < 540) {
                  return SingleChildScrollView(
                    child: buildColumn(bounded: false),
                  );
                }
                return SizedBox(height: h, child: buildColumn(bounded: true));
              },
            ),
          ),
        ],
      ),
    );
  }
}
