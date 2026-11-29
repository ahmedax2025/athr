import 'package:flutter_test/flutter_test.dart';
import 'package:athr_la_yanqati/features/part_distribution.dart';

void main() {
  test('fifteen members receive adjacent pairs without duplicate parts', () {
    final members = List.generate(15, (i) => 'person$i');
    final parts = distributeParts(members);
    expect(parts.length, 30);
    for (var i = 0; i < 15; i++) {
      expect(parts['${i * 2 + 1}'], members[i]);
      expect(parts['${i * 2 + 2}'], members[i]);
    }
  });

  test('uneven division is ordered and completed parts remain with owner', () {
    final members = ['a', 'b', 'c', 'd'];
    final first = distributeParts(members.take(3).toList());
    final next = distributeParts(members, existing: first, completed: {1, 2});
    expect(next.length, 30);
    expect(next['1'], 'a');
    expect(next['2'], 'a');
    expect(next.values.where((v) => v == 'd').length, 7);
  });
}
