import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/utils/hijri_date.dart';
import '../core/utils/hijri_occasions.dart';
import '../core/widgets/athr_components.dart';
import 'islamic_tools.dart';
import 'notifications.dart';
import 'prayer_tracking.dart';
import 'qibla_compass.dart';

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
    final savedGpsLabel = prefs.getString('prayer_city_label');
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
      label = (savedGpsLabel != null && savedGpsLabel.trim().isNotEmpty)
          ? savedGpsLabel.trim()
          : '${savedLat.toStringAsFixed(2)}°، ${savedLng.toStringAsFixed(2)}°';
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

class _PrayerPageState extends State<PrayerPage> with WidgetsBindingObserver {
  final settings = AppSettingsController.instance;
  PrayerTimes? _times;
  Coordinates? _coordinates;
  String? _selectedCity;
  String? _gpsLabel;
  bool _usingDefaultCity = false;
  CalculationMethod _method = CalculationMethod.egyptian;
  DateTime _now = DateTime.now();
  Timer? _timer;
  PrayerJournal? _journal;
  bool _locatingGps = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reloadJournalOnly();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _reloadJournalOnly() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    if (!mounted) return;
    setState(() => _journal = PrayerJournal(prefs));
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    final savedCity = prefs.getString('prayer_city');
    final savedLat = prefs.getDouble('prayer_lat');
    final savedLng = prefs.getDouble('prayer_lng');
    final savedGpsLabel = prefs.getString('prayer_city_label');
    final savedMethod = prefs.getString('prayer_method');
    if (!mounted) return;

    setState(() {
      _journal = PrayerJournal(prefs);
      _method = PrayerCalculator.methodFromKey(savedMethod);
      _gpsLabel = savedGpsLabel;
    });

