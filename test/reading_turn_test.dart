// spec-41: reading in a turn. Turn 0 is today's code, byte for byte; the same
// village rotated by a quarter turn reads the same words in the next turn.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart' as nw;
import 'package:namer_app/letterra/planet.dart';

import 'reference/word_runs_fd86181.dart' as old;

bool _valid(String w) => w.codeUnits.fold<int>(0, (a, b) => a + b) % 3 != 1;
Future<bool> _validAsync(String w) async => _valid(w);

String _fmt(Iterable<dynamic> runs) =>
    runs.map((r) => '${r.word}|${r.across}|${r.positions.join(",")}').join(';');

List<String?> _random(math.Random rnd, int n, double fill) => [
      for (var i = 0; i < n * n; i++) rnd.nextDouble() < fill ? String.fromCharCode(65 + rnd.nextInt(6)) : null,
    ];

/// Rotates [cells] (n x n) a quarter turn so a row's left-to-right becomes a
/// column's bottom-to-top.
List<String?> _ccw(List<String?> cells, int n) {
  final out = List<String?>.filled(n * n, null);
  for (var i = 0; i < n; i++) {
    for (var j = 0; j < n; j++) {
      out[(n - 1 - j) * n + i] = cells[i * n + j];
    }
  }
  return out;
}

void main() {
  test('harbor turns: 0, 1 and 7 stay 0', () {
    expect([for (var s = 0; s < 8; s++) harborTurn(s)], [0, 0, 1, 2, 2, 2, 3, 0]);
  });

  test('turn 0 equals the old code on random boards', () async {
    final rnd = math.Random(41);
    for (var k = 0; k < 40; k++) {
      final n = 12;
      final cells = _random(rnd, n, 0.55);
      for (var i = 0; i < cells.length; i++) {
        expect(_fmt(nw.runsThrough(cells, n, n, i)), _fmt(old.runsThrough(cells, n, n, i)));
      }
      final a = await nw.settle(cells, n, n, _validAsync);
      final b = await old.settle(cells, n, n, _validAsync);
      expect(_fmt(a.settledRuns), _fmt(b.settledRuns));
      expect(_fmt(a.badRuns), _fmt(b.badRuns));
      expect(_fmt(a.validRuns), _fmt(b.validRuns));
      expect(a.looseCells, b.looseCells);
      expect(a.strayCells, b.strayCells);
    }
  });

  test('turn 0 equals the old code on the real Pixel villages', () async {
    final data = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map;
    for (final e in data.entries) {
      final cells = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
      (e.value as Map).forEach((k, v) => cells[int.parse(k as String)] = v as String);
      final isWord = (String w) async => w.length >= 2 && _valid(w);
      final a = await nw.settle(cells, kPlanetBoard, kPlanetBoard, isWord);
      final b = await old.settle(cells, kPlanetBoard, kPlanetBoard, isWord);
      expect(_fmt(a.settledRuns), _fmt(b.settledRuns), reason: e.key as String);
      expect(a.looseCells, b.looseCells);
      expect(a.badRuns.length, b.badRuns.length);
    }
  });

  test('a word reads right in every turn', () {
    // CAT across at row 1, cols 1-3, in a 5x5.
    var cells = List<String?>.filled(25, null);
    cells[6] = 'C';
    cells[7] = 'A';
    cells[8] = 'T';
    for (var turn = 0; turn < 4; turn++) {
      final runs = nw.runsThrough(cells, 5, 5, [for (var i = 0; i < 25; i++) if (cells[i] != null) i].first, turn: turn);
      expect(runs.single.word, 'CAT', reason: 'turn $turn');
      expect(runs.single.across, true, reason: 'still across at turn $turn');
      cells = _ccw(cells, 5);
    }
  });

  test('a rotated village reads the same words in its turn', () async {
    final rnd = math.Random(7);
    for (var k = 0; k < 25; k++) {
      const n = 11;
      var cells = _random(rnd, n, 0.5);
      final base = await nw.settle(cells, n, n, _validAsync);
      List<String> words(nw.BoardWords b) => [for (final r in b.settledRuns) '${r.word}${r.across}']..sort();
      for (var turn = 1; turn < 4; turn++) {
        cells = _ccw(cells, n);
        final got = await nw.settle(cells, n, n, _validAsync, turn: turn);
        expect(words(got), words(base), reason: 'turn $turn');
        expect(got.looseCells.length, base.looseCells.length);
        expect(got.badRuns.length, base.badRuns.length);
        expect(got.strayCells.length, base.strayCells.length);
      }
    }
  });
}
