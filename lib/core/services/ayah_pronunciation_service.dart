import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import '../../features/prophets_stories.dart';
import '../../features/quran_audio.dart';
import '../../features/quran_radio.dart';

class AyahReciterOption {
  const AyahReciterOption({
    required this.id,
    required this.name,
    required this.folder,
  });

  final String id;
  final String name;
  final String folder;
}

const ayahReciters = <AyahReciterOption>[
  AyahReciterOption(
    id: 'husary',
    name: 'الحصري (لتعلّم النطق)',
    folder: 'Husary_128kbps',
  ),
  AyahReciterOption(
    id: 'minshawy',
    name: 'المنشاوي',
    folder: 'Minshawy_Murattal_128kbps',
  ),
  AyahReciterOption(
    id: 'afasy',
    name: 'العفاسي',
    folder: 'Alafasy_128kbps',
  ),
];

/// Plays individual Quran verses (Ayah-by-Ayah) via EveryAyah CDN so users can
/// tap any verse to hear its exact Tajweed pronunciation by a master Sheikh.
class AyahPronunciationPlayer extends ChangeNotifier {
  AyahPronunciationPlayer._();
  static final AyahPronunciationPlayer instance = AyahPronunciationPlayer._();

  final AudioPlayer _player = AudioPlayer();
  bool _bound = false;
  String _reciterId = 'husary';
  String? _activeKey;
  bool _loading = false;
  bool _playing = false;
  String? _error;

  String get reciterId => _reciterId;
  String? get activeKey => _activeKey;
  bool get isLoading => _loading;
  bool get isPlaying => _playing;
  String? get error => _error;

  AyahReciterOption get currentReciter => ayahReciters.firstWhere(
        (r) => r.id == _reciterId,
        orElse: () => ayahReciters.first,
      );

  static String verseAudioUrl(int surah, int ayah, String folder) {
    final s = surah.toString().padLeft(3, '0');
    final a = ayah.toString().padLeft(3, '0');
    return 'https://everyayah.com/data/$folder/$s$a.mp3';
  }

  void selectReciter(String id) {
    _reciterId = id;
    notifyListeners();
  }

  void _ensureBound() {
    if (_bound) return;
    _bound = true;
    _player.playerStateStream.listen((state) {
      _playing = state.playing;
      _loading = state.processingState == ProcessingState.loading ||
          state.processingState == ProcessingState.buffering;
      if (state.processingState == ProcessingState.completed) {
        _playing = false;
      }
      notifyListeners();
    });
  }

  Future<void> playVerse(int surah, int ayah) async {
    _ensureBound();
    _error = null;
    final key = '${surah}_$ayah';
    if (_activeKey == key && _playing) {
      await _player.pause();
      return;
    }
    try {
      // Pause any background audio so verse pronunciation is crystal clear
      if (QuranAudioController.instance.isPlaying) {
        await QuranAudioController.instance.togglePlayPause();
      }
      if (QuranRadioController.instance.isPlaying) {
        await QuranRadioController.instance.toggle();
      }
      if (ProphetsAudioController.instance.isPlaying) {
        await ProphetsAudioController.instance.togglePlay();
      }
      _activeKey = key;
      _loading = true;
      notifyListeners();
      final url = verseAudioUrl(surah, ayah, currentReciter.folder);
      await _player.setUrl(url);
      await _player.play();
    } catch (_) {
      _loading = false;
      _playing = false;
      _error = 'تعذر تشغيل نطق الآية — تأكد من اتصال الإنترنت.';
      notifyListeners();
    }
  }

  Future<void> stop() async {
    await _player.stop();
    _playing = false;
    _loading = false;
    notifyListeners();
  }
}
