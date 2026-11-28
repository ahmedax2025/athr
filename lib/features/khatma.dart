import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, green, gold, cream;
import 'khatma_service.dart';
import 'juz_reader.dart';

class KhatmaPage extends StatefulWidget {
  const KhatmaPage({super.key});
  @override
  State<KhatmaPage> createState() => _KhatmaPageState();
}
class _KhatmaPageState extends State<KhatmaPage> {
  String? error;
  bool loading = true;
  @override
  void initState() { super.initState(); _connect(); }
  Future<void> _connect() async {
    final failure = KhatmaService.instance == null ? await KhatmaService.initialize() : null;
    if (mounted) setState(() { error = failure; loading = false; });
  }
  @override
  Widget build(BuildContext context) {
    final service = KhatmaService.instance;
    return Scaffold(appBar: AppBar(title: const Text('الختمات الجماعية')),
      body: loading ? const Center(child: CircularProgressIndicator()) :
      service == null ? Center(child: Padding(padding: const EdgeInsets.all(24),
        child: Text(error ?? 'الخدمة غير متاحة', textAlign: TextAlign.center,
          style: const TextStyle(color: cream, fontSize: 18)))) :
      Column(children: [
        Padding(padding: const EdgeInsets.all(14), child: Row(children: [
          Expanded(child: FilledButton.icon(icon: const Icon(Icons.add),
            onPressed: () => _create(context, service), label: const Text('ختمة جديدة'))),
          const SizedBox(width: 8),
          Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.key),
            onPressed: () => _join(context, service), label: const Text('الانضمام برمز'))),
        ])),
        const Padding(padding: EdgeInsets.all(8), child: Align(alignment: Alignment.centerRight,
          child: Text('ختماتي', style: TextStyle(color: gold, fontSize: 23)))),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: service.myRooms(), builder: (context, snapshot) {
            if (snapshot.hasError) return _error(snapshot.error);
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) {
              return const Center(child: Text('لا توجد ختمات مشتركة بعد',
                style: TextStyle(color: cream)));
            }
            return ListView(children: docs.map((doc) => _roomCard(context, doc)).toList());
          })),
        const Padding(padding: EdgeInsets.all(8), child: Align(alignment: Alignment.centerRight,
          child: Text('ختمات متاحة', style: TextStyle(color: gold, fontSize: 23)))),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: service.publicRooms(), builder: (context, snapshot) {
            if (snapshot.hasError) return _error(snapshot.error);
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            return ListView(children: snapshot.data!.docs.where((doc) => doc.data()['closed'] != true)
              .map((doc) => _roomCard(context, doc)).toList());
          })),
      ]));
  }
  Widget _error(Object? e) => Center(child: Text('تعذر عرض الختمات: $e',
    style: const TextStyle(color: cream)));
  Widget _roomCard(BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return Card(color: green, child: ListTile(
      title: Text(data['title'] as String? ?? 'ختمة',
        style: const TextStyle(color: cream, fontWeight: FontWeight.bold)),
      subtitle: Text('${data['memberCount']}/${data['capacity']} مشارك · '
        '${(data['completedParts'] as List?)?.length ?? 0}/30 جزء · ${data['closed'] == true ? 'مغلقة' : 'جارية'}',
        style: const TextStyle(color: gold)),
      trailing: const Icon(Icons.chevron_left, color: gold),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(
        builder: (_) => KhatmaDetail(code: doc.id)))));
  }
  Future<void> _create(BuildContext context, KhatmaService service) async {
    final name = await _askName(context);
    if (name == null || name.length < 2 || !context.mounted) return;
    final title = TextEditingController();
    bool isPublic = true, auto = true;
    int capacity = 30;
    DateTime deadline = DateTime.now().add(const Duration(days: 30));
    final data = await showDialog<(String, bool, bool, int, DateTime)?>(context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) => AlertDialog(
        title: const Text('إنشاء ختمة جماعية'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, maxLength: 60,
            decoration: const InputDecoration(labelText: 'اسم الختمة')),
          SwitchListTile(title: const Text('ختمة عامة'), value: isPublic,
            onChanged: (v) => update(() => isPublic = v)),
          SwitchListTile(title: const Text('توزيع تلقائي'), value: auto,
            onChanged: (v) => update(() => auto = v)),
          DropdownButton<int>(value: capacity, items: [2, 5, 10, 15, 30]
            .map((v) => DropdownMenuItem(value: v, child: Text('$v مشارك'))).toList(),
            onChanged: (v) => update(() => capacity = v ?? 30)),
          TextButton(onPressed: () async {
            final chosen = await showDatePicker(context: context,
              firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)),
              initialDate: deadline);
            if (chosen != null) update(() => deadline = chosen);
          }, child: Text('الموعد النهائي: ${deadline.day}/${deadline.month}/${deadline.year}')),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context,
            (title.text.trim(), isPublic, auto, capacity, deadline)), child: const Text('إنشاء'))],
      )));
    title.dispose();
    if (data == null || !context.mounted) return;
    try {
      final code = await service.create(title: data.$1, name: name,
        isPublic: data.$2, auto: data.$3, capacity: data.$4,
        deadline: data.$5);
      if (context.mounted) {
        Navigator.push(context, MaterialPageRoute<void>(
          builder: (_) => KhatmaDetail(code: code)));
      }
    } catch (e) { if (context.mounted) _message(context, '$e'); }
  }
  Future<void> _join(BuildContext context, KhatmaService service) async {
    final name = await _askName(context);
    if (name == null || name.length < 2 || !context.mounted) return;
    final ctrl = TextEditingController();
    final code = await showDialog<String>(context: context, builder: (context) => AlertDialog(
      title: const Text('رمز الختمة'), content: TextField(controller: ctrl,
        decoration: const InputDecoration(labelText: 'الصق رمز الختمة')),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()),
          child: const Text('إرسال طلب'))]));
    ctrl.dispose();
    if (code == null || code.isEmpty || !context.mounted) return;
    try { await service.requestJoin(code, name);
      if (context.mounted) _message(context, 'أُرسل الطلب إلى مالك الختمة للموافقة');
    } catch (e) { if (context.mounted) _message(context, '$e'); }
  }
}


