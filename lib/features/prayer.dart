import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/widgets/athr_components.dart';
import 'notifications.dart';
import 'prayer_tracking.dart';

const cities = <String, (double, double)>{
  // مصر
  'القاهرة': (30.0444, 31.2357),
  'الجيزة': (30.0131, 31.2089),
  'الإسكندرية': (31.2001, 29.9187),
  'المنصورة': (31.0409, 31.3785),
  'طنطا': (30.7865, 31.0004),
  'الزقازيق': (30.5877, 31.5020),
  'السويس': (29.9668, 32.5498),
  'الإسماعيلية': (30.5965, 32.2715),
  'بورسعيد': (31.2653, 32.3019),
  'أسيوط': (27.1809, 31.1837),
  'قنا': (26.1551, 32.7160),
  'الأقصر': (25.6872, 32.6396),
  'أسوان': (24.0889, 32.8998),
  'الغردقة': (27.2579, 33.8116),
  'شرم الشيخ': (27.9158, 34.3300),
  // السعودية والخليج والشام والمغرب العربي والعالم
  'مكة المكرمة': (21.3891, 39.8579),
  'المدينة المنورة': (24.5247, 39.5692),
  'الرياض': (24.7136, 46.6753),
  'جدة': (21.4858, 39.1925),
  'دبي': (25.2048, 55.2708),
  'أبو ظبي': (24.4539, 54.3773),
  'الدوحة': (25.2854, 51.5310),
  'الكويت': (29.3759, 47.9774),
  'عمّان': (31.9454, 35.9284),
  'القدس': (31.7683, 35.2137),
  'بيروت': (33.8938, 35.5018),
  'بغداد': (33.3152, 44.3661),
  'الرباط': (34.0209, -6.8416),
  'الدار البيضاء': (33.5731, -7.5898),
  'تونس': (36.8065, 10.1815),
  'الجزائر': (36.7538, 3.0588),
  'إسطنبول': (41.0082, 28.9784),
  'لندن': (51.5072, -0.1276),
  'نيويورك': (40.7128, -74.0060),
};

class PrayerScheduleSnapshot {
  const PrayerScheduleSnapshot({
    required this.entries,
    required this.nextPrayerName,
    required this.nextPrayerTime,
    required this.remaining,
    required this.locationLabel,
    required this.usingDefaultCity,
  });

  final List<(String name, DateTime time)> entries;
  final String nextPrayerName;
  final DateTime nextPrayerTime;
  final Duration remaining;
  final String locationLabel;
  final bool usingDefaultCity;
}

class PrayerCalculator {
  const PrayerCalculator._();

  static CalculationMethod methodFromKey(String? key) => switch (key) {
        'muslim_world_league' => CalculationMethod.muslim_world_league,
        'umm_al_qura' => CalculationMethod.umm_al_qura,
        'karachi' => CalculationMethod.karachi,
        'north_america' => CalculationMethod.north_america,
        'dubai' => CalculationMethod.dubai,
        'qatar' => CalculationMethod.qatar,
        'kuwait' => CalculationMethod.kuwait,
        _ => CalculationMethod.egyptian,
      };

  static String methodLabel(CalculationMethod method) => switch (method) {
        CalculationMethod.egyptian => 'الهيئة المصرية للمساحة',
        CalculationMethod.muslim_world_league => 'رابطة العالم الإسلامي',
        CalculationMethod.umm_al_qura => 'أم القرى',
        CalculationMethod.karachi => 'جامعة كراتشي',
        CalculationMethod.north_america => 'أمريكا الشمالية (ISNA)',
        CalculationMethod.dubai => 'دبي',
        CalculationMethod.qatar => 'قطر',
        CalculationMethod.kuwait => 'الكويت',
        _ => 'الهيئة المصرية للمساحة',
      };

  static CalculationParameters buildParams(
    CalculationMethod method,
    AppSettingsController settings,
  ) {
    final params = method.getParameters();
    params.madhab =
        settings.asrMadhab == 'hanafi' ? Madhab.hanafi : Madhab.shafi;
    params.adjustments.fajr = settings.prayerOffset('الفجر');
    params.adjustments.dhuhr = settings.prayerOffset('الظهر');
    params.adjustments.asr = settings.prayerOffset('العصر');
    params.adjustments.maghrib = settings.prayerOffset('المغرب');
    params.adjustments.isha = settings.prayerOffset('العشاء');
    return params;
  }

