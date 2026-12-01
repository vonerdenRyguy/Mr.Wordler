// spec-24: what the plain Family page says, worked out from data alone.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/online/family_page_lines.dart';
import 'package:namer_app/online/land_sync.dart';
import 'package:namer_app/players/player_summary.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A square [distance] straight below the Lantern (toward harbor 0).
int _at(int distance, [int across = 0]) => (kLanternRow + distance) * kPlanetBoard + kLanternCol + across;

/// A village saved before spec-22 D (v6), with its fog 3 squares round the
/// letters.
VillageSaveData _v6(Map<int, String> letters) {
  final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
  letters.forEach((i, l) => board[i] = l);
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const [],
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: 0,
    saveVersion: 6,
    planetSlot: 0,
    cleared: FogMap.empty().clearAround(letters.keys.toList(), radius: 3).toBase64(),
  );
}

void main() {
  group('how far someone has climbed', () {
    test('nothing: no region', () {
      expect(regionOf(), isNull);
      expect(regionOf(fog: FogMap.empty()), isNull);
    });

    test('letters only', () {
      expect(regionOf(letters: [_at(215)]), Band.sunnyShore);
      expect(regionOf(letters: [_at(215), _at(Band.meadow.outerEdge)]), Band.meadow);
      expect(regionOf(letters: [_at(Band.ruinHills.outerEdge)]), Band.ruinHills);
      expect(regionOf(letters: [_at(5)]), Band.northPeak);
    });

    test('fog only: the cleared square nearest the Lantern counts', () {
      final fog = FogMap.empty().clearAround([_at(Band.meadow.outerEdge + 2)], radius: 3);
      expect(regionOf(fog: fog), Band.meadow);
      expect(regionOf(fog: FogMap.empty().clearAround([_at(210)])), Band.sunnyShore);
    });

    test('both: whichever is further up', () {
      final fog = FogMap.empty().clearCells([_at(Band.whisperWoods.outerEdge)]);
      expect(regionOf(fog: fog, letters: [_at(210)]), Band.whisperWoods);
      expect(regionOf(fog: fog, letters: [_at(Band.echoMountains.outerEdge)]), Band.echoMountains);
    });

    test('the Deep is not a region', () {
      expect(regionOf(letters: [_at(kShoreEdge + 5)]), isNull);
    });

    test('a shared land is read from its own fog and letters', () {
      final land = FamilyLand(
        uid: 'a',
        slot: 0,
        letters: {_at(212): 'C'},
        fog: FogMap.empty().clearCells([_at(Band.ribbonRiver.outerEdge)]).toBase64(),
      );
      expect(landRegion(land), Band.ribbonRiver);
      expect(landRegion(land), Band.ribbonRiver);
      expect(landRegion(const FamilyLand(uid: 'b', slot: 1)), isNull);
    });

    test("Ryan's and Paul's real villages (Pixel, 2026-11-28)", () {
      final real =
          jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
      final found = <Band?>[];
      for (final who in real.keys) {
        final letters = {
          for (final e in (real[who] as Map<String, dynamic>).entries) int.parse(e.key): e.value as String,
        };
        // Saved before the planet grew: read after the move out to its harbor.
        found.add(savedRegion(_v6(letters), rackSize: 10));
      }
      expect(found, [Band.meadow, Band.meadow]);
    });

    test('every region has a short name', () {
      expect([for (final b in Band.values.where((b) => b != Band.deep)) shortRegionName(b)],
          ['Peak', 'Cloud Cap', 'Mountains', 'Hills', 'River', 'Woods', 'Meadow', 'Shore']);
    });

    test('reaching a region includes everything past it', () {
      expect(hasReached(null, Band.ruinHills), isFalse);
      expect(hasReached(Band.ribbonRiver, Band.ruinHills), isFalse);
      expect(hasReached(Band.ruinHills, Band.ruinHills), isTrue);
      expect(hasReached(Band.cloudCap, Band.ruinHills), isTrue);
    });
  });

  test("a player on this phone: their region comes from their village", () async {
    final fog = FogMap.empty().clearCells([_at(Band.whisperWoods.outerEdge)]);
    SharedPreferences.setMockInitialValues({
      'infiniteEstateVillageSave': jsonEncode(VillageSaveData(
        boardCells: List<String?>.filled(kPlanetBoard * kPlanetBoard, null)..[_at(212)] = 'A',
        rackCells: List<String?>.filled(10, 'A'),
        pool: const [],
        dealtLetters: const [],
        lastCashedOutScore: 0,
        planetSlot: 0,
        cleared: fog.toBase64(),
      ).toJson()),
    });
    final first = await PlayerSummary.load(const Player(id: 'p1', name: 'Me', colorIndex: 0), DateTime.now());
    expect(first.region, Band.whisperWoods);
    final other = await PlayerSummary.load(const Player(id: 'p2', name: 'Leo', colorIndex: 1), DateTime.now());
    expect(other.region, isNull);
  });
}
