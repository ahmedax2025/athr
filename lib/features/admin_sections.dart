import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/services/cloud_sync_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'charity.dart';
import 'khatma.dart';

class AdminWorkerClient {
  const AdminWorkerClient._();

  static Future<Map<String, String>> _authHeaders() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken(true);
    if (token == null || token.isEmpty) {
      throw StateError('يرجى إعادة تسجيل الدخول بحساب المشرف');
    }
    return {
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  static Future<Map<String, dynamic>> getHealth() async {
    final res = await http
        .get(Uri.parse('${AthrCloudSync.workerBaseUrl}/'))
        .timeout(const Duration(seconds: 10));
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>> getAnalytics() async {
    final headers = await _authHeaders();
    final res = await http
        .get(
          Uri.parse('${AthrCloudSync.workerBaseUrl}/analytics'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 15));
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw StateError(body['error']?.toString() ?? 'analytics_error_${res.statusCode}');
    }
    return body;
  }

  static Future<Map<String, dynamic>> sendBroadcast({
    required String title,
    required String body,
    required bool testOnly,
  }) async {
    final headers = await _authHeaders();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final endpoint = testOnly ? '/broadcast-test' : '/broadcast';
    final payload = {
      'title': title.trim(),
      'body': body.trim(),
      if (testOnly && uid != null) 'uid': uid,
    };
    final res = await http
        .post(
          Uri.parse('${AthrCloudSync.workerBaseUrl}$endpoint'),
          headers: headers,
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 25));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw StateError(data['error']?.toString() ?? 'broadcast_error_${res.statusCode}');
    }
    return data;
  }

  static Future<Map<String, dynamic>> importAdhanAudio({
    required String audioId,
    required String sourceUrl,
  }) async {
    final headers = await _authHeaders();
    final res = await http
        .post(
          Uri.parse('${AthrCloudSync.workerBaseUrl}/adhan/import'),
          headers: headers,
          body: jsonEncode({
            'audioId': audioId,
            'sourceUrl': sourceUrl.trim(),
          }),
        )
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 400) {
      throw StateError(data['error']?.toString() ?? 'import_error_${res.statusCode}');
    }
    return data;
  }
}

