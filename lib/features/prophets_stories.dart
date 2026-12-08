import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/sleep_timer_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import '../core/widgets/athr_share_card.dart';
import 'quran_audio.dart';
import 'quran_radio.dart';

class ProphetStoryEpisode {
  const ProphetStoryEpisode({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.speaker,
    required this.audioUrl,
  });

  final int number;
  final String title;
  final String subtitle;
  final String speaker;
  final String audioUrl;
}

/// Complete 30-episode audio series of Stories of the Prophets in the Quran
/// by Sheikh Nabil Al-Awadi (hosted on Internet Archive).
const prophetStoryCatalog = <ProphetStoryEpisode>[
  ProphetStoryEpisode(
    number: 1,
    title: 'المقدمة وبداية الخلق',
    subtitle: 'الحكمة من قصص الأنبياء وبدء خلق آدم عليه السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(1).mp3',
  ),
  ProphetStoryEpisode(
    number: 2,
    title: 'آدم عليه السلام (1)',
    subtitle: 'خلق آدم وسجود الملائكة وإباء إبليس',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(2).mp3',
  ),
  ProphetStoryEpisode(
    number: 3,
    title: 'آدم عليه السلام (2)',
    subtitle: 'الهبوط إلى الأرض وقصة قابيل وهابيل',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(3).mp3',
  ),
  ProphetStoryEpisode(
    number: 4,
    title: 'إدريس ونوح عليهما السلام (1)',
    subtitle: 'أول الشرك في الأرض وبداية دعوة نوح عليه السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(4).mp3',
  ),
  ProphetStoryEpisode(
    number: 5,
    title: 'نوح عليه السلام (2)',
    subtitle: 'صناعة السفينة والطوفان العظيم ونجاة المؤمنين',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(5).mp3',
  ),
  ProphetStoryEpisode(
    number: 6,
    title: 'هود عليه السلام',
    subtitle: 'دعوة قوم عاد وإهلاكهم بالريح العقيم',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(6).mp3',
  ),
  ProphetStoryEpisode(
    number: 7,
    title: 'صالح عليه السلام',
    subtitle: 'معجزة الناقة مع قوم ثمود وعاقبة التكذيب',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(7).mp3',
  ),
  ProphetStoryEpisode(
    number: 8,
    title: 'إبراهيم عليه السلام (1)',
    subtitle: 'محاجة قومه وتحطيم الأصنام ونجاته من النار',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(8).mp3',
  ),
  ProphetStoryEpisode(
    number: 9,
    title: 'إبراهيم عليه السلام (2)',
    subtitle: 'مناظرة النمرود والهجرة إلى الشام ومصر',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(9).mp3',
  ),
  ProphetStoryEpisode(
    number: 10,
    title: 'إبراهيم وإسماعيل عليهما السلام',
    subtitle: 'هاجر وزمزم وبناء البيت الحرام وقصة الذبيح',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(10).mp3',
  ),
  ProphetStoryEpisode(
    number: 11,
    title: 'لوط عليه السلام',
    subtitle: 'دعوة قومه وضيوفه من الملائكة ونزول العذاب',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(11).mp3',
  ),
  ProphetStoryEpisode(
    number: 12,
    title: 'إسحاق ويعقوب عليهما السلام',
    subtitle: 'ذرية الخليل وبداية قصة يوسف عليه السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(12).mp3',
  ),
  ProphetStoryEpisode(
    number: 13,
    title: 'يوسف عليه السلام (1)',
    subtitle: 'الرؤيا والجب وابتلاء العزيز في مصر',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(13).mp3',
  ),
  ProphetStoryEpisode(
    number: 14,
    title: 'يوسف عليه السلام (2)',
    subtitle: 'دعوته في السجن وتعبير رؤيا الملك والتمكين',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(14).mp3',
  ),
  ProphetStoryEpisode(
    number: 15,
    title: 'يوسف عليه السلام (3)',
    subtitle: 'لقاء إخوته واجتماع الشمل مع يعقوب عليه السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(15).mp3',
  ),
  ProphetStoryEpisode(
    number: 16,
    title: 'أيوب عليه السلام',
    subtitle: 'الصبر العظيم على البلاء وكشف الضر',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(16).mp3',
  ),
  ProphetStoryEpisode(
    number: 17,
    title: 'شعيب عليه السلام',
    subtitle: 'خطيب الأنبياء ودعوته لأصحاب الأيكة ومدين',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(17).mp3',
  ),
  ProphetStoryEpisode(
    number: 18,
    title: 'موسى عليه السلام (1)',
    subtitle: 'ولادته في بطش فرعون ونشأته في قصره',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(18).mp3',
  ),
  ProphetStoryEpisode(
    number: 19,
    title: 'موسى عليه السلام (2)',
    subtitle: 'خروجه إلى مدين وزواجه والوحي بالطور',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(19).mp3',
  ),
  ProphetStoryEpisode(
    number: 20,
    title: 'موسى عليه السلام (3)',
    subtitle: 'مواجهة فرعون ويوم الزينة وإيمان السحرة',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(20).mp3',
  ),
  ProphetStoryEpisode(
    number: 21,
    title: 'موسى عليه السلام (4)',
    subtitle: 'انفلاق البحر وغرق فرعون وخروج بني إسرائيل',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(21).mp3',
  ),
  ProphetStoryEpisode(
    number: 22,
    title: 'موسى عليه السلام (5)',
    subtitle: 'فتنة العجل وقصة البقرة وقارون',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(22).mp3',
  ),
  ProphetStoryEpisode(
    number: 23,
    title: 'موسى والخضر عليهما السلام',
    subtitle: 'رحلة طلب العلم والحكم الخفية الثلاث',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(23).mp3',
  ),
  ProphetStoryEpisode(
    number: 24,
    title: 'يوشع بن نون وداود عليهما السلام',
    subtitle: 'فتح بيت المقدس وطالوت وجالوت وملك داود',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(24).mp3',
  ),
  ProphetStoryEpisode(
    number: 25,
    title: 'سليمان عليه السلام (1)',
    subtitle: 'الملك العظيم وتسخير الجن والريح ومنطق الطير',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(25).mp3',
  ),
  ProphetStoryEpisode(
    number: 26,
    title: 'سليمان عليه السلام (2)',
    subtitle: 'الهدهد وملكة سبأ ووفاة سليمان عليه السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(26).mp3',
  ),
  ProphetStoryEpisode(
    number: 27,
    title: 'يونس عليه السلام',
    subtitle: 'ذو النون ودعاؤه في الظلمات وإيمان قومه',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(27).mp3',
  ),
  ProphetStoryEpisode(
    number: 28,
    title: 'زكريا ويحيى عليهما السلام',
    subtitle: 'البشارة بيحيى ومريم عليها السلام',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(28).mp3',
  ),
  ProphetStoryEpisode(
    number: 29,
    title: 'عيسى عليه السلام (1)',
    subtitle: 'معجزة الميلاد وكلامه في المهد ودعوته',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(29).mp3',
  ),
  ProphetStoryEpisode(
    number: 30,
    title: 'عيسى عليه السلام (2) وخاتمة السلسلة',
    subtitle: 'رفعه إلى السماء وعلامات نزوله وفضل الأنبياء',
    speaker: 'الشيخ نبيل العوضي',
    audioUrl: 'https://archive.org/download/way_12_20160523/1%20(30).mp3',
  ),
];