    if (savedCity != null && cities.containsKey(savedCity)) {
      final point = cities[savedCity]!;
      setState(() {
        _selectedCity = savedCity;
        _usingDefaultCity = false;
      });
      _calculate(Coordinates(point.$1, point.$2));
    } else if (savedLat != null && savedLng != null) {
      setState(() {
        _selectedCity = null;
        _usingDefaultCity = false;
      });
      _calculate(Coordinates(savedLat, savedLng));
      if (savedGpsLabel == null || savedGpsLabel.trim().isEmpty) {
        final resolved =
            await PlatformBridge.reverseGeocodeCity(savedLat, savedLng);
        if (resolved != null && mounted) {
          await prefs.setString('prayer_city_label', resolved);
          setState(() => _gpsLabel = resolved);
        }
      }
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
      });
    }
    NotificationScheduler.rescheduleFromCurrentSettings();
  }

  String _format(DateTime time) =>
      '${(time.hour % 12 == 0 ? 12 : time.hour % 12).toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} ${time.hour >= 12 ? 'م' : 'ص'}';

  Future<void> _openCalculationSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => const PrayerCalculationSettingsPage(),
      ),
    );
    await _loadPreferences();
  }

  Future<void> _selectCityInPage(String city) async {
    final point = cities[city];
    if (point == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_city', city);
    await prefs.remove('prayer_lat');
    await prefs.remove('prayer_lng');
    await prefs.remove('prayer_city_label');
    if (mounted) {
      setState(() {
        _selectedCity = city;
        _gpsLabel = null;
        _usingDefaultCity = false;
      });
    }
    _calculate(Coordinates(point.$1, point.$2));
    if (mounted) showAthrSnack(context, 'تم تحديث المواقيت لمدينة $city');
  }

  Future<void> _detectGpsInPage() async {
    if (_locatingGps) return;
    setState(() => _locatingGps = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          showAthrSnack(
            context,
            'اسمح بالوصول للموقع من إعدادات الهاتف لتحديث المواقيت تلقائيًا',
          );
        }
        return;
      }
      final location = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final resolved = await PlatformBridge.reverseGeocodeCity(
        location.latitude,
        location.longitude,
      );
      final label = resolved ??
          '${location.latitude.toStringAsFixed(2)}°، ${location.longitude.toStringAsFixed(2)}°';
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('prayer_city');
      await prefs.setDouble('prayer_lat', location.latitude);
      await prefs.setDouble('prayer_lng', location.longitude);
      await prefs.setString('prayer_city_label', label);
      if (mounted) {
        setState(() {
          _selectedCity = null;
          _gpsLabel = label;
          _usingDefaultCity = false;
        });
      }
      _calculate(Coordinates(location.latitude, location.longitude));
      if (mounted) showAthrSnack(context, 'تم تحديد موقعك: $label');
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر تحديد الموقع: $e');
    } finally {
      if (mounted) setState(() => _locatingGps = false);
    }
  }

  Future<void> _showCityPickerSheet(BuildContext context) async {
    var query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = cities.keys
              .where((c) => query.isEmpty || c.contains(query))
              .toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'اختر المدينة أو حدّد موقعك تلقائيًا',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _detectGpsInPage();
                      },
                      icon: const Icon(Icons.my_location_rounded),
                      label: const Text('تحديد الموقع تلقائيًا عبر GPS'),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      decoration: const InputDecoration(
                        isDense: true,
                        prefixIcon: Icon(Icons.search_rounded),
                        hintText: 'ابحث عن مدينة...',
                      ),
                      onChanged: (v) => setSheetState(() => query = v.trim()),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, idx) {
                          final city = filtered[idx];
                          final selected =
                              !_usingDefaultCity && _selectedCity == city;
                          return ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.location_city_outlined,
                              color: selected
                                  ? AthrPalette.goldDark
                                  : AthrPalette.petroleum,
                            ),
                            title: Text(
                              city,
                              style: TextStyle(
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                              ),
                            ),
                            trailing: selected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AthrPalette.success,
                                  )
                                : null,
                            onTap: () {
                              Navigator.pop(ctx);
                              _selectCityInPage(city);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double _nextPrayerProgress(
    List<(String, DateTime)> entries,
    DateTime? nextTime,
  ) {
    if (entries.isEmpty || nextTime == null || _coordinates == null) return 0;
    final trackedOnly = entries.where((e) => e.$1 != 'الشروق').toList();
    final passed = trackedOnly.where((e) => !e.$2.isAfter(_now)).toList();

    DateTime prevTime;
    if (passed.isNotEmpty) {
      prevTime = passed.last.$2;
    } else {
      final yesterday = PrayerTimes(
        _coordinates!,
        DateComponents.from(_now.subtract(const Duration(days: 1))),
        PrayerCalculator.buildParams(_method, settings),
      );
      prevTime = yesterday.isha;
    }

    final totalSec = nextTime.difference(prevTime).inSeconds;
    if (totalSec <= 0) return 0;
    final elapsedSec = _now.difference(prevTime).inSeconds;
    return (elapsedSec / totalSec).clamp(0.0, 1.0);
  }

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

    final progress = _nextPrayerProgress(entries, nextTime);
    final locationDisplay = _usingDefaultCity
        ? 'القاهرة افتراضيًا · اختر مدينتك'
        : (_selectedCity ??
            (_gpsLabel?.isNotEmpty == true ? _gpsLabel! : 'موقعك الحالي'));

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
            tooltip: 'اتجاه القبلة',
            icon: const Icon(Icons.explore_outlined),
            onPressed: () {
              final coords = _coordinates ?? Coordinates(30.0444, 31.2357);
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => QiblaCompassPage(
                    latitude: coords.latitude,
                    longitude: coords.longitude,
                    locationLabel: locationDisplay,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'إعدادات الحساب والموقع',
            icon: const Icon(Icons.tune_rounded),
            onPressed: _openCalculationSettings,
          ),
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
            ).then((_) => _reloadJournalOnly()),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale =
                MediaQuery.textScalerOf(context).scale(14.0) / 14.0;
            final compactScroll =
                constraints.maxHeight < 500 || textScale > 1.25;
            final isDark = Theme.of(context).brightness == Brightness.dark;

            final heroCard = ClipRRect(
              borderRadius: BorderRadius.circular(24),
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
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 82,
                      child: CustomPaint(
                        painter: MosqueSilhouettePainter(
                          color: Colors.black.withValues(alpha: 0.22),
                          accentColor:
                              AthrPalette.goldLight.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: InkWell(
                                  onTap: () => _showCityPickerSheet(context),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.black.withValues(alpha: 0.18),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AthrPalette.goldLight
                                            .withValues(alpha: 0.34),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.location_on_outlined,
                                          color: AthrPalette.goldLight,
                                          size: 16,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            locationDisplay,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: AthrPalette.inkDark,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12.2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.keyboard_arrow_down_rounded,
                                          color: AthrPalette.goldLight
                                              .withValues(alpha: 0.9),
                                          size: 16,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Tooltip(
                                message: 'تحديث الموقع عبر GPS',
                                child: Material(
                                  color: Colors.black.withValues(alpha: 0.20),
                                  shape: CircleBorder(
                                    side: BorderSide(
                                      color: AthrPalette.goldLight
                                          .withValues(alpha: 0.42),
                                    ),
                                  ),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap:
                                        _locatingGps ? null : _detectGpsInPage,
                                    child: Padding(
                                      padding: const EdgeInsets.all(6.5),
                                      child: _locatingGps
                                          ? const SizedBox(
                                              width: 15,
                                              height: 15,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AthrPalette.goldLight,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.my_location_rounded,
                                              color: AthrPalette.goldLight,
                                              size: 15,
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${HijriDate.formatHijri(_now, adjustment: settings.hijriAdjustment)} · ${HijriDate.formatGregorian(_now)}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AthrPalette.inkDark.withValues(alpha: 0.84),
                              fontSize: 11.2,
                            ),
                          ),
                          if (HijriOccasions.forDate(
                                _now,
                                hijriAdjustment: settings.hijriAdjustment,
                              )
                              case final occasion?) ...[
                            const SizedBox(height: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AthrPalette.gold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AthrPalette.gold.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Text(
                                occasion.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'الصلاة القادمة',
                                      style: TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontSize: 12,
                                      ),
                                    ),
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment:
                                          AlignmentDirectional.centerStart,
                                      child: Text(
                                        nextName,
                                        style: const TextStyle(
                                          color: AthrPalette.inkDark,
                                          fontFamily: 'Amiri',
                                          fontSize: 29,
                                          height: 1.05,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (nextTime != null)
                                      Text(
                                        _format(nextTime),
                                        style: const TextStyle(
                                          color: AthrPalette.goldLight,
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.black.withValues(alpha: 0.28),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: AthrPalette.goldLight
                                              .withValues(alpha: 0.45),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: Text(
                                          countdown,
                                          textDirection: TextDirection.ltr,
                                          style: const TextStyle(
                                            color: AthrPalette.goldLight,
                                            fontSize: 26,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: [
                                              FontFeature.tabularFigures(),
                                            ],
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    const Text(
                                      'المتبقي على الأذان',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: AthrPalette.inkDark,
                                        fontSize: 11.2,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: progress),
                              duration: const Duration(milliseconds: 500),
                              builder: (ctx, val, child) =>
                                  LinearProgressIndicator(
                                value: val,
                                minHeight: 5.5,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.14),
                                valueColor: const AlwaysStoppedAnimation(
                                  AthrPalette.goldLight,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );

            final listHeader = Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'مواقيت اليوم',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: _openCalculationSettings,
                      icon: const Icon(Icons.tune_rounded, size: 17),
                      label: const Text('الحساب', style: TextStyle(fontSize: 12.5)),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _showUpcomingDaysSheet(context),
                      icon: const Icon(
                        Icons.calendar_view_week_outlined,
                        size: 17,
                      ),
                      label: const Text('الأيام', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
              ],
            );

            Widget buildPrayerRow((String, DateTime) item) {
              final isNext = item.$1 == upcoming?.$1;
              final isSunrise = item.$1 == 'الشروق';
              final done =
                  !isSunrise && (_journal?.completed(_now, item.$1) ?? false);
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                decoration: BoxDecoration(
                  gradient: isNext
                      ? const LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [
                            AthrPalette.petroleumMid,
                            AthrPalette.petroleumDeep,
                          ],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(15),
                  border: isNext
                      ? Border.all(
                          color: AthrPalette.goldLight.withValues(alpha: 0.55),
                          width: 1,
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: isNext
                            ? AthrPalette.goldLight.withValues(alpha: 0.16)
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : AthrPalette.petroleum.withValues(alpha: 0.08)),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        icons[item.$1],
                        size: 19,
                        color: isNext
                            ? AthrPalette.goldLight
                            : (isDark
                                ? AthrPalette.goldLight
                                : AthrPalette.petroleum),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: isNext ? AthrPalette.inkDark : null,
                              ),
                            ),
                          ),
                          if (isNext) ...[
                            const SizedBox(width: 7),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: AthrPalette.goldLight
                                    .withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: AthrPalette.goldLight
                                      .withValues(alpha: 0.45),
                                  width: 0.7,
                                ),
                              ),
                              child: const Text(
                                'القادمة',
                                style: TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Text(
                      _format(item.$2),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.bold,
                        color: isNext ? AthrPalette.goldLight : null,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (!isSunrise) ...[
                      const SizedBox(width: 8),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: _journal == null
                            ? null
                            : () async {
                                await _journal!.setCompleted(
                                  _now,
                                  item.$1,
                                  !done,
                                );
                                if (mounted) setState(() {});
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            done
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 22,
                            color: done
                                ? (isNext
                                    ? AthrPalette.goldLight
                                    : AthrPalette.success)
                                : (isNext
                                    ? AthrPalette.inkDark.withValues(alpha: 0.72)
                                    : AthrPalette.inkMutedLight),
                          ),
                        ),
                      ),
                    ] else
                      const SizedBox(width: 30),
                  ],
                ),
              );
            }

            final timetableCard = SatinCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: compactScroll
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 6,
                              thickness: 0.6,
                              color: AthrPalette.gold.withValues(alpha: 0.16),
                            ),
                          buildPrayerRow(entries[i]),
                        ],
                      ],
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < entries.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 4,
                              thickness: 0.6,
                              color: AthrPalette.gold.withValues(alpha: 0.16),
                            ),
                          Expanded(child: buildPrayerRow(entries[i])),
                        ],
                      ],
                    ),
            );

            final DateTime? lastThirdStart = (t != null && tomorrow != null)
                ? tomorrow.fajr.subtract(
                    Duration(
                      seconds: (tomorrow.fajr
                                  .difference(t.maghrib)
                                  .inSeconds /
                              3)
                          .round(),
                    ),
                  )
                : null;
            String formatAmPm(DateTime d) {
              final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
              return '${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'م' : 'ص'}';
            }
            final nightAndDuaBar = Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(
                    child: SatinCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const NotificationsHubPage(),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.nights_stay_rounded,
                            size: 16,
                            color: AthrPalette.goldDark,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              lastThirdStart != null
                                  ? 'الثلث الأخير: ${formatAmPm(lastThirdStart)}'
                                  : 'الثلث الأخير من الليل',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SatinCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    onTap: () => showPostAdhanDuaSheet(context),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.volunteer_activism_outlined,
                          size: 15,
                          color: AthrPalette.goldDark,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'دعاء الأذان',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );

            if (compactScroll) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heroCard,
                    const SizedBox(height: 10),
                    listHeader,
                    const SizedBox(height: 4),
                    timetableCard,
                    nightAndDuaBar,
                  ],
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heroCard,
                  const SizedBox(height: 8),
                  listHeader,
                  const SizedBox(height: 4),
                  Expanded(child: timetableCard),
                  nightAndDuaBar,
                ],
              ),
            );
          },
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