class AdminStatCard extends StatelessWidget {
  const AdminStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.subtitle,
    this.darkAccent = false,
  });

  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final bool darkAccent;

  @override
  Widget build(BuildContext context) {
    return SatinCard(
      darkAccent: darkAccent,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: darkAccent ? AthrPalette.goldLight : AthrPalette.petroleum,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: darkAccent
                        ? AthrPalette.inkDark.withValues(alpha: 0.85)
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: darkAccent ? AthrPalette.goldLight : null,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: darkAccent
                    ? AthrPalette.inkDark.withValues(alpha: 0.72)
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AdminMiniBarChart extends StatelessWidget {
  const AdminMiniBarChart({
    super.key,
    required this.title,
    required this.rows,
  });

  final String title;
  final List<({String label, int count})> rows;

  @override
  Widget build(BuildContext context) {
    final maxCount = rows.isEmpty
        ? 1
        : rows.map((r) => r.count).reduce((a, b) => a > b ? a : b).clamp(1, 999999);

    return SatinCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            const Text('لا توجد بيانات كافية بعد', style: TextStyle(fontSize: 12.5))
          else
            SizedBox(
              height: 110,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final r in rows)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              '${r.count}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Flexible(
                              child: FractionallySizedBox(
                                heightFactor: (r.count / maxCount).clamp(0.08, 1.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      begin: Alignment.bottomCenter,
                                      end: Alignment.topCenter,
                                      colors: [
                                        AthrPalette.petroleum,
                                        AthrPalette.gold,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              r.label.length > 4
                                  ? r.label.substring(r.label.length - 4)
                                  : r.label,
                              style: const TextStyle(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Home screen layout, sections visibility, seasonal/Ramadan banner, and draft/publish/rollback.
class AdminHomeManagerView extends StatefulWidget {
  const AdminHomeManagerView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminHomeManagerView> createState() => _AdminHomeManagerViewState();
}

class _AdminHomeManagerViewState extends State<AdminHomeManagerView> {
  late HomeRemoteConfig _draft;
  late TextEditingController _bannerTitle;
  late TextEditingController _bannerBody;
  late TextEditingController _bannerUrl;
  late TextEditingController _pinnedCode;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = AthrCloudSync.instance.homeConfig;
    _bannerTitle = TextEditingController(text: _draft.bannerTitle);
    _bannerBody = TextEditingController(text: _draft.bannerBody);
    _bannerUrl = TextEditingController(text: _draft.bannerUrl ?? '');
    _pinnedCode = TextEditingController(text: _draft.pinnedKhatmaCode);
  }

  @override
  void dispose() {
    _bannerTitle.dispose();
    _bannerBody.dispose();
    _bannerUrl.dispose();
    _pinnedCode.dispose();
    super.dispose();
  }

  HomeRemoteConfig _buildUpdatedConfig(int nextVersion) => HomeRemoteConfig(
        sections: _draft.sections,
        showWirdStrip: _draft.showWirdStrip,
        showPrayerCard: _draft.showPrayerCard,
        showBottomDock: _draft.showBottomDock,
        bannerEnabled: _draft.bannerEnabled,
        bannerTitle: _bannerTitle.text.trim(),
        bannerBody: _bannerBody.text.trim(),
        bannerType: _draft.bannerType,
        bannerUrl: _bannerUrl.text.trim(),
        bannerStartIso: _draft.bannerStartIso,
        bannerEndIso: _draft.bannerEndIso,
        pinnedKhatmaCode: _pinnedCode.text.trim(),
        version: nextVersion,
      );

  Future<void> _publish({bool saveRollbackHistory = true}) async {
    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;
      if (saveRollbackHistory) {
        await db.collection('content').doc('home_config_prev').set(
              AthrCloudSync.instance.homeConfig.toJson()
                ..['savedAt'] = FieldValue.serverTimestamp(),
            );
      }
      final updated = _buildUpdatedConfig(_draft.version + 1);
      await db.collection('content').doc('home_config').set({
        ...updated.toJson(),
        'published': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await widget.onAudit('publish_home_config', 'v${updated.version}');
      await AthrCloudSync.instance.syncFromCloud(force: true);
      if (mounted) {
        setState(() => _draft = AthrCloudSync.instance.homeConfig);
        showAthrSnack(context, 'تم نشر تحديث الرئيسية (الإصدار ${updated.version})');
      }
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر النشر: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _rollback() async {
    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;
      final prev = await db.collection('content').doc('home_config_prev').get();
      if (!prev.exists || prev.data() == null) {
        if (mounted) showAthrSnack(context, 'لا توجد نسخة سابقة للاسترجاع');
        return;
      }
      final prevData = Map<String, dynamic>.from(prev.data()!)
        ..['published'] = true
        ..['updatedAt'] = FieldValue.serverTimestamp();
      await db.collection('content').doc('home_config').set(prevData);
      await widget.onAudit('rollback_home_config', 'home_config_prev');
      await AthrCloudSync.instance.syncFromCloud(force: true);
      if (mounted) {
        setState(() => _draft = AthrCloudSync.instance.homeConfig);
        showAthrSnack(context, 'تم الرجوع للنسخة السابقة بنجاح');
      }
    } catch (e) {
      if (mounted) showAthrSnack(context, 'فشل الاسترجاع: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = List<HomeSectionConfig>.from(_draft.sections)
      ..sort((a, b) => a.order.compareTo(b.order));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_saving) const LinearProgressIndicator(),
        SatinCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'إظهار عناصر الشاشة الرئيسية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              SwitchListTile(
                title: const Text('شريط الورد اليومي والنية'),
                value: _draft.showWirdStrip,
                onChanged: (v) => setState(
                  () => _draft = HomeRemoteConfig(
                    sections: _draft.sections,
                    showWirdStrip: v,
                    showPrayerCard: _draft.showPrayerCard,
                    showBottomDock: _draft.showBottomDock,
                    bannerEnabled: _draft.bannerEnabled,
                    bannerTitle: _bannerTitle.text,
                    bannerBody: _bannerBody.text,
                    bannerType: _draft.bannerType,
                    pinnedKhatmaCode: _pinnedCode.text,
                    version: _draft.version,
                  ),
                ),
              ),
              SwitchListTile(
                title: const Text('شريط الصلاة القادمة المباشر'),
                value: _draft.showPrayerCard,
                onChanged: (v) => setState(
                  () => _draft = HomeRemoteConfig(
                    sections: _draft.sections,
                    showWirdStrip: _draft.showWirdStrip,
                    showPrayerCard: v,
                    showBottomDock: _draft.showBottomDock,
                    bannerEnabled: _draft.bannerEnabled,
                    bannerTitle: _bannerTitle.text,
                    bannerBody: _bannerBody.text,
                    bannerType: _draft.bannerType,
                    pinnedKhatmaCode: _pinnedCode.text,
                    version: _draft.version,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SatinCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'البانر الموسمي / رسالة رمضان والجمعة وختمة مثبتة',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل البانر العلوي'),
                value: _draft.bannerEnabled,
                onChanged: (v) => setState(
                  () => _draft = HomeRemoteConfig(
                    sections: _draft.sections,
                    showWirdStrip: _draft.showWirdStrip,
                    showPrayerCard: _draft.showPrayerCard,
                    showBottomDock: _draft.showBottomDock,
                    bannerEnabled: v,
                    bannerTitle: _bannerTitle.text,
                    bannerBody: _bannerBody.text,
                    bannerType: _draft.bannerType,
                    pinnedKhatmaCode: _pinnedCode.text,
                    version: _draft.version,
                  ),
                ),
              ),
              DropdownButtonFormField<String>(
                value: _draft.bannerType,
                decoration: const InputDecoration(labelText: 'نوع البانر'),
                items: const [
                  DropdownMenuItem(value: 'welcome', child: Text('ترحيبي / عام')),
                  DropdownMenuItem(value: 'ramadan', child: Text('موسمي / رمضان / جمعة')),
                  DropdownMenuItem(value: 'urgent', child: Text('تنبيه هام')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(
                    () => _draft = HomeRemoteConfig(
                      sections: _draft.sections,
                      showWirdStrip: _draft.showWirdStrip,
                      showPrayerCard: _draft.showPrayerCard,
                      showBottomDock: _draft.showBottomDock,
                      bannerEnabled: _draft.bannerEnabled,
                      bannerTitle: _bannerTitle.text,
                      bannerBody: _bannerBody.text,
                      bannerType: v,
                      pinnedKhatmaCode: _pinnedCode.text,
                      version: _draft.version,
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bannerTitle,
                decoration: const InputDecoration(labelText: 'عنوان البانر'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _bannerBody,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'وصف البانر'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _pinnedCode,
                decoration: const InputDecoration(
                  labelText: 'رمز ختمة مثبتة في الرئيسية (اختياري)',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'أقسام الشبكة الرئيسية (تغيير التسمية والظهور والترتيب)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < list.length; i++)
          Card(
            child: ListTile(
              title: Text(list[i].title),
              subtitle: Text('المعرف: ${list[i].id} · الترتيب: ${i + 1}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: list[i].visible,
                    onChanged: (v) {
                      final copy = List<HomeSectionConfig>.from(list);
                      copy[i] = HomeSectionConfig(
                        id: copy[i].id,
                        title: copy[i].title,
                        subtitle: copy[i].subtitle,
                        visible: v,
                        order: i,
                        darkAccent: copy[i].darkAccent,
                      );
                      setState(
                        () => _draft = HomeRemoteConfig(
                          sections: copy,
                          showWirdStrip: _draft.showWirdStrip,
                          showPrayerCard: _draft.showPrayerCard,
                          showBottomDock: _draft.showBottomDock,
                          bannerEnabled: _draft.bannerEnabled,
                          bannerTitle: _bannerTitle.text,
                          bannerBody: _bannerBody.text,
                          bannerType: _draft.bannerType,
                          pinnedKhatmaCode: _pinnedCode.text,
                          version: _draft.version,
                        ),
                      );
                    },
                  ),
                  if (i > 0)
                    IconButton(
                      icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                      onPressed: () => _swap(list, i, i - 1),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _saving ? null : () => _publish(),
                icon: const Icon(Icons.publish_rounded),
                label: Text('نشر الرئيسية (v${_draft.version + 1})'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _saving ? null : _rollback,
              icon: const Icon(Icons.restore_rounded),
              label: const Text('استرجاع'),
            ),
          ],
        ),
      ],
    );
  }

  void _swap(List<HomeSectionConfig> list, int a, int b) {
    final copy = List<HomeSectionConfig>.from(list);
    final tmp = copy[a];
    copy[a] = copy[b];
    copy[b] = tmp;
    final reindexed = [
      for (var k = 0; k < copy.length; k++)
        HomeSectionConfig(
          id: copy[k].id,
          title: copy[k].title,
          subtitle: copy[k].subtitle,
          visible: copy[k].visible,
          order: k,
          darkAccent: copy[k].darkAccent,
        ),
    ];
    setState(
      () => _draft = HomeRemoteConfig(
        sections: reindexed,
        showWirdStrip: _draft.showWirdStrip,
        showPrayerCard: _draft.showPrayerCard,
        showBottomDock: _draft.showBottomDock,
        bannerEnabled: _draft.bannerEnabled,
        bannerTitle: _bannerTitle.text,
        bannerBody: _bannerBody.text,
        bannerType: _draft.bannerType,
        pinnedKhatmaCode: _pinnedCode.text,
        version: _draft.version,
      ),
    );
  }
}

/// Adhan Voices Manager (remote import via Cloudflare Worker, version bump, local MP3 check).
class AdminAdhanManagerView extends StatefulWidget {
  const AdminAdhanManagerView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminAdhanManagerView> createState() => _AdminAdhanManagerViewState();
}

class _AdminAdhanManagerViewState extends State<AdminAdhanManagerView> {
  final cloud = AthrCloudSync.instance;
  bool _busy = false;

  Future<void> _saveVoices(List<AdhanVoiceItem> voices, String actionTarget) async {
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('content').doc('adhan_voices').set({
        'published': true,
        'voices': voices.map((v) => v.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await widget.onAudit('update_adhan_voices', actionTarget);
      await cloud.syncFromCloud(force: true);
      if (mounted) showAthrSnack(context, 'تم تحديث قائمة أصوات الأذان');
    } catch (e) {
      if (mounted) showAthrSnack(context, 'خطأ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addVoiceDialog() async {
    final name = TextEditingController();
    final url = TextEditingController();
    var autoDownload = false;
    var triggerWorkerImport = false;
    String? pickedLocalFile;

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('إضافة صوت أذان جديد'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'اسم المؤذن'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(
                    labelText: 'رابط ملف MP3 المباشر (HTTPS)',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await FilePicker.platform.pickFiles(
                      type: FileType.custom,
                      allowedExtensions: const ['mp3'],
                    );
                    if (picked != null && picked.files.isNotEmpty) {
                      update(() => pickedLocalFile = picked.files.first.name);
                    }
                  },
                  icon: const Icon(Icons.audio_file_outlined),
                  label: Text(
                    pickedLocalFile ?? 'فحص ملف MP3 محلي من الهاتف',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('تحميل تلقائي في الخلفية للمستخدمين'),
                  value: autoDownload,
                  onChanged: (v) => update(() => autoDownload = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('استيراد عبر Cloudflare Worker'),
                  subtitle: const Text(
                    'يرسل الرابط لـ Worker /adhan/import لاستضافته سحابيًا',
                    style: TextStyle(fontSize: 11),
                  ),
                  value: triggerWorkerImport,
                  onChanged: (v) => update(() => triggerWorkerImport = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ وإضافة'),
            ),
          ],
        ),
      ),
    );

    if (save == true && name.text.trim().isNotEmpty && url.text.trim().startsWith('https://')) {
      final audioId = 'remote_${DateTime.now().millisecondsSinceEpoch}';
      var effectiveUrl = url.text.trim();
      final sourceUrl = url.text.trim();

      if (triggerWorkerImport) {
        try {
          final imp = await AdminWorkerClient.importAdhanAudio(
            audioId: audioId,
            sourceUrl: sourceUrl,
          );
          if (imp['url'] is String && (imp['url'] as String).isNotEmpty) {
            effectiveUrl = imp['url'] as String;
          }
        } catch (e) {
          if (mounted) {
            showAthrSnack(context, 'تعذر الاستيراد من Worker (حُفظ المصدر المباشر): $e');
          }
        }
      }

      final nextList = [
        ...cloud.allAdhanVoicesForAdmin,
        AdhanVoiceItem(
          id: audioId,
          name: name.text.trim(),
          url: effectiveUrl,
          sourceUrl: sourceUrl,
          autoDownload: autoDownload,
          enabled: true,
          order: cloud.allAdhanVoicesForAdmin.length,
        ),
      ];
      await _saveVoices(nextList, audioId);
    }
    name.dispose();
    url.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voices = cloud.allAdhanVoicesForAdmin;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_busy) const LinearProgressIndicator(),
        FilledButton.icon(
          onPressed: _addVoiceDialog,
          icon: const Icon(Icons.add_rounded),
          label: const Text('إضافة / استيراد صوت أذان جديد'),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < voices.length; i++)
          Card(
            child: ListTile(
              title: Text(voices[i].name),
              subtitle: Text(
                'الإصدار: v${voices[i].version} · تلقائي: ${voices[i].autoDownload ? 'نعم' : 'لا'}\n${voices[i].effectiveUrl}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Switch(
                    value: voices[i].enabled,
                    onChanged: (v) {
                      final copy = List<AdhanVoiceItem>.from(voices);
                      copy[i] = copy[i].copyWith(enabled: v);
                      _saveVoices(copy, voices[i].id);
                    },
                  ),
                  PopupMenuButton<String>(
                    onSelected: (act) {
                      final copy = List<AdhanVoiceItem>.from(voices);
                      if (act == 'auto') {
                        copy[i] = copy[i]
                            .copyWith(autoDownload: !copy[i].autoDownload);
                        _saveVoices(copy, '${voices[i].id}_auto');
                      } else if (act == 'bump') {
                        copy[i] = copy[i].copyWith(version: copy[i].version + 1);
                        _saveVoices(copy, '${voices[i].id}_v${copy[i].version}');
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'auto',
                        child: Text('تبديل التحميل التلقائي بالخلفية'),
                      ),
                      PopupMenuItem(
                        value: 'bump',
                        child: Text('ترقية الإصدار (تحديث تلقائي للهواتف)'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Group Khatmas Moderator Tab for Super Admin
class AdminKhatmasModeratorView extends StatelessWidget {
  const AdminKhatmasModeratorView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db.collection('khatmas').snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text('لا توجد ختمات جماعية مسجلة حاليًا'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data();
            final closed = d['closed'] == true;
            final completed = (d['completedParts'] as List?)?.length ?? 0;
            final members = (d['memberCount'] as num?)?.toInt() ?? 0;
            return Card(
              child: ListTile(
                title: Text(d['title'] as String? ?? 'ختمة'),
                subtitle: Text(
                  'الرمز: ${docs[i].id} · مكتمل: $completed/30 · مشاركون: $members · ${closed ? 'مغلقة' : 'نشطة'}',
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => KhatmaDetail(code: docs[i].id),
                  ),
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (act) async {
                    if (act == 'pin') {
                      await db.collection('content').doc('home_config').set({
                        ...AthrCloudSync.instance.homeConfig.toJson(),
                        'pinnedKhatmaCode': docs[i].id,
                        'updatedAt': FieldValue.serverTimestamp(),
                      });
                      await onAudit('pin_khatma', docs[i].id);
                      if (context.mounted) {
                        showAthrSnack(context, 'تم تثبيت الختمة في الرئيسية');
                      }
                    } else if (act == 'toggle_close') {
                      await docs[i].reference.update({'closed': !closed});
                      await onAudit(closed ? 'reopen_khatma' : 'close_khatma', docs[i].id);
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'pin',
                      child: Text('تثبيت بالرئيسية'),
                    ),
                    PopupMenuItem(
                      value: 'toggle_close',
                      child: Text(closed ? 'إعادة فتح الختمة' : 'إغلاق إداري'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Advanced Charity Cases Manager Tab supporting live production & v2 fields + broadcast trigger.
class AdminCharityManagerView extends StatelessWidget {
  const AdminCharityManagerView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _showEditor(context, db),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة حالة فك كرب جديدة'),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db.collection('cases').snapshots(),
            builder: (context, snap) {
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snap.data!.docs;
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: docs.length,
                itemBuilder: (context, i) {
                  final parsed = CharityCase.fromDoc(docs[i]);
                  return Card(
                    child: ListTile(
                      title: Text(parsed.title),
                      subtitle: Text(
                        'الحالة: ${parsed.arabicStatus} (${parsed.status}) · ${parsed.collectedAmount.toStringAsFixed(0)} / ${parsed.targetAmount.toStringAsFixed(0)} ${parsed.currency}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await _showEditor(context, db, doc: docs[i]);
                          } else {
                            await docs[i].reference.update({
                              'status': action == 'published' ? 'published' : action,
                              'stage': action,
                              'updatedAt': FieldValue.serverTimestamp(),
                            });
                            await onAudit('case_status_$action', docs[i].id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل شامل')),
                          PopupMenuItem(value: 'published', child: Text('نشر (نشطة)')),
                          PopupMenuItem(value: 'completed', child: Text('مكتملة')),
                          PopupMenuItem(value: 'closed', child: Text('إغلاق')),
                          PopupMenuItem(value: 'pending_review', child: Text('إخفاء / مراجعة')),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _showEditor(
    BuildContext context,
    FirebaseFirestore db, {
    DocumentSnapshot<Map<String, dynamic>>? doc,
  }) async {
    final d = doc?.data();
    final title = TextEditingController(text: d?['title'] as String? ?? '');
    final desc = TextEditingController(
      text: d?['description'] as String? ?? d?['details'] as String? ?? '',
    );
    final goal = TextEditingController(
      text: '${d?['targetAmount'] ?? d?['goal'] ?? ''}',
    );
    final collected = TextEditingController(
      text: '${d?['collectedAmount'] ?? d?['collected'] ?? 0}',
    );
    final category = TextEditingController(text: d?['category'] as String? ?? '');
    final currency = TextEditingController(text: d?['currency'] as String? ?? 'ج.م');
    final instapay = TextEditingController(text: d?['instapay'] as String? ?? '');
    final vodafone =
        TextEditingController(text: d?['vodafoneCash'] as String? ?? '');
    final url = TextEditingController(
      text: d?['donationUrl'] as String? ?? d?['externalUrl'] as String? ?? '',
    );
    final img = TextEditingController(
      text: d?['mainImage'] as String? ?? d?['imageUrl'] as String? ?? '',
    );
    var status = d?['status'] as String? ?? 'published';
    var notifyUsers = false;

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(doc == null ? 'حالة فك كرب جديدة' : 'تعديل الحالة'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'عنوان الحالة'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: desc,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'التفاصيل'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: goal,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المطلوب'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: collected,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'المجمّع'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: category,
                        decoration: const InputDecoration(labelText: 'التصنيف'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: currency,
                        decoration: const InputDecoration(labelText: 'العملة'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: instapay,
                  decoration: const InputDecoration(labelText: 'InstaPay (اختياري)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: vodafone,
                  decoration: const InputDecoration(labelText: 'فودافون كاش (اختياري)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(labelText: 'رابط تبرع خارجي (HTTPS)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: img,
                  decoration: const InputDecoration(labelText: 'رابط الصورة الرئيسية'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: status,
                  items: const [
                    DropdownMenuItem(value: 'published', child: Text('منشورة (نشطة)')),
                    DropdownMenuItem(value: 'completed', child: Text('مكتملة')),
                    DropdownMenuItem(value: 'closed', child: Text('مغلقة')),
                    DropdownMenuItem(value: 'pending_review', child: Text('قيد المراجعة')),
                  ],
                  onChanged: (v) {
                    if (v != null) update(() => status = v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إرسال إشعار للمستخدمين الآن'),
                  value: notifyUsers,
                  onChanged: (v) => update(() => notifyUsers = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    if (save == true) {
      final goalNum = double.tryParse(goal.text.trim()) ?? 0;
      final collectedNum = double.tryParse(collected.text.trim()) ?? 0;
      final payload = {
        'title': title.text.trim(),
        'description': desc.text.trim(),
        'details': desc.text.trim(),
        'targetAmount': goalNum,
        'goal': goalNum,
        'collectedAmount': collectedNum,
        'collected': collectedNum,
        'category': category.text.trim(),
        'currency': currency.text.trim().isEmpty ? 'ج.م' : currency.text.trim(),
        'instapay': instapay.text.trim(),
        'vodafoneCash': vodafone.text.trim(),
        'donationUrl': url.text.trim(),
        'imageUrl': img.text.trim(),
        'mainImage': img.text.trim(),
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (doc == null) {
        final ref = await db.collection('cases').add({
          ...payload,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await onAudit('create_case', ref.id);
      } else {
        await doc.reference.update(payload);
        await onAudit('update_case', doc.id);
      }

      if (notifyUsers && title.text.trim().isNotEmpty) {
        try {
          await AdminWorkerClient.sendBroadcast(
            title: status == 'completed'
                ? 'تم اكتمال حالة فك كرب بحمد الله'
                : 'حالة فك كرب جديدة: ${title.text.trim()}',
            body: desc.text.trim().isNotEmpty
                ? desc.text.trim().substring(
                      0,
                      desc.text.trim().length.clamp(0, 140),
                    )
                : 'ساهم معنا في تفريج كربة عبر تطبيق أثر لا ينقطع',
            testOnly: false,
          );
        } catch (_) {}
      }
    }

    title.dispose();
    desc.dispose();
    goal.dispose();
    collected.dispose();
    category.dispose();
    currency.dispose();
    instapay.dispose();
    vodafone.dispose();
    url.dispose();
    img.dispose();
  }
}
