import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/preferences_service.dart';
import '../theme/athr_theme.dart';

/// Tactile, satin-finished dashboard card matching the Serenity editorial look
/// with subtle diagonal sheen, hairline champagne gold border, and press scale.
class SatinCard extends StatefulWidget {
  const SatinCard({
    super.key,
    required this.child,
    this.onTap,
    this.darkAccent = false,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = AthrRadius.lg,
    this.borderColor,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool darkAccent;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;

  @override
  State<SatinCard> createState() => _SatinCardState();
}

class _SatinCardState extends State<SatinCard> {
  bool _pressed = false;

  void _handleTapDown(TapDownDetails _) {
    if (widget.onTap != null) setState(() => _pressed = true);
  }

  void _handleTapCancel() {
    if (_pressed) setState(() => _pressed = false);
  }

  void _handleTap() {
    if (_pressed) setState(() => _pressed = false);
    if (AppSettingsController.instance.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final darkSurface = widget.darkAccent || isDark;
    final colors = widget.darkAccent
        ? const [
            AthrPalette.petroleumMid,
            AthrPalette.petroleum,
            AthrPalette.petroleumDeep,
          ]
        : isDark
            ? const [AthrPalette.elevatedDark, AthrPalette.surfaceDark]
            : const [
                Color(0xFFF6F0E6),
                AthrPalette.sandCard,
                Color(0xFFE7DBC8),
              ];
    final border = widget.borderColor ??
        (widget.darkAccent
            ? AthrPalette.gold.withValues(alpha: 0.72)
            : isDark
                ? AthrPalette.gold.withValues(alpha: 0.26)
                : AthrPalette.goldHairline);

    final reduce = AthrMotion.reduce(
      context,
      userOverride: AppSettingsController.instance.reduceMotion,
    );

    return AnimatedScale(
      scale: _pressed && !reduce ? 0.965 : 1.0,
      duration: reduce ? Duration.zero : AthrDurations.fast,
      curve: Curves.easeOutCubic,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap == null ? null : _handleTap,
          onTapDown: _handleTapDown,
          onTapCancel: _handleTapCancel,
          splashColor: AthrPalette.gold.withValues(alpha: 0.16),
          highlightColor: AthrPalette.gold.withValues(alpha: 0.08),
          child: Ink(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(color: border, width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: (darkSurface
                          ? Colors.black
                          : const Color(0xFF6A583B))
                      .withValues(alpha: darkSurface ? 0.25 : 0.10),
                  blurRadius: 14,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: CustomPaint(
              painter: _SatinSheenPainter(
                sheenColor: darkSurface
                    ? AthrPalette.goldLight.withValues(alpha: 0.05)
                    : Colors.white.withValues(alpha: 0.24),
                subtleMode: darkSurface,
              ),
              child: Padding(
                padding: widget.padding,
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SatinSheenPainter extends CustomPainter {
  const _SatinSheenPainter({
    required this.sheenColor,
    this.subtleMode = false,
  });
  final Color sheenColor;
  final bool subtleMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (subtleMode) {
      // Soft ambient radial corner shimmer — avoids harsh diagonal grey bands in Dark Mode.
      final glow = Paint()
        ..shader = RadialGradient(
          center: Alignment.topRight,
          radius: 1.15,
          colors: [
            sheenColor,
            sheenColor.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), glow);
      return;
    }
    final paint = Paint()
      ..color = sheenColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;
    final path = Path()
      ..moveTo(-size.width * 0.1, size.height * 0.65)
      ..quadraticBezierTo(
        size.width * 0.45,
        size.height * 0.18,
        size.width * 1.15,
        size.height * 0.42,
      );
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _SatinSheenPainter oldDelegate) =>
      oldDelegate.sheenColor != sheenColor ||
      oldDelegate.subtleMode != subtleMode;
}

/// Clean architectural mosque silhouette painter used in the Serenity header
/// and Next Prayer hero card.
class MosqueSilhouettePainter extends CustomPainter {
  const MosqueSilhouettePainter({
    required this.color,
    this.accentColor,
  });

  final Color color;
  final Color? accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;
    final base = h * 0.92;

    final path = Path()
      ..moveTo(0, h)
      ..lineTo(0, base)
      // Left minaret
      ..lineTo(w * 0.13, base)
      ..lineTo(w * 0.13, h * 0.36)
      ..lineTo(w * 0.115, h * 0.33)
      ..lineTo(w * 0.145, h * 0.22)
      ..lineTo(w * 0.175, h * 0.33)
      ..lineTo(w * 0.16, h * 0.36)
      ..lineTo(w * 0.16, base)
      // Side small dome
      ..lineTo(w * 0.23, base)
      ..lineTo(w * 0.23, h * 0.72)
      ..quadraticBezierTo(w * 0.29, h * 0.54, w * 0.35, h * 0.72)
      ..lineTo(w * 0.35, base)
      // Main grand dome
      ..lineTo(w * 0.39, base)
      ..lineTo(w * 0.39, h * 0.62)
      ..cubicTo(w * 0.39, h * 0.30, w * 0.61, h * 0.30, w * 0.61, h * 0.62)
      ..lineTo(w * 0.61, base)
      // Right smaller dome
      ..lineTo(w * 0.65, base)
      ..lineTo(w * 0.65, h * 0.74)
      ..quadraticBezierTo(w * 0.70, h * 0.58, w * 0.75, h * 0.74)
      ..lineTo(w * 0.75, base)
      // Right taller minaret
      ..lineTo(w * 0.81, base)
      ..lineTo(w * 0.81, h * 0.28)
      ..lineTo(w * 0.79, h * 0.24)
      ..lineTo(w * 0.825, h * 0.10)
      ..lineTo(w * 0.86, h * 0.24)
      ..lineTo(w * 0.84, h * 0.28)
      ..lineTo(w * 0.84, base)
      ..lineTo(w, base)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(path, fill);

    if (accentColor != null) {
      final finial = Paint()
        ..color = accentColor!
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        Offset(w * 0.50, h * 0.38),
        Offset(w * 0.50, h * 0.28),
        finial,
      );
      canvas.drawCircle(Offset(w * 0.50, h * 0.26), 2.5, finial);
    }
  }

  @override
  bool shouldRepaint(covariant MosqueSilhouettePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.accentColor != accentColor;
}

/// Top emblem combining a subtle pointed Islamic arch with an open Mushaf.
class HeaderCrestEmblem extends StatelessWidget {
  const HeaderCrestEmblem({
    super.key,
    this.size = 44,
    this.color = AthrPalette.goldLight,
  });
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size * 0.82),
      painter: _CrestPainter(color: color),
    );
  }
}

class _CrestPainter extends CustomPainter {
  const _CrestPainter({this.color = AthrPalette.goldLight});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final w = size.width;
    final h = size.height;

    // Pointed arch outline
    final arch = Path()
      ..moveTo(w * 0.22, h * 0.76)
      ..quadraticBezierTo(w * 0.22, h * 0.28, w * 0.5, h * 0.08)
      ..quadraticBezierTo(w * 0.78, h * 0.28, w * 0.78, h * 0.76);
    canvas.drawPath(arch, gold);

    // Subtle open book pages at bottom
    final bookFill = Paint()
      ..color = AthrPalette.gold.withValues(alpha: 0.20)
      ..style = PaintingStyle.fill;
    final book = Path()
      ..moveTo(w * 0.14, h * 0.86)
      ..quadraticBezierTo(w * 0.32, h * 0.72, w * 0.5, h * 0.88)
      ..quadraticBezierTo(w * 0.68, h * 0.72, w * 0.86, h * 0.86)
      ..lineTo(w * 0.82, h * 0.58)
      ..quadraticBezierTo(w * 0.66, h * 0.48, w * 0.5, h * 0.64)
      ..quadraticBezierTo(w * 0.34, h * 0.48, w * 0.18, h * 0.58)
      ..close();
    canvas.drawPath(book, bookFill);
    canvas.drawPath(book, gold);
    canvas.drawLine(Offset(w * 0.5, h * 0.64), Offset(w * 0.5, h * 0.88), gold);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

enum FeatureArtworkKind {
  quran,
  hisn,
  tasbih,
  prayerTimes,
  prayerTrack,
  khatma,
  charity,
  contact,
}

/// Custom vector artwork for each dashboard section card so the grid looks
/// crafted rather than generic flat Material icons.
class BespokeFeatureArtwork extends StatelessWidget {
  const BespokeFeatureArtwork({
    super.key,
    required this.kind,
    this.size = 48,
    this.darkSurface = false,
  });

  final FeatureArtworkKind kind;
  final double size;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = darkSurface || isDark
        ? AthrPalette.goldLight
        : AthrPalette.petroleumDeep;
    final accent = AthrPalette.gold;

    return CustomPaint(
      size: Size(size, size),
      painter: _FeatureArtworkPainter(
        kind: kind,
        primary: primary,
        accent: accent,
        darkSurface: darkSurface || isDark,
      ),
    );
  }
}

class _FeatureArtworkPainter extends CustomPainter {
  const _FeatureArtworkPainter({
    required this.kind,
    required this.primary,
    required this.accent,
    required this.darkSurface,
  });

  final FeatureArtworkKind kind;
  final Color primary;
  final Color accent;
  final bool darkSurface;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = primary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final goldFill = Paint()
      ..color = accent.withValues(alpha: darkSurface ? 0.30 : 0.25)
      ..style = PaintingStyle.fill;
    final goldStroke = Paint()
      ..color = darkSurface ? AthrPalette.goldLight : AthrPalette.goldDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final deepFill = Paint()
      ..color = primary.withValues(alpha: darkSurface ? 0.20 : 0.14)
      ..style = PaintingStyle.fill;

    switch (kind) {
      case FeatureArtworkKind.quran:
        // Ornate tilted Mushaf volume with golden medallion
        canvas.save();
        canvas.translate(w * 0.5, h * 0.5);
        canvas.rotate(-0.18);
        final cover = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w * 0.58, height: h * 0.72),
          const Radius.circular(6),
        );
        canvas.drawRRect(cover, deepFill);
        canvas.drawRRect(cover, stroke);
        final inner = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w * 0.42, height: h * 0.54),
          const Radius.circular(4),
        );
        canvas.drawRRect(inner, goldStroke);
        canvas.drawCircle(Offset.zero, w * 0.11, goldFill);
        canvas.drawCircle(Offset.zero, w * 0.11, goldStroke);
        canvas.restore();

      case FeatureArtworkKind.hisn:
        // Two stacked hardcover Islamic volumes
        final bottom = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.14, h * 0.52, w * 0.72, h * 0.26),
          const Radius.circular(5),
        );
        final top = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.18, h * 0.24, w * 0.64, h * 0.24),
          const Radius.circular(5),
        );
        canvas.drawRRect(bottom, deepFill);
        canvas.drawRRect(bottom, stroke);
        canvas.drawRRect(top, goldFill);
        canvas.drawRRect(top, stroke);
        canvas.drawLine(Offset(w * 0.27, h * 0.36), Offset(w * 0.73, h * 0.36), goldStroke);
        canvas.drawLine(Offset(w * 0.23, h * 0.65), Offset(w * 0.77, h * 0.65), goldStroke);

      case FeatureArtworkKind.tasbih:
        // Circular loop of luminous beads + tassel
        final center = Offset(w * 0.5, h * 0.43);
        final radius = w * 0.29;
        final beadFill = Paint()
          ..color = AthrPalette.goldLight
          ..style = PaintingStyle.fill;
        final beadBorder = Paint()
          ..color = AthrPalette.goldDark
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1;
        for (var i = 0; i < 12; i++) {
          final angle = (i / 12) * math.pi * 2;
          final pos = Offset(
            center.dx + math.cos(angle) * radius,
            center.dy + math.sin(angle) * radius,
          );
          final r = i == 3 ? w * 0.075 : w * 0.058;
          canvas.drawCircle(pos, r, beadFill);
          canvas.drawCircle(pos, r, beadBorder);
        }
        canvas.drawLine(
          Offset(center.dx, center.dy + radius + w * 0.06),
          Offset(center.dx, h * 0.90),
          goldStroke,
        );
        canvas.drawLine(
          Offset(center.dx - w * 0.06, h * 0.88),
          Offset(center.dx + w * 0.06, h * 0.88),
          goldStroke,
        );

      case FeatureArtworkKind.prayerTimes:
        // Elegant mosque skyline icon
        final m = MosqueSilhouettePainter(
          color: primary.withValues(alpha: 0.82),
          accentColor: AthrPalette.goldDark,
        );
        m.paint(canvas, size);

      case FeatureArtworkKind.prayerTrack:
        // Calendar card with checkmark badge
        final cal = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.16, h * 0.22, w * 0.68, h * 0.62),
          const Radius.circular(8),
        );
        canvas.drawRRect(cal, goldFill);
        canvas.drawRRect(cal, stroke);
        canvas.drawLine(Offset(w * 0.16, h * 0.39), Offset(w * 0.84, h * 0.39), stroke);
        canvas.drawLine(Offset(w * 0.34, h * 0.14), Offset(w * 0.34, h * 0.27), stroke);
        canvas.drawLine(Offset(w * 0.66, h * 0.14), Offset(w * 0.66, h * 0.27), stroke);
        final check = Path()
          ..moveTo(w * 0.36, h * 0.60)
          ..lineTo(w * 0.46, h * 0.70)
          ..lineTo(w * 0.65, h * 0.51);
        canvas.drawPath(check, goldStroke..strokeWidth = 2.5);

      case FeatureArtworkKind.khatma:
        // Three companions gathered above an open Quran
        for (final dx in [w * 0.30, w * 0.50, w * 0.70]) {
          final r = dx == w * 0.50 ? w * 0.095 : w * 0.075;
          final dy = dx == w * 0.50 ? h * 0.26 : h * 0.31;
          canvas.drawCircle(Offset(dx, dy), r, deepFill);
          canvas.drawCircle(Offset(dx, dy), r, stroke);
        }
        final book = Path()
          ..moveTo(w * 0.14, h * 0.78)
          ..quadraticBezierTo(w * 0.32, h * 0.62, w * 0.50, h * 0.78)
          ..quadraticBezierTo(w * 0.68, h * 0.62, w * 0.86, h * 0.78)
          ..lineTo(w * 0.82, h * 0.52)
          ..quadraticBezierTo(w * 0.66, h * 0.44, w * 0.50, h * 0.58)
          ..quadraticBezierTo(w * 0.34, h * 0.44, w * 0.18, h * 0.52)
          ..close();
        canvas.drawPath(book, goldFill);
        canvas.drawPath(book, stroke);

      case FeatureArtworkKind.charity:
        // Caring hand nurturing a green sprout
        final leafLeft = Path()
          ..moveTo(w * 0.50, h * 0.52)
          ..quadraticBezierTo(w * 0.28, h * 0.42, w * 0.32, h * 0.22)
          ..quadraticBezierTo(w * 0.48, h * 0.25, w * 0.50, h * 0.52);
        final leafRight = Path()
          ..moveTo(w * 0.50, h * 0.44)
          ..quadraticBezierTo(w * 0.72, h * 0.34, w * 0.68, h * 0.16)
          ..quadraticBezierTo(w * 0.52, h * 0.20, w * 0.50, h * 0.44);
        final greenFill = Paint()
          ..color = AthrPalette.success.withValues(alpha: 0.78)
          ..style = PaintingStyle.fill;
        canvas.drawPath(leafLeft, greenFill);
        canvas.drawPath(leafRight, greenFill);
        canvas.drawLine(Offset(w * 0.50, h * 0.58), Offset(w * 0.50, h * 0.30), stroke);
        final hand = Path()
          ..moveTo(w * 0.18, h * 0.72)
          ..quadraticBezierTo(w * 0.44, h * 0.64, w * 0.78, h * 0.68)
          ..quadraticBezierTo(w * 0.72, h * 0.84, w * 0.44, h * 0.84)
          ..lineTo(w * 0.18, h * 0.82)
          ..close();
        canvas.drawPath(hand, goldFill);
        canvas.drawPath(hand, stroke);

      case FeatureArtworkKind.contact:
        // Crisp support headset with warm gold mic arc
        final arc = Rect.fromCircle(
          center: Offset(w * 0.50, h * 0.46),
          radius: w * 0.28,
        );
        canvas.drawArc(arc, math.pi, math.pi, false, stroke);
        final earL = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.16, h * 0.44, w * 0.13, h * 0.26),
          const Radius.circular(6),
        );
        final earR = RRect.fromRectAndRadius(
          Rect.fromLTWH(w * 0.71, h * 0.44, w * 0.13, h * 0.26),
          const Radius.circular(6),
        );
        canvas.drawRRect(earL, goldFill);
        canvas.drawRRect(earL, stroke);
        canvas.drawRRect(earR, goldFill);
        canvas.drawRRect(earR, stroke);
        final mic = Path()
          ..moveTo(w * 0.76, h * 0.68)
          ..quadraticBezierTo(w * 0.72, h * 0.83, w * 0.52, h * 0.83);
        canvas.drawPath(mic, goldStroke);
        canvas.drawCircle(Offset(w * 0.50, h * 0.83), 3.2, goldFill);
    }
  }

  @override
  bool shouldRepaint(covariant _FeatureArtworkPainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.primary != primary ||
      oldDelegate.darkSurface != darkSurface;
}

