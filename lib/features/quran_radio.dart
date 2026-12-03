import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'quran_audio.dart';

class QuranRadioStation {
  const QuranRadioStation({
    required this.id,
    required this.name,
    required this.url,
    required this.category,
    this.backupUrl = '',
    this.subtitle = '',
  });

  final String id;
  final String name;
  final String url;
  final String backupUrl;
  final String category; // 'classic' | 'famous' | 'general'
  final String subtitle;
}

class QuranRadioController extends ChangeNotifier {
  QuranRadioController._();
  static final QuranRadioController instance = QuranRadioController._();

  final AudioPlayer _player = AudioPlayer();
  QuranRadioStation? _current;
  bool _loading = false;
  bool _playing = false;
  String? _error;
  bool _bound = false;

  QuranRadioStation? get current => _current;
  bool get isLoading => _loading;
  bool get isPlaying => _playing;
  String? get error => _error;

  void _ensureBound() {
    if (_bound) return;
    _bound = true;
    _player.playerStateStream.listen((state) {
      _playing = state.playing;
      _loading = state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;
      notifyListeners();
    });
  }

  Future<void> playStation(QuranRadioStation station) async {
    _ensureBound();
    _error = null;
    if (_current?.url == station.url && _playing) {
      await _player.pause();
      return;
    }
    try {
      // Avoid overlapping with surah player
      final quranAudio = QuranAudioController.instance;
      if (quranAudio.isPlaying) {
        await quranAudio.togglePlayPause();
      }
      _current = station;
      _loading = true;
      notifyListeners();
      try {
        await _player.setUrl(station.url);
        await _player.play();
      } catch (primaryErr) {
        if (station.backupUrl.trim().isNotEmpty &&
            station.backupUrl.trim() != station.url.trim()) {
          await _player.setUrl(station.backupUrl.trim());
          await _player.play();
        } else {
          rethrow;
        }
      }
    } catch (_) {
      _loading = false;
      _playing = false;
      _error = 'تعذر تشغيل الإذاعة — تأكد من اتصال الإنترنت.';
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    _ensureBound();
    if (_current == null) return;
    if (_playing) {
      await _player.pause();
    } else {
      await _player.play();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    _playing = false;
    _loading = false;
    notifyListeners();
  }
}

class QuranRadioPage extends StatefulWidget {
  const QuranRadioPage({super.key});

  @override
  State<QuranRadioPage> createState() => _QuranRadioPageState();
}

class _QuranRadioPageState extends State<QuranRadioPage> {
  final radio = QuranRadioController.instance;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'all'; // all, classic, famous, general
  List<QuranRadioStation> _stations = List.of(_curatedStations);
  bool _fetchingRemote = false;

  static List<QuranRadioStation> get _curatedStations =>
      AthrCloudSync.instance.radioStations
          .map((r) => QuranRadioStation(
                id: r.id,
                name: r.name,
                url: r.url,
                backupUrl: r.backupUrl,
                category: r.category,
                subtitle: r.subtitle,
              ))
          .toList();

  @override
  void initState() {
    super.initState();
    _loadMoreFromApi();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadMoreFromApi() async {
    setState(() => _fetchingRemote = true);
    try {
      final res = await http
          .get(Uri.parse('https://mp3quran.net/api/v3/radios?language=ar'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final raw = (json['radios'] as List<dynamic>? ?? []);
        final existingUrls = _stations.map((s) => s.url).toSet();
        final merged = List<QuranRadioStation>.of(_stations);
        for (final item in raw) {
          final m = Map<String, dynamic>.from(item as Map);
          final url = (m['url'] ?? '').toString().trim();
          final name = (m['name'] ?? '').toString().trim();
          if (url.isEmpty || name.isEmpty || existingUrls.contains(url)) {
            continue;
          }
          existingUrls.add(url);
          final isClassic = name.contains('الباسط') ||
              name.contains('المنشاوي') ||
              name.contains('الحصري') ||
              name.contains('البنا') ||
              name.contains('الطبلاوي') ||
              name.contains('رفعت') ||
              name.contains('مصطفى إسماعيل') ||
              name.contains('جبريل');
          merged.add(QuranRadioStation(
            id: 'api_${m['id']}',
            name: name,
            url: url,
            category: isClassic ? 'classic' : 'general',
            subtitle: 'بث إذاعي مباشر',
          ));
        }
        if (mounted) setState(() => _stations = merged);
      }
    } catch (_) {
      // Offline fallback uses curated stations silently
    } finally {
      if (mounted) setState(() => _fetchingRemote = false);
    }
  }

  List<QuranRadioStation> get _filtered {
    return _stations.where((s) {
      if (_filter != 'all' && s.category != _filter) return false;
      if (_query.isNotEmpty) {
        final q = _query.trim();
        return s.name.contains(q) || s.subtitle.contains(q);
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: radio,
      builder: (context, _) {
        final current = radio.current;
        final list = _filtered;
        return Scaffold(
          appBar: AppBar(
            title: const Text('راديو القرآن الكريم'),
            actions: [
              if (_fetchingRemote)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 14),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AthrPalette.goldLight,
                    ),
                  ),
                ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    // Now-playing dark petroleum card
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            AthrPalette.petroleumDeep,
                            AthrPalette.petroleum,
                          ],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: AthrPalette.gold.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: AthrPalette.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              radio.isPlaying
                                  ? Icons.radio_rounded
                                  : Icons.podcasts_rounded,
                              color: AthrPalette.goldLight,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: radio.isPlaying
                                            ? const Color(0xFF39D98A)
                                            : AthrPalette.goldLight,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      radio.isLoading
                                          ? 'جاري الاتصال بالبث...'
                                          : radio.isPlaying
                                              ? 'بث مباشر الآن'
                                              : 'اختر إذاعة للاستماع',
                                      style: const TextStyle(
                                        color: AthrPalette.goldLight,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  current?.name ?? 'إذاعة القرآن الكريم — القاهرة',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontFamily: 'Amiri',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (radio.error != null)
                                  Text(
                                    radio.error!,
                                    style: const TextStyle(
                                      color: Color(0xFFFFB4A9),
                                      fontSize: 11.5,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AthrPalette.gold,
                              foregroundColor: AthrPalette.petroleumDeep,
                              shape: const CircleBorder(),
                              padding: const EdgeInsets.all(12),
                            ),
                            onPressed: () {
                              if (current == null) {
                                radio.playStation(_curatedStations.first);
                              } else {
                                radio.toggle();
                              }
                            },
                            child: radio.isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: AthrPalette.petroleumDeep,
                                    ),
                                  )
                                : Icon(
                                    radio.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    size: 26,
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث عن إذاعة أو شيخ...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        isDense: true,
                        filled: true,
                        fillColor: isDark
                            ? AthrPalette.surfaceDark
                            : Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AthrPalette.gold.withValues(alpha: 0.25),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip('all', 'الكل (${_stations.length})'),
                          const SizedBox(width: 6),
                          _filterChip('classic', 'إذاعات زمان والكبار'),
                          const SizedBox(width: 6),
                          _filterChip('famous', 'القراء المشهورون'),
                          const SizedBox(width: 6),
                          _filterChip('general', 'إذاعات متنوعة'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: list.length,
                  itemBuilder: (context, idx) {
                    final s = list[idx];
                    final isCurrent = current?.url == s.url;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SatinCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        borderColor: isCurrent
                            ? AthrPalette.gold
                            : null,
                        onTap: () => radio.playStation(s),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? AthrPalette.gold
                                    : AthrPalette.petroleum.withValues(
                                        alpha: isDark ? 0.85 : 0.10,
                                      ),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(
                                isCurrent && radio.isPlaying
                                    ? Icons.graphic_eq_rounded
                                    : Icons.radio_rounded,
                                color: isCurrent
                                    ? AthrPalette.petroleumDeep
                                    : (isDark
                                        ? AthrPalette.goldLight
                                        : AthrPalette.petroleum),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    s.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isCurrent
                                          ? (isDark
                                              ? AthrPalette.goldLight
                                              : AthrPalette.petroleumDeep)
                                          : null,
                                    ),
                                  ),
                                  if (s.subtitle.isNotEmpty)
                                    Text(
                                      s.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isDark
                                            ? AthrPalette.inkDark
                                                .withValues(alpha: 0.72)
                                            : AthrPalette.inkMutedLight,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Icon(
                              isCurrent && radio.isPlaying
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              size: 32,
                              color: isCurrent
                                  ? AthrPalette.goldDark
                                  : AthrPalette.petroleum
                                      .withValues(alpha: 0.75),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _filterChip(String id, String label) {
    final selected = _filter == id;
    return ChoiceChip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => setState(() => _filter = id),
      selectedColor: AthrPalette.petroleum,
      labelStyle: TextStyle(
        color: selected ? AthrPalette.goldLight : null,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
      ),
    );
  }
}