class ProphetsAudioController extends ChangeNotifier {
  ProphetsAudioController._();
  static final ProphetsAudioController instance = ProphetsAudioController._();

  final AudioPlayer _player = AudioPlayer();
  bool _bound = false;
  ProphetStoryEpisode? _current;
  bool _loading = false;
  bool _playing = false;
  double _speed = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  Set<int> _completed = {};
  Set<int> _downloaded = {};
  final Set<int> _downloading = {};
  int? _lastEpisodeNumber;

  ProphetStoryEpisode? get current => _current;
  bool get isLoading => _loading;
  bool get isPlaying => _playing;
  double get speed => _speed;
  Duration get position => _position;
  Duration get duration => _duration;
  String? get error => _error;
  Set<int> get completed => _completed;
  Set<int> get downloaded => _downloaded;
  int? get lastEpisodeNumber => _lastEpisodeNumber;

  bool isDownloading(int num) => _downloading.contains(num);

  Future<void> init() async {
    _ensureBound();
    final prefs = await SharedPreferences.getInstance();
    _completed = (prefs.getStringList('prophets_completed') ?? [])
        .map(int.tryParse)
        .whereType<int>()
        .toSet();
    _lastEpisodeNumber = prefs.getInt('prophets_last_ep');
    await _scanDownloads();
    notifyListeners();
  }

