import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/services/platform_bridge.dart';
import '../core/services/preferences_service.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'juz_reader.dart';
import 'khatma_service.dart';

class KhatmaPage extends StatefulWidget {
  const KhatmaPage({super.key});

  @override
  State<KhatmaPage> createState() => _KhatmaPageState();
}

class _KhatmaPageState extends State<KhatmaPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 3, vsync: this);
  final settings = AppSettingsController.instance;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    final failure =
        KhatmaService.instance == null ? await KhatmaService.initialize() : null;
    if (mounted) {
      setState(() {
        _error = failure;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = KhatmaService.instance;
    return AnimatedBuilder(
      animation: settings,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('الختمات الجماعية'),
          bottom: TabBar(
            controller: _tabs,
            indicatorColor: AthrPalette.goldLight,
            labelColor: AthrPalette.goldLight,
            unselectedLabelColor: AthrPalette.inkDark.withValues(alpha: 0.72),
            tabs: const [
              Tab(text: 'ختماتي'),
              Tab(text: 'ختمات متاحة'),
              Tab(text: 'السجل'),
            ],
          ),
        ),
        body: _loading
            ? ListView(
                padding: const EdgeInsets.all(16),
                children: const [AthrSkeletonCard(), AthrSkeletonCard()],
              )
            : service == null
                ? _buildDisconnected(context)
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                icon: const Icon(Icons.add_rounded),
                                onPressed: () => _create(context, service),
                                label: const Text('ختمة جديدة'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                icon: const Icon(Icons.key_rounded),
                                onPressed: () => _join(context, service),
                                label: const Text('الانضمام برمز'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: TabBarView(
                          controller: _tabs,
                          children: [
                            _buildRoomsStream(
                              service.myRooms(),
                              emptyText: 'لا توجد ختمات مشتركة بعد',
                            ),
                            _buildRoomsStream(
                              service.publicRooms(),
                              filterOpen: true,
                              emptyText: 'لا توجد ختمات عامة مفتوحة حاليًا',
                            ),
                            _buildArchiveTab(),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  Widget _buildDisconnected(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 52,
              color: AthrPalette.goldDark,
            ),
            const SizedBox(height: 12),
            Text(
              _error ?? 'خدمة الختمات غير متاحة حاليًا',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                setState(() => _loading = true);
                _connect();
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('إعادة المحاولة'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRoomsStream(
    Stream<QuerySnapshot<Map<String, dynamic>>> stream, {
    bool filterOpen = false,
    required String emptyText,
  }) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                KhatmaService.friendlyFirebaseError(snapshot.error!),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: const [AthrSkeletonCard(), AthrSkeletonCard()],
          );
        }
        var docs = snapshot.data!.docs;
        if (filterOpen) {
          docs = docs.where((d) => d.data()['closed'] != true).toList();
        }
        if (docs.isEmpty) {
          return Center(child: Text(emptyText));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: docs.length,
          itemBuilder: (context, i) => _roomCard(context, docs[i]),
        );
      },
    );
  }

  Widget _roomCard(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final completed = (data['completedParts'] as List?)?.length ?? 0;
    final closed = data['closed'] == true;
    final dedicated = data['dedicatedTo'] as String?;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SatinCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => KhatmaDetail(code: doc.id),
          ),
        ),
        child: Row(
          children: [
            AnimatedProgressRing(
              progress: completed / 30.0,
              size: 54,
              strokeWidth: 5,
              child: Text(
                '$completed',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['title'] as String? ?? 'ختمة',
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (dedicated != null && dedicated.isNotEmpty)
                    Text(
                      'إهداء لروح: $dedicated',
                      style: const TextStyle(
                        color: AthrPalette.goldDark,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  const SizedBox(height: 2),
                  Text(
                    '${data['memberCount']}/${data['capacity']} مشارك · '
                    '$completed/30 جزء · ${closed ? 'مغلقة' : completed >= 30 ? 'مكتملة' : 'نشطة'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left_rounded),
          ],
        ),
      ),
    );
  }

  Widget _buildArchiveTab() {
    final items = settings.khatmaArchive;
    if (items.isEmpty) {
      return const Center(
        child: Text('ستُحفظ هنا الختمات التي شاركت في إتمامها بإذن الله'),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return Card(
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: AthrPalette.petroleum,
              child: Icon(Icons.workspace_premium_rounded,
                  color: AthrPalette.goldLight),
            ),
            title: Text(item.title,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              'أُتمّت في ${item.completedAt.day}/${item.completedAt.month}/${item.completedAt.year}'
              '${item.dedicatedTo != null ? ' · إهداء: ${item.dedicatedTo}' : ''}',
            ),
          ),
        );
      },
    );
  }

  Future<void> _create(BuildContext context, KhatmaService service) async {
    final name = await _askName(context);
    if (name == null || name.length < 2 || !context.mounted) return;

    final title = TextEditingController();
    final desc = TextEditingController();
    final personNameCtrl = TextEditingController();
    final recipients = <KhatmaDedicationPerson>[
      const KhatmaDedicationPerson(
        name: 'عبدالوكيل عبدالسيد محمد',
        status: 'deceased',
      ),
    ];
    var personStatus = 'deceased';
    var includeDedication = true;
    var isPublic = true;
    var auto = true;
    var startImmediately = true;
    var capacity = 30;
    var startDate = DateTime.now();
    var deadline = DateTime.now().add(const Duration(days: 30));

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('إنشاء ختمة جماعية'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: title,
                  maxLength: 60,
                  decoration: const InputDecoration(labelText: 'اسم الختمة'),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: desc,
                  maxLength: 140,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(labelText: 'وصف اختياري'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('إهداء ثواب ودعاء لأشخاص'),
                  subtitle: const Text(
                    'يمكن الإهداء لشخص أو أكثر (متوفين أو أحياء) أو لوجه الله دون اسم',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: includeDedication,
                  onChanged: (v) => update(() => includeDedication = v),
                ),
                if (includeDedication) ...[
                  if (recipients.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < recipients.length; i++)
                          InputChip(
                            label: Text(
                              '${recipients[i].name} (${recipients[i].isLiving ? 'حي' : 'متوفى'})',
                              style: const TextStyle(fontSize: 12),
                            ),
                            onDeleted: () =>
                                update(() => recipients.removeAt(i)),
                          ),
                      ],
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: personNameCtrl,
                          decoration: const InputDecoration(
                            labelText: 'إضافة اسم المُهدى له',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'إضافة',
                        onPressed: () {
                          final v = personNameCtrl.text.trim();
                          if (v.length < 2) return;
                          update(() {
                            recipients.add(
                              KhatmaDedicationPerson(
                                name: v,
                                status: personStatus,
                              ),
                            );
                            personNameCtrl.clear();
                          });
                        },
                        icon: const Icon(Icons.add_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'deceased', label: Text('متوفى')),
                      ButtonSegment(value: 'living', label: Text('حيّ يرزق')),
                    ],
                    selected: {personStatus},
                    onSelectionChanged: (s) =>
                        update(() => personStatus = s.first),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    KhatmaGrammarHelper.formatBanner(recipients),
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          color: AthrPalette.goldDark,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('ختمة عامة'),
                  value: isPublic,
                  onChanged: (v) => update(() => isPublic = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('توزيع تلقائي عادل للأجزاء'),
                  subtitle: const Text(
                    'عند إيقافه يتمكن الأعضاء من التطوع للأجزاء الحرة',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: auto,
                  onChanged: (v) => update(() => auto = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('بدء الختمة فورًا'),
                  subtitle: const Text(
                    'عند التفعيل يُثبّت الإهداء؛ وعند الإيقاف يمكنك تعديل الإهداء قبل إعلان البدء',
                    style: TextStyle(fontSize: 11.5),
                  ),
                  value: startImmediately,
                  onChanged: (v) => update(() => startImmediately = v),
                ),
                DropdownButtonFormField<int>(
                  value: capacity,
                  decoration: const InputDecoration(
                    labelText: 'الحد الأقصى للمشاركين',
                  ),
                  items: [2, 3, 5, 6, 10, 15, 30]
                      .map((v) => DropdownMenuItem(value: v, child: Text('$v مشارك')))
                      .toList(),
                  onChanged: (v) => update(() => capacity = v ?? 30),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now(),
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                            initialDate: startDate,
                          );
                          if (picked != null) update(() => startDate = picked);
                        },
                        child: Text(
                          'البداية: ${startDate.day}/${startDate.month}',
                        ),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            firstDate: startDate,
                            lastDate:
                                DateTime.now().add(const Duration(days: 365)),
                            initialDate: deadline.isBefore(startDate)
                                ? startDate
                                : deadline,
                          );
                          if (picked != null) update(() => deadline = picked);
                        },
                        child: Text(
                          'الإتمام: ${deadline.day}/${deadline.month}/${deadline.year}',
                        ),
                      ),
                    ),
                  ],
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
              child: const Text('إنشاء'),
            ),
          ],
        ),
      ),
    );

    final pendingText = personNameCtrl.text.trim();
    if (includeDedication && pendingText.length >= 2) {
      recipients.add(
        KhatmaDedicationPerson(name: pendingText, status: personStatus),
      );
    }
    final titleVal = title.text.trim();
    final descVal = desc.text.trim();
    final dedList = includeDedication ? List<KhatmaDedicationPerson>.from(recipients) : const <KhatmaDedicationPerson>[];
    title.dispose();
    desc.dispose();
    personNameCtrl.dispose();

    if (result != true || !context.mounted) return;
    try {
      final code = await service.create(
        title: titleVal,
        name: name,
        description: descVal,
        dedications: dedList,
        isPublic: isPublic,
        auto: auto,
        capacity: capacity,
        startDate: startDate,
        deadline: deadline,
        startImmediately: startImmediately,
      );
      if (context.mounted) {
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => KhatmaDetail(code: code)),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showAthrSnack(context, KhatmaService.friendlyFirebaseError(e));
      }
    }
  }

  Future<void> _join(BuildContext context, KhatmaService service) async {
    final name = await _askName(context);
    if (name == null || name.length < 2 || !context.mounted) return;
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('الانضمام برمز أو رابط دعوة'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'الصق رمز الختمة أو رابط الدعوة',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('إرسال طلب'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (code == null || code.isEmpty || !context.mounted) return;
    try {
      await service.requestJoin(code, name);
      if (context.mounted) {
        showAthrSnack(context, 'أُرسل الطلب إلى منشئ الختمة للموافقة');
      }
    } catch (e) {
      if (context.mounted) {
        showAthrSnack(context, KhatmaService.friendlyFirebaseError(e));
      }
    }
  }
}

Future<String?> _askName(BuildContext context) async {
  final prefs = await SharedPreferences.getInstance();
  if (!context.mounted) return null;
  final ctrl = TextEditingController(text: prefs.getString('khatma_name'));
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('اسمك داخل الختمة'),
      content: TextField(
        controller: ctrl,
        maxLength: 60,
        decoration: const InputDecoration(hintText: 'الاسم الظاهر للمشاركين'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('متابعة'),
        ),
      ],
    ),
  );
  ctrl.dispose();
  if (result != null && result.length >= 2) {
    await prefs.setString('khatma_name', result);
  }
  return result;
}

