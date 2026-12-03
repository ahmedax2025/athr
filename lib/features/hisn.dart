import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'quran.dart';

class HisnEntry {
  const HisnEntry(
    this.id,
    this.chapter,
    this.reference,
    this.arabic, {
    this.repeatCount = 1,
    this.tags = const [],
    this.eveningArabic,
    this.narrationArabic,
  });

  final String id;
  final String chapter;
  final String reference;
  final String arabic;
  final int repeatCount;
  final List<String> tags;
  final String? eveningArabic;
  final String? narrationArabic;

  int get chapterNumber => int.tryParse(chapter.split(' · ').first) ?? 0;
  String get chapterTitle =>
      HisnCorpus.chapterNames[chapterNumber] ?? 'الباب $chapterNumber';
  bool get hasMorningEveningVariations =>
      eveningArabic != null && eveningArabic!.trim().isNotEmpty;
}

class HisnCorpus {
  static const chapterNames = <int, String>{
    1: 'أذكار الاستيقاظ من النوم',
    2: 'دعاء لُبْس الثوب',
    3: 'دعاء لُبْس الثوب الجديد',
    4: 'الدعاء لمن لبس ثوبًا جديدًا',
    5: 'ما يقول إذا وضع ثوبه',
    6: 'دعاء دخول الخلاء',
    7: 'دعاء الخروج من الخلاء',
    8: 'الذكر قبل الوضوء',
    9: 'الذكر بعد الفراغ من الوضوء',
    10: 'الذكر عند الخروج من المنزل',
    11: 'الذكر عند دخول المنزل',
    12: 'دعاء الذهاب إلى المسجد',
    13: 'دعاء دخول المسجد',
    14: 'دعاء الخروج من المسجد',
    15: 'أذكار الأذان',
    16: 'دعاء الاستفتاح',
    17: 'دعاء الركوع',
    18: 'دعاء الرفع من الركوع',
    19: 'دعاء السجود',
    20: 'دعاء الجلسة بين السجدتين',
    21: 'دعاء سجود التلاوة',
    22: 'التشهد',
    23: 'الصلاة على النبي بعد التشهد',
    24: 'الدعاء بعد التشهد الأخير قبل السلام',
    25: 'الأذكار بعد السلام من الصلاة',
    26: 'دعاء صلاة الاستخارة',
    27: 'أذكار الصباح والمساء',
    28: 'أذكار النوم',
    29: 'الدعاء إذا تقلب ليلاً',
    30: 'دعاء الفزع في النوم ومن بُلِيَ بالوحشة',
    31: 'ما يفعل من رأى الرؤيا أو الحلم',
    32: 'دعاء قنوت الوتر',
    33: 'الذكر عقب السلام من الوتر',
    34: 'دعاء الهم والحزن',
    35: 'دعاء الكرب',
    36: 'دعاء لقاء العدو وذي السلطان',
    37: 'دعاء من خاف ظلم السلطان',
    38: 'الدعاء على العدو',
    39: 'ما يقول من خاف قومًا',
    40: 'دعاء من أصابه وسوسة في الإيمان',
    41: 'دعاء قضاء الدين',
    42: 'دعاء الوسوسة في الصلاة والقراءة',
    43: 'دعاء من استصعب عليه أمر',
    44: 'ما يقول ويفعل من أذنب ذنبًا',
    45: 'دعاء طرد الشيطان ووساوسه',
    46: 'الدعاء حينما يقع ما لا يرضاه أو غُلب على أمره',
    48: 'ما يعوذ به الأولاد',
    49: 'الدعاء للمريض في عيادته',
    50: 'فضل عيادة المريض',
    51: 'دعاء المريض الذي يئس من حياته',
    52: 'تلقين المحتضر',
    53: 'دعاء من أصيب بمصيبة',
    54: 'الدعاء عند إغماض الميت',
    55: 'الدعاء للميت في الصلاة عليه',
    57: 'دعاء التعزية',
    58: 'الدعاء عند إدخال الميت القبر',
    59: 'الدعاء بعد دفن الميت',
    60: 'دعاء زيارة القبور',
    61: 'دعاء الريح',
    62: 'دعاء الرعد',
    63: 'من أدعية الاستسقاء',
    64: 'الدعاء إذا نزل المطر',
    65: 'الذكر بعد نزول المطر',
    66: 'من أدعية الاستصحاء',
    67: 'دعاء رؤية الهلال',
    68: 'الدعاء عند إفطار الصائم',
    69: 'الدعاء قبل الطعام',
    70: 'الدعاء عند الفراغ من الطعام',
    71: 'دعاء الضيف لصاحب الطعام',
    72: 'التعريض بالدعاء لطلب الطعام أو الشراب',
    73: 'الدعاء إذا أفطر عند أهل بيت',
    74: 'دعاء الصائم إذا حضر الطعام ولم يفطر',
    75: 'ما يقول الصائم إذا سابه أحد',
    76: 'الدعاء عند رؤية باكورة الثمر',
    77: 'دعاء العطاس',
    78: 'ما يقال للكافر إذا عطس فحمد الله',
    79: 'الدعاء للمتزوج',
    80: 'الدعاء للمتزوج وشراء الدابة',
    81: 'الدعاء قبل إتيان الزوجة',
    82: 'دعاء الغضب',
    83: 'دعاء من رأى مبتلى',
    84: 'ما يقال في المجلس',
    85: 'كفارة المجلس',
    87: 'الدعاء لمن صنع إليك معروفًا',
    88: 'ما يعصم الله به من الدجال',
    89: 'الدعاء لمن قال إني أحبك في الله',
    90: 'الدعاء لمن عرض عليك ماله',
    91: 'الدعاء لمن أقرض عند القضاء',
    95: 'دعاء الركوب',
    96: 'دعاء السفر',
    98: 'دعاء دخول السوق',
    99: 'الدعاء إذا تعس المركوب',
    100: 'دعاء المسافر للمقيم',
    101: 'دعاء المقيم للمسافر',
    102: 'التكبير والتسبيح في سير السفر',
    103: 'دعاء المسافر إذا أسحر',
    104: 'الدعاء إذا نزل منزلاً في سفر أو غيره',
    105: 'ذكر الرجوع من السفر',
    106: 'ما يقول من أتاه أمر يسره أو يكرهه',
    107: 'فضل الصلاة على النبي صلى الله عليه وسلم',
    108: 'إفشاء السلام',
    109: 'كيف يرد السلام على الكافر إذا سلم',
    110: 'الدُّعاءُ عِنْدَ سَمَاعِ صِياحِ الدِّيكِ ونَهِيقِ الْحِمَارِ',
    111: 'دعاء نباح الكلاب بالليل',
    112: 'الدعاء لمن سببته',
    113: 'ما يقول المسلم إذا مدح المسلم',
    115: 'كيف يلبي المحرم في الحج أو العمرة؟',
    116: 'التكبير إذا أتى الركن الأسود',
    117: 'الدعاء بين الركن اليماني والحجر الأسود',
    118: 'دعاء الوقوف على الصفا والمروة',
    119: 'الدعاء يوم عرفة',
    120: 'الذكر عند المشعر الحرام',
    121: 'التكبير عند رمي الجمار مع كل حصاة',
    122: 'دعاء التعجب والأمر السار',
    123: 'ما يفعل من أتاه أمر يسره',
    124: 'ما يقول من أحس وجعًا في جسده',
    126: 'ما يقال عند الفزع',
    127: 'ما يقول عند الذبح أو النحر',
    129: 'الاستغفار والتوبة',
    130: 'فضل التسبيح والتحميد، والتهليل، والتكبير',
    131: 'كيف كان النبي يسبح؟',
    132: 'من أنواع الخير والآداب الجامعة',
  };

