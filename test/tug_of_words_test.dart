// spec-25 commit 1: Tug of Words, the rules.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_easy_words.dart';
import 'package:namer_app/dictionary/local_meanings.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/settings/word_level.dart';

List<TugSeat> _seats([WordLevel a = WordLevel.wordsmith, WordLevel b = WordLevel.wordsmith]) => [
      TugSeat(id: 'p1', name: 'Ana', level: a),
      TugSeat(id: 'p2', name: 'Sam', colorIndex: 1, level: b),
    ];

final _small = TugRules(
  TugWords(['AT', 'CAT', 'OX', 'SUN', 'TRAIN', 'PLANET', 'GARDEN', 'RAT', 'TAN', 'ART', 'AN', 'IN', 'IT', 'ANT']),
  everyday: const {'CAT', 'SUN', 'TRAIN'},
  meanings: const {'cat': 'A furry pet that purrs.', 'train': 'It runs on rails.', 'at': 'In a place.'},
);

TugGame _game({
  List<String> a = const ['T', 'R', 'A', 'I', 'N', 'E', 'S'],
  List<String> b = const ['C', 'A', 'T', 'O', 'X', 'S', 'U'],
  List<TugSeat>? seats,
  int marker = 0,
  int turn = 0,
  List<TugMove> moves = const [],
}) =>
    TugGame(id: 'g', seats: seats ?? _seats(), hands: [a, b], marker: marker, turn: turn, moves: moves);

