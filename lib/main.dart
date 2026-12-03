import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'core/services/cloud_sync_service.dart';
import 'core/services/preferences_service.dart';
import 'core/theme/athr_theme.dart';
import 'features/charity.dart';
import 'features/khatma.dart';
import 'features/memorial.dart';
import 'features/mushaf_reader.dart';
import 'features/notifications.dart';
import 'features/prayer.dart';

export 'features/home.dart' show HomePage;
export 'features/memorial.dart' show MemorialGate;
export 'features/settings.dart' show AppSettingsPage;
export 'features/tasbih.dart' show TasbihPage;

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Handled by Android system tray notification; local inbox sync runs on resume.
}

final GlobalKey<NavigatorState> athrNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (_) {}
  runApp(const AthrApp());
}

class AthrApp extends StatefulWidget {
  const AthrApp({super.key});

  @override
  State<AthrApp> createState() => _AthrAppState();
}

class _AthrAppState extends State<AthrApp> with WidgetsBindingObserver {
  final settings = AppSettingsController.instance;
  final cloud = AthrCloudSync.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cloud.onDeepLink = _handleDeepLink;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await settings.load();
    await cloud.loadCached();
    await cloud.syncFromCloud();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      cloud.syncFromCloud();
    }
  }

  void _handleDeepLink(String route, String? targetId) {
    final nav = athrNavigatorKey.currentState;
    if (nav == null) return;
    switch (route) {
      case 'khatma':
      case 'khatma_reminder':
      case 'khatma_transfer':
        if (targetId != null && targetId.isNotEmpty) {
          nav.push(
            MaterialPageRoute<void>(
              builder: (_) => KhatmaDetail(code: targetId),
            ),
          );
        } else {
          nav.push(MaterialPageRoute<void>(builder: (_) => const KhatmaPage()));
        }
      case 'charity':
      case 'case':
        nav.push(MaterialPageRoute<void>(builder: (_) => const CharityPage()));
      case 'quran':
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => const MushafReader(resume: true),
          ),
        );
      case 'prayer':
        nav.push(MaterialPageRoute<void>(builder: (_) => const PrayerPage()));
      default:
        nav.push(
          MaterialPageRoute<void>(builder: (_) => const NotificationsHubPage()),
        );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([settings, cloud]),
      builder: (context, _) => MaterialApp(
        navigatorKey: athrNavigatorKey,
        title: 'أثر لا ينقطع',
        debugShowCheckedModeBanner: false,
        themeMode: settings.themeMode,
        theme: AthrTheme.light(fontScale: settings.fontScale),
        darkTheme: AthrTheme.dark(fontScale: settings.fontScale),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: const MemorialGate(),
      ),
    );
  }
}
