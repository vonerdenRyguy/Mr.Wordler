import '../letterra/planet.dart' show harborTurn;
import '../online/land_sync.dart';
import '../village/block_homes.dart';

/// Where one family member's villagers may walk: only that person's own
/// letters (not their building blocks, like your own villagers), and the
/// square each starts on.
typedef FamilyWalk = ({Map<String, int> homes, Set<int> walk, List<LandVillager> villagers, int harbor, Map<String, int> doors});

/// One walking group per family member with villagers (Ryan, 2026-12-10).
/// Each group walks only its owner's letters, so nobody's villagers can
/// wander into another village. A villager's first square comes from their
/// owner and id, so it is the same every time.
Map<String, FamilyWalk> familyWalks(Iterable<FamilyLand> lands) => {
      for (final land in lands)
        if (land.villagers.isNotEmpty && land.letters.isNotEmpty) land.uid: _walkOf(land),
    };

FamilyWalk _walkOf(FamilyLand land) {
  final blocks = {for (final b in land.buildings) ...b.cells};
  var walk = {for (final c in land.letters.keys) if (!blocks.contains(c)) c};
  if (walk.isEmpty) walk = land.letters.keys.toSet();
  final turn = harborTurn(land.slot);
  final homes = blockHomesOn(land.letters.keys.toSet());
  walk = offHomes(walk, homes, turn);
  final cells = walk.toList()..sort();
  int start(String id) => '${land.uid}$id'.codeUnits.fold(0, (a, b) => (a * 31 + b) & 0x7fffffff) % cells.length;
  final starts = {for (final v in land.villagers) v.id: cells[start(v.id)]};
  return (
    homes: starts,
    walk: walk,
    villagers: land.villagers,
    harbor: land.slot,
    doors: {
      for (final e in residentsOf(land, homes).entries) e.key: e.value.door(turn),
    },
  );
}

/// Who lives in which of [land]'s homes.
Map<String, BlockHome> residentsOf(FamilyLand land, List<BlockHome> homes) =>
    whoLivesWhere(homes, [for (final v in land.villagers) (id: v.id, cell: land.letters.keys.first)]);
