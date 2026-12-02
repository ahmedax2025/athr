import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/platform_bridge.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';

class ContactPage extends StatefulWidget {
  const ContactPage({super.key});

  @override
  State<ContactPage> createState() => _ContactPageState();
}

class _ContactPageState extends State<ContactPage> {
  bool _loading = true;
  Map<String, dynamic>? _remoteContact;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (KhatmaService.instance == null) {
        await KhatmaService.initialize();
      }
      final service = KhatmaService.instance;
      if (service != null) {
        final doc = await service.db.collection('settings').doc('contact').get();
        if (doc.exists && (doc.data()?['public'] == true)) {
          _remoteContact = doc.data();
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final email = _remoteContact?['email'] as String?;
    final whatsapp = _remoteContact?['whatsapp'] as String?;
    final note = _remoteContact?['note'] as String?;

    return Scaffold(
      appBar: AppBar(title: const Text('تواصل معنا')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const HeaderCrestEmblem(size: 50),
                  const SizedBox(height: 8),
                  const Text(
                    'أثر لا ينقطع',
                    style: TextStyle(
                      color: AthrPalette.goldLight,
                      fontFamily: 'Amiri',
                      fontSize: 25,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    note ??
                        'تطبيق صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد. نسعد باقتراحاتكم وملاحظاتكم لتطوير التطبيق وخدمة القرآن الكريم.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AthrPalette.inkDark,
                      fontSize: 13.5,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading) const LinearProgressIndicator(),
            if (whatsapp != null && whatsapp.isNotEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.chat_outlined,
                      color: AthrPalette.success),
                  title: const Text('التواصل عبر واتساب'),
                  subtitle: Text(whatsapp),
                  onTap: () => launchUrl(
                    Uri.parse('https://wa.me/${whatsapp.replaceAll(RegExp(r'[^0-9]'), '')}'),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
            if (email != null && email.isNotEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: const Text('البريد الإلكتروني الرسمي'),
                  subtitle: Text(email),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: email));
                      if (context.mounted) {
                        showAthrSnack(context, 'تم نسخ البريد الإلكتروني');
                      }
                    },
                  ),
                  onTap: () => launchUrl(Uri.parse('mailto:$email')),
                ),
              ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.share_outlined),
                title: const Text('مشاركة التطبيق كصدقة جارية'),
                subtitle: const Text(
                  'شارك التطبيق مع أهلك وأصدقائك ليكون في ميزان الحسنات',
                ),
                onTap: () => PlatformBridge.shareText(
                  'تطبيق أثر لا ينقطع — صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد.\nقرآن كريم، حصن المسلم، مواقيت الصلاة، وختمات جماعية.',
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.code_rounded),
                title: const Text('صفحة المشروع والمصدر'),
                subtitle: const Text('github.com/ahmedax2025/athr'),
                onTap: () => launchUrl(
                  Uri.parse('https://github.com/ahmedax2025/athr'),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
