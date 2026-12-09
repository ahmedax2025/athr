import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class AndroidDiagnosticsStatus {
  const AndroidDiagnosticsStatus({
    required this.platformSupported,
    required this.sdkInt,
    required this.notificationsEnabled,
    required this.exactAlarmAllowed,
    required this.ignoringBatteryOptimizations,
    required this.scheduledCount,
  });

  final bool platformSupported;
  final int sdkInt;
  final bool notificationsEnabled;
  final bool exactAlarmAllowed;
  final bool ignoringBatteryOptimizations;
  final int scheduledCount;

  factory AndroidDiagnosticsStatus.unsupported() =>
      const AndroidDiagnosticsStatus(
        platformSupported: false,
        sdkInt: 0,
        notificationsEnabled: false,
        exactAlarmAllowed: false,
        ignoringBatteryOptimizations: false,
        scheduledCount: 0,
      );
}

class ScheduledAlarmSpec {
  const ScheduledAlarmSpec({
    required this.id,
    required this.triggerAtMillis,
    required this.title,
    required this.body,
    required this.channelId,
    required this.playSound,
    this.kind = 'general', // adhan, pre_prayer, followup, general
    this.prayerName,
    this.audioPath,
    this.muezzinId,
    this.playMode = 'full',
    this.dayKey,
    this.nextPrayerMillis,
  });

  final int id;
  final int triggerAtMillis;
  final String title;
  final String body;
  final String channelId;
  final bool playSound;
  final String kind;
  final String? prayerName;
  final String? audioPath;
  final String? muezzinId;
  final String playMode;
  final String? dayKey;
  final int? nextPrayerMillis;

  Map<String, dynamic> toMap() => {
        'id': id,
        'triggerAtMillis': triggerAtMillis,
        'title': title,
        'body': body,
        'channelId': channelId,
        'playSound': playSound,
        'kind': kind,
        if (prayerName != null) 'prayerName': prayerName,
        if (audioPath != null) 'audioPath': audioPath,
        if (muezzinId != null) 'muezzinId': muezzinId,
        'playMode': playMode,
        if (dayKey != null) 'dayKey': dayKey,
        if (nextPrayerMillis != null) 'nextPrayerMillis': nextPrayerMillis,
      };
}

/// Cross-platform safe bridge to native Android capabilities (notifications,
/// exact alarms, background Adhan ForegroundService, interactive prayer
/// follow-up actions, WorkManager audio sync, geocoding, brightness, and sharing).
class PlatformBridge {
  PlatformBridge._();
  static const _channel = MethodChannel('com.atharlayanqati.athr/platform');
  static const _compassChannel = EventChannel('com.atharlayanqati.athr/compass');

  static Stream<double> compassHeadingStream() {
    if (!isAndroid) return const Stream<double>.empty();
    return _compassChannel
        .receiveBroadcastStream()
        .map((e) => (e as num).toDouble());
  }

  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<AndroidDiagnosticsStatus> getDiagnostics() async {
    if (!isAndroid) return AndroidDiagnosticsStatus.unsupported();
    try {
      final map =
          await _channel.invokeMapMethod<String, dynamic>('getDiagnostics');
      if (map == null) return AndroidDiagnosticsStatus.unsupported();
      return AndroidDiagnosticsStatus(
        platformSupported: true,
        sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
        notificationsEnabled: map['notificationsEnabled'] as bool? ?? false,
        exactAlarmAllowed: map['exactAlarmAllowed'] as bool? ?? false,
        ignoringBatteryOptimizations:
            map['ignoringBatteryOptimizations'] as bool? ?? false,
        scheduledCount: (map['scheduledCount'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return AndroidDiagnosticsStatus.unsupported();
    }
  }

  static Future<String?> consumePendingPostAdhanPrayer() async {
    if (!isAndroid) return null;
    try {
      final res = await _channel.invokeMethod<String>(
        'consumePendingPostAdhanPrayer',
      );
      if (res == null || res.trim().isEmpty) return null;
      return res.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasDndPolicyAccess() async {
    if (!isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('hasDndPolicyAccess')) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openDndPolicySettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openDndPolicySettings');
    } catch (_) {}
  }

  static Future<bool> requestNotificationPermission() async {
    if (!isAndroid) return false;
    try {
      return await _channel
              .invokeMethod<bool>('requestNotificationPermission') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openNotificationSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openNotificationSettings');
    } catch (_) {}
  }

  static Future<void> openExactAlarmSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> openBatteryOptimizationSettings() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('openBatteryOptimizationSettings');
    } catch (_) {}
  }

  static Future<String?> consumePostAdhanDua() async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('consumePostAdhanDua');
    } catch (_) {
      return null;
    }
  }

