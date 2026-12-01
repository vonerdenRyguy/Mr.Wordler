import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import 'family_online_controller.dart';
import 'planet_state.dart';
import 'roads.dart';

// spec-19: one planet for the family. A member's village slides to their own
// harbor the first time they open the game, and the family's news is paid from
// the saved village while the village screen is closed. Everything here that
// writes the village takes turns, so it is never written twice at once.

class FamilyPlanet {
  FamilyPlanet(this._ref);

  final Ref _ref;
  int _villagesOpen = 0;

  /// Bumped whenever the village screen is about to read its save: a change
  /// that started before then must not write over it.
  int _epoch = 0;
  Future<void> _turn = Future.value();

  void villageOpened() => _villagesOpen++;
  void villageClosed() => _villagesOpen--;

  /// The village screen is reading its save now.
  void holdSave() => _epoch++;

  // Reading, changing and saving the village, one at a time.
  Future<T> _inTurn<T>(Future<T> Function() change) {
    final next = _turn.then((_) => change());
    _turn = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  /// Puts this player's saved village on their family harbor, if it isn't
  /// there yet. True when the save changed. Does nothing outside an online
  /// family, when the server can't be reached, or (unless [fromVillage]) while
  /// the village screen is open.
  Future<bool> moveIn({bool fromVillage = false}) async {
    final epoch = _epoch;
    final player = _ref.read(currentPlayerIdProvider);
    final saves = VillageSaveController();
    final online = _ref.read(familyOnlineProvider.notifier);
    // Asking the server comes first: it can take a while, and holds up nothing.
    final slot = await online.ensureSlot();
    if (slot == null) return false;
    final planet = await online.fetchPlanet();
    if (planet == null) return false;
    bool stale() =>
        epoch != _epoch ||
        (!fromVillage && _villagesOpen > 0) ||
        _ref.read(currentPlayerIdProvider) != player;
    return _inTurn(() async {
      if (stale()) return false;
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
    });
  }

  // Changes the saved village while the village screen is closed: [change]
  // returns the new save, or null to leave it. False when nothing was written.
  Future<bool> _claim(VillageSaveData? Function(VillageSaveData saved) change) {
    final saves = VillageSaveController();
    return _inTurn(() async {
      if (_villagesOpen > 0) return false;
      final epoch = _epoch;
      final saved = await saves.load();
      if (saved == null || epoch != _epoch || _villagesOpen > 0) return false;
      final next = change(saved);
      if (next == null) return false;
      await saves.save(next);
      return true;
    });
  }

  /// Marks any new roads in the saved village as seen (while the village screen
  /// is closed: open, it does this itself). Returns the roads whose moment is
  /// still to be played; their coins are for the caller to add straight away.
  Future<List<Road>> claimRoads() async {
    final roads = _ref.read(familyOnlineProvider).myRoads;
    if (roads.isEmpty) return const [];
    var fresh = <Road>[];
    final written = await _claim((saved) {
      fresh = [
        for (final road in roads)
          if (!saved.claimedRoads.contains(road.id)) road,
      ];
      return fresh.isEmpty
          ? null
          : saved.copyWith(claimedRoads: {...saved.claimedRoads, for (final road in fresh) road.id});
    });
    return written ? fresh : const [];
  }

  /// The same for the clouds: true once, if they have opened for the family and
  /// this saved village hasn't had the moment yet.
  Future<bool> claimClouds() async {
    final online = _ref.read(familyOnlineProvider);
    if (kCloudsTestOpen || !online.sharesPlanet || !(online.planet?.wallOpen ?? false)) return false;
    return _claim((saved) => saved.wallSeen ? null : saved.copyWith(wallSeen: true));
  }

  /// The same for the Great Lantern: true once, when it shines and this
  /// player's pane glows but they haven't had the moment.
  Future<bool> claimLantern() async {
    if (kCloudsTestOpen || !_ref.read(familyOnlineProvider).lanternShinesForMe) return false;
    return _claim((saved) => saved.lanternSeen ? null : saved.copyWith(lanternSeen: true));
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
