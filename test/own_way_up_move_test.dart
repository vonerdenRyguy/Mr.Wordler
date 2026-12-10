// spec-41: a village joining a harbor with a turn is turned with it, so every
// word reads the same; harbors 0, 1 and 7 are exactly as before.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';

bool _valid(String w) => w.length >= 2 && w.codeUnits.fold<int>(0, (a, b) => a + b) % 3 != 1;

VillageSaveData _village(Map<int, String> letters, {int slot = 0, int version = 10}) {
  final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
  letters.forEach((i, l) => board[i] = l);
  return VillageSaveData(
    boardCells: board,
    rackCells: List<String?>.filled(10, 'A'),
    pool: const ['B'],
    dealtLetters: letters.values.toList(),
    lastCashedOutScore: 0,
    saveVersion: version,
    planetSlot: slot,
    everUsed: letters.keys.toSet(),
  );
}

Future<List<String>> _words(VillageSaveData v, int turn, {Set<String>? only}) async {
  final b = await settle(v.boardCells, kPlanetBoard, kPlanetBoard, (w) async => only?.contains(w) ?? _valid(w),
      kept: v.keptRuns, turn: turn);
  return [for (final r in b.settledRuns) '${r.word}${r.across ? 'A' : 'D'}']..sort();
}

Map<int, String> _fixture(String who) {
  final data = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map;
  return {for (final e in (data[who] as Map).entries) int.parse(e.key as String): e.value as String};
}

void main() {
  for (final who in ['ryan', 'paul']) {
    test('$who: every harbor keeps every word, and turns only where the harbor does', () async {
      final v = _village(_fixture(who));
      final before = await _words(v, 0);
      expect(before, isNotEmpty);
      for (var slot = 0; slot < 8; slot++) {
        final after = moveToHarbor(v, slot, landSlots: {slot});
        expect(after.planetSlot, slot);
        expect(after.boardCells.where((c) => c != null).length, v.boardCells.where((c) => c != null).length,
            reason: 'slot $slot: every letter');
        expect(await _words(after, harborTurn(slot)), before, reason: 'slot $slot reads the same words');
        expect(after.turn, harborTurn(slot));
        if (harborTurn(slot) == 0) {
          // No turn, no stamp: the save is written exactly as it always was.
          expect(after.saveVersion, 10, reason: 'slot $slot');
          expect(after.toJson().containsKey('turn'), isFalse, reason: 'slot $slot');
        } else {
          expect(after.saveVersion, 11, reason: 'slot $slot');
          expect(after.toJson()['turn'], harborTurn(slot));
        }
        // Moving again does nothing more.
        final again = moveToHarbor(after, slot, landSlots: {slot});
        expect(again.toJson(), after.toJson(), reason: 'slot $slot twice');
      }
    });
  }

  test('harbors 0, 1 and 7 move a village exactly as the old code did: one piece, never turned', () {
    final v = _village(_fixture('ryan'));
    for (final slot in [1, 7]) {
      final after = moveToHarbor(v, slot, landSlots: {slot});
      // The same letters, in the same shape (no rotation), by one offset.
      final a = [for (var i = 0; i < v.boardCells.length; i++) if (v.boardCells[i] != null) i];
      final b = [for (var i = 0; i < after.boardCells.length; i++) if (after.boardCells[i] != null) i];
      final dr = b.first ~/ kPlanetBoard - a.first ~/ kPlanetBoard, dc = b.first % kPlanetBoard - a.first % kPlanetBoard;
      for (var k = 0; k < a.length; k++) {
        expect(b[k], a[k] + dr * kPlanetBoard + dc, reason: 'slot $slot');
        expect(after.boardCells[b[k]], v.boardCells[a[k]]);
      }
    }
  });

  test('a v10 village already on a turned harbor is turned once on load; on 0, 1, 7 never', () async {
    final letters = _fixture('ryan');
    for (final slot in [0, 1, 7]) {
      final v = _village(letters, slot: slot);
      final m = migrateVillageSave(v, rackSize: 10, planetSlot: slot);
      expect(m.turn, 0);
      expect(m.saveVersion, 10);
      expect(m.toJson()['boardCells'], v.toJson()['boardCells'], reason: 'slot $slot untouched');
    }
    final v = _village(letters, slot: 3);
    final m = migrateVillageSave(v, rackSize: 10, planetSlot: 3);
    expect(m.turn, 2);
    expect(m.saveVersion, 11);
    expect(await _words(m, 2), await _words(v, 0));
    final twice = migrateVillageSave(m, rackSize: 10, planetSlot: 3);
    expect(twice.toJson(), m.toJson());
  });

  test('a made-up CAT-CAR village reads right in each harbor turn after the move', () async {
    final h = harborCell(0);
    final up = h - 20 * kPlanetBoard;
    // CAT across, CAR down from the C.
    final v = _village({up: 'C', up + 1: 'A', up + 2: 'T', up + kPlanetBoard: 'A', up + 2 * kPlanetBoard: 'R'});
    for (var slot = 0; slot < 8; slot++) {
      final after = moveToHarbor(v, slot, landSlots: {slot});
      final words = await _words(after, harborTurn(slot), only: {'CAT', 'CAR'});
      expect(words, ['CARD', 'CATA'], reason: 'slot $slot');
    }
  });
}
