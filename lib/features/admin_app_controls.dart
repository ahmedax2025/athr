import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';

/// Global remote feature flags & app-wide controls managed from Super Panel
/// (`content/app_controls` in Firestore, cached locally in SharedPreferences).
class AppRemoteControls extends ChangeNotifier {
  AppRemoteControls._();
  static final AppRemoteControls instance = AppRemoteControls._();
  static const _cacheKey = 'athr_app_controls_v1';

  bool showStoriesCapsule = true;
  bool showTawasheehCapsule = true;
  bool showRadioCapsule = true;
  bool enableAyahPronunciation = true;
  bool enableLockScreenBanner = true;
  bool enableZakatCalculator = true;
  bool enablePersonalKhatmaPlan = true;
  bool enableFridaySunnah = true;
  int defaultPrePrayerMinutes = 10;
  String defaultKhatmaDedication = 'عبدالوكيل عبدالسيد محمد';
  String signatureText = 'Powered BY AHMED Abd-Elwakeel';
  bool _loaded = false;

  Future<void> loadCached() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey);
      if (raw != null && raw.isNotEmpty) {
        _applyMap(Map<String, dynamic>.from(jsonDecode(raw) as Map));
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> syncFromCloud() async {
    await loadCached();
    try {
      final doc = await FirebaseFirestore.instance
          .collection('content')
          .doc('app_controls')
          .get();
      if (!doc.exists) return;
      final data = doc.data();
      if (data == null || data['published'] == false) return;
      _applyMap(data);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(toJson()));
      notifyListeners();
    } catch (_) {}
  }

  void _applyMap(Map<String, dynamic> map) {
    showStoriesCapsule = map['showStoriesCapsule'] as bool? ?? true;
    showTawasheehCapsule = map['showTawasheehCapsule'] as bool? ?? true;
    showRadioCapsule = map['showRadioCapsule'] as bool? ?? true;
    enableAyahPronunciation = map['enableAyahPronunciation'] as bool? ?? true;
    enableLockScreenBanner = map['enableLockScreenBanner'] as bool? ?? true;
    enableZakatCalculator = map['enableZakatCalculator'] as bool? ?? true;
    enablePersonalKhatmaPlan = map['enablePersonalKhatmaPlan'] as bool? ?? true;
    enableFridaySunnah = map['enableFridaySunnah'] as bool? ?? true;
    defaultPrePrayerMinutes =
        ((map['defaultPrePrayerMinutes'] as num?)?.toInt() ?? 10).clamp(0, 45);
    final ded = (map['defaultKhatmaDedication'] as String?)?.trim();
    if (ded != null && ded.isNotEmpty) defaultKhatmaDedication = ded;
    final sig = (map['signatureText'] as String?)?.trim();
    if (sig != null && sig.isNotEmpty) signatureText = sig;
  }

  Map<String, dynamic> toJson() => {
        'showStoriesCapsule': showStoriesCapsule,
        'showTawasheehCapsule': showTawasheehCapsule,
        'showRadioCapsule': showRadioCapsule,
        'enableAyahPronunciation': enableAyahPronunciation,
        'enableLockScreenBanner': enableLockScreenBanner,
        'enableZakatCalculator': enableZakatCalculator,
        'enablePersonalKhatmaPlan': enablePersonalKhatmaPlan,
        'enableFridaySunnah': enableFridaySunnah,
        'defaultPrePrayerMinutes': defaultPrePrayerMinutes,
        'defaultKhatmaDedication': defaultKhatmaDedication,
        'signatureText': signatureText,
      };
}

/// Super Admin tab for controlling every feature toggle, signature, defaults & banners.
class AdminAppControlsView extends StatefulWidget {
  const AdminAppControlsView({super.key, required this.onAudit});
  final Future<void> Function(String action, String target) onAudit;

  @override
  State<AdminAppControlsView> createState() => _AdminAppControlsViewState();
}

