import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/cloud_sync_service.dart';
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
  final cloud = AthrCloudSync.instance;
  SharedPreferences? _prefs;
  String _phrase = defaults.first;
  List<String> _phrases = [...defaults];
  int _count = 0;
  int _goal = 33;
  int _total = 0;
  DateTime? _lastTapAt;
  bool _tappedDown = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<String> _mergePhrases(List<String> customSaved) {
    final remoteDefaults = (cloud.tasbihConfig['defaultPhrases'] as List?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        const <String>[];
    final remoteSuggested = (cloud.tasbihConfig['suggestedPhrases'] as List?)
            ?.map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList() ??
        const <String>[];

    final out = <String>[];
    for (final s in [
      ...defaults,
      ...remoteDefaults,
      ...remoteSuggested,
      ...customSaved,
    ]) {
      if (!out.contains(s)) out.add(s);
    }
    return out;
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!settings.isLoaded) await settings.load(overridePrefs: p);
    await cloud.loadCached(overridePrefs: p);
    if (!mounted) return;
    final customSaved = p.getStringList('tasbih_custom') ?? [];
    final merged = _mergePhrases(customSaved);
    final savedGoal = (cloud.tasbihConfig['defaultGoal'] as num?)?.toInt();
    setState(() {
      _prefs = p;
      _phrases = merged;
      _phrase = p.getString('tasbih_phrase') ?? defaults.first;
      if (!_phrases.contains(_phrase)) _phrase = _phrases.first;
      _count = p.getInt('tasbih_$_phrase') ?? 0;
      _goal = p.getInt('tasbih_goal') ?? (savedGoal ?? 33);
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

  Future<void> _saveCustomList(List<String> customOnly) async {
    await _prefs?.setStringList('tasbih_custom', customOnly);
  }

  List<String> get _customOnly =>
      _prefs?.getStringList('tasbih_custom') ?? const [];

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
      await _prefs?.setString('tasbih_phrase', added);
      return;
    }
    final nextCustom = [..._customOnly, added];
    await _saveCustomList(nextCustom);
    setState(() {
      _phrases = _mergePhrases(nextCustom);
      _phrase = added;
      _count = 0;
    });
    await _prefs?.setString('tasbih_phrase', added);
  }

  Future<void> _editCustomPhrase(String oldPhrase) async {
    final ctrl = TextEditingController(text: oldPhrase);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تعديل الذكر الخاص'),
        content: TextField(
          controller: ctrl,
          maxLength: 300,
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (!mounted ||
        updated == null ||
        updated.isEmpty ||
        updated == oldPhrase) {
      return;
    }
    final oldCount = _prefs?.getInt('tasbih_$oldPhrase') ?? 0;
    final nextCustom = [
      for (final item in _customOnly)
        item == oldPhrase ? updated : item,
    ];
    await _prefs?.setInt('tasbih_$updated', oldCount);
    await _saveCustomList(nextCustom);
    setState(() {
      _phrases = _mergePhrases(nextCustom);
      if (_phrase == oldPhrase) {
        _phrase = updated;
        _count = oldCount;
      }
    });
    await _prefs?.setString('tasbih_phrase', _phrase);
  }

  Future<void> _deleteCustomPhrase(String target) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف الذكر الخاص؟'),
        content: Text('سيتم حذف "$target" من قائمة السبحة.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final nextCustom = _customOnly.where((e) => e != target).toList();
    await _saveCustomList(nextCustom);
    setState(() {
      _phrases = _mergePhrases(nextCustom);
      if (_phrase == target) {
        _phrase = _phrases.first;
        _count = _prefs?.getInt('tasbih_$_phrase') ?? 0;
      }
    });
    await _prefs?.setString('tasbih_phrase', _phrase);
  }

  Future<void> _showPhraseSelectorSheet() async {
    final customSet = _customOnly.toSet();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.88,
          builder: (ctx, scrollCtrl) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'اختر الذكر أو أضف ذكرًا خاصًا',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _addCustomPhrase();
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('إضافة'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.builder(
                  controller: scrollCtrl,
                  itemCount: _phrases.length,
                  itemBuilder: (_, i) {
                    final item = _phrases[i];
                    final isCustom = customSet.contains(item);
                    final itemCount = _prefs?.getInt('tasbih_$item') ?? 0;
                    final selected = item == _phrase;
                    return ListTile(
                      leading: Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected ? AthrPalette.goldDark : null,
                      ),
                      title: Text(
                        item,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text('العداد المحفوظ: $itemCount'),
                      trailing: isCustom
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'تعديل',
                                  icon: const Icon(Icons.edit_outlined, size: 19),
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _editCustomPhrase(item);
                                  },
                                ),
                                IconButton(
                                  tooltip: 'حذف',
                                  icon: const Icon(Icons.delete_outline_rounded, size: 19),
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _deleteCustomPhrase(item);
                                  },
                                ),
                              ],
                            )
                          : null,
                      onTap: () {
                        setState(() {
                          _phrase = item;
                          _count = _prefs?.getInt('tasbih_$item') ?? 0;
                        });
                        _prefs?.setString('tasbih_phrase', item);
                        Navigator.pop(ctx);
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
      animation: Listenable.merge([settings, cloud]),
      builder: (context, _) {
        final goalProgress =
            _goal == 0 ? (_count % 33) / 33.0 : (_count / _goal).clamp(0.0, 1.0);
        final reached = _goal > 0 && _count >= _goal;
        final now = DateTime.now();
        final todayCount = settings.tasbihCountOn(now);
        final weekCount = settings.tasbihCountRange(7, today: now);
        final monthCount = settings.tasbihCountRange(30, today: now);
        final reduce = AthrMotion.reduce(
          context,
          userOverride: settings.reduceMotion,
        );

        return Scaffold(
          appBar: AppBar(
            title: const Text('السبحة الإلكترونية'),
            actions: [
              IconButton(
                tooltip: 'الإحصائيات والإعدادات',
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
                final compact = constraints.maxHeight < 660;
                final ringSize = compact ? 190.0 : 224.0;

                final phraseSelector = SatinCard(
                  onTap: _showPhraseSelectorSheet,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      IconButton.filled(
                        tooltip: 'إضافة ذكر خاص',
                        onPressed: _addCustomPhrase,
                        icon: const Icon(Icons.add_rounded, size: 20),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'الذكر المختار (اضغط للتبديل)',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(fontSize: 10.5),
                            ),
                            Text(
                              _phrase,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down_rounded),
                    ],
                  ),
                );

                final heroCard = SatinCard(
                  darkAccent: true,
                  padding: EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: compact ? 14 : 18,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AthrPalette.gold.withValues(alpha: 0.08),
                              AthrPalette.gold.withValues(alpha: 0.18),
                              AthrPalette.gold.withValues(alpha: 0.08),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AthrPalette.goldLight.withValues(alpha: 0.45),
                            width: 0.9,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color:
                                  AthrPalette.goldLight.withValues(alpha: 0.85),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                _phrase,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AthrPalette.goldLight,
                                  fontFamily: 'Amiri',
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color:
                                  AthrPalette.goldLight.withValues(alpha: 0.85),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: compact ? 12 : 16),
                      Semantics(
                        button: true,
                        label: 'اضغط للتسبيح، العدد $_count',
                        child: GestureDetector(
                          key: const Key('tasbih-tap'),
                          onTapDown: (_) => setState(() => _tappedDown = true),
                          onTapCancel: () =>
                              setState(() => _tappedDown = false),
                          onTap: () {
                            setState(() => _tappedDown = false);
                            _change(1);
                          },
                          child: AnimatedScale(
                            scale: _tappedDown && !reduce ? 0.96 : 1.0,
                            duration: reduce
                                ? Duration.zero
                                : const Duration(milliseconds: 110),
                            child: SizedBox(
                              width: ringSize + 18,
                              height: ringSize + 18,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: Size(ringSize + 18, ringSize + 18),
                                    painter: _OuterTasbihBeadsPainter(
                                      progress: goalProgress,
                                      reached: reached,
                                    ),
                                  ),
                                  AnimatedProgressRing(
                                    progress: goalProgress,
                                    size: ringSize,
                                    strokeWidth: 8,
                                    trackColor:
                                        Colors.white.withValues(alpha: 0.14),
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
                                          color: AthrPalette.gold
                                              .withValues(alpha: 0.72),
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          AnimatedSwitcher(
                                            duration: AthrMotion.duration(
                                              context,
                                              AthrDurations.fast,
                                              userOverride:
                                                  settings.reduceMotion,
                                            ),
                                            child: Text(
                                              '$_count',
                                              key: ValueKey(_count),
                                              style: TextStyle(
                                                color: reached
                                                    ? AthrPalette.petroleumDeep
                                                    : AthrPalette.inkDark,
                                                fontSize: compact ? 48 : 54,
                                                fontWeight: FontWeight.bold,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ),
                                          Text(
                                            reached
                                                ? 'أتممت الهدف ($_goal)'
                                                : 'اضغط للتسبيح',
                                            style: TextStyle(
                                              color: reached
                                                  ? AthrPalette.petroleumDeep
                                                  : AthrPalette.goldLight,
                                              fontFamily: 'Amiri',
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          if (_goal > 0 && !reached)
                                            Text(
                                              '$_count / $_goal',
                                              style: TextStyle(
                                                color: AthrPalette.inkDark
                                                    .withValues(alpha: 0.75),
                                                fontSize: 11,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          _miniStatDark('اليوم', '$todayCount مرة'),
                          _miniStatDark(
                            'الهدف',
                            _goal == 0 ? 'مفتوح' : '$_goal مرة',
                          ),
                          _miniStatDark('الإجمالي', '$_total مرة'),
                        ],
                      ),
                    ],
                  ),
                );

                final goalChips = Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final g in [33, 100, 1000, 0])
                      ChoiceChip(
                        label: Text(g == 0 ? 'مفتوح' : '$g'),
                        selected: _goal == g,
                        onSelected: (_) => _setGoal(g),
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('مخصص'),
                      onPressed: _pickCustomGoal,
                    ),
                  ],
                );

                final actionControls = Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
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
                );

                if (oneHand) {
                  return SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      compact ? 8 : 12,
                      16,
                      12,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 24).clamp(0, 2000),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              phraseSelector,
                              const SizedBox(height: 10),
                              goalChips,
                              const SizedBox(height: 6),
                              actionControls,
                            ],
                          ),
                          const SizedBox(height: 12),
                          heroCard,
                        ],
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    compact ? 8 : 12,
                    16,
                    16,
                  ),
                  children: [
                    phraseSelector,
                    const SizedBox(height: 10),
                    heroCard,
                    const SizedBox(height: 10),
                    goalChips,
                    const SizedBox(height: 6),
                    actionControls,
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _miniStatDark(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AthrPalette.gold.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AthrPalette.goldLight,
              fontWeight: FontWeight.bold,
              fontSize: 13.5,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: AthrPalette.inkDark.withValues(alpha: 0.78),
              fontSize: 10,
            ),
          ),
        ],
      ),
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

class _OuterTasbihBeadsPainter extends CustomPainter {
  const _OuterTasbihBeadsPainter({
    required this.progress,
    required this.reached,
  });

  final double progress;
  final bool reached;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    const count = 33;
    final lit = (progress * count).round();

    for (var i = 0; i < count; i++) {
      final a = -math.pi / 2 + (i / count) * math.pi * 2;
      final pt = Offset(center.dx + r * math.cos(a), center.dy + r * math.sin(a));
      final active = reached || i < lit;
      canvas.drawCircle(
        pt,
        active ? 3.1 : 2.1,
        Paint()
          ..color = active
              ? AthrPalette.goldLight
              : AthrPalette.gold.withValues(alpha: 0.28),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OuterTasbihBeadsPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.reached != reached;
}
