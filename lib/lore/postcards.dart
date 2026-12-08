import '../village/village_save.dart';
import 'lore_data.dart';

/// The first postcard whose milestone is met and not yet read (spec-36), or
/// null. Postcards come one at a time, in story order.
Postcard? postcardFor(VillageSaveData? save, Set<String> seen) {
  if (save == null) return null;
  final reached = save.bandsReached ?? const <int>{};
  final furthest = reached.isEmpty ? 0 : reached.reduce((a, b) => a > b ? a : b);
  final met = <String, bool>{
    'first-region': furthest >= 2,
    'first-lore': save.foundSpecials.any((id) => loreTabletById(id) != null),
    'first-friend': save.villagers.villagers.isNotEmpty,
    'first-complete': save.regionsDone.isNotEmpty,
    'halfway': furthest >= 4,
  };
  for (final p in kPostcards) {
    if (met[p.id] == true && !seen.contains(p.id)) return p;
  }
  return null;
}