class PrayerCalculationSettingsPage extends StatefulWidget {
  const PrayerCalculationSettingsPage({super.key});

  @override
  State<PrayerCalculationSettingsPage> createState() =>
      _PrayerCalculationSettingsPageState();
}

class _PrayerCalculationSettingsPageState
    extends State<PrayerCalculationSettingsPage> {
  final settings = AppSettingsController.instance;
  String? _selectedCity;
  String? _gpsLabel;
  CalculationMethod _method = CalculationMethod.egyptian;
  bool _loadingGps = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!settings.isLoaded) await settings.load(overridePrefs: prefs);
    if (!mounted) return;
    setState(() {
      _selectedCity = prefs.getString('prayer_city');
      _gpsLabel = prefs.getString('prayer_city_label');
      _method = PrayerCalculator.methodFromKey(prefs.getString('prayer_method'));
    });
  }

  Future<void> _selectCity(String city) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('prayer_city', city);
    await prefs.remove('prayer_lat');
    await prefs.remove('prayer_lng');
    await prefs.remove('prayer_city_label');
    if (mounted) {
      setState(() {
        _selectedCity = city;
        _gpsLabel = null;
        _error = null;
      });
    }
    await NotificationScheduler.rescheduleFromCurrentSettings();
  }

  Future<void> _detectGps() async {
    if (_loadingGps) return;
    setState(() {
      _loadingGps = true;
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
      final resolved = await PlatformBridge.reverseGeocodeCity(
        location.latitude,
        location.longitude,
      );
      final label = resolved ??
          '${location.latitude.toStringAsFixed(2)}°، ${location.longitude.toStringAsFixed(2)}°';
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('prayer_city');
      await prefs.setDouble('prayer_lat', location.latitude);
      await prefs.setDouble('prayer_lng', location.longitude);
      await prefs.setString('prayer_city_label', label);
      if (mounted) {
        setState(() {
          _selectedCity = null;
          _gpsLabel = label;
        });
      }
      await NotificationScheduler.rescheduleFromCurrentSettings();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loadingGps = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('إعدادات حساب المواقيت والموقع')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'الموقع الجغرافي',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(_selectedCity),
                            value: cities.containsKey(_selectedCity)
                                ? _selectedCity
                                : null,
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
                          tooltip: 'تحديد موقعي بالـ GPS',
                          onPressed: _detectGps,
                          icon: _loadingGps
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded),
                        ),
                      ],
                    ),
                    if (_gpsLabel != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.gps_fixed_rounded,
                              size: 16, color: AthrPalette.success),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'الموقع الحالي: $_gpsLabel',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AthrPalette.success,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: AthrPalette.danger,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'طريقة الحساب والمذهب',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<CalculationMethod>(
                      value: _method,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'طريقة الحساب'),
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
                        if (mounted) setState(() => _method = v);
                        await NotificationScheduler
                            .rescheduleFromCurrentSettings();
                      },
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'shafi',
                          label: Text('العصر: الجمهور'),
                        ),
                        ButtonSegment(
                          value: 'hanafi',
                          label: Text('العصر: الحنفي'),
                        ),
                      ],
                      selected: {settings.asrMadhab},
                      onSelectionChanged: (s) async {
                        await settings.setAsrMadhab(s.first);
                        await NotificationScheduler
                            .rescheduleFromCurrentSettings();
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'التعديل اليدوي بالدقائق (-15 إلى +15)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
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
                              onChanged: (v) async {
                                await settings.setPrayerOffset(p, v.round());
                                await NotificationScheduler
                                    .rescheduleFromCurrentSettings();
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
            const SizedBox(height: 10),
            Text(
              'تُحسب المواقيت محليًا على جهازك بدقة وتُحدَّث التنبيهات تلقائيًا عند حفظ أي تغيير.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