  HisnCorpus._(this.entries);
  final List<HisnEntry> entries;
  static Future<HisnCorpus>? _cached;
  static Future<HisnCorpus> load() => _cached ??= _read();

  static ({String arabic, String? narration, int repeatCount}) _extractVariation(
    List<dynamic> steps,
  ) {
    final texts = <String>[];
    final narrations = <String>[];
    var maxTimes = 1;

    void walkSteps(List<dynamic> list, {int multiplier = 1}) {
      for (final rawStep in list) {
        final step = rawStep as Map<String, dynamic>;
        final type = step['type'] as String? ?? '';
        final stepTimes = (step['times'] as num?)?.toInt() ?? 1;
        final nextMul = multiplier * stepTimes;

        if (type == 'repeat' && step['steps'] is List) {
          walkSteps(step['steps'] as List, multiplier: nextMul);
        }
        if ((type == 'narration' || type == 'instruction') &&
            step['arabic'] is String) {
          final n = (step['arabic'] as String).trim();
          if (n.isNotEmpty) narrations.add(n);
        }
        for (final rawItem in (step['items'] as List? ?? [])) {
          final item = rawItem as Map<String, dynamic>;
          final itemTimes = (item['times'] as num?)?.toInt() ?? 1;
          final effective = itemTimes * nextMul;
          if (effective > maxTimes) maxTimes = effective;
          final dua = item['dua'];
          if (dua is Map && dua['arabic'] is String) {
            final text = (dua['arabic'] as String).trim();
            if (text.isNotEmpty) texts.add(text);
          }
        }
      }
    }

    walkSteps(steps);
    return (
      arabic: texts.join('\n\n'),
      narration: narrations.isEmpty ? null : narrations.join('\n'),
      repeatCount: maxTimes,
    );
  }

