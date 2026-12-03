// spec-29 commit 2: the Big Balloon rules on the real word lists.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/fair/big_balloon.dart';
import 'package:namer_app/villagers/topic_words.dart';

void main() {
  final json = jsonDecode(File('assets/words/balloon_words.json').readAsStringSync()) as Map<String, dynamic>;
  final words = BalloonWords([for (final v in json.values) ...(v as List).cast<String>()]);
  final dictionary = parseWordList(File('assets/words/words.txt').readAsStringSync());
  bool isWord(String w) => dictionary.contains(w.toLowerCase()) || dictionary.contains(w);

  Balloon balloon({String last = 'CAT', String week = '2026-11-30', int goal = 8, List<BalloonLink>? more}) => Balloon(
        id: 'b1',
        number: 1,
        weekKey: week,
        theme: themeFor(week).id,
        goal: goal,
        links: [BalloonLink(word: last, by: kBalloonGame, day: week, bags: 0), ...?more],
      );

  String dayOf(int n) => DateTime.utc(2026, 12, 1).add(Duration(days: n)).toIso8601String().substring(0, 10);

  test('weeks run Monday to Sunday (UTC) and the themes go round in turn', () {
    expect(weekKeyOf(DateTime.utc(2026, 12, 2, 9)), '2026-11-30');
    expect(weekKeyOf(DateTime.utc(2026, 11, 30)), '2026-11-30');
    expect(weekKeyOf(DateTime.utc(2026, 12, 6, 23, 59)), '2026-11-30');
    expect(weekKeyOf(DateTime.utc(2026, 12, 7)), '2026-12-07');
    expect(themeFor('2026-11-30').id, 'animals');
    expect(themeFor('2026-12-07').id, 'food');
    expect(themeFor('2027-01-25').id, 'animals', reason: '8 weeks later');
    expect({for (var i = 0; i < 8; i++) themeFor(weekKeyOf(DateTime.utc(2026, 11, 30 + 7 * i))).id}.length, 8);
  });

  test('goal by family size, theme words weigh 2', () {
    expect(goalFor(1), 8);
    expect(goalFor(2), 8);
    expect(goalFor(4), 16);
    expect(goalFor(8), 32);
    final animals = topicById('animals');
    expect(bagsFor('GOAT', animals), 2);
    expect(bagsFor('TRAIN', animals), 1);
  });

  test('addLink refusals change nothing', () {
    final b = balloon(last: 'TRAIN');
    final before = jsonEncode(b.toJson());
    BalloonRefusal? why(String w, {String who = 'ana', String day = '2026-12-02'}) =>
        addLink(b, w, who, day, isWord: isWord).refusal;
    expect(why('NNN'), BalloonRefusal.notAWord);
    expect(why('NEWT'), isNull);
    expect(why('newt'), isNull, reason: 'case does not matter');
    expect(why('CAT'), BalloonRefusal.wrongStart);
    expect(why('NE'), BalloonRefusal.wrongLength);
    expect(why('NEWSPAPERS'), BalloonRefusal.wrongLength);
    expect(jsonEncode(b.toJson()), before);
  });

  test('one link a day per person, a word once, and a finished balloon takes no more', () {
    var b = balloon(last: 'TRAIN');
    final one = addLink(b, 'NEWT', 'ana', '2026-12-02', isWord: isWord);
    expect(one.ok, isTrue);
    b = one.balloon!;
    expect(b.links.length, 2);
    expect(b.startLetter, 'T');
    expect(addLink(b, 'TOAD', 'ana', '2026-12-02', isWord: isWord).refusal, BalloonRefusal.addedToday);
    expect(addLink(b, 'TOAD', 'ana', '2026-12-03', isWord: isWord).ok, isTrue);
    final leo = addLink(b, 'TOAD', 'leo', '2026-12-02', isWord: isWord);
    expect(leo.ok, isTrue);
    expect(addLink(leo.balloon!, 'DEER', 'ana', '2026-12-03', isWord: isWord).ok, isTrue);
    expect(addLink(leo.balloon!, 'TOAD', 'mia', '2026-12-03', isWord: isWord).refusal, BalloonRefusal.wrongStart);
    final back = addLink(leo.balloon!, 'DOT', 'mia', '2026-12-03', isWord: isWord).balloon!;
    expect(addLink(back, 'TEN', 'ana', '2026-12-05', isWord: isWord).ok, isTrue);
    expect(addLink(back, 'TOAD', 'leo', '2026-12-09', isWord: isWord).refusal, BalloonRefusal.usedThisBalloon);
    expect(addLink(balloon(last: 'RAT').copyWith(done: true), 'TAP', 'ana', '2026-12-02', isWord: isWord).refusal,
        BalloonRefusal.finished);
  });

  test('lift-off: the last sandbag finishes it, and everyone who added a link is paid', () {
    var b = balloon(last: 'CAT', goal: 3);
    b = addLink(b, 'TOAD', 'ana', '2026-12-02', isWord: isWord).balloon!; // theme animals: 2 bags
    expect(b.bags, 2);
    final r = addLink(b, 'DOGS', 'leo', '2026-12-02', isWord: isWord);
    expect(r.liftedOff, isTrue);
    expect(r.balloon!.done, isTrue);
    expect(liftOffPayees(r.balloon!), {'ana', 'leo'}, reason: 'not the game, not Mr. W');
    expect(liftOffPayees(b), isEmpty);
  });

  test('carry-over keeps every link; a new balloon after lift-off starts at zero', () {
    var b = balloon(last: 'CAT', goal: 8);
    b = addLink(b, 'TOAD', 'ana', '2026-12-02', isWord: isWord).balloon!;
    final next = rollWeek(b, '2026-12-07', people: 5);
    expect(next.links.length, b.links.length);
    expect(next.bags, b.bags);
    expect(next.carried, 1);
    expect(next.theme, 'food');
    expect(next.goal, 20);
    expect(rollWeek(b, b.weekKey, people: 5), same(b), reason: 'same week');
    final done = b.copyWith(done: true);
    expect(rollWeek(done, '2026-12-07', people: 5), same(done));

    final fresh = newBalloon(number: 2, weekKey: '2026-12-07', people: 3, rng: Random(1), words: words);
    expect(fresh.bags, 0);
    expect(fresh.links.length, 1);
    expect(fresh.done, isFalse);
    expect(fresh.goal, 12);
    expect(topicById('food').hasWord(fresh.lastWord), isTrue);
    expect('XJQVZ'.contains(fresh.startLetter), isFalse);
  });

  test('a balloon survives a restart', () {
    final b = addLink(balloon(last: 'CAT'), 'TOAD', 'ana', '2026-12-02', isWord: isWord).balloon!;
    final again = Balloon.tryParse(jsonEncode(b.toJson()))!;
    expect(again.links.map((l) => l.word), ['CAT', 'TOAD']);
    expect(again.links.last.bags, 2);
    expect(again.carried, 0);
    expect(Balloon.tryParse('nonsense'), isNull);
    expect(Balloon.tryParse(null), isNull);
  });

  test('1,000 deals: every start letter gives words, and a theme word is in the hand when one starts with it', () {
    final rng = Random(29);
    for (var k = 0; k < 1000; k++) {
      final letter = String.fromCharCode(65 + rng.nextInt(26));
      final week = weekKeyOf(DateTime.utc(2026, 11, 30 + 7 * rng.nextInt(8)));
      final b = balloon(last: 'AB$letter', week: week);
      final hand = dealFor(b, rng, words);
      expect(hand.letters.length, kBalloonHandSize);
      expect(hand.start, letter);
      expect(hand.playable.length, greaterThanOrEqualTo(letter == 'X' ? 1 : kBalloonMinWords),
          reason: 'start $letter, hand ${hand.letters.join()}');
      final theme = topicById(themeFor(week).id);
      final themeStarts = [
        for (final w in theme.words)
          if (w[0] == letter && words.isEveryday(w) && w.length - 1 <= kBalloonHandSize) w
      ];
      if (themeStarts.isNotEmpty) {
        expect(hand.playable.any(theme.hasWord), isTrue, reason: 'a $letter theme word of ${theme.id} fits');
      }
      for (final w in hand.playable) {
        expect(w[0], letter);
        expect(words.isEveryday(w), isTrue);
      }
    }
  });

  test('a deal never offers a word already on the chain', () {
    final rng = Random(5);
    final b = balloon(last: 'TOAD', more: [BalloonLink(word: 'DEER', by: 'ana', day: '2026-12-02', bags: 2)]);
    for (var k = 0; k < 100; k++) {
      expect(dealFor(b, rng, words).playable, isNot(contains('DEER')));
    }
  });

  test('Hint offers a word that can be made, a theme word first, and its letters come in order', () {
    final rng = Random(8);
    final b = balloon(last: 'CAT', week: '2026-11-30');
    for (var k = 0; k < 60; k++) {
      final hand = dealFor(b, rng, words);
      final w = hintWord(b, hand.letters, words)!;
      expect(hand.playable, contains(w));
      if (hand.playable.any(topicById('animals').hasWord)) expect(topicById('animals').hasWord(w), isTrue);
      expect(nextLetterOf(w, ''), w[0]);
      expect(nextLetterOf(w, w.substring(0, 2)), w[2]);
      expect(nextLetterOf(w, w), isNull);
      expect(nextLetterOf(w, 'ZZZ'), isNull);
    }
    expect(hintWord(b, ['Q'], words), isNull);
  });

  test('Mr. W adds an everyday word that fits and is not used', () {
    final rng = Random(3);
    var b = balloon(last: 'CAT', goal: 9999);
    for (var k = 0; k < 200; k++) {
      final w = mrWLink(b, rng, words)!;
      final r = addLink(b, w, 'mrw', 'day$k', isWord: isWord);
      expect(r.ok, isTrue, reason: '${b.lastWord} -> $w ${r.refusal}');
      b = r.balloon!;
    }
  });

  test('52 weeks of one person plus Mr. W, one link a week or one a day: it always lifts off', () {
    for (final perWeek in [1, 3, 7]) {
      final rng = Random(perWeek);
      var b = newBalloon(number: 1, weekKey: '2026-11-30', people: 1, rng: rng, words: words);
      var lifts = 0;
      var number = 1;
      for (var wk = 0; wk < 52; wk++) {
        final monday = DateTime.utc(2026, 11, 30 + 7 * wk);
        final key = weekKeyOf(monday);
        b = rollWeek(b, key, people: 1);
        for (var d = 0; d < perWeek && !b.done; d++) {
          final day = monday.add(Duration(days: d)).toIso8601String().substring(0, 10);
          final hand = dealFor(b, rng, words);
          final mine = hintWord(b, hand.letters, words)!;
          var r = addLink(b, mine, 'me', day, isWord: isWord);
          expect(r.ok, isTrue, reason: '${b.lastWord} -> $mine ${r.refusal}');
          b = r.balloon!;
          if (b.done) {
            lifts++;
            break;
          }
          final w = mrWLink(b, rng, words)!;
          r = addLink(b, w, kBalloonMrW, day, isWord: isWord);
          expect(r.ok, isTrue);
          b = r.balloon!;
          if (b.done) lifts++;
        }
        if (b.done) b = newBalloon(number: ++number, weekKey: key, people: 1, rng: rng, words: words);
      }
      expect(lifts, greaterThan(0), reason: '$perWeek a week never lifted off');
      if (perWeek == 1) expect(lifts, greaterThanOrEqualTo(4), reason: 'a slow week still gets there');
    }
    expect(dayOf(0), '2026-12-01');
  });
}
