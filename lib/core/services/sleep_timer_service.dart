import 'dart:async';
import 'package:flutter/material.dart';
import '../../features/prophets_stories.dart';
import '../../features/quran_audio.dart';
import '../../features/quran_radio.dart';
import '../theme/athr_theme.dart';
import '../widgets/athr_components.dart';

/// Shared audio sleep timer that gracefully pauses Quran recitation and
/// Quran Radio when the countdown completes.
class AudioSleepTimer extends ChangeNotifier {
  AudioSleepTimer._();
  static final AudioSleepTimer instance = AudioSleepTimer._();

  Timer? _timer;
  DateTime? _endsAt;

  bool get isActive => _endsAt != null && _endsAt!.isAfter(DateTime.now());

  Duration get remaining {
    final end = _endsAt;
    if (end == null) return Duration.zero;
    final diff = end.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  String get remainingLabel {
    final r = remaining;
    final m = r.inMinutes;
    final s = r.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  void start(Duration duration) {
    cancel();
    _endsAt = DateTime.now().add(duration);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!isActive) {
        _onExpire();
      } else {
        notifyListeners();
      }
    });
    notifyListeners();
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
    _endsAt = null;
    notifyListeners();
  }

  Future<void> _onExpire() async {
    cancel();
    try {
      final audio = QuranAudioController.instance;
      if (audio.isPlaying) {
        await audio.togglePlayPause();
      }
    } catch (_) {}
    try {
      final radio = QuranRadioController.instance;
      if (radio.isPlaying) {
        await radio.toggle();
      }
    } catch (_) {}
    try {
      final prophets = ProphetsAudioController.instance;
      if (prophets.isPlaying) {
        await prophets.togglePlay();
      }
    } catch (_) {}
  }
}

Future<void> showSleepTimerSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AthrPalette.surfaceDark
          : AthrPalette.paperLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: AudioSleepTimer.instance,
        builder: (ctx, _) {
          final timer = AudioSleepTimer.instance;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AthrPalette.gold.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'مؤقت النوم الصوتي',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                          fontFamily: 'Amiri',
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    timer.isActive
                        ? 'يتوقف الصوت تلقائيًا بعد ${timer.remainingLabel}'
                        : 'إيقاف التلاوة أو الإذاعة تلقائيًا بعد المدة المختارة',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [10, 15, 30, 45, 60]
                        .map(
                          (mins) => ChoiceChip(
                            label: Text('$mins دقيقة'),
                            selected: false,
                            onSelected: (_) {
                              timer.start(Duration(minutes: mins));
                              Navigator.pop(ctx);
                              showAthrSnack(
                                context,
                                'تم ضبط مؤقت النوم على $mins دقيقة',
                              );
                            },
                          ),
                        )
                        .toList(),
                  ),
                  if (timer.isActive) ...[
                    const SizedBox(height: 14),
                    TextButton.icon(
                      onPressed: () {
                        timer.cancel();
                        Navigator.pop(ctx);
                        showAthrSnack(context, 'تم إلغاء مؤقت النوم');
                      },
                      icon: const Icon(Icons.timer_off_outlined),
                      label: const Text('إلغاء المؤقت الحالي'),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