  static Future<PrayerScheduleSnapshot> loadCurrentSnapshot({
    DateTime? nowOverride,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final settings = AppSettingsController.instance;
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);

    final savedCity = prefs.getString('prayer_city');
    final savedLat = prefs.getDouble('prayer_lat');
    final savedLng = prefs.getDouble('prayer_lng');
    final method = methodFromKey(prefs.getString('prayer_method'));
    final params = buildParams(method, settings);

    Coordinates coords;
    String label;
    bool usingDefault = false;

    if (savedCity != null && cities.containsKey(savedCity)) {
      final p = cities[savedCity]!;
      coords = Coordinates(p.$1, p.$2);
      label = savedCity;
    } else if (savedLat != null && savedLng != null) {
      coords = Coordinates(savedLat, savedLng);
      label = 'موقعك الحالي';
    } else {
      final cairo = cities['القاهرة']!;
      coords = Coordinates(cairo.$1, cairo.$2);
      label = 'القاهرة افتراضيًا · اختر مدينتك';
      usingDefault = true;
    }

    final now = nowOverride ?? DateTime.now();
    final todayTimes = PrayerTimes(coords, DateComponents.from(now), params);
    final entries = <(String, DateTime)>[
      ('الفجر', todayTimes.fajr),
      ('الشروق', todayTimes.sunrise),
      ('الظهر', todayTimes.dhuhr),
      ('العصر', todayTimes.asr),
      ('المغرب', todayTimes.maghrib),
      ('العشاء', todayTimes.isha),
    ];

    final upcoming =
        entries.where((e) => e.$1 != 'الشروق' && e.$2.isAfter(now)).firstOrNull;
    final tomorrow = PrayerTimes(
      coords,
      DateComponents.from(now.add(const Duration(days: 1))),
      params,
    );
    final nextName = upcoming?.$1 ?? 'الفجر';
    final nextTime = upcoming?.$2 ?? tomorrow.fajr;

    return PrayerScheduleSnapshot(
      entries: entries,
      nextPrayerName: nextName,
      nextPrayerTime: nextTime,
      remaining: nextTime.difference(now),
      locationLabel: label,
      usingDefaultCity: usingDefault,
    );
  }
}

class PrayerPage extends StatefulWidget {
  const PrayerPage({super.key});

  @override
  State<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends State<PrayerPage> {
  final settings = AppSettingsController.instance;
  PrayerTimes? _times;
  Coordinates? _coordinates;
  String? _selectedCity;
  bool _usingDefaultCity = false;
  CalculationMethod _method = CalculationMethod.egyptian;
  DateTime _now = DateTime.now();
  Timer? _timer;
  String? _error;
  bool _loading = false;
  PrayerJournal? _journal;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final current = DateTime.now();
      if (current.day != _now.day ||
          current.month != _now.month ||
          current.year != _now.year) {
        _calculate(_coordinates);
      }
      setState(() => _now = current);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    final savedCity = prefs.getString('prayer_city');
    final savedLat = prefs.getDouble('prayer_lat');
    final savedLng = prefs.getDouble('prayer_lng');
    final savedMethod = prefs.getString('prayer_method');
    if (!mounted) return;

    setState(() {
      _journal = PrayerJournal(prefs);
      _method = PrayerCalculator.methodFromKey(savedMethod);
    });

    if (savedCity != null && cities.containsKey(savedCity)) {
      await _selectCity(savedCity, persist: false);
    } else if (savedLat != null && savedLng != null) {
      _calculate(Coordinates(savedLat, savedLng));
    } else {
      final cairo = cities['القاهرة']!;
      setState(() {
        _selectedCity = 'القاهرة';
        _usingDefaultCity = true;
      });
      _calculate(Coordinates(cairo.$1, cairo.$2));
    }
  }

  void _calculate(Coordinates? point) {
    if (point == null) return;
    final params = PrayerCalculator.buildParams(_method, settings);
    final result = PrayerTimes.today(point, params);
    if (mounted) {
      setState(() {
        _coordinates = point;
        _times = result;
        _error = null;
      });
    }
    NotificationScheduler.rescheduleFromCurrentSettings();
  }

