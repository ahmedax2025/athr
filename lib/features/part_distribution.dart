/// Assigns consecutive numbered parts (1..30) fairly in membership order.
/// Completed parts remain pinned to their completing member when new members
/// join or parts are rebalanced.
Map<String, String> distributeParts(
  List<String> members, {
  Map<String, String> existing = const {},
  Set<int> completed = const {},
}) {
  if (members.isEmpty ||
      members.length > 30 ||
      members.toSet().length != members.length) {
    throw ArgumentError.value(members, 'members');
  }

  final result = <String, String>{};
  for (final part in completed) {
    final owner = existing['$part'];
    if (part < 1 || part > 30 || owner == null || !members.contains(owner)) {
      throw StateError('جزء مكتمل بلا مشارك صالح: $part');
    }
    result['$part'] = owner;
  }

  final slots = List.generate(30, (index) => members[index * members.length ~/ 30]);
  for (var part = 1; part <= 30; part++) {
    result.putIfAbsent('$part', () => slots[part - 1]);
  }
  return result;
}
