import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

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
        continue; // Instruction-only entries stay faithful without inventing dua text.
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
  String _query = '';
  String _selectedCategory = 'all';
  Set<String> _favourites = {};
  SharedPreferences? _prefs;

  static const _categories = <({String id, String label})>[
    (id: 'all', label: 'الكل'),
    (id: 'morning-and-evening', label: 'الصباح والمساء'),
    (id: 'sleep-and-waking', label: 'النوم والاستيقاظ'),
    (id: 'prayer-and-the-masjid', label: 'الصلاة'),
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
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('حصن المسلم')),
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
          final filteredEntries = all.where((entry) {
            if (_selectedCategory == 'fav') {
              if (!_favourites.contains(entry.id)) return false;
            } else if (_selectedCategory != 'all') {
              if (!entry.tags.contains(_selectedCategory)) return false;
            }
            if (_query.isEmpty) return true;
            return entry.chapterTitle.contains(_query) ||
                '${entry.chapterNumber}' == _query ||
                entry.arabic.contains(_query);
          }).toList();

          final grouped = <int, List<HisnEntry>>{};
          for (final entry in filteredEntries) {
            grouped.putIfAbsent(entry.chapterNumber, () => []).add(entry);
          }
          final chapters = grouped.keys.toList()..sort();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'ابحث في الأبواب أو متن الأذكار...',
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
              SizedBox(
                height: 44,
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
              const SizedBox(height: 6),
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
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        itemCount: chapters.length,
                        itemBuilder: (context, i) {
                          final number = chapters[i];
                          final title =
                              HisnCorpus.chapterNames[number] ?? 'الباب $number';
                          final entries = grouped[number]!;
                          final doneCount = entries
                              .where(
                                (e) => _prefs?.getBool('hisn_done_${e.id}') ?? false,
                              )
                              .length;
                          return Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              leading: CircleAvatar(
                                backgroundColor: AthrPalette.petroleum,
                                child: Text(
                                  '$number',
                                  style: const TextStyle(
                                    color: AthrPalette.goldLight,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              title: Text(
                                title,
                                style: const TextStyle(
                                  fontFamily: 'Amiri',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Text(
                                '${entries.length} ذكر'
                                '${doneCount > 0 ? ' · أتممت $doneCount' : ''}',
                              ),
                              trailing: Icon(
                                Icons.chevron_left_rounded,
                                color: scheme.secondary,
                              ),
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => HisnReader(
                                    entry: entries.first,
                                    entries: entries,
                                  ),
                                ),
                              ).then((_) => _loadPrefs()),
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
}

class HisnReader extends StatefulWidget {
  const HisnReader({super.key, required this.entry, this.entries});
  final HisnEntry entry;
  final List<HisnEntry>? entries;

  @override
  State<HisnReader> createState() => _HisnReaderState();
}

class _HisnReaderState extends State<HisnReader> {
  final settings = AppSettingsController.instance;
  final GlobalKey _cardBoundaryKey = GlobalKey();
  int _index = 0;
  int _count = 0;
  double _fontSize = 27;
  bool _favourite = false;
  bool _autoAdvance = true;
  bool _showEvening = false;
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
    // Default to evening variation in evening hours
    final hour = DateTime.now().hour;
    _showEvening = hour >= 15 || hour < 4;
    _loadEntryState();
  }

  Future<void> _loadEntryState() async {
    final p = _prefs ?? await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _favourite = p.getBool('hisn_fav_${current.id}') ?? false;
      _count = p.getInt('hisn_count_${current.id}') ?? 0;
      _autoAdvance = p.getBool('hisn_auto_advance') ?? true;
    });
  }

  void _move(int next) {
    if (next < 0 || next >= entries.length) return;
    setState(() {
      _index = next;
      _count = _prefs?.getInt('hisn_count_${entries[next].id}') ?? 0;
      _favourite = _prefs?.getBool('hisn_fav_${entries[next].id}') ?? false;
    });
  }

  Future<void> _incrementRepeat() async {
    if (settings.hapticsEnabled) HapticFeedback.selectionClick();
    if (settings.soundEnabled) PlatformBridge.playFeedbackTone();
    final nextCount = (_count + 1).clamp(0, targetCount);
    setState(() => _count = nextCount);
    await _prefs?.setInt('hisn_count_${current.id}', nextCount);
    if (nextCount >= targetCount) {
      await _prefs?.setBool('hisn_done_${current.id}', true);
      if (settings.hapticsEnabled) HapticFeedback.mediumImpact();
      if (_autoAdvance && _index + 1 < entries.length) {
        await Future<void>.delayed(const Duration(milliseconds: 240));
        if (mounted) _move(_index + 1);
      }
    }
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
    final progress = (_count / targetCount).clamp(0.0, 1.0);
    final completed = _count >= targetCount;

    return Scaffold(
      backgroundColor: AthrPalette.petroleumDeep,
      appBar: AppBar(
        title: Text(
          current.chapterTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'الذكر ${_index + 1} من ${entries.length}',
                    style: const TextStyle(
                      color: AthrPalette.goldLight,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (current.hasMorningEveningVariations)
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('الصباح')),
                        ButtonSegment(value: true, label: Text('المساء')),
                      ],
                      selected: {_showEvening},
                      onSelectionChanged: (s) =>
                          setState(() => _showEvening = s.first),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: RepaintBoundary(
                  key: _cardBoundaryKey,
                  child: GestureDetector(
                    onTap: _incrementRepeat,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            AthrPalette.petroleumMid,
                            AthrPalette.petroleum,
                            AthrPalette.petroleumDeep,
                          ],
                        ),
                        border: Border.all(
                          color: completed
                              ? AthrPalette.goldLight
                              : AthrPalette.gold.withValues(alpha: 0.7),
                          width: completed ? 1.8 : 1.2,
                        ),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        children: [
                          Text(
                            current.chapterTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AthrPalette.goldLight,
                              fontFamily: 'Amiri',
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (current.narrationArabic != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              current.narrationArabic!,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AthrPalette.inkDark.withValues(alpha: 0.78),
                                fontSize: 13,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Expanded(
                            child: Center(
                              child: SingleChildScrollView(
                                child: Text(
                                  activeArabic,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AthrPalette.inkDark,
                                    fontFamily: 'NotoNaskhArabic',
                                    fontSize: _fontSize,
                                    height: 1.85,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const Divider(color: AthrPalette.gold),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'حصن المسلم · رقم ${current.reference}',
                                style: const TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontFamily: 'Amiri',
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                targetCount > 1
                                    ? 'التكرار: $targetCount مرة'
                                    : 'مرة واحدة',
                                style: TextStyle(
                                  color: AthrPalette.inkDark.withValues(alpha: 0.8),
                                  fontSize: 12,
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
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'تصغير الخط',
                    onPressed: () =>
                        setState(() => _fontSize = (_fontSize - 2).clamp(20, 38)),
                    icon: const Icon(Icons.remove_circle_outline,
                        color: AthrPalette.goldLight),
                  ),
                  IconButton(
                    tooltip: 'تكبير الخط',
                    onPressed: () =>
                        setState(() => _fontSize = (_fontSize + 2).clamp(20, 38)),
                    icon: const Icon(Icons.add_circle_outline,
                        color: AthrPalette.goldLight),
                  ),
                  const Spacer(),
                  FilterChip(
                    label: const Text('انتقال تلقائي'),
                    selected: _autoAdvance,
                    onSelected: (v) async {
                      setState(() => _autoAdvance = v);
                      await _prefs?.setBool('hisn_auto_advance', v);
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AthrPalette.inkDark,
                      side: const BorderSide(color: AthrPalette.gold),
                    ),
                    onPressed: _index > 0 ? () => _move(_index - 1) : null,
                    child: const Text('السابق'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: _incrementRepeat,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: completed
                              ? AthrPalette.gold
                              : AthrPalette.petroleumMid,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AthrPalette.goldLight),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedProgressRing(
                              progress: progress,
                              size: 32,
                              strokeWidth: 3.5,
                              progressColor: completed
                                  ? AthrPalette.petroleumDeep
                                  : AthrPalette.goldLight,
                              child: Icon(
                                completed ? Icons.check_rounded : Icons.touch_app,
                                size: 16,
                                color: completed
                                    ? AthrPalette.petroleumDeep
                                    : AthrPalette.goldLight,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              completed
                                  ? 'أتممت الذكر'
                                  : '$_count / $targetCount',
                              style: TextStyle(
                                color: completed
                                    ? AthrPalette.petroleumDeep
                                    : AthrPalette.inkDark,
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AthrPalette.inkDark,
                      side: const BorderSide(color: AthrPalette.gold),
                    ),
                    onPressed: _index + 1 < entries.length
                        ? () => _move(_index + 1)
                        : null,
                    child: const Text('التالي'),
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
