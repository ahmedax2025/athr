import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:athr_la_yanqati/features/prayer_tracking.dart';

void main() {
  test('five prayers are saved once per day and can be corrected', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final journal = PrayerJournal(prefs);
    final date = DateTime(2026, 11, 29);
    for (final prayer in trackedPrayers) {
      await journal.setCompleted(date, prayer, true);
      await journal.setCompleted(date, prayer, true);
    }
    expect(journal.count(date), 5);
    expect(journal.count(date.add(const Duration(days: 1))), 0);
    await journal.setCompleted(date, 'الفجر', false);
    expect(journal.count(date), 4);
    expect(PrayerJournal(await SharedPreferences.getInstance()).count(date), 4);
  });
}
