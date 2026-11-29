import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, green, gold, cream;

const trackedPrayers = ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

String prayerDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

class PrayerJournal {
  PrayerJournal(this.prefs);
  final SharedPreferences prefs;

  String _key(DateTime day, String prayer) => 'prayer_${prayerDayKey(day)}_$prayer';

  bool completed(DateTime day, String prayer) => prefs.getBool(_key(day, prayer)) ?? false;

  Future<void> setCompleted(DateTime day, String prayer, bool value) async {
    if (!trackedPrayers.contains(prayer)) throw ArgumentError.value(prayer, 'prayer');
    await prefs.setBool(_key(day, prayer), value);
  }

  int count(DateTime day) => trackedPrayers.where((p) => completed(day, p)).length;

  List<int> lastSevenDays(DateTime today) => List.generate(7, (i) =>
      count(DateTime(today.year, today.month, today.day).subtract(Duration(days: 6 - i))));
}

class PrayerTrackingPage extends StatefulWidget {
  const PrayerTrackingPage({super.key});
  @override
  State<PrayerTrackingPage> createState() => _PrayerTrackingPageState();
}

class _PrayerTrackingPageState extends State<PrayerTrackingPage> {
  PrayerJournal? journal;
  DateTime day = DateTime.now();

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => journal = PrayerJournal(prefs));
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = journal;
    return Scaffold(appBar: AppBar(title: const Text('متابعة الصلاة')),
      body: data == null ? const Center(child: CircularProgressIndicator()) :
      SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
        const Text('متابعة اختيارية لنفسك، يمكنك تعديل أي تسجيل.',
          style: TextStyle(color: cream)),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          IconButton(tooltip: 'اليوم السابق', onPressed: () => setState(() =>
            day = DateTime(day.year, day.month, day.day - 1)),
            icon: const Icon(Icons.chevron_right, color: gold)),
          Text(prayerDayKey(day), style: const TextStyle(color: gold, fontSize: 20)),
          IconButton(tooltip: 'اليوم التالي', onPressed: () => setState(() =>
            day = DateTime(day.year, day.month, day.day + 1)),
            icon: const Icon(Icons.chevron_left, color: gold)),
        ]),
        ...trackedPrayers.map((prayer) => Card(color: green, child: CheckboxListTile(
          activeColor: gold, checkColor: emerald,
          title: Text(prayer, style: const TextStyle(color: cream, fontSize: 20)),
          subtitle: Text(data.completed(day, prayer) ? 'صليت الحمد لله' : 'لم تُسجّل بعد',
            style: const TextStyle(color: cream)),
          value: data.completed(day, prayer),
          onChanged: (value) async {
            await data.setCompleted(day, prayer, value ?? false);
            if (mounted) setState(() {});
          }))),
        const SizedBox(height: 16),
        Text('هذا اليوم: ${data.count(day)} من 5', style: const TextStyle(color: gold, fontSize: 20)),
        const SizedBox(height: 16),
        const Text('الأيام السبعة الأخيرة', style: TextStyle(color: cream, fontSize: 19)),
        ...List.generate(7, (i) {
          final date = DateTime.now().subtract(Duration(days: 6 - i));
          return ListTile(dense: true,
            title: Text(prayerDayKey(date), style: const TextStyle(color: cream)),
            trailing: Text('${data.count(date)}/5', style: const TextStyle(color: gold)));
        }),
      ])));
  }
}