  static Future<int> scheduleAlarms(List<ScheduledAlarmSpec> specs) async {
    if (!isAndroid) return 0;
    try {
      return await _channel.invokeMethod<int>('scheduleAlarms', {
            'alarms': specs.map((e) => e.toMap()).toList(),
          }) ??
          0;
    } catch (_) {
      return 0;
    }
  }

  static Future<void> cancelAllAlarms() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('cancelAllAlarms');
    } catch (_) {}
  }

  static Future<bool> scheduleTestAdhanIn10s({
    String? audioPath,
    String? muezzinId,
    String playMode = 'full',
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('scheduleTestAdhanIn10s', {
            'audioPath': audioPath,
            'muezzinId': muezzinId,
            'playMode': playMode,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> previewAdhanAudio({
    String? audioPath,
    String? muezzinId,
    String playMode = 'full',
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('previewAdhanAudio', {
            'audioPath': audioPath,
            'muezzinId': muezzinId,
            'playMode': playMode,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> stopAdhanPlayback() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('stopAdhanPlayback');
    } catch (_) {}
  }

  static Future<bool> sendTestNotification({
    required String title,
    required String body,
    String channelId = 'athr_general',
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('sendTestNotification', {
            'title': title,
            'body': body,
            'channelId': channelId,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sendTestFollowupNotification({
    String prayerName = 'الظهر',
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(
            'sendTestFollowupNotification',
            {'prayerName': prayerName},
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isUnmeteredNetwork() async {
    if (!isAndroid) return true;
    try {
      return await _channel.invokeMethod<bool>('isUnmeteredNetwork') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<String?> reverseGeocodeCity(double lat, double lng) async {
    if (!isAndroid) return null;
    try {
      final res = await _channel.invokeMethod<String>('reverseGeocodeCity', {
        'lat': lat,
        'lng': lng,
      });
      if (res == null || res.trim().isEmpty) return null;
      return res.trim();
    } catch (_) {
      return null;
    }
  }

  static Future<void> scheduleBackgroundAudioSync({
    required List<Map<String, dynamic>> tasks,
    required bool wifiOnly,
  }) async {
    if (!isAndroid || tasks.isEmpty) return;
    try {
      await _channel.invokeMethod<void>('scheduleBackgroundAudioSync', {
        'tasks': tasks,
        'wifiOnly': wifiOnly,
      });
    } catch (_) {}
  }

  static Future<void> playFeedbackTone({String kind = 'click'}) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('playFeedbackTone', {'kind': kind});
    } catch (_) {}
  }

  static Future<void> setReaderBrightness(double? value) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('setReaderBrightness', {
        'brightness': value,
      });
    } catch (_) {}
  }

  static Future<bool> shareText(String text, {String? subject}) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('shareText', {
            'text': text,
            'subject': subject,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sharePngBytes(
    Uint8List pngBytes, {
    required String fileName,
    String? text,
  }) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('sharePngBytes', {
            'bytes': pngBytes,
            'fileName': fileName,
            'text': text,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> updatePrayerWidget({
    required String nextName,
    required String nextTime,
    required String city,
    required String hijriDate,
  }) async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<bool>('updatePrayerWidget', {
        'nextName': nextName,
        'nextTime': nextTime,
        'city': city,
        'hijriDate': hijriDate,
      });
    } catch (_) {}
  }
}
