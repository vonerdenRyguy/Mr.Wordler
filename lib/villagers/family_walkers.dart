import '../letterra/town_life.dart';
import '../online/land_sync.dart';
import '../village/block_homes.dart';
import 'villager_look.dart' show setVillagerLooks;
import 'families.dart' show parentsOf;

/// Who lives in which of [land]'s homes.
Map<String, BlockHome> residentsOf(FamilyLand land, List<BlockHome> homes) =>
    whoLivesWhere(homes, [for (final v in land.villagers) (id: v.id, cell: land.letters.keys.first)], partners: {
      // (Whoever has a child together lives together.)
      for (final v in land.villagers)
        if (parentsOf(v.id) case (final a, final b)) ...{a: b, b: a},
    });

/// The people of [land]'s town. They never leave it, so nobody's villagers can
/// wander into another village (Ryan, 2026-12-10).
List<TownFolk> folkOfLand(FamilyLand land) {
  if (land.letters.isEmpty || land.villagers.isEmpty) return const [];
  setVillagerLooks(land.looks, harbor: land.slot);
  final homes = residentsOf(land, blockHomesOn(land.letters.keys.toSet()));
  return [for (final v in land.villagers) TownFolk(id: v.id, name: v.name, harbor: land.slot, home: homes[v.id], look: land.looks[v.id])];
}