void main() {
  final all = File('assets/words/words.txt').readAsLinesSync();
  final full = TugRules(
    TugWords(all),
    everyday: {
      for (final e in jsonDecode(File('assets/words/bridge_words.json').readAsStringSync()) as List)
        e['word'] as String,
      for (final list in kEasyWords.values)
        for (final e in list) e.word,
    },
    meanings: parseMeaningsJson(File('assets/words/meanings.json').readAsStringSync()),
  );

  test('the pull table, for every level and length', () {
    const table = {
      // lengths 2..7
      WordLevel.sprout: [1, 2, 3, 3, 3, 3],
      WordLevel.explorer: [1, 2, 3, 3, 3, 3],
      WordLevel.builder: [1, 1, 2, 3, 3, 3],
      WordLevel.wordsmith: [1, 1, 1, 2, 3, 3],
    };
    for (final e in table.entries) {
      expect([for (var n = 2; n <= 7; n++) stepsFor(e.key, n)], e.value, reason: e.key.name);
      expect(stepsFor(e.key, 1), 0);
      expect(stepsFor(e.key, normalLengthFor(e.key)), 2);
    }
  });

  test('a word pulls toward you, replaces its letters, and passes the turn', () {
    final g = _game();
    final next = _small.play(g, 'TRAIN', Random(1)).game!;
    expect(next.marker, 2);
    expect(next.markerFor(0), 2);
    expect(next.markerFor(1), -2);
    expect(next.turn, 1);
    expect(next.moves, [const TugMove(0, 'TRAIN', 2)]);
    expect(next.hands[0], hasLength(kTugHand));
    // The two letters not used stay where they were; the rest are new places.
    expect(next.hands[0].sublist(5), ['E', 'S']);
    expect(next.hands[1], g.hands[1], reason: "the partner's letters are never touched");
    // Seat 1 pulls the other way.
    final back = _small.play(next, 'CAT', Random(2)).game!;
    expect(back.marker, 1);
    expect(back.wordsOf(1), ['CAT']);
    // The old game is unchanged.
    expect(g.hands[0].join(), 'TRAINES');
    expect(g.moves, isEmpty);
  });

  test('the letters tapped are the ones replaced', () {
    final g = _game(a: ['A', 'T', 'A', 'N', 'O', 'O', 'O']);
    final next = _small.play(g, 'AN', Random(1), tiles: [2, 3]).game!;
    expect(next.hands[0][0], 'A');
    expect(next.hands[0][1], 'T');
    expect(next.hands[0].sublist(4), ['O', 'O', 'O']);
  });

  test('refusals change nothing', () {
    final g = _game(moves: const [TugMove(1, 'AT', 1)]);
    TugRefusal? why(String w) => _small.play(g, w, Random(1)).refused;
    expect(why('NIT'), TugRefusal.notAWord);
    expect(why('A'), TugRefusal.notAWord);
    expect(why('AT'), TugRefusal.alreadyPlayed, reason: 'played by either of you');
    expect(why('CAT'), TugRefusal.notInHand);
    expect(why('TT'), TugRefusal.notInHand);
    expect(_small.play(g, 'AT', Random(1)).game, isNull);
    expect(_small.play(_game(marker: 4), 'AN', Random(1)).refused, TugRefusal.done);
  });

  test('new letters moves no marker and passes the turn', () {
    final g = _game(marker: 1);
    final next = _small.newLetters(g, Random(3))!;
    expect(next.marker, 1);
    expect(next.turn, 1);
    expect(next.moves.single.newLetters, isTrue);
    expect(next.hands[0], hasLength(kTugHand));
    expect(next.hands[1], g.hands[1]);
  });

  test('four steps from the middle wins at once', () {
    final won = _small.play(_game(marker: 3), 'TRAIN', Random(1)).game!;
    expect(won.marker, 4, reason: 'never past the end');
    expect(won.done, isTrue);
    expect(won.winner, 0);
    final lost = _small.play(_game(marker: -3, turn: 1), 'CAT', Random(1)).game!;
    expect(lost.marker, -4);
    expect(lost.winner, 1);
    expect(_small.newLetters(lost, Random(1)), isNull);
  });

  test('after twelve turns the closer side wins, or it is dead even', () {
    final eleven = [for (var i = 0; i < 11; i++) TugMove(i % 2)];
    for (final (marker, winner) in [(2, 0), (-1, 1), (0, null)]) {
      final g = _game(marker: marker, turn: 1, moves: eleven);
      expect(g.done, isFalse);
      final end = _small.newLetters(g, Random(1))!;
      expect(end.done, isTrue);
      expect(end.winner, winner, reason: '$marker');
    }
  });

  test('a match you started is not waiting on you until your partner has played', () {
    expect(_game().turnIsWaiting(0), isFalse);
    expect(_game().turnIsWaiting(1), isFalse, reason: "it isn't their turn");
    expect(_game(turn: 1).turnIsWaiting(1), isTrue, reason: 'they pull first');
    expect(_game(turn: 0, moves: const [TugMove(0), TugMove(1)]).turnIsWaiting(0), isTrue);
  });

  test('a match survives saving', () {
    final g = _small.play(_game(seats: _seats(WordLevel.sprout, WordLevel.builder)), 'TRAIN', Random(4)).game!;
    final back = TugGame.fromJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(jsonEncode(back.toJson()), jsonEncode(g.toJson()));
    expect(back.seats[0].level, WordLevel.sprout);
    expect(back.seats[1].name, 'Sam');
    expect(back.moves, g.moves);
  });

  test('every hand dealt can make an unused word, usually a normal one', () {
    for (final level in WordLevel.values) {
      final random = Random(level.index);
      var normal = 0;
      for (var i = 0; i < 150; i++) {
        final hand = full.fill(List<String?>.filled(kTugHand, null), level, const {}, random);
        final can = full.playable(hand, const {});
        expect(can, isNotEmpty, reason: '${level.name} $hand');
        if (can.any((w) => w.length == normalLengthFor(level))) normal++;
      }
      expect(normal, greaterThan(140), reason: level.name);
    }
  });

  test('even with almost no words, a hand can always make one', () {
    final tiny = TugRules(TugWords(['ZZ', 'QI']));
    final hand = tiny.fill(List<String?>.filled(kTugHand, null), WordLevel.sprout, const {'QI'}, Random(1));
    expect(tiny.playable(hand, const {'QI'}), contains('ZZ'));
  });

  test('200 matches per level pair against Mr. W all end, and he never pulls 3', () {
    var pairs = 0;
    for (final a in WordLevel.values) {
      for (final b in WordLevel.values) {
        final random = Random(100 + pairs++);
        for (var match = 0; match < 200; match++) {
          var g = full.deal('m', _seats(a, b), random);
          for (var turn = 0; !g.done; turn++) {
            expect(turn, lessThan(kTugTurns));
            final can = full.playable(g.hands[g.turn], g.played);
            if (g.turn == 1) {
              g = full.mrWMove(g, random);
              expect(g.moves.last.steps, lessThan(3));
              final word = g.moves.last.word;
              if (word != null) expect(stepsFor(b, word.length), g.moves.last.steps);
            } else if (can.isEmpty) {
              g = full.newLetters(g, random)!;
            } else {
              g = full.play(g, can[random.nextInt(can.length)], random).game!;
            }
          }
          expect(g.marker.abs(), lessThanOrEqualTo(kTugGoal));
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('Mr. W pulls two steps less often than one, and less still for the young', () {
    for (final (level, low, high) in [(WordLevel.wordsmith, 0.33, 0.47), (WordLevel.sprout, 0.19, 0.36)]) {
      final random = Random(7);
      var two = 0, words = 0;
      for (var i = 0; i < 600; i++) {
        final g = full.deal('m', _seats(level, level), random, firstTurn: 1);
        final after = full.mrWMove(g, random);
        if (after.moves.single.word == null) continue;
        words++;
        if (after.moves.single.steps == 2) two++;
      }
      expect(two / words, inInclusiveRange(low, high), reason: level.name);
    }
  });

  test('Mr. W takes new letters rather than pull three', () {
    final rules = TugRules(TugWords(['GARDEN']));
    final g = _game(b: ['G', 'A', 'R', 'D', 'E', 'N', 'S'], turn: 1);
    expect(rules.mrWMove(g, Random(1)).moves.single.newLetters, isTrue);
  });

  test('a hint is never empty and only uses your own letters', () {
    final random = Random(11);
    for (var i = 0; i < 300; i++) {
      final level = WordLevel.values[i % 4];
      final g = full.deal('m', _seats(level, level), random);
      final h = full.hint(g);
      expect(h.word, isNotNull);
      final left = [...g.hands[0]];
      for (final letter in h.word!.split('')) {
        expect(left.remove(letter), isTrue, reason: '${h.word} from ${g.hands[0]}');
      }
      expect(g.hands[0][h.tile!], h.word![0]);
      if (h.meaning != null) {
        final word = h.word!.toLowerCase();
        expect(h.meaning!.toLowerCase(), isNot(matches(RegExp(word.length > 2 ? '\\b$word' : '\\b$word\\b'))));
      }
      expect(full.hint(g).word, h.word, reason: 'a second tap stays on the same word');
    }
  });

  test('a hint picks your normal length, else a shorter word', () {
    final five = _small.hint(_game());
    expect(five.word, 'TRAIN');
    expect(five.meaning, 'It runs on rails.');
    final short = _small.hint(_game(a: ['C', 'A', 'T', 'O', 'O', 'O', 'O']));
    expect(short.word!.length, lessThan(5));
    // Nothing left to make: the hint says so rather than nothing.
    expect(_small.hint(_game(a: ['Z', 'Z', 'Z', 'Z', 'Z', 'Z', 'Z'])).word, isNull);
  });

  test('looking through a hand is quick', () {
    final random = Random(2);
    final hands = [
      for (var i = 0; i < 200; i++) full.fill(List<String?>.filled(kTugHand, null), WordLevel.wordsmith, const {}, random)
    ];
    final watch = Stopwatch()..start();
    for (final h in hands) {
      full.words.from(h);
    }
    expect(watch.elapsedMicroseconds / hands.length, lessThan(5000), reason: 'well under 30 ms on a phone');
  });
}
