import 'package:flutter/material.dart';
import 'core/services/preferences_service.dart';
import 'core/theme/athr_theme.dart';
import 'features/memorial.dart';

export 'features/home.dart' show HomePage;
export 'features/memorial.dart' show MemorialGate;
export 'features/settings.dart' show AppSettingsPage;
export 'features/tasbih.dart' show TasbihPage;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AthrApp());
}

class AthrApp extends StatefulWidget {
  const AthrApp({super.key});

  @override
  State<AthrApp> createState() => _AthrAppState();
}

class _AthrAppState extends State<AthrApp> {
  final settings = AppSettingsController.instance;

  @override
  void initState() {
    super.initState();
    settings.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => MaterialApp(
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
