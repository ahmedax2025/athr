import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/services/platform_bridge.dart';
import '../core/theme/athr_theme.dart';
import '../core/widgets/athr_components.dart';
import 'khatma_service.dart';

class CharityCase {
  const CharityCase({
    required this.id,
    required this.title,
    required this.description,
    required this.targetAmount,
    required this.collectedAmount,
    required this.status,
    this.mainImageUrl,
    this.extraImageUrls = const [],
    this.externalUrl,
    this.contactLabel,
  });

  final String id;
  final String title;
  final String description;
  final double targetAmount;
  final double collectedAmount;
  final String status; // published, active, completed, closed, pending_review
  final String? mainImageUrl;
  final List<String> extraImageUrls;
  final String? externalUrl;
  final String? contactLabel;

  double get remaining => (targetAmount - collectedAmount).clamp(0, double.infinity);
  double get progress =>
      targetAmount <= 0 ? 0 : (collectedAmount / targetAmount).clamp(0.0, 1.0);

  String get arabicStatus => switch (status) {
        'published' || 'active' => 'نشطة',
        'completed' => 'مكتملة',
        'closed' => 'مغلقة',
        'pending_review' => 'قيد المراجعة',
        _ => 'نشطة',
      };

  factory CharityCase.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final extras = (d['extraImages'] as List? ?? d['images'] as List? ?? [])
        .map((e) => e.toString())
        .where((s) => s.trim().isNotEmpty)
        .take(3)
        .toList();
    return CharityCase(
      id: doc.id,
      title: d['title'] as String? ?? 'حالة إنسانية',
      description: d['description'] as String? ?? '',
      targetAmount: (d['targetAmount'] as num?)?.toDouble() ?? 0,
      collectedAmount: (d['collectedAmount'] as num?)?.toDouble() ?? 0,
      status: d['status'] as String? ?? 'published',
      mainImageUrl: d['mainImage'] as String? ?? d['imageUrl'] as String?,
      extraImageUrls: extras,
      externalUrl: d['donationUrl'] as String? ?? d['externalUrl'] as String?,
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
                        stream: service.db
                            .collection('cases')
                            .where(
                              'status',
                              whereIn: const [
                                'published',
                                'active',
                                'completed',
                                'closed',
                              ],
                            )
                            .snapshots(),
                        builder: (context, snap) {
                          if (snap.hasError) {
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
                              .toList();
                          if (_filter == 'active') {
                            cases = cases
                                .where(
                                  (c) =>
                                      c.status == 'published' ||
                                      c.status == 'active',
                                )
                                .toList();
                          } else if (_filter != 'all') {
                            cases = cases
                                .where((c) => c.status == _filter)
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
                        'المجمّع: ${item.collectedAmount.toStringAsFixed(0)} ج.م',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'المتبقي: ${item.remaining.toStringAsFixed(0)} ج.م (${(item.progress * 100).round()}%)',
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
              'ساهم في تفريج كربة: ${item.title}\n${item.description}\nالمتبقي: ${item.remaining.toStringAsFixed(0)} ج.م\nعبر تطبيق أثر لا ينقطع',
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
                      Text('المطلوب: ${item.targetAmount.toStringAsFixed(0)} ج.م'),
                      Text('المجمّع: ${item.collectedAmount.toStringAsFixed(0)} ج.م'),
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
                    'المتبقي: ${item.remaining.toStringAsFixed(0)} ج.م · الحالة: ${item.arabicStatus}',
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
            const SizedBox(height: 20),
            if (item.externalUrl != null && item.externalUrl!.isNotEmpty)
              FilledButton.icon(
                onPressed: () {
                  final uri = Uri.tryParse(item.externalUrl!);
                  if (uri != null) launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text(item.contactLabel ?? 'التواصل أو التبرع عبر الجهة الموثوقة'),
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
