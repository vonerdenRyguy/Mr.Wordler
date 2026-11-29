// spec-23: the smaller word list never takes a standing word away (save v9).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_save_migration.dart';

const _w = 500;

void main() {
  final list = parseWordList(File('assets/words/words.txt').readAsStringSync());
  Future<bool> newList(String w) async => list.contains(w.toLowerCase());

  VillageSaveData v8(Map<int, String> letters, {Set<String> ever = const {}, List<WordRun> kept = const []}) {
    final board = List<String?>.filled(_w * _w, null);
    letters.forEach((i, l) => board[i] = l);
    return VillageSaveData(
      boardCells: board,
      rackCells: List<String?>.filled(10, null),
      pool: const [],
      dealtLetters: letters.values.toList(),
      lastCashedOutScore: 0,
      reachedLandmarks: const {},
      discoveredWords: const {},
      saveVersion: 8,
      everWords: ever,
      keptRuns: kept,
      tidiedLoose: true,
      planetSlot: 0,
    );
  }

  Map<int, String> across(int at, String word) => {for (var i = 0; i < word.length; i++) at + i: word[i]};

  test('a word spelled before stays a word, even if the new list lacks it', () {
    expect(list.contains('mais'), isFalse, reason: 'this test needs a word that left the list');
    const row = 300 * _w + 250;
    final letters = {...across(row, 'MAIS'), ...across(row + 3 * _w, 'CAT'), ...across(row + 6 * _w, 'XQ')};
    final save = migrateVillageSave(v8(letters, ever: {'MAIS', 'CAT'}), rackSize: 10, planetSlot: null);
    expect(save.saveVersion, VillageSaveData.currentVersion);
    expect(save.keptRuns.map((r) => r.word), unorderedEquals(['MAIS', 'CAT']));
  });

  test('kept words are not added twice, and old kept words stay', () {
    const row = 300 * _w + 250;
    final old = WordRun('MAIS', [for (var i = 0; i < 4; i++) row + i], true);
    final save = migrateVillageSave(v8(across(row, 'MAIS'), ever: {'MAIS'}, kept: [old]), rackSize: 10, planetSlot: null);
    expect(save.keptRuns, [old]);
  });

  test("Ryan's and Paul's real villages: every letter still counts", () async {
    final villages =
        jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
    for (final entry in villages.entries) {
      final letters = {for (final e in (entry.value as Map<String, dynamic>).entries) int.parse(e.key): e.value as String};
      final board = v8(letters).boardCells;
      // Everything standing was a real word in the old list (spec-17 tidied
      // the rest), and each was spelled by its player.
      final standing = wholeRuns(board, _w, _w, (_) => true).map((r) => r.word).toSet();
      final save = migrateVillageSave(v8(letters, ever: standing), rackSize: 10, planetSlot: null);
      final now = await settle(save.boardCells, _w, _w, newList, kept: save.keptRuns);
      expect(now.looseCells, isEmpty, reason: '${entry.key}: ${now.badRuns.map((r) => r.word)}');
    }
  });
}
