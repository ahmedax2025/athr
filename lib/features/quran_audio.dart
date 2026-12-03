import 'dart:async';
import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

class _AthrQuranAudioHandler extends BaseAudioHandler with SeekHandler {
  _AthrQuranAudioHandler(this.player, this.onNext, this.onPrev) {
    player.playbackEventStream.listen((event) {
      playbackState.add(
        playbackState.value.copyWith(
          controls: [
            MediaControl.skipToPrevious,
            player.playing ? MediaControl.pause : MediaControl.play,
            MediaControl.skipToNext,
            MediaControl.stop,
          ],
          systemActions: const {
            MediaAction.seek,
            MediaAction.seekForward,
            MediaAction.seekBackward,
          },
          androidCompactActionIndices: const [0, 1, 2],
          processingState: switch (player.processingState) {
            ProcessingState.idle => AudioProcessingState.idle,
            ProcessingState.loading => AudioProcessingState.loading,
            ProcessingState.buffering => AudioProcessingState.buffering,
            ProcessingState.ready => AudioProcessingState.ready,
            ProcessingState.completed => AudioProcessingState.completed,
          },
          playing: player.playing,
          updatePosition: player.position,
          bufferedPosition: player.bufferedPosition,
          speed: player.speed,
        ),
      );
    });
  }

  final AudioPlayer player;
  final Future<void> Function() onNext;
  final Future<void> Function() onPrev;

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> skipToNext() => onNext();

  @override
  Future<void> skipToPrevious() => onPrev();

  @override
  Future<void> stop() async {
    await player.stop();
    await super.stop();
  }
}

class QuranAudioController extends ChangeNotifier {
  QuranAudioController._();
  static final QuranAudioController instance = QuranAudioController._();

  final AudioPlayer _player = AudioPlayer();
  final cloud = AthrCloudSync.instance;
  final settings = AppSettingsController.instance;

  _AthrQuranAudioHandler? _handler;
  bool _initialized = false;
  bool _initFailed = false;

  String _reciterId = 'minshawi';
  int _surah = 1;
  bool _loadingTrack = false;
  String? _error;
  bool _playingOfflineFile = false;

  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isPlaying = false;

  // Sleep timer
  Timer? _sleepTimer;
  DateTime? _sleepUntil;
  bool _stopAfterSurah = false;

  // Download Queue state
  final Map<String, double> _downloadProgress = {}; // key: '$reciterId:$surah'
  final Set<String> _offlineSurahKeys = {};
  bool _bulkDownloading = false;
  bool _bulkPaused = false;
  bool _cancelBulk = false;
  int _bulkDone = 0;
  int _bulkTotal = 0;
  String? _downloadError;

  String get reciterId => _reciterId;
  int get surah => _surah;
  bool get loadingTrack => _loadingTrack;
  String? get error => _error;
  bool get playingOfflineFile => _playingOfflineFile;
  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _isPlaying;
  bool get hasActiveSession =>
      _isPlaying || _position > Duration.zero || _loadingTrack;
  DateTime? get sleepUntil => _sleepUntil;
  bool get stopAfterSurah => _stopAfterSurah;
  bool get bulkDownloading => _bulkDownloading;
  bool get bulkPaused => _bulkPaused;
  int get bulkDone => _bulkDone;
  int get bulkTotal => _bulkTotal;
  String? get downloadError => _downloadError;

  ReciterItem get currentReciter {
    final list = cloud.reciters;
    return list.firstWhere(
      (r) => r.id == _reciterId,
      orElse: () => list.isNotEmpty
          ? list.first
          : AthrCloudSync.builtInReciters.first,
    );
  }

  double? progressFor(String rId, int s) => _downloadProgress['$rId:$s'];
  bool isDownloaded(String rId, int s) => _offlineSurahKeys.contains('$rId:$s');

