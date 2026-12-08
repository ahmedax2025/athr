import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../services/platform_bridge.dart';
import '../theme/athr_theme.dart';
import 'athr_components.dart';

enum ShareCardTheme { petroleum, ivory, serenity }

/// Opens a luxury preview & PNG export studio for sharing an Ayah, Dhikr, or Dua
/// as a branded image card via [PlatformBridge.sharePngBytes].
Future<void> showAthrShareCardSheet(
  BuildContext context, {
  required String heading,
  required String body,
  required String reference,
  String dedication = 'صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد',
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AthrShareCardSheet(
        heading: heading,
        body: body,
        reference: reference,
        dedication: dedication,
        isCertificate: false,
      ),
    );

/// Opens a luxury Khatma Completion Certificate sheet ready to share as PNG.
Future<void> showKhatmaCertificateSheet(
  BuildContext context, {
  required String khatmaTitle,
  required String completedDateLabel,
  required int participantsCount,
  String dedication = 'صدقة جارية على روح المغفور له بإذن الله عبدالوكيل عبدالسيد محمد',
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _AthrShareCardSheet(
        heading: 'شهادة إتمام ختمة القرآن الكريم',
        body: 'تمّ بحمد الله وتوفيقه إتمام «$khatmaTitle» كاملةً (30 جزءًا) بمشاركة $participantsCount مشاركًا.\n\n«اللهم اجعل القرآن العظيم ربيع قلوبنا ونور صدورنا، وتقبّله صدقة جارية واجعله نورًا ورحمةً»',
        reference: 'أُتمت بتاريخ $completedDateLabel',
        dedication: dedication,
        isCertificate: true,
      ),
    );

class _AthrShareCardSheet extends StatefulWidget {
  const _AthrShareCardSheet({
    required this.heading,
    required this.body,
    required this.reference,
    required this.dedication,
    required this.isCertificate,
  });

  final String heading;
  final String body;
  final String reference;
  final String dedication;
  final bool isCertificate;

  @override
  State<_AthrShareCardSheet> createState() => _AthrShareCardSheetState();
}

class _AthrShareCardSheetState extends State<_AthrShareCardSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  ShareCardTheme _theme = ShareCardTheme.petroleum;
  bool _exporting = false;

  (Color bg, Color innerBg, Color border, Color text, Color muted) _colors() =>
      switch (_theme) {
        ShareCardTheme.petroleum => (
            AthrPalette.petroleumDeep,
            AthrPalette.petroleum,
            AthrPalette.gold,
            AthrPalette.inkDark,
            AthrPalette.goldLight,
          ),
        ShareCardTheme.ivory => (
            AthrPalette.canvasLight,
            AthrPalette.paperLight,
            AthrPalette.goldDark,
            AthrPalette.inkLight,
            AthrPalette.goldDark,
          ),
        ShareCardTheme.serenity => (
            const Color(0xFF263B49),
            const Color(0xFF334B59),
            const Color(0xFFA9B8BD),
            const Color(0xFFFAF8F3),
            const Color(0xFFE3DFD5),
          ),
      };

  Future<void> _shareAsImage() async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('تعذر تجهيز البطاقة');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('تعذر حفظ الصورة');
      final bytes = data.buffer.asUint8List();
      final shared = await PlatformBridge.sharePngBytes(
        bytes,
        fileName: widget.isCertificate
            ? 'athr_khatma_certificate.png'
            : 'athr_share_card.png',
        text: '${widget.body}\n\n— ${widget.reference}\nتطبيق أثر لا ينقطع',
      );
      if (!shared && mounted) {
        await Clipboard.setData(
          ClipboardData(
            text: '${widget.body}\n\n— ${widget.reference}\nتطبيق أثر لا ينقطع',
          ),
        );
        if (mounted) {
          showAthrSnack(context, 'تم نسخ النص للحافظة للمشاركة');
        }
      }
    } catch (_) {
      if (mounted) {
        await Clipboard.setData(
          ClipboardData(
            text: '${widget.body}\n\n— ${widget.reference}\nتطبيق أثر لا ينقطع',
          ),
        );
        if (mounted) {
          showAthrSnack(context, 'تم نسخ النص للمشاركة');
        }
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final (bg, innerBg, border, text, muted) = _colors();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.only(top: 48),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: BoxDecoration(
          color: isDark ? AthrPalette.surfaceDark : AthrPalette.paperLight,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AthrPalette.gold.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                widget.isCertificate
                    ? 'شهادة إتمام الختمة'
                    : 'استوديو بطاقة المشاركة',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontFamily: 'Amiri',
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 12),
              RepaintBoundary(
                key: _boundaryKey,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),
                    decoration: BoxDecoration(
                      color: innerBg,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: border.withValues(alpha: 0.72),
                        width: 1.3,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              widget.isCertificate
                                  ? Icons.workspace_premium_rounded
                                  : Icons.auto_awesome_rounded,
                              color: muted,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                widget.heading,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: muted,
                                  fontFamily: 'Amiri',
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          widget.body,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: text,
                            fontFamily: 'Amiri',
                            fontSize: widget.isCertificate ? 18 : 22,
                            height: 1.85,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: 90,
                          height: 1,
                          color: border.withValues(alpha: 0.45),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.reference,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.dedication,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: text.withValues(alpha: 0.72),
                            fontSize: 10.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'تطبيق أثر لا ينقطع',
                          style: TextStyle(
                            color: muted.withValues(alpha: 0.85),
                            fontFamily: 'Amiri',
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _themeChip('بترولي ملكي', ShareCardTheme.petroleum),
                  const SizedBox(width: 8),
                  _themeChip('عاجي المدينة', ShareCardTheme.ivory),
                  const SizedBox(width: 8),
                  _themeChip('سكون هادئ', ShareCardTheme.serenity),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _exporting ? null : _shareAsImage,
                      icon: _exporting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.share_rounded),
                      label: Text(
                        _exporting ? 'جارٍ التجهيز...' : 'مشاركة كصورة فاخرة',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _themeChip(String label, ShareCardTheme value) => ChoiceChip(
        label: Text(label),
        selected: _theme == value,
        onSelected: (_) => setState(() => _theme = value),
      );
}
