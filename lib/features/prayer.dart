import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, gold, cream;
import 'prayer_tracking.dart';

const cities = <String, (double, double)>{
  'القاهرة': (30.0444, 31.2357), 'الجيزة': (30.0131, 31.2089),
  'الإسكندرية': (31.2001, 29.9187), 'المنصورة': (31.0409, 31.3785),
  'أسيوط': (27.1809, 31.1837), 'قنا': (26.1551, 32.7160), 'الأقصر': (25.6872, 32.6396),
  'أسوان': (24.0889, 32.8998),
};

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}
class _PrayerPageState extends State<PrayerPage> {
  PrayerTimes? times;
  Coordinates? coordinates;
  String? selectedCity;
  bool usingDefaultCity = false;
  CalculationMethod method = CalculationMethod.egyptian;
  DateTime now = DateTime.now();
  Timer? timer;
  String? error;
  bool loading = false;
  PrayerJournal? journal;
  @override
  void initState() {
    super.initState();
    _loadPreferences();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final current = DateTime.now();
      if (current.day != now.day || current.month != now.month || current.year != now.year) {
        _calculate(coordinates);
      }
      setState(() => now = current);
    });
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedCity = prefs.getString('prayer_city');
    final savedMethod = prefs.getString('prayer_method');
    if (!mounted) return;
    setState(() { journal = PrayerJournal(prefs); method = switch (savedMethod) {
      'muslim_world_league' => CalculationMethod.muslim_world_league,
      'umm_al_qura' => CalculationMethod.umm_al_qura,
      _ => CalculationMethod.egyptian,
    }; });
    if (savedCity != null && cities.containsKey(savedCity)) {
      _selectCity(savedCity);
    } else {
      // Show real calculated times without forcing location permission on first use.
      final cairo = cities['القاهرة']!;
      setState(() { selectedCity = 'القاهرة'; usingDefaultCity = true; });
      _calculate(Coordinates(cairo.$1, cairo.$2));
    }
  }
  void _calculate(Coordinates? point) {
    if (point == null) return;
    final result = PrayerTimes.today(point, method.getParameters());
    if (mounted) setState(() { coordinates = point; times = result; error = null; });
  }
  Future<void> _selectCity(String city) async {
    final point = cities[city]!;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_city', city);
    if (!mounted) return;
    setState(() { selectedCity = city; usingDefaultCity = false; });
    _calculate(Coordinates(point.$1, point.$2));
  }
  String _format(DateTime time) =>
    '${(time.hour % 12 == 0 ? 12 : time.hour % 12).toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} ${time.hour >= 12 ? 'م' : 'ص'}';
  Future<void> refresh() async {
    if (loading) return;
    setState(() { loading = true; error = null; });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('اسمح بالوصول للموقع من إعدادات الهاتف لحساب المواقيت');
      }
      final location = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20)));
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('prayer_city');
      if (mounted) { setState(() { selectedCity = null; usingDefaultCity = false; });
        _calculate(Coordinates(location.latitude, location.longitude)); }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    final t = times;
    final entries = t == null ? <(String, DateTime)>[] : [
      ('الفجر', t.fajr), ('الشروق', t.sunrise), ('الظهر', t.dhuhr),
      ('العصر', t.asr), ('المغرب', t.maghrib), ('العشاء', t.isha)];
    final upcoming = entries.where((e) => e.$1 != 'الشروق' && e.$2.isAfter(now)).firstOrNull;
    final tomorrow = coordinates == null ? null : PrayerTimes(coordinates!,
      DateComponents.from(DateTime(now.year, now.month, now.day + 1)),
      method.getParameters());
    final nextTime = upcoming?.$2 ?? tomorrow?.fajr;
    final remaining = nextTime?.difference(now);
    final countdown = remaining == null ? '--:--:--' :
      '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')}:${(remaining.inSeconds % 60).toString().padLeft(2, '0')}';
    final tracked = journal;
    final completed = tracked?.count(now) ?? 0;
    const icons = <String, IconData>{
      'الفجر': Icons.wb_twilight, 'الشروق': Icons.wb_sunny_outlined,
      'الظهر': Icons.wb_sunny, 'العصر': Icons.sunny_snowing,
      'المغرب': Icons.nights_stay_outlined, 'العشاء': Icons.nightlight_round,
    };
    return Scaffold(backgroundColor: cream,
      appBar: AppBar(backgroundColor: emerald,
        title: const Text('مواقيت الصلاة', style: TextStyle(
          fontFamily: 'Amiri', fontWeight: FontWeight.bold, fontSize: 26)),
        actions: [IconButton(tooltip: 'سجل الصلاة',
          icon: const Icon(Icons.fact_check_outlined),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const PrayerTrackingPage())).then((_) {
              if (mounted) setState(() {});
            }))]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(14), children: [
        Container(padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topRight,
              end: Alignment.bottomLeft, colors: [
                Color(0xFF15705B), Color(0xFF0C4D41), emerald]),
            border: Border.all(color: gold, width: 1.2),
            borderRadius: BorderRadius.circular(30),
            boxShadow: [BoxShadow(color: emerald.withValues(alpha: .2),
              blurRadius: 24, offset: const Offset(0, 12))]),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.location_on_outlined, color: gold, size: 20),
              const SizedBox(width: 5),
              Flexible(child: Text(usingDefaultCity ? 'القاهرة افتراضيًا · اختر مدينتك'
                : selectedCity ?? (t == null ? 'اختر مدينة أو حدد موقعك' : 'موقعك الحالي'),
                textAlign: TextAlign.center, maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: cream, fontSize: 15,
                  fontWeight: FontWeight.bold))),
            ]),
            const SizedBox(height: 16),
            const Text('الصلاة القادمة', style: TextStyle(color: gold)),
            const SizedBox(height: 5),
            Text(upcoming?.$1 ?? (t == null ? '—' : 'الفجر'),
              style: const TextStyle(color: cream, fontFamily: 'Amiri',
                fontSize: 30, fontWeight: FontWeight.bold)),
            if (nextTime != null) Text(_format(nextTime),
              style: const TextStyle(color: cream, fontSize: 15)),
            const SizedBox(height: 4),
            Text(countdown, textDirection: TextDirection.ltr,
              style: const TextStyle(color: gold, fontSize: 39,
                fontWeight: FontWeight.bold, letterSpacing: 1)),
            const Text('المتبقي على الصلاة', style: TextStyle(color: cream, fontSize: 12)),
          ])),
        const SizedBox(height: 10),
        Card(color: const Color(0xFFFFF9EC), child: Theme(data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(seedColor: emerald, brightness: Brightness.light),
          textTheme: Theme.of(context).textTheme.apply(bodyColor: emerald, displayColor: emerald),
          inputDecorationTheme: const InputDecorationTheme(
            labelStyle: TextStyle(color: emerald), floatingLabelStyle: TextStyle(color: emerald))),
          child: ExpansionTile(
          leading: const Icon(Icons.tune, color: emerald),
          title: const Text('المدينة وطريقة الحساب', style: TextStyle(color: emerald)),
          childrenPadding: const EdgeInsets.all(12),
          children: [
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(
                key: ValueKey(selectedCity), value: selectedCity, isExpanded: true,
                decoration: const InputDecoration(labelText: 'اختر مدينة مصرية'),
                items: cities.keys.map((name) => DropdownMenuItem(value: name,
                  child: Text(name))).toList(),
                onChanged: (value) { if (value != null) _selectCity(value); })),
              const SizedBox(width: 8),
              IconButton.filled(tooltip: 'موقعي الحالي',
                onPressed: refresh, icon: const Icon(Icons.my_location)),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<CalculationMethod>(value: method,
              decoration: const InputDecoration(labelText: 'طريقة الحساب'),
              items: const [
                DropdownMenuItem(value: CalculationMethod.egyptian,
                  child: Text('الهيئة المصرية للمساحة')),
                DropdownMenuItem(value: CalculationMethod.muslim_world_league,
                  child: Text('رابطة العالم الإسلامي')),
                DropdownMenuItem(value: CalculationMethod.umm_al_qura,
                  child: Text('أم القرى')),
              ], onChanged: (value) async {
                if (value == null) return;
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('prayer_method', value.name);
                if (mounted) { setState(() => method = value); _calculate(coordinates); }
              }),
          ]))),
        if (error != null) Padding(padding: const EdgeInsets.all(10),
          child: Text(error!, style: const TextStyle(color: emerald))),
        if (loading) const LinearProgressIndicator(),
        const SizedBox(height: 13),
        Row(children: [
          const Expanded(child: Text('صلوات اليوم', style: TextStyle(
            color: emerald, fontFamily: 'Amiri',
            fontSize: 27, fontWeight: FontWeight.bold))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(color: emerald,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: gold)),
            child: Text('$completed / 5 تمت',
              style: const TextStyle(color: gold))),
        ]),
        const SizedBox(height: 7),
        GridView.builder(shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: entries.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2, mainAxisExtent: 155,
            mainAxisSpacing: 9, crossAxisSpacing: 9),
          itemBuilder: (context, i) {
            final item = entries[i];
            final isSunrise = item.$1 == 'الشروق';
            final done = tracked?.completed(now, item.$1) ?? false;
            return Container(padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF155E4E), Color(0xFF084038)]),
                borderRadius: BorderRadius.circular(21),
                border: Border.all(color: gold.withValues(alpha: .8)),
                boxShadow: [BoxShadow(color: emerald.withValues(alpha: .12),
                  blurRadius: 10, offset: const Offset(0, 5))]),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [Icon(icons[item.$1], color: gold, size: 18),
                  const Spacer(),
                  Text(item.$1, style: const TextStyle(color: cream,
                    fontFamily: 'Amiri', fontSize: 23,
                    fontWeight: FontWeight.bold))]),
                const Spacer(),
                Text(_format(item.$2), textAlign: TextAlign.center,
                  style: const TextStyle(color: gold, fontSize: 21,
                    fontWeight: FontWeight.bold)),
                const Spacer(),
                if (isSunrise) const Text('موعد الشروق', textAlign: TextAlign.center,
                  style: TextStyle(color: cream, fontSize: 12))
                else FilledButton.tonalIcon(
                  onPressed: tracked == null ? null : () async {
                    await tracked.setCompleted(now, item.$1, !done);
                    if (mounted) setState(() {});
                  },
                  icon: Icon(done ? Icons.check_circle : Icons.circle_outlined,
                    size: 17),
                  label: Text(done ? 'تمت، الحمد لله' : 'صليت الحمد لله',
                    maxLines: 1, style: const TextStyle(fontSize: 11)),
                  style: FilledButton.styleFrom(backgroundColor: gold,
                    foregroundColor: emerald,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    visualDensity: VisualDensity.compact)),
              ]));
          }),
        const SizedBox(height: 14),
        const Text('مواقيت فلكية تقريبية حسب توقيت الهاتف؛ راجع تقويم مسجدك المحلي.',
          textAlign: TextAlign.center,
          style: TextStyle(color: emerald, fontSize: 12)),
      ])));

  }
}