Future<String?> _askName(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return null;
  final ctrl = TextEditingController(text: prefs.getString('khatma_name'));
  final result = await showDialog<String>(context: context, builder: (context) => AlertDialog(
    title: const Text('اسمك داخل الختمة'), content: TextField(controller: ctrl,
      maxLength: 60, decoration: const InputDecoration(hintText: 'الاسم الظاهر للمشاركين')),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
      FilledButton(onPressed: () => Navigator.pop(context, ctrl.text.trim()),
        child: const Text('متابعة'))]));
  ctrl.dispose();
  if (result != null && result.length >= 2) await prefs.setString('khatma_name', result);
  return result;
}

void _message(BuildContext context, String text) => ScaffoldMessenger.of(context)
  .showSnackBar(SnackBar(content: Text(text)));

class KhatmaDetail extends StatelessWidget {
  const KhatmaDetail({super.key, required this.code});
  final String code;
  @override
  Widget build(BuildContext context) {
    final service = KhatmaService.instance!;
    final room = service.rooms.doc(code);
    return Scaffold(appBar: AppBar(title: const Text('الختمة الجماعية')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: room.snapshots(), builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('تعذر قراءة الختمة: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!.data();
          if (data == null) return const Center(child: Text('الختمة غير موجودة'));
          final owner = data['creatorId'] == service.uid;
          final joined = (data['memberIds'] as List).contains(service.uid);
          final completed = List<int>.from(data['completedParts'] as List);
          return ListView(padding: const EdgeInsets.all(16), children: [
            Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(
              color: green, border: Border.all(color: gold),
              borderRadius: BorderRadius.circular(24)), child: Column(children: [
                const Icon(Icons.auto_stories, color: gold, size: 46),
                Text(data['title'] as String, style: const TextStyle(
                  color: cream, fontSize: 25, fontWeight: FontWeight.bold)),
                Text('${completed.length}/30 جزء مكتمل', style: const TextStyle(color: gold)),
                LinearProgressIndicator(value: completed.length / 30),
                const SizedBox(height: 12),
                SelectableText('رمز المشاركة: $code', style: const TextStyle(color: cream)),
              ])),
            if (owner && data['closed'] == true)
              FilledButton(onPressed: () async {
                final yes = await showDialog<bool>(context: context, builder: (dialog) =>
                  AlertDialog(title: const Text('حذف الختمة نهائيًا؟'),
                    content: const Text('سيتم حذف المشاركين والطلبات والتذكيرات أيضًا.'),
                    actions: [TextButton(onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('إلغاء')),
                      FilledButton(onPressed: () => Navigator.pop(dialog, true),
                        child: const Text('حذف'))]));
                if (yes != true) return;
                try { await service.deleteClosed(code);
                  if (context.mounted) Navigator.pop(context);
                } catch (e) { if (context.mounted) _message(context, '$e'); }
              }, child: const Text('حذف الختمة نهائيًا')),
            if (!joined) Padding(padding: const EdgeInsets.all(10), child: FilledButton(
              onPressed: () async {
                final name = await _askName(context);
                if (name == null || !context.mounted) return;
                try { await service.requestJoin(code, name);
                  if (context.mounted) _message(context, 'أُرسل طلب الانضمام');
                } catch (e) { if (context.mounted) _message(context, '$e'); }
              }, child: const Text('طلب الانضمام'))),
            if (joined && !owner) StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: room.collection('reminders').doc(service.uid).snapshots(),
              builder: (context, reminder) => reminder.data?.exists == true
                ? Card(color: green, child: const ListTile(
                    leading: Icon(Icons.notifications_active, color: gold),
                    title: Text('لديك تذكير من مالك الختمة',
                      style: TextStyle(color: cream))))
                : const SizedBox.shrink()),
            const SizedBox(height: 18),
            const Text('أجزاء القرآن', style: TextStyle(color: gold, fontSize: 22)),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: room.collection('members').snapshots(), builder: (context, membersSnapshot) {
                if (!joined && data['privacy'] == 'private') return const SizedBox.shrink();
                final members = membersSnapshot.data?.docs ?? [];
                final names = {for (final m in members) m.id: m.data()['name'] as String? ?? ''};
                return Column(children: [
                  for (var i = 1; i <= 30; i++) Card(color: green,
                    child: ListTile(leading: CircleAvatar(backgroundColor: completed.contains(i) ? gold : emerald,
                      child: Text('$i', style: TextStyle(color: completed.contains(i) ? emerald : gold))),
                      title: Text('الجزء $i', style: const TextStyle(color: cream)),
                      subtitle: Text(completed.contains(i) ? 'مكتمل' :
                        names[(data['assignments'] as Map)['$i']] ?? 'لم يخصص بعد',
                        style: const TextStyle(color: gold)),
                      trailing: owner && !completed.contains(i)
                        ? PopupMenuButton<String>(icon: const Icon(Icons.manage_accounts, color: gold),
                          itemBuilder: (_) => members.where((m) =>
                            m.id != (data['assignments'] as Map)['$i']).map((m) => PopupMenuItem(
                            value: m.id, child: Text(names[m.id] ?? m.id))).toList(),
                          onSelected: (uid) => _action(context,
                            (data['assignments'] as Map).containsKey('$i')
                              ? service.reassign(code, i, uid) : service.assign(code, uid, i)))
                        : (data['assignments'] as Map)['$i'] == service.uid && !completed.contains(i)
                          ? IconButton(tooltip: 'اقرأ الجزء', icon: const Icon(Icons.menu_book, color: gold),
                            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(
                              builder: (_) => JuzReader(code: code, part: i)))) : null)),
                ]);
              }),
            if (owner && data['closed'] != true) ...[
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: room.collection('members').snapshots(),
                builder: (context, memberSnapshot) => Column(children: [
                  for (final member in memberSnapshot.data?.docs ?? [])
                    if (member.id != service.uid &&
                        !(member.data()['parts'] as List).every(
                          (part) => (member.data()['completed'] as List).contains(part)))
                      ListTile(title: Text(member.data()['name'] as String,
                        style: const TextStyle(color: cream)),
                        trailing: IconButton(tooltip: 'إرسال تذكير داخل التطبيق',
                          icon: const Icon(Icons.notifications_active_outlined, color: gold),
                          onPressed: () => _action(context, service.remind(code, member.id)))),
                ])),
              const SizedBox(height: 20),
              const Text('طلبات الانضمام', style: TextStyle(color: gold, fontSize: 22)),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: room.collection('requests').where('status', isEqualTo: 'pending').snapshots(),
                builder: (context, requests) {
                  if (requests.hasError) return Text('تعذر عرض الطلبات: ${requests.error}');
                  return Column(children: [for (final request in requests.data?.docs ?? [])
                    Card(color: green, child: ListTile(
                      title: Text(request.data()['name'] as String,
                        style: const TextStyle(color: cream)),
                      trailing: Wrap(children: [
                        IconButton(tooltip: 'قبول', icon: const Icon(Icons.check, color: gold),
                          onPressed: () => _action(context, service.approve(code, request.id))),
                        IconButton(tooltip: 'رفض', icon: const Icon(Icons.close, color: cream),
                          onPressed: () => _action(context, service.reject(code, request.id))),
                      ]))) ]);
                }),
              TextButton(onPressed: () => _action(context, service.close(code)),
                child: const Text('إغلاق الختمة')),
            ],
          ]);
        }));
  }
  Future<void> _action(BuildContext context, Future<void> operation) async {
    try { await operation; if (context.mounted) _message(context, 'تم الحفظ'); }
    catch (e) { if (context.mounted) _message(context, '$e'); }
  }
}
