import 'package:flutter/material.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'prophets_stories.dart';

/// Super Admin control screen for managing all 4 audio library categories:
/// Prophets Stories, Seerah, Sahaba Stories, and Tawasheeh & Ibtihalat.
/// Saves directly to Firestore `content/audio_library` (`published: true`).
class AdminAudioLibraryPage extends StatefulWidget {
  const AdminAudioLibraryPage({super.key, this.onAudit});
  final Future<void> Function(String action, String target)? onAudit;

  @override
  State<AdminAudioLibraryPage> createState() => _AdminAudioLibraryPageState();
}

class _AdminAudioLibraryPageState extends State<AdminAudioLibraryPage> {
  final _ctrl = ProphetsAudioController.instance;
  late List<ProphetStoryEpisode> _items;
  String _category = 'prophets';
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _items = List<ProphetStoryEpisode>.from(_ctrl.allEpisodes);
    _ctrl.syncFromCloud().then((_) {
      if (mounted && !_dirty) {
        setState(() => _items = List<ProphetStoryEpisode>.from(_ctrl.allEpisodes));
      }
    });
  }

  Future<void> _saveToCloud() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await _ctrl.saveCloudLibrary(_items);
      await widget.onAudit?.call(
        'update_audio_library',
        'audio_library (${_items.length} episodes)',
      );
      if (mounted) {
        setState(() => _dirty = false);
        showAthrSnack(context, 'تم حفظ ونشر المكتبة الصوتية لجميع المستخدمين ✓');
      }
    } catch (e) {
      if (mounted) {
        showAthrSnack(context, 'تعذر الحفظ السحابي: $e');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openEditor({ProphetStoryEpisode? existing, int? index}) async {
    final catItems = _items.where((e) => e.category == _category).toList();
    final numCtrl = TextEditingController(
      text: '${existing?.number ?? (catItems.length + 1)}',
    );
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final subCtrl = TextEditingController(text: existing?.subtitle ?? '');
    final speakerCtrl = TextEditingController(
      text: existing?.speaker ??
          (_category == 'tawasheeh'
              ? 'الشيخ سيد النقشبندي'
              : 'الشيخ نبيل العوضي'),
    );
    final urlCtrl = TextEditingController(text: existing?.audioUrl ?? '');
    var selectedCat = existing?.category ?? _category;

    final saved = await showDialog<ProphetStoryEpisode>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(existing == null ? 'إضافة حلقة / مقطع جديد' : 'تعديل المقطع'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedCat,
                  decoration: const InputDecoration(labelText: 'القسم'),
                  items: audioLibraryCategories
                      .map(
                        (c) => DropdownMenuItem(value: c.$1, child: Text(c.$2)),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModal(() => selectedCat = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: numCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'رقم الحلقة'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الحلقة / الابتهال'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: subCtrl,
                  decoration: const InputDecoration(labelText: 'وصف مختصر'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: speakerCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الشيخ / المبتهل'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: urlCtrl,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'رابط الصوت المباشر (MP3 URL)',
                    hintText: 'https://...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () {
                final title = titleCtrl.text.trim();
                final url = urlCtrl.text.trim();
                if (title.isEmpty || !url.startsWith('http')) return;
                Navigator.pop(
                  ctx,
                  ProphetStoryEpisode(
                    category: selectedCat,
                    number: int.tryParse(numCtrl.text.trim()) ?? 1,
                    title: title,
                    subtitle: subCtrl.text.trim(),
                    speaker: speakerCtrl.text.trim(),
                    audioUrl: url,
                  ),
                );
              },
              child: const Text('حفظ في القائمة'),
            ),
          ],
        ),
      ),
    );
    numCtrl.dispose();
    titleCtrl.dispose();
    subCtrl.dispose();
    speakerCtrl.dispose();
    urlCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (index != null) {
        _items[index] = saved;
      } else {
        _items.add(saved);
      }
      _dirty = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleEntries = _items
        .asMap()
        .entries
        .where((e) => e.value.category == _category)
        .toList()
      ..sort((a, b) => a.value.number.compareTo(b.value.number));

    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة القصص والتواشيح'),
        actions: [
          IconButton(
            tooltip: 'إضافة حلقة جديدة',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openEditor(),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _dirty ? AthrPalette.gold : AthrPalette.petroleum,
              foregroundColor:
                  _dirty ? AthrPalette.petroleumDeep : AthrPalette.inkDark,
            ),
            onPressed: _saving ? null : _saveToCloud,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload_outlined),
            label: Text(
              _saving
                  ? 'جارٍ النشر السحابي...'
                  : 'حفظ ونشر جميع التعديلات (${_items.length} مقطع)',
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              itemCount: audioLibraryCategories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final (id, label, _) = audioLibraryCategories[i];
                return ChoiceChip(
                  label: Text(label),
                  selected: _category == id,
                  onSelected: (_) => setState(() => _category = id),
                );
              },
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              itemCount: visibleEntries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final entry = visibleEntries[i];
                final ep = entry.value;
                return SatinCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AthrPalette.petroleumDeep,
                        child: Text(
                          '${ep.number}',
                          style: const TextStyle(
                            color: AthrPalette.goldLight,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ep.title,
                              style: const TextStyle(
                                fontFamily: 'Amiri',
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${ep.speaker} · ${ep.audioUrl}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'تعديل',
                        icon: const Icon(Icons.edit_outlined, size: 19),
                        onPressed: () =>
                            _openEditor(existing: ep, index: entry.key),
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AthrPalette.danger,
                          size: 19,
                        ),
                        onPressed: () => setState(() {
                          _items.removeAt(entry.key);
                          _dirty = true;
                        }),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
