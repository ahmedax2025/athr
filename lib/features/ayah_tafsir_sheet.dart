import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/ayah_pronunciation_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_share_card.dart';
import 'hifz_mode.dart';
import 'quran.dart';

/// Fetches and caches Al-Tafsir Al-Muyassar per verse locally in SharedPreferences.
class TafsirService {
  const TafsirService._();

  static Future<String> fetchMuyassar(int surah, int ayah) async {
    final key = 'tafsir_muyassar_${surah}_$ayah';
    final prefs = await SharedPreferences.getInstance();
    final cached = prefs.getString(key);
    if (cached != null && cached.trim().isNotEmpty) return cached;

    try {
      final uri = Uri.parse(
        'https://api.alquran.cloud/v1/ayah/$surah:$ayah/ar.muyassar',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        final map = jsonDecode(res.body) as Map<String, dynamic>;
        final text = (map['data'] as Map<String, dynamic>?)?['text'] as String?;
        if (text != null && text.trim().isNotEmpty) {
          await prefs.setString(key, text.trim());
          return text.trim();
        }
      }
    } catch (_) {}
    return 'تعذر تحميل التفسير الميسّر حاليًا — تأكد من اتصال الإنترنت (يُحفظ التفسير محليًا تلقائيًا بعد أول قراءة).';
  }
}

/// Opens a luxury sheet listing the verses on [pageNumber] with Muyassar Tafsir,
/// copy, Hifz mode jump, and branded PNG Share Card export.
Future<void> showPageTafsirSheet(
  BuildContext context, {
  required int pageNumber,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PageTafsirSheet(pageNumber: pageNumber),
    );

class _PageTafsirSheet extends StatefulWidget {
  const _PageTafsirSheet({required this.pageNumber});
  final int pageNumber;

  @override
  State<_PageTafsirSheet> createState() => _PageTafsirSheetState();
}

class _PageTafsirSheetState extends State<_PageTafsirSheet> {
  QuranCorpus? _corpus;
  final Map<String, String> _tafsirCache = {};
  final Set<String> _loadingKeys = {};

  @override
  void initState() {
    super.initState();
    QuranCorpus.load().then((c) {
      if (mounted) setState(() => _corpus = c);
    });
  }

  Future<void> _loadTafsir(int surah, int ayah) async {
    final key = '${surah}_$ayah';
    if (_tafsirCache.containsKey(key) || _loadingKeys.contains(key)) return;
    setState(() => _loadingKeys.add(key));
    final text = await TafsirService.fetchMuyassar(surah, ayah);
    if (mounted) {
      setState(() {
        _loadingKeys.remove(key);
        _tafsirCache[key] = text;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final segments = qcf.getPageData(widget.pageNumber);
    final items = <(int surah, int ayah)>[];
    for (final seg in segments) {
      final surah = (seg['surah'] as num).toInt();
      final start = (seg['start'] as num).toInt();
      final end = (seg['end'] as num).toInt();
      for (var a = start; a <= end; a++) {
        items.add((surah, a));
      }
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (ctx, scrollCtrl) => Container(
        decoration: BoxDecoration(
          color: isDark ? AthrPalette.surfaceDark : AthrPalette.paperLight,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AthrPalette.gold.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'آيات وتفسير الصفحة ${widget.pageNumber}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontFamily: 'Amiri',
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  if (items.isNotEmpty)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                HifzModePage(initialSurah: items.first.$1),
                          ),
                        );
                      },
                      icon: const Icon(Icons.school_outlined, size: 18),
                      label: const Text('وضع الحفظ'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _corpus == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final (surahNum, ayahNum) = items[i];
                        final surah = _corpus!.surahs[surahNum - 1];
                        final verse = _corpus!.verses[surahNum - 1][ayahNum - 1];
                        final key = '${surahNum}_$ayahNum';
                        final tafsir = _tafsirCache[key];
                        final isLoading = _loadingKeys.contains(key);

                        return SatinCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AthrPalette.petroleumDeep,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      'سورة ${surah.name} · آية $ayahNum',
                                      style: const TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  AnimatedBuilder(
                                    animation: AyahPronunciationPlayer.instance,
                                    builder: (_, _) {
                                      final p = AyahPronunciationPlayer.instance;
                                      final playingThis =
                                          p.activeKey == key && p.isPlaying;
                                      return IconButton(
                                        tooltip: 'استمع لنطق الآية',
                                        icon: Icon(
                                          playingThis
                                              ? Icons.pause_circle_filled_rounded
                                              : Icons.volume_up_rounded,
                                          size: 20,
                                          color: playingThis
                                              ? AthrPalette.gold
                                              : null,
                                        ),
                                        onPressed: () =>
                                            p.playVerse(surahNum, ayahNum),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'نسخ الآية',
                                    icon: const Icon(
                                      Icons.copy_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(
                                          text:
                                              '${verse.text} (${surah.name}: $ayahNum)',
                                        ),
                                      );
                                      if (context.mounted) {
                                        showAthrSnack(context, 'تم نسخ الآية');
                                      }
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'مشاركة كبطاقة فاخرة',
                                    icon: const Icon(
                                      Icons.share_rounded,
                                      size: 18,
                                    ),
                                    onPressed: () => showAthrShareCardSheet(
                                      context,
                                      heading: 'سورة ${surah.name}',
                                      body: verse.text,
                                      reference:
                                          'سورة ${surah.name} · الآية $ayahNum',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                verse.text,
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 21,
                                  height: 1.8,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (tafsir != null)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AthrPalette.elevatedDark
                                        : AthrPalette.sandCard,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'التفسير الميسّر:',
                                        style: TextStyle(
                                          color: AthrPalette.goldDark,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        tafsir,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(height: 1.65),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: TextButton.icon(
                                    onPressed: isLoading
                                        ? null
                                        : () => _loadTafsir(surahNum, ayahNum),
                                    icon: isLoading
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.menu_book_outlined,
                                            size: 17,
                                          ),
                                    label: const Text('عرض التفسير الميسّر'),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
