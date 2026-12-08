import 'package:flutter/material.dart';
import 'package:qcf_quran/qcf_quran.dart' as qcf;
import '../../features/prophets_stories.dart';
import '../../features/quran_audio.dart';
import '../../features/quran_radio.dart';
import '../services/sleep_timer_service.dart';
import '../theme/athr_theme.dart';

/// Sleek floating mini-player bar for active Quran Radio or Surah recitation.
class AthrMiniPlayerBar extends StatelessWidget {
  const AthrMiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context) {
    final radio = QuranRadioController.instance;
    final audio = QuranAudioController.instance;
    final prophets = ProphetsAudioController.instance;
    final sleepTimer = AudioSleepTimer.instance;

    return AnimatedBuilder(
      animation: Listenable.merge([radio, audio, prophets, sleepTimer]),
      builder: (context, _) {
        final prophetsActive = prophets.current != null &&
            (prophets.isPlaying || prophets.isLoading);
        final radioActive = !prophetsActive &&
            radio.current != null &&
            (radio.isPlaying || radio.isLoading);
        final audioActive =
            !prophetsActive && !radioActive && audio.hasActiveSession;

        if (!prophetsActive && !radioActive && !audioActive) {
          return const SizedBox.shrink();
        }

        final title = prophetsActive
            ? prophets.current!.title
            : radioActive
                ? radio.current!.name
                : 'سورة ${qcf.getSurahNameArabic(audio.surah)}';
        final subtitle = prophetsActive
            ? (prophets.isLoading
                ? 'جاري تحميل الحلقة...'
                : 'قصص الأنبياء · ${prophets.current!.speaker}')
            : radioActive
                ? (radio.isLoading
                    ? 'جاري الاتصال بالبث...'
                    : 'راديو القرآن الكريم · مباشر')
                : audio.currentReciter.name;
        final isPlaying = prophetsActive
            ? prophets.isPlaying
            : (radioActive ? radio.isPlaying : audio.isPlaying);

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => prophetsActive
                          ? const ProphetsStoriesPage()
                          : radioActive
                              ? const QuranRadioPage()
                              : const QuranAudioPage(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        AthrPalette.petroleumDeep,
                        AthrPalette.petroleum,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AthrPalette.gold.withValues(alpha: 0.55),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.28),
                        blurRadius: 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AthrPalette.gold.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(
                          prophetsActive
                              ? Icons.podcasts_rounded
                              : radioActive
                                  ? Icons.radio_rounded
                                  : Icons.graphic_eq_rounded,
                          color: AthrPalette.goldLight,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AthrPalette.inkDark,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AthrPalette.goldLight
                                    .withValues(alpha: 0.88),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: sleepTimer.isActive
                            ? 'مؤقت النوم: ${sleepTimer.remainingLabel}'
                            : 'مؤقت النوم الصوتي',
                        onPressed: () => showSleepTimerSheet(context),
                        icon: Icon(
                          sleepTimer.isActive
                              ? Icons.bedtime_rounded
                              : Icons.bedtime_outlined,
                          color: sleepTimer.isActive
                              ? AthrPalette.goldLight
                              : AthrPalette.inkDark.withValues(alpha: 0.78),
                          size: 20,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          if (prophetsActive) {
                            prophets.togglePlay();
                          } else if (radioActive) {
                            radio.toggle();
                          } else {
                            audio.togglePlayPause();
                          }
                        },
                        icon: Icon(
                          isPlaying
                              ? Icons.pause_circle_filled_rounded
                              : Icons.play_circle_filled_rounded,
                          color: AthrPalette.goldLight,
                          size: 30,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () {
                          if (prophetsActive) {
                            prophets.stop();
                          } else if (radioActive) {
                            radio.stop();
                          } else {
                            audio.stopPlayback();
                          }
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          color: AthrPalette.inkDark.withValues(alpha: 0.75),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
