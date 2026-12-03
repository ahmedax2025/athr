import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../features/khatma_service.dart';
import 'platform_bridge.dart';
import 'preferences_service.dart';

class HomeSectionConfig {
  const HomeSectionConfig({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.visible = true,
    this.order = 0,
    this.darkAccent = false,
    this.externalUrl,
    this.body,
    this.items = const [],
  });

  final String id;
  final String title;
  final String subtitle;
  final bool visible;
  final int order;
  final bool darkAccent;
  final String? externalUrl;
  final String? body;
  final List<Map<String, String>> items;

  HomeSectionConfig copyWith({
    String? id,
    String? title,
    String? subtitle,
    bool? visible,
    int? order,
    bool? darkAccent,
    String? externalUrl,
    String? body,
    List<Map<String, String>>? items,
  }) =>
      HomeSectionConfig(
        id: id ?? this.id,
        title: title ?? this.title,
        subtitle: subtitle ?? this.subtitle,
        visible: visible ?? this.visible,
        order: order ?? this.order,
        darkAccent: darkAccent ?? this.darkAccent,
        externalUrl: externalUrl ?? this.externalUrl,
        body: body ?? this.body,
        items: items ?? this.items,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'visible': visible,
        'order': order,
        'darkAccent': darkAccent,
        if (externalUrl != null && externalUrl!.isNotEmpty)
          'externalUrl': externalUrl,
        if (body != null && body!.isNotEmpty) 'body': body,
        if (items.isNotEmpty) 'items': items,
      };

  factory HomeSectionConfig.fromJson(Map<String, dynamic> map) =>
      HomeSectionConfig(
        id: map['id'] as String? ?? '',
        title: map['title'] as String? ?? '',
        subtitle: map['subtitle'] as String? ?? '',
        visible: map['visible'] as bool? ?? true,
        order: (map['order'] as num?)?.toInt() ?? 0,
        darkAccent: map['darkAccent'] as bool? ?? false,
        externalUrl: map['externalUrl'] as String?,
        body: map['body'] as String?,
        items: (map['items'] as List<dynamic>? ?? [])
            .map((e) => Map<String, String>.from(
                  (e as Map).map((k, v) => MapEntry(k.toString(), '$v')),
                ))
            .toList(),
      );
}

class HomeRemoteConfig {
  const HomeRemoteConfig({
    this.sections = defaultSections,
    this.showWirdStrip = true,
    this.showPrayerCard = true,
    this.showBottomDock = true,
    this.bannerEnabled = false,
    this.bannerTitle = '',
    this.bannerBody = '',
    this.bannerType = 'welcome',
    this.bannerUrl,
    this.bannerStartIso,
    this.bannerEndIso,
    this.pinnedKhatmaCode = '',
    this.version = 1,
  });

  static const List<HomeSectionConfig> defaultSections = [
    HomeSectionConfig(id: 'quran', title: 'القرآن الكريم', order: 0),
    HomeSectionConfig(id: 'hisn', title: 'حصن المسلم', order: 1),
    HomeSectionConfig(
      id: 'tasbih',
      title: 'السبحة الإلكترونية',
      order: 2,
      darkAccent: true,
    ),
    HomeSectionConfig(id: 'prayer_times', title: 'مواقيت الصلاة', order: 3),
    HomeSectionConfig(id: 'prayer_tracking', title: 'متابعة الصلاة', order: 4),
    HomeSectionConfig(id: 'khatma', title: 'الختمات الجماعية', order: 5),
    HomeSectionConfig(id: 'charity', title: 'فك كرب', order: 6),
    HomeSectionConfig(id: 'contact', title: 'تواصل معنا', order: 7),
  ];

  final List<HomeSectionConfig> sections;
  final bool showWirdStrip;
  final bool showPrayerCard;
  final bool showBottomDock;
  final bool bannerEnabled;
  final String bannerTitle;
  final String bannerBody;
  final String bannerType;
  final String? bannerUrl;
  final String? bannerStartIso;
  final String? bannerEndIso;
  final String pinnedKhatmaCode;
  final int version;

  HomeSectionConfig sectionFor(String id) => sections.firstWhere(
        (s) => s.id == id,
        orElse: () => defaultSections.firstWhere(
          (d) => d.id == id,
          orElse: () => HomeSectionConfig(id: id, title: id),
        ),
      );

  bool get isBannerCurrentlyActive {
    if (!bannerEnabled || bannerTitle.trim().isEmpty) return false;
    final now = DateTime.now();
    final start =
        bannerStartIso != null ? DateTime.tryParse(bannerStartIso!) : null;
    final end = bannerEndIso != null ? DateTime.tryParse(bannerEndIso!) : null;
    if (start != null && now.isBefore(start)) return false;
    if (end != null && now.isAfter(end)) return false;
    return true;
  }

  Map<String, dynamic> toJson() => {
        'sections': sections.map((s) => s.toJson()).toList(),
        'showWirdStrip': showWirdStrip,
        'showPrayerCard': showPrayerCard,
        'showBottomDock': showBottomDock,
        'bannerEnabled': bannerEnabled,
        'bannerTitle': bannerTitle,
        'bannerBody': bannerBody,
        'bannerType': bannerType,
        if (bannerUrl != null) 'bannerUrl': bannerUrl,
        if (bannerStartIso != null) 'bannerStartIso': bannerStartIso,
        if (bannerEndIso != null) 'bannerEndIso': bannerEndIso,
        'pinnedKhatmaCode': pinnedKhatmaCode,
        'version': version,
      };

  factory HomeRemoteConfig.fromJson(Map<String, dynamic> map) {
    final rawList = map['sections'] as List?;
    final parsed = rawList == null || rawList.isEmpty
        ? defaultSections
        : rawList
            .whereType<Map>()
            .map((e) => HomeSectionConfig.fromJson(Map<String, dynamic>.from(e)))
            .toList();
    return HomeRemoteConfig(
      sections: parsed,
      showWirdStrip: map['showWirdStrip'] as bool? ?? true,
      showPrayerCard: map['showPrayerCard'] as bool? ?? true,
      showBottomDock: map['showBottomDock'] as bool? ?? true,
      bannerEnabled: map['bannerEnabled'] as bool? ?? false,
      bannerTitle: map['bannerTitle'] as String? ?? '',
      bannerBody: map['bannerBody'] as String? ?? '',
      bannerType: map['bannerType'] as String? ?? 'welcome',
      bannerUrl: map['bannerUrl'] as String?,
      bannerStartIso: map['bannerStartIso'] as String?,
      bannerEndIso: map['bannerEndIso'] as String?,
      pinnedKhatmaCode: map['pinnedKhatmaCode'] as String? ?? '',
      version: (map['version'] as num?)?.toInt() ?? 1,
    );
  }
}

class MemorialRemoteConfig {
  const MemorialRemoteConfig({
    this.enabled = true,
    this.showHomeCard = true,
    this.title = 'أثر لا ينقطع',
    this.subtitle = 'ذِكْرَى طَيِّبَةٌ، وَدُعَاءٌ لَا يَنْقَطِعُ',
    this.charityLine = 'صدقة جارية على روح المغفور له بإذن الله',
    this.name = 'عبدالوكيل عبدالسيد محمد',
    this.prayer =
        'اللهم اغفر له وارحمه وعافه واعف عنه، وأكرم نزله ووسع مدخله',
    this.homePrayer = 'اللهم اغفر له وارحمه واجعل قبره روضة من رياض الجنة',
    this.heartButtonText = 'اللهم ارحمه',
    this.enterButtonText = 'دخول التطبيق',
    this.showHeart = true,
    this.heartTapTarget = 3,
    this.showPhoto = true,
    this.photoUrl = '',
    this.localPhotoPath,
    this.extraPrayers = const [],
  });

