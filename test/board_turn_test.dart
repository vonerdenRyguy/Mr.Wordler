// spec-41: the Words view drawn turned: the mapping, the camera and the cells.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/board_turn.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/village/bridge_transform.dart';
import 'package:namer_app/village/words_camera.dart';

void main() {
  test('screen and board mappings undo each other', () {
    const n = 9;
    for (var t = 0; t < 4; t++) {
      for (var r = 0; r < n; r++) {
        for (var c = 0; c < n; c++) {
          final s = screenOfBoard(r, c, t, n);
          final b = boardOfScreen(s.row, s.col, t, n);
          expect((b.row, b.col), (r, c), reason: 'turn $t');
          expect(boardIndexAtScreen(s.row, s.col, t, n), r * n + c);
        }
      }
    }
  });

  test('turn 1 puts a row left-to-right on a column top-to-bottom', () {
    const n = 7;
    final a = screenOfBoard(2, 1, 1, n), b = screenOfBoard(2, 2, 1, n);
    expect(b.col, a.col);
    expect(b.row, a.row + 1);
    // a column top-to-bottom lies right-to-left
    final c = screenOfBoard(1, 3, 1, n), d = screenOfBoard(2, 3, 1, n);
    expect(d.row, c.row);
    expect(d.col, c.col - 1);
  });

  // Harbors 2 and 6 used to be drawn upside down to how their words read.
  test('in every turn words are drawn the way they are read', () {
    const n = 9;
    for (var t = 0; t < 4; t++) {
      for (final across in [true, false]) {
        final board = List<String?>.filled(n * n, null);
        for (var i = 0; i < 3; i++) {
          board[boardIndexAtScreen(across ? 4 : 2 + i, across ? 2 + i : 4, t, n)] = 'CAT'[i];
        }
        final runs = runsThrough(board, n, n, board.indexOf('A'), turn: t);
        expect(runs.map((r) => (r.word, r.across)), [('CAT', across)], reason: 'turn $t');
      }
    }
  });

  test('the camera centres a board cell and finds it again in every turn', () {
    const size = Size(400, 800);
    const n = 50;
    for (var t = 0; t < 4; t++) {
      final m = computeCenterTransform(
          viewportSize: size, boardIndex: 12 * n + 30, boardWidth: n, cellSize: 44, scale: 1, turn: t);
      final c = centerCellOfFlatView(m, size, 44, boardWidth: n, boardHeight: n, turn: t);
      expect((c.r, c.c), (12, 30), reason: 'turn $t');
    }
  });

  test('turn 0 camera is the old one', () {
    const size = Size(400, 800);
    final m = computeCenterTransform(viewportSize: size, boardIndex: 12 * 50 + 30, boardWidth: 50, cellSize: 44, scale: 1);
    final x = (30 + 0.5) * 44, y = (12 + 0.5) * 44;
    expect(m.getTranslation().x, 200 - x);
    expect(m.getTranslation().y, 400 - y);
  });
}
