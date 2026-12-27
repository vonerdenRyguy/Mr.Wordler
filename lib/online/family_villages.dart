import 'package:flutter/painting.dart' show Color;

import '../explore/fog.dart';
import '../letterra/planet_data.dart';
import '../players/players.dart';
import 'family_online_controller.dart';
import 'family_online_models.dart';

// spec-19: what the family's lands look like on your board and your planet.

/// A family member's letter standing on the planet.
class FamilyLetter {
  const FamilyLetter(this.letter, this.uid, this.name, this.color);

  final String letter;
  final String uid;
  final String name;
  final Color color;
}

/// You, as your own harbor's tag shows you: your name, or the one your
/// online family knows you by, never the default "Me" (Sprint 1).
Player myPlanetPlayer(Player me, FamilyOnlineState online) =>
    me.copyWith(name: harborName(me.name, familyName: online.me?.name));

/// Another player on this phone, as the planet shows them: the first
/// player who never picked a name is "Player 1", not "Me".
Player phonePlanetPlayer(Player p) => p.copyWith(name: harborName(p.name, fallback: 'Player 1'));

/// A family member as the planet and the cards show them.
Player familyPlayer(FamilyOnlineState state, String uid) {
  final m = state.family?.member(uid);
  // Someone who never named themselves would read "Me" on everyone's planet.
  return Player(id: uid, name: harborName(m?.name ?? '', fallback: 'Family'), colorIndex: m?.colorIndex ?? 1, look: m?.look);
}

/// Board cell -> the family letter on it. If two ever share a square, the one
/// of the lower harbor shows.
Map<int, FamilyLetter> familyLettersOf(FamilyOnlineState state) {
  final out = <int, FamilyLetter>{};
  final lands = state.familyLands..sort((a, b) => a.slot.compareTo(b.slot));
  for (final land in lands) {
    final who = familyPlayer(state, land.uid);
    for (final e in land.letters.entries) {
      out.putIfAbsent(e.key, () => FamilyLetter(e.value, land.uid, who.name, who.color));
    }
  }
  return out;
}

/// Everything the rest of the family has cleared; null when there's nothing.
FogMap? familyFogOf(FamilyOnlineState state) {
  FogMap? out;
  for (final land in state.familyLands) {
    final fog = land.fogMap;
    if (fog == null) continue;
    out = out?.union(fog) ?? fog;
  }
  return out;
}

/// One family member's village for the planet, just as they shared it.
PlanetVillage familyVillage(FamilyOnlineState state, FamilyLand land) {
  final who = familyPlayer(state, land.uid);
  final made = _villages[land];
  if (made != null && made.player.name == who.name && made.player.colorIndex == who.colorIndex) return made;
  return _villages[land] = PlanetVillage(
    player: who,
    slot: land.slot,
    letters: land.letters,
    runs: [for (final b in land.buildings) (word: b.word, cells: b.cells)],
    fog: land.fogMap,
    tile: land.tile,
  );
}

// Worked out once for each land as it arrives (the planet asks often).
final _villages = Expando<PlanetVillage>();

/// The roads as pairs of harbors, for the planet.
List<(int, int)> roadSlotsOf(FamilyOnlineState state) => [
      if (state.stage == OnlineStage.member)
        for (final road in state.roads)
          if (state.lands[road.a]?.slot case final a?)
            if (state.lands[road.b]?.slot case final b?) (a, b),
    ];

/// The rest of the family on the planet, in harbor order.
List<PlanetVillage> familyVillagesOf(FamilyOnlineState state) {
  final lands = state.familyLands..sort((a, b) => a.slot.compareTo(b.slot));
  return [for (final land in lands) familyVillage(state, land)];
}
