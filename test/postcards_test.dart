import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/lore/postcards.dart';
import 'package:namer_app/village/village_save.dart';

VillageSaveData _s({Set<int>? reached, Set<String> found = const {}, Set<int> done = const {}}) => VillageSaveData(
      boardCells: List<String?>.filled(250000, null),
      rackCells: const [],
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      discoveredWords: const {},
      planetSlot: 0,
      bandsReached: reached,
      foundSpecials: found,
      regionsDone: done,
    );

void main() {
  test('no save, no postcard; milestones come one at a time, once', () {
    expect(postcardFor(null, {}), isNull);
    expect(postcardFor(_s(reached: {0, 1}), {}), isNull);
    final woods = _s(reached: {0, 1, 2});
    expect(postcardFor(woods, {})?.id, 'first-region');
    expect(postcardFor(woods, {'first-region'}), isNull);
    final lore = _s(reached: {0, 1, 2}, found: {'t3'});
    expect(postcardFor(lore, {'first-region'})?.id, 'first-lore');
  });
}
