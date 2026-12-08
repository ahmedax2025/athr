import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_share_card.dart';
import 'quran.dart';

/// Memorization & Review Mode (وضع الحفظ والمراجعة):
/// Lets the user choose a surah & ayah range, practice repetitions,
/// and toggle blur/hide mode to test recall verse-by-verse.
class HifzModePage extends StatefulWidget {
  const HifzModePage({super.key, this.initialSurah = 1});
  final int initialSurah;

  @override
  State<HifzModePage> createState() => _HifzModePageState();
}

class _HifzModePageState extends State<HifzModePage> {
  QuranCorpus? _corpus;
  late int _surahNumber = widget.initialSurah.clamp(1, 114);
  int _fromAyah = 1;
  int _toAyah = 7;
  int _targetReps = 5;
  int _completedReps = 0;
  bool _hideText = false;
  final Set<int> _revealed = {};

  @override
  void initState() {
    super.initState();
    QuranCorpus.load().then((c) {
      if (!mounted) return;
      final count = c.surahs[_surahNumber - 1].count;
      setState(() {
        _corpus = c;
        _fromAyah = 1;
        _toAyah = count.clamp(1, 7);
      });
    });
  }

  void _selectSurah(int next) {
    final c = _corpus;
    if (c == null) return;
    final count = c.surahs[next - 1].count;
    setState(() {
      _surahNumber = next;
      _fromAyah = 1;
      _toAyah = count.clamp(1, 7);
      _completedReps = 0;
      _revealed.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final corpus = _corpus;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('وضع الحفظ والمراجعة'),
        actions: [
          IconButton(
            tooltip: _hideText ? 'إظهار الآيات' : 'إخفاء الآيات للتسميع',
            icon: Icon(
              _hideText
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() {
              _hideText = !_hideText;
              _revealed.clear();
            }),
          ),
        ],
      ),
      body: corpus == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: SatinCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          DropdownButtonFormField<int>(
                            value: _surahNumber,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'السورة',
                            ),
                            items: corpus.surahs
                                .map(
                                  (s) => DropdownMenuItem(
                                    value: s.number,
                                    child: Text(
                                      '${s.number}. سورة ${s.name} (${s.count} آية)',
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) _selectSurah(v);
                            },
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _fromAyah,
                                  decoration: const InputDecoration(
                                    labelText: 'من آية',
                                  ),
                                  items: List.generate(
                                    corpus.surahs[_surahNumber - 1].count,
                                    (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text('${i + 1}'),
                                    ),
                                  ),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      _fromAyah = v;
                                      if (_toAyah < _fromAyah) {
                                        _toAyah = _fromAyah;
                                      }
                                      _completedReps = 0;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _toAyah,
                                  decoration: const InputDecoration(
                                    labelText: 'إلى آية',
                                  ),
                                  items: List.generate(
                                    corpus.surahs[_surahNumber - 1].count -
                                        _fromAyah +
                                        1,
                                    (i) => DropdownMenuItem(
                                      value: _fromAyah + i,
                                      child: Text('${_fromAyah + i}'),
                                    ),
                                  ),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setState(() {
                                      _toAyah = v;
                                      _completedReps = 0;
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _targetReps,
                                  decoration: const InputDecoration(
                                    labelText: 'التكرار',
                                  ),
                                  items: const [3, 5, 7, 10, 20]
                                      .map(
                                        (n) => DropdownMenuItem(
                                          value: n,
                                          child: Text('$n مرات'),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _targetReps = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: _toAyah - _fromAyah + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final ayahNum = _fromAyah + idx;
                        final verse =
                            corpus.verses[_surahNumber - 1][ayahNum - 1];
                        final hidden = _hideText && !_revealed.contains(ayahNum);
                        final surahName = corpus.surahs[_surahNumber - 1].name;

                        return SatinCard(
                          onTap: _hideText
                              ? () => setState(() {
                                    if (_revealed.contains(ayahNum)) {
                                      _revealed.remove(ayahNum);
                                    } else {
                                      _revealed.add(ayahNum);
                                    }
                                  })
                              : null,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: AthrPalette.petroleumDeep,
                                    child: Text(
                                      '$ayahNum',
                                      style: const TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  IconButton(
                                    tooltip: 'مشاركة كبطاقة',
                                    icon: const Icon(
                                      Icons.share_outlined,
                                      size: 18,
                                    ),
                                    onPressed: () => showAthrShareCardSheet(
                                      context,
                                      heading: 'سورة $surahName',
                                      body: verse.text,
                                      reference:
                                          'سورة $surahName · الآية $ayahNum',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                hidden
                                    ? 'اضغط لإظهار الآية $ayahNum للتأكد من حفظك'
                                    : verse.text,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: hidden ? 15 : 23,
                                  height: 1.85,
                                  color: hidden
                                      ? (isDark
                                          ? AthrPalette.inkMutedDark
                                          : AthrPalette.inkMutedLight)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AthrPalette.surfaceDark
                          : AthrPalette.paperLight,
                      border: Border(
                        top: BorderSide(
                          color: AthrPalette.gold.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              setState(() => _completedReps++);
                              if (_completedReps == _targetReps) {
                                showAthrSnack(
                                  context,
                                  'ما شاء الله! أتممت $_targetReps تكرارات للمقطع',
                                );
                              }
                            },
                            icon: const Icon(Icons.repeat_rounded),
                            label: Text(
                              'أتممت تكرارًا ($_completedReps / $_targetReps)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.outlined(
                          tooltip: 'تصفير العد',
                          onPressed: () => setState(() => _completedReps = 0),
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
