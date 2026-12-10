import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/word_runs.dart';
import 'package:namer_app/village/village_save.dart';
import 'package:namer_app/village/village_words.dart';

// Every word must join the rest of the village (2026-12-10).

const _words = {'MAIM', 'NAME', 'MAIN', 'CAT', 'AT', 'TO', 'FOX', 'MINE', 'OX'};
Future<bool> _isWord(String w) async => _words.contains(w);

List<String?> _board(List<String> rows) =>
    [for (final r in rows) for (final c in r.split('')) c == '.' ? null : c];

Future<BoardWords> _read(List<String> rows, {Map<int, String> fixed = const {}, List<WordRun> exempt = const []}) async {
  final cells = _board(rows);
  final w = rows.first.length;
  return joinedOnly(await settle(cells, w, rows.length, _isWord, fixed: fixed), cells, w,
      fixed: fixed, exempt: exempt);
}

// Brocc's village after Ryan's letters went home: MAIM stands apart.
const _brocc = [
  '.MAIM',
  '.....',
  'N....',
  'A....',
  'MAIN.',
  'E....',
];

void main() {
  test('a word apart from the village is unsure and named', () async {
    final r = await _read(_brocc);
    expect(r.settledRuns.map((x) => x.word).toSet(), {'NAME', 'MAIN'});
    expect(r.unjoinedRuns.map((x) => x.word), ['MAIM']);
    expect(r.looseCells, {1, 2, 3, 4});
    // Unsure, but a real word: its letters never go back to the bag.
    expect(r.strayCells, isEmpty);
  });

  test('joining it makes it count again', () async {
    final r = await _read([
      '.MAIM',
      '.I...',
      'NN...',
      'AE...',
      'MAIN.',
      'E....',
    ]);
    // MINE now links MAIM to the rest, but NN / AE are not words.
    expect(r.unjoinedRuns, isEmpty);
    final ok = await _read([
      '.MAIM',
      '.I...',
      '.N...',
      '.E...',
      '..CAT',
      '..A..',
      '..T..',
    ]);
    expect(ok.settledRuns.map((x) => x.word).toSet(), containsAll(['MAIM', 'MINE']));
    // CAT stands apart from MAIM / MINE (smaller group: 5 letters to 7).
    expect(ok.unjoinedRuns.map((x) => x.word).toSet(), {'CAT'});
  });

  test('one group alone is the whole village', () async {
    final r = await _read(['CAT', '...', 'FOX']);
    // Two groups the same size: one of them is the village, the other apart.
    expect(r.unjoinedRuns, hasLength(1));
    final single = await _read(['CAT']);
    expect(single.unjoinedRuns, isEmpty);
    expect(single.settledRuns.single.word, 'CAT');
  });

  test('the bigger group is the village', () async {
    final r = await _read(_brocc);
    expect(r.unjoinedRuns.single.word, 'MAIM');
    final flipped = await _read(['NAME.', '.....', '..TO.']);
    expect(flipped.unjoinedRuns.single.word, 'TO');
  });

  test('a word joined through a family letter is joined', () async {
    // A family O at (1,1) makes TO down and OX across: AT and X are one village.
    final r = await _read(['AT.', '..X'], fixed: {4: 'O'});
    expect(r.unjoinedRuns, isEmpty);
    expect(r.settledRuns.map((x) => x.word).toSet(), {'AT', 'TO', 'OX'});
  });

  test('an exempt word (a building from before the rule) counts wherever it stands', () async {
    final maim = WordRun('MAIM', [1, 2, 3, 4], true);
    final r = await _read(_brocc, exempt: [maim]);
    expect(r.unjoinedRuns, isEmpty);
    expect(r.settledRuns, contains(maim));
  });

  test('the village reading applies the rule', () async {
    final cells = _board(_brocc);
    final words = await readVillageWords(cells, 5, _brocc.length, _isWord);
    expect(words.board.unjoinedRuns.map((x) => x.word), ['MAIM']);
    expect(words.mine.map((x) => x.word), isNot(contains('MAIM')));
  });

  test('the save remembers the rule; old saves do not have it', () {
    const fresh = VillageSaveData(
      boardCells: [],
      rackCells: [],
      pool: [],
      dealtLetters: [],
      lastCashedOutScore: 0,
      joinRule: true,
    );
    expect(VillageSaveData.fromJson(fresh.toJson()).joinRule, isTrue);
    final old = fresh.toJson()..remove('joinRule');
    expect(VillageSaveData.fromJson(old).joinRule, isFalse);
  });
}
