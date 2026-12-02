import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';

/// Secure Admin Console backed exclusively by Firebase Authentication +
/// Firestore Security Rules (no hardcoded admin credentials or secrets).
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _initialized = false;
  bool _verifiedAdmin = false;
  String? _statusMsg;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('لوحة الإدارة'),
        actions: [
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
                  : _buildConsole(),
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

  Widget _buildConsole() {
    final db = FirebaseFirestore.instance;
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'حالات فك كرب'),
              Tab(text: 'الإشعارات'),
              Tab(text: 'السجل والإحصائيات'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildCasesManager(db),
                _buildNotificationsManager(db),
                _buildAuditView(db),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCasesManager(FirebaseFirestore db) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _showCaseEditor(db),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة حالة جديدة'),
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
                  final d = docs[i].data();
                  return Card(
                    child: ListTile(
                      title: Text(d['title'] as String? ?? 'حالة'),
                      subtitle: Text(
                        'الحالة: ${d['status']} · المجمّع: ${d['collectedAmount']}/${d['targetAmount']}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            _showCaseEditor(db, doc: docs[i]);
                          } else {
                            await docs[i].reference.update({'status': action});
                            await _audit('case_status_$action', docs[i].id);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('تعديل')),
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

  Future<void> _showCaseEditor(
    FirebaseFirestore db, {
    DocumentSnapshot<Map<String, dynamic>>? doc,
  }) async {
    final existing = doc?.data();
    final title = TextEditingController(text: existing?['title'] as String?);
    final desc = TextEditingController(text: existing?['description'] as String?);
    final target = TextEditingController(
      text: '${existing?['targetAmount'] ?? ''}',
    );
    final collected = TextEditingController(
      text: '${existing?['collectedAmount'] ?? 0}',
    );
    final url = TextEditingController(text: existing?['donationUrl'] as String?);
    var status = existing?['status'] as String? ?? 'pending_review';

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(doc == null ? 'حالة جديدة' : 'تعديل الحالة'),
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
                  decoration: const InputDecoration(labelText: 'الوصف'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: target,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'المبلغ المطلوب'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: collected,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'المبلغ المجمّع'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(labelText: 'رابط التبرع/التواصل الخارجي'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: status,
                  items: const [
                    DropdownMenuItem(value: 'pending_review', child: Text('قيد المراجعة')),
                    DropdownMenuItem(value: 'published', child: Text('نشطة (منشورة)')),
                    DropdownMenuItem(value: 'completed', child: Text('مكتملة')),
                    DropdownMenuItem(value: 'closed', child: Text('مغلقة')),
                  ],
                  onChanged: (v) {
                    if (v != null) update(() => status = v);
                  },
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
      final payload = {
        'title': title.text.trim(),
        'description': desc.text.trim(),
        'targetAmount': double.tryParse(target.text.trim()) ?? 0,
        'collectedAmount': double.tryParse(collected.text.trim()) ?? 0,
        'donationUrl': url.text.trim(),
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (doc == null) {
        final ref = await db.collection('cases').add(payload);
        await _audit('create_case', ref.id);
      } else {
        await doc.reference.update(payload);
        await _audit('update_case', doc.id);
      }
    }
    title.dispose();
    desc.dispose();
    target.dispose();
    collected.dispose();
    url.dispose();
  }

  Widget _buildNotificationsManager(FirebaseFirestore db) {
    final title = TextEditingController();
    final body = TextEditingController();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'نشر إشعار عام داخل التطبيق',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'العنوان'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: body,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'نص الإشعار'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    if (title.text.trim().isEmpty) return;
                    final ref = await db.collection('notifications').add({
                      'title': title.text.trim(),
                      'body': body.text.trim(),
                      'published': true,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                    await _audit('publish_notification', ref.id);
                    title.clear();
                    body.clear();
                    if (mounted) showAthrSnack(context, 'تم نشر الإشعار');
                  },
                  child: const Text('نشر الإشعار'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAuditView(FirebaseFirestore db) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: db
          .collection('admin_audit')
          .orderBy('createdAt', descending: true)
          .limit(30)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('لا توجد عمليات مسجلة'));
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text('${d['action']}'),
                subtitle: Text('الهدف: ${d['target']}'),
              ),
            );
          },
        );
      },
    );
  }
}
