// Ready-made names for villagers (spec-16). Kids can type any name instead.

const kGirlNames = <String>[
  'Juno', 'Wren', 'Maple', 'Nell', 'Poppy', 'Clover', 'Dot', 'Hazel', 'Ivy', 'Lark', //
  'Olive', 'Rosie', 'Una', 'Willow', 'Daisy', 'Ember', 'Ginger', 'Juniper', 'Mabel', 'Nova',
  'Pearl', 'Tilly', 'Fern', 'Bonnie',
];
const kBoyNames = <String>[
  'Pip', 'Moss', 'Otto', 'Basil', 'Elm', 'Finn', 'Jasper', 'Milo', 'Quill', 'Tuck', //
  'Flint', 'Heron', 'Teddy', 'Biscuit', 'Bramble', 'Fig', 'Barley', 'Hugo', 'Rusty', 'Oscar',
  'Monty', 'Bruno', 'Sprout', 'Gus',
];

/// A girl's name, a boy's (false), or neither (null: your own invention).
bool? girlByName(String name) => kGirlNames.contains(name)
    ? true
    : kBoyNames.contains(name)
        ? false
        : null;

const kMaxVillagerNameLength = 12;

/// The ready name and 3 other picks for a villager id: the same every time
/// for the same id, and different between villagers. Names in [taken] are
/// skipped when there are enough others.
List<String> nameChoicesFor(String villagerId, {required bool girl, Set<String> taken = const {}}) {
  final all = girl ? kGirlNames : kBoyNames;
  var h = 0;
  for (final c in villagerId.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  final free = [for (final n in all) if (!taken.contains(n)) n];
  final pool = free.length >= 4 ? free : all;
  final start = h % pool.length;
  return [for (var i = 0; i < 4; i++) pool[(start + i) % pool.length]];
}

/// A typed name, cleaned up: trimmed, spaces squeezed, at most 12 letters.
/// Null if nothing is left (the caller keeps the old name).
String? cleanVillagerName(String typed) {
  var name = typed.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (name.length > kMaxVillagerNameLength) name = name.substring(0, kMaxVillagerNameLength).trimRight();
  return name.isEmpty ? null : name;
}
