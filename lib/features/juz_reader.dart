import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../main.dart' show emerald, green, gold, cream;
import 'quran.dart';
import 'khatma_service.dart';

class JuzReader extends StatefulWidget {
  const JuzReader({super.key, required this.code, required this.part});
  final String code;
  final int part;
  @override
  State<JuzReader> createState() => _JuzReaderState();
}
class _JuzReaderState extends State<JuzReader> {
  int page = 0;
  static const versesPerPage = 10;
  late final Future<List<(int, Verse)>> verses = _load();
  String get key => 'khatma_${widget.code}_${widget.part}_position';
  Future<List<(int, Verse)>> _load() async {
    final corpus = await QuranCorpus.load();
    final raw = jsonDecode(await rootBundle.loadString('assets/quran/juz_boundaries.json')) as List;
    final boundaries = raw.map((item) => ((item as List)[0] as int, item[1] as int)).toList();
    if (boundaries.length != 31 || widget.part < 1 || widget.part > 30) {
      throw const FormatException('Juz boundaries invalid');
    }
    final start = boundaries[widget.part - 1];
    final end = boundaries[widget.part];
    final result = <(int, Verse)>[];
    for (var surah = start.$1; surah <= (end.$1 == 115 ? 114 : end.$1); surah++) {
      for (final verse in corpus.verses[surah - 1]) {
        if (surah == start.$1 && verse.number < start.$2) continue;
        if (surah == end.$1 && verse.number >= end.$2) break;
        result.add((surah, verse));
      }
    }
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => page = (prefs.getInt(key) ?? 0)
        .clamp(0, (result.length - 1) ~/ versesPerPage));
    }
    return result;
  }
  Future<void> _move(int next) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(key, next);
    if (mounted) setState(() => page = next);
  }
  Future<void> _finish(BuildContext context) async {
    final yes = await showDialog<bool>(context: context, builder: (context) => AlertDialog(
      title: Text('إتمام الجزء ${widget.part}'),
      content: const Text('تأكد أنك قرأت الجزء كاملًا. اللهم اغفر له وارحمه.'),
      actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('العودة')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('أتممت'))]));
    if (yes != true) return;
    try {
      await KhatmaService.instance!.complete(widget.code, widget.part);
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: cream,
    appBar: AppBar(backgroundColor: emerald, title: Text('الجزء ${widget.part}')),
    body: FutureBuilder<List<(int, Verse)>>(future: verses,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('تعذر تحميل الجزء: ${snapshot.error}'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final data = snapshot.data!;
        final totalPages = (data.length + versesPerPage - 1) ~/ versesPerPage;
        final current = data.skip(page * versesPerPage).take(versesPerPage).toList();
        return Column(children: [
          Container(width: double.infinity, color: green,
            padding: const EdgeInsets.all(12), child: Text('الجزء ${widget.part} · صفحة قراءة ${page + 1} من $totalPages',
              textAlign: TextAlign.center, style: const TextStyle(color: gold))),
          Expanded(child: ListView(padding: const EdgeInsets.all(20), children: [
            for (final (_, verse) in current) Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Text('${verse.text}  ۞${verse.number}', textAlign: TextAlign.justify,
                style: const TextStyle(color: emerald, fontSize: 26, height: 1.9))),
          ])),
          Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
            TextButton(onPressed: page > 0 ? () => _move(page - 1) : null,
              child: const Text('السابق')),
            page + 1 == totalPages
              ? FilledButton(onPressed: () => _finish(context), child: const Text('أتممت الجزء'))
              : FilledButton(onPressed: () => _move(page + 1), child: const Text('التالي')),
          ]),
        ]);
      }));
}
