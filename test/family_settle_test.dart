// spec-19 commit 4: spelling through family letters, and nothing of yours ever
// breaking because of theirs.

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/explore/fog.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/village/village_words.dart';

const _w = 10, _h = 10;
int _c(int r, int c) => r * _w + c;

const _words = {'OPEN', 'PEA', 'CAT', 'CATS', 'AT', 'TO', 'ON', 'SO'};
Future<bool> _valid(String w) async => _words.contains(w);

List<String?> _board(Map<int, String> letters) {
  final cells = List<String?>.filled(_w * _h, null);
  letters.forEach((i, l) => cells[i] = l);
  return cells;
}

/// [word] across from row [r], column [c].
Map<int, String> _across(int r, int c, String word) => {for (var i = 0; i < word.length; i++) _c(r, c + i): word[i]};

/// [word] down from row [r], column [c].
Map<int, String> _down(int r, int c, String word) => {for (var i = 0; i < word.length; i++) _c(r + i, c): word[i]};

void main() {
  // Nana's PEA runs down column 4; its P is on row 2.
  final nana = _down(2, 4, 'PEA');

  test('a word through a family letter settles, and uses their square', () async {
    // O . E N across row 2, around Nana's P.
    final mine = _board({_c(2, 3): 'O', _c(2, 5): 'E', _c(2, 6): 'N'});
    final words = await settle(mine, _w, _h, _valid, fixed: nana);
    expect(words.settledRuns.map((r) => r.word), ['OPEN'], reason: "Nana's own PEA isn't yours");
    expect(words.looseCells, isEmpty);
    expect(words.badRuns, isEmpty);
    expect(words.borrowed.values.single, {_c(2, 4)});
  });

  test('a non-word touching a family letter leaves only your letters loose', () async {
    final mine = _board({_c(2, 5): 'Q', _c(2, 6): 'Q'});
    final words = await settle(mine, _w, _h, _valid, fixed: nana);
    expect(words.settledRuns, isEmpty);
    expect(words.looseCells, {_c(2, 5), _c(2, 6)}, reason: 'family letters never go loose');
    expect(words.badRuns.single.word, 'PQQ');
  });

  test('without the family letter the same squares are two separate pieces', () async {
    final mine = _board({_c(2, 3): 'O', _c(2, 5): 'E', _c(2, 6): 'N'});
    final words = await settle(mine, _w, _h, _valid);
    expect(words.looseCells, contains(_c(2, 3)));
  });

  test('only the one who placed the last letter gets the shared word', () async {
    final mine = _board({_c(2, 3): 'O', _c(2, 5): 'E', _c(2, 6): 'N'});
    // You just placed the N.
    var read = await readVillageWords(mine, _w, _h, _valid, family: nana, placed: {_c(2, 6)}, inFamily: true);
    expect(read.mine.single.word, 'OPEN');
    expect(read.held.single.borrowed, {_c(2, 4)});
    expect(read.held.single.mine, isTrue);
    // It stays yours next time.
    read = await readVillageWords(mine, _w, _h, _valid, family: nana, held: read.held, inFamily: true);
    expect(read.mine.single.word, 'OPEN');
    // Nana laid the last letter (nothing of yours is new): theirs, though your
    // letters are settled.
    final theirs = await readVillageWords(mine, _w, _h, _valid, family: nana, inFamily: true);
    expect(theirs.mine, isEmpty);
    expect(theirs.board.looseCells, isEmpty);
    expect(theirs.held.single.mine, isFalse);
    final again = await readVillageWords(mine, _w, _h, _valid, family: nana, held: theirs.held, inFamily: true);
    expect(again.mine, isEmpty);
  });

  test('your word keeps counting when they move the letter it used', () async {
    final mine = _board({_c(2, 3): 'O', _c(2, 5): 'E', _c(2, 6): 'N'});
    final first = await readVillageWords(mine, _w, _h, _valid, family: nana, placed: {_c(2, 6)}, inFamily: true);
    // Nana takes her whole word away.
    var read = await readVillageWords(mine, _w, _h, _valid, held: first.held, inFamily: true);
    expect(read.mine.single.word, 'OPEN');
    expect(read.board.looseCells, isEmpty);
    expect(read.board.strayCells, isEmpty);
    expect(ghostLetters(read.held, mine, const {}), {_c(2, 4): 'P'});
    // They put a different letter there.
    read = await readVillageWords(mine, _w, _h, _valid, family: {_c(2, 4): 'Z'}, held: read.held, inFamily: true);
    expect(read.mine.single.word, 'OPEN');
    expect(read.board.looseCells, isEmpty);
    // You pick up your own letter: now it is gone.
    final picked = _board({_c(2, 3): 'O', _c(2, 5): 'E'});
    read = await readVillageWords(picked, _w, _h, _valid, held: read.held, inFamily: true);
    expect(read.mine, isEmpty);
    expect(read.held, isEmpty);
  });

  test("two people's letters meeting as a non-word: nothing of yours goes loose", () async {
    final mine = _board(_across(5, 2, 'CAT'));
    final first = await readVillageWords(mine, _w, _h, _valid, placed: {_c(5, 4)}, inFamily: true);
    expect(first.mine.single.word, 'CAT');
    // A letter of theirs lands right above the A: "XA" down is no word.
    final read = await readVillageWords(mine, _w, _h, _valid, family: {_c(4, 3): 'X'}, held: first.held, inFamily: true);
    expect(read.mine.single.word, 'CAT');
    expect(read.board.looseCells, isEmpty);
    expect(read.board.badRuns, isEmpty);
    // The same crossing made by your own letter is your own mistake.
    final yours = _board({..._across(5, 2, 'CAT'), _c(4, 3): 'X'});
    final bad = await readVillageWords(yours, _w, _h, _valid, held: first.held, placed: {_c(4, 3)}, inFamily: true);
    expect(bad.board.looseCells, containsAll([_c(4, 3), _c(5, 3)]));
    expect(bad.mine, isEmpty);
  });

  test("their letter lengthening your word never takes your word away", () async {
    final mine = _board(_across(5, 2, 'CAT'));
    final first = await readVillageWords(mine, _w, _h, _valid, placed: {_c(5, 4)}, inFamily: true);
    for (final letter in ['S', 'Q']) {
      final read =
          await readVillageWords(mine, _w, _h, _valid, family: {_c(5, 5): letter}, held: first.held, inFamily: true);
      expect(read.mine.map((r) => r.word), ['CAT'], reason: 'with $letter after it');
      expect(read.board.looseCells, isEmpty);
    }
  });

  test('your own letter lengthening it is a new word, as before', () async {
    final mine = _board(_across(5, 2, 'CAT'));
    final first = await readVillageWords(mine, _w, _h, _valid, placed: {_c(5, 4)}, inFamily: true);
    final longer = _board(_across(5, 2, 'CATS'));
    final read = await readVillageWords(longer, _w, _h, _valid, held: first.held, placed: {_c(5, 5)}, inFamily: true);
    expect(read.mine.map((r) => r.word), ['CATS']);
  });

  test("the first time the family appears, their letter beside your word can't spoil it", () async {
    final mine = _board(_across(5, 2, 'CAT'));
    final read = await readVillageWords(mine, _w, _h, _valid, family: {_c(4, 3): 'X'}, inFamily: true);
    expect(read.mine.map((r) => r.word), ['CAT']);
    expect(read.board.looseCells, isEmpty);
    // A letter you have just laid gets no such benefit.
    final fresh = await readVillageWords(mine, _w, _h, _valid,
        family: {_c(4, 3): 'X'}, placed: {_c(5, 3)}, inFamily: true);
    expect(fresh.mine, isEmpty);
    expect(fresh.board.looseCells, contains(_c(5, 3)));
  });

  test('outside a family nothing is remembered', () async {
    final read = await readVillageWords(_board(_across(5, 2, 'CAT')), _w, _h, _valid, placed: {_c(5, 4)});
    expect(read.mine.single.word, 'CAT');
    expect(read.held, isEmpty);
  });

  test('held words round-trip', () {
    final h = HeldRun(WordRun('OPEN', [1, 2, 3, 4], true), borrowed: {2}, mine: false);
    final back = HeldRun.fromJson(h.toJson());
    expect(back.run, h.run);
    expect(back.borrowed, {2});
    expect(back.mine, isFalse);
  });

  test('cleared fog from two people is cleared for both', () {
    final a = FogMap.empty().clearCells([100]), b = FogMap.empty().clearCells([2000]);
    final both = a.union(b);
    expect(both.isCleared(100), isTrue);
    expect(both.isCleared(2000), isTrue);
    expect(a.isCleared(2000), isFalse);
    expect(both.clearedCount, 2);
  });
}
