import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/platform_bridge.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';

class CharityDocument {
  const CharityDocument({required this.title, required this.url});
  final String title;
  final String url;

  bool get isImage {
    final lower = url.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
  }

  Map<String, dynamic> toJson() => {'title': title, 'url': url};
}

class CharityCase {
  const CharityCase({
    required this.id,
    required this.title,
    required this.description,
    required this.targetAmount,
    required this.collectedAmount,
    required this.status,
    this.stage,
    this.currency = 'ج.م',
    this.category = '',
    this.priority = 0,
    this.mainImageUrl,
    this.extraImageUrls = const [],
    this.documents = const [],
    this.verified = false,
    this.externalUrl,
    this.instapay = '',
    this.vodafoneCash = '',
    this.paymentNote = '',
    this.contactLabel,
  });

  final String id;
  final String title;
  final String description;
  final double targetAmount;
  final double collectedAmount;
  final String status; // published, active, completed, closed, pending_review
  final String? stage; // optional sub-stage while keeping status=='published'
  final String currency;
  final String category;
  final int priority;
  final String? mainImageUrl;
  final List<String> extraImageUrls;
  final List<CharityDocument> documents;
  final bool verified;
  final String? externalUrl;
  final String instapay;
  final String vodafoneCash;
  final String paymentNote;
  final String? contactLabel;

  String get effectiveState {
    if (stage != null && stage!.isNotEmpty) return stage!;
    if (targetAmount > 0 && collectedAmount >= targetAmount && status == 'published') {
      return 'completed';
    }
    return status;
  }

  double get remaining =>
      (targetAmount - collectedAmount).clamp(0, double.infinity);
  double get progress =>
      targetAmount <= 0 ? 0 : (collectedAmount / targetAmount).clamp(0.0, 1.0);

  String get arabicStatus => switch (effectiveState) {
        'published' || 'active' => 'نشطة',
        'completed' => 'مكتملة',
        'closed' => 'مغلقة',
        'pending_review' => 'قيد المراجعة',
        _ => 'نشطة',
      };

  /// Parses BOTH live production Firestore fields (`details`, `goal`, `collected`,
  /// `instapay`, `vodafoneCash`, `payment`, `imageUrl`, `images`) AND structured
  /// v2 fields (`description`, `targetAmount`, `collectedAmount`, `donationUrl`).
  factory CharityCase.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final extras = (d['extraImages'] as List? ?? d['images'] as List? ?? [])
        .map((e) => e.toString())
        .where((s) => s.trim().isNotEmpty)
        .take(5)
        .toList();
    final docs = <CharityDocument>[];
    for (final rawDoc in (d['documents'] as List? ?? const [])) {
      if (rawDoc is Map) {
        final u = (rawDoc['url'] ?? '').toString().trim();
        final t = (rawDoc['title'] ?? 'مستند توثيق').toString().trim();
        if (u.startsWith('https://')) {
          docs.add(CharityDocument(title: t.isEmpty ? 'مستند توثيق' : t, url: u));
        }
      } else if (rawDoc is String && rawDoc.trim().startsWith('https://')) {
        docs.add(CharityDocument(title: 'مستند توثيق', url: rawDoc.trim()));
      }
    }
    return CharityCase(
      id: doc.id,
      title: (d['title'] as String? ?? 'حالة إنسانية').trim(),
      description:
          (d['description'] as String? ?? d['details'] as String? ?? '').trim(),
      targetAmount: ((d['targetAmount'] ?? d['goal']) as num?)?.toDouble() ?? 0,
      collectedAmount:
          ((d['collectedAmount'] ?? d['collected']) as num?)?.toDouble() ?? 0,
      status: d['status'] as String? ?? 'published',
      stage: d['stage'] as String?,
      currency: (d['currency'] as String? ?? 'ج.م').trim(),
      category: (d['category'] as String? ?? '').trim(),
      priority: (d['priority'] as num?)?.toInt() ?? 0,
      mainImageUrl: d['mainImage'] as String? ?? d['imageUrl'] as String?,
      extraImageUrls: extras,
      documents: docs,
      verified: (d['verified'] as bool? ?? false) || docs.isNotEmpty,
      externalUrl: d['donationUrl'] as String? ?? d['externalUrl'] as String?,
      instapay: (d['instapay'] as String? ?? '').trim(),
      vodafoneCash: (d['vodafoneCash'] as String? ?? '').trim(),
      paymentNote: (d['payment'] as String? ?? '').trim(),
      contactLabel: d['contactLabel'] as String?,
    );
  }
}

class CharityPage extends StatefulWidget {
  const CharityPage({super.key});

  @override
  State<CharityPage> createState() => _CharityPageState();
}