  void _ensureBound() {
    if (_bound) return;
    _bound = true;
    _player.playerStateStream.listen((s) {
      _playing = s.playing;
      _loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed && _current != null) {
        _markCompleted(_current!.number);
      }
      notifyListeners();
    });
    _player.positionStream.listen((p) {
      _position = p;
      notifyListeners();
    });
    _player.durationStream.listen((d) {
      _duration = d ?? Duration.zero;
      notifyListeners();
    });
  }

  Future<File> _localFile(int epNumber) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/prophets_audio');
    if (!await folder.exists()) await folder.create(recursive: true);
    return File('${folder.path}/ep_$epNumber.mp3');
  }

  Future<void> _scanDownloads() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory('${dir.path}/prophets_audio');
      if (!await folder.exists()) return;
      final found = <int>{};
      for (final entity in folder.listSync()) {
        if (entity is File && entity.lengthSync() > 10000) {
          final match = RegExp(r'ep_(\d+)\.mp3$').firstMatch(entity.path);
          if (match != null) {
            final num = int.tryParse(match.group(1)!);
            if (num != null) found.add(num);
          }
        }
      }
      _downloaded = found;
    } catch (_) {}
  }

  Future<void> playEpisode(ProphetStoryEpisode ep) async {
    _ensureBound();
    _error = null;
    if (_current?.number == ep.number && _playing) {
      await _player.pause();
      return;
    }
    try {
      // Avoid overlapping with Quran recitation or Quran Radio
      if (QuranAudioController.instance.isPlaying) {
        await QuranAudioController.instance.togglePlayPause();
      }
      if (QuranRadioController.instance.isPlaying) {
        await QuranRadioController.instance.toggle();
      }
      _current = ep;
      _lastEpisodeNumber = ep.number;
      _loading = true;
      notifyListeners();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('prophets_last_ep', ep.number);

      final local = await _localFile(ep.number);
      if (await local.exists() && await local.length() > 10000) {
        await _player.setFilePath(local.path);
      } else {
        await _player.setUrl(ep.audioUrl);
      }
      await _player.setSpeed(_speed);
      await _player.play();
    } catch (_) {
      _loading = false;
      _playing = false;
      _error = 'تعذر تشغيل الحلقة — تأكد من اتصال الإنترنت أو حمّلها للاستماع أوفلاين.';
      notifyListeners();
    }
  }

  Future<void> togglePlay() async {
    if (_current == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> seek(Duration target) async {
    final maxMs = _duration.inMilliseconds;
    final clamped = target.inMilliseconds.clamp(0, maxMs > 0 ? maxMs : 0);
    await _player.seek(Duration(milliseconds: clamped));
  }

  Future<void> seekBy(Duration delta) => seek(_position + delta);

  Future<void> cycleSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 0.75];
    final next = speeds[(speeds.indexOf(_speed) + 1) % speeds.length];
    _speed = next;
    await _player.setSpeed(next);
    notifyListeners();
  }

  Future<void> stop() async {
    await _player.stop();
    _current = null;
    _playing = false;
    _loading = false;
    notifyListeners();
  }

  Future<void> downloadEpisode(ProphetStoryEpisode ep) async {
    if (_downloading.contains(ep.number) || _downloaded.contains(ep.number)) {
      return;
    }
    _downloading.add(ep.number);
    notifyListeners();
    try {
      final res = await http
          .get(Uri.parse(ep.audioUrl))
          .timeout(const Duration(seconds: 90));
      if (res.statusCode == 200 && res.bodyBytes.length > 10000) {
        final file = await _localFile(ep.number);
        await file.writeAsBytes(res.bodyBytes, flush: true);
        _downloaded.add(ep.number);
      }
    } catch (_) {
      _error = 'تعذر تحميل الحلقة، حاول مجددًا عند توفر اتصال مستقر.';
    } finally {
      _downloading.remove(ep.number);
      notifyListeners();
    }
  }

  Future<void> _markCompleted(int epNumber) async {
    _completed.add(epNumber);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'prophets_completed',
      _completed.map((e) => e.toString()).toList(),
    );
    notifyListeners();
  }
}

