import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/platform_bridge.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

class QuranCorpus {
  QuranCorpus._();
  static Future<QuranCorpus>? _loading;
  static Future<QuranCorpus> load() => _loading ??= _read();

  late final List<Surah> surahs;
  late final List<List<Verse>> verses;

  static Future<QuranCorpus> _read() async {
    final corpus = QuranCorpus._();
    final metadata =
        jsonDecode(await rootBundle.loadString('assets/quran/surahs.json'))
            as List;
    corpus.surahs = metadata
        .map(
          (e) => Surah(
            (e['id'] as num).toInt(),
            e['name'] as String,
            (e['count'] as num).toInt(),
          ),
        )
        .toList();
    corpus.verses = List.generate(114, (_) => <Verse>[]);
    final raw = await rootBundle.loadString('assets/quran/quran-uthmani.txt');
    for (final line in const LineSplitter().convert(raw)) {
      if (!RegExp(r'^\d+\|\d+\|').hasMatch(line)) continue;
      final parts = line.split('|');
      final surah = int.parse(parts[0]);
      final number = int.parse(parts[1]);
      corpus.verses[surah - 1].add(Verse(number, parts.sublist(2).join('|')));
    }
    if (corpus.verses.fold<int>(0, (sum, v) => sum + v.length) != 6236 ||
        corpus.surahs.length != 114) {
      throw const FormatException('Quran corpus validation failed');
    }
    for (var i = 0; i < 114; i++) {
      if (corpus.verses[i].length != corpus.surahs[i].count) {
        throw FormatException('Surah ${i + 1} verse count mismatch');
      }
    }
    return corpus;
  }
}

class Surah {
  const Surah(this.number, this.name, this.count);
  final int number;
  final String name;
  final int count;
}

class Verse {
  const Verse(this.number, this.text);
  final int number;
  final String text;
}

/// Optional secondary continuous Uthmani text reader using verified Tanzil data.
class QuranPage extends StatefulWidget {
  const QuranPage({
    super.key,
    this.resume = false,
    this.initialSurah,
    this.onSwitchToMushaf,
  });

  final bool resume;
  final int? initialSurah;
  final VoidCallback? onSwitchToMushaf;

  @override
  State<QuranPage> createState() => _QuranPageState();
}

class _QuranPageState extends State<QuranPage> {
  int? selected;
  double fontSize = 26;
  String query = '';

  @override
  void initState() {
    super.initState();
    if (widget.initialSurah != null) {
      selected = widget.initialSurah!.clamp(1, 114);
    } else if (widget.resume) {
      _resume();
    }
  }

  Future<void> _resume() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => selected = (prefs.getInt('quran_surah') ?? 1).clamp(1, 114));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          selected == null ? 'النص العثماني المتصل' : 'سورة ${qcf.getSurahNameArabic(selected!)}',
        ),
        actions: [
          if (selected != null)
            IconButton(
              tooltip: 'فهرس السور',
              icon: const Icon(Icons.list_alt_rounded),
              onPressed: () => setState(() => selected = null),
            ),
          if (widget.onSwitchToMushaf != null)
            IconButton(
              tooltip: 'عرض صفحات المصحف',
              icon: const Icon(Icons.menu_book_rounded),
              onPressed: widget.onSwitchToMushaf,
            ),
        ],
      ),
      body: FutureBuilder<QuranCorpus>(
        future: QuranCorpus.load(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('تعذر التحقق من نص المصحف'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final corpus = snapshot.data!;
          if (selected == null) {
            final filtered = corpus.surahs
                .where(
                  (s) =>
                      query.isEmpty ||
                      s.name.contains(query) ||
                      '${s.number}' == query,
                )
                .toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'ابحث باسم السورة أو رقمها',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) => setState(() => query = v.trim()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final surah = filtered[i];
                      final isMakki =
                          qcf.getPlaceOfRevelation(surah.number) == 'Makkah';
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AthrPalette.petroleum,
                            child: Text(
                              '${surah.number}',
                              style: const TextStyle(
                                color: AthrPalette.goldLight,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            'سورة ${surah.name}',
                            style: const TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            '${isMakki ? 'مكية' : 'مدنية'} · ${surah.count} آية',
                          ),
                          trailing: Icon(
                            Icons.chevron_left_rounded,
                            color: scheme.secondary,
                          ),
                          onTap: () => setState(() => selected = surah.number),
                        ),
                      );
                    },
                  ),
                ),
                TextButton(
                  onPressed: () => launchUrl(Uri.parse('https://tanzil.net')),
                  child: Text(
                    'مصدر النص: مشروع تنزيل · الإصدار 1.1 · tanzil.net',
                    style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                  ),
                ),
              ],
            );
          }

          final surah = corpus.surahs[selected! - 1];
          final verses = corpus.verses[surah.number - 1];
          return SafeArea(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  color: isDark
                      ? AthrPalette.surfaceDark
                      : AthrPalette.sandCard,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'سورة ${surah.name} · ${surah.count} آية',
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'تصغير الخط',
                            onPressed: () => setState(
                              () => fontSize = (fontSize - 2).clamp(20, 38),
                            ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            tooltip: 'تكبير الخط',
                            onPressed: () => setState(
                              () => fontSize = (fontSize + 2).clamp(20, 38),
                            ),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(18),
                    children: [
                      if (surah.number != 1 && surah.number != 9)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Text(
                            'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: fontSize - 2,
                              color: scheme.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AthrPalette.surfaceDark
                              : const Color(0xFFFAF3E6),
                          borderRadius: BorderRadius.circular(AthrRadius.lg),
                          border: Border.all(
                            color: AthrPalette.goldHairline
                                .withValues(alpha: isDark ? 0.4 : 0.8),
                          ),
                        ),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              for (final v in verses) ...[
                                TextSpan(
                                  text: '${v.text} ',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: fontSize,
                                    height: 1.95,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                TextSpan(
                                  text: ' ﴿${v.number}﴾ ',
                                  style: TextStyle(
                                    fontFamily: 'Amiri',
                                    fontSize: fontSize * 0.82,
                                    color: AthrPalette.goldDark,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          textAlign: TextAlign.justify,
                          textDirection: TextDirection.rtl,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: Border(top: BorderSide(color: scheme.outline)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: selected! > 1
                            ? () => setState(() => selected = selected! - 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('السورة السابقة'),
                      ),
                      FilledButton.tonalIcon(
                        onPressed: () async {
                          final prefs = await SharedPreferences.getInstance();
                          await prefs.setInt('quran_surah', selected!);
                          if (!context.mounted) return;
                          showAthrSnack(context, 'تم حفظ موضع القراءة');
                        },
                        icon: const Icon(Icons.bookmark_added_outlined, size: 18),
                        label: const Text('حفظ'),
                      ),
                      TextButton.icon(
                        onPressed: selected! < 114
                            ? () => setState(() => selected = selected! + 1)
                            : null,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('السورة التالية'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: selected == null
          ? null
          : FloatingActionButton.small(
              tooltip: 'نسخ السورة',
              onPressed: () async {
                final corpus = await QuranCorpus.load();
                final text = corpus.verses[selected! - 1]
                    .map((v) => '${v.text} (${v.number})')
                    .join(' ');
                await Clipboard.setData(ClipboardData(text: text));
                await PlatformBridge.playFeedbackTone();
                if (context.mounted) {
                  showAthrSnack(context, 'تم نسخ نص السورة');
                }
              },
              child: const Icon(Icons.copy_rounded),
            ),
    );
  }
}