  static Future<HisnCorpus> _read() async {
    final raw =
        jsonDecode(await rootBundle.loadString('assets/hisn/catalogue.json'))
            as Map<String, dynamic>;
    final chapters = {
      for (final c in raw['chapters'] as List)
        c['id'] as String: '${c['number']} · ${c['title']}',
    };
    final entries = <HisnEntry>[];
    for (final item in raw['entries'] as List) {
      final entry = item as Map<String, dynamic>;
      final variations = entry['variations'] as List?;
      final firstSteps = variations == null
          ? entry['steps'] as List? ?? []
          : (variations.first as Map)['steps'] as List? ?? [];
      final extracted = _extractVariation(firstSteps);
      if (extracted.arabic.isEmpty) {
        continue;
      }
      String? eveningArabic;
      if (variations != null && variations.length > 1) {
        for (final v in variations.skip(1)) {
          final vMap = v as Map<String, dynamic>;
          if (vMap['id'] == 'evening') {
            final ev = _extractVariation(vMap['steps'] as List? ?? []);
            if (ev.arabic.isNotEmpty) eveningArabic = ev.arabic;
          }
        }
      }
      final tags =
          (entry['tags'] as List? ?? []).map((e) => e.toString()).toList();
      entries.add(
        HisnEntry(
          entry['id'] as String,
          chapters[entry['chapterId']] ?? '',
          '${entry['sourceReference']}',
          extracted.arabic,
          repeatCount: extracted.repeatCount,
          tags: tags,
          eveningArabic: eveningArabic,
          narrationArabic: extracted.narration,
        ),
      );
    }
    if ((raw['chapters'] as List).length != 132 ||
        (raw['entries'] as List).length != 267 ||
        entries.length != 230) {
      throw const FormatException('Hisn corpus validation failed');
    }
    return HisnCorpus._(entries);
  }
}

class HisnPage extends StatefulWidget {
  const HisnPage({super.key, this.initialTag});
  final String? initialTag;

  @override
  State<HisnPage> createState() => _HisnPageState();
}

