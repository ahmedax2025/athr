import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

/// Computes exact Qibla bearing (degrees clockwise from True North)
/// and great-circle distance to the Holy Kaaba in kilometers.
class QiblaMath {
  const QiblaMath._();

  static const double kaabaLat = 21.422487;
  static const double kaabaLng = 39.826206;

  static double bearingDegrees(double lat, double lng) =>
      Qibla(Coordinates(lat, lng)).direction;

  static double distanceKm(double lat, double lng) {
    const r = 6371.0;
    final dLat = _rad(kaabaLat - lat);
    final dLng = _rad(kaabaLng - lng);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(kaabaLat)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _rad(double deg) => deg * math.pi / 180.0;
}

class QiblaCompassPage extends StatelessWidget {
  const QiblaCompassPage({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.locationLabel,
  });

  final double latitude;
  final double longitude;
  final String locationLabel;

  @override
  Widget build(BuildContext context) {
    final bearing = QiblaMath.bearingDegrees(latitude, longitude);
    final distance = QiblaMath.distanceKm(latitude, longitude);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('اتجاه القبلة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            SatinCard(
              padding: const EdgeInsets.all(22),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AthrPalette.gold,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          locationLabel,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: 260,
                    height: 260,
                    child: CustomPaint(
                      painter: _QiblaDialPainter(
                        bearingDegrees: bearing,
                        isDark: isDark,
                      ),
                      child: Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: AthrPalette.petroleumDeep,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AthrPalette.gold,
                              width: 1.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.mosque_outlined,
                            color: AthrPalette.goldLight,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    '${bearing.toStringAsFixed(1)}° من الشمال الحقيقي',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontFamily: 'Amiri',
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'المسافة إلى الكعبة المشرفة: ${distance.round()} كم',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: isDark
                              ? AthrPalette.inkMutedDark
                              : AthrPalette.inkMutedLight,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AthrPalette.elevatedDark
                          : AthrPalette.sandCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'وجّه أعلى الهاتف نحو الشمال الجغرافي، وسيشير السهم الذهبي مباشرةً إلى اتجاه الكعبة المشرفة.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QiblaDialPainter extends CustomPainter {
  const _QiblaDialPainter({
    required this.bearingDegrees,
    required this.isDark,
  });

  final double bearingDegrees;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    final outerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AthrPalette.gold.withValues(alpha: 0.65);
    canvas.drawCircle(center, radius, outerRing);

    final innerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AthrPalette.gold.withValues(alpha: 0.25);
    canvas.drawCircle(center, radius - 16, innerRing);

    // Tick marks every 15 degrees
    for (var deg = 0; deg < 360; deg += 15) {
      final rad = (deg - 90) * math.pi / 180.0;
      final major = deg % 90 == 0;
      final p1 = Offset(
        center.dx + (radius - (major ? 14 : 7)) * math.cos(rad),
        center.dy + (radius - (major ? 14 : 7)) * math.sin(rad),
      );
      final p2 = Offset(
        center.dx + radius * math.cos(rad),
        center.dy + radius * math.sin(rad),
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..strokeWidth = major ? 2.2 : 1.0
          ..color = major
              ? AthrPalette.gold
              : (isDark
                  ? AthrPalette.inkMutedDark.withValues(alpha: 0.4)
                  : AthrPalette.inkMutedLight.withValues(alpha: 0.4)),
      );
    }

    // Qibla direction arrow
    final qiblaRad = (bearingDegrees - 90) * math.pi / 180.0;
    final tip = Offset(
      center.dx + (radius - 20) * math.cos(qiblaRad),
      center.dy + (radius - 20) * math.sin(qiblaRad),
    );
    final arrowPaint = Paint()
      ..color = AthrPalette.gold
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, arrowPaint);

    // Arrowhead dot at Kaaba bearing
    canvas.drawCircle(tip, 6, Paint()..color = AthrPalette.gold);
  }

  @override
  bool shouldRepaint(covariant _QiblaDialPainter old) =>
      old.bearingDegrees != bearingDegrees || old.isDark != isDark;
}
