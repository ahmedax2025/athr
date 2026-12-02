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
  });

  final int id;
  final int triggerAtMillis;
  final String title;
  final String body;
  final String channelId;
  final bool playSound;

  Map<String, dynamic> toMap() => {
        'id': id,
        'triggerAtMillis': triggerAtMillis,
        'title': title,
        'body': body,
        'channelId': channelId,
        'playSound': playSound,
      };
}

/// Cross-platform safe bridge to native Android capabilities (notifications,
/// exact alarms, brightness, audio feedback, and file sharing).
class PlatformBridge {
  PlatformBridge._();
  static const _channel = MethodChannel('com.atharlayanqati.athr/platform');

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
}
