import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'admin.dart';
import 'admin_app_controls.dart';
import 'contact.dart';
import 'daily_wird.dart';
import 'memorial.dart';
import 'notifications.dart';
import 'prayer.dart';

class AppSettingsPage extends StatelessWidget {
  const AppSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsController.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              _sectionTitle(context, 'المظهر والقراءة'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.palette_outlined),
                      title: const Text('مظهر التطبيق'),
                      trailing: DropdownButton<ThemeMode>(
                        value: settings.themeMode,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: ThemeMode.light, child: Text('فاتح')),
                          DropdownMenuItem(value: ThemeMode.dark, child: Text('داكن')),
                          DropdownMenuItem(value: ThemeMode.system, child: Text('النظام')),
                        ],
                        onChanged: (m) {
                          if (m != null) settings.setThemeMode(m);
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.format_size_rounded),
                          const SizedBox(width: 14),
                          const Expanded(child: Text('حجم خط الواجهة')),
                          Text('${(settings.fontScale * 100).round()}%'),
                        ],
                      ),
                    ),
                    Slider(
                      value: settings.fontScale,
                      min: 0.90,
                      max: 1.25,
                      divisions: 7,
                      onChanged: settings.setFontScale,
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.accessibility_new_rounded),
                      title: const Text('تقليل الحركات والانتقالات'),
                      value: settings.reduceMotion,
                      onChanged: settings.setReduceMotion,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              _sectionTitle(context, 'القرآن والعبادات والتنبيهات'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.auto_stories_outlined),
                      title: const Text('نمط ورق المصحف الافتراضي'),
                      trailing: DropdownButton<String>(
                        value: settings.mushafPaper,
                        underline: const SizedBox.shrink(),
                        items: const [
                          DropdownMenuItem(value: 'cream', child: Text('كريمي مريح')),
                          DropdownMenuItem(value: 'white', child: Text('ورق أبيض')),
                          DropdownMenuItem(value: 'night', child: Text('وضع ليلي')),
                        ],
                        onChanged: (v) {
                          if (v != null) settings.setMushafPaper(v);
                        },
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.track_changes_rounded),
                      title: const Text('إعدادات الورد اليومي'),
                      subtitle: Text('الهدف الحالي: ${settings.wirdGoalPages} صفحات'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const DailyWirdPage()),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.notifications_active_outlined),
                      title: const Text('إعدادات الأذان والتنبيهات'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const NotificationsHubPage(initialTab: 1),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.health_and_safety_outlined),
                      title: const Text('جاهزية التنبيهات والأذان'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const NotificationsHubPage(initialTab: 2),
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.location_on_outlined),
                      title: const Text('الموقع ومواقيت الصلاة'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const PrayerPage()),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.tune_rounded),
                      title: const Text('إعدادات حساب المواقيت'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const PrayerCalculationSettingsPage(),
                        ),
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.wifi_rounded),
                      title: const Text('تحميل الصوتيات على Wi-Fi فقط'),
                      subtitle: const Text('يحافظ على باقة بيانات الهاتف'),
                      value: settings.wifiOnlyAudioDownload,
                      onChanged: settings.setWifiOnlyAudioDownload,
                    ),
                    ListTile(
                      leading: const Icon(Icons.calendar_today_outlined),
                      title: const Text('تعديل التاريخ الهجري'),
                      trailing: DropdownButton<int>(
                        value: settings.hijriAdjustment,
                        underline: const SizedBox.shrink(),
                        items: const [-2, -1, 0, 1, 2]
                            .map(
                              (d) => DropdownMenuItem(
                                value: d,
                                child: Text('${d >= 0 ? '+$d' : '$d'} يوم'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) settings.setHijriAdjustment(v);
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              _sectionTitle(context, 'التفاعل والشاشة التذكارية'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      secondary: const Icon(Icons.vibration_rounded),
                      title: const Text('الاهتزاز التفاعلي اللطيف'),
                      value: settings.hapticsEnabled,
                      onChanged: settings.setHapticsEnabled,
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_up_outlined),
                      title: const Text('الأصوات التفاعلية'),
                      value: settings.soundEnabled,
                      onChanged: settings.setSoundEnabled,
                    ),
                    ListTile(
                      leading: const Icon(Icons.photo_library_outlined),
                      title: const Text('إعادة عرض الشاشة التذكارية الآن'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const MemorialGate(previewOnly: true),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              _sectionTitle(context, 'التطبيق والخصوصية والإدارة'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.share_outlined),
                      title: const Text('مشاركة التطبيق'),
                      onTap: () => PlatformBridge.shareText(
                        'تطبيق أثر لا ينقطع — صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد.',
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.support_agent_rounded),
                      title: const Text('تواصل معنا'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const ContactPage()),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: const Text('سياسة الخصوصية ومعلومات التطبيق'),
                      subtitle: const Text('الإصدار 1.1.0 · صدقة جارية'),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('عن التطبيق والخصوصية'),
                          content: const SingleChildScrollView(
                            child: Text(
                              'تطبيق «أثر لا ينقطع» صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد.\n\n'
                              '• جميع بيانات القراءة والأذكار ومتابعة الصلاة والتسبيح تُحفظ محليًا على جهازك بخصوصية تامة.\n'
                              '• يُستخدم الموقع الجغرافي فقط لحساب مواقيت الصلاة على جهازك ولا يُشارك مع أي طرف ثالث.\n'
                              '• في الختمات الجماعية يُنشأ معرف مجهول عبر Firebase لحفظ تقدمك في الأجزاء المشتركة.',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text('إغلاق'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings_outlined),
                      title: const Text('لوحة الإدارة'),
                      trailing: const Icon(Icons.chevron_left_rounded),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => const AdminPage()),
                      ),
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_outline_rounded,
                        color: AthrPalette.danger,
                      ),
                      title: const Text('إدارة الجلسة وحذف البيانات المحلية'),
                      subtitle: const Text('تسجيل الخروج أو مسح السجلات المحفوظة'),
                      onTap: () => _confirmDataOptions(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 1,
                      color: AthrPalette.gold.withValues(alpha: 0.45),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppRemoteControls.instance.signatureText,
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? AthrPalette.goldLight.withValues(alpha: 0.85)
                            : AthrPalette.petroleum.withValues(alpha: 0.78),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.secondary,
          fontWeight: FontWeight.bold,
          fontSize: 13.5,
        ),
      ),
    );
  }

  Future<void> _confirmDataOptions(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إدارة الحساب والبيانات'),
        content: const Text(
          'يمكنك تسجيل الخروج من جلسة Firebase الحالية أو حذف بيانات التفضيلات والسجلات المحلية من هذا الجهاز.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () async {
              try {
                await FirebaseAuth.instance.signOut();
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) showAthrSnack(context, 'تم تسجيل الخروج');
            },
            child: const Text('تسجيل الخروج'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AthrPalette.danger),
            onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              await AppSettingsController.instance.load(overridePrefs: prefs);
              try {
                await FirebaseAuth.instance.currentUser?.delete();
              } catch (_) {}
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                showAthrSnack(context, 'تم حذف البيانات المحلية وجلسة الحساب');
              }
            },
            child: const Text('حذف البيانات'),
          ),
        ],
      ),
    );
  }
}
