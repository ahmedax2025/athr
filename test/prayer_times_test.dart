import 'package:adhan/adhan.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Egyptian method yields ordered Cairo prayer times', () {
    final times = PrayerTimes(Coordinates(30.0444, 31.2357),
      DateComponents(2026, 11, 29), CalculationMethod.egyptian.getParameters());
    expect(times.fajr.isBefore(times.sunrise), isTrue);
    expect(times.sunrise.isBefore(times.dhuhr), isTrue);
    expect(times.dhuhr.isBefore(times.asr), isTrue);
    expect(times.asr.isBefore(times.maghrib), isTrue);
    expect(times.maghrib.isBefore(times.isha), isTrue);
  });
}
