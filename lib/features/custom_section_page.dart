import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

/// Renders any dynamic section created from Super Panel (e.g. Ramadan sections)
/// along with its inner items/cards.
class CustomSectionPage extends StatelessWidget {
  const CustomSectionPage({super.key, required this.section});

  final HomeSectionConfig section;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(title: Text(section.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          if (section.subtitle.isNotEmpty ||
              (section.body != null && section.body!.isNotEmpty) ||
              (section.externalUrl != null &&
                  section.externalUrl!.startsWith('https://')))
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title,
                    style: const TextStyle(
                      color: AthrPalette.goldLight,
                      fontFamily: 'Amiri',
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (section.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      section.subtitle,
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.85),
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (section.body != null && section.body!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      section.body!,
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                  ],
                  if (section.externalUrl != null &&
                      section.externalUrl!.startsWith('https://')) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AthrPalette.gold,
                        foregroundColor: AthrPalette.petroleumDeep,
                      ),
                      onPressed: () => launchUrl(
                        Uri.parse(section.externalUrl!),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('فتح الرابط'),
                    ),
                  ],
                ],
              ),
            ),
          if (section.items.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final item in section.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SatinCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if ((item['title'] ?? '').isNotEmpty)
                        Text(
                          item['title']!,
                          style: TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: isDark
                                ? AthrPalette.goldLight
                                : AthrPalette.petroleumDeep,
                          ),
                        ),
                      if ((item['body'] ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          item['body']!,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.65,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () {
                              final txt = [
                                item['title'] ?? '',
                                item['body'] ?? '',
                              ].where((s) => s.isNotEmpty).join('\n');
                              Clipboard.setData(ClipboardData(text: txt));
                              showAthrSnack(context, 'تم النسخ');
                            },
                            icon: const Icon(Icons.copy_rounded, size: 16),
                            label: const Text('نسخ'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () {
                              final txt = [
                                item['title'] ?? '',
                                item['body'] ?? '',
                                '— تطبيق أثر لا ينقطع',
                              ].where((s) => s.isNotEmpty).join('\n');
                              PlatformBridge.shareText(txt);
                            },
                            icon: const Icon(Icons.share_rounded, size: 16),
                            label: const Text('مشاركة'),
                          ),
                          if ((item['url'] ?? '').startsWith('https://')) ...[
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: () => launchUrl(
                                Uri.parse(item['url']!),
                                mode: LaunchMode.externalApplication,
                              ),
                              child: const Text('فتح'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
          if (section.items.isEmpty &&
              (section.body == null || section.body!.isEmpty))
            const SatinCard(
              padding: EdgeInsets.all(18),
              child: Center(
                child: Text(
                  'سيتم إضافة محتوى هذا القسم قريبًا من لوحة الإدارة.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
