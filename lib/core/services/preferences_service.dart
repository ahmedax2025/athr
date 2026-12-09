import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/hijri_date.dart';

class MushafBookmark {
  const MushafBookmark({
    required this.page,
    required this.surah,
    this.verse,
    this.label,
    required this.createdAt,
  });

  final int page;
  final int surah;
  final int? verse;
  final String? label;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'page': page,
        'surah': surah,
        if (verse != null) 'verse': verse,
        if (label != null && label!.isNotEmpty) 'label': label,
        'createdAt': createdAt.toIso8601String(),
      };

  factory MushafBookmark.fromJson(Map<String, dynamic> map) => MushafBookmark(
        page: (map['page'] as num?)?.toInt() ?? 1,
        surah: (map['surah'] as num?)?.toInt() ?? 1,
        verse: (map['verse'] as num?)?.toInt(),
        label: map['label'] as String?,
        createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class CompletedKhatmaRecord {
  const CompletedKhatmaRecord({
    required this.code,
    required this.title,
    this.dedicatedTo,
    required this.completedAt,
    required this.totalParts,
  });

  final String code;
  final String title;
  final String? dedicatedTo;
  final DateTime completedAt;
  final int totalParts;

  Map<String, dynamic> toJson() => {
        'code': code,
        'title': title,
        if (dedicatedTo != null) 'dedicatedTo': dedicatedTo,
        'completedAt': completedAt.toIso8601String(),
        'totalParts': totalParts,
      };

  factory CompletedKhatmaRecord.fromJson(Map<String, dynamic> map) =>
      CompletedKhatmaRecord(
        code: map['code'] as String? ?? '',
        title: map['title'] as String? ?? 'ختمة',
        dedicatedTo: map['dedicatedTo'] as String?,
        completedAt: DateTime.tryParse(map['completedAt'] as String? ?? '') ??
            DateTime.now(),
        totalParts: (map['totalParts'] as num?)?.toInt() ?? 30,
      );
}

/// Central controller for user preferences, daily wird progress, bookmarks,
/// tasbih history, and notification configuration.
class AppSettingsController extends ChangeNotifier {
  AppSettingsController._();
  static final AppSettingsController instance = AppSettingsController._();

  SharedPreferences? _prefs;
  bool _loaded = false;
  bool get isLoaded => _loaded;

  ThemeMode _themeMode = ThemeMode.light;
  ThemeMode get themeMode => _themeMode;

  double _fontScale = 1.0;
  double get fontScale => _fontScale;

  bool _reduceMotion = false;
  bool get reduceMotion => _reduceMotion;

  bool _hapticsEnabled = true;
  bool get hapticsEnabled => _hapticsEnabled;

  bool _soundEnabled = true;
  bool get soundEnabled => _soundEnabled;

  bool _showMemorial = true;
  bool get showMemorial => _showMemorial;

  // Mushaf & Wird
  int _lastMushafPage = 1;
  int get lastMushafPage => _lastMushafPage;

  int _wirdGoalPages = 4;
  int get wirdGoalPages => _wirdGoalPages;

  Map<String, Set<int>> _wirdHistory = {};
  List<MushafBookmark> _bookmarks = [];
  List<MushafBookmark> get bookmarks => List.unmodifiable(_bookmarks);

  String _mushafPaper = 'cream'; // cream, white, night
  String get mushafPaper => _mushafPaper;

  String _mushafMode = 'qcf'; // qcf, text
  String get mushafMode => _mushafMode;

  double _mushafScale = 1.0;
  double get mushafScale => _mushafScale;

  bool _mushafKeepZoom = false;
  bool get mushafKeepZoom => _mushafKeepZoom;

  Set<int> _soloJuzCompleted = {};
  Set<int> get soloJuzCompleted => Set.unmodifiable(_soloJuzCompleted);
  final Map<int, int> _soloJuzPages = {};
  int? soloJuzSavedPage(int juz) => _soloJuzPages[juz];

  // Audio Download & Adhan Extra Preferences
  bool _wifiOnlyAudioDownload = false;
  bool get wifiOnlyAudioDownload => _wifiOnlyAudioDownload;

  String _adhanPlayMode = 'full'; // full, short
  String get adhanPlayMode => _adhanPlayMode;

  String? _fajrMuezzinId;
  String? get fajrMuezzinId => _fajrMuezzinId;

  bool _fridayKahfReminder = false;
  bool get fridayKahfReminder => _fridayKahfReminder;
  int _fridayKahfHour = 10;
  int _fridayKahfMinute = 0;
  TimeOfDay get fridayKahfTime =>
      TimeOfDay(hour: _fridayKahfHour, minute: _fridayKahfMinute);

  int _morningAdhkarHour = 7;
  int _morningAdhkarMinute = 0;
  TimeOfDay get morningAdhkarTime =>
      TimeOfDay(hour: _morningAdhkarHour, minute: _morningAdhkarMinute);

  int _eveningAdhkarHour = 17;
  int _eveningAdhkarMinute = 0;
  TimeOfDay get eveningAdhkarTime =>
      TimeOfDay(hour: _eveningAdhkarHour, minute: _eveningAdhkarMinute);

  // Notification & Adhan Settings
  final Map<String, bool> _prayerAdhanEnabled = {
    'الفجر': true,
    'الظهر': true,
    'العصر': true,
    'المغرب': true,
    'العشاء': true,
  };
  bool isPrayerAdhanEnabled(String prayer) =>
      _prayerAdhanEnabled[prayer] ?? true;

  String _muezzinId = 'makkah'; // makkah, afasy, minshawi
  String get muezzinId => _muezzinId;

  int _prePrayerMinutes = 10; // 0 = off, 5, 10, 15, 20, 30
  int get prePrayerMinutes => _prePrayerMinutes;

  bool _postPrayerReminder = true;
  bool get postPrayerReminder => _postPrayerReminder;

  bool _nightPrayerReminder = false;
  bool get nightPrayerReminder => _nightPrayerReminder;

  bool _nightPrayerAutoLastThird = true;
  bool get nightPrayerAutoLastThird => _nightPrayerAutoLastThird;

  int _salawatReminderHours = 0; // 0 = off, 1, 2, 3
  int get salawatReminderHours => _salawatReminderHours;

  bool _salawatPlaySound = true;
  bool get salawatPlaySound => _salawatPlaySound;

  int _autoSilentMinutes = 0; // 0 = off, 15, 20, 30
  int get autoSilentMinutes => _autoSilentMinutes;

  int _personalKhatmaDays = 30; // 15, 30, 60
  int get personalKhatmaDays => _personalKhatmaDays;

  int _nightPrayerHour = 2;
  int _nightPrayerMinute = 30;
  TimeOfDay get nightPrayerTime =>
      TimeOfDay(hour: _nightPrayerHour, minute: _nightPrayerMinute);

  bool _wirdReminderEnabled = false;
  bool get wirdReminderEnabled => _wirdReminderEnabled;

  int _wirdReminderHour = 20;
  int _wirdReminderMinute = 0;
  TimeOfDay get wirdReminderTime =>
      TimeOfDay(hour: _wirdReminderHour, minute: _wirdReminderMinute);

  bool _morningAdhkarReminder = false;
  bool get morningAdhkarReminder => _morningAdhkarReminder;

  bool _eveningAdhkarReminder = false;
  bool get eveningAdhkarReminder => _eveningAdhkarReminder;

  bool _fajrVerseReminder = true;
  bool get fajrVerseReminder => _fajrVerseReminder;

  int _fajrVerseMinutes = 20;
  int get fajrVerseMinutes => _fajrVerseMinutes;

  int _hijriAdjustment = 0;
  int get hijriAdjustment => _hijriAdjustment;

  // Prayer Calculation Offsets (minutes)
  final Map<String, int> _prayerOffsets = {};
  int prayerOffset(String prayer) => _prayerOffsets[prayer] ?? 0;

  String _asrMadhab = 'shafi'; // shafi, hanafi
  String get asrMadhab => _asrMadhab;

  // Tasbih stats
  Map<String, int> _tasbihDaily = {};
  bool _tasbihGuard = false;
  bool get tasbihGuard => _tasbihGuard;
  bool _tasbihOneHand = false;
  bool get tasbihOneHand => _tasbihOneHand;

  // Completed Khatma archive
  List<CompletedKhatmaRecord> _khatmaArchive = [];
  List<CompletedKhatmaRecord> get khatmaArchive =>
      List.unmodifiable(_khatmaArchive);

  Future<void> load({SharedPreferences? overridePrefs}) async {
    final prefs = overridePrefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;

    _themeMode = switch (prefs.getString('app_theme_mode')) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    _fontScale = (prefs.getDouble('app_font_scale') ?? 1.0).clamp(0.88, 1.25);
    _reduceMotion = prefs.getBool('app_reduce_motion') ?? false;
    _hapticsEnabled = prefs.getBool('app_haptics') ?? true;
    _soundEnabled = prefs.getBool('app_sound') ?? true;
    _showMemorial = prefs.getBool('show_memorial') ?? true;

    _lastMushafPage = (prefs.getInt('mushaf_page') ?? 1).clamp(1, 604);
    _wirdGoalPages = (prefs.getInt('wird_goal_pages') ?? 4).clamp(1, 604);
    _mushafPaper = prefs.getString('mushaf_paper') ??
        ((prefs.getBool('mushaf_dark') ?? false)
            ? 'night'
            : (prefs.getBool('mushaf_eye_comfort') ?? true)
                ? 'cream'
                : 'white');
    _mushafMode = prefs.getString('mushaf_mode') ?? 'qcf';
    _mushafScale = (prefs.getDouble('mushaf_zoom_scale') ?? 1.0).clamp(0.85, 1.35);
    _mushafKeepZoom = prefs.getBool('mushaf_keep_zoom') ?? false;
    _soloJuzCompleted = (prefs.getStringList('solo_juz_completed_v1') ?? [])
        .map(int.tryParse)
        .whereType<int>()
        .where((j) => j >= 1 && j <= 30)
        .toSet();
    _soloJuzPages
      ..clear()
      ..addAll(
        _decodeIntMap(prefs.getString('solo_juz_pages_v1')).map(
          (k, v) => MapEntry(int.tryParse(k) ?? 0, v),
        )..remove(0),
      );
    _wifiOnlyAudioDownload = prefs.getBool('audio_wifi_only') ?? false;
    _adhanPlayMode = prefs.getString('adhan_play_mode') ?? 'full';
    _fajrMuezzinId = prefs.getString('adhan_fajr_muezzin');
    _fridayKahfReminder = prefs.getBool('friday_kahf_reminder') ?? false;
    _fridayKahfHour = prefs.getInt('friday_kahf_hour') ?? 10;
    _fridayKahfMinute = prefs.getInt('friday_kahf_minute') ?? 0;
    _morningAdhkarHour = prefs.getInt('morning_adhkar_hour') ?? 7;
    _morningAdhkarMinute = prefs.getInt('morning_adhkar_minute') ?? 0;
    _eveningAdhkarHour = prefs.getInt('evening_adhkar_hour') ?? 17;
    _eveningAdhkarMinute = prefs.getInt('evening_adhkar_minute') ?? 0;

    _wirdHistory = _decodeWirdHistory(prefs.getString('wird_history_v2'));
    _bookmarks = _decodeBookmarks(
      prefs.getString('mushaf_bookmarks_v2'),
      legacyPage: prefs.getInt('mushaf_bookmark'),
    );

    final storedMuezzin = prefs.getString('adhan_muezzin');
    _muezzinId = (storedMuezzin == null ||
            storedMuezzin.isEmpty ||
            storedMuezzin == 'system')
        ? 'makkah'
        : storedMuezzin;
    _prePrayerMinutes = prefs.getInt('pre_prayer_minutes') ?? 10;
    _postPrayerReminder = prefs.getBool('post_prayer_reminder') ?? true;
    _nightPrayerReminder = prefs.getBool('night_prayer_reminder') ?? false;
    _nightPrayerAutoLastThird =
        prefs.getBool('night_prayer_auto_last_third') ?? true;
    _salawatReminderHours =
        (prefs.getInt('salawat_reminder_hours') ?? 0).clamp(0, 6);
    _salawatPlaySound = prefs.getBool('salawat_play_sound') ?? true;
    _autoSilentMinutes =
        (prefs.getInt('auto_silent_minutes') ?? 0).clamp(0, 45);
    _personalKhatmaDays =
        (prefs.getInt('personal_khatma_days') ?? 30).clamp(7, 180);
    _nightPrayerHour = prefs.getInt('night_prayer_hour') ?? 2;
    _nightPrayerMinute = prefs.getInt('night_prayer_minute') ?? 30;
    _wirdReminderEnabled = prefs.getBool('wird_reminder_enabled') ?? false;
    _wirdReminderHour = prefs.getInt('wird_reminder_hour') ?? 20;
    _wirdReminderMinute = prefs.getInt('wird_reminder_minute') ?? 0;
    _morningAdhkarReminder = prefs.getBool('morning_adhkar_reminder') ?? false;
    _eveningAdhkarReminder = prefs.getBool('evening_adhkar_reminder') ?? false;
    _fajrVerseReminder = prefs.getBool('fajr_verse_reminder') ?? true;
    _fajrVerseMinutes = (prefs.getInt('fajr_verse_minutes') ?? 20).clamp(5, 60);
    _hijriAdjustment = (prefs.getInt('hijri_adjustment') ?? 0).clamp(-2, 2);
    _asrMadhab = prefs.getString('prayer_asr_madhab') ?? 'shafi';

    for (final p in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
      _prayerAdhanEnabled[p] = prefs.getBool('adhan_enabled_$p') ?? true;
      _prayerOffsets[p] = prefs.getInt('prayer_offset_$p') ?? 0;
    }

    _tasbihDaily = _decodeIntMap(prefs.getString('tasbih_daily_v1'));
    _tasbihGuard = prefs.getBool('tasbih_guard') ?? false;
    _tasbihOneHand = prefs.getBool('tasbih_one_hand') ?? false;
    _khatmaArchive = _decodeKhatmas(prefs.getString('khatma_archive_v1'));

    _loaded = true;
    notifyListeners();
  }

  Future<SharedPreferences> _ensurePrefs() async =>
      _prefs ??= await SharedPreferences.getInstance();

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('app_theme_mode', mode.name);
  }

  Future<void> setFontScale(double value) async {
    _fontScale = value.clamp(0.88, 1.25);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setDouble('app_font_scale', _fontScale);
  }

  Future<void> setReduceMotion(bool value) async {
    _reduceMotion = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('app_reduce_motion', value);
  }

  Future<void> setHapticsEnabled(bool value) async {
    _hapticsEnabled = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('app_haptics', value);
  }

  Future<void> setSoundEnabled(bool value) async {
    _soundEnabled = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('app_sound', value);
  }

  Future<void> setShowMemorial(bool value) async {
    _showMemorial = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('show_memorial', value);
  }

  Future<void> setNightPrayerAutoLastThird(bool value) async {
    _nightPrayerAutoLastThird = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('night_prayer_auto_last_third', value);
  }

  Future<void> setSalawatReminderHours(int hours) async {
    _salawatReminderHours = hours.clamp(0, 6);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('salawat_reminder_hours', _salawatReminderHours);
  }

  Future<void> setSalawatPlaySound(bool value) async {
    _salawatPlaySound = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('salawat_play_sound', value);
  }

  Future<void> setAutoSilentMinutes(int minutes) async {
    _autoSilentMinutes = minutes.clamp(0, 45);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('auto_silent_minutes', _autoSilentMinutes);
  }

  Future<void> setPersonalKhatmaDays(int days) async {
    _personalKhatmaDays = days.clamp(7, 180);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('personal_khatma_days', _personalKhatmaDays);
  }

  Future<void> setMushafPaper(String style) async {
    _mushafPaper = style;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('mushaf_paper', style);
    await prefs.setBool('mushaf_dark', style == 'night');
    await prefs.setBool('mushaf_eye_comfort', style == 'cream');
  }

  Future<void> setMushafMode(String mode) async {
    _mushafMode = mode;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('mushaf_mode', mode);
  }

  Future<void> setMushafScale(double scale) async {
    _mushafScale = scale.clamp(0.85, 1.35);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setDouble('mushaf_zoom_scale', _mushafScale);
  }

  Future<void> setMushafKeepZoom(bool keep) async {
    _mushafKeepZoom = keep;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('mushaf_keep_zoom', keep);
  }

  Future<void> saveSoloJuzPage(int juz, int page) async {
    if (juz < 1 || juz > 30) return;
    _soloJuzPages[juz] = page;
    final prefs = await _ensurePrefs();
    await prefs.setString(
      'solo_juz_pages_v1',
      jsonEncode(_soloJuzPages.map((k, v) => MapEntry('$k', v))),
    );
  }

  Future<void> markSoloJuzCompleted(int juz) async {
    if (juz < 1 || juz > 30) return;
    _soloJuzCompleted.add(juz);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setStringList(
      'solo_juz_completed_v1',
      _soloJuzCompleted.map((e) => '$e').toList()..sort(),
    );
  }

  Future<void> unmarkSoloJuzCompleted(int juz) async {
    _soloJuzCompleted.remove(juz);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setStringList(
      'solo_juz_completed_v1',
      _soloJuzCompleted.map((e) => '$e').toList()..sort(),
    );
  }

  Future<void> setWifiOnlyAudioDownload(bool value) async {
    _wifiOnlyAudioDownload = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('audio_wifi_only', value);
  }

  Future<void> setAdhanPlayMode(String mode) async {
    _adhanPlayMode = mode == 'short' ? 'short' : 'full';
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('adhan_play_mode', _adhanPlayMode);
  }

  Future<void> setFajrMuezzinId(String? id) async {
    _fajrMuezzinId = (id == null || id.isEmpty) ? null : id;
    notifyListeners();
    final prefs = await _ensurePrefs();
    if (_fajrMuezzinId == null) {
      await prefs.remove('adhan_fajr_muezzin');
    } else {
      await prefs.setString('adhan_fajr_muezzin', _fajrMuezzinId!);
    }
  }

  Future<void> setFridayKahfReminder(bool value, {TimeOfDay? time}) async {
    _fridayKahfReminder = value;
    if (time != null) {
      _fridayKahfHour = time.hour;
      _fridayKahfMinute = time.minute;
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('friday_kahf_reminder', value);
    await prefs.setInt('friday_kahf_hour', _fridayKahfHour);
    await prefs.setInt('friday_kahf_minute', _fridayKahfMinute);
  }

  Future<void> setWirdGoalPages(int pages) async {
    _wirdGoalPages = pages.clamp(1, 604);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('wird_goal_pages', _wirdGoalPages);
  }

  /// Records a Mushaf page read today without double-counting duplicates.
  /// Returns true if this call newly completed today's daily goal.
  Future<bool> recordMushafPageRead(int page, {DateTime? now}) async {
    final safePage = page.clamp(1, 604);
    final current = now ?? DateTime.now();
    final key = dayKey(current);
    final beforeCount = (_wirdHistory[key] ?? const <int>{}).length;

    _lastMushafPage = safePage;
    final set = _wirdHistory.putIfAbsent(key, () => <int>{});
    final added = set.add(safePage);

    // Keep last 90 days cleanly to bound storage size.
    if (_wirdHistory.length > 95) {
      final sorted = _wirdHistory.keys.toList()..sort();
      while (_wirdHistory.length > 90 && sorted.isNotEmpty) {
        _wirdHistory.remove(sorted.removeAt(0));
      }
    }

    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('mushaf_page', safePage);
    if (added) {
      await prefs.setString('wird_history_v2', _encodeWirdHistory(_wirdHistory));
    }

    final afterCount = set.length;
    if (beforeCount < _wirdGoalPages && afterCount >= _wirdGoalPages) {
      final celebrated = prefs.getString('wird_celebrated_day');
      if (celebrated != key) {
        await prefs.setString('wird_celebrated_day', key);
        return true;
      }
    }
    return false;
  }

  int wirdPagesOn(DateTime date) => (_wirdHistory[dayKey(date)] ?? const {}).length;

  int wirdPagesRange(int days, {DateTime? today}) {
    final anchor = today ?? DateTime.now();
    var sum = 0;
    for (var i = 0; i < days; i++) {
      sum += wirdPagesOn(anchor.subtract(Duration(days: i)));
    }
    return sum;
  }

  int wirdStreak({DateTime? today}) {
    final anchor = today ?? DateTime.now();
    var streak = 0;
    for (var i = 0; i < 90; i++) {
      final count = wirdPagesOn(anchor.subtract(Duration(days: i)));
      if (count >= _wirdGoalPages) {
        streak++;
      } else if (i == 0) {
        continue; // Allow today to still be in progress
      } else {
        break;
      }
    }
    return streak;
  }

  bool isPageBookmarked(int page) => _bookmarks.any((b) => b.page == page);

  Future<void> toggleBookmark({
    required int page,
    required int surah,
    int? verse,
    String? label,
  }) async {
    final existingIdx =
        _bookmarks.indexWhere((b) => b.page == page && b.verse == verse);
    if (existingIdx >= 0) {
      _bookmarks.removeAt(existingIdx);
    } else {
      _bookmarks.insert(
        0,
        MushafBookmark(
          page: page,
          surah: surah,
          verse: verse,
          label: label,
          createdAt: DateTime.now(),
        ),
      );
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString(
      'mushaf_bookmarks_v2',
      jsonEncode(_bookmarks.map((b) => b.toJson()).toList()),
    );
    if (_bookmarks.isNotEmpty) {
      await prefs.setInt('mushaf_bookmark', _bookmarks.first.page);
    } else {
      await prefs.remove('mushaf_bookmark');
    }
  }

  Future<void> addBookmark(MushafBookmark bookmark) async {
    _bookmarks.removeWhere(
        (b) => b.page == bookmark.page && b.verse == bookmark.verse);
    _bookmarks.insert(0, bookmark);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString(
      'mushaf_bookmarks_v2',
      jsonEncode(_bookmarks.map((b) => b.toJson()).toList()),
    );
  }

  Future<void> removeBookmark(MushafBookmark bookmark) async {
    _bookmarks.remove(bookmark);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString(
      'mushaf_bookmarks_v2',
      jsonEncode(_bookmarks.map((b) => b.toJson()).toList()),
    );
  }

  // Notification & Prayer Settings Mutators
  Future<void> setPrayerAdhanEnabled(String prayer, bool enabled) async {
    _prayerAdhanEnabled[prayer] = enabled;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('adhan_enabled_$prayer', enabled);
  }

  Future<void> setMuezzinId(String id) async {
    _muezzinId = id;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('adhan_muezzin', id);
  }

  Future<void> setPrePrayerMinutes(int minutes) async {
    _prePrayerMinutes = minutes;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('pre_prayer_minutes', minutes);
  }

  Future<void> setPostPrayerReminder(bool value) async {
    _postPrayerReminder = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('post_prayer_reminder', value);
  }

  Future<void> setFajrVerseReminder(bool value, {int? minutes}) async {
    _fajrVerseReminder = value;
    if (minutes != null) _fajrVerseMinutes = minutes.clamp(5, 60);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('fajr_verse_reminder', value);
    await prefs.setInt('fajr_verse_minutes', _fajrVerseMinutes);
  }

  Future<void> setNightPrayerReminder(bool value, {TimeOfDay? time}) async {
    _nightPrayerReminder = value;
    if (time != null) {
      _nightPrayerHour = time.hour;
      _nightPrayerMinute = time.minute;
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('night_prayer_reminder', value);
    await prefs.setInt('night_prayer_hour', _nightPrayerHour);
    await prefs.setInt('night_prayer_minute', _nightPrayerMinute);
  }

  Future<void> setWirdReminder(bool value, {TimeOfDay? time}) async {
    _wirdReminderEnabled = value;
    if (time != null) {
      _wirdReminderHour = time.hour;
      _wirdReminderMinute = time.minute;
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('wird_reminder_enabled', value);
    await prefs.setInt('wird_reminder_hour', _wirdReminderHour);
    await prefs.setInt('wird_reminder_minute', _wirdReminderMinute);
  }

  Future<void> setMorningAdhkarReminder(bool value, {TimeOfDay? time}) async {
    _morningAdhkarReminder = value;
    if (time != null) {
      _morningAdhkarHour = time.hour;
      _morningAdhkarMinute = time.minute;
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('morning_adhkar_reminder', value);
    await prefs.setInt('morning_adhkar_hour', _morningAdhkarHour);
    await prefs.setInt('morning_adhkar_minute', _morningAdhkarMinute);
  }

  Future<void> setEveningAdhkarReminder(bool value, {TimeOfDay? time}) async {
    _eveningAdhkarReminder = value;
    if (time != null) {
      _eveningAdhkarHour = time.hour;
      _eveningAdhkarMinute = time.minute;
    }
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('evening_adhkar_reminder', value);
    await prefs.setInt('evening_adhkar_hour', _eveningAdhkarHour);
    await prefs.setInt('evening_adhkar_minute', _eveningAdhkarMinute);
  }

  Future<void> setHijriAdjustment(int delta) async {
    _hijriAdjustment = delta.clamp(-2, 2);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('hijri_adjustment', _hijriAdjustment);
  }

  Future<void> setPrayerOffset(String prayer, int minutes) async {
    _prayerOffsets[prayer] = minutes.clamp(-30, 30);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setInt('prayer_offset_$prayer', _prayerOffsets[prayer]!);
  }

  Future<void> setAsrMadhab(String madhab) async {
    _asrMadhab = madhab;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('prayer_asr_madhab', madhab);
  }

  // Tasbih daily stats
  Future<void> recordTasbihIncrement(int delta, {DateTime? now}) async {
    if (delta <= 0) return;
    final key = dayKey(now ?? DateTime.now());
    _tasbihDaily[key] = (_tasbihDaily[key] ?? 0) + delta;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString('tasbih_daily_v1', jsonEncode(_tasbihDaily));
  }

  int tasbihCountOn(DateTime date) => _tasbihDaily[dayKey(date)] ?? 0;

  int tasbihCountRange(int days, {DateTime? today}) {
    final anchor = today ?? DateTime.now();
    var sum = 0;
    for (var i = 0; i < days; i++) {
      sum += tasbihCountOn(anchor.subtract(Duration(days: i)));
    }
    return sum;
  }

  Future<void> setTasbihGuard(bool value) async {
    _tasbihGuard = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('tasbih_guard', value);
  }

  Future<void> setTasbihOneHand(bool value) async {
    _tasbihOneHand = value;
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setBool('tasbih_one_hand', value);
  }

  Future<void> archiveCompletedKhatma(CompletedKhatmaRecord record) async {
    _khatmaArchive.removeWhere((k) => k.code == record.code);
    _khatmaArchive.insert(0, record);
    notifyListeners();
    final prefs = await _ensurePrefs();
    await prefs.setString(
      'khatma_archive_v1',
      jsonEncode(_khatmaArchive.map((k) => k.toJson()).toList()),
    );
  }

  static Map<String, Set<int>> _decodeWirdHistory(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(
          k,
          (v as List).map((e) => (e as num).toInt()).toSet(),
        ),
      );
    } catch (_) {
      return {};
    }
  }

  static String _encodeWirdHistory(Map<String, Set<int>> map) => jsonEncode(
        map.map((k, v) => MapEntry(k, v.toList()..sort())),
      );

  static List<MushafBookmark> _decodeBookmarks(
    String? raw, {
    int? legacyPage,
  }) {
    final list = <MushafBookmark>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        for (final item in jsonDecode(raw) as List) {
          list.add(MushafBookmark.fromJson(item as Map<String, dynamic>));
        }
      } catch (_) {}
    } else if (legacyPage != null && legacyPage >= 1 && legacyPage <= 604) {
      list.add(
        MushafBookmark(
          page: legacyPage,
          surah: 1,
          createdAt: DateTime.now(),
        ),
      );
    }
    return list;
  }

  static Map<String, int> _decodeIntMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  static List<CompletedKhatmaRecord> _decodeKhatmas(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => CompletedKhatmaRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }
}
