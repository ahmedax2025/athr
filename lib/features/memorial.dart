import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_logo.dart';
import 'home.dart';

class MemorialGate extends StatefulWidget {
  const MemorialGate({super.key, this.previewOnly = false});
  final bool previewOnly;

  @override
  State<MemorialGate> createState() => _MemorialGateState();
}

class _MemorialGateState extends State<MemorialGate> {
  final settings = AppSettingsController.instance;
  final cloud = AthrCloudSync.instance;

  bool? _showWelcome;
  int _prayers = 0;
  bool _enteredWithoutHeart = false;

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
    await cloud.loadCached();
    if (!mounted) return;
    final remoteEnabled = cloud.memorialConfig.enabled;
    setState(() {
      _showWelcome = widget.previewOnly ? true : remoteEnabled;
    });
  }

  Future<void> _enterApp() async {
    if (!mounted) return;
    if (widget.previewOnly) {
      Navigator.pop(context);
    } else {
      setState(() {
        _enteredWithoutHeart = _prayers == 0;
        _showWelcome = false;
      });
    }
  }

  void _tapHeart(int targetTaps) {
    if (settings.hapticsEnabled) HapticFeedback.lightImpact();
    setState(() => _prayers = (_prayers + 1).clamp(0, targetTaps));
    if (_prayers >= targetTaps) {
      showAthrSnack(context, 'اللهم تقبّل الدعاء واجعله في ميزان حسناته');
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) _enterApp();
      });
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
      return HomePage(showHeartHint: _enteredWithoutHeart);
    }

    return AnimatedBuilder(
      animation: cloud,
      builder: (context, _) {
        final cfg = cloud.memorialConfig;
        final targetTaps = cfg.heartTapTarget.clamp(1, 7);
        final reduce = AthrMotion.reduce(
          context,
          userOverride: settings.reduceMotion,
        );

        Widget buildPortraitImage() {
          final localPath = cfg.localPhotoPath;
          if (localPath != null && File(localPath).existsSync()) {
            return Image.file(
              File(localPath),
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
              color: AthrPalette.goldLight,
              size: 64,
            ),
          );
        }

        return Scaffold(
          backgroundColor: AthrPalette.petroleumDeep,
          body: Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AthrPalette.petroleumDeep,
                        AthrPalette.petroleum,
                        Color(0xFF081C22),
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
                              color:
                                  AthrPalette.goldLight.withValues(alpha: 0.85),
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
                              child: buildPortraitImage(),
                            ),
                          ),
                        ),
                      );

                      return Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: compact ? 8 : 14,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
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
                                AthrWordmark(
                                  compact: compact,
                                  showCrest: true,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  cfg.subtitle,
                                  style: TextStyle(
                                    color: AthrPalette.inkDark
                                        .withValues(alpha: 0.84),
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                            if (cfg.showPhoto) ...[
                              SizedBox(height: compact ? 6 : 10),
                              if (bounded)
                                Expanded(
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxHeight: 238),
                                      child: portrait,
                                    ),
                                  ),
                                )
                              else
                                SizedBox(height: 170, child: portrait),
                            ],
                            SizedBox(height: compact ? 6 : 10),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AthrPalette.gold
                                        .withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AthrPalette.goldLight
                                          .withValues(alpha: 0.55),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.volunteer_activism_rounded,
                                        size: 14,
                                        color: AthrPalette.goldLight,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          cfg.charityLine,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            color: AthrPalette.goldLight,
                                            fontFamily: 'Amiri',
                                            fontSize: 15,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 0.2,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        AthrPalette.petroleumMid
                                            .withValues(alpha: 0.72),
                                        AthrPalette.petroleumDeep
                                            .withValues(alpha: 0.82),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: AthrPalette.gold
                                          .withValues(alpha: 0.9),
                                      width: 1.2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: AthrPalette.gold
                                            .withValues(alpha: 0.15),
                                        blurRadius: 12,
                                      ),
                                    ],
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      cfg.name,
                                      style: TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontFamily: 'Amiri',
                                        fontSize: compact ? 21 : 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                SizedBox(height: compact ? 6 : 8),
                                Container(
                                  width: double.infinity,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: compact ? 6 : 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.06),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AthrPalette.gold
                                          .withValues(alpha: 0.36),
                                    ),
                                  ),
                                  child: Text(
                                    cfg.prayer,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AthrPalette.inkDark,
                                      fontFamily: 'Amiri',
                                      fontSize: compact ? 13.5 : 15,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: compact ? 6 : 10),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (cfg.showHeart) ...[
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
                                          '${cfg.heartButtonText}، $_prayers من $targetTaps',
                                      child: InkWell(
                                        key: const Key('memorial-heart'),
                                        customBorder: const CircleBorder(),
                                        onTap: () => _tapHeart(targetTaps),
                                        child: Container(
                                          width: compact ? 64 : 80,
                                          height: compact ? 64 : 80,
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
                                                    ? Icons
                                                        .favorite_border_rounded
                                                    : Icons.favorite_rounded,
                                                size: compact ? 28 : 38,
                                                color: AthrPalette.goldLight,
                                              ),
                                              Text(
                                                '$_prayers/$targetTaps',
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
                                          ? '«${cfg.heartButtonText}» · ${_phrases[_prayers.clamp(0, _phrases.length - 1)]}'
                                          : _phrases[0],
                                      key: ValueKey(_prayers),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontFamily: 'Amiri',
                                        fontSize: compact ? 13.5 : 15.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: compact ? 5 : 8),
                                ],
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AthrPalette.gold,
                                          foregroundColor:
                                              AthrPalette.petroleumDeep,
                                          padding: EdgeInsets.symmetric(
                                            vertical: compact ? 8 : 11,
                                          ),
                                        ),
                                        onPressed: _enterApp,
                                        icon: const Icon(
                                          Icons.login_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          widget.previewOnly
                                              ? 'العودة للتطبيق'
                                              : cfg.enterButtonText,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Tooltip(
                                      message: 'مشاركة صدقة جارية',
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              AthrPalette.goldLight,
                                          side: BorderSide(
                                            color: AthrPalette.goldLight
                                                .withValues(alpha: 0.6),
                                          ),
                                          padding: EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: compact ? 8 : 11,
                                          ),
                                        ),
                                        onPressed: () {
                                          final msg =
                                              '${cfg.charityLine} — ${cfg.name}\n\n${cfg.prayer}\n\nتطبيق «أثر لا ينقطع» — صدقة جارية، قرآن وأذكار ومواقيت الصلاة.';
                                          PlatformBridge.shareText(
                                            msg,
                                            subject: 'صدقة جارية — ${cfg.name}',
                                          );
                                        },
                                        child: const Icon(
                                          Icons.share_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  ],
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
                    return SizedBox(
                      height: h,
                      child: buildColumn(bounded: true),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