  int downloadedCountFor(String rId) => _offlineSurahKeys
      .where((k) => k.startsWith('$rId:'))
      .length;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;
    await cloud.loadCached();
    final prefs = await SharedPreferences.getInstance();
    _reciterId = prefs.getString('audio_last_reciter') ??
        (cloud.reciters.isNotEmpty ? cloud.reciters.first.id : 'minshawi');
    _surah = (prefs.getInt('audio_last_surah') ?? 1).clamp(1, 114);
    final savedPos = prefs.getInt('audio_last_pos_ms') ?? 0;
    if (savedPos > 0) {
      _position = Duration(milliseconds: savedPos);
    }
    await _scanLocalDownloads();

    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      _handler = await AudioService.init(
        builder: () => _AthrQuranAudioHandler(
          _player,
          nextSurah,
          previousSurah,
        ),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.atharlayanqati.athr.quran_audio',
          androidNotificationChannelName: 'تلاوة القرآن الكريم',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationIcon: 'drawable/ic_stat_athr',
        ),
      );
    } catch (_) {
      // Fallback safely in unit tests or platforms without AudioService host
      _initFailed = true;
    }

    _player.positionStream.listen((pos) {
      _position = pos;
      notifyListeners();
      if (pos.inSeconds % 5 == 0 && pos.inMilliseconds > 0) {
        _savePosition(pos.inMilliseconds);
      }
    });
    _player.durationStream.listen((dur) {
      if (dur != null) {
        _duration = dur;
        notifyListeners();
      }
    });
    _player.playingStream.listen((playing) {
      _isPlaying = playing;
      notifyListeners();
    });
    _player.processingStateStream.listen((state) async {
      if (state == ProcessingState.completed) {
        if (_stopAfterSurah) {
          _stopAfterSurah = false;
          await _player.pause();
          await _player.seek(Duration.zero);
          notifyListeners();
          return;
        }
        if (_surah < 114) {
          await playSurah(_surah + 1);
        }
      }
    });
  }

  Future<void> _savePosition(int ms) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('audio_last_pos_ms', ms);
  }

  Future<Directory> _audioDirForReciter(String reciterId) async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/athr_audio/quran/$reciterId');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<void> _scanLocalDownloads() async {
    try {
      final support = await getApplicationSupportDirectory();
      final root = Directory('${support.path}/athr_audio/quran');
      if (!await root.exists()) return;
      _offlineSurahKeys.clear();
      await for (final entity in root.list(recursive: true)) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          final size = await entity.length();
          if (size < 5000) continue;
          final parts = entity.uri.pathSegments;
          if (parts.length >= 2) {
            final rId = parts[parts.length - 2];
            final name = parts.last.replaceAll('.mp3', '');
            final sNum = int.tryParse(name);
            if (sNum != null && sNum >= 1 && sNum <= 114) {
              _offlineSurahKeys.add('$rId:$sNum');
            }
          }
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> selectReciter(String id, {bool playImmediately = false}) async {
    _reciterId = id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('audio_last_reciter', id);
    await prefs.setInt('audio_last_pos_ms', 0);
    notifyListeners();
    if (playImmediately || _isPlaying) {
      await playSurah(_surah, resumeSavedPosition: false);
    }
  }

  Future<void> playSurah(
    int surahNumber, {
    bool resumeSavedPosition = false,
  }) async {
    await init();
    final target = surahNumber.clamp(1, 114);
    _surah = target;
    _loadingTrack = true;
    _error = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('audio_last_surah', target);
    await prefs.setString('audio_last_reciter', _reciterId);

    final reciter = currentReciter;
    final localDir = await _audioDirForReciter(reciter.id);
    final localFile = File(
      '${localDir.path}/${target.toString().padLeft(3, '0')}.mp3',
    );
    final hasLocal = await localFile.exists() && await localFile.length() > 5000;
    _playingOfflineFile = hasLocal;

    final title = 'سورة ${qcf.getSurahNameArabic(target)}';
    if (_handler != null && !_initFailed) {
      _handler!.mediaItem.add(
        MediaItem(
          id: '${reciter.id}:$target',
          album: 'أثر لا ينقطع · المصحف المرتل',
          title: title,
          artist: reciter.name,
        ),
      );
    }

    try {
      if (hasLocal) {
        await _player.setFilePath(localFile.path);
      } else {
        await _player.setUrl(reciter.surahUrl(target));
      }
      if (resumeSavedPosition) {
        final ms = prefs.getInt('audio_last_pos_ms') ?? 0;
        if (ms > 1500) {
          await _player.seek(Duration(milliseconds: ms));
        }
      } else {
        await prefs.setInt('audio_last_pos_ms', 0);
      }
      _loadingTrack = false;
      notifyListeners();
      await _player.play();
    } catch (e) {
      _loadingTrack = false;
      _error = hasLocal
          ? 'تعذر تشغيل الملف الصوتي المحفوظ لهذه السورة.'
          : 'تعذر الاتصال بمصدر التلاوة؛ تحقق من الإنترنت أو حمّل السورة للاستماع دون إنترنت.';
      notifyListeners();
    }
  }

  Future<void> togglePlayPause() async {
    await init();
    if (_player.playing) {
      await _player.pause();
    } else if (_player.processingState == ProcessingState.idle) {
      await playSurah(_surah, resumeSavedPosition: true);
    } else {
      await _player.play();
    }
  }

  Future<void> seekTo(Duration pos) async {
    await _player.seek(pos);
  }

  Future<void> nextSurah() async {
    await playSurah(_surah < 114 ? _surah + 1 : 1);
  }

  Future<void> previousSurah() async {
    await playSurah(_surah > 1 ? _surah - 1 : 114);
  }

  Future<void> stopPlayback() async {
    _sleepTimer?.cancel();
    _sleepUntil = null;
    _stopAfterSurah = false;
    await _player.stop();
    notifyListeners();
  }

  void setSleepTimer({Duration? after, bool afterSurah = false}) {
    _sleepTimer?.cancel();
    _sleepUntil = null;
    _stopAfterSurah = afterSurah;
    if (after != null) {
      _sleepUntil = DateTime.now().add(after);
      _sleepTimer = Timer(after, () async {
        _sleepUntil = null;
        await _player.pause();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  /// Estimates download size in bytes via HTTP HEAD without downloading full MP3.
  Future<int?> fetchSurahSizeBytes(String rId, int sNum) async {
    final rec = cloud.reciters.firstWhere(
      (r) => r.id == rId,
      orElse: () => currentReciter,
    );
    try {
      final res = await http
          .head(Uri.parse(rec.surahUrl(sNum)))
          .timeout(const Duration(seconds: 8));
      return int.tryParse(res.headers['content-length'] ?? '');
    } catch (_) {
      return null;
    }
  }

  Future<bool> downloadSurah(String rId, int sNum) async {
    await init();
    final key = '$rId:$sNum';
    if (_downloadProgress.containsKey(key)) return false;

    if (settings.wifiOnlyAudioDownload && PlatformBridge.isAndroid) {
      final ok = await PlatformBridge.isUnmeteredNetwork();
      if (!ok) {
        _downloadError = 'تم تفعيل وضع التنزيل عبر Wi-Fi فقط في الإعدادات.';
        notifyListeners();
        return false;
      }
    }

    final rec = cloud.reciters.firstWhere(
      (r) => r.id == rId,
      orElse: () => currentReciter,
    );
    final dir = await _audioDirForReciter(rec.id);
    final fileName = '${sNum.toString().padLeft(3, '0')}.mp3';
    final target = File('${dir.path}/$fileName');
    if (await target.exists() && await target.length() > 5000) {
      _offlineSurahKeys.add(key);
      notifyListeners();
      return true;
    }

    final tmp = File('${target.path}.part');
    _downloadError = null;
    _downloadProgress[key] = 0.02;
    notifyListeners();

    try {
      final existingPartBytes = await tmp.exists() ? await tmp.length() : 0;
      final req = http.Request('GET', Uri.parse(rec.surahUrl(sNum)));
      if (existingPartBytes > 0) {
        req.headers['Range'] = 'bytes=$existingPartBytes-';
      }
      final res = await http.Client().send(req).timeout(
            const Duration(seconds: 45),
          );
      if (res.statusCode != 200 && res.statusCode != 206) {
        _downloadProgress.remove(key);
        _downloadError = 'تعذر تنزيل السورة (HTTP ${res.statusCode})';
        notifyListeners();
        return false;
      }

      final resumeSupported = res.statusCode == 206;
      final contentLen = res.contentLength ?? 0;
      final totalBytes = resumeSupported ? existingPartBytes + contentLen : contentLen;
      var received = resumeSupported ? existingPartBytes : 0;

      final sink = tmp.openWrite(
        mode: resumeSupported ? FileMode.append : FileMode.write,
      );
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          _downloadProgress[key] = (received / totalBytes).clamp(0.02, 0.99);
          notifyListeners();
        }
      }
      await sink.flush();
      await sink.close();

      if (await tmp.length() < 5000) {
        await tmp.delete();
        _downloadProgress.remove(key);
        notifyListeners();
        return false;
      }
      if (await target.exists()) await target.delete();
      await tmp.rename(target.path);
      _offlineSurahKeys.add(key);
      _downloadProgress.remove(key);
      notifyListeners();
      return true;
    } catch (_) {
      _downloadProgress.remove(key);
      _downloadError = 'انقطع الاتصال أثناء التحميل — يمكنك الاستكمال لاحقًا.';
      notifyListeners();
      return false;
    }
  }

  Future<void> downloadSurahBatch(String rId, List<int> surahs) async {
    if (_bulkDownloading) return;
    final pending = surahs.where((s) => !isDownloaded(rId, s)).toList();
    if (pending.isEmpty) return;

    _bulkDownloading = true;
    _bulkPaused = false;
    _cancelBulk = false;
    _bulkDone = 0;
    _bulkTotal = pending.length;
    notifyListeners();

    for (final s in pending) {
      if (_cancelBulk) break;
      while (_bulkPaused && !_cancelBulk) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (_cancelBulk) break;
      await downloadSurah(rId, s);
      _bulkDone++;
      notifyListeners();
    }

    _bulkDownloading = false;
    _bulkPaused = false;
    notifyListeners();
  }

  void pauseOrResumeBulk() {
    if (!_bulkDownloading) return;
    _bulkPaused = !_bulkPaused;
    notifyListeners();
  }

  void cancelBulk() {
    _cancelBulk = true;
    _bulkPaused = false;
    notifyListeners();
  }

  Future<void> deleteDownloadedSurah(String rId, int sNum) async {
    final dir = await _audioDirForReciter(rId);
    final file = File('${dir.path}/${sNum.toString().padLeft(3, '0')}.mp3');
    if (await file.exists()) await file.delete();
    _offlineSurahKeys.remove('$rId:$sNum');
    notifyListeners();
  }

  Future<void> deleteAllForReciter(String rId) async {
    final dir = await _audioDirForReciter(rId);
    if (await dir.exists()) await dir.delete(recursive: true);
    _offlineSurahKeys.removeWhere((k) => k.startsWith('$rId:'));
    notifyListeners();
  }

  Future<int> downloadedBytesForReciter(String rId) async {
    try {
      final dir = await _audioDirForReciter(rId);
      if (!await dir.exists()) return 0;
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.endsWith('.mp3')) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}

/// Non-intrusive bottom Mini Audio Bar pinned seamlessly inside Quran screens
/// whenever audio is playing or paused mid-session.
class MushafMiniAudioBar extends StatelessWidget {
  const MushafMiniAudioBar({super.key, this.onOpenFullPlayer});
  final VoidCallback? onOpenFullPlayer;

  @override
  Widget build(BuildContext context) {
    final audio = QuranAudioController.instance;
    return AnimatedBuilder(
      animation: audio,
      builder: (context, _) {
        if (!audio.hasActiveSession) return const SizedBox.shrink();
        final rec = audio.currentReciter;
        return Material(
          color: AthrPalette.petroleumDeep.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(18),
          elevation: 6,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onOpenFullPlayer ??
                () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const QuranAudioPage(),
                      ),
                    ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: AthrPalette.gold.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.graphic_eq_rounded,
                    color: AthrPalette.goldLight,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'سورة ${qcf.getSurahNameArabic(audio.surah)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AthrPalette.goldLight,
                            fontFamily: 'Amiri',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${rec.name} · ${audio.playingOfflineFile ? 'من الجهاز' : 'بث مباشر'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AthrPalette.inkDark.withValues(alpha: 0.78),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      audio.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_filled_rounded,
                      color: AthrPalette.goldLight,
                      size: 30,
                    ),
                    onPressed: audio.togglePlayPause,
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AthrPalette.inkDark,
                      size: 18,
                    ),
                    onPressed: audio.stopPlayback,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class QuranAudioPage extends StatefulWidget {
  const QuranAudioPage({super.key, this.initialSurah});
  final int? initialSurah;

  @override
  State<QuranAudioPage> createState() => _QuranAudioPageState();
}

class _QuranAudioPageState extends State<QuranAudioPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  final audio = QuranAudioController.instance;
  final cloud = AthrCloudSync.instance;
  final settings = AppSettingsController.instance;
  String _search = '';
  int _reciterDiskBytes = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await audio.init();
    if (widget.initialSurah != null) {
      await audio.playSurah(widget.initialSurah!);
    }
    _refreshDiskSize();
  }

  Future<void> _refreshDiskSize() async {
    final bytes = await audio.downloadedBytesForReciter(audio.reciterId);
    if (mounted) setState(() => _reciterDiskBytes = bytes);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _fmtDur(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    if (d.inHours > 0) {
      return '${d.inHours}:${(d.inMinutes % 60).toString().padLeft(2, '0')}:$s';
    }
    return '$m:$s';
  }

  String _fmtBytes(int bytes) {
    if (bytes <= 0) return '0 م.ب';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} م.ب';
  }

  Future<void> _pickReciterSheet() async {
    final reciters = cloud.reciters;
    String query = '';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = query.trim().isEmpty
              ? reciters
              : reciters
                  .where((r) =>
                      r.name.contains(query.trim()) ||
                      r.riwaya.contains(query.trim()) ||
                      r.kind.contains(query.trim()))
                  .toList();
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(ctx).size.height * 0.72,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'اختر القارئ (${reciters.length})',
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      onChanged: (v) => setSheetState(() => query = v),
                      decoration: InputDecoration(
                        hintText: 'ابحث باسم الشيخ (السديس، القطامي، عبد الباسط...)',
                        prefixIcon: const Icon(Icons.search_rounded),
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView.builder(
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final r = filtered[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: r.id == audio.reciterId
                                  ? AthrPalette.gold
                                  : AthrPalette.petroleum,
                              child: Icon(
                                Icons.record_voice_over_rounded,
                                color: r.id == audio.reciterId
                                    ? AthrPalette.petroleumDeep
                                    : AthrPalette.goldLight,
                              ),
                            ),
                            title: Text(
                              r.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${r.riwaya} · ${r.kind} · محمل: ${audio.downloadedCountFor(r.id)}/114',
                            ),
                            trailing: r.id == audio.reciterId
                                ? const Icon(Icons.check_circle_rounded,
                                    color: AthrPalette.goldDark)
                                : null,
                            onTap: () async {
                              Navigator.pop(ctx);
                              await audio.selectReciter(r.id);
                              _refreshDiskSize();
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickSleepTimer() async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            const ListTile(
              title: Text('مؤقت إيقاف التلاوة',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            for (final min in [15, 30, 45, 60])
              ListTile(
                leading: const Icon(Icons.bedtime_outlined),
                title: Text('إيقاف بعد $min دقيقة'),
                onTap: () {
                  audio.setSleepTimer(after: Duration(minutes: min));
                  Navigator.pop(ctx);
                },
              ),
            ListTile(
              leading: const Icon(Icons.stop_circle_outlined),
              title: const Text('إيقاف عند نهاية السورة الحالية'),
              onTap: () {
                audio.setSleepTimer(afterSurah: true);
                Navigator.pop(ctx);
              },
            ),
            ListTile(
              leading: const Icon(Icons.close_rounded),
              title: const Text('إلغاء المؤقت'),
              onTap: () {
                audio.setSleepTimer();
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([audio, cloud, settings]),
      builder: (context, _) {
        final rec = audio.currentReciter;
        final maxMs = audio.duration.inMilliseconds.clamp(1, 36000000);
        final curMs = audio.position.inMilliseconds.clamp(0, maxMs);

        return Scaffold(
          appBar: AppBar(
            title: const Text('تلاوة القرآن الكريم'),
            actions: [
              IconButton(
                tooltip: 'مؤقت النوم',
                icon: Icon(
                  audio.sleepUntil != null || audio.stopAfterSurah
                      ? Icons.bedtime_rounded
                      : Icons.bedtime_outlined,
                ),
                onPressed: _pickSleepTimer,
              ),
            ],
            bottom: TabBar(
              controller: _tabs,
              indicatorColor: AthrPalette.goldLight,
              labelColor: AthrPalette.goldLight,
              unselectedLabelColor: AthrPalette.inkDark.withValues(alpha: 0.72),
              tabs: const [
                Tab(text: 'السور والاستماع'),
                Tab(text: 'إدارة التحميلات'),
              ],
            ),
          ),
          body: Column(
            children: [
              // Player Header Card
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: SatinCard(
                  darkAccent: true,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickReciterSheet,
                        child: Row(
                          children: [
                            const CircleAvatar(
                              backgroundColor: AthrPalette.gold,
                              foregroundColor: AthrPalette.petroleumDeep,
                              child: Icon(Icons.graphic_eq_rounded),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'سورة ${qcf.getSurahNameArabic(audio.surah)}',
                                    style: const TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontFamily: 'Amiri',
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${rec.name} · ${rec.riwaya} · ${audio.playingOfflineFile ? 'محفوظة على الجهاز' : 'بث عبر الإنترنت'}',
                                    style: TextStyle(
                                      color: AthrPalette.inkDark
                                          .withValues(alpha: 0.82),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Chip(
                              label: Text('تغيير القارئ',
                                  style: TextStyle(fontSize: 11)),
                            ),
                          ],
                        ),
                      ),
                      if (audio.error != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          audio.error!,
                          style: const TextStyle(
                            color: Color(0xFFFFB4AE),
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Slider(
                        value: curMs.toDouble(),
                        max: maxMs.toDouble(),
                        activeColor: AthrPalette.goldLight,
                        inactiveColor: Colors.white.withValues(alpha: 0.2),
                        onChanged: (v) =>
                            audio.seekTo(Duration(milliseconds: v.round())),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _fmtDur(audio.position),
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontSize: 11.5,
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                tooltip: 'السورة السابقة',
                                color: AthrPalette.inkDark,
                                onPressed: audio.previousSurah,
                                icon: const Icon(Icons.skip_previous_rounded),
                              ),
                              IconButton.filled(
                                style: IconButton.styleFrom(
                                  backgroundColor: AthrPalette.gold,
                                  foregroundColor: AthrPalette.petroleumDeep,
                                ),
                                onPressed: audio.loadingTrack
                                    ? null
                                    : audio.togglePlayPause,
                                icon: audio.loadingTrack
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Icon(
                                        audio.isPlaying
                                            ? Icons.pause_rounded
                                            : Icons.play_arrow_rounded,
                                        size: 30,
                                      ),
                              ),
                              IconButton(
                                tooltip: 'السورة التالية',
                                color: AthrPalette.inkDark,
                                onPressed: audio.nextSurah,
                                icon: const Icon(Icons.skip_next_rounded),
                              ),
                            ],
                          ),
                          Text(
                            _fmtDur(audio.duration),
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _buildSurahAudioList(rec),
                    _buildDownloadManager(rec),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSurahAudioList(ReciterItem rec) {
    final surahs = List.generate(114, (i) => i + 1).where((s) {
      if (_search.isEmpty) return true;
      return qcf.getSurahNameArabic(s).contains(_search) || '$s' == _search;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'ابحث باسم السورة أو رقمها...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _search = v.trim()),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            itemCount: surahs.length,
            itemBuilder: (_, idx) {
              final s = surahs[idx];
              final active = audio.surah == s && audio.isPlaying;
              final downloaded = audio.isDownloaded(rec.id, s);
              final dlProg = audio.progressFor(rec.id, s);

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: active
                        ? AthrPalette.gold
                        : AthrPalette.petroleum,
                    child: Text(
                      '$s',
                      style: TextStyle(
                        color: active
                            ? AthrPalette.petroleumDeep
                            : AthrPalette.goldLight,
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  title: Text(
                    'سورة ${qcf.getSurahNameArabic(s)}',
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    downloaded
                        ? 'محفوظة للاستماع دون إنترنت'
                        : '${qcf.getVerseCount(s)} آية',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (dlProg != null)
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            value: dlProg,
                            strokeWidth: 2.5,
                          ),
                        )
                      else
                        IconButton(
                          tooltip: downloaded ? 'حذف الملف' : 'تحميل السورة',
                          icon: Icon(
                            downloaded
                                ? Icons.download_done_rounded
                                : Icons.download_outlined,
                            color: downloaded ? AthrPalette.success : null,
                          ),
                          onPressed: () async {
                            if (downloaded) {
                              await audio.deleteDownloadedSurah(rec.id, s);
                              _refreshDiskSize();
                            } else {
                              final bytes = await audio.fetchSurahSizeBytes(
                                rec.id,
                                s,
                              );
                              if (!mounted) return;
                              if (bytes != null) {
                                showAthrSnack(
                                  context,
                                  'بدء تنزيل السورة (${_fmtBytes(bytes)})...',
                                );
                              }
                              await audio.downloadSurah(rec.id, s);
                              _refreshDiskSize();
                            }
                          },
                        ),
                      IconButton(
                        tooltip: 'تشغيل',
                        icon: Icon(
                          active
                              ? Icons.pause_circle_outline_rounded
                              : Icons.play_circle_outline_rounded,
                        ),
                        onPressed: () =>
                            active ? audio.togglePlayPause() : audio.playSurah(s),
                      ),
                    ],
                  ),
                  onTap: () => audio.playSurah(s),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDownloadManager(ReciterItem rec) {
    final count = audio.downloadedCountFor(rec.id);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: SwitchListTile(
            title: const Text('التنزيل عبر Wi-Fi فقط'),
            subtitle: const Text('حماية باقة الهاتف أثناء تنزيل التلاوات الكبيرة'),
            value: settings.wifiOnlyAudioDownload,
            onChanged: settings.setWifiOnlyAudioDownload,
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'مصحف ${rec.name}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'السور المحملة: $count من 114 · المساحة المستخدمة: ${_fmtBytes(_reciterDiskBytes)}',
                ),
                const SizedBox(height: 12),
                if (audio.bulkDownloading) ...[
                  LinearProgressIndicator(
                    value: audio.bulkTotal == 0
                        ? 0
                        : audio.bulkDone / audio.bulkTotal,
                  ),
                  const SizedBox(height: 8),
                  Text('جاري التنزيل: ${audio.bulkDone} / ${audio.bulkTotal} سورة'),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: audio.pauseOrResumeBulk,
                          icon: Icon(
                            audio.bulkPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                          ),
                          label: Text(
                            audio.bulkPaused ? 'استئناف' : 'إيقاف مؤقت',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: audio.cancelBulk,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('إلغاء'),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('تحميل المصحف الصوتي كاملًا'),
                          content: Text(
                            'سيتم تنزيل جميع السور المتبقية لقارئك (${114 - count} سورة) وحفظها محليًا للاستماع دون إنترنت (يقدّر الحجم الإجمالي عادة بين 600 م.ب و 1.4 ج.ب).',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('بدء التنزيل'),
                            ),
                          ],
                        ),
                      );
                      if (ok == true) {
                        await audio.downloadSurahBatch(
                          rec.id,
                          List.generate(114, (i) => i + 1),
                        );
                        _refreshDiskSize();
                      }
                    },
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: const Text('تحميل المصحف المرتل كاملًا (114 سورة)'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      // Quick pack: Juz Amma (Surahs 78..114) + Al-Fatihah & Al-Kahf
                      await audio.downloadSurahBatch(
                        rec.id,
                        [1, 18, ...List.generate(37, (i) => 78 + i)],
                      );
                      _refreshDiskSize();
                    },
                    icon: const Icon(Icons.library_music_outlined),
                    label: const Text('تحميل سورة الكهف وجزء عمّ (39 سورة)'),
                  ),
                  if (count > 0) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: () async {
                        await audio.deleteAllForReciter(rec.id);
                        _refreshDiskSize();
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('حذف جميع ملفات هذا القارئ'),
                    ),
                  ],
                ],
                if (audio.downloadError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    audio.downloadError!,
                    style: const TextStyle(
                      color: AthrPalette.danger,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