class _CharityPageState extends State<CharityPage> {
  String _filter = 'active'; // active, completed, closed, all
  String? _initError;
  bool _loading = true;
  bool _fallbackPublishedOnly = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final err =
        KhatmaService.instance == null ? await KhatmaService.initialize() : null;
    if (mounted) {
      setState(() {
        _initError = err;
        _loading = false;
      });
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _buildStream(KhatmaService service) {
    if (_fallbackPublishedOnly) {
      return service.db
          .collection('cases')
          .where('status', isEqualTo: 'published')
          .snapshots();
    }
    return service.db
        .collection('cases')
        .where(
          'status',
          whereIn: const ['published', 'active', 'completed', 'closed'],
        )
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final service = KhatmaService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('فك كرب')),
      body: _loading
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const [AthrSkeletonCard(), AthrSkeletonCard()],
            )
          : service == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.volunteer_activism_outlined,
                          size: 54,
                          color: AthrPalette.goldDark,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _initError ??
                              'قسم فك كرب متصل بقاعدة البيانات الموثوقة عند توفر الاتصال.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () {
                            setState(() => _loading = true);
                            _init();
                          },
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('إعادة المحاولة'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                      child: SatinCard(
                        darkAccent: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AthrPalette.goldLight
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AthrPalette.goldLight
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: const Icon(
                                Icons.volunteer_activism_rounded,
                                color: AthrPalette.goldLight,
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'فك كرب · حالات موثّقة',
                                    style: TextStyle(
                                      color: AthrPalette.inkDark,
                                      fontFamily: 'Amiri',
                                      fontSize: 18.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'مراجعة وتوثيق المستندات متاحة داخل تفاصيل كل حالة',
                                    style: TextStyle(
                                      color: AthrPalette.goldLight,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 2),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _filterChip('النشطة', 'active'),
                            const SizedBox(width: 8),
                            _filterChip('المكتملة', 'completed'),
                            const SizedBox(width: 8),
                            _filterChip('المغلقة', 'closed'),
                            const SizedBox(width: 8),
                            _filterChip('الكل', 'all'),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _buildStream(service),
                        builder: (context, snap) {
                          if (snap.hasError) {
                            final err = snap.error.toString();
                            if (!_fallbackPublishedOnly &&
                                err.contains('permission-denied')) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) {
                                  setState(
                                      () => _fallbackPublishedOnly = true);
                                }
                              });
                              return ListView(
                                padding: const EdgeInsets.all(16),
                                children: const [AthrSkeletonCard()],
                              );
                            }
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  KhatmaService.friendlyFirebaseError(
                                    snap.error!,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          }
                          if (!snap.hasData) {
                            return ListView(
                              padding: const EdgeInsets.all(16),
                              children: const [
                                AthrSkeletonCard(),
                                AthrSkeletonCard(),
                              ],
                            );
                          }
                          var cases = snap.data!.docs
                              .map(CharityCase.fromDoc)
                              .where((c) => c.status != 'pending_review')
                              .toList()
                            ..sort((a, b) => b.priority.compareTo(a.priority));

                          if (_filter == 'active') {
                            cases = cases
                                .where(
                                  (c) =>
                                      c.effectiveState == 'published' ||
                                      c.effectiveState == 'active',
                                )
                                .toList();
                          } else if (_filter != 'all') {
                            cases = cases
                                .where((c) => c.effectiveState == _filter)
                                .toList();
                          }
                          if (cases.isEmpty) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'لا توجد حالات منشورة في هذا التصنيف حاليًا.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            );
                          }
                          return ListView.builder(
                            padding: const EdgeInsets.all(14),
                            itemCount: cases.length,
                            itemBuilder: (context, i) =>
                                _caseCard(context, cases[i]),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _filterChip(String label, String value) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == value,
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Widget _caseCard(BuildContext context, CharityCase item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SatinCard(
        padding: EdgeInsets.zero,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => CharityCaseDetailPage(item: item),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (item.mainImageUrl != null && item.mainImageUrl!.isNotEmpty)
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(22)),
                child: Image.network(
                  item.mainImageUrl!,
                  height: 165,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            fontSize: 21,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AthrPalette.petroleum,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          item.arabicStatus,
                          style: const TextStyle(
                            color: AthrPalette.goldLight,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (item.verified || item.category.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (item.verified)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AthrPalette.success.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color:
                                    AthrPalette.success.withValues(alpha: 0.4),
                                width: 0.7,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 13,
                                  color: AthrPalette.success,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  item.documents.isNotEmpty
                                      ? 'موثّقة (${item.documents.length} مستند)'
                                      : 'حالة موثّقة',
                                  style: const TextStyle(
                                    color: AthrPalette.success,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (item.category.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AthrPalette.gold.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.category,
                              style: const TextStyle(
                                color: AthrPalette.goldDark,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: item.progress,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(999),
                    color: AthrPalette.petroleum,
                    backgroundColor:
                        AthrPalette.gold.withValues(alpha: 0.25),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'المجمّع: ${item.collectedAmount.toStringAsFixed(0)} ${item.currency}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'المتبقي: ${item.remaining.toStringAsFixed(0)} ${item.currency} (${(item.progress * 100).round()}%)',
                        style: const TextStyle(
                          color: AthrPalette.goldDark,
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CharityCaseDetailPage extends StatelessWidget {
  const CharityCaseDetailPage({super.key, required this.item});
  final CharityCase item;

  @override
  Widget build(BuildContext context) {
    final images = [
      if (item.mainImageUrl != null && item.mainImageUrl!.isNotEmpty)
        item.mainImageUrl!,
      ...item.extraImageUrls,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل الحالة'),
        actions: [
          IconButton(
            tooltip: 'مشاركة الحالة',
            icon: const Icon(Icons.share_outlined),
            onPressed: () => PlatformBridge.shareText(
              'ساهم في تفريج كربة: ${item.title}\n${item.description}\nالمتبقي: ${item.remaining.toStringAsFixed(0)} ${item.currency}\nعبر تطبيق أثر لا ينقطع',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (images.isNotEmpty)
              SizedBox(
                height: 210,
                child: PageView.builder(
                  itemCount: images.length,
                  itemBuilder: (context, idx) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.network(
                        images[idx],
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AthrPalette.sandCard,
                          child: const Center(
                            child: Icon(Icons.image_not_supported_outlined),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 14),
            Text(
              item.title,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            SatinCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'المطلوب: ${item.targetAmount.toStringAsFixed(0)} ${item.currency}',
                      ),
                      Text(
                        'المجمّع: ${item.collectedAmount.toStringAsFixed(0)} ${item.currency}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: item.progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'المتبقي: ${item.remaining.toStringAsFixed(0)} ${item.currency} · الحالة: ${item.arabicStatus}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: AthrPalette.goldDark,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(item.description, style: const TextStyle(height: 1.7)),
            if (item.verified || item.documents.isNotEmpty) ...[
              const SizedBox(height: 16),
              SatinCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          color: AthrPalette.success,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'المستندات والتوثيق',
                            style: TextStyle(
                              fontFamily: 'Amiri',
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (item.documents.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: Text(
                          'تمت مراجعة الحالة والتحقق من صحتها من قِبل الإدارة.',
                          style: TextStyle(fontSize: 12.5),
                        ),
                      )
                    else ...[
                      const SizedBox(height: 8),
                      for (final doc in item.documents)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            doc.isImage
                                ? Icons.image_outlined
                                : Icons.description_outlined,
                            color: AthrPalette.petroleum,
                          ),
                          title: Text(
                            doc.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          trailing: TextButton(
                            onPressed: () {
                              if (doc.isImage) {
                                showDialog<void>(
                                  context: context,
                                  builder: (ctx) => Dialog(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AppBar(
                                          title: Text(doc.title),
                                          automaticallyImplyLeading: false,
                                          actions: [
                                            IconButton(
                                              icon: const Icon(
                                                  Icons.close_rounded),
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                            ),
                                          ],
                                        ),
                                        InteractiveViewer(
                                          child: Image.network(
                                            doc.url,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, _, _) =>
                                                const Padding(
                                              padding: EdgeInsets.all(24),
                                              child: Text(
                                                  'تعذر تحميل صورة المستند'),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              } else {
                                launchUrl(
                                  Uri.parse(doc.url),
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            },
                            child: const Text('عرض'),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
            if (item.instapay.isNotEmpty ||
                item.vodafoneCash.isNotEmpty ||
                item.paymentNote.isNotEmpty) ...[
              const SizedBox(height: 16),
              SatinCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'وسائل المساهمة المعلنة للحالة',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (item.instapay.isNotEmpty)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.account_balance_outlined,
                          color: AthrPalette.petroleum,
                        ),
                        title: const Text('InstaPay / تحويل بنكي'),
                        subtitle: Text(item.instapay),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 19),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: item.instapay));
                            showAthrSnack(context, 'تم نسخ بيانات InstaPay');
                          },
                        ),
                      ),
                    if (item.vodafoneCash.isNotEmpty)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.phone_android_rounded,
                          color: AthrPalette.goldDark,
                        ),
                        title: const Text('فودافون كاش / محفظة إلكترونية'),
                        subtitle: Text(item.vodafoneCash),
                        trailing: IconButton(
                          icon: const Icon(Icons.copy_rounded, size: 19),
                          onPressed: () {
                            Clipboard.setData(
                              ClipboardData(text: item.vodafoneCash),
                            );
                            showAthrSnack(context, 'تم نسخ رقم المحفظة');
                          },
                        ),
                      ),
                    if (item.paymentNote.isNotEmpty)
                      Text(
                        item.paymentNote,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            if (item.externalUrl != null && item.externalUrl!.isNotEmpty)
              FilledButton.icon(
                onPressed: () {
                  final uri = Uri.tryParse(item.externalUrl!);
                  if (uri != null) {
                    launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(
                  item.contactLabel ?? 'التواصل أو التبرع عبر الجهة الموثوقة',
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'لا يعالج التطبيق أي مدفوعات مالية داخليًا؛ جميع المساهمات تتم عبر القنوات الخارجية الموثوقة المعلنة للحالة مع الحفاظ التام على خصوصية أصحاب الحالات.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