class _AdminAppControlsViewState extends State<AdminAppControlsView> {
  final _ctrl = AppRemoteControls.instance;
  late final TextEditingController _dedicationCtrl;
  late final TextEditingController _signatureCtrl;
  late bool _showStories;
  late bool _showTawasheeh;
  late bool _showRadio;
  late bool _enableAyahAudio;
  late bool _enableLockBanner;
  late bool _enableZakat;
  late bool _enableKhatmaPlan;
  late bool _enableFridaySunnah;
  late int _prePrayerMin;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _showStories = _ctrl.showStoriesCapsule;
    _showTawasheeh = _ctrl.showTawasheehCapsule;
    _showRadio = _ctrl.showRadioCapsule;
    _enableAyahAudio = _ctrl.enableAyahPronunciation;
    _enableLockBanner = _ctrl.enableLockScreenBanner;
    _enableZakat = _ctrl.enableZakatCalculator;
    _enableKhatmaPlan = _ctrl.enablePersonalKhatmaPlan;
    _enableFridaySunnah = _ctrl.enableFridaySunnah;
    _prePrayerMin = _ctrl.defaultPrePrayerMinutes;
    _dedicationCtrl =
        TextEditingController(text: _ctrl.defaultKhatmaDedication);
    _signatureCtrl = TextEditingController(text: _ctrl.signatureText);
    _ctrl.syncFromCloud().then((_) {
      if (!mounted) return;
      setState(() {
        _showStories = _ctrl.showStoriesCapsule;
        _showTawasheeh = _ctrl.showTawasheehCapsule;
        _showRadio = _ctrl.showRadioCapsule;
        _enableAyahAudio = _ctrl.enableAyahPronunciation;
        _enableLockBanner = _ctrl.enableLockScreenBanner;
        _enableZakat = _ctrl.enableZakatCalculator;
        _enableKhatmaPlan = _ctrl.enablePersonalKhatmaPlan;
        _enableFridaySunnah = _ctrl.enableFridaySunnah;
        _prePrayerMin = _ctrl.defaultPrePrayerMinutes;
        _dedicationCtrl.text = _ctrl.defaultKhatmaDedication;
        _signatureCtrl.text = _ctrl.signatureText;
      });
    });
  }

  @override
  void dispose() {
    _dedicationCtrl.dispose();
    _signatureCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'published': true,
        'showStoriesCapsule': _showStories,
        'showTawasheehCapsule': _showTawasheeh,
        'showRadioCapsule': _showRadio,
        'enableAyahPronunciation': _enableAyahAudio,
        'enableLockScreenBanner': _enableLockBanner,
        'enableZakatCalculator': _enableZakat,
        'enablePersonalKhatmaPlan': _enableKhatmaPlan,
        'enableFridaySunnah': _enableFridaySunnah,
        'defaultPrePrayerMinutes': _prePrayerMin,
        'defaultKhatmaDedication': _dedicationCtrl.text.trim(),
        'signatureText': _signatureCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      await FirebaseFirestore.instance
          .collection('content')
          .doc('app_controls')
          .set(payload);
      await widget.onAudit('update_app_controls', 'global_controls');
      await _ctrl.syncFromCloud();
      if (mounted) {
        showAthrSnack(context, 'تم حفظ ونشر إعدادات التحكم الشامل بنجاح');
      }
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
              const Row(
                children: [
                  Icon(Icons.tune_rounded, color: AthrPalette.goldDark),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'التحكم الشامل في ميزات التطبيق',
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'أي تغيير هنا يُنشر فورًا لكل المستخدمين دون الحاجة لتحديث التطبيق.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const Divider(height: 20),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار زر القصص والسيرة والصحابة في الرئيسية'),
                value: _showStories,
                onChanged: (v) => setState(() => _showStories = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار زر التواشيح والابتهالات في الرئيسية'),
                value: _showTawasheeh,
                onChanged: (v) => setState(() => _showTawasheeh = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار زر راديو القرآن الكريم في الرئيسية'),
                value: _showRadio,
                onChanged: (v) => setState(() => _showRadio = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل نطق الآية بصوت الشيخ داخل المصحف'),
                value: _enableAyahAudio,
                onChanged: (v) => setState(() => _enableAyahAudio = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('إظهار شريط الصلاة القادمة على شاشة القفل'),
                value: _enableLockBanner,
                onChanged: (v) => setState(() => _enableLockBanner = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل خطة ختم القرآن الفردية (15/30/60 يوم)'),
                value: _enableKhatmaPlan,
                onChanged: (v) => setState(() => _enableKhatmaPlan = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل قائمة سنن يوم الجمعة'),
                value: _enableFridaySunnah,
                onChanged: (v) => setState(() => _enableFridaySunnah = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('تفعيل حاسبة الزكاة والصدقة'),
                value: _enableZakat,
                onChanged: (v) => setState(() => _enableZakat = v),
              ),
              const Divider(height: 20),
              const Text(
                'التنبيه الصوتي الافتراضي قبل الصلاة (بالدقائق)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final m in const [5, 10, 15, 20, 30])
                    ChoiceChip(
                      label: Text('$m دقيقة'),
                      selected: _prePrayerMin == m,
                      onSelected: (_) => setState(() => _prePrayerMin = m),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _dedicationCtrl,
                decoration: const InputDecoration(
                  labelText: 'الاسم الافتراضي للإهداء عند إنشاء ختمة جديدة',
                  prefixIcon: Icon(Icons.favorite_outline_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _signatureCtrl,
                decoration: const InputDecoration(
                  labelText: 'نص توقيع المطور في الإعدادات',
                  prefixIcon: Icon(Icons.verified_outlined),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.cloud_upload_rounded),
                label: const Text('حفظ ونشر التحكم الشامل'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
