import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/globe_painter.dart' show magicRunsOn;
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/village/structures.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';

// spec-22 E: each region has its own buildings; a building word builds only
// in its own region.
void main() {
  const w = kPlanetBoard;

  /// A row straight below the Lantern that sits in [band] (its middle).
  int rowIn(Band band) {
    for (var r = kLanternRow; r < kPlanetBoard; r++) {
      if (bandAt(r, kLanternCol) == band && bandAt(r + 1, kLanternCol) == band && bandAt(r - 1, kLanternCol) == band) {
        // Walk to the middle of the band.
        var end = r;
        while (bandAt(end + 1, kLanternCol) == band) {
          end++;
        }
        return (r + end) ~/ 2;
      }
    }
    throw StateError('no $band');
  }

  WordRun across(String word, int row, [int col = kLanternCol - 2]) =>
      WordRun(word, [for (var i = 0; i < word.length; i++) row * w + col + i], true);

  test('25 building words in six regions, each with a short one, all unique', () {
    expect(kMagicWords.length, 25);
    expect({for (final m in kMagicWords) m.word}.length, 25);
    for (final band in kBuildingBands) {
      final words = buildingsOf(band);
      expect(words.length, greaterThanOrEqualTo(4), reason: '$band');
      expect(words.any((m) => m.word.length <= 4), isTrue, reason: '$band needs a short word for Sprouts');
      for (final m in words) {
        expect(m.clue, isNotEmpty);
      }
    }
    expect(buildingsOf(Band.cloudCap), isEmpty);
    // The old eight are still here, three of them in new places.
    for (final word in ['WELL', 'FARM', 'BARN', 'HOUSE', 'GARDEN']) {
      expect(magicWordFor(word)!.band, Band.meadow);
    }
    expect(magicWordFor('MILL')!.band, Band.ribbonRiver);
    expect(magicWordFor('BRIDGE')!.band, Band.ribbonRiver);
    expect(magicWordFor('TOWER')!.band, Band.ruinHills);
  });

  test('every building word builds in its own region and nowhere else', () {
    for (final m in kMagicWords) {
      for (final band in kBuildingBands) {
        if (band == Band.ribbonRiver && m.word.length > 4) continue; // a long word across the river: below
        final run = across(m.word, rowIn(band));
        final built = computeStructures([run]);
        expect(built.length, band == m.band ? 1 : 0, reason: '${m.word} in $band');
      }
    }
  });

  test('a word down across the River counts as the River: most of its letters are on the water', () {
    // First River row below the Lantern.
    var top = kLanternRow;
    while (bandAt(top, kLanternCol) != Band.ribbonRiver) {
      top++;
    }
    for (final word in ['CANOE', 'BRIDGE']) {
      final down = WordRun(word, [for (var i = 0; i < word.length; i++) (top - 1 + i) * w + kLanternCol], false);
      expect(regionOfRun(down.positions), Band.ribbonRiver, reason: word);
      expect(computeStructures([down]).single.def.word, word);
    }
  });

  test('a tie goes to the region nearer the shore', () {
    var edge = kLanternRow;
    while (bandAt(edge, kLanternCol) != Band.meadow) {
      edge++;
    }
    // FARM: two letters in the Woods, two in the Meadow -> Meadow (nearer the shore).
    final farm = WordRun('FARM', [for (var i = 0; i < 4; i++) (edge - 2 + i) * w + kLanternCol], false);
    expect(regionOfRun(farm.positions), Band.meadow);
    expect(computeStructures([farm]).length, 1);
    // DEN: one in the Woods... two in the Meadow -> Meadow, so no Den.
    final den = WordRun('DEN', [for (var i = 0; i < 3; i++) (edge - 1 + i) * w + kLanternCol], false);
    expect(computeStructures([den]), isEmpty);
  });

  test('a kept building stands anywhere; the planet colours the same runs', () {
    final mill = across('MILL', rowIn(Band.meadow));
    expect(computeStructures([mill]), isEmpty);
    expect(computeStructures([mill], kept: [mill]).single.def.word, 'MILL');

    final letters = {for (var i = 0; i < 4; i++) mill.positions[i]: 'MILL'[i]};
    expect(magicRunsOn(letters), isEmpty);
    expect(magicRunsOn(letters, kept: [mill]).single.word, 'MILL');
    final cabin = across('CABIN', rowIn(Band.whisperWoods));
    expect(magicRunsOn({for (var i = 0; i < 5; i++) cabin.positions[i]: 'CABIN'[i]}).single.word, 'CABIN');
  });

  VillageSaveData v7(Map<int, String> letters) {
    final board = List<String?>.filled(w * w, null);
    letters.forEach((i, l) => board[i] = l);
    return VillageSaveData(
      boardCells: board,
      rackCells: List<String?>.filled(10, 'A'),
      pool: const [],
      dealtLetters: const [],
      lastCashedOutScore: 0,
      saveVersion: 7,
      planetSlot: 0,
      cleared: FogMap.empty().clearAround(letters.keys.toList(), radius: 3).toBase64(),
      tidiedLoose: true,
    );
  }

  test('v7 -> v8: every building standing stays, wherever it is; loading twice changes nothing', () {
    final mill = across('MILL', rowIn(Band.meadow));
    final save = v7({for (var i = 0; i < 4; i++) mill.positions[i]: 'MILL'[i]});
    final m = migrateVillageSave(save, rackSize: 10, planetSlot: 0);
    expect(m.saveVersion, 8);
    expect(m.keptBuildings, [mill]);
    expect(computeStructures([mill], kept: m.keptBuildings).single.def.word, 'MILL');
    final again = VillageSaveData.fromJson(jsonDecode(jsonEncode(m.toJson())) as Map<String, dynamic>);
    expect(again.keptBuildings, [mill]);
    expect(migrateVillageSave(again, rackSize: 10, planetSlot: 0).toJson().toString(), m.toJson().toString());
    // A kept building that moves with the village moves with it.
    final shifted = shiftVillage(m, -3, 2);
    expect(shifted.keptBuildings.single.positions, [for (final p in mill.positions) p - 3 * w + 2]);
  });

  test("Ryan's and Paul's real villages keep every building they had", () {
    final real =
        jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
    for (final who in real.keys) {
      // The fixture is from before spec-22 D: 93 rows nearer the Lantern.
      final letters = {
        for (final e in (real[who] as Map<String, dynamic>).entries) int.parse(e.key) + 93 * w: e.value as String,
      };
      final m = migrateVillageSave(v7(letters), rackSize: 10, planetSlot: 0);
      final runs = buildingWordRuns(m.boardCells, w, w);
      final before = [for (final r in runs) magicWordFor(r.word)!.word]..sort();
      final after = [for (final s in computeStructures(runs, kept: m.keptBuildings)) s.def.word]..sort();
      expect(after, before, reason: who);
      if (who == 'ryan') expect(before, contains('BARN'));
    }
  });
}
