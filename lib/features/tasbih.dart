import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> {
  static const defaults = [
    'سبحان الله',
    'الحمد لله',
    'الله أكبر',
    'لا إله إلا الله',
    'أستغفر الله العظيم',
    'اللهم صل على محمد',
  ];

  final settings = AppSettingsController.instance;
  SharedPreferences? _prefs;
  String _phrase = defaults.first;
  List<String> _phrases = [...defaults];
  int _count = 0;
  int _goal = 33;
  int _total = 0;
  DateTime? _lastTapAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!settings.isLoaded) await settings.load(overridePrefs: p);
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _phrases = [...defaults, ...(p.getStringList('tasbih_custom') ?? [])];
      _phrase = p.getString('tasbih_phrase') ?? defaults.first;
      if (!_phrases.contains(_phrase)) _phrase = defaults.first;
      _count = p.getInt('tasbih_$_phrase') ?? 0;
      _goal = p.getInt('tasbih_goal') ?? 33;
      _total = p.getInt('tasbih_total') ?? 0;
    });
  }

  void _change(int delta) {
    if (delta < 0 && _count == 0) return;
    if (delta > 0 && settings.tasbihGuard) {
      final now = DateTime.now();
      if (_lastTapAt != null &&
          now.difference(_lastTapAt!) < const Duration(milliseconds: 110)) {
        return;
      }
      _lastTapAt = now;
    }

    setState(() {
      _count = (_count + delta).clamp(0, 2147483647);
      if (delta > 0) _total += delta;
    });
    _prefs?.setInt('tasbih_$_phrase', _count);
    if (delta > 0) {
      _prefs?.setInt('tasbih_total', _total);
      settings.recordTasbihIncrement(delta);
      if (settings.hapticsEnabled) {
        if (_goal > 0 && _count == _goal) {
          HapticFeedback.mediumImpact();
        } else {
          HapticFeedback.selectionClick();
        }
      }
      if (settings.soundEnabled) {
        PlatformBridge.playFeedbackTone();
      }
    }
  }

  Future<void> _addCustomPhrase() async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة ذكر خاص'),
        content: TextField(
          controller: ctrl,
          maxLength: 300,
          maxLines: 2,
          decoration: const InputDecoration(hintText: 'اكتب الذكر كاملًا'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted || added == null || added.isEmpty) return;
    if (_phrases.contains(added)) {
      setState(() {
        _phrase = added;
        _count = _prefs?.getInt('tasbih_$added') ?? 0;
      });
      return;
    }
    setState(() {
      _phrases.add(added);
      _phrase = added;
      _count = 0;
    });
    _prefs?.setStringList(
      'tasbih_custom',
      _phrases.skip(defaults.length).toList(),
    );
    _prefs?.setString('tasbih_phrase', added);
  }

  Future<void> _setGoal(int value) async {
    setState(() => _goal = value);
    await _prefs?.setInt('tasbih_goal', value);
  }

  Future<void> _pickCustomGoal() async {
    final ctrl = TextEditingController(text: '$_goal');
    final custom = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('هدف مخصص'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'العدد المطلوب'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final val = int.tryParse(ctrl.text.trim());
              if (val != null && val > 0 && val <= 100000) {
                Navigator.pop(ctx, val);
              }
            },
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (custom != null) await _setGoal(custom);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) {
        final goalProgress =
            _goal == 0 ? (_count % 33) / 33.0 : (_count / _goal).clamp(0.0, 1.0);
        final reached = _goal > 0 && _count >= _goal;
        final now = DateTime.now();
        final todayCount = settings.tasbihCountOn(now);
        final weekCount = settings.tasbihCountRange(7, today: now);
        final monthCount = settings.tasbihCountRange(30, today: now);

        return Scaffold(
          appBar: AppBar(
            title: const Text('السبحة الإلكترونية'),
            actions: [
              IconButton(
                tooltip: 'الإحصائيات والوضع البسيط',
                icon: const Icon(Icons.insights_rounded),
                onPressed: () => _showStatsSheet(
                  context,
                  todayCount: todayCount,
                  weekCount: weekCount,
                  monthCount: monthCount,
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final oneHand = settings.tasbihOneHand;
                final ringSize =
                    constraints.maxHeight < 650 ? 200.0 : 232.0;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  children: [
                    SatinCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          IconButton.filled(
                            tooltip: 'إضافة ذكر خاص',
                            onPressed: _addCustomPhrase,
                            icon: const Icon(Icons.add_rounded),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: _phrase,
                              underline: const SizedBox.shrink(),
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontFamily: 'Amiri',
                                    fontSize: 21,
                                    fontWeight: FontWeight.bold,
                                  ),
                              items: _phrases
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(
                                        p,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (p) {
                                if (p == null) return;
                                setState(() {
                                  _phrase = p;
                                  _count = _prefs?.getInt('tasbih_$p') ?? 0;
                                });
                                _prefs?.setString('tasbih_phrase', p);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: oneHand ? 36 : 14),
                    SatinCard(
                      darkAccent: true,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Text(
                            _phrase,
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AthrPalette.inkDark,
                              fontFamily: 'Amiri',
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Semantics(
                            button: true,
                            label: 'التسبيح، العدد $_count',
                            child: InkWell(
                              key: const Key('tasbih-tap'),
                              customBorder: const CircleBorder(),
                              onTap: () => _change(1),
                              child: AnimatedProgressRing(
                                progress: goalProgress,
                                size: ringSize,
                                strokeWidth: 9,
                                trackColor: Colors.white.withValues(alpha: 0.14),
                                progressColor: reached
                                    ? AthrPalette.goldLight
                                    : AthrPalette.gold,
                                child: Container(
                                  width: ringSize - 26,
                                  height: ringSize - 26,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(
                                      begin: Alignment.topRight,
                                      end: Alignment.bottomLeft,
                                      colors: reached
                                          ? const [
                                              AthrPalette.goldLight,
                                              AthrPalette.gold,
                                            ]
                                          : const [
                                              AthrPalette.petroleumMid,
                                              AthrPalette.petroleumDeep,
                                            ],
                                    ),
                                    border: Border.all(
                                      color: AthrPalette.gold.withValues(alpha: 0.65),
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AnimatedSwitcher(
                                        duration: AthrMotion.duration(
                                          context,
                                          AthrDurations.fast,
                                          userOverride: settings.reduceMotion,
                                        ),
                                        child: Text(
                                          '$_count',
                                          key: ValueKey(_count),
                                          style: TextStyle(
                                            color: reached
                                                ? AthrPalette.petroleumDeep
                                                : AthrPalette.inkDark,
                                            fontSize: 56,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _goal == 0
                                            ? 'عدّ مفتوح'
                                            : reached
                                                ? 'أتممت الهدف ($_goal)'
                                                : 'الهدف: $_goal',
                                        style: TextStyle(
                                          color: reached
                                              ? AthrPalette.petroleumDeep
                                              : AthrPalette.goldLight,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'المس الدائرة للتسبيح · اليوم: $todayCount · الإجمالي: $_total',
                            style: const TextStyle(
                              color: AthrPalette.goldLight,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final g in [33, 100, 1000, 0])
                          ChoiceChip(
                            label: Text(g == 0 ? 'مفتوح' : '$g'),
                            selected: _goal == g,
                            onSelected: (_) => _setGoal(g),
                          ),
                        ActionChip(
                          avatar: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('هدف مخصص'),
                          onPressed: _pickCustomGoal,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        TextButton.icon(
                          onPressed: () => _change(-1),
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: const Text('تراجع'),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final yes = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('تصفير عداد الذكر؟'),
                                content: Text('سيتم تصفير عداد "$_phrase".'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx, false),
                                    child: const Text('إلغاء'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.pop(ctx, true),
                                    child: const Text('تصفير'),
                                  ),
                                ],
                              ),
                            );
                            if (yes == true && mounted) _change(-_count);
                          },
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('تصفير'),
                        ),
                        FilterChip(
                          label: const Text('بيد واحدة'),
                          selected: settings.tasbihOneHand,
                          onSelected: (v) => settings.setTasbihOneHand(v),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _showStatsSheet(
    BuildContext context, {
    required int todayCount,
    required int weekCount,
    required int monthCount,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => AnimatedBuilder(
        animation: settings,
        builder: (ctx, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'سجل السبحة والإعدادات',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _miniStat('اليوم', '$todayCount'),
                    const SizedBox(width: 8),
                    _miniStat('آخر 7 أيام', '$weekCount'),
                    const SizedBox(width: 8),
                    _miniStat('آخر 30 يومًا', '$monthCount'),
                  ],
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  title: const Text('الاهتزاز عند التسبيح'),
                  value: settings.hapticsEnabled,
                  onChanged: settings.setHapticsEnabled,
                ),
                SwitchListTile(
                  title: const Text('صوت نقرة لطيف'),
                  value: settings.soundEnabled,
                  onChanged: settings.setSoundEnabled,
                ),
                SwitchListTile(
                  title: const Text('منع الضغطات العرضية السريعة'),
                  value: settings.tasbihGuard,
                  onChanged: settings.setTasbihGuard,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Expanded(
      child: SatinCard(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            Text(label, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
