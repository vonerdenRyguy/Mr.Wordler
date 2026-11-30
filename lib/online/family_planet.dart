import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import 'family_online_controller.dart';
import 'planet_state.dart';
import 'roads.dart';

// spec-19: one planet for the family. A member's village slides to their own
// harbor the first time they open the game; this is the only thing that does
// it, so two screens never write the village at once.

class FamilyPlanet {
  FamilyPlanet(this._ref);

  final Ref _ref;
  int _villagesOpen = 0;

  /// Bumped whenever the village screen is about to read its save: a move that
  /// started before then must not write over it.
  int _epoch = 0;
  Future<bool> _last = Future.value(false);

  void villageOpened() => _villagesOpen++;
  void villageClosed() => _villagesOpen--;

  /// Pays for any new roads from the saved village (while the village screen
  /// is closed: open, it does this itself), marking them as seen first. Returns
  /// the roads whose moment is still to be played; their coins are for the
  /// caller to add straight away.
  Future<List<Road>> claimRoads() async {
    final online = _ref.read(familyOnlineProvider);
    if (_villagesOpen > 0 || online.myRoads.isEmpty) return const [];
    final epoch = _epoch;
    final saves = VillageSaveController();
    final saved = await saves.load();
    if (saved == null || epoch != _epoch || _villagesOpen > 0) return const [];
    final fresh = [
      for (final road in online.myRoads)
        if (!saved.claimedRoads.contains(road.id)) road,
    ];
    if (fresh.isEmpty) return const [];
    await saves.save(saved.copyWith(claimedRoads: {...saved.claimedRoads, for (final road in fresh) road.id}));
    return fresh;
  }

  /// The same for the clouds (spec-19): true once, if they have opened for the
  /// family and this saved village hasn't had the moment yet.
  Future<bool> claimClouds() async {
    final online = _ref.read(familyOnlineProvider);
    if (_villagesOpen > 0 || !online.sharesPlanet || !(online.planet?.wallOpen ?? false)) return false;
    if (kCloudsTestOpen) return false;
    final epoch = _epoch;
    final saves = VillageSaveController();
    final saved = await saves.load();
    if (saved == null || saved.wallSeen || epoch != _epoch || _villagesOpen > 0) return false;
    await saves.save(saved.copyWith(wallSeen: true));
    return true;
  }

  /// The same for the Great Lantern: true once, when it shines and this
  /// player's pane glows but they haven't had the moment.
  Future<bool> claimLantern() async {
    final online = _ref.read(familyOnlineProvider);
    if (_villagesOpen > 0 || !online.lanternShinesForMe || kCloudsTestOpen) return false;
    final epoch = _epoch;
    final saves = VillageSaveController();
    final saved = await saves.load();
    if (saved == null || saved.lanternSeen || epoch != _epoch || _villagesOpen > 0) return false;
    await saves.save(saved.copyWith(lanternSeen: true));
    return true;
  }

  /// The village screen is reading its save now.
  void holdSave() => _epoch++;

  /// Puts this player's saved village on their family harbor, if it isn't
  /// there yet. True when the save changed. Does nothing outside an online
  /// family, when the server can't be reached, or (unless [fromVillage]) while
  /// the village screen is open. One move at a time.
  Future<bool> moveIn({bool fromVillage = false}) {
    final next = _last.catchError((Object _) => false).then((_) => _moveIn(fromVillage));
    _last = next;
    return next;
  }

  Future<bool> _moveIn(bool fromVillage) async {
    final epoch = _epoch;
    final player = _ref.read(currentPlayerIdProvider);
    final saves = VillageSaveController();
    final online = _ref.read(familyOnlineProvider.notifier);
    final slot = await online.ensureSlot();
    if (slot == null) return false;
    final planet = await online.fetchPlanet();
    if (planet == null) return false;
    bool stale() =>
        epoch != _epoch ||
        (!fromVillage && _villagesOpen > 0) ||
        _ref.read(currentPlayerIdProvider) != player;
    final raw = await saves.load();
    if (raw == null || stale()) return false;
    final migrated = migrateVillageSave(raw, rackSize: kVillageRackSize, planetSlot: raw.planetSlot ?? 0);
    final others = [
      for (final land in planet.lands.values)
        if (land.uid != planet.me) land,
    ];
    final moved = moveToHarbor(
      migrated,
      slot,
      landSlots: {...planet.slots.values, for (final land in others) land.slot},
      familyLetters: {for (final land in others) ...land.letters.keys},
    );
    if (identical(moved, raw)) return false;
    final slid = moved.planetSlot != migrated.planetSlot;
    // The village as it was, kept aside in case anything ever looks wrong.
    if (slid) await saves.backUp(raw);
    if (stale()) return false;
    await saves.save(moved);
    if (slid) await online.noteVillageMoved();
    return true;
  }
}

final familyPlanetProvider = Provider<FamilyPlanet>((ref) => FamilyPlanet(ref));


/// Whether the Cloud Cap still refuses tiles to this player: only in a shared
/// family, until its clouds open. [wallSeen] stands in until that has loaded.
bool cloudsClosedFor(FamilyOnlineState online, {required bool wallSeen}) {
  if (kCloudsTestOpen || !online.sharesPlanet) return false;
  final planet = online.planet;
  return planet == null ? !wallSeen : !planet.wallOpen;
}
