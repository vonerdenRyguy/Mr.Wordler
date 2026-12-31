import 'package:flutter/painting.dart' show Color;

import '../explore/fog.dart';
import '../letterra/planet.dart' show harborCell;
import '../letterra/planet_data.dart';
import '../players/players.dart';
import '../village/village_save_migration.dart' show kStartClearRadius;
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
  return Player(id: uid, name: harborName(m?.name ?? '', fallback: kNoNameYet), colorIndex: m?.colorIndex ?? 1, look: m?.look);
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

/// The rest of the family on the planet, in harbor order: also whoever has
/// joined but never built, on an empty shore with their dock and name.
List<PlanetVillage> familyVillagesOf(FamilyOnlineState state) => [
      for (final land in state.familyLands) familyVillage(state, land),
      ..._newcomersOf(state),
    ]..sort((a, b) => a.slot.compareTo(b.slot));

/// Whether [uid] is in the family but has no letters on the planet yet.
bool notBuiltYet(FamilyOnlineState state, String uid) =>
    state.family?.member(uid) != null && (state.lands[uid]?.letters.isEmpty ?? true);

// Members whose phone hasn't sent a village (it only does once they have one).
// Someone who hasn't even opened the game since the yes has no harbor either:
// they stand at the one it will take.
List<PlanetVillage> _newcomersOf(FamilyOnlineState state) {
  final members = state.family?.members;
  final known = state.slots;
  if (members == null || known == null) return const [];
  final order = [for (final m in members) m.uid];
  final slots = {...known};
  final out = <PlanetVillage>[];
  for (final uid in order) {
    final slot = slots[uid] ?? slotToClaim(slots, uid: uid, joinOrder: order);
    if (slot == null) continue;
    slots[uid] = slot;
    if (uid == state.account?.uid || state.lands.containsKey(uid)) continue;
    out.add(PlanetVillage(
      player: familyPlayer(state, uid),
      slot: slot,
      // The clear patch every village starts with (only in this picture).
      fog: _startFog[slot] ??= FogMap.empty().clearAround([harborCell(slot)], radius: kStartClearRadius),
    ));
  }
  return out;
}

final _startFog = <int, FogMap>{};