class ProphetsStoriesPage extends StatefulWidget {
  const ProphetsStoriesPage({super.key});

  @override
  State<ProphetsStoriesPage> createState() => _ProphetsStoriesPageState();
}

class _ProphetsStoriesPageState extends State<ProphetsStoriesPage> {
  final _ctrl = ProphetsAudioController.instance;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _ctrl.init();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: Listenable.merge([_ctrl, AudioSleepTimer.instance]),
      builder: (context, _) {
        final visible = prophetStoryCatalog.where((e) {
          if (_query.trim().isEmpty) return true;
          final q = _query.trim();
          return e.title.contains(q) ||
              e.subtitle.contains(q) ||
              '${e.number}' == q;
        }).toList();

        final resumeEp = _ctrl.lastEpisodeNumber != null
            ? prophetStoryCatalog.firstWhere(
                (e) => e.number == _ctrl.lastEpisodeNumber,
                orElse: () => prophetStoryCatalog.first,
              )
            : prophetStoryCatalog.first;

        return Scaffold(
          appBar: AppBar(
            title: const Text('قصص الأنبياء صوت'),
            actions: [
              IconButton(
                tooltip: 'مؤقت النوم الصوتي',
                icon: Icon(
                  AudioSleepTimer.instance.isActive
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                ),
                onPressed: () => showSleepTimerSheet(context),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(18),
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
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: AthrPalette.gold.withValues(alpha: 0.65),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                color: AthrPalette.gold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(
                                Icons.podcasts_rounded,
                                color: AthrPalette.goldLight,
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'سلسلة قصص الأنبياء الكاملة',
                                    style: TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 21,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'الشيخ نبيل العوضي · 30 حلقة صوتية · أتممت ${_ctrl.completed.length}/30',
                                    style: TextStyle(
                                      color: AthrPalette.inkDark
                                          .withValues(alpha: 0.8),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AthrPalette.gold,
                              foregroundColor: AthrPalette.petroleumDeep,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              _ctrl.playEpisode(resumeEp);
                            },
                            icon: Icon(
                              _ctrl.current?.number == resumeEp.number &&
                                      _ctrl.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            label: Text(
                              _ctrl.lastEpisodeNumber != null
                                  ? 'أكمل: ${resumeEp.title}'
                                  : 'ابدأ الاستماع من الحلقة الأولى',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_ctrl.error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      _ctrl.error!,
                      style: const TextStyle(
                        color: AthrPalette.danger,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search_rounded),
                      hintText: 'ابحث باسم النبي أو رقم الحلقة...',
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final ep = visible[i];
                      final isActive = _ctrl.current?.number == ep.number;
                      final isDone = _ctrl.completed.contains(ep.number);
                      final isOffline = _ctrl.downloaded.contains(ep.number);
                      final isDl = _ctrl.isDownloading(ep.number);

                      return SatinCard(
                        darkAccent: isActive,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        onTap: () => _ctrl.playEpisode(ep),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isActive
                                    ? AthrPalette.gold
                                    : (isDone
                                        ? AthrPalette.success
                                        : AthrPalette.petroleumDeep),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: isActive && _ctrl.isLoading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: AthrPalette.petroleumDeep,
                                      ),
                                    )
                                  : isActive
                                      ? Icon(
                                          _ctrl.isPlaying
                                              ? Icons.pause_rounded
                                              : Icons.play_arrow_rounded,
                                          color: AthrPalette.petroleumDeep,
                                        )
                                      : Text(
                                          '${ep.number}',
                                          style: const TextStyle(
                                            color: AthrPalette.goldLight,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ep.title,
                                    style: TextStyle(
                                      fontFamily: 'Amiri',
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: isActive
                                          ? AthrPalette.goldLight
                                          : null,
                                    ),
                                  ),
                                  Text(
                                    ep.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isActive
                                          ? AthrPalette.inkDark
                                              .withValues(alpha: 0.82)
                                          : (isDark
                                              ? AthrPalette.inkMutedDark
                                              : AthrPalette.inkMutedLight),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isOffline)
                              Icon(
                                Icons.offline_pin_rounded,
                                size: 19,
                                color: isActive
                                    ? AthrPalette.goldLight
                                    : AthrPalette.success,
                              )
                            else
                              IconButton(
                                tooltip: 'تحميل للاستماع أوفلاين',
                                icon: isDl
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        Icons.download_for_offline_outlined,
                                        size: 20,
                                        color: isActive
                                            ? AthrPalette.goldLight
                                            : null,
                                      ),
                                onPressed: isDl
                                    ? null
                                    : () => _ctrl.downloadEpisode(ep),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                if (_ctrl.current != null) _buildPlayerDock(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlayerDock(BuildContext context) {
    final ep = _ctrl.current!;
    final totalMs = _ctrl.duration.inMilliseconds;
    final posMs = _ctrl.position.inMilliseconds.clamp(0, totalMs > 0 ? totalMs : 1);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: AthrPalette.petroleumDeep,
        border: Border(
          top: BorderSide(
            color: AthrPalette.gold.withValues(alpha: 0.55),
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ep.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AthrPalette.goldLight,
                        fontFamily: 'Amiri',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      ep.speaker,
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'مشاركة كبطاقة',
                icon: const Icon(
                  Icons.share_outlined,
                  color: AthrPalette.goldLight,
                  size: 19,
                ),
                onPressed: () => showAthrShareCardSheet(
                  context,
                  heading: 'قصص الأنبياء في القرآن',
                  body: '${ep.title}\n${ep.subtitle}',
                  reference: ep.speaker,
                ),
              ),
              TextButton(
                onPressed: _ctrl.cycleSpeed,
                child: Text(
                  '${_ctrl.speed}x',
                  style: const TextStyle(
                    color: AthrPalette.goldLight,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.close_rounded,
                  color: AthrPalette.inkDark,
                  size: 19,
                ),
                onPressed: _ctrl.stop,
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
            ),
            child: Slider(
              value: totalMs > 0 ? posMs / totalMs : 0,
              activeColor: AthrPalette.gold,
              inactiveColor: Colors.white.withValues(alpha: 0.18),
              onChanged: totalMs > 0
                  ? (v) => _ctrl.seek(
                        Duration(milliseconds: (v * totalMs).round()),
                      )
                  : null,
            ),
          ),
          Row(
            children: [
              Text(
                _fmt(_ctrl.position),
                style: const TextStyle(
                  color: AthrPalette.inkDark,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'ترجيع 15 ثانية',
                icon: const Icon(
                  Icons.replay_10_rounded,
                  color: AthrPalette.inkDark,
                ),
                onPressed: () => _ctrl.seekBy(const Duration(seconds: -15)),
              ),
              IconButton(
                iconSize: 38,
                color: AthrPalette.goldLight,
                icon: Icon(
                  _ctrl.isPlaying
                      ? Icons.pause_circle_filled_rounded
                      : Icons.play_circle_filled_rounded,
                ),
                onPressed: _ctrl.togglePlay,
              ),
              IconButton(
                tooltip: 'تقديم 15 ثانية',
                icon: const Icon(
                  Icons.forward_10_rounded,
                  color: AthrPalette.inkDark,
                ),
                onPressed: () => _ctrl.seekBy(const Duration(seconds: 15)),
              ),
              const Spacer(),
              Text(
                _fmt(_ctrl.duration),
                style: const TextStyle(
                  color: AthrPalette.inkDark,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