  final bool enabled;
  final bool showHomeCard;
  final String title;
  final String subtitle;
  final String charityLine;
  final String name;
  final String prayer;
  final String homePrayer;
  final String heartButtonText;
  final String enterButtonText;
  final bool showHeart;
  final int heartTapTarget;
  final bool showPhoto;
  final String photoUrl;
  final String? localPhotoPath;
  final List<String> extraPrayers;

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'showHomeCard': showHomeCard,
        'title': title,
        'subtitle': subtitle,
        'charityLine': charityLine,
        'name': name,
        'prayer': prayer,
        'homePrayer': homePrayer,
        'heartButtonText': heartButtonText,
        'enterButtonText': enterButtonText,
        'showHeart': showHeart,
        'heartTapTarget': heartTapTarget,
        'showPhoto': showPhoto,
        'photoUrl': photoUrl,
        if (localPhotoPath != null) 'localPhotoPath': localPhotoPath,
        'extraPrayers': extraPrayers,
      };

  factory MemorialRemoteConfig.fromJson(Map<String, dynamic> map) {
    final targetRaw = map['heartTapTarget'] ?? map['tapCount'];
    final targetInt = targetRaw is int
        ? targetRaw
        : int.tryParse(targetRaw?.toString() ?? '') ?? 3;
    String nonEmpty(dynamic v, String fallback) {
      final s = (v as String?)?.trim() ?? '';
      return s.isEmpty ? fallback : s;
    }

    return MemorialRemoteConfig(
      enabled: map['enabled'] as bool? ?? true,
      showHomeCard: map['showHomeCard'] as bool? ?? true,
      title: nonEmpty(map['title'], 'أثر لا ينقطع'),
      subtitle: nonEmpty(
        map['subtitle'],
        'ذِكْرَى طَيِّبَةٌ، وَدُعَاءٌ لَا يَنْقَطِعُ',
      ),
      charityLine: nonEmpty(
        map['charityLine'],
        'صدقة جارية على روح المغفور له بإذن الله',
      ),
      name: nonEmpty(map['name'], 'عبدالوكيل عبدالسيد محمد'),
      prayer: nonEmpty(
        map['prayer'],
        'اللهم اغفر له وارحمه وعافه واعف عنه، وأكرم نزله ووسع مدخله',
      ),
      homePrayer: nonEmpty(
        map['homePrayer'] ?? map['prayer'],
        'اللهم اغفر له وارحمه واجعل قبره روضة من رياض الجنة',
      ),
      heartButtonText: nonEmpty(map['heartButtonText'], 'اللهم ارحمه'),
      enterButtonText: nonEmpty(map['enterButtonText'] ?? map['buttonText'], 'دخول التطبيق'),
      showHeart: map['showHeart'] as bool? ?? true,
      heartTapTarget: targetInt.clamp(1, 7),
      showPhoto: map['showPhoto'] as bool? ?? true,
      photoUrl: (map['photoUrl'] as String?)?.trim() ?? '',
      localPhotoPath: map['localPhotoPath'] as String?,
      extraPrayers: (map['extraPrayers'] as List?)
              ?.map((e) => e.toString())
              .where((s) => s.trim().isNotEmpty)
              .toList() ??
          const [],
    );
  }
}

class AdhanVoiceItem {
  const AdhanVoiceItem({
    required this.id,
    required this.name,
    required this.url,
    this.sourceUrl = '',
    this.fajrUrl = '',
    this.shortUrl = '',
    this.sha256 = '',
    this.sizeBytes = 0,
    this.durationSec = 0,
    this.version = 1,
    this.autoDownload = false,
    this.isDefault = false,
    this.enabled = true,
    this.order = 0,
    this.attribution = '',
    this.localPath,
    this.fajrLocalPath,
    this.shortLocalPath,
  });

  final String id;
  final String name;
  final String url;
  final String sourceUrl;
  final String fajrUrl;
  final String shortUrl;
  final String sha256;
  final int sizeBytes;
  final int durationSec;
  final int version;
  final bool autoDownload;
  final bool isDefault;
  final bool enabled;
  final int order;
  final String attribution;
  final String? localPath;
  final String? fajrLocalPath;
  final String? shortLocalPath;

  String get effectiveUrl => url.isNotEmpty ? url : sourceUrl;

  bool get isCachedOffline =>
      localPath != null && File(localPath!).existsSync();

  AdhanVoiceItem copyWith({
    String? localPath,
    String? fajrLocalPath,
    String? shortLocalPath,
    String? sha256,
    int? sizeBytes,
    int? version,
    bool? autoDownload,
    bool? enabled,
    bool? isDefault,
  }) =>
      AdhanVoiceItem(
        id: id,
        name: name,
        url: url,
        sourceUrl: sourceUrl,
        fajrUrl: fajrUrl,
        shortUrl: shortUrl,
        sha256: sha256 ?? this.sha256,
        sizeBytes: sizeBytes ?? this.sizeBytes,
        durationSec: durationSec,
        version: version ?? this.version,
        autoDownload: autoDownload ?? this.autoDownload,
        isDefault: isDefault ?? this.isDefault,
        enabled: enabled ?? this.enabled,
        order: order,
        attribution: attribution,
        localPath: localPath ?? this.localPath,
        fajrLocalPath: fajrLocalPath ?? this.fajrLocalPath,
        shortLocalPath: shortLocalPath ?? this.shortLocalPath,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        if (sourceUrl.isNotEmpty) 'sourceUrl': sourceUrl,
        if (fajrUrl.isNotEmpty) 'fajrUrl': fajrUrl,
        if (shortUrl.isNotEmpty) 'shortUrl': shortUrl,
        if (sha256.isNotEmpty) 'sha256': sha256,
        'sizeBytes': sizeBytes,
        'durationSec': durationSec,
        'version': version,
        'autoDownload': autoDownload,
        'isDefault': isDefault,
        'enabled': enabled,
        'order': order,
        if (attribution.isNotEmpty) 'attribution': attribution,
        if (localPath != null) 'localPath': localPath,
        if (fajrLocalPath != null) 'fajrLocalPath': fajrLocalPath,
        if (shortLocalPath != null) 'shortLocalPath': shortLocalPath,
      };

  factory AdhanVoiceItem.fromJson(Map<String, dynamic> map) => AdhanVoiceItem(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? 'مؤذن',
        url: map['url'] as String? ?? '',
        sourceUrl: map['sourceUrl'] as String? ?? '',
        fajrUrl: map['fajrUrl'] as String? ?? '',
        shortUrl: map['shortUrl'] as String? ?? '',
        sha256: map['sha256'] as String? ?? '',
        sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
        durationSec: (map['durationSec'] as num?)?.toInt() ?? 0,
        version: (map['version'] as num?)?.toInt() ?? 1,
        autoDownload: map['autoDownload'] as bool? ?? false,
        isDefault: map['isDefault'] as bool? ?? false,
        enabled: map['enabled'] as bool? ?? true,
        order: (map['order'] as num?)?.toInt() ?? 0,
        attribution: map['attribution'] as String? ?? '',
        localPath: map['localPath'] as String?,
        fajrLocalPath: map['fajrLocalPath'] as String?,
        shortLocalPath: map['shortLocalPath'] as String?,
      );
}

class RadioStationConfig {
  const RadioStationConfig({
    required this.id,
    required this.name,
    required this.url,
    this.backupUrl = '',
    this.category = 'famous',
    this.subtitle = '',
    this.enabled = true,
    this.order = 0,
  });

  final String id;
  final String name;
  final String url;
  final String backupUrl;
  final String category;
  final String subtitle;
  final bool enabled;
  final int order;

  RadioStationConfig copyWith({
    String? id,
    String? name,
    String? url,
    String? backupUrl,
    String? category,
    String? subtitle,
    bool? enabled,
    int? order,
  }) =>
      RadioStationConfig(
        id: id ?? this.id,
        name: name ?? this.name,
        url: url ?? this.url,
        backupUrl: backupUrl ?? this.backupUrl,
        category: category ?? this.category,
        subtitle: subtitle ?? this.subtitle,
        enabled: enabled ?? this.enabled,
        order: order ?? this.order,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'backupUrl': backupUrl,
        'category': category,
        'subtitle': subtitle,
        'enabled': enabled,
        'order': order,
      };

