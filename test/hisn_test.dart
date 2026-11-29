import 'package:flutter_test/flutter_test.dart';
import 'package:athr_la_yanqati/features/hisn.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('OpenDua corpus contains verified Arabic entries without empty text', () async {
    final corpus = await HisnCorpus.load();
    expect(corpus.entries.length, 230);
    expect(corpus.entries.every((entry) => entry.arabic.trim().isNotEmpty), isTrue);
    expect(corpus.entries.map((entry) => entry.id).toSet().length, 230);
  });
}
