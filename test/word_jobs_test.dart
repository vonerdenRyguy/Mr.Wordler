import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/villagers/word_jobs.dart';

void main() {
  final words = {for (final w in File('assets/words/words.txt').readAsLinesSync()) w.trim().toUpperCase()};

  test('every Mill join is a real word, and every wrong one is not', () {
    for (final p in [...kMillEasy, ...kMillHard]) {
      expect(p.right.length, greaterThanOrEqualTo(kJobPicks), reason: p.base);
      for (final r in p.right) {
        expect(words, contains(p.base + r), reason: '${p.base}+$r');
      }
      for (final w in p.wrong) {
        expect(words, isNot(contains(p.base + w)), reason: '${p.base}+$w');
      }
    }
  });

  test('every Dock word is a real word', () {
    for (final p in [...kDockEasy, ...kDockHard]) {
      expect(p.right.length, greaterThanOrEqualTo(kJobPicks), reason: p.base);
      for (final w in [p.base, ...p.right, ...p.wrong]) {
        expect(words, contains(w), reason: w);
      }
      expect(p.right.toSet().intersection(p.wrong.toSet()), isEmpty);
    }
  });

  List<String> parts(String pick) => pick.split(' ');

  test('every spec-44 job word is real, and every trap is what it says', () {
    void allReal(Iterable<JobPuzzle> ps) {
      for (final p in ps) {
        expect(p.right.length, greaterThanOrEqualTo(kJobPicks), reason: p.right.first);
        expect(p.wrong.length, greaterThanOrEqualTo(3), reason: p.right.first);
        expect(p.right.toSet().intersection(p.wrong.toSet()), isEmpty);
        if (p.base.isNotEmpty) expect(words, contains(p.base));
        for (final r in p.right) {
          for (final w in parts(r)) {
            expect(words, contains(w), reason: r);
          }
        }
      }
    }

    // Spelling: the right ones are words, the wrong ones never are.
    allReal([...kHutEasy, ...kHutHard]);
    for (final p in [...kHutEasy, ...kHutHard]) {
      for (final w in p.wrong) {
        expect(words, isNot(contains(w)), reason: w);
      }
    }
    // One and many: the wrong "many" is never a real word.
    allReal([...kHouseEasy, ...kHouseHard]);
    for (final p in [...kHouseEasy, ...kHouseHard]) {
      for (final w in p.wrong) {
        expect(words, contains(parts(w).first), reason: w);
        expect(words, isNot(contains(parts(w).last)), reason: w);
      }
    }
    // Backwards: the right ones make a word backwards, the wrong ones don't.
    allReal([...kCaveEasy, ...kCaveHard]);
    for (final p in [...kCaveEasy, ...kCaveHard]) {
      for (final w in p.right) {
        expect(words, contains(backwards(w)), reason: w);
      }
      for (final w in p.wrong) {
        expect(words, contains(w), reason: w);
        expect(words, isNot(contains(backwards(w))), reason: w);
      }
    }
    // The rest: every word, right or wrong, is real.
    for (final ps in [
      [...kBoatEasy, ...kBoatHard],
      [...kShellEasy, ...kShellHard],
      [...kBarnEasy, ...kBarnHard],
      [...kLodgeEasy, ...kLodgeHard],
      [...kTowerEasy, ...kTowerHard],
    ]) {
      allReal(ps);
      for (final p in ps) {
        for (final w in p.wrong) {
          for (final x in parts(w)) {
            expect(words, contains(x), reason: w);
          }
        }
      }
    }
  });

  test('each job belongs to a building word that does something', () {
    for (final k in WordJobKind.values) {
      expect(jobFor(k.building), k);
      expect(magicWordFor(k.building)?.hasAbility, isTrue, reason: k.building);
    }
    expect(jobFor('HUT'), WordJobKind.hut);
    expect(jobFor('FORT'), isNull);
    expect(jobShown(WordJobKind.shell, 'SEA SEE'), 'SEA / SEE');
    expect(jobWord(WordJobKind.cave, kCaveEasy.first, 'STOP'), 'STOP / POTS');
  });

  test('a day shows three that fit and three that do not, the same all day', () {
    final day = DateTime(2026, 12, 20, 9);
    for (final kind in WordJobKind.values) {
      for (final level in WordLevel.values) {
        final p = jobPuzzleFor(kind, day, level);
        final c = jobChoices(p, day);
        expect(c.toSet().length, 6);
        expect(c.where(p.right.contains).length, kJobPicks);
        expect(jobChoices(p, DateTime(2026, 12, 20, 22)), c);
      }
    }
    expect(jobPuzzleFor(WordJobKind.mill, day, WordLevel.sprout).base.length, lessThanOrEqualTo(4));
  });

  test('a job finishes once, after three right picks', () async {
    SharedPreferences.setMockInitialValues({});
    final c = WordJobsController();
    await c.ready;
    final now = DateTime(2026, 12, 20);
    final p = jobPuzzleFor(WordJobKind.dock, now, WordLevel.explorer);
    expect(c.finish(WordJobKind.dock, now), isFalse);
    for (final w in p.right.take(kJobPicks)) {
      c.pick(WordJobKind.dock, w, now);
    }
    expect(c.finish(WordJobKind.dock, now), isTrue);
    expect(c.finish(WordJobKind.dock, now), isFalse);
    expect(c.state!.doneToday(WordJobKind.dock, now), isTrue);
    expect(c.state!.doneToday(WordJobKind.mill, now), isFalse);
    // Tomorrow it starts again.
    final next = now.add(const Duration(days: 1));
    expect(c.state!.doneToday(WordJobKind.dock, next), isFalse);
    expect(c.state!.pickedToday(WordJobKind.dock, next), isEmpty);
    final round = WordJobsData.fromJson(c.state!.toJson());
    expect(round.doneToday(WordJobKind.dock, now), isTrue);
  });

  test('rounds: the same job again the same day, with a new puzzle each time', () async {
    SharedPreferences.setMockInitialValues({});
    final c = WordJobsController();
    await c.ready;
    final now = DateTime(2026, 12, 21, 9);
    final puzzles = <String>{};
    for (var r = 0; r < 3; r++) {
      expect(c.state!.roundsToday(WordJobKind.dock, now), r);
      final p = jobPuzzleFor(WordJobKind.dock, now, WordLevel.explorer, round: r);
      puzzles.add(p.base);
      for (final w in p.right.take(kJobPicks)) {
        c.pick(WordJobKind.dock, w, now, round: r);
      }
      expect(c.finish(WordJobKind.dock, now, round: r), isTrue);
      expect(c.finish(WordJobKind.dock, now, round: r), isFalse, reason: 'each round pays once');
      expect(c.state!.pickedToday(WordJobKind.dock, now), isEmpty, reason: 'the next round starts empty');
      expect(c.state!.pickedToday(WordJobKind.dock, now, round: r).length, kJobPicks,
          reason: 'the card still shows what it found');
    }
    expect(puzzles.length, 3);
    final back = WordJobsData.fromJson(c.state!.toJson());
    expect(back.roundsToday(WordJobKind.dock, now), 3);
    expect(back.roundsToday(WordJobKind.dock, now.add(const Duration(days: 1))), 0);
  });

  test('a save from before rounds counts as done once', () {
    final old = WordJobsData.fromJson({
      'doneOn': {'dock': '2026-12-21'},
      'day': '2026-12-21',
      'picked': {'dock': ['GOAT', 'BOAT', 'COAT']},
    });
    final now = DateTime(2026, 12, 21, 15);
    expect(old.roundsToday(WordJobKind.dock, now), 1);
    expect(old.pickedToday(WordJobKind.dock, now, round: 0).length, 3);
    expect(old.pickedToday(WordJobKind.dock, now), isEmpty);
  });

  test('no job repeats its puzzle within a day', () {
    for (final kind in WordJobKind.values) {
      for (final level in [WordLevel.sprout, WordLevel.wordsmith]) {
        for (var d = 0; d < 20; d++) {
          final now = DateTime(2026, 12, 1).add(Duration(days: d));
          final bases = {
            for (var r = 0; r < 3; r++)
              jobPuzzleFor(kind, now, level, round: r).base + jobPuzzleFor(kind, now, level, round: r).right.join(),
          };
          expect(bases.length, 3, reason: '$kind $level day $d');
        }
      }
    }
  });
}