  factory RadioStationConfig.fromJson(Map<String, dynamic> map) =>
      RadioStationConfig(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        url: map['url'] as String? ?? '',
        backupUrl: map['backupUrl'] as String? ?? '',
        category: map['category'] as String? ?? 'famous',
        subtitle: map['subtitle'] as String? ?? '',
        enabled: map['enabled'] as bool? ?? true,
        order: (map['order'] as num?)?.toInt() ?? 0,
      );
}

class ReciterItem {
  const ReciterItem({
    required this.id,
    required this.name,
    required this.baseUrl,
    this.riwaya = 'حفص عن عاصم',
    this.kind = 'مرتل',
    this.enabled = true,
    this.isDefault = false,
    this.order = 0,
  });

  final String id;
  final String name;
  final String baseUrl; // Must end with '/' and contain 001.mp3..114.mp3
  final String riwaya;
  final String kind;
  final bool enabled;
  final bool isDefault;
  final int order;

  String surahUrl(int surah) {
    final cleanBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    return '$cleanBase${surah.toString().padLeft(3, '0')}.mp3';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'baseUrl': baseUrl,
        'riwaya': riwaya,
        'kind': kind,
        'enabled': enabled,
        'isDefault': isDefault,
        'order': order,
      };

  factory ReciterItem.fromJson(Map<String, dynamic> map) => ReciterItem(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        baseUrl: map['baseUrl'] as String? ?? '',
        riwaya: map['riwaya'] as String? ?? 'حفص عن عاصم',
        kind: map['kind'] as String? ?? 'مرتل',
        enabled: map['enabled'] as bool? ?? true,
        isDefault: map['isDefault'] as bool? ?? false,
        order: (map['order'] as num?)?.toInt() ?? 0,
      );
}

class InAppNoticeItem {
  const InAppNoticeItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.route,
    this.targetId,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String? route; // khatma, charity, quran, hisn, prayer, general
  final String? targetId;
  final bool read;

  InAppNoticeItem copyWith({bool? read}) => InAppNoticeItem(
        id: id,
        title: title,
        body: body,
        createdAt: createdAt,
        route: route,
        targetId: targetId,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        if (route != null) 'route': route,
        if (targetId != null) 'targetId': targetId,
        'read': read,
      };

  factory InAppNoticeItem.fromJson(Map<String, dynamic> map) => InAppNoticeItem(
        id: map['id'] as String? ?? '',
        title: map['title'] as String? ?? 'إشعار',
        body: map['body'] as String? ?? '',
        createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
            DateTime.now(),
        route: map['route'] as String?,
        targetId: map['targetId'] as String?,
        read: map['read'] as bool? ?? false,
      );
}

class MaintenanceConfig {
  const MaintenanceConfig({
    this.enabled = false,
    this.message = '',
    this.disabledFeatures = const [],
  });

  final bool enabled;
  final String message;
  final List<String> disabledFeatures;

