import 'package:flutter_test/flutter_test.dart';
import 'package:athr_la_yanqati/features/quran.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Uthmani source has all 114 surahs and 6236 indexed ayat', () async {
    final corpus = await QuranCorpus.load();
    expect(corpus.surahs.length, 114);
    expect(corpus.verses.fold<int>(0, (sum, verses) => sum + verses.length), 6236);
    expect(corpus.verses.first.first.number, 1);
    expect(corpus.verses.last.last.number, 6);
  });
}
