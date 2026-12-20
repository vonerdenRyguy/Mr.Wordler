import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:namer_app/settings/word_level.dart';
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
}