  bool isDisabled(String feature) =>
      enabled &&
      (disabledFeatures.isEmpty || disabledFeatures.contains(feature));

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'message': message,
        'disabledFeatures': disabledFeatures,
      };

  factory MaintenanceConfig.fromJson(Map<String, dynamic> map) =>
      MaintenanceConfig(
        enabled: map['enabled'] as bool? ?? false,
        message: map['message'] as String? ?? '',
        disabledFeatures: (map['disabledFeatures'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );
}

class AppReleaseConfig {
  const AppReleaseConfig({
    this.latestVersion = '1.1.0',
    this.minVersion = '1.0.0',
    this.updateUrl = '',
    this.notes = '',
    this.mandatory = false,
    this.enabled = false,
  });

  final String latestVersion;
  final String minVersion;
  final String updateUrl;
  final String notes;
  final bool mandatory;
  final bool enabled;

  Map<String, dynamic> toJson() => {
        'latestVersion': latestVersion,
        'minVersion': minVersion,
        'updateUrl': updateUrl,
        'notes': notes,
        'mandatory': mandatory,
        'enabled': enabled,
      };

  factory AppReleaseConfig.fromJson(Map<String, dynamic> map) =>
      AppReleaseConfig(
        latestVersion: map['latestVersion'] as String? ?? '1.1.0',
        minVersion: map['minVersion'] as String? ?? '1.0.0',
        updateUrl: map['updateUrl'] as String? ?? '',
        notes: map['notes'] as String? ?? '',
        mandatory: map['mandatory'] as bool? ?? false,
        enabled: map['enabled'] as bool? ?? false,
      );
}

/// Central offline-first cloud configuration, Smart Audio Sync, FCM device
/// registration, and in-app notification inbox manager.
class AthrCloudSync extends ChangeNotifier {
  AthrCloudSync._();
  static final AthrCloudSync instance = AthrCloudSync._();

  static const String workerBaseUrl =
      'https://athr-notifications.ahmedax0100.workers.dev';

  static const List<AdhanVoiceItem> builtInAdhanVoices = [
    AdhanVoiceItem(
      id: 'makkah',
      name: 'أذان الحرم المكي — الشيخ علي ملا',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/047--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/047--.mp3',
      durationSec: 207,
      sizeBytes: 414302,
      version: 2,
      autoDownload: true,
      isDefault: true,
      order: 0,
      attribution: 'Archive.org — أذان الملا مكة المكرمة',
    ),
    AdhanVoiceItem(
      id: 'afasy',
      name: 'مشاري راشد العفاسي',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/038-1.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/038-1.mp3',
      durationSec: 187,
      sizeBytes: 1567897,
      version: 3,
      autoDownload: true,
      order: 1,
      attribution: 'Archive.org — الشيخ مشاري راشد العفاسي',
    ),
    AdhanVoiceItem(
      id: 'minshawi',
      name: 'محمد صديق المنشاوي',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/048-.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/048-.mp3',
      durationSec: 279,
      sizeBytes: 557845,
      version: 2,
      autoDownload: false,
      order: 2,
      attribution: 'Archive.org — الشيخ محمد صديق المنشاوي',
    ),
    AdhanVoiceItem(
      id: 'madinah',
      name: 'أذان المسجد النبوي الشريف',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/018-.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/018-.mp3',
      durationSec: 314,
      sizeBytes: 627167,
      version: 2,
      autoDownload: false,
      order: 3,
      attribution: 'Archive.org — أذان الحرم المدني',
    ),
    AdhanVoiceItem(
      id: 'aqsa',
      name: 'أذان المسجد الأقصى — ناجي قزاز',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/045--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/045--.mp3',
      durationSec: 217,
      sizeBytes: 433801,
      version: 2,
      autoDownload: false,
      order: 4,
      attribution: 'Archive.org — أذان المسجد الأقصى',
    ),
    AdhanVoiceItem(
      id: 'abdulbasit',
      name: 'عبد الباسط عبد الصمد',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/041--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/041--.mp3',
      durationSec: 233,
      sizeBytes: 465224,
      version: 2,
      autoDownload: false,
      order: 5,
      attribution: 'Archive.org — أذان القاهرة عبد الباسط',
    ),
    AdhanVoiceItem(
      id: 'refaat',
      name: 'محمد رفعت',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/042--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/042--.mp3',
      durationSec: 235,
      sizeBytes: 470962,
      version: 2,
      autoDownload: false,
      order: 6,
      attribution: 'Archive.org — أذان القاهرة محمد رفعت',
    ),
    AdhanVoiceItem(
      id: 'hosary',
      name: 'محمود خليل الحصري',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/044--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/044--.mp3',
      durationSec: 159,
      sizeBytes: 318554,
      version: 2,
      autoDownload: false,
      order: 7,
      attribution: 'Archive.org — أذان القاهرة الحصري',
    ),
    AdhanVoiceItem(
      id: 'banna',
      name: 'محمود علي البنا',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/043--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/043--.mp3',
      durationSec: 185,
      sizeBytes: 370028,
      version: 2,
      autoDownload: false,
      order: 8,
      attribution: 'Archive.org — أذان القاهرة البنا',
    ),
    AdhanVoiceItem(
      id: 'mustafa_ismail',
      name: 'مصطفى إسماعيل',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/068-.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/068-.mp3',
      durationSec: 200,
      sizeBytes: 799586,
      version: 2,
      autoDownload: false,
      order: 9,
      attribution: 'Archive.org — الشيخ مصطفى إسماعيل',
    ),
    AdhanVoiceItem(
      id: 'shaisha',
      name: 'أبو العينين شعيشع',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/071--.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/071--.mp3',
      durationSec: 268,
      sizeBytes: 536648,
      version: 2,
      autoDownload: false,
      order: 10,
      attribution: 'Archive.org — الشيخ أبو العينين شعيشع',
    ),
    AdhanVoiceItem(
      id: 'nainaa',
      name: 'أحمد نعينع (أذان الفجر)',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/035-.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/035-.mp3',
      durationSec: 237,
      sizeBytes: 473107,
      version: 2,
      autoDownload: false,
      order: 11,
      attribution: 'Archive.org — أذان الفجر أحمد نعينع',
    ),
    AdhanVoiceItem(
      id: 'rajhi',
      name: 'مؤذن جامع الراجحي بالرياض',
      url:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/089-1.mp3',
      sourceUrl:
          'https://archive.org/download/90---azan---90---azan--many----sound----mp3---alazan/089-1.mp3',
      durationSec: 176,
      sizeBytes: 352799,
      version: 2,
      autoDownload: false,
      order: 12,
      attribution: 'Archive.org — جامع الراجحي بالرياض',
    ),
  ];

  static const List<ReciterItem> builtInReciters = [
    ReciterItem(
      id: 'minshawi',
      name: 'محمد صديق المنشاوي',
      baseUrl: 'https://server10.mp3quran.net/minsh/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      isDefault: true,
      order: 0,
    ),
    ReciterItem(
      id: 'husary',
      name: 'محمود خليل الحصري',
      baseUrl: 'https://server13.mp3quran.net/husr/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 1,
    ),
    ReciterItem(
      id: 'basit',
      name: 'عبد الباسط عبد الصمد',
      baseUrl: 'https://server7.mp3quran.net/basit/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 2,
    ),
    ReciterItem(
      id: 'basit_mujawwad',
      name: 'عبد الباسط عبد الصمد (مجود)',
      baseUrl: 'https://server7.mp3quran.net/basit/Almusshaf-Al-Mojawwad/',
      riwaya: 'حفص عن عاصم',
      kind: 'مجود',
      order: 3,
    ),
    ReciterItem(
      id: 'afasy',
      name: 'مشاري راشد العفاسي',
      baseUrl: 'https://server8.mp3quran.net/afs/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 4,
    ),
    ReciterItem(
      id: 'qatami',
      name: 'ناصر القطامي',
      baseUrl: 'https://server6.mp3quran.net/qtm/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 5,
    ),
    ReciterItem(
      id: 'dosari',
      name: 'ياسر الدوسري',
      baseUrl: 'https://server11.mp3quran.net/yasser/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 6,
    ),
    ReciterItem(
      id: 'sudais',
      name: 'عبد الرحمن السديس',
      baseUrl: 'https://server11.mp3quran.net/sds/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 7,
    ),
    ReciterItem(
      id: 'shuraim',
      name: 'سعود الشريم',
      baseUrl: 'https://server7.mp3quran.net/shur/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 8,
    ),
    ReciterItem(
      id: 'maher',
      name: 'ماهر المعيقلي',
      baseUrl: 'https://server12.mp3quran.net/maher/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 9,
    ),
    ReciterItem(
      id: 'ghamdi',
      name: 'سعد الغامدي',
      baseUrl: 'https://server7.mp3quran.net/s_gmd/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 10,
    ),
    ReciterItem(
      id: 'ajmi',
      name: 'أحمد بن علي العجمي',
      baseUrl: 'https://server10.mp3quran.net/ajm/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 11,
    ),
    ReciterItem(
      id: 'banna',
      name: 'محمود علي البنا',
      baseUrl: 'https://server8.mp3quran.net/bna/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 12,
    ),
    ReciterItem(
      id: 'tablawi',
      name: 'محمد محمود الطبلاوي',
      baseUrl: 'https://server12.mp3quran.net/tblawi/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 13,
    ),
    ReciterItem(
      id: 'juhany',
      name: 'عبد الله عواد الجهني',
      baseUrl: 'https://server13.mp3quran.net/jhn/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 14,
    ),
    ReciterItem(
      id: 'baleela',
      name: 'بندر بليلة',
      baseUrl: 'https://server6.mp3quran.net/balilah/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 15,
    ),
    ReciterItem(
      id: 'ayyub',
      name: 'محمد أيوب',
      baseUrl: 'https://server8.mp3quran.net/ayyub/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 16,
    ),
    ReciterItem(
      id: 'hudhaifi',
      name: 'علي الحذيفي',
      baseUrl: 'https://server9.mp3quran.net/hthfi/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 17,
    ),
    ReciterItem(
      id: 'jibreel',
      name: 'محمد جبريل',
      baseUrl: 'https://server8.mp3quran.net/jbrl/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 18,
    ),
    ReciterItem(
      id: 'rifai',
      name: 'هاني الرفاعي',
      baseUrl: 'https://server8.mp3quran.net/hani/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 19,
    ),
    ReciterItem(
      id: 'shatri',
      name: 'أبو بكر الشاطري',
      baseUrl: 'https://server11.mp3quran.net/shatri/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 20,
    ),
    ReciterItem(
      id: 'basfar',
      name: 'عبد الله بصفر',
      baseUrl: 'https://server6.mp3quran.net/bsfr/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 21,
    ),
    ReciterItem(
      id: 'akhdar',
      name: 'إبراهيم الأخضر',
      baseUrl: 'https://server6.mp3quran.net/akdr/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 22,
    ),
    ReciterItem(
      id: 'luhaidan',
      name: 'محمد اللحيدان',
      baseUrl: 'https://server8.mp3quran.net/lhdan/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 23,
    ),
    ReciterItem(
      id: 'matrood',
      name: 'عبد الله المطرود',
      baseUrl: 'https://server8.mp3quran.net/mtrod/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 24,
    ),
    ReciterItem(
      id: 'soufi',
      name: 'عبد الرشيد صوفي',
      baseUrl: 'https://server16.mp3quran.net/soufi/Rewayat-Hafs-A-n-Assem/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 25,
    ),
    ReciterItem(
      id: 'budair',
      name: 'صلاح البدير',
      baseUrl: 'https://server6.mp3quran.net/s_bud/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 26,
    ),
    ReciterItem(
      id: 'bukhatir',
      name: 'صلاح بو خاطر',
      baseUrl: 'https://server8.mp3quran.net/bu_khtr/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 27,
    ),
    ReciterItem(
      id: 'tunaiji',
      name: 'خليفة الطنيجي',
      baseUrl: 'https://server12.mp3quran.net/tnjy/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 28,
    ),
    ReciterItem(
      id: 'ibrahim_dosari',
      name: 'إبراهيم الدوسري',
      baseUrl: 'https://server10.mp3quran.net/ibrahim_dosri/Rewayat-Hafs-A-n-Assem/',
      riwaya: 'حفص عن عاصم',
      kind: 'مرتل',
      order: 29,
    ),
  ];

  SharedPreferences? _prefs;
  bool _cacheLoaded = false;
  bool _syncing = false;
  DateTime? _lastSyncAt;
  String? _lastSyncError;
  bool _fcmBound = false;

  HomeRemoteConfig _homeConfig = const HomeRemoteConfig();
  HomeRemoteConfig get homeConfig => _homeConfig;

  MemorialRemoteConfig _memorialConfig = const MemorialRemoteConfig();
  MemorialRemoteConfig get memorialConfig => _memorialConfig;

  List<AdhanVoiceItem> _adhanVoices = [...builtInAdhanVoices];
  List<AdhanVoiceItem> get adhanVoices =>
      List.unmodifiable(_adhanVoices.where((v) => v.enabled));
  List<AdhanVoiceItem> get allAdhanVoicesForAdmin =>
      List.unmodifiable(_adhanVoices);

  static const List<RadioStationConfig> builtInRadioStations = [
    RadioStationConfig(
      id: 'cairo_quran',
      name: 'إذاعة القرآن الكريم — القاهرة',
      url: 'https://stream.radiojar.com/8s5u5tpdtwzuv',
      backupUrl: 'https://backup.qurango.net/radio/tarateel',
      category: 'classic',
      subtitle: 'البث المباشر لإذاعة القرآن الكريم من القاهرة',
      order: 0,
    ),
    RadioStationConfig(
      id: 'khashia',
      name: 'إذاعة تلاوات خاشعة ومؤثرة',
      url: 'https://backup.qurango.net/radio/salma',
      category: 'general',
      subtitle: 'باقة مختارة من التلاوات الخاشعة على مدار الساعة',
      order: 1,
    ),
    RadioStationConfig(
      id: 'abdulbasit_mojawwad',
      name: 'الشيخ عبد الباسط عبد الصمد (المجود)',
      url: 'https://backup.qurango.net/radio/abdulbasit_abdulsamad_mojawwad',
      backupUrl: 'https://backup.qurango.net/radio/abdulbasit_abdulsamad',
      category: 'classic',
      subtitle: 'تلاوات الزمن الجميل — المصحف المجود',
      order: 2,
    ),
    RadioStationConfig(
      id: 'abdulbasit_murattal',
      name: 'الشيخ عبد الباسط عبد الصمد (المرتل)',
      url: 'https://backup.qurango.net/radio/abdulbasit_abdulsamad',
      category: 'classic',
      subtitle: 'المصحف المرتل — إذاعة متواصلة',
      order: 3,
    ),
    RadioStationConfig(
      id: 'minshawi_radio',
      name: 'الشيخ محمد صديق المنشاوي',
      url: 'https://backup.qurango.net/radio/mohammed_siddiq_alminshawi',
      category: 'classic',
      subtitle: 'من روائع التلاوات الخاشعة — إذاعة متواصلة',
      order: 4,
    ),
    RadioStationConfig(
      id: 'hussary_radio',
      name: 'الشيخ محمود خليل الحصري',
      url: 'https://backup.qurango.net/radio/mahmoud_khalil_alhussary',
      category: 'classic',
      subtitle: 'إذاعة الشيخ الحصري — قراءة متقنة',
      order: 5,
    ),
    RadioStationConfig(
      id: 'banna_mojawwad',
      name: 'الشيخ محمود علي البنا (المجود)',
      url: 'https://backup.qurango.net/radio/mahmoud_ali__albanna_mojawwad',
      category: 'classic',
      subtitle: 'روائع التجويد الكلاسيكي',
      order: 6,
    ),
    RadioStationConfig(
      id: 'tablawi_radio',
      name: 'الشيخ محمد محمود الطبلاوي',
      url: 'https://backup.qurango.net/radio/mohammad_altablaway',
      category: 'classic',
      subtitle: 'من أعلام التلاوة المصرية',
      order: 7,
    ),
    RadioStationConfig(
      id: 'jibreel_radio',
      name: 'الشيخ محمد جبريل',
      url: 'https://backup.qurango.net/radio/mohammed_jibreel',
      category: 'classic',
      subtitle: 'تلاوات وختمات خاشعة',
      order: 8,
    ),
    RadioStationConfig(
      id: 'qatami_radio',
      name: 'الشيخ ناصر القطامي',
      url: 'https://backup.qurango.net/radio/nasser_alqatami',
      category: 'famous',
      subtitle: 'إذاعة الشيخ ناصر القطامي',
      order: 9,
    ),
    RadioStationConfig(
      id: 'dosari_radio',
      name: 'الشيخ ياسر الدوسري',
      url: 'https://backup.qurango.net/radio/yasser_aldosari',
      category: 'famous',
      subtitle: 'إذاعة الشيخ ياسر الدوسري',
      order: 10,
    ),
    RadioStationConfig(
      id: 'sudais_radio',
      name: 'الشيخ عبد الرحمن السديس',
      url: 'https://backup.qurango.net/radio/abdulrahman_alsudaes',
      category: 'famous',
      subtitle: 'إمام الحرم المكي الشريف',
      order: 11,
    ),
    RadioStationConfig(
      id: 'shuraim_radio',
      name: 'الشيخ سعود الشريم',
      url: 'https://backup.qurango.net/radio/saud_alshuraim',
      category: 'famous',
      subtitle: 'تلاوات الحرم المكي',
      order: 12,
    ),
    RadioStationConfig(
      id: 'muaiqly_radio',
      name: 'الشيخ ماهر المعيقلي',
      url: 'https://backup.qurango.net/radio/maher',
      category: 'famous',
      subtitle: 'إذاعة الشيخ ماهر المعيقلي',
      order: 13,
    ),
    RadioStationConfig(
      id: 'ajmy_radio',
      name: 'الشيخ أحمد بن علي العجمي',
      url: 'https://backup.qurango.net/radio/ahmad_alajmy',
      category: 'famous',
      subtitle: 'إذاعة الشيخ أحمد العجمي',
      order: 14,
    ),
    RadioStationConfig(
      id: 'afasy_radio',
      name: 'الشيخ مشاري راشد العفاسي',
      url: 'https://backup.qurango.net/radio/mishary_alafasi',
      category: 'famous',
      subtitle: 'إذاعة الشيخ مشاري العفاسي',
      order: 15,
    ),
    RadioStationConfig(
      id: 'ghamdi_radio',
      name: 'الشيخ سعد الغامدي',
      url: 'https://backup.qurango.net/radio/saad_alghamdi',
      category: 'famous',
      subtitle: 'إذاعة الشيخ سعد الغامدي',
      order: 16,
    ),
  ];

  List<ReciterItem> _reciters = [...builtInReciters];
  List<ReciterItem> get reciters =>
      List.unmodifiable(_reciters.where((r) => r.enabled));
  List<ReciterItem> get allRecitersForAdmin => List.unmodifiable(_reciters);

  List<RadioStationConfig> _radioStations = [...builtInRadioStations];
  List<RadioStationConfig> get radioStations =>
      List.unmodifiable(_radioStations.where((r) => r.enabled));
  List<RadioStationConfig> get allRadioStationsForAdmin =>
      List.unmodifiable(_radioStations);

  List<InAppNoticeItem> _inbox = [];
  List<InAppNoticeItem> get inbox => List.unmodifiable(_inbox);
  int get unreadInboxCount => _inbox.where((n) => !n.read).length;

  MaintenanceConfig _maintenance = const MaintenanceConfig();
  MaintenanceConfig get maintenance => _maintenance;

  AppReleaseConfig _release = const AppReleaseConfig();
  AppReleaseConfig get release => _release;

  Map<String, dynamic> _prayerPolicy = {};
  Map<String, dynamic> get prayerPolicy => Map.unmodifiable(_prayerPolicy);

  Map<String, dynamic> _tasbihConfig = {};
  Map<String, dynamic> get tasbihConfig => Map.unmodifiable(_tasbihConfig);

  Map<String, dynamic> _hisnMeta = {};
  Map<String, dynamic> get hisnMeta => Map.unmodifiable(_hisnMeta);

  Map<String, dynamic> _contactConfig = {};
  Map<String, dynamic> get contactConfig => Map.unmodifiable(_contactConfig);

  bool get isSyncing => _syncing;
  DateTime? get lastSyncAt => _lastSyncAt;
  String? get lastSyncError => _lastSyncError;

  final Map<String, double> _downloadProgress = {};
  double? downloadProgressFor(String id) => _downloadProgress[id];

  /// Callback invoked when user taps a push notification requiring deep link.
  void Function(String route, String? targetId)? onDeepLink;

  Future<void> loadCached({SharedPreferences? overridePrefs}) async {
    if (_cacheLoaded && overridePrefs == null) return;
    final p = overridePrefs ?? await SharedPreferences.getInstance();
    _prefs = p;

    _homeConfig = _decodeObj(
      p.getString('cloud_home_config_v1'),
      HomeRemoteConfig.fromJson,
      const HomeRemoteConfig(),
    );
    _memorialConfig = _decodeObj(
      p.getString('cloud_memorial_config_v1'),
      MemorialRemoteConfig.fromJson,
      const MemorialRemoteConfig(),
    );
    _maintenance = _decodeObj(
      p.getString('cloud_maintenance_v1'),
      MaintenanceConfig.fromJson,
      const MaintenanceConfig(),
    );
    _release = _decodeObj(
      p.getString('cloud_release_v1'),
      AppReleaseConfig.fromJson,
      const AppReleaseConfig(),
    );

    final voicesRaw = p.getString('cloud_adhan_voices_v1');
    if (voicesRaw != null && voicesRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(voicesRaw) as List;
        _adhanVoices = _mergeVoices(
          decoded
              .whereType<Map>()
              .map((e) => AdhanVoiceItem.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
        );
      } catch (_) {}
    }

    final recitersRaw = p.getString('cloud_reciters_v1');
    if (recitersRaw != null && recitersRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(recitersRaw) as List;
        _reciters = _mergeReciters(
          decoded
              .whereType<Map>()
              .map((e) => ReciterItem.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
        );
      } catch (_) {}
    }

    final radiosRaw = p.getString('cloud_radio_stations_v1');
    if (radiosRaw != null && radiosRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(radiosRaw) as List;
        _radioStations = _mergeRadios(
          decoded
              .whereType<Map>()
              .map((e) =>
                  RadioStationConfig.fromJson(Map<String, dynamic>.from(e)))
              .toList(),
        );
      } catch (_) {}
    }

    final inboxRaw = p.getString('athr_inbox_v1');
    if (inboxRaw != null && inboxRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(inboxRaw) as List;
        _inbox = decoded
            .whereType<Map>()
            .map((e) => InAppNoticeItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } catch (_) {}
    }

    _prayerPolicy = _decodeMap(p.getString('cloud_prayer_policy_v1'));
    _tasbihConfig = _decodeMap(p.getString('cloud_tasbih_config_v1'));
    _hisnMeta = _decodeMap(p.getString('cloud_hisn_meta_v1'));
    _contactConfig = _decodeMap(p.getString('cloud_contact_config_v1'));
    final lastIso = p.getString('cloud_last_sync_at');
    _lastSyncAt = lastIso != null ? DateTime.tryParse(lastIso) : null;

    _cacheLoaded = true;
    notifyListeners();
    await _syncNativeAudioMap();
  }

  /// Fetches updated config from Firebase & Remote Config without blocking UI
  /// or failing if offline.
  Future<void> syncFromCloud({bool force = false}) async {
    if (_syncing) return;
    if (!force &&
        _lastSyncAt != null &&
        DateTime.now().difference(_lastSyncAt!) < const Duration(minutes: 5)) {
      return;
    }
    _syncing = true;
    _lastSyncError = null;
    notifyListeners();

    try {
      await loadCached();
      final err = KhatmaService.instance == null
          ? await KhatmaService.initialize()
          : null;
      if (err != null) {
        _lastSyncError = err;
        return;
      }

      await _initAnalyticsAndRemoteConfig();
      await _bindFcmAndRegisterDevice();

      final db = FirebaseFirestore.instance;
      final docs = await Future.wait([
        _safeGet(db.collection('content').doc('home_layout')),
        _safeGet(db.collection('content').doc('memorial_config')),
        _safeGet(db.collection('content').doc('adhan_voices')),
        _safeGet(db.collection('content').doc('reciters')),
        _safeGet(db.collection('content').doc('prayer_policy')),
        _safeGet(db.collection('content').doc('maintenance')),
        _safeGet(db.collection('content').doc('app_releases')),
        _safeGet(db.collection('content').doc('tasbih_config')),
        _safeGet(db.collection('content').doc('hisn_meta')),
        _safeGet(db.collection('settings').doc('contact')),
        _safeGet(db.collection('content').doc('radio_stations')),
      ]);

      final p = _prefs ?? await SharedPreferences.getInstance();

      if (docs[0]?.data() != null && docs[0]!.data()!['published'] == true) {
        _homeConfig = HomeRemoteConfig.fromJson(docs[0]!.data()!);
        await p.setString('cloud_home_config_v1', jsonEncode(_homeConfig.toJson()));
      }

      if (docs[1]?.data() != null && docs[1]!.data()!['published'] != false) {
        final merged = MemorialRemoteConfig.fromJson({
          ...docs[1]!.data()!,
          if (_memorialConfig.localPhotoPath != null)
            'localPhotoPath': _memorialConfig.localPhotoPath,
        });
        _memorialConfig = merged;
        await p.setString(
          'cloud_memorial_config_v1',
          jsonEncode(_memorialConfig.toJson()),
        );
        if (merged.photoUrl.startsWith('https://')) {
          _cacheMemorialPhoto(merged.photoUrl);
        }
      }

      if (docs[2]?.data() != null && docs[2]!.data()!['published'] != false) {
        final rawVoices = (docs[2]!.data()!['voices'] as List?) ?? [];
        final parsed = rawVoices
            .whereType<Map>()
            .map((e) => AdhanVoiceItem.fromJson(Map<String, dynamic>.from(e)))
            .where((v) => v.id.isNotEmpty)
            .toList();
        _adhanVoices = _mergeVoices(parsed);
        await p.setString(
          'cloud_adhan_voices_v1',
          jsonEncode(_adhanVoices.map((v) => v.toJson()).toList()),
        );
      }

      if (docs[3]?.data() != null && docs[3]!.data()!['published'] != false) {
        final rawRec = (docs[3]!.data()!['items'] as List?) ?? [];
        final parsed = rawRec
            .whereType<Map>()
            .map((e) => ReciterItem.fromJson(Map<String, dynamic>.from(e)))
            .where((r) => r.id.isNotEmpty && r.baseUrl.isNotEmpty)
            .toList();
        _reciters = _mergeReciters(parsed);
        await p.setString(
          'cloud_reciters_v1',
          jsonEncode(_reciters.map((r) => r.toJson()).toList()),
        );
      }

      if (docs.length > 10 &&
          docs[10]?.data() != null &&
          docs[10]!.data()!['published'] != false) {
        final rawRad = (docs[10]!.data()!['items'] as List?) ?? [];
        final parsed = rawRad
            .whereType<Map>()
            .map((e) =>
                RadioStationConfig.fromJson(Map<String, dynamic>.from(e)))
            .where((r) => r.id.isNotEmpty && r.url.isNotEmpty)
            .toList();
        _radioStations = _mergeRadios(parsed);
        await p.setString(
          'cloud_radio_stations_v1',
          jsonEncode(_radioStations.map((r) => r.toJson()).toList()),
        );
      }

      if (docs[4]?.data() != null) {
        _prayerPolicy = docs[4]!.data()!;
        await p.setString(
          'cloud_prayer_policy_v1',
          jsonEncode(_sanitizeJsonMap(_prayerPolicy)),
        );
      }

      if (docs[5]?.data() != null && docs[5]!.data()!['published'] == true) {
        _maintenance = MaintenanceConfig.fromJson(docs[5]!.data()!);
        await p.setString(
          'cloud_maintenance_v1',
          jsonEncode(_maintenance.toJson()),
        );
      }

      if (docs[6]?.data() != null && docs[6]!.data()!['published'] == true) {
        _release = AppReleaseConfig.fromJson(docs[6]!.data()!);
        await p.setString('cloud_release_v1', jsonEncode(_release.toJson()));
      }

      if (docs[7]?.data() != null && docs[7]!.data()!['published'] == true) {
        _tasbihConfig = docs[7]!.data()!;
        await p.setString(
          'cloud_tasbih_config_v1',
          jsonEncode(_sanitizeJsonMap(_tasbihConfig)),
        );
      }

      if (docs[8]?.data() != null && docs[8]!.data()!['published'] == true) {
        _hisnMeta = docs[8]!.data()!;
        await p.setString(
          'cloud_hisn_meta_v1',
          jsonEncode(_sanitizeJsonMap(_hisnMeta)),
        );
      }

      if (docs[9]?.data() != null && docs[9]!.data()!['public'] == true) {
        _contactConfig = docs[9]!.data()!;
        await p.setString(
          'cloud_contact_config_v1',
          jsonEncode(_sanitizeJsonMap(_contactConfig)),
        );
      }

      _lastSyncAt = DateTime.now();
      await p.setString('cloud_last_sync_at', _lastSyncAt!.toIso8601String());
      await _syncNativeAudioMap();
      // Trigger Smart Background Audio Sync silently for autoDownload Adhan voices
      syncAutoDownloadAdhanVoices();
    } catch (e) {
      _lastSyncError = '$e';
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _safeGet(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      return await ref.get();
    } catch (_) {
      return null;
    }
  }

  Future<void> _initAnalyticsAndRemoteConfig() async {
    if (kIsWeb) return;
    try {
      await FirebaseAnalytics.instance.setAnalyticsCollectionEnabled(true);
    } catch (_) {}
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: const Duration(hours: 2),
        ),
      );
      await rc.setDefaults(const {
        'maintenance_enabled': false,
        'maintenance_message': '',
        'latest_version': '1.1.0',
        'min_version': '1.0.0',
        'wifi_only_auto_audio': false,
      });
      await rc.fetchAndActivate();
      if (rc.getBool('maintenance_enabled') && !_maintenance.enabled) {
        _maintenance = MaintenanceConfig(
          enabled: true,
          message: rc.getString('maintenance_message'),
        );
      }
    } catch (_) {}
  }

  Future<void> _bindFcmAndRegisterDevice() async {
    if (!PlatformBridge.isAndroid) return;
    try {
      final messaging = FirebaseMessaging.instance;
      if (!_fcmBound) {
        _fcmBound = true;
        FirebaseMessaging.onMessage.listen((msg) {
          final title = msg.notification?.title ??
              (msg.data['title'] as String? ?? 'أثر لا ينقطع');
          final body = msg.notification?.body ??
              (msg.data['body'] as String? ?? '');
          addInboxNotice(
            InAppNoticeItem(
              id: msg.messageId ?? '${DateTime.now().millisecondsSinceEpoch}',
              title: title,
              body: body,
              createdAt: DateTime.now(),
              route: msg.data['type'] as String?,
              targetId: msg.data['roomId'] as String? ??
                  msg.data['caseId'] as String?,
            ),
          );
          PlatformBridge.sendTestNotification(
            title: title,
            body: body,
            channelId: 'athr_general',
          );
        });
        FirebaseMessaging.onMessageOpenedApp.listen((msg) {
          final route = msg.data['type'] as String? ?? 'general';
          final targetId =
              msg.data['roomId'] as String? ?? msg.data['caseId'] as String?;
          onDeepLink?.call(route, targetId);
        });
        final initial = await messaging.getInitialMessage();
        if (initial != null) {
          final route = initial.data['type'] as String? ?? 'general';
          final targetId = initial.data['roomId'] as String? ??
              initial.data['caseId'] as String?;
          onDeepLink?.call(route, targetId);
        }
        messaging.onTokenRefresh.listen(_saveFcmToken);
      }
      final token = await messaging.getToken();
      if (token != null && token.length > 20) {
        await _saveFcmToken(token);
      }
    } catch (_) {}
  }

  /// Re-registers the current device's FCM token under the active FirebaseAuth UID
  /// (essential after switching from anonymous user to Admin account).
  Future<void> ensureFcmTokenRegistered() async {
    if (!PlatformBridge.isAndroid) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.length > 20) {
        await _saveFcmToken(token);
      }
    } catch (_) {}
  }

  /// Writes FCM device token matching exact live `push_devices/{uid}` schema:
  /// ONLY `{ token, updatedAt }` with `request.time`.
  Future<void> _saveFcmToken(String token) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || token.length <= 20) return;
    try {
      await FirebaseFirestore.instance.collection('push_devices').doc(uid).set({
        'token': token,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> addInboxNotice(InAppNoticeItem item) async {
    _inbox.removeWhere((e) => e.id == item.id);
    _inbox.insert(0, item);
    if (_inbox.length > 60) _inbox = _inbox.sublist(0, 60);
    notifyListeners();
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setString(
      'athr_inbox_v1',
      jsonEncode(_inbox.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> markAllInboxRead() async {
    _inbox = _inbox.map((e) => e.copyWith(read: true)).toList();
    notifyListeners();
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setString(
      'athr_inbox_v1',
      jsonEncode(_inbox.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> markInboxRead(String id) async {
    _inbox = [
      for (final e in _inbox) e.id == id ? e.copyWith(read: true) : e,
    ];
    notifyListeners();
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setString(
      'athr_inbox_v1',
      jsonEncode(_inbox.map((e) => e.toJson()).toList()),
    );
  }

  /// Smart Background Audio Sync: downloads autoDownload Adhan files into permanent
  /// ApplicationSupportDirectory, verifies integrity, replaces older versions atomically,
  /// and notifies native Android alarm player.
  Future<void> syncAutoDownloadAdhanVoices() async {
    final settings = AppSettingsController.instance;
    final pendingTasks = <Map<String, dynamic>>[];
    Directory? adhanDir;
    try {
      final support = await getApplicationSupportDirectory();
      adhanDir = Directory('${support.path}/athr_audio/adhan');
      if (!await adhanDir.exists()) await adhanDir.create(recursive: true);
    } catch (_) {}

    for (final v in _adhanVoices) {
      if (!v.enabled) continue;
      final wanted = v.autoDownload ||
          v.id == settings.muezzinId ||
          v.id == settings.fajrMuezzinId;
      if (!wanted) continue;
      if (v.isCachedOffline && v.localPath!.contains('_v${v.version}.')) {
        continue;
      }
      if (adhanDir != null && v.url.startsWith('https://')) {
        pendingTasks.add({
          'id': v.id,
          'url': v.url,
          'sourceUrl': v.sourceUrl,
          'targetPath': '${adhanDir.path}/${v.id}_v${v.version}.mp3',
          'sha256': v.sha256,
        });
      }
      if (!settings.wifiOnlyAudioDownload ||
          await PlatformBridge.isUnmeteredNetwork()) {
        await downloadAdhanVoice(v.id);
      }
    }

    if (pendingTasks.isNotEmpty) {
      await PlatformBridge.scheduleBackgroundAudioSync(
        tasks: pendingTasks,
        wifiOnly: settings.wifiOnlyAudioDownload,
      );
    }
  }

  Future<String?> downloadAdhanVoice(
    String voiceId, {
    bool silent = true,
  }) async {
    final idx = _adhanVoices.indexWhere((v) => v.id == voiceId);
    if (idx < 0) return null;
    final voice = _adhanVoices[idx];
    final urls = [
      if (voice.url.startsWith('https://')) voice.url,
      if (voice.sourceUrl.startsWith('https://') &&
          voice.sourceUrl != voice.url)
        voice.sourceUrl,
    ];
    if (urls.isEmpty) return null;

    _downloadProgress[voiceId] = 0.05;
    notifyListeners();

    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/athr_audio/adhan');
      if (!await dir.exists()) await dir.create(recursive: true);

      final target = File('${dir.path}/${voice.id}_v${voice.version}.mp3');
      if (await target.exists() && await target.length() > 10000) {
        _adhanVoices[idx] = voice.copyWith(localPath: target.path);
        await _persistVoicesAndNative();
        _downloadProgress.remove(voiceId);
        notifyListeners();
        return target.path;
      }

      for (final url in urls) {
        try {
          final tmp = File('${target.path}.tmp');
          final req = http.Request('GET', Uri.parse(url));
          final res = await http.Client().send(req).timeout(
                const Duration(seconds: 40),
              );
          if (res.statusCode < 200 || res.statusCode >= 300) continue;

          final total = res.contentLength ?? 0;
          var received = 0;
          final sink = tmp.openWrite();
          await for (final chunk in res.stream) {
            sink.add(chunk);
            received += chunk.length;
            if (total > 0) {
              _downloadProgress[voiceId] = (received / total).clamp(0.05, 0.99);
              notifyListeners();
            }
          }
          await sink.flush();
          await sink.close();

          if (await tmp.length() < 8000) {
            await tmp.delete();
            continue;
          }

          if (voice.sha256.isNotEmpty) {
            final digest = await sha256.bind(tmp.openRead()).first;
            if (digest.toString().toLowerCase() !=
                voice.sha256.trim().toLowerCase()) {
              await tmp.delete();
              continue;
            }
          }

          if (await target.exists()) await target.delete();
          await tmp.rename(target.path);

          // Safely remove older versions ONLY after new version succeeds cleanly
          await for (final entity in dir.list()) {
            if (entity is File &&
                entity.path.contains('${voice.id}_v') &&
                entity.path != target.path) {
              try {
                await entity.delete();
              } catch (_) {}
            }
          }

          _adhanVoices[idx] = voice.copyWith(
            localPath: target.path,
            sizeBytes: await target.length(),
          );
          await _persistVoicesAndNative();
          _downloadProgress.remove(voiceId);
          notifyListeners();
          return target.path;
        } catch (_) {
          continue;
        }
      }
    } catch (_) {
    } finally {
      _downloadProgress.remove(voiceId);
      notifyListeners();
    }
    return null;
  }

  Future<void> deleteLocalAdhanVoice(String voiceId) async {
    final idx = _adhanVoices.indexWhere((v) => v.id == voiceId);
    if (idx < 0) return;
    final path = _adhanVoices[idx].localPath;
    if (path != null) {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
    _adhanVoices[idx] = AdhanVoiceItem(
      id: _adhanVoices[idx].id,
      name: _adhanVoices[idx].name,
      url: _adhanVoices[idx].url,
      sourceUrl: _adhanVoices[idx].sourceUrl,
      fajrUrl: _adhanVoices[idx].fajrUrl,
      shortUrl: _adhanVoices[idx].shortUrl,
      sha256: _adhanVoices[idx].sha256,
      sizeBytes: _adhanVoices[idx].sizeBytes,
      durationSec: _adhanVoices[idx].durationSec,
      version: _adhanVoices[idx].version,
      autoDownload: _adhanVoices[idx].autoDownload,
      isDefault: _adhanVoices[idx].isDefault,
      enabled: _adhanVoices[idx].enabled,
      order: _adhanVoices[idx].order,
      attribution: _adhanVoices[idx].attribution,
      localPath: null,
    );
    await _persistVoicesAndNative();
    notifyListeners();
  }

  String? localAdhanPathFor(String muezzinId) {
    for (final v in _adhanVoices) {
      if (v.id == muezzinId && v.localPath != null) {
        if (File(v.localPath!).existsSync()) return v.localPath;
      }
    }
    return null;
  }

  Future<void> _cacheMemorialPhoto(String url) async {
    try {
      final support = await getApplicationSupportDirectory();
      final dir = Directory('${support.path}/athr_media');
      if (!await dir.exists()) await dir.create(recursive: true);
      final target = File('${dir.path}/memorial_portrait.jpg');
      final tmp = File('${target.path}.tmp');
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200 || res.bodyBytes.length < 2000) return;
      await tmp.writeAsBytes(res.bodyBytes);
      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
      _memorialConfig = MemorialRemoteConfig(
        enabled: _memorialConfig.enabled,
        showHomeCard: _memorialConfig.showHomeCard,
        title: _memorialConfig.title,
        subtitle: _memorialConfig.subtitle,
        charityLine: _memorialConfig.charityLine,
        name: _memorialConfig.name,
        prayer: _memorialConfig.prayer,
        homePrayer: _memorialConfig.homePrayer,
        heartButtonText: _memorialConfig.heartButtonText,
        enterButtonText: _memorialConfig.enterButtonText,
        showHeart: _memorialConfig.showHeart,
        heartTapTarget: _memorialConfig.heartTapTarget,
        showPhoto: _memorialConfig.showPhoto,
        photoUrl: _memorialConfig.photoUrl,
        localPhotoPath: target.path,
        extraPrayers: _memorialConfig.extraPrayers,
      );
      final p = _prefs ?? await SharedPreferences.getInstance();
      await p.setString(
        'cloud_memorial_config_v1',
        jsonEncode(_memorialConfig.toJson()),
      );
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _persistVoicesAndNative() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setString(
      'cloud_adhan_voices_v1',
      jsonEncode(_adhanVoices.map((v) => v.toJson()).toList()),
    );
    await _syncNativeAudioMap();
  }

  Future<void> _syncNativeAudioMap() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    final map = <String, String>{};
    for (final v in _adhanVoices) {
      if (v.localPath != null && File(v.localPath!).existsSync()) {
        map[v.id] = v.localPath!;
      }
    }
    await p.setString('adhan_local_paths_v1', jsonEncode(map));
  }

  List<AdhanVoiceItem> _mergeVoices(List<AdhanVoiceItem> remote) {
    final byId = <String, AdhanVoiceItem>{
      for (final b in builtInAdhanVoices) b.id: b,
    };
    for (final prev in _adhanVoices) {
      if (prev.localPath != null && byId.containsKey(prev.id)) {
        byId[prev.id] = byId[prev.id]!.copyWith(localPath: prev.localPath);
      }
    }
    for (final r in remote) {
      final existing = byId[r.id];
      final keptPath = existing?.localPath != null &&
              File(existing!.localPath!).existsSync() &&
              existing.version == r.version
          ? existing.localPath
          : r.localPath;
      byId[r.id] = r.copyWith(localPath: keptPath ?? existing?.localPath);
    }
    final list = byId.values.toList()..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  List<ReciterItem> _mergeReciters(List<ReciterItem> remote) {
    final byId = <String, ReciterItem>{
      for (final b in builtInReciters) b.id: b,
    };
    for (final r in remote) {
      byId[r.id] = r;
    }
    final list = byId.values.toList()..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  List<RadioStationConfig> _mergeRadios(List<RadioStationConfig> remote) {
    final byId = <String, RadioStationConfig>{
      for (final b in builtInRadioStations) b.id: b,
    };
    for (final r in remote) {
      byId[r.id] = r;
    }
    final list = byId.values.toList()..sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  T _decodeObj<T>(
    String? raw,
    T Function(Map<String, dynamic>) parser,
    T fallback,
  ) {
    if (raw == null || raw.isEmpty) return fallback;
    try {
      return parser(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return fallback;
    }
  }

  Map<String, dynamic> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return {};
    }
  }

  Map<String, dynamic> _sanitizeJsonMap(Map<String, dynamic> input) {
    final out = <String, dynamic>{};
    for (final entry in input.entries) {
      final v = entry.value;
      if (v is Timestamp) {
        out[entry.key] = v.toDate().toIso8601String();
      } else if (v is Map<String, dynamic>) {
        out[entry.key] = _sanitizeJsonMap(v);
      } else if (v is List) {
        out[entry.key] = v.map((item) {
          if (item is Timestamp) return item.toDate().toIso8601String();
          if (item is Map<String, dynamic>) return _sanitizeJsonMap(item);
          return item;
        }).toList();
      } else {
        out[entry.key] = v;
      }
    }
    return out;
  }
}
