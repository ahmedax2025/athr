import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/services/cloud_sync_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'admin_sections.dart';

/// Remote Memorial Card & Gate Manager (`content/memorial`).
class AdminMemorialManagerView extends StatefulWidget {
  const AdminMemorialManagerView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminMemorialManagerView> createState() =>
      _AdminMemorialManagerViewState();
}

class _AdminMemorialManagerViewState extends State<AdminMemorialManagerView> {
  final cloud = AthrCloudSync.instance;
  late final TextEditingController _name;
  late final TextEditingController _charity;
  late final TextEditingController _prayer;
  late final TextEditingController _homePrayer;
  late final TextEditingController _heartText;
  late final TextEditingController _photoUrl;
  late bool _showPhoto;
  late bool _showHeart;
  late bool _showHomeCard;
  late bool _enabled;
  late int _heartTapTarget;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final m = cloud.memorialConfig;
    _name = TextEditingController(text: m.name);
    _charity = TextEditingController(text: m.charityLine);
    _prayer = TextEditingController(text: m.prayer);
    _homePrayer = TextEditingController(text: m.homePrayer);
    _heartText = TextEditingController(text: m.heartButtonText);
    _photoUrl = TextEditingController(text: m.photoUrl);
    _showPhoto = m.showPhoto;
    _showHeart = m.showHeart;
    _showHomeCard = m.showHomeCard;
    _enabled = m.enabled;
    _heartTapTarget = m.heartTapTarget.clamp(1, 7);
  }

  @override
  void dispose() {
    _name.dispose();
    _charity.dispose();
    _prayer.dispose();
    _homePrayer.dispose();
    _heartText.dispose();
    _photoUrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('content').doc('memorial').set({
        'published': true,
        'enabled': _enabled,
        'showHomeCard': _showHomeCard,
        'title': 'أثر لا ينقطع',
        'subtitle': cloud.memorialConfig.subtitle,
        'name': _name.text.trim(),
        'charityLine': _charity.text.trim(),
        'prayer': _prayer.text.trim(),
        'homePrayer': _homePrayer.text.trim(),
        'heartButtonText': _heartText.text.trim(),
        'enterButtonText': cloud.memorialConfig.enterButtonText,
        'showPhoto': _showPhoto,
        'showHeart': _showHeart,
        'heartTapTarget': _heartTapTarget,
        'photoUrl': _photoUrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await widget.onAudit('update_memorial', _name.text.trim());
      await cloud.syncFromCloud(force: true);
      if (mounted) showAthrSnack(context, 'تم حفظ وتحديث البطاقة التذكارية');
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر الحفظ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_saving) const LinearProgressIndicator(),
        SatinCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'إدارة الشاشة والبطاقة التذكارية',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل الشاشة التذكارية الترحيبية'),
                value: _enabled,
                onChanged: (v) => setState(() => _enabled = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('عرض البطاقة التذكارية في الصفحة الرئيسية'),
                value: _showHomeCard,
                onChanged: (v) => setState(() => _showHomeCard = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('عرض الصورة التذكارية'),
                value: _showPhoto,
                onChanged: (v) => setState(() => _showPhoto = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار زر القلب التفاعلي'),
                value: _showHeart,
                onChanged: (v) => setState(() => _showHeart = v),
              ),
              if (_showHeart) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'عدد ضغطات الدعاء قبل الدخول',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '$_heartTapTarget ضغطات',
                      style: const TextStyle(
                        color: AthrPalette.goldDark,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _heartTapTarget.toDouble(),
                  min: 1,
                  max: 7,
                  divisions: 6,
                  label: '$_heartTapTarget',
                  onChanged: (v) => setState(() => _heartTapTarget = v.round()),
                ),
              ],
              const SizedBox(height: 6),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'الاسم الكريم'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _charity,
                decoration: const InputDecoration(labelText: 'عبارة الصدقة الجارية'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _prayer,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'دعاء الشاشة الافتتاحية'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _homePrayer,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'دعاء البطاقة بالرئيسية'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _heartText,
                decoration: const InputDecoration(labelText: 'نص زر القلب التفاعلي'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _photoUrl,
                decoration: const InputDecoration(
                  labelText: 'رابط صورة بديلة HTTPS (اتركه فارغًا للصورة المدمجة)',
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.save_outlined),
                label: const Text('حفظ ونشر البطاقة التذكارية'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Quran Reciters Manager (`content/reciters`) with live Surah 001 health test.
class AdminRecitersManagerView extends StatefulWidget {
  const AdminRecitersManagerView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminRecitersManagerView> createState() =>
      _AdminRecitersManagerViewState();
}

class _AdminRecitersManagerViewState extends State<AdminRecitersManagerView> {
  final cloud = AthrCloudSync.instance;
  bool _busy = false;

  Future<void> _saveReciters(List<ReciterItem> list, String target) async {
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('content').doc('reciters').set({
        'published': true,
        'reciters': list.map((r) => r.toJson()).toList(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await widget.onAudit('update_reciters', target);
      await cloud.syncFromCloud(force: true);
      if (mounted) showAthrSnack(context, 'تم تحديث قائمة القراء');
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر الحفظ: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addDialog() async {
    final name = TextEditingController();
    final baseUrl = TextEditingController();
    final riwaya = TextEditingController(text: 'حفص عن عاصم');
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة قارئ للقرآن الكريم'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'اسم القارئ'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: baseUrl,
                decoration: const InputDecoration(
                  labelText: 'الرابط الأساسي (ينتهي بـ / ويضم 001.mp3..114.mp3)',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: riwaya,
                decoration: const InputDecoration(labelText: 'الرواية'),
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
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
    if (save == true &&
        name.text.trim().isNotEmpty &&
        baseUrl.text.trim().startsWith('https://')) {
      final id = 'reciter_${DateTime.now().millisecondsSinceEpoch}';
      final next = [
        ...cloud.allRecitersForAdmin,
        ReciterItem(
          id: id,
          name: name.text.trim(),
          baseUrl: baseUrl.text.trim(),
          riwaya: riwaya.text.trim(),
          order: cloud.allRecitersForAdmin.length,
        ),
      ];
      await _saveReciters(next, id);
    }
    name.dispose();
    baseUrl.dispose();
    riwaya.dispose();
  }

  Future<void> _probeReciter(ReciterItem r) async {
    try {
      final res = await http
          .head(Uri.parse(r.surahUrl(1)))
          .timeout(const Duration(seconds: 8));
      if (mounted) {
        showAthrSnack(
          context,
          res.statusCode == 200
              ? 'رابط ${r.name} يعمل بنجاح (200 OK)'
              : 'استجاب الرابط بالحالة: ${res.statusCode}',
        );
      }
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر الوصول للرابط: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = cloud.allRecitersForAdmin;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_busy) const LinearProgressIndicator(),
        FilledButton.icon(
          onPressed: _addDialog,
          icon: const Icon(Icons.person_add_alt_1_outlined),
          label: const Text('إضافة قارئ جديد'),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < list.length; i++)
          Card(
            child: ListTile(
              title: Text(list[i].name),
              subtitle: Text(
                '${list[i].riwaya} · ${list[i].baseUrl}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'فحص سورة الفاتحة 001.mp3',
                    icon: const Icon(Icons.network_check_rounded),
                    onPressed: () => _probeReciter(list[i]),
                  ),
                  Switch(
                    value: list[i].enabled,
                    onChanged: (v) {
                      final copy = List<ReciterItem>.from(list);
                      copy[i] = ReciterItem(
                        id: copy[i].id,
                        name: copy[i].name,
                        baseUrl: copy[i].baseUrl,
                        riwaya: copy[i].riwaya,
                        kind: copy[i].kind,
                        enabled: v,
                        isDefault: copy[i].isDefault,
                        order: copy[i].order,
                      );
                      _saveReciters(copy, list[i].id);
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Push Notifications Composer using both Firestore `notifications` & Cloudflare Worker `/broadcast`.
class AdminNotificationsView extends StatefulWidget {
  const AdminNotificationsView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminNotificationsView> createState() => _AdminNotificationsViewState();
}

class _AdminNotificationsViewState extends State<AdminNotificationsView> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _sendPush = true;
  bool _testSelfOnly = true;
  bool _sending = false;
  String? _lastResult;

  static const _templates = <({String label, String title, String body})>[
    (
      label: 'الجمعة والكهف',
      title: 'جمعة مباركة · نور سورة الكهف',
      body: 'لا تنسَ قراءة سورة الكهف اليوم والإكثار من الصلاة على النبي ﷺ والدعاء لوالدنا.',
    ),
    (
      label: 'ختمة جماعية',
      title: 'ختمة قرآنية مفتوحة الآن',
      body: 'شاركنا قراءة جزء من كتاب الله في الختمات الجماعية على روح عبدالوكيل عبدالسيد محمد.',
    ),
    (
      label: 'فك كرب',
      title: 'باب خير جديد في فك كرب',
      body: 'تُعرض الآن حالة إنسانية جديدة بحاجة لمساهمتكم — الدال على الخير كفاعله.',
    ),
  ];

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _title.text.trim();
    final b = _body.text.trim();
    if (t.isEmpty || b.isEmpty) {
      showAthrSnack(context, 'اكتب العنوان ونص الإشعار');
      return;
    }
    if (t.length > 80 || b.length > 240) {
      showAthrSnack(context, 'العنوان حتى 80 حرفًا والنص حتى 240 حرفًا');
      return;
    }

    setState(() {
      _sending = true;
      _lastResult = null;
    });
    try {
      if (!_testSelfOnly) {
        final ref =
            await FirebaseFirestore.instance.collection('notifications').add({
          'title': t,
          'body': b,
          'published': true,
          'createdAt': FieldValue.serverTimestamp(),
        });
        await widget.onAudit('publish_notification', ref.id);
      }

      if (_sendPush) {
        if (_testSelfOnly) {
          await AthrCloudSync.instance.ensureFcmTokenRegistered();
        }
        final res = await AdminWorkerClient.sendBroadcast(
          title: t,
          body: b,
          testOnly: _testSelfOnly,
        );
        await widget.onAudit(
          _testSelfOnly ? 'worker_broadcast_test' : 'worker_broadcast_all',
          'sent=${res['sent']}',
        );
        if (mounted) {
          setState(() {
            _lastResult =
                'تم الإرسال: نجح ${res['sent']} من أصل ${res['total']} (فشل: ${res['failed']})';
          });
        }
      }
      if (!_testSelfOnly) {
        _title.clear();
        _body.clear();
      }
      if (mounted) showAthrSnack(context, 'تم تنفيذ الإرسال بنجاح');
    } catch (e) {
      if (mounted) {
        setState(() => _lastResult = 'ملاحظة: $e');
        showAthrSnack(context, 'خطأ: $e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_sending) const LinearProgressIndicator(),
        SatinCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'مرسل الإشعارات الفورية والإعلانات',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tpl in _templates)
                    ActionChip(
                      label: Text(tpl.label, style: const TextStyle(fontSize: 12)),
                      onPressed: () {
                        _title.text = tpl.title;
                        _body.text = tpl.body;
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _title,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'عنوان الإشعار'),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _body,
                maxLength: 240,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'نص الإشعار'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إرسال Push عبر Cloudflare Worker'),
                value: _sendPush,
                onChanged: (v) => setState(() => _sendPush = v),
              ),
              if (_sendPush)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إرسال تجريبي لهاتفي فقط (/broadcast-test)'),
                  subtitle: const Text('أوقفه للبث لجميع الأجهزة المسجلة'),
                  value: _testSelfOnly,
                  onChanged: (v) => setState(() => _testSelfOnly = v),
                ),
              if (_lastResult != null) ...[
                const SizedBox(height: 6),
                Text(
                  _lastResult!,
                  style: const TextStyle(
                    color: AthrPalette.success,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.campaign_outlined),
                label: Text(
                  _testSelfOnly ? 'إرسال تجريبي لجهازي' : 'بث الإشعار الآن للجميع',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Contact Settings, Releases, Maintenance & System Monitor Tab.
class AdminSettingsAndSystemView extends StatefulWidget {
  const AdminSettingsAndSystemView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminSettingsAndSystemView> createState() =>
      _AdminSettingsAndSystemViewState();
}

class _AdminSettingsAndSystemViewState
    extends State<AdminSettingsAndSystemView> {
  final cloud = AthrCloudSync.instance;
  late final TextEditingController _whatsapp;
  late final TextEditingController _telegram;
  late final TextEditingController _email;
  late final TextEditingController _website;
  late final TextEditingController _latestVer;
  late final TextEditingController _updateUrl;
  late final TextEditingController _maintMsg;
  late bool _maintEnabled;
  late bool _releaseEnabled;
  late bool _mandatoryUpdate;
  Map<String, dynamic>? _workerHealth;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = cloud.contactConfig;
    final r = cloud.release;
    final m = cloud.maintenance;
    _whatsapp = TextEditingController(text: c['whatsapp'] as String? ?? '');
    _telegram = TextEditingController(text: c['telegram'] as String? ?? '');
    _email = TextEditingController(text: c['email'] as String? ?? '');
    _website = TextEditingController(text: c['website'] as String? ?? '');
    _latestVer = TextEditingController(text: r.latestVersion);
    _updateUrl = TextEditingController(text: r.updateUrl);
    _maintMsg = TextEditingController(text: m.message);
    _maintEnabled = m.enabled;
    _releaseEnabled = r.enabled;
    _mandatoryUpdate = r.mandatory;
    _probeWorker();
  }

  Future<void> _probeWorker() async {
    try {
      final h = await AdminWorkerClient.getHealth();
      if (mounted) setState(() => _workerHealth = h);
    } catch (_) {}
  }

  @override
  void dispose() {
    _whatsapp.dispose();
    _telegram.dispose();
    _email.dispose();
    _website.dispose();
    _latestVer.dispose();
    _updateUrl.dispose();
    _maintMsg.dispose();
    super.dispose();
  }

  Future<void> _saveAll() async {
    setState(() => _saving = true);
    try {
      final db = FirebaseFirestore.instance;
      await db.collection('settings').doc('contact').set({
        'public': true,
        'whatsapp': _whatsapp.text.trim(),
        'telegram': _telegram.text.trim(),
        'email': _email.text.trim(),
        'website': _website.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await db.collection('content').doc('app_release').set({
        'published': true,
        'enabled': _releaseEnabled,
        'latestVersion': _latestVer.text.trim(),
        'updateUrl': _updateUrl.text.trim(),
        'mandatory': _mandatoryUpdate,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await db.collection('content').doc('maintenance').set({
        'published': true,
        'enabled': _maintEnabled,
        'message': _maintMsg.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await widget.onAudit('update_system_settings', 'contact_release_maint');
      await cloud.syncFromCloud(force: true);
      if (mounted) showAthrSnack(context, 'تم حفظ جميع إعدادات النظام بنجاح');
    } catch (e) {
      if (mounted) showAthrSnack(context, 'تعذر الحفظ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_saving) const LinearProgressIndicator(),
        SatinCard(
          darkAccent: true,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'حالة الخدمات السحابية',
                style: TextStyle(
                  color: AthrPalette.goldLight,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _workerHealth == null
                    ? 'جاري فحص Cloudflare Worker...'
                    : 'Cloudflare Worker: ${_workerHealth!['status']} · v${_workerHealth!['version']} · Firebase Auth: ${_workerHealth!['firebaseConfigured'] == true ? 'متصل ✓' : 'ناقص'}',
                style: const TextStyle(color: AthrPalette.inkDark, fontSize: 12.5),
              ),
              const SizedBox(height: 4),
              const Text(
                'Firebase Spark (مجاني) + Cloudflare Workers (مجاني) · R2 غير مفعّل افتراضيًا دون تكلفة.',
                style: TextStyle(color: AthrPalette.goldLight, fontSize: 11),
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
                'روابط «تواصل معنا» العامة',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _whatsapp,
                decoration: const InputDecoration(labelText: 'رقم أو رابط واتساب'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _telegram,
                decoration: const InputDecoration(labelText: 'حساب تيليجرام'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _email,
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _website,
                decoration: const InputDecoration(labelText: 'الموقع الإلكتروني'),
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
                'التحديثات عن بُعد ووضع الصيانة',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تنبيه توفر تحديث جديد'),
                value: _releaseEnabled,
                onChanged: (v) => setState(() => _releaseEnabled = v),
              ),
              TextField(
                controller: _latestVer,
                decoration: const InputDecoration(labelText: 'أحدث إصدار'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _updateUrl,
                decoration: const InputDecoration(labelText: 'رابط التحميل / المتجر'),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تحديث إجباري'),
                value: _mandatoryUpdate,
                onChanged: (v) => setState(() => _mandatoryUpdate = v),
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل شريط وضع الصيانة السحابي'),
                value: _maintEnabled,
                onChanged: (v) => setState(() => _maintEnabled = v),
              ),
              TextField(
                controller: _maintMsg,
                decoration: const InputDecoration(labelText: 'رسالة الصيانة'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _saving ? null : _saveAll,
          icon: const Icon(Icons.save_rounded),
          label: const Text('حفظ جميع إعدادات التواصل والنظام'),
        ),
      ],
    );
  }
}
