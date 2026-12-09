import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/services/cloud_sync_service.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'admin_app_controls.dart';
import 'admin_audio_library.dart';
import 'admin_more_views.dart';
import 'admin_sections.dart';
import 'charity.dart';
import 'khatma_service.dart';

/// Enterprise Super Admin Cloud Control Center for «أثر لا ينقطع».
/// Backed exclusively by Firebase Authentication + Security Rules + Cloudflare Worker.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage>
    with SingleTickerProviderStateMixin {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _searchCtrl = TextEditingController();
  late final TabController _tabs = TabController(length: 12, vsync: this);

  bool _loading = false;
  bool _initialized = false;
  bool _verifiedAdmin = false;
  String? _statusMsg;

  Map<String, dynamic>? _analytics;
  Map<String, dynamic>? _workerHealth;
  String _searchQuery = '';
  int _deviceCount = 0;
  int _khatmaTotal = 0;
  int _khatmaActive = 0;
  int _khatmaCompleted = 0;
  int _khatmaPartsDone = 0;
  int _khatmaParticipants = 0;
  int _charityActive = 0;
  int _charityCompleted = 0;
  double _charityCollected = 0;
  double _charityGoal = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _email.dispose();
    _password.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final err =
        KhatmaService.instance == null ? await KhatmaService.initialize() : null;
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _statusMsg = err;
        _initialized = true;
      });
      return;
    }
    await _checkServerAdminAccess();
    if (_verifiedAdmin) {
      await _loadDashboardMetrics();
    }
    if (mounted) setState(() => _initialized = true);
  }

  Future<void> _checkServerAdminAccess() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      _verifiedAdmin = false;
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('admin_audit')
          .limit(1)
          .get();
      _verifiedAdmin = true;
      _statusMsg = null;
    } on FirebaseException catch (e) {
      _verifiedAdmin = false;
      _statusMsg = e.code == 'permission-denied'
          ? 'هذا الحساب مسجّل الدخول لكنه لا يملك صلاحيات الإدارة في قواعد الأمان.'
          : KhatmaService.friendlyFirebaseError(e);
    }
  }

  Future<void> _loadDashboardMetrics() async {
    final db = FirebaseFirestore.instance;
    try {
      final results = await Future.wait([
        AdminWorkerClient.getHealth().catchError((_) => <String, dynamic>{}),
        AdminWorkerClient.getAnalytics().catchError((_) => <String, dynamic>{}),
        db.collection('khatmas').get(),
        db.collection('cases').get(),
        db.collection('push_devices').count().get(),
      ]);

      final health = results[0] as Map<String, dynamic>;
      final ga = results[1] as Map<String, dynamic>;
      final khatmas =
          results[2] as QuerySnapshot<Map<String, dynamic>>;
      final cases = results[3] as QuerySnapshot<Map<String, dynamic>>;
      final devicesSnap = results[4] as AggregateQuerySnapshot;

      var kActive = 0, kDone = 0, kParts = 0, kMembers = 0;
      for (final d in khatmas.docs) {
        final data = d.data();
        final completed = (data['completedParts'] as List?)?.length ?? 0;
        kParts += completed;
        kMembers += (data['memberCount'] as num?)?.toInt() ?? 0;
        if (completed >= 30) {
          kDone++;
        } else if (data['closed'] != true) {
          kActive++;
        }
      }

      var cActive = 0, cDone = 0;
      var cCollected = 0.0, cGoal = 0.0;
      for (final d in cases.docs) {
        final item = CharityCase.fromDoc(d);
        cCollected += item.collectedAmount;
        cGoal += item.targetAmount;
        if (item.effectiveState == 'completed') {
          cDone++;
        } else if (item.effectiveState == 'published' ||
            item.effectiveState == 'active') {
          cActive++;
        }
      }

      if (mounted) {
        setState(() {
          _workerHealth = health.isEmpty ? null : health;
          _analytics = ga.containsKey('error') || ga.isEmpty ? null : ga;
          _deviceCount = devicesSnap.count ?? 0;
          _khatmaTotal = khatmas.docs.length;
          _khatmaActive = kActive;
          _khatmaCompleted = kDone;
          _khatmaPartsDone = kParts;
          _khatmaParticipants = kMembers;
          _charityActive = cActive;
          _charityCompleted = cDone;
          _charityCollected = cCollected;
          _charityGoal = cGoal;
        });
      }
    } catch (_) {}
  }

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _statusMsg = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await _checkServerAdminAccess();
      if (_verifiedAdmin) {
        await AthrCloudSync.instance.ensureFcmTokenRegistered();
        await AthrCloudSync.instance.syncFromCloud(force: true);
        await _loadDashboardMetrics();
      }
    } on FirebaseAuthException catch (e) {
      _statusMsg = e.message ?? 'فشل تسجيل الدخول (${e.code})';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _audit(String action, String target) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('admin_audit').add({
      'actorUid': uid,
      'action': action,
      'target': target,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettingsController.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('مركز التحكم السحابي · السوبر بانل'),
          actions: [
            IconButton(
              tooltip: 'الوضع الليلي / النهاري',
              icon: Icon(
                Theme.of(context).brightness == Brightness.dark
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
              ),
              onPressed: () {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                settings.setThemeMode(isDark ? ThemeMode.light : ThemeMode.dark);
              },
            ),
            if (_verifiedAdmin)
              IconButton(
                tooltip: 'إدارة القصص والتواشيح',
                icon: const Icon(Icons.podcasts_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => AdminAudioLibraryPage(onAudit: _audit),
                  ),
                ),
              ),
            if (_verifiedAdmin)
              IconButton(
                tooltip: 'تحديث الإحصائيات',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _loadDashboardMetrics,
              ),
            if (_verifiedAdmin)
              IconButton(
                tooltip: 'تسجيل الخروج',
                icon: const Icon(Icons.logout_rounded),
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  await FirebaseAuth.instance.signInAnonymously();
                  if (mounted) {
                    setState(() => _verifiedAdmin = false);
                  }
                },
              ),
          ],
          bottom: _verifiedAdmin
              ? TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  indicatorColor: AthrPalette.goldLight,
                  labelColor: AthrPalette.goldLight,
                  unselectedLabelColor:
                      AthrPalette.inkDark.withValues(alpha: 0.72),
                  tabs: const [
                    Tab(text: 'الإحصائيات'),
                    Tab(text: 'الرئيسية'),
                    Tab(text: 'التذكارية'),
                    Tab(text: 'الأذان'),
                    Tab(text: 'القراء'),
                    Tab(text: 'الإذاعات'),
                    Tab(text: 'الختمات'),
                    Tab(text: 'فك كرب'),
                    Tab(text: 'الإشعارات'),
                    Tab(text: 'المكتبة الصوتية'),
                    Tab(text: 'التحكم الشامل'),
                    Tab(text: 'النظام والسجل'),
                  ],
                )
              : null,
        ),
        body: !_initialized
            ? const Center(child: CircularProgressIndicator())
            : KhatmaService.instance == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _statusMsg ?? 'الخدمة السحابية غير متصلة حاليًا',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : !_verifiedAdmin
                    ? _buildLoginForm()
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (v) =>
                                  setState(() => _searchQuery = v.trim()),
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: const Icon(Icons.search_rounded),
                                hintText:
                                    'بحث سريع في أقسام الإدارة أو الانتقال لقسم...',
                                suffixIcon: _searchQuery.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear_rounded),
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          setState(() => _searchQuery = '');
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                          if (_searchQuery.isNotEmpty)
                            _buildSearchResultsStrip(),
                          Expanded(
                            child: TabBarView(
                              controller: _tabs,
                              children: [
                                _buildOverviewTab(),
                                AdminHomeManagerView(onAudit: _audit),
                                AdminMemorialManagerView(onAudit: _audit),
                                AdminAdhanManagerView(onAudit: _audit),
                                AdminRecitersManagerView(onAudit: _audit),
                                AdminRadioManagerView(onAudit: _audit),
                                AdminKhatmasModeratorView(onAudit: _audit),
                                AdminCharityManagerView(onAudit: _audit),
                                AdminNotificationsView(onAudit: _audit),
                                AdminAudioLibraryPage(onAudit: _audit),
                                AdminAppControlsView(onAudit: _audit),
                                _buildSystemAndAuditTab(),
                              ],
                            ),
                          ),
                        ],
                      ),
      ),
    );
  }

  Widget _buildSearchResultsStrip() {
    const sections = <(String label, int tabIdx)>[
      ('الإحصائيات والزوار', 0),
      ('الرئيسية والبانر الموسمي', 1),
      ('الشاشة والبطاقة التذكارية', 2),
      ('أصوات الأذان والمؤذنون', 3),
      ('قراء القرآن الكريم', 4),
      ('إذاعات القرآن والباك أب', 5),
      ('إدارة الختمات الجماعية', 6),
      ('حالات فك كرب', 7),
      ('بث الإشعارات والـ Push', 8),
      ('القصص والسيرة والصحابة والتواشيح', 9),
      ('التحكم الشامل وميزات التطبيق والتوقيع', 10),
      ('تواصل معنا والصيانة والتحديثات والسجل', 11),
    ];
    final matches = sections
        .where((s) => s.$1.contains(_searchQuery))
        .toList();
    if (matches.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final m in matches)
            ActionChip(
              avatar: const Icon(Icons.arrow_back_rounded, size: 15),
              label: Text(m.$1, style: const TextStyle(fontSize: 12)),
              onPressed: () {
                _tabs.animateTo(m.$2);
                _searchCtrl.clear();
                setState(() => _searchQuery = '');
              },
            ),
        ],
      ),
    );
  }

  Widget _buildLoginForm() {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SatinCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 46,
                  color: AthrPalette.petroleum,
                ),
                const SizedBox(height: 10),
                const Text(
                  'تسجيل دخول المشرفين',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'تُتحقق الصلاحيات عبر Firebase Authentication وقواعد الأمان على الخادم مباشرة.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'البريد الإلكتروني'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _password,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة المرور'),
                ),
                if (_statusMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _statusMsg!,
                    style: const TextStyle(color: AthrPalette.danger),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _loading ? null : _signIn,
                  child: Text(_loading ? 'جارٍ التحقق...' : 'دخول'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab() {
    final ga = _analytics;
    final days = ((ga?['days'] as List?) ?? [])
        .whereType<Map>()
        .map((m) => (
              label: m['label']?.toString() ?? '',
              count: (m['count'] as num?)?.toInt() ?? 0,
            ))
        .toList();
    final countries = ((ga?['countries'] as List?) ?? [])
        .whereType<Map>()
        .take(5)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Shortcuts
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _shortcutChip('حالة فك كرب', Icons.volunteer_activism_outlined, 6),
              const SizedBox(width: 8),
              _shortcutChip('بث إشعار', Icons.campaign_outlined, 7),
              const SizedBox(width: 8),
              _shortcutChip('بانر الرئيسية', Icons.view_quilt_outlined, 1),
              const SizedBox(width: 8),
              _shortcutChip('أصوات الأذان', Icons.music_note_outlined, 3),
              const SizedBox(width: 8),
              _shortcutChip('التذكارية', Icons.favorite_outline_rounded, 2),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // KPI Grid
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.48,
          children: [
            AdminStatCard(
              darkAccent: true,
              title: 'إجمالي المستخدمين',
              value: '${ga?['total'] ?? '—'}',
              subtitle: 'نشطون الآن: ${ga?['live'] ?? 0}',
              icon: Icons.people_outline_rounded,
            ),
            AdminStatCard(
              title: 'نشاط اليوم / الشهر',
              value: '${ga?['today'] ?? '—'} / ${ga?['month'] ?? '—'}',
              subtitle: 'جدد اليوم: ${ga?['newToday'] ?? 0}',
              icon: Icons.trending_up_rounded,
            ),
            AdminStatCard(
              title: 'الأجهزة المسجلة',
              value: '$_deviceCount',
              subtitle: 'Push FCM Tokens',
              icon: Icons.devices_rounded,
            ),
            AdminStatCard(
              title: 'الختمات الجماعية',
              value: '$_khatmaTotal ($_khatmaActive نشطة)',
              subtitle: 'مكتملة: $_khatmaCompleted · أجزاء: $_khatmaPartsDone · مشاركون: $_khatmaParticipants',
              icon: Icons.menu_book_rounded,
            ),
            AdminStatCard(
              title: 'حالات فك كرب',
              value: '$_charityActive نشطة',
              subtitle: 'مكتملة: $_charityCompleted',
              icon: Icons.volunteer_activism_outlined,
            ),
            AdminStatCard(
              darkAccent: true,
              title: 'إجمالي المبالغ',
              value: '${_charityCollected.toStringAsFixed(0)} ج.م',
              subtitle: 'من أصل ${_charityGoal.toStringAsFixed(0)} ج.م',
              icon: Icons.account_balance_wallet_outlined,
            ),
          ],
        ),
        const SizedBox(height: 12),
        AdminMiniBarChart(
          title: 'المستخدمون النشطون خلال آخر 7 أيام (GA4)',
          rows: days,
        ),
        if (countries.isNotEmpty) ...[
          const SizedBox(height: 12),
          SatinCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'أكثر الدول استخدامًا (آخر 30 يومًا)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                for (final c in countries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('${c['label']}'),
                        Text(
                          '${c['count']} مستخدم',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        SatinCard(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(
                _workerHealth != null
                    ? Icons.cloud_done_rounded
                    : Icons.cloud_queue_rounded,
                color: _workerHealth != null
                    ? AthrPalette.success
                    : AthrPalette.goldDark,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _workerHealth != null
                      ? 'Cloudflare Worker متصل (v${_workerHealth!['version']}) · Firebase Spark مجاني'
                      : 'اضغط تحديث لجلب إحصائيات Cloudflare Worker والـ GA4',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _shortcutChip(String label, IconData icon, int tabIdx) {
    return ActionChip(
      avatar: Icon(icon, size: 17, color: AthrPalette.petroleum),
      label: Text(label),
      onPressed: () => _tabs.animateTo(tabIdx),
    );
  }

  Widget _buildSystemAndAuditTab() {
    final db = FirebaseFirestore.instance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AdminSettingsAndSystemView(onAudit: _audit),
        const SizedBox(height: 18),
        const Text(
          'آخر عمليات الإدارة (Audit Log)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 6),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db
              .collection('admin_audit')
              .orderBy('createdAt', descending: true)
              .limit(20)
              .snapshots(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final docs = snap.data!.docs;
            if (docs.isEmpty) {
              return const Text('لا توجد عمليات مسجلة');
            }
            return Column(
              children: [
                for (final doc in docs)
                  Card(
                    child: ListTile(
                      dense: true,
                      leading: const Icon(Icons.history_rounded),
                      title: Text('${doc.data()['action']}'),
                      subtitle: Text('الهدف: ${doc.data()['target']}'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
