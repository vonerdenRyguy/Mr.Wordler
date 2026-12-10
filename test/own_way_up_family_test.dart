// spec-41: neighbours on harbors 2 (turn 1) and 4 (turn 2). Each reads their
// own words in their own turn; a word through the neighbour's letter reads the
// way of the one who spells it, and still makes the road.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/online/roads.dart';
import 'package:namer_app/village/village_words.dart';

const _bw = kPlanetBoard;
final _words = {'CAT', 'TAC', 'TEA', 'ATE'};
Future<bool> _isWord(String w) async => _words.contains(w);

void main() {
  // Where harbors 2 and 4's lands meet: a column of the board between them.
  final x = 140 * _bw + 330;

  test('the same square, three ways to read it', () async {
    final cells = List<String?>.filled(_bw * _bw, null);
    cells[x + _bw] = 'C'; // below
    cells[x - _bw] = 'T'; // above
    final family = {x: 'A'};
    // Harbor 2 (turn 1): across is a column read bottom to top: C-A-T.
    final two = await readVillageWords(cells, _bw, _bw, _isWord, family: family, turn: harborTurn(2), inFamily: true, placed: {x + _bw});
    expect(two.mine.map((r) => r.word), ['CAT']);
    // Harbor 4 (turn 2): down is a column read bottom to top too, across a row
    // right to left. A column word reads T-A-C bottom... top to bottom is "TAC"
    // in turn 0, so turn 2's "down" (bottom to top) gives CAT again.
    final four = await readVillageWords(cells, _bw, _bw, _isWord, family: family, turn: harborTurn(4), inFamily: true, placed: {x + _bw});
    expect(four.mine.map((r) => r.word), ['CAT']);
    // Harbor 0 (turn 0): the same letters read top to bottom: T-A-C.
    final zero = await readVillageWords(cells, _bw, _bw, _isWord, family: family, turn: 0, inFamily: true, placed: {x + _bw});
    expect(zero.mine.map((r) => r.word), ['TAC']);
  });

  test('the word through a neighbour makes the road, in either turn', () async {
    final cells = List<String?>.filled(_bw * _bw, null);
    cells[x + _bw] = 'C';
    cells[x - _bw] = 'T';
    for (final turn in [harborTurn(2), harborTurn(4)]) {
      final w = await readVillageWords(cells, _bw, _bw, _isWord, family: {x: 'A'}, turn: turn, inFamily: true, placed: {x + _bw});
      final roads = roadsMadeBy(w.mine, cells, {x: 'uid-nana'});
      expect(roads, {'uid-nana': 'CAT'}, reason: 'turn $turn');
      // Their letter is borrowed and held: if they take it away, your word stays.
      expect(w.held.single.borrowed, {x});
    }
  });

  test("a neighbour's own sideways word is never judged by you", () async {
    final cells = List<String?>.filled(_bw * _bw, null);
    cells[(x ~/ _bw) * _bw + 5] = 'Q'; // your lone letter far away
    final theirs = {x - 1: 'T', x: 'E', x + 1: 'A'}; // a row, TEA left to right
    final w = await readVillageWords(cells, _bw, _bw, _isWord, family: theirs, turn: harborTurn(2), inFamily: true);
    expect(w.mine, isEmpty);
    expect(w.board.badRuns, isEmpty);
  });
}
