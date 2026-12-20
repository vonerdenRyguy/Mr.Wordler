import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/local_meanings.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/villagers/garden_job.dart';
import 'package:namer_app/villagers/garden_words.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every plant grows real words with meanings, and its other pieces make none', () async {
    final words = File('assets/words/words.txt').readAsLinesSync().map((w) => w.trim().toUpperCase()).toSet();
    final meanings = {for (final k in (await loadLocalMeanings()).keys) k.toUpperCase()};
    for (final level in WordLevel.values) {
      final plants = kGardenPlants[level]!;
      expect(plants.length, greaterThanOrEqualTo(14));
      expect({for (final p in plants) p.word}.length, plants.length);
      for (final p in plants) {
        expect(p.grows.length, 3, reason: p.word);
        expect(p.pieces.toSet().length, 5, reason: p.word);
        // (Only an old root may be no word of its own.)
        if (p.root == null) expect(words, contains(p.word));
        for (final w in p.grows.values) {
          expect(words, contains(w), reason: p.word);
          expect(meanings, contains(w), reason: p.word);
          expect(w, isNot(p.word));
        }
        for (final d in p.duds) {
          expect(words, isNot(contains(p.joined(d))), reason: '${p.word} ${d.text}');
          if (level != WordLevel.sprout) expect(kPieceMeans, contains(d.before ? '${d.text}-' : '-${d.text}'));
        }
      }
    }
    for (final (_, example) in kPieceMeans.values) {
      expect(words, contains(example));
    }
    expect({for (final l in kGardenPlants.values) for (final p in l) p.word}.length,
        kGardenPlants.values.fold<int>(0, (n, l) => n + l.length), reason: 'a word is planted at one level only');
  });

  group('the job', () {
    final day = DateTime(2026, 12, 20, 9);
    setUp(() {
      PlayerKeys.prefix = '';
      SharedPreferences.setMockInitialValues({});
    });

    Future<GardenController> open() async {
      final c = GardenController();
      await c.ready;
      return c;
    }

    void bloom(GardenController c) => c.state!.job!.words.grows.values.forEach(c.grow);

    test('one a day, paid once, and the next day brings the next plant', () async {
      final c = await open();
      final first = c.begin(day, WordLevel.explorer, 'v1')!;
      expect(first.plant, 'PLAY');
      expect(c.begin(day, WordLevel.explorer, 'v2')!.who, 'v1');
      expect(c.finish(day), isFalse, reason: 'nothing grown yet');
      bloom(c);
      expect(c.finish(day), isTrue);
      expect(c.finish(day), isFalse);
      expect(c.state!.doneToday(day), isTrue);
      final next = day.add(const Duration(days: 1));
      expect(c.state!.doneToday(next), isFalse);
      expect(c.begin(next, WordLevel.explorer, 'v2')!.plant, 'HELP');
    });

    test('a job half done is still there after the app closes', () async {
      final c = await open();
      c.begin(day, WordLevel.wordsmith, 'v1');
      c.grow('HAPPILY');
      c.needHelp('HAPPINESS');
      await Future<void>.delayed(Duration.zero);
      final again = await open();
      expect(again.state!.job!.grown, ['HAPPILY']);
      expect(again.state!.job!.helped, {'HAPPINESS'});
      expect(again.begin(day, WordLevel.sprout, 'v3')!.plant, 'HAPPY');
    });

    test('a word that needed help comes back after 3 days, then after a week, then is done', () async {
      final c = await open();
      c.begin(day, WordLevel.explorer, 'v1');
      c.needHelp('REPLAY');
      bloom(c);
      c.finish(day);
      DateTime on(int n) => DateTime(2026, 12, 20 + n);
      expect(c.state!.dueReview(on(2)), isNull);
      final r = c.state!.dueReview(on(3))!;
      expect(r.word, 'REPLAY');
      c.answered(r, on(3), right: true);
      expect(c.state!.dueReview(on(9)), isNull);
      final again = c.state!.dueReview(on(10))!;
      c.answered(again, on(10), right: false);
      expect(c.state!.dueReview(on(13))!.step, 0);
      c.answered(c.state!.dueReview(on(13))!, on(13), right: true);
      c.answered(c.state!.dueReview(on(20))!, on(20), right: true);
      expect(c.state!.reviews, isEmpty);
    });

    test('with no hint used, the last word grown comes back once', () async {
      final c = await open();
      c.begin(day, WordLevel.explorer, 'v1');
      bloom(c);
      c.finish(day);
      final r = c.state!.dueReview(DateTime(2026, 12, 23))!;
      expect(r.word, 'PLAYFUL');
      c.answered(r, DateTime(2026, 12, 23), right: true);
      expect(c.state!.reviews, isEmpty);
    });

    test('damaged saves read as new', () async {
      SharedPreferences.setMockInitialValues({'gardenData': '{"job":{"day":"x","plant":"ZZZ","who":"v1"},"reviews":[3,{"p":"PLAY","w":"NO","d":"a"}]}'});
      final c = await open();
      expect(c.state!.job, isNull);
      expect(c.state!.reviews, isEmpty);
    });
  });
}
