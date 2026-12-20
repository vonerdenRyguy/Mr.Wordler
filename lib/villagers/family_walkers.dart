import '../letterra/town_life.dart';
import '../online/land_sync.dart';
import '../village/block_homes.dart';

/// Who lives in which of [land]'s homes.
Map<String, BlockHome> residentsOf(FamilyLand land, List<BlockHome> homes) =>
    whoLivesWhere(homes, [for (final v in land.villagers) (id: v.id, cell: land.letters.keys.first)]);

/// The people of [land]'s town. They never leave it, so nobody's villagers can
/// wander into another village (Ryan, 2026-12-10).
List<TownFolk> folkOfLand(FamilyLand land) {
  if (land.letters.isEmpty || land.villagers.isEmpty) return const [];
  final homes = residentsOf(land, blockHomesOn(land.letters.keys.toSet(), buildings: [for (final b in land.buildings) ...b.cells]));
  return [for (final v in land.villagers) TownFolk(id: v.id, name: v.name, harbor: land.slot, home: homes[v.id])];
}
