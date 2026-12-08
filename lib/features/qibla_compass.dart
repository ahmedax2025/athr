import 'dart:async';
import 'dart:math' as math;
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/services/platform_bridge.dart';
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

  /// Shortest signed angular difference from [heading] to [target] in [-180, 180].
  static double shortestDelta(double heading, double target) {
    var diff = (target - heading) % 360.0;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    return diff;
  }

  static double _rad(double deg) => deg * math.pi / 180.0;
}

class QiblaCompassPage extends StatefulWidget {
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
  State<QiblaCompassPage> createState() => _QiblaCompassPageState();
}

class _QiblaCompassPageState extends State<QiblaCompassPage> {
  StreamSubscription<double>? _sub;
  double? _heading;
  bool _wasAligned = false;

  @override
  void initState() {
    super.initState();
    _sub = PlatformBridge.compassHeadingStream().listen(
      (deg) {
        if (!mounted) return;
        final smoothed = _heading == null
            ? deg
            : (_heading! + QiblaMath.shortestDelta(_heading!, deg) * 0.25 + 360) %
                360;
        final bearing = QiblaMath.bearingDegrees(
          widget.latitude,
          widget.longitude,
        );
        final aligned = QiblaMath.shortestDelta(smoothed, bearing).abs() <= 3.5;
        if (aligned && !_wasAligned) {
          HapticFeedback.mediumImpact();
        }
        _wasAligned = aligned;
        setState(() => _heading = smoothed);
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bearing = QiblaMath.bearingDegrees(widget.latitude, widget.longitude);
    final distance = QiblaMath.distanceKm(widget.latitude, widget.longitude);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSensor = _heading != null;
    final relativeAngle =
        hasSensor ? QiblaMath.shortestDelta(_heading!, bearing) : bearing;
    final aligned = hasSensor && relativeAngle.abs() <= 3.5;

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
                          widget.locationLabel,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: aligned
                          ? AthrPalette.success.withValues(alpha: 0.18)
                          : (isDark
                              ? AthrPalette.elevatedDark
                              : AthrPalette.sandCard),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: aligned
                            ? AthrPalette.success
                            : AthrPalette.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      aligned
                          ? 'أنت متجه نحو الكعبة المشرفة الآن ✓'
                          : hasSensor
                              ? (relativeAngle > 0
                                  ? 'أدِر الهاتف قليلًا لليمين (${relativeAngle.abs().round()}°)'
                                  : 'أدِر الهاتف قليلًا لليسار (${relativeAngle.abs().round()}°)')
                              : 'وضع البوصلة الفلكية · حرّك الهاتف على شكل ∞ للمعايرة',
                      style: TextStyle(
                        color: aligned
                            ? AthrPalette.success
                            : (isDark
                                ? AthrPalette.goldLight
                                : AthrPalette.petroleum),
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: 264,
                    height: 264,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.rotate(
                          angle: hasSensor
                              ? (-_heading! * math.pi / 180.0)
                              : 0.0,
                          child: CustomPaint(
                            size: const Size(264, 264),
                            painter: _QiblaDialPainter(
                              bearingDegrees: bearing,
                              isDark: isDark,
                              aligned: aligned,
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            color: aligned
                                ? AthrPalette.success
                                : AthrPalette.petroleumDeep,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: aligned
                                  ? AthrPalette.goldLight
                                  : AthrPalette.gold,
                              width: aligned ? 2.4 : 1.5,
                            ),
                            boxShadow: aligned
                                ? [
                                    BoxShadow(
                                      color: AthrPalette.gold
                                          .withValues(alpha: 0.45),
                                      blurRadius: 18,
                                    ),
                                  ]
                                : null,
                          ),
                          child: const Icon(
                            Icons.mosque_outlined,
                            color: AthrPalette.goldLight,
                            size: 28,
                          ),
                        ),
                      ],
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
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AthrPalette.elevatedDark
                          : AthrPalette.sandCard,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      hasSensor
                          ? 'البوصلة الحية مفعّلة بحساس الهاتف — أبقِ الهاتف أفقيًا بعيدًا عن المغناطيس.'
                          : 'وجّه أعلى الهاتف نحو الشمال الجغرافي، وسيشير السهم الذهبي مباشرةً إلى اتجاه الكعبة المشرفة.',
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
    required this.aligned,
  });

  final double bearingDegrees;
  final bool isDark;
  final bool aligned;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    final outerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = aligned ? 2.8 : 2.0
      ..color = aligned
          ? AthrPalette.success
          : AthrPalette.gold.withValues(alpha: 0.72);
    canvas.drawCircle(center, radius, outerRing);

    final innerRing = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = AthrPalette.gold.withValues(alpha: 0.25);
    canvas.drawCircle(center, radius - 16, innerRing);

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
          ..color = deg == 0
              ? AthrPalette.danger
              : major
                  ? AthrPalette.gold
                  : (isDark
                      ? AthrPalette.inkMutedDark.withValues(alpha: 0.4)
                      : AthrPalette.inkMutedLight.withValues(alpha: 0.4)),
      );
    }

    final qiblaRad = (bearingDegrees - 90) * math.pi / 180.0;
    final tip = Offset(
      center.dx + (radius - 20) * math.cos(qiblaRad),
      center.dy + (radius - 20) * math.sin(qiblaRad),
    );
    final arrowPaint = Paint()
      ..color = aligned ? AthrPalette.success : AthrPalette.gold
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, tip, arrowPaint);
    canvas.drawCircle(
      tip,
      6.5,
      Paint()..color = aligned ? AthrPalette.success : AthrPalette.gold,
    );
  }

  @override
  bool shouldRepaint(covariant _QiblaDialPainter old) =>
      old.bearingDegrees != bearingDegrees ||
      old.isDark != isDark ||
      old.aligned != aligned;
}
