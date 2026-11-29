import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart' show green, gold, cream;

class HisnEntry {
  const HisnEntry(this.id, this.chapter, this.reference, this.arabic);
  final String id, chapter, reference, arabic;
}

class HisnCorpus {
  HisnCorpus._(this.entries);
  final List<HisnEntry> entries;
  static Future<HisnCorpus>? _cached;
  static Future<HisnCorpus> load() => _cached ??= _read();

  static Future<HisnCorpus> _read() async {
    final raw = jsonDecode(await rootBundle.loadString('assets/hisn/catalogue.json'))
      as Map<String, dynamic>;
    final chapters = {for (final c in raw['chapters'] as List)
      c['id'] as String: '${c['number']} · ${c['title']}'};
    final entries = <HisnEntry>[];
    for (final item in raw['entries'] as List) {
      final entry = item as Map<String, dynamic>;
      final variations = entry['variations'] as List?;
      final steps = variations == null ? entry['steps'] as List? ?? []
        : (variations.first as Map)['steps'] as List? ?? [];
      final texts = <String>[];
      for (final step in steps) {
        for (final i in (step['items'] as List? ?? [])) {
          final dua = i['dua'];
          if (dua is Map && dua['arabic'] is String) texts.add(dua['arabic'] as String);
        }
      }
      final arabic = texts.where((s) => s.trim().isNotEmpty).join('\n\n');
      if (arabic.isEmpty) continue; // Instruction-only entries have no Arabic text.
      entries.add(HisnEntry(entry['id'] as String,
        chapters[entry['chapterId']] ?? '', '${entry['sourceReference']}', arabic));
    }
    if ((raw['chapters'] as List).length != 132 || (raw['entries'] as List).length != 267 ||
        entries.length != 230) {
      throw const FormatException('Hisn corpus validation failed');
    }
    return HisnCorpus._(entries);
  }
}

class HisnPage extends StatefulWidget {
  const HisnPage({super.key});
  @override
  State<HisnPage> createState() => _HisnPageState();
}

class _HisnPageState extends State<HisnPage> {
  String query = '';
  SharedPreferences? prefs;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) { if (mounted) setState(() => prefs = p); });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('حصن المسلم')),
    body: FutureBuilder<HisnCorpus>(future: HisnCorpus.load(), builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('تعذر التحقق من بيانات حصن المسلم'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final entries = snapshot.data!.entries.where((entry) =>
        entry.arabic.contains(query) || entry.chapter.toLowerCase().contains(query.toLowerCase()) ||
        entry.reference.contains(query)).toList();
      return Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search),
            hintText: 'ابحث في الذكر أو رقم الباب والمصدر', filled: true),
          onChanged: (value) => setState(() => query = value.trim()))),
        Expanded(child: ListView.builder(itemCount: entries.length, itemBuilder: (context, i) {
          final entry = entries[i];
          return Card(color: green, child: ListTile(
            title: Text(entry.arabic, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: cream, fontSize: 20)),
            subtitle: Text('باب ${entry.chapter} · حصن المسلم ${entry.reference}',
              style: const TextStyle(color: gold)),
            trailing: Icon(prefs?.getBool('hisn_fav_${entry.id}') == true
              ? Icons.favorite : Icons.chevron_left, color: gold),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(
              builder: (_) => HisnReader(entry: entry))).then((_) => setState(() {}))));
        })),
        TextButton(onPressed: () => launchUrl(Uri.parse('https://opendua.org/licence/data')),
          child: const Text('بيانات OpenDua v0.0.4 · CC BY 4.0 · حصن المسلم')),
      ]);
    }));
}

class HisnReader extends StatefulWidget {
  const HisnReader({super.key, required this.entry});
  final HisnEntry entry;
  @override
  State<HisnReader> createState() => _HisnReaderState();
}

class _HisnReaderState extends State<HisnReader> {
  int count = 0;
  double fontSize = 26;
  bool favourite = false;
  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => favourite = p.getBool('hisn_fav_${widget.entry.id}') ?? false);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('حصن المسلم ${widget.entry.reference}'), actions: [
      IconButton(tooltip: 'نسخ الذكر', icon: const Icon(Icons.copy), onPressed: () async {
        await Clipboard.setData(ClipboardData(text: widget.entry.arabic));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم نسخ الذكر')));
        }
      }),
      IconButton(tooltip: 'المفضلة', icon: Icon(favourite ? Icons.favorite : Icons.favorite_border),
        onPressed: () async {
          final p = await SharedPreferences.getInstance();
          await p.setBool('hisn_fav_${widget.entry.id}', !favourite);
          if (mounted) setState(() => favourite = !favourite);
        }),
    ]),
    body: SafeArea(child: Column(children: [
      Padding(padding: const EdgeInsets.all(12), child: Text('باب ${widget.entry.chapter}',
        style: const TextStyle(color: gold, fontSize: 18))),
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Text(
        widget.entry.arabic, textAlign: TextAlign.justify,
        style: TextStyle(color: cream, fontFamily: 'NotoNaskhArabic',
          fontSize: fontSize, height: 1.9)))),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(onPressed: () => setState(() => fontSize = (fontSize - 2).clamp(20, 40)),
          icon: const Icon(Icons.remove, color: gold)),
        Text('التكرار: $count', style: const TextStyle(color: gold, fontSize: 22)),
        IconButton(onPressed: () => setState(() => fontSize = (fontSize + 2).clamp(20, 40)),
          icon: const Icon(Icons.add, color: gold)),
      ]),
      Padding(padding: const EdgeInsets.only(bottom: 18), child: FilledButton.icon(
        onPressed: () => setState(() => count++), icon: const Icon(Icons.touch_app),
        label: const Text('قرأت الذكر'))),
    ])));
}
