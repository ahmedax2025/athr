import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import '../main.dart' show green, gold, cream;
import 'prayer_tracking.dart';

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});
  @override
  State<PrayerPage> createState() => _PrayerPageState();
}
class _PrayerPageState extends State<PrayerPage> {
  PrayerTimes? times;
  String? error;
  bool loading = false;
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
      final params = CalculationMethod.muslim_world_league.getParameters();
      final result = PrayerTimes.today(Coordinates(location.latitude, location.longitude), params);
      if (mounted) setState(() => times = result);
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
    return Scaffold(appBar: AppBar(title: const Text('مواقيت الصلاة'), actions: [
      IconButton(tooltip: 'متابعة الصلاة', icon: const Icon(Icons.fact_check_outlined),
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
          builder: (_) => const PrayerTrackingPage()))),
    ]),
      body: Padding(padding: const EdgeInsets.all(18), child: Column(children: [
        const Icon(Icons.mosque, color: gold, size: 55),
        const SizedBox(height: 8),
        const Text('مواقيت اليوم حسب موقعك', style: TextStyle(color: cream, fontSize: 23)),
        const SizedBox(height: 8),
        const Text('مواقيت فلكية تقريبية؛ راجع تقويم مسجدك المحلي.',
          style: TextStyle(color: gold)),
        if (error != null) Padding(padding: const EdgeInsets.all(12), child: Text(error!,
          style: const TextStyle(color: cream))),
        if (loading) const CircularProgressIndicator(),
        const SizedBox(height: 15),
        FilledButton(onPressed: refresh, child: Text(t == null ? 'حدد موقعي' : 'تحديث المواقيت')),
        TextButton.icon(icon: const Icon(Icons.fact_check_outlined),
          label: const Text('متابعة الصلوات الخمس'),
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
            builder: (_) => const PrayerTrackingPage()))),
        const SizedBox(height: 15),
        Expanded(child: ListView(children: entries.map((e) => Card(color: green,
          child: ListTile(title: Text(e.$1, style: const TextStyle(color: cream)),
            trailing: Text(DateFormat('hh:mm a').format(e.$2),
              style: const TextStyle(color: gold, fontSize: 19))))).toList())),
      ])));
  }
}