/// Smooth radial progress indicator with animated sweep.
class AnimatedProgressRing extends StatelessWidget {
  const AnimatedProgressRing({
    super.key,
    required this.progress,
    required this.size,
    this.strokeWidth = 7,
    this.trackColor,
    this.progressColor,
    this.child,
  });

  final double progress;
  final double size;
  final double strokeWidth;
  final Color? trackColor;
  final Color? progressColor;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final duration = AthrMotion.duration(
      context,
      AthrDurations.medium,
      userOverride: AppSettingsController.instance.reduceMotion,
    );
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: clamped),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            value: value,
            strokeWidth: strokeWidth,
            track: trackColor ?? scheme.outline.withValues(alpha: 0.25),
            active: progressColor ?? AthrPalette.gold,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.strokeWidth,
    required this.track,
    required this.active,
  });

  final double value;
  final double strokeWidth;
  final Color track;
  final Color active;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final bgPaint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final fgPaint = Paint()
      ..color = active
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);
    if (value > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * value,
        false,
        fgPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.track != track ||
      oldDelegate.active != active;
}

/// Calm loading skeleton box for Firestore lists.
class AthrSkeletonCard extends StatelessWidget {
  const AthrSkeletonCard({super.key, this.height = 84});
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? AthrPalette.elevatedDark.withValues(alpha: 0.65)
            : AthrPalette.sandCard.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(AthrRadius.lg),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.3),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 14,
            width: 160,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 10,
            width: 220,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    );
  }
}

void showAthrSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
