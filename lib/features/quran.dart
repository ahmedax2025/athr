import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../main.dart' show emerald, green, gold, cream;

class QuranCorpus {
  QuranCorpus._();
  static Future<QuranCorpus>? _loading;
  static Future<QuranCorpus> load() => _loading ??= _read();
  late final List<Surah> surahs;
  late final List<List<Verse>> verses;
  static Future<QuranCorpus> _read() async {
    final corpus = QuranCorpus._();
    final metadata = jsonDecode(await rootBundle.loadString('assets/quran/surahs.json')) as List;
    corpus.surahs = metadata.map((e) => Surah((e['id'] as num).toInt(),
      e['name'] as String, (e['count'] as num).toInt())).toList();
    corpus.verses = List.generate(114, (_) => <Verse>[]);
    final raw = await rootBundle.loadString('assets/quran/quran-uthmani.txt');
    for (final line in const LineSplitter().convert(raw)) {
      if (!RegExp(r'^\d+\|\d+\|').hasMatch(line)) continue;
      final parts = line.split('|');
      final surah = int.parse(parts[0]);
      final number = int.parse(parts[1]);
      corpus.verses[surah - 1].add(Verse(number, parts.sublist(2).join('|')));
    }
    if (corpus.verses.fold<int>(0, (sum, v) => sum + v.length) != 6236 ||
        corpus.surahs.length != 114) {
      throw const FormatException('Quran corpus validation failed');
    }
    for (var i = 0; i < 114; i++) {
      if (corpus.verses[i].length != corpus.surahs[i].count) {
        throw FormatException('Surah ${i + 1} verse count mismatch');
      }
    }
    return corpus;
  }
}
class Surah {
  const Surah(this.number, this.name, this.count);
  final int number;
  final String name;
  final int count;
}
class Verse {
  const Verse(this.number, this.text);
  final int number;
  final String text;
}

class QuranPage extends StatefulWidget {
  const QuranPage({super.key, this.resume = false});
  final bool resume;
  @override
  State<QuranPage> createState() => _QuranPageState();
}
class _QuranPageState extends State<QuranPage> {
  int? selected;
  double fontSize = 27;
  @override
  void initState() { super.initState(); if (widget.resume) _resume(); }
  Future<void> _resume() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => selected = prefs.getInt('quran_surah') ?? 1);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    appBar: AppBar(backgroundColor: emerald,
      title: Text(selected == null ? 'القرآن الكريم' : 'المصحف العثماني')),
    body: FutureBuilder<QuranCorpus>(future: QuranCorpus.load(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('تعذر التحقق من نص المصحف'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final corpus = snapshot.data!;
        if (selected == null) { return Column(children: [
          Expanded(child: ListView.builder(itemCount: 114, itemBuilder: (_, i) {
            final surah = corpus.surahs[i];
            return Card(color: Colors.white, child: ListTile(
              leading: CircleAvatar(backgroundColor: green,
                child: Text('${surah.number}', style: const TextStyle(color: gold))),
              title: Text('سورة ${surah.name}', style: const TextStyle(color: emerald,
                fontWeight: FontWeight.bold)),
              subtitle: Text('${surah.count} آية', style: const TextStyle(color: green)),
              onTap: () => setState(() => selected = surah.number)));
          })),
          TextButton(onPressed: () => launchUrl(Uri.parse('https://tanzil.net')),
            child: const Text('مصدر النص: مشروع تنزيل · الإصدار 1.1 · tanzil.net',
              style: TextStyle(color: green, fontSize: 12))),
        ]); }
        final surah = corpus.surahs[selected! - 1];
        return Column(children: [
          Container(width: double.infinity, padding: const EdgeInsets.all(12),
            color: green, child: Text('سورة ${surah.name}', textAlign: TextAlign.center,
              style: const TextStyle(color: gold, fontSize: 23))),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            IconButton(onPressed: () => setState(() => fontSize = (fontSize - 2).clamp(20, 38)),
              icon: const Icon(Icons.remove, color: emerald)),
            const Text('حجم الخط', style: TextStyle(color: emerald)),
            IconButton(onPressed: () => setState(() => fontSize = (fontSize + 2).clamp(20, 38)),
              icon: const Icon(Icons.add, color: emerald)),
          ]),
          Expanded(child: ListView.builder(itemCount: surah.count, itemBuilder: (_, i) {
            final verse = corpus.verses[surah.number - 1][i];
            return Padding(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Text('${verse.text}  ۞${verse.number}', textAlign: TextAlign.justify,
                style: TextStyle(color: emerald, fontSize: fontSize, height: 1.9)));
          })),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            TextButton(onPressed: selected! > 1 ? () => setState(() => selected = selected! - 1) : null,
              child: const Text('السورة السابقة')),
            TextButton(onPressed: () async {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setInt('quran_surah', selected!);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تم حفظ موضع القراءة')));
              }
            }, child: const Text('حفظ القراءة')),
            TextButton(onPressed: selected! < 114 ? () => setState(() => selected = selected! + 1) : null,
              child: const Text('السورة التالية')),
          ]),
        ]);
      }));
}