class KhatmaDetail extends StatelessWidget {
  const KhatmaDetail({super.key, required this.code});
  final String code;

  @override
  Widget build(BuildContext context) {
    final service = KhatmaService.instance!;
    final room = service.rooms.doc(code);

    return Scaffold(
      appBar: AppBar(title: const Text('تفاصيل الختمة الجماعية')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: room.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(KhatmaService.friendlyFirebaseError(snapshot.error!)),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!.data();
          if (data == null) {
            return const Center(child: Text('الختمة غير موجودة أو حُذفت'));
          }

          final owner = data['creatorId'] == service.uid;
          final joined = (data['memberIds'] as List).contains(service.uid);
          final closed = data['closed'] == true;
          final started = data['started'] != false;
          final dedicationLocked = data['dedicationLocked'] == true || started;
          final completed = List<int>.from(data['completedParts'] as List);
          final title = data['title'] as String? ?? 'ختمة';
          final description = data['description'] as String?;
          final dedications = KhatmaGrammarHelper.parseRecipients(data);
          final dedicatedTo = dedications.isNotEmpty
              ? dedications.map((d) => d.name).join(' و ')
              : (data['dedicatedTo'] as String?);
          final dedicationBanner = KhatmaGrammarHelper.formatBanner(dedications);
          final deadline = (data['deadline'] as Timestamp?)?.toDate();
          final daysLeft = deadline?.difference(DateTime.now()).inDays;
          final isAllDone = completed.length >= 30;
          final statusText = closed
              ? 'مغلقة'
              : isAllDone
                  ? 'مكتملة'
                  : !started
                      ? 'قيد الإعداد قبل البدء'
                      : 'نشطة';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SatinCard(
                darkAccent: true,
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    AnimatedProgressRing(
                      progress: completed.length / 30.0,
                      size: 84,
                      strokeWidth: 7,
                      trackColor: Colors.white.withValues(alpha: 0.16),
                      progressColor: AthrPalette.goldLight,
                      child: Text(
                        '${(completed.length * 100 / 30).round()}%',
                        style: const TextStyle(
                          color: AthrPalette.inkDark,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AthrPalette.goldLight,
                        fontFamily: 'Amiri',
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AthrPalette.inkDark.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                    if (dedications.isNotEmpty ||
                        (dedicatedTo != null && dedicatedTo.isNotEmpty)) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: AthrPalette.gold.withValues(alpha: 0.6),
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          dedicationBanner,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AthrPalette.goldLight,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                    ],
                    if (owner && !started && !dedicationLocked && !closed) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AthrPalette.goldLight,
                              side: BorderSide(
                                color: AthrPalette.goldLight
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                            onPressed: () => _editDedicationsDialog(
                              context,
                              service,
                              code,
                              dedications,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('تعديل الإهداء قبل البدء'),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AthrPalette.gold,
                              foregroundColor: AthrPalette.petroleumDeep,
                            ),
                            onPressed: () =>
                                _runAction(context, service.startKhatma(code)),
                            icon: const Icon(Icons.play_arrow_rounded, size: 18),
                            label: const Text('بدء الختمة وتثبيت الإهداء'),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      '${completed.length} / 30 جزء مكتمل · الحالة: $statusText'
                      '${daysLeft != null ? (daysLeft >= 0 ? ' · متبقي $daysLeft يوم' : ' · انتهى الموعد') : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.copy_rounded, size: 16),
                          label: Text('نسخ الرمز: $code'),
                          onPressed: () async {
                            await Clipboard.setData(ClipboardData(text: code));
                            if (context.mounted) {
                              showAthrSnack(context, 'تم نسخ رمز الختمة');
                            }
                          },
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.share_outlined, size: 16),
                          label: const Text('مشاركة الدعوة'),
                          onPressed: () {
                            final msg = 'انضم إلينا في "$title" على تطبيق أثر لا ينقطع.\n'
                                '${dedicatedTo != null ? 'إهداء لروح: $dedicatedTo\n' : ''}'
                                'رمز الختمة: $code\nرابط الدعوة: athr://khatma/$code';
                            PlatformBridge.shareText(msg, subject: title);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              if (isAllDone)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: FilledButton.icon(
                    onPressed: () {
                      AppSettingsController.instance.archiveCompletedKhatma(
                        CompletedKhatmaRecord(
                          code: code,
                          title: title,
                          dedicatedTo: dedicatedTo,
                          completedAt: DateTime.now(),
                          totalParts: 30,
                        ),
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => KhatmaCelebrationPage(
                            title: title,
                            dedicatedTo: dedicatedTo,
                            dedications: dedications,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.celebration_outlined),
                    label: const Text('شاشة إتمام الختمة ودعاء الختم'),
                  ),
                ),

              // Join Request & Status for non-members
              if (!joined && !closed)
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream: room.collection('requests').doc(service.uid).snapshots(),
                  builder: (context, reqSnap) {
                    final status = reqSnap.data?.data()?['status'] as String?;
                    if (status == 'pending') {
                      return const Card(
                        child: ListTile(
                          leading: Icon(Icons.hourglass_top_rounded,
                              color: AthrPalette.goldDark),
                          title: Text('طلب الانضمام قيد المراجعة'),
                          subtitle: Text('بانتظار موافقة منشئ الختمة'),
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FilledButton.icon(
                        onPressed: () async {
                          final name = await _askName(context);
                          if (name == null || !context.mounted) return;
                          try {
                            await service.requestJoin(code, name);
                            if (context.mounted) {
                              showAthrSnack(context, 'أُرسل طلب الانضمام بنجاح');
                            }
                          } catch (e) {
                            if (context.mounted) {
                              showAthrSnack(
                                context,
                                KhatmaService.friendlyFirebaseError(e),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.group_add_rounded),
                        label: Text(
                          status == 'rejected'
                              ? 'إعادة إرسال طلب الانضمام'
                              : 'طلب الانضمام للختمة',
                        ),
                      ),
                    );
                  },
                ),

              // Pending Part Transfers (Incoming & Outgoing)
              if (joined && !closed)
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: room
                      .collection('transfers')
                      .where('status', isEqualTo: 'pending')
                      .snapshots(),
                  builder: (context, trSnap) {
                    final trDocs = trSnap.data?.docs ?? [];
                    final relevant = trDocs.where((doc) {
                      final d = doc.data();
                      return d['toUid'] == service.uid ||
                          d['fromUid'] == service.uid;
                    }).toList();
                    if (relevant.isEmpty) return const SizedBox.shrink();
                    return Column(
                      children: [
                        for (final doc in relevant)
                          Builder(
                            builder: (context) {
                              final tr = doc.data();
                              final part = (tr['part'] as num?)?.toInt() ?? 1;
                              final isIncoming = tr['toUid'] == service.uid;
                              return Card(
                                color: AthrPalette.gold.withValues(alpha: 0.14),
                                child: ListTile(
                                  leading: Icon(
                                    isIncoming
                                        ? Icons.move_to_inbox_rounded
                                        : Icons.outbox_outlined,
                                    color: AthrPalette.goldDark,
                                  ),
                                  title: Text(
                                    isIncoming
                                        ? 'طلب استلام الجزء $part من ${tr['fromName'] ?? 'مشارك'}'
                                        : 'بانتظار قبول الجزء $part لدى ${tr['toName'] ?? 'مشارك'}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  trailing: isIncoming
                                      ? Wrap(
                                          spacing: 4,
                                          children: [
                                            FilledButton(
                                              onPressed: () => _runAction(
                                                context,
                                                service.respondToTransfer(
                                                  code: code,
                                                  part: part,
                                                  accept: true,
                                                ),
                                              ),
                                              child: const Text('قبول'),
                                            ),
                                            TextButton(
                                              onPressed: () => _runAction(
                                                context,
                                                service.respondToTransfer(
                                                  code: code,
                                                  part: part,
                                                  accept: false,
                                                ),
                                              ),
                                              child: const Text('رفض'),
                                            ),
                                          ],
                                        )
                                      : TextButton(
                                          onPressed: () => _runAction(
                                            context,
                                            service.cancelPartTransfer(
                                              code,
                                              part,
                                            ),
                                          ),
                                          child: const Text('إلغاء'),
                                        ),
                                ),
                              );
                            },
                          ),
                      ],
                    );
                  },
                ),

              // Incoming Reminder Banner for member
              if (joined && !owner)
                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                  stream:
                      room.collection('reminders').doc(service.uid).snapshots(),
                  builder: (context, rem) => rem.data?.exists == true
                      ? const Card(
                          child: ListTile(
                            leading: Icon(Icons.notifications_active_rounded,
                                color: AthrPalette.goldDark),
                            title: Text('لديك تذكير لطيف من مالك الختمة'),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),

              const SizedBox(height: 10),
              const Text(
                'أجزاء القرآن الكريم (30 جزءًا)',
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),

              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: room.collection('members').snapshots(),
                builder: (context, membersSnap) {
                  if (!joined && data['privacy'] == 'private') {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          'تفاصيل الأجزاء خاصة بأعضاء الختمة بعد قبول الانضمام.',
                        ),
                      ),
                    );
                  }
                  final members = membersSnap.data?.docs ?? [];
                  final names = {
                    for (final m in members)
                      m.id: m.data()['name'] as String? ?? 'مشارك',
                  };
                  final assignments =
                      Map<String, dynamic>.from(data['assignments'] as Map);

                  return Column(
                    children: [
                      for (var i = 1; i <= 30; i++)
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: completed.contains(i)
                                  ? AthrPalette.gold
                                  : AthrPalette.petroleum,
                              child: Text(
                                '$i',
                                style: TextStyle(
                                  color: completed.contains(i)
                                      ? AthrPalette.petroleumDeep
                                      : AthrPalette.goldLight,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text('الجزء $i',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold)),
                            subtitle: Text(
                              completed.contains(i)
                                  ? 'مكتمل — تقبّل الله'
                                  : names[assignments['$i']] ?? 'لم يُخصص بعد',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (assignments['$i'] == service.uid &&
                                    !completed.contains(i) &&
                                    !closed) ...[
                                  FilledButton.tonalIcon(
                                    onPressed: () => Navigator.push(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) => JuzReader(
                                          code: code,
                                          part: i,
                                          khatmaTitle: title,
                                          dedicatedTo: dedicatedTo,
                                          dedications: dedications,
                                          onAllCompleted: () {
                                            AppSettingsController.instance
                                                .archiveCompletedKhatma(
                                              CompletedKhatmaRecord(
                                                code: code,
                                                title: title,
                                                dedicatedTo: dedicatedTo,
                                                completedAt: DateTime.now(),
                                                totalParts: 30,
                                              ),
                                            );
                                            Navigator.push(
                                              context,
                                              MaterialPageRoute<void>(
                                                builder: (_) =>
                                                    KhatmaCelebrationPage(
                                                  title: title,
                                                  dedicatedTo: dedicatedTo,
                                                  dedications: dedications,
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.menu_book_rounded,
                                      size: 16,
                                    ),
                                    label: const Text('اقرأ'),
                                  ),
                                  if (members.length > 1)
                                    IconButton(
                                      tooltip: 'تحويل الجزء لمشارك آخر',
                                      icon: const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 20,
                                      ),
                                      onPressed: () => _askTransferTarget(
                                        context: context,
                                        service: service,
                                        code: code,
                                        part: i,
                                        members: members,
                                        names: names,
                                      ),
                                    ),
                                ] else if (assignments['$i'] == null &&
                                    joined &&
                                    !completed.contains(i) &&
                                    !closed)
                                  OutlinedButton.icon(
                                    onPressed: () => _runAction(
                                      context,
                                      service.volunteerForPart(code, i),
                                    ),
                                    icon: const Icon(
                                      Icons.volunteer_activism_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('تطوّع'),
                                  ),
                                if (owner && !completed.contains(i) && !closed)
                                  PopupMenuButton<String>(
                                    tooltip: 'تخصيص أو نقل الجزء',
                                    icon: const Icon(Icons.manage_accounts),
                                    itemBuilder: (_) => members
                                        .where((m) => m.id != assignments['$i'])
                                        .map(
                                          (m) => PopupMenuItem(
                                            value: m.id,
                                            child: Text(names[m.id] ?? m.id),
                                          ),
                                        )
                                        .toList(),
                                    onSelected: (uid) => _runAction(
                                      context,
                                      assignments.containsKey('$i')
                                          ? service.reassign(code, i, uid)
                                          : service.assign(code, uid, i),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (owner && !closed) ...[
                        const SizedBox(height: 16),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'المشاركون وإدارة الختمة',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        for (final member in members)
                          if (member.id != service.uid)
                            Card(
                              child: ListTile(
                                title: Text(member.data()['name'] as String),
                                subtitle: Text(
                                  'الأجزاء: ${(member.data()['parts'] as List).join('، ')}',
                                ),
                                trailing: Wrap(
                                  spacing: 4,
                                  children: [
                                    if (!(member.data()['parts'] as List).every(
                                      (part) =>
                                          (member.data()['completed'] as List)
                                              .contains(part),
                                    ))
                                      IconButton(
                                        tooltip: 'إرسال تذكير (كل 12 ساعة)',
                                        icon: const Icon(
                                            Icons.notifications_active_outlined),
                                        onPressed: () => _runAction(
                                          context,
                                          service.remind(code, member.id),
                                        ),
                                      ),
                                    IconButton(
                                      tooltip: 'إزالة المشارك',
                                      icon: const Icon(Icons.person_remove_outlined),
                                      onPressed: () => _runAction(
                                        context,
                                        service.removeMember(code, member.id),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        const SizedBox(height: 14),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'طلبات الانضمام',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                          stream: room
                              .collection('requests')
                              .where('status', isEqualTo: 'pending')
                              .snapshots(),
                          builder: (context, requests) {
                            if (requests.hasError) {
                              return Text(
                                KhatmaService.friendlyFirebaseError(
                                  requests.error!,
                                ),
                              );
                            }
                            final reqDocs = requests.data?.docs ?? [];
                            if (reqDocs.isEmpty) {
                              return const Card(
                                child: ListTile(
                                  title: Text('لا توجد طلبات معلقة حاليًا'),
                                ),
                              );
                            }
                            return Column(
                              children: reqDocs
                                  .map(
                                    (r) => Card(
                                      child: ListTile(
                                        title: Text(r.data()['name'] as String),
                                        trailing: Wrap(
                                          children: [
                                            IconButton(
                                              tooltip: 'قبول',
                                              icon: const Icon(
                                                Icons.check_circle_outline,
                                                color: AthrPalette.success,
                                              ),
                                              onPressed: () => _runAction(
                                                context,
                                                service.approve(code, r.id),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'رفض',
                                              icon: const Icon(
                                                Icons.cancel_outlined,
                                                color: AthrPalette.danger,
                                              ),
                                              onPressed: () => _runAction(
                                                context,
                                                service.reject(code, r.id),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 365)),
                                  initialDate: deadline ??
                                      DateTime.now().add(const Duration(days: 14)),
                                );
                                if (picked != null && context.mounted) {
                                  _runAction(
                                    context,
                                    service.extendDeadline(code, picked),
                                  );
                                }
                              },
                              icon: const Icon(Icons.event_repeat_outlined, size: 18),
                              label: const Text('تعديل الموعد'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _runAction(context, service.close(code)),
                              icon: const Icon(Icons.lock_outline_rounded, size: 18),
                              label: const Text('إغلاق الختمة'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),

              if (joined && !owner && !closed)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('مغادرة الختمة؟'),
                          content: const Text(
                            'ستُحرر أجزاءك غير المكتملة ليُكملها مشارك آخر.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('إلغاء'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('مغادرة'),
                            ),
                          ],
                        ),
                      );
                      if (yes == true && context.mounted) {
                        await _runAction(context, service.leaveKhatma(code));
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('مغادرة الختمة'),
                  ),
                ),

              if (owner && closed)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AthrPalette.danger,
                    ),
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('حذف الختمة نهائيًا؟'),
                          content: const Text(
                            'سيتم حذف المشاركين والطلبات والتذكيرات أيضًا.',
                          ),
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
                      if (yes != true || !context.mounted) return;
                      try {
                        await service.deleteClosed(code);
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (context.mounted) {
                          showAthrSnack(
                            context,
                            KhatmaService.friendlyFirebaseError(e),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('حذف الختمة المغلقة نهائيًا'),
                  ),
                ),

              // Live Activity Feed
              if (joined || data['privacy'] == 'public') ...[
                const SizedBox(height: 18),
                const Text(
                  'سجل نشاط الختمة',
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: room
                      .collection('activity')
                      .orderBy('createdAt', descending: true)
                      .limit(10)
                      .snapshots(),
                  builder: (context, actSnap) {
                    final docs = actSnap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Card(
                        child: ListTile(
                          leading: Icon(Icons.history_rounded),
                          title: Text('سيظهر هنا سجل الإنجازات والتحويلات'),
                        ),
                      );
                    }
                    return Card(
                      child: Column(
                        children: [
                          for (final d in docs)
                            ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.check_circle_outline_rounded,
                                size: 18,
                                color: AthrPalette.goldDark,
                              ),
                              title: Text(d.data()['text'] as String? ?? ''),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _editDedicationsDialog(
    BuildContext context,
    KhatmaService service,
    String code,
    List<KhatmaDedicationPerson> current,
  ) async {
    final list = List<KhatmaDedicationPerson>.from(current);
    final ctrl = TextEditingController();
    var status = 'deceased';
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('تعديل إهداء الختمة قبل البدء'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (list.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < list.length; i++)
                        InputChip(
                          label: Text(
                            '${list[i].name} (${list[i].isLiving ? 'حي' : 'متوفى'})',
                          ),
                          onDeleted: () => update(() => list.removeAt(i)),
                        ),
                    ],
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: ctrl,
                        decoration:
                            const InputDecoration(labelText: 'اسم جديد'),
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () {
                        if (ctrl.text.trim().length < 2) return;
                        update(() {
                          list.add(
                            KhatmaDedicationPerson(
                              name: ctrl.text.trim(),
                              status: status,
                            ),
                          );
                          ctrl.clear();
                        });
                      },
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'deceased', label: Text('متوفى')),
                    ButtonSegment(value: 'living', label: Text('حيّ يرزق')),
                  ],
                  selected: {status},
                  onSelectionChanged: (s) => update(() => status = s.first),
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
    ctrl.dispose();
    if (save == true && context.mounted) {
      await _runAction(context, service.updateDedicationsBeforeStart(code, list));
    }
  }

  Future<void> _askTransferTarget({
    required BuildContext context,
    required KhatmaService service,
    required String code,
    required int part,
    required List<QueryDocumentSnapshot<Map<String, dynamic>>> members,
    required Map<String, String> names,
  }) async {
    final others = members.where((m) => m.id != service.uid).toList();
    if (others.isEmpty) return;
    final myName = names[service.uid] ?? 'مشارك';
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('تحويل الجزء $part إلى مشارك'),
        children: [
          for (final m in others)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m.id),
              child: Text(names[m.id] ?? m.id),
            ),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    await _runAction(
      context,
      service.requestPartTransfer(
        code: code,
        part: part,
        toUid: picked,
        toName: names[picked] ?? 'مشارك',
        fromName: myName,
      ),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    Future<void> operation,
  ) async {
    try {
      await operation;
      if (context.mounted) showAthrSnack(context, 'تم الحفظ بنجاح');
    } catch (e) {
      if (context.mounted) {
        showAthrSnack(context, KhatmaService.friendlyFirebaseError(e));
      }
    }
  }
}

class KhatmaCelebrationPage extends StatefulWidget {
  const KhatmaCelebrationPage({
    super.key,
    required this.title,
    this.dedicatedTo,
    this.dedications = const [],
  });

  final String title;
  final String? dedicatedTo;
  final List<KhatmaDedicationPerson> dedications;

  @override
  State<KhatmaCelebrationPage> createState() => _KhatmaCelebrationPageState();
}

class _KhatmaCelebrationPageState extends State<KhatmaCelebrationPage> {
  final GlobalKey _cardKey = GlobalKey();

  static const _duaText =
      'اللَّهُمَّ ارْحَمْنَا بِالْقُرْآنِ وَاجْعَلْهُ لَنَا إِمَامًا وَنُورًا وَهُدًى وَرَحْمَةً، '
      'اللَّهُمَّ ذَكِّرْنَا مِنْهُ مَا نُسِّينَا وَعَلِّمْنَا مِنْهُ مَا جَهِلْنَا، '
      'وَارْزُقْنَا تِلَاوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ وَاجْعَلْهُ حُجَّةً لَنَا يَا رَبَّ الْعَالَمِينَ.';

  Future<void> _shareCard() async {
    try {
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final img = await boundary.toImage(pixelRatio: 2.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      await PlatformBridge.sharePngBytes(
        data.buffer.asUint8List(),
        fileName: 'athr_khatma_completed.png',
        text: 'الحمد لله الذي بنعمته تتم الصالحات — أُتمّت ${widget.title} عبر تطبيق أثر لا ينقطع',
      );
    } catch (_) {
      await PlatformBridge.shareText(
        'تمت بحمد الله ختمة "${widget.title}"\n$_duaText',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('إتمام الختمة المباركة')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            RepaintBoundary(
              key: _cardKey,
              child: SatinCard(
                darkAccent: true,
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const HeaderCrestEmblem(size: 60),
                    const SizedBox(height: 10),
                    const Text(
                      'الحمد لله الذي بنعمته تتم الصالحات',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AthrPalette.goldLight,
                        fontFamily: 'Amiri',
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 22,
                      ),
                    ),
                    if (widget.dedications.isNotEmpty ||
                        (widget.dedicatedTo != null &&
                            widget.dedicatedTo!.isNotEmpty)) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.dedications.isNotEmpty
                            ? KhatmaGrammarHelper.buildDua(widget.dedications)
                            : 'اللهم اجعل ثواب هذه الختمة في ميزان حسنات ${widget.dedicatedTo} واغفر له وارحمه',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AthrPalette.goldLight,
                          fontSize: 13.5,
                          height: 1.6,
                        ),
                      ),
                    ],
                    const Divider(color: AthrPalette.gold, height: 28),
                    const Text(
                      _duaText,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AthrPalette.inkDark,
                        fontFamily: 'Amiri',
                        fontSize: 20,
                        height: 1.85,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'دعاء مبارك مما جرى عليه العمل عند ختم القرآن (دون نسبته حديثًا مرفوعًا للسنة).',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AthrPalette.inkDark.withValues(alpha: 0.72),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _shareCard,
              icon: const Icon(Icons.share_rounded),
              label: const Text('مشاركة بطاقة إتمام الختمة'),
            ),
          ],
        ),
      ),
    );
  }
}