  Future<void> _selectCity(String city, {bool persist = true}) async {
    final point = cities[city]!;
    if (persist) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_city', city);
      await prefs.remove('prayer_lat');
      await prefs.remove('prayer_lng');
    }
    if (!mounted) return;
    setState(() {
      _selectedCity = city;
      _usingDefaultCity = false;
    });
    _calculate(Coordinates(point.$1, point.$2));
  }

  Future<void> _detectGps() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('اسمح بالوصول للموقع من إعدادات الهاتف لحساب المواقيت');
      }
      final location = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('prayer_city');
      await prefs.setDouble('prayer_lat', location.latitude);
      await prefs.setDouble('prayer_lng', location.longitude);
      if (mounted) {
        setState(() {
          _selectedCity = null;
          _usingDefaultCity = false;
        });
        _calculate(Coordinates(location.latitude, location.longitude));
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _format(DateTime time) =>
      '${(time.hour % 12 == 0 ? 12 : time.hour % 12).toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} ${time.hour >= 12 ? 'م' : 'ص'}';

  @override
  Widget build(BuildContext context) {
    final t = _times;
    final entries = t == null
        ? <(String, DateTime)>[]
        : [
            ('الفجر', t.fajr),
            ('الشروق', t.sunrise),
            ('الظهر', t.dhuhr),
            ('العصر', t.asr),
            ('المغرب', t.maghrib),
            ('العشاء', t.isha),
          ];
    final upcoming =
        entries.where((e) => e.$1 != 'الشروق' && e.$2.isAfter(_now)).firstOrNull;
    final tomorrow = _coordinates == null
        ? null
        : PrayerTimes(
            _coordinates!,
            DateComponents.from(_now.add(const Duration(days: 1))),
            PrayerCalculator.buildParams(_method, settings),
          );
    final nextName = upcoming?.$1 ?? (t == null ? '—' : 'الفجر');
    final nextTime = upcoming?.$2 ?? tomorrow?.fajr;
    final remaining = nextTime?.difference(_now);
    final countdown = remaining == null
        ? '--:--:--'
        : '${remaining.inHours.toString().padLeft(2, '0')}:${(remaining.inMinutes % 60).toString().padLeft(2, '0')}:${(remaining.inSeconds % 60).toString().padLeft(2, '0')}';

    const icons = <String, IconData>{
      'الفجر': Icons.wb_twilight_rounded,
      'الشروق': Icons.wb_sunny_outlined,
      'الظهر': Icons.wb_sunny_rounded,
      'العصر': Icons.sunny_snowing,
      'المغرب': Icons.nights_stay_outlined,
      'العشاء': Icons.nightlight_round,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'الأذان والتنبيهات',
            icon: const Icon(Icons.notifications_active_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const NotificationsHubPage(initialTab: 1),
              ),
            ),
          ),
          IconButton(
            tooltip: 'متابعة الصلاة',
            icon: const Icon(Icons.fact_check_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PrayerTrackingPage(),
              ),
            ).then((_) {
              if (mounted) setState(() {});
            }),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Hero Next Prayer Card with Mosque Silhouette
            ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [
                      AthrPalette.petroleumMid,
                      AthrPalette.petroleum,
                      AthrPalette.petroleumDeep,
                    ],
                  ),
                  border: Border.all(
                    color: AthrPalette.gold.withValues(alpha: 0.72),
                    width: 1.2,
                  ),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 110,
                      child: CustomPaint(
                        painter: MosqueSilhouettePainter(
                          color: Colors.black.withValues(alpha: 0.22),
                          accentColor:
                              AthrPalette.goldLight.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                color: AthrPalette.goldLight,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  _usingDefaultCity
                                      ? 'القاهرة افتراضيًا · اختر مدينتك'
                                      : _selectedCity ?? 'موقعك الحالي',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AthrPalette.inkDark,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${HijriDate.formatHijri(_now, adjustment: settings.hijriAdjustment)} · ${HijriDate.formatGregorian(_now)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AthrPalette.inkDark.withValues(alpha: 0.8),
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'الصلاة القادمة',
                            style: TextStyle(
                              color: AthrPalette.goldLight,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            nextName,
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontFamily: 'Amiri',
                              fontSize: 34,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (nextTime != null)
                            Text(
                              _format(nextTime),
                              style: const TextStyle(
                                color: AthrPalette.goldLight,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            countdown,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(
                              color: AthrPalette.goldLight,
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              fontFeatures: [FontFeature.tabularFigures()],
                              letterSpacing: 1.2,
                            ),
                          ),
                          const Text(
                            'المتبقي على الأذان',
                            style: TextStyle(
                              color: AthrPalette.inkDark,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Settings Accordion (City, GPS, Method, Madhab, Minute offsets)
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('المدينة وطريقة الحساب والتعديل'),
                childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(_selectedCity),
                          value: _selectedCity,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'اختر المدينة يدويًا',
                          ),
                          items: cities.keys
                              .map(
                                (name) => DropdownMenuItem(
                                  value: name,
                                  child: Text(name),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) _selectCity(v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'تحديد موقعي الحالي',
                        onPressed: _detectGps,
                        icon: const Icon(Icons.my_location_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<CalculationMethod>(
                    value: _method,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'طريقة الحساب'),
                    items: const [
                      CalculationMethod.egyptian,
                      CalculationMethod.muslim_world_league,
                      CalculationMethod.umm_al_qura,
                      CalculationMethod.karachi,
                      CalculationMethod.north_america,
                      CalculationMethod.dubai,
                      CalculationMethod.qatar,
                      CalculationMethod.kuwait,
                    ]
                        .map(
                          (m) => DropdownMenuItem(
                            value: m,
                            child: Text(PrayerCalculator.methodLabel(m)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) async {
                      if (v == null) return;
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('prayer_method', v.name);
                      if (mounted) {
                        setState(() => _method = v);
                        _calculate(_coordinates);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'shafi', label: Text('العصر: الجمهور')),
                      ButtonSegment(value: 'hanafi', label: Text('العصر: الحنفي')),
                    ],
                    selected: {settings.asrMadhab},
                    onSelectionChanged: (s) async {
                      await settings.setAsrMadhab(s.first);
                      _calculate(_coordinates);
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _showOffsetsDialog(context),
                    icon: const Icon(Icons.more_time_rounded, size: 18),
                    label: const Text('تعديل المواقيت بالدقائق'),
                  ),
                ],
              ),
            ),

            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  _error!,
                  style: const TextStyle(color: AthrPalette.danger),
                ),
              ),
            if (_loading) const LinearProgressIndicator(),

            const SizedBox(height: 10),

            // Today's Prayer List
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'مواقيت اليوم',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showUpcomingDaysSheet(context),
                  icon: const Icon(Icons.calendar_view_week_outlined, size: 18),
                  label: const Text('الأيام القادمة'),
                ),
              ],
            ),

            for (final item in entries) ...[
              Builder(
                builder: (context) {
                  final isNext = item.$1 == upcoming?.$1;
                  final isSunrise = item.$1 == 'الشروق';
                  final done =
                      !isSunrise && (_journal?.completed(_now, item.$1) ?? false);
                  return SatinCard(
                    darkAccent: isNext,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          icons[item.$1],
                          color: isNext
                              ? AthrPalette.goldLight
                              : AthrPalette.petroleum,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.$1,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                  color: isNext ? AthrPalette.inkDark : null,
                                ),
                              ),
                              if (isNext)
                                const Text(
                                  'الصلاة القادمة',
                                  style: TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          _format(item.$2),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: isNext ? AthrPalette.goldLight : null,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (!isSunrise) ...[
                          const SizedBox(width: 10),
                          IconButton(
                            tooltip: done ? 'تمت الصلاة' : 'تسجيل صليت',
                            onPressed: _journal == null
                                ? null
                                : () async {
                                    await _journal!
                                        .setCompleted(_now, item.$1, !done);
                                    if (mounted) setState(() {});
                                  },
                            icon: Icon(
                              done
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              color: done
                                  ? (isNext
                                      ? AthrPalette.goldLight
                                      : AthrPalette.success)
                                  : (isNext
                                      ? AthrPalette.inkDark.withValues(alpha: 0.7)
                                      : AthrPalette.inkMutedLight),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
            ],

            const SizedBox(height: 10),
            Text(
              'مواقيت فلكية حسب موقعك وتوقيت الهاتف وتعمل دون إنترنت بعد التحديد.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showOffsetsDialog(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => AnimatedBuilder(
        animation: settings,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'تعديل المواقيت بالدقائق (-15 إلى +15)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                for (final p in trackedPrayers)
                  Row(
                    children: [
                      SizedBox(width: 64, child: Text(p)),
                      Expanded(
                        child: Slider(
                          value: settings.prayerOffset(p).toDouble(),
                          min: -15,
                          max: 15,
                          divisions: 30,
                          label: '${settings.prayerOffset(p)} د',
                          onChanged: (v) {
                            settings.setPrayerOffset(p, v.round());
                            _calculate(_coordinates);
                          },
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${settings.prayerOffset(p) >= 0 ? '+' : ''}${settings.prayerOffset(p)}',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showUpcomingDaysSheet(BuildContext context) async {
    final coords = _coordinates;
    if (coords == null) return;
    final params = PrayerCalculator.buildParams(_method, settings);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.65,
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: 7,
            itemBuilder: (ctx, idx) {
              final date = _now.add(Duration(days: idx));
              final t = PrayerTimes(coords, DateComponents.from(date), params);
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${HijriDate.formatHijri(date, adjustment: settings.hijriAdjustment)} (${HijriDate.formatGregorian(date)})',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text('الفجر: ${_format(t.fajr)}'),
                          Text('الظهر: ${_format(t.dhuhr)}'),
                          Text('العصر: ${_format(t.asr)}'),
                          Text('المغرب: ${_format(t.maghrib)}'),
                          Text('العشاء: ${_format(t.isha)}'),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