class _HisnPageState extends State<HisnPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  final cloud = AthrCloudSync.instance;
  String _query = '';
  String _selectedCategory = 'all';
  Set<String> _favourites = {};
  SharedPreferences? _prefs;
  int? _lastChapter;
  int _lastIndex = 0;

  static const _categories = <({String id, String label})>[
    (id: 'all', label: 'الكل'),
    (id: 'morning-and-evening', label: 'الصباح والمساء'),
    (id: 'sleep-and-waking', label: 'النوم والاستيقاظ'),
    (id: 'prayer-and-the-masjid', label: 'الصلاة والمسجد'),
    (id: 'travel', label: 'السفر'),
    (id: 'distress-and-anxiety', label: 'الهم والكرب'),
    (id: 'fav', label: 'المفضلة'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialTag != null) {
      _selectedCategory = widget.initialTag!;
    }
    _loadPrefs();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPrefs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _favourites = p
          .getKeys()
          .where((k) => k.startsWith('hisn_fav_') && (p.getBool(k) ?? false))
          .map((k) => k.substring('hisn_fav_'.length))
          .toSet();
      _lastChapter = p.getInt('hisn_last_chapter');
      _lastIndex = p.getInt('hisn_last_index') ?? 0;
    });
  }

  void _openChapter(
    Map<int, List<HisnEntry>> allChaptersMap,
    int chapterNumber, {
    int initialIdx = 0,
  }) {
    final entries = allChaptersMap[chapterNumber];
    if (entries == null || entries.isEmpty) return;
    final orderedNums = allChaptersMap.keys.toList()..sort();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HisnReader(
          entry: entries[initialIdx.clamp(0, entries.length - 1)],
          entries: entries,
          allChapters: allChaptersMap,
          orderedChapterNumbers: orderedNums,
        ),
      ),
    ).then((_) => _loadPrefs());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: const Text('حصن المسلم'),
        backgroundColor: isDark ? null : const Color(0xFF2E4A3E),
        foregroundColor: isDark ? null : AthrPalette.goldLight,
      ),
      body: FutureBuilder<HisnCorpus>(
        future: HisnCorpus.load(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
              child: Text('تعذر التحقق من بيانات حصن المسلم'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final all = snapshot.data!.entries;
          final allChaptersMap = <int, List<HisnEntry>>{};
          for (final entry in all) {
            allChaptersMap.putIfAbsent(entry.chapterNumber, () => []).add(entry);
          }

          final normQ = QuranCorpus.normalizeForSearch(_query);
          final filteredEntries = all.where((entry) {
            if (_selectedCategory == 'fav') {
              if (!_favourites.contains(entry.id)) return false;
            } else if (_selectedCategory != 'all') {
              if (!entry.tags.contains(_selectedCategory)) return false;
            }
            if (normQ.isEmpty) return true;
            return QuranCorpus.normalizeForSearch(entry.chapterTitle)
                    .contains(normQ) ||
                '${entry.chapterNumber}' == _query ||
                QuranCorpus.normalizeForSearch(entry.arabic).contains(normQ);
          }).toList();

          final grouped = <int, List<HisnEntry>>{};
          for (final entry in filteredEntries) {
            grouped.putIfAbsent(entry.chapterNumber, () => []).add(entry);
          }
          final chapters = grouped.keys.toList()..sort();

          final dailyNote = cloud.hisnMeta['dailyNote'] as String?;

          return Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search_rounded),
                    hintText: 'ابحث في الأبواب أو متن الأذكار...',
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),

              // Quick Access Shortcuts (Morning/Evening, Sleep, Waking)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                child: Row(
                  children: [
                    _quickShortcut(
                      'الصباح والمساء',
                      Icons.wb_twilight_rounded,
                      () => _openChapter(allChaptersMap, 27),
                    ),
                    const SizedBox(width: 8),
                    _quickShortcut(
                      'أذكار النوم',
                      Icons.nights_stay_outlined,
                      () => _openChapter(allChaptersMap, 28),
                    ),
                    const SizedBox(width: 8),
                    _quickShortcut(
                      'الاستيقاظ',
                      Icons.wb_sunny_outlined,
                      () => _openChapter(allChaptersMap, 1),
                    ),
                  ],
                ),
              ),

              // Category Chips (no clipped labels)
              SizedBox(
                height: 42,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final cat = _categories[idx];
                    final selected = _selectedCategory == cat.id;
                    return ChoiceChip(
                      label: Text(cat.label),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat.id),
                    );
                  },
                ),
              ),

              // Resume Last Read Card
              if (_lastChapter != null &&
                  allChaptersMap.containsKey(_lastChapter) &&
                  _query.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
                  child: SatinCard(
                    darkAccent: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    onTap: () => _openChapter(
                      allChaptersMap,
                      _lastChapter!,
                      initialIdx: _lastIndex,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.bookmark_added_rounded,
                          color: AthrPalette.goldLight,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'متابعة: ${HisnCorpus.chapterNames[_lastChapter] ?? 'الباب $_lastChapter'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_left_rounded,
                          color: AthrPalette.goldLight,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),

              if (dailyNote != null && dailyNote.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
                  child: SatinCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      dailyNote,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),

              const SizedBox(height: 4),
              Expanded(
                child: chapters.isEmpty
                    ? Center(
                        child: Text(
                          _selectedCategory == 'fav'
                              ? 'لا توجد أذكار في المفضلة بعد'
                              : 'لم يُعثر على نتائج مطابقة',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        itemCount: chapters.length,
                        itemBuilder: (context, i) {
                          final number = chapters[i];
                          final title =
                              HisnCorpus.chapterNames[number] ?? 'الباب $number';
                          final entries = grouped[number]!;
                          final doneCount = entries
                              .where(
                                (e) =>
                                    _prefs?.getBool('hisn_done_${e.id}') ??
                                    false,
                              )
                              .length;
                          final started = doneCount > 0 ||
                              entries.any(
                                (e) =>
                                    (_prefs?.getInt('hisn_count_${e.id}') ?? 0) >
                                    0,
                              );
                          final chapterComplete =
                              entries.isNotEmpty && doneCount == entries.length;
                          final progress = entries.isEmpty
                              ? 0.0
                              : (doneCount / entries.length).clamp(0.0, 1.0);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 9),
                            child: SatinCard(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              onTap: () => _openChapter(allChaptersMap, number),
                              child: Row(
                                children: [
                                  _HisnChapterBadge(
                                    number: number,
                                    completed: chapterComplete,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontFamily: 'Amiri',
                                            fontSize: 18.5,
                                            fontWeight: FontWeight.bold,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Row(
                                          children: [
                                            Text(
                                              '${entries.length} ذكر'
                                              '${doneCount > 0 ? ' · أتممت $doneCount' : ''}',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall
                                                  ?.copyWith(fontSize: 11.5),
                                            ),
                                            if (started &&
                                                !chapterComplete) ...[
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                  child:
                                                      LinearProgressIndicator(
                                                    value: progress,
                                                    minHeight: 4,
                                                    color: AthrPalette.gold,
                                                    backgroundColor:
                                                        (isDark
                                                                ? Colors.white
                                                                : AthrPalette
                                                                    .petroleum)
                                                            .withValues(
                                                          alpha: 0.14,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (chapterComplete)
                                    const Icon(
                                      Icons.verified_rounded,
                                      color: AthrPalette.success,
                                      size: 20,
                                    )
                                  else
                                    Icon(
                                      Icons.chevron_left_rounded,
                                      color: scheme.secondary,
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              TextButton(
                onPressed: () =>
                    launchUrl(Uri.parse('https://opendua.org/licence/data')),
                child: Text(
                  'بيانات OpenDua v0.0.4 · CC BY 4.0 · تعمل دون إنترنت',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _quickShortcut(String label, IconData icon, VoidCallback onTap) {
    return Expanded(
      child: SatinCard(
        darkAccent: true,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        borderRadius: AthrRadius.md,
        onTap: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15.5,
              color: AthrPalette.goldLight,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AthrPalette.inkDark,
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HisnChapterBadge extends StatelessWidget {
  const _HisnChapterBadge({required this.number, this.completed = false});
  final int number;
  final bool completed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 40,
      height: 40,
      child: CustomPaint(
        painter: _HisnHexPainter(completed: completed),
        child: Center(
          child: Text(
            '$number',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: completed
                  ? AthrPalette.petroleumDeep
                  : isDark
                      ? AthrPalette.goldLight
                      : AthrPalette.petroleumDeep,
            ),
          ),
        ),
      ),
    );
  }
}

class _HisnHexPainter extends CustomPainter {
  const _HisnHexPainter({required this.completed});
  final bool completed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.45;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = (i * math.pi / 4) - math.pi / 8;
      final pt = Offset(center.dx + r * math.cos(a), center.dy + r * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = completed
            ? AthrPalette.goldLight
            : AthrPalette.gold.withValues(alpha: 0.18),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AthrPalette.gold.withValues(alpha: 0.72)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _HisnHexPainter oldDelegate) =>
      oldDelegate.completed != completed;
}

class HisnReader extends StatefulWidget {
  const HisnReader({
    super.key,
    required this.entry,
    this.entries,
    this.allChapters,
    this.orderedChapterNumbers,
  });

  final HisnEntry entry;
  final List<HisnEntry>? entries;
  final Map<int, List<HisnEntry>>? allChapters;
  final List<int>? orderedChapterNumbers;

  @override
  State<HisnReader> createState() => _HisnReaderState();
}

class _HisnReaderState extends State<HisnReader> {
  final settings = AppSettingsController.instance;
  final GlobalKey _cardBoundaryKey = GlobalKey();
  int _index = 0;
  int _count = 0;
  int _sessionTotalRepeats = 0;
  double _fontSize = 25;
  bool _favourite = false;
  bool _autoAdvance = true;
  bool _showEvening = false;
  bool _transitioning = false;
  DateTime? _lastTapAt;
  SharedPreferences? _prefs;

  List<HisnEntry> get entries => widget.entries ?? [widget.entry];
  HisnEntry get current => entries[_index];
  int get targetCount => current.repeatCount.clamp(1, 100);
  String get activeArabic =>
      _showEvening && current.hasMorningEveningVariations
          ? current.eveningArabic!
          : current.arabic;

  @override
  void initState() {
    super.initState();
    _index = entries.indexWhere((e) => e.id == widget.entry.id);
    if (_index < 0) _index = 0;
    final hour = DateTime.now().hour;
    _showEvening = hour >= 15 || hour < 4;
    _loadEntryState();
  }

  Future<void> _loadEntryState() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    await p.setInt('hisn_last_chapter', current.chapterNumber);
    await p.setInt('hisn_last_index', _index);
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _favourite = p.getBool('hisn_fav_${current.id}') ?? false;
      _count = (p.getInt('hisn_count_${current.id}') ?? 0).clamp(0, targetCount);
      _autoAdvance = p.getBool('hisn_auto_advance') ?? true;
    });
  }

  Future<void> _move(int next) async {
    if (next < 0 || next >= entries.length) return;
    setState(() {
      _index = next;
      _count = (_prefs?.getInt('hisn_count_${entries[next].id}') ?? 0)
          .clamp(0, entries[next].repeatCount.clamp(1, 100));
      _favourite = _prefs?.getBool('hisn_fav_${entries[next].id}') ?? false;
    });
    await _prefs?.setInt('hisn_last_index', next);
  }

  Future<void> _incrementRepeat() async {
    if (_transitioning) return;
    final now = DateTime.now();
    if (_lastTapAt != null &&
        now.difference(_lastTapAt!) < const Duration(milliseconds: 95)) {
      return;
    }
    _lastTapAt = now;

    if (_count >= targetCount) return;

    if (settings.hapticsEnabled) HapticFeedback.selectionClick();
    if (settings.soundEnabled) PlatformBridge.playFeedbackTone();

    final nextCount = (_count + 1).clamp(0, targetCount);
    setState(() {
      _count = nextCount;
      _sessionTotalRepeats++;
    });
    await _prefs?.setInt('hisn_count_${current.id}', nextCount);

    if (nextCount >= targetCount) {
      await _recordEntryCompleted(current.id);
      if (settings.hapticsEnabled) HapticFeedback.mediumImpact();
      await _handleAfterDhikrCompleted();
    }
  }

  Future<void> _decrementRepeat() async {
    if (_count <= 0 || _transitioning) return;
    final nextCount = (_count - 1).clamp(0, targetCount);
    setState(() => _count = nextCount);
    await _prefs?.setInt('hisn_count_${current.id}', nextCount);
  }

  Future<void> _resetCurrentDhikr() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة تعيين عداد الذكر؟'),
        content: const Text('سيعود عداد هذا الذكر إلى الصفر مع بقاء سجل الإتمام.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('إعادة تعيين'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    setState(() => _count = 0);
    await _prefs?.setInt('hisn_count_${current.id}', 0);
  }

  Future<void> _startFreshChapterSession() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('بدء ورد جديد لهذا الباب؟'),
        content: const Text(
          'ستبدأ عدادات هذا الباب من الصفر لجلسة جديدة دون مسح سجل الإتمام السابق.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('بدء ورد جديد'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    for (final e in entries) {
      await _prefs?.setInt('hisn_count_${e.id}', 0);
    }
    _sessionTotalRepeats = 0;
    await _move(0);
    if (mounted) setState(() => _count = 0);
  }

  Future<void> _manualMarkComplete() async {
    if (_count >= targetCount || _transitioning) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إتمام الذكر يدويًا'),
        content: Text(
          'هل أتممت قراءة هذا الذكر ($targetCount ${targetCount == 1 ? 'مرة' : 'مرات'})؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('رجوع'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('نعم، أتممت'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() {
      _count = targetCount;
      _sessionTotalRepeats += targetCount;
    });
    await _prefs?.setInt('hisn_count_${current.id}', targetCount);
    await _recordEntryCompleted(current.id);
    await _handleAfterDhikrCompleted();
  }

  Future<void> _recordEntryCompleted(String entryId) async {
    await _prefs?.setBool('hisn_done_$entryId', true);
    final prevHist = _prefs?.getInt('hisn_hist_$entryId') ?? 0;
    await _prefs?.setInt('hisn_hist_$entryId', prevHist + 1);
  }

  Future<void> _handleAfterDhikrCompleted() async {
    if (!_autoAdvance) return;
    _transitioning = true;
    await Future<void>.delayed(const Duration(milliseconds: 280));
    _transitioning = false;
    if (!mounted) return;
    if (_index + 1 < entries.length) {
      await _move(_index + 1);
    } else {
      await _openChapterCelebration();
    }
  }

  Future<void> _openChapterCelebration() async {
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => HisnChapterCompletePage(
          chapterNumber: current.chapterNumber,
          chapterTitle: current.chapterTitle,
          entriesCount: entries.length,
          sessionRepeats: _sessionTotalRepeats > 0
              ? _sessionTotalRepeats
              : entries.fold<int>(0, (s, e) => s + e.repeatCount),
          allChapters: widget.allChapters,
          orderedChapterNumbers: widget.orderedChapterNumbers,
          onReplayChapter: () async {
            for (final e in entries) {
              await _prefs?.setInt('hisn_count_${e.id}', 0);
            }
            _sessionTotalRepeats = 0;
            if (mounted) await _move(0);
          },
        ),
      ),
    );
  }

  Future<void> _shareAsImageCard() async {
    try {
      final boundary = _cardBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      final ok = await PlatformBridge.sharePngBytes(
        bytes,
        fileName: 'athr_dhikr_${current.id}.png',
        text: '${current.chapterTitle}\n$activeArabic',
      );
      if (!ok && mounted) {
        await Clipboard.setData(ClipboardData(text: activeArabic));
        if (mounted) showAthrSnack(context, 'تم نسخ الذكر لمشاركته');
      }
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: activeArabic));
      if (mounted) showAthrSnack(context, 'تم نسخ الذكر');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = (_count / targetCount).clamp(0.0, 1.0);
    final completed = _count >= targetCount;
    final chapterProgress =
        entries.isEmpty ? 1.0 : ((_index + (completed ? 1 : 0)) / entries.length).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor:
          isDark ? AthrPalette.canvasDark : AthrPalette.canvasLight,
      appBar: AppBar(
        backgroundColor: isDark ? null : const Color(0xFF2E4A3E),
        foregroundColor: isDark ? null : AthrPalette.goldLight,
        title: Text(
          current.chapterTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'ورد جديد لهذا الباب',
            icon: const Icon(Icons.replay_circle_filled_outlined),
            onPressed: _startFreshChapterSession,
          ),
          IconButton(
            tooltip: 'مشاركة كبطاقة',
            icon: const Icon(Icons.image_outlined),
            onPressed: _shareAsImageCard,
          ),
          IconButton(
            tooltip: 'نسخ الذكر',
            icon: const Icon(Icons.copy_rounded),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: activeArabic));
              if (context.mounted) showAthrSnack(context, 'تم نسخ الذكر');
            },
          ),
          IconButton(
            tooltip: 'المفضلة',
            icon: Icon(
              _favourite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: _favourite ? AthrPalette.goldLight : null,
            ),
            onPressed: () async {
              final next = !_favourite;
              await _prefs?.setBool('hisn_fav_${current.id}', next);
              if (mounted) setState(() => _favourite = next);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Thin gold chapter progress indicator
            LinearProgressIndicator(
              value: chapterProgress,
              minHeight: 3.5,
              color: AthrPalette.gold,
              backgroundColor: AthrPalette.petroleum.withValues(alpha: 0.18),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      current.chapterTitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 16.5,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? AthrPalette.goldLight
                            : AthrPalette.petroleumDeep,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AthrPalette.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${_index + 1} من ${entries.length}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (current.hasMorningEveningVariations)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('الصباح')),
                    ButtonSegment(value: true, label: Text('المساء')),
                  ],
                  selected: {_showEvening},
                  onSelectionChanged: (s) =>
                      setState(() => _showEvening = s.first),
                ),
              ),

            // Balanced Dhikr Card (dark petrol in dark mode, warm alabaster in light)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                child: RepaintBoundary(
                  key: _cardBoundaryKey,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                        colors: isDark
                            ? const [
                                AthrPalette.surfaceDark,
                                AthrPalette.petroleumDeep,
                              ]
                            : const [
                                Color(0xFFFCF8F0),
                                Color(0xFFF3EAD9),
                              ],
                      ),
                      border: Border.all(
                        color: completed
                            ? AthrPalette.gold
                            : AthrPalette.gold.withValues(alpha: 0.52),
                        width: completed ? 1.6 : 1.0,
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.07),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        if (current.narrationArabic != null) ...[
                          Text(
                            current.narrationArabic!,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark
                                  ? AthrPalette.inkMutedDark
                                  : AthrPalette.inkMutedLight,
                              fontSize: 12.5,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Expanded(
                          child: Center(
                            child: SingleChildScrollView(
                              child: Text(
                                activeArabic,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: isDark
                                      ? AthrPalette.inkDark
                                      : const Color(0xFF1F332B),
                                  fontFamily: 'Amiri',
                                  fontSize: _fontSize + 2,
                                  height: 1.95,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Divider(color: AthrPalette.gold, height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'حصن المسلم · التخريج رقم ${current.reference}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isDark
                                      ? AthrPalette.goldLight
                                      : AthrPalette.goldDark,
                                  fontFamily: 'Amiri',
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              targetCount > 1
                                  ? 'التكرار: $targetCount مرة'
                                  : 'مرة واحدة',
                              style: TextStyle(
                                color: isDark
                                    ? AthrPalette.inkMutedDark
                                    : AthrPalette.inkMutedLight,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Font size + Auto-advance + Undo/Reset row
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تصغير الخط',
                    onPressed: () =>
                        setState(() => _fontSize = (_fontSize - 2).clamp(19, 36)),
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تكبير الخط',
                    onPressed: () =>
                        setState(() => _fontSize = (_fontSize + 2).clamp(19, 36)),
                    icon: const Icon(Icons.add_circle_outline, size: 20),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'تراجع عن آخر ضغطة',
                    onPressed: _count > 0 ? _decrementRepeat : null,
                    icon: const Icon(Icons.undo_rounded, size: 20),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'إعادة تعيين الذكر',
                    onPressed: _count > 0 ? _resetCurrentDhikr : null,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
                  const Spacer(),
                  if (!completed)
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'إتمام يدوي بدون عدّاد',
                      onPressed: _manualMarkComplete,
                      icon: const Icon(Icons.done_all_rounded, size: 20),
                    ),
                  FilterChip(
                    visualDensity: VisualDensity.compact,
                    label: const Text('انتقال تلقائي', style: TextStyle(fontSize: 11)),
                    selected: _autoAdvance,
                    onSelected: (v) async {
                      setState(() => _autoAdvance = v);
                      await _prefs?.setBool('hisn_auto_advance', v);
                    },
                  ),
                ],
              ),
            ),

            // Bottom Thumb-Zone Controls: Previous · Artistic Mini Tasbih · Next/Finish
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _index > 0 ? () => _move(_index - 1) : null,
                    icon: const Icon(Icons.chevron_right_rounded, size: 18),
                    label: const Text('السابق'),
                  ),
                  _HisnMiniBeadsTasbih(
                    key: const Key('hisn-mini-tasbih'),
                    count: _count,
                    target: targetCount,
                    progress: progress,
                    completed: completed,
                    onTap: _incrementRepeat,
                  ),
                  _index + 1 < entries.length
                      ? OutlinedButton.icon(
                          onPressed: () => _move(_index + 1),
                          icon: const Icon(Icons.chevron_left_rounded, size: 18),
                          label: const Text('التالي'),
                        )
                      : FilledButton.icon(
                          onPressed: _openChapterCelebration,
                          icon: const Icon(Icons.celebration_outlined, size: 17),
                          label: const Text('إتمام'),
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

/// Compact artistic circular Tasbih crafted exclusively for inside Hisn al-Muslim:
/// ringed with decorative illuminated beads, thin champagne gold frame, progress
/// ring, exact counter (e.g. `1 من 3`), and smooth tap micro-scale.
class _HisnMiniBeadsTasbih extends StatefulWidget {
  const _HisnMiniBeadsTasbih({
    super.key,
    required this.count,
    required this.target,
    required this.progress,
    required this.completed,
    required this.onTap,
  });

  final int count;
  final int target;
  final double progress;
  final bool completed;
  final VoidCallback onTap;

  @override
  State<_HisnMiniBeadsTasbih> createState() => _HisnMiniBeadsTasbihState();
}

class _HisnMiniBeadsTasbihState extends State<_HisnMiniBeadsTasbih> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = AthrMotion.reduce(
      context,
      userOverride: AppSettingsController.instance.reduceMotion,
    );
    return Semantics(
      button: true,
      label: 'اضغط للذكر ${widget.count} من ${widget.target}',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTap: () {
          setState(() => _down = false);
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down && !reduce ? 0.93 : 1.0,
          duration: reduce ? Duration.zero : const Duration(milliseconds: 110),
          child: SizedBox(
            width: 108,
            height: 108,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: const Size(108, 108),
                  painter: _MiniBeadsRingPainter(
                    progress: widget.progress,
                    beadCount: widget.target.clamp(4, 14),
                    completedCount: widget.count,
                    target: widget.target,
                    completed: widget.completed,
                  ),
                ),
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                      colors: widget.completed
                          ? const [AthrPalette.goldLight, AthrPalette.gold]
                          : const [
                              AthrPalette.petroleumMid,
                              AthrPalette.petroleumDeep,
                            ],
                    ),
                    border: Border.all(
                      color: AthrPalette.goldLight.withValues(alpha: 0.78),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.completed)
                        const Icon(
                          Icons.check_rounded,
                          color: AthrPalette.petroleumDeep,
                          size: 26,
                        )
                      else ...[
                        Text(
                          '${widget.count}',
                          style: const TextStyle(
                            color: AthrPalette.goldLight,
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          '${widget.count} من ${widget.target}',
                          style: const TextStyle(
                            color: AthrPalette.inkDark,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Text(
                          'اضغط للذكر',
                          style: TextStyle(
                            color: AthrPalette.goldLight,
                            fontFamily: 'Amiri',
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniBeadsRingPainter extends CustomPainter {
  const _MiniBeadsRingPainter({
    required this.progress,
    required this.beadCount,
    required this.completedCount,
    required this.target,
    required this.completed,
  });

  final double progress;
  final int beadCount;
  final int completedCount;
  final int target;
  final bool completed;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringR = size.width / 2 - 7;
    final track = Paint()
      ..color = AthrPalette.gold.withValues(alpha: 0.20)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    final active = Paint()
      ..color = completed ? AthrPalette.goldLight : AthrPalette.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, ringR, track);
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: ringR),
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        active,
      );
    }

    final litBeads = (progress * beadCount).round();
    for (var i = 0; i < beadCount; i++) {
      final angle = -math.pi / 2 + (i / beadCount) * math.pi * 2;
      final pt = Offset(
        center.dx + ringR * math.cos(angle),
        center.dy + ringR * math.sin(angle),
      );
      final lit = i < litBeads;
      canvas.drawCircle(
        pt,
        lit ? 3.2 : 2.3,
        Paint()
          ..color = lit
              ? AthrPalette.goldLight
              : AthrPalette.petroleumMid.withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        pt,
        lit ? 3.2 : 2.3,
        Paint()
          ..color = AthrPalette.goldDark.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniBeadsRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.completed != completed ||
      oldDelegate.completedCount != completedCount;
}

class HisnChapterCompletePage extends StatelessWidget {
  const HisnChapterCompletePage({
    super.key,
    required this.chapterNumber,
    required this.chapterTitle,
    required this.entriesCount,
    required this.sessionRepeats,
    this.allChapters,
    this.orderedChapterNumbers,
    this.onReplayChapter,
  });

  final int chapterNumber;
  final String chapterTitle;
  final int entriesCount;
  final int sessionRepeats;
  final Map<int, List<HisnEntry>>? allChapters;
  final List<int>? orderedChapterNumbers;
  final Future<void> Function()? onReplayChapter;

  int? _nextChapterNum() {
    final list = orderedChapterNumbers;
    if (list == null || list.isEmpty) return null;
    final idx = list.indexOf(chapterNumber);
    if (idx >= 0 && idx + 1 < list.length) return list[idx + 1];
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final nextNum = _nextChapterNum();
    final nextEntries = nextNum == null ? null : allChapters?[nextNum];

    return Scaffold(
      appBar: AppBar(title: const Text('إتمام باب الأذكار')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SatinCard(
              darkAccent: true,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const HeaderCrestEmblem(size: 58),
                  const SizedBox(height: 12),
                  const Text(
                    'هنيئًا لك ذكر الله',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AthrPalette.goldLight,
                      fontFamily: 'Amiri',
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'تقبّل الله منك، وجعل ذكره طمأنينة لقلبك ونورًا في حياتك.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AthrPalette.inkDark,
                      fontFamily: 'Amiri',
                      fontSize: 19,
                      height: 1.65,
                    ),
                  ),
                  const Divider(color: AthrPalette.gold, height: 26),
                  Text(
                    chapterTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AthrPalette.goldLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _statPill('الأذكار المكتملة', '$entriesCount'),
                      _statPill('التكرارات', '$sessionRepeats'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (nextNum != null &&
                nextEntries != null &&
                nextEntries.isNotEmpty) ...[
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AthrPalette.gold,
                  foregroundColor: AthrPalette.petroleumDeep,
                  minimumSize: const Size(double.infinity, 52),
                ),
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => HisnReader(
                        entry: nextEntries.first,
                        entries: nextEntries,
                        allChapters: allChapters,
                        orderedChapterNumbers: orderedChapterNumbers,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.auto_stories_rounded),
                label: Text(
                  'متابعة: ${HisnCorpus.chapterNames[nextNum] ?? 'الباب التالي'}',
                ),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
              ),
              onPressed: () async {
                await onReplayChapter?.call();
                if (context.mounted) Navigator.pop(context);
              },
              icon: const Icon(Icons.replay_rounded),
              label: const Text('إعادة قراءة الباب'),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              icon: const Icon(Icons.menu_book_outlined),
              label: const Text('العودة إلى حصن المسلم'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statPill(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AthrPalette.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AthrPalette.goldLight,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: AthrPalette.inkDark, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
