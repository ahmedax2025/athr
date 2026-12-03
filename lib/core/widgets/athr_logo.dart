import 'package:flutter/material.dart';
import '../theme/athr_theme.dart';
import 'athr_components.dart';

/// Custom calligraphic wordmark for «أثر لا ينقطع» combining an open-Mushaf
/// Mihrab emblem, refined metallic champagne-gold gradient lettering, and a
/// subtle hand-crafted baseline kashida flourish.
class AthrWordmark extends StatelessWidget {
  const AthrWordmark({
    super.key,
    this.compact = false,
    this.onLightBackground = false,
    this.showCrest = true,
  });

  final bool compact;
  final bool onLightBackground;
  final bool showCrest;

  @override
  Widget build(BuildContext context) {
    final fontSize = compact ? 25.0 : 32.0;
    final crestSize = compact ? 28.0 : 40.0;
    final primaryColors = onLightBackground
        ? const [
            AthrPalette.petroleumDeep,
            AthrPalette.petroleum,
            AthrPalette.goldDark,
          ]
        : const [
            Color(0xFFF6E3BE),
            AthrPalette.goldLight,
            AthrPalette.gold,
          ];
    final ornamentColor =
        onLightBackground ? AthrPalette.goldDark : AthrPalette.goldLight;

    return Semantics(
      label: 'أثر لا ينقطع',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showCrest) ...[
            HeaderCrestEmblem(
              size: crestSize,
              color: ornamentColor,
            ),
            SizedBox(height: compact ? 1 : 3),
          ],
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: primaryColors,
            ).createShader(bounds),
            child: Text(
              'أثر لا ينقطع',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                height: 1.02,
                letterSpacing: -0.3,
                color: Colors.white,
                shadows: onLightBackground
                    ? null
                    : [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
              ),
            ),
          ),
          const SizedBox(height: 1),
          CustomPaint(
            size: Size(compact ? 116 : 156, compact ? 6 : 8),
            painter: _CalligraphicFlourishPainter(color: ornamentColor),
          ),
        ],
      ),
    );
  }
}

class _CalligraphicFlourishPainter extends CustomPainter {
  const _CalligraphicFlourishPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0.05),
          color.withValues(alpha: 0.85),
          color.withValues(alpha: 0.05),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(w * 0.04, h * 0.55)
      ..quadraticBezierTo(w * 0.50, h * 0.05, w * 0.96, h * 0.55);
    canvas.drawPath(path, stroke);

    // Center diamond jewel ornament inspired by traditional calligraphy
    final cx = w * 0.50;
    final cy = h * 0.34;
    final r = h * 0.32;
    final jewel = Path()
      ..moveTo(cx, cy - r)
      ..lineTo(cx + r, cy)
      ..lineTo(cx, cy + r)
      ..lineTo(cx - r, cy)
      ..close();
    canvas.drawPath(
      jewel,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(covariant _CalligraphicFlourishPainter oldDelegate) =>
      oldDelegate.color != color;
}
