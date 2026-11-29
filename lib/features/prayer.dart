import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, green, gold, cream;
import 'prayer_tracking.dart';

const cities = <String, (double, double)>{
  'القاهرة': (30.0444, 31.2357), 'الجيزة': (30.0131, 31.2089),
  'الإسكندرية': (31.2001, 29.9187), 'المنصورة': (31.0409, 31.3785),
  'أسيوط': (27.1809, 31.1837), 'الأقصر': (25.6872, 32.6396),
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
  CalculationMethod method = CalculationMethod.egyptian;
  DateTime now = DateTime.now();
  Timer? timer;
  String? error;
  bool loading = false;
  @override
  void initState() {
    super.initState();
    _loadPreferences();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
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
    setState(() => method = switch (savedMethod) {
      'muslim_world_league' => CalculationMethod.muslim_world_league,
      'umm_al_qura' => CalculationMethod.umm_al_qura,
      _ => CalculationMethod.egyptian,
    });
    if (savedCity != null && cities.containsKey(savedCity)) _selectCity(savedCity);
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
    setState(() => selectedCity = city);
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
      if (mounted) { setState(() => selectedCity = null);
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
    final upcoming = entries.where((e) => e.$2.isAfter(now)).firstOrNull;
    final tomorrow = coordinates == null ? null : PrayerTimes(coordinates!,
      DateComponents.from(DateTime(now.year, now.month, now.day + 1)),
      method.getParameters());
    final nextTime = upcoming?.$2 ?? tomorrow?.fajr;
    final remaining = nextTime?.difference(now);
    final countdown = remaining == null ? '--:--' :
      '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')}';
    return Scaffold(backgroundColor: cream, appBar: AppBar(backgroundColor: emerald,
      title: const Text('مواقيت الصلاة'), actions: [
      IconButton(tooltip: 'متابعة الصلاة', icon: const Icon(Icons.fact_check_outlined),
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
          builder: (_) => const PrayerTrackingPage()))),
    ]),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(14), children: [
        Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [green, emerald]),
          border: Border.all(color: gold), borderRadius: BorderRadius.circular(24)),
          child: Column(children: [
            Text(selectedCity ?? (t == null ? 'حدد موقعك أو مدينتك' : 'موقعك الحالي'),
              style: const TextStyle(color: cream)),
            const SizedBox(height: 14),
            const Text('الصلاة القادمة', style: TextStyle(color: gold)),
            Text(upcoming?.$1 ?? (t == null ? '—' : 'الفجر'),
              style: const TextStyle(color: cream, fontSize: 24)),
            Text(countdown, style: const TextStyle(color: gold,
              fontSize: 38, fontWeight: FontWeight.bold)),
          ])),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(
            key: ValueKey(selectedCity),
            initialValue: selectedCity, isExpanded: true,
            decoration: const InputDecoration(labelText: 'اختر مدينة مصرية', filled: true),
            items: cities.keys.map((name) => DropdownMenuItem(value: name,
              child: Text(name))).toList(),
            onChanged: (value) { if (value != null) { _selectCity(value); } })),
          const SizedBox(width: 8),
          IconButton.filled(tooltip: 'موقعي الحالي', onPressed: refresh,
            icon: const Icon(Icons.my_location)),
        ]),
        DropdownButtonFormField<CalculationMethod>(initialValue: method,
          decoration: const InputDecoration(labelText: 'طريقة الحساب', filled: true),
          items: const [
            DropdownMenuItem(value: CalculationMethod.egyptian,
              child: Text('الهيئة المصرية للمساحة')),
            DropdownMenuItem(value: CalculationMethod.muslim_world_league,
              child: Text('رابطة العالم الإسلامي')),
            DropdownMenuItem(value: CalculationMethod.umm_al_qura,
              child: Text('أم القرى')),
          ], onChanged: (value) async { if (value != null) {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString('prayer_method', value.name);
            if (mounted) { setState(() => method = value); _calculate(coordinates); }
          } }),
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!,
          style: const TextStyle(color: emerald))),
        if (loading) const CircularProgressIndicator(),
        const SizedBox(height: 15),
        TextButton.icon(icon: const Icon(Icons.fact_check_outlined),
          label: const Text('متابعة الصلوات الخمس'),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const PrayerTrackingPage()))),
        const Text('صلوات اليوم', style: TextStyle(color: emerald, fontSize: 22,
          fontWeight: FontWeight.bold)),
        GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          itemCount: entries.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2,
            childAspectRatio: 2.0, mainAxisSpacing: 8, crossAxisSpacing: 8),
          itemBuilder: (context, i) => Card(color: green, child: Column(
            mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(entries[i].$1, style: const TextStyle(color: cream)),
              Text(_format(entries[i].$2), style: const TextStyle(color: gold,
                fontWeight: FontWeight.bold)),
            ]))),
        const SizedBox(height: 10),
        const Text('مواقيت فلكية تقريبية حسب توقيت الهاتف؛ راجع تقويم مسجدك المحلي.',
          textAlign: TextAlign.center, style: TextStyle(color: emerald, fontSize: 12)),
      ])));
  }
}
