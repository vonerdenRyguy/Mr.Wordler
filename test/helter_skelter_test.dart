// spec-28 commit 2: the Helter Skelter rules on the real word list.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/fair/helter_skelter.dart';
import 'package:namer_app/settings/word_level.dart';

void main() {
  final json = jsonDecode(File('assets/words/skelter_words.json').readAsStringSync()) as Map<String, dynamic>;
  final all = parseWordList(File('assets/words/words.txt').readAsStringSync());

  SkelterGraph graphOf(int n) {
    final e = json['$n'] as Map<String, dynamic>;
    return SkelterGraph(
      letters: n,
      everyday: (e['everyday'] as List).cast<String>(),
      all: all.where((w) => w.length == n),
    );
  }

  List<String> endsOf(int n) => ((json['$n'] as Map)['ends'] as List).cast<String>();

  final g3 = graphOf(3);
  final g4 = graphOf(4);
  final t0 = DateTime.utc(2026, 12, 2, 9);

  test('slide sizes by the level mix', () {
    expect(slideSizeFor([WordLevel.wordsmith, WordLevel.sprout]).letters, 3);
    expect(slideSizeFor([WordLevel.wordsmith, WordLevel.sprout]).par, 3);
    expect(slideSizeFor([WordLevel.explorer, WordLevel.wordsmith]).par, 4);
    expect(slideSizeFor([WordLevel.explorer, WordLevel.wordsmith]).letters, 4);
    final big = slideSizeFor([WordLevel.wordsmith, WordLevel.wordsmith]);
    expect((big.letters, big.par), (4, 5));
    expect(slideSizeFor(const []).letters, 3);
  });

  test('the graph: neighbours and steps (CAT to DOG is 3)', () {
    expect(g3.neighbours('CAT'), containsAll(['BAT', 'COT', 'CAB']));
    expect(g3.neighbours('CAT'), isNot(contains('CAT')));
    expect(g3.stepsTo('CAT', 'DOG'), 3);
    expect(g3.everydayStepsTo('BAT', 'BAG'), 1);
    expect(g3.everydayStepsTo('CAT', 'DOG') ?? 3, greaterThanOrEqualTo(3), reason: 'everyday words alone are never faster');
    expect(g3.stepsTo('DOG', 'DOG'), 0);
    expect(g3.stepsTo('COT', 'DOG'), 2);
    expect(g3.stepsTo('QQQ', 'DOG'), isNull);
  });

  Slide slide({List<(String, String)> steps = const []}) {
    var s = const Slide(id: 's1', top: 'CAT', bottom: 'DOG', par: 3);
    var t = t0;
    for (final (word, who) in steps) {
      s = addStep(s, word, who, t, g3).slide!;
      t = t.add(const Duration(minutes: 1));
    }
    return s;
  }

  test('addStep refusals change nothing', () {
    final s = slide(steps: [('COT', 'ana')]);
    final before = jsonEncode(s.toJson());
    SkelterRefusal? why(String w, String who) => addStep(s, w, who, t0.add(const Duration(hours: 1)), g3).refusal;
    expect(why('XYZ', 'leo'), SkelterRefusal.notAWord);
    expect(why('COTS', 'leo'), SkelterRefusal.notAWord, reason: 'wrong length');
    expect(why('DOT', 'leo'), isNull, reason: 'one letter from COT');
    expect(why('DOG', 'leo'), SkelterRefusal.notOneLetter, reason: 'two letters from COT');
    expect(why('CAT', 'leo'), SkelterRefusal.alreadyOnSlide, reason: 'the top word');
    expect(why('COT', 'leo'), SkelterRefusal.alreadyOnSlide);
    expect(why('DOT', 'ana'), SkelterRefusal.twoInARow);
    expect(why('dot', 'leo'), isNull, reason: 'case does not matter');
    expect(jsonEncode(s.toJson()), before);
    expect(s.steps.length, 1);
  });

  test('two in a row are refused until 12 hours have passed', () {
    final s = slide(steps: [('COT', 'ana')]);
    final at = DateTime.fromMillisecondsSinceEpoch(s.steps.last.at, isUtc: true);
    expect(addStep(s, 'DOT', 'ana', at.add(const Duration(hours: 11, minutes: 59)), g3).refusal, SkelterRefusal.twoInARow);
    expect(addStep(s, 'DOT', 'ana', at.add(const Duration(hours: 12)), g3).ok, isTrue);
    expect(s.canStep('leo', at), isTrue);
    expect(slide().canStep('ana', t0), isTrue, reason: 'nobody has stepped yet');
  });

  test('finishing: the bottom word ends the slide, then no more steps', () {
    final s = slide(steps: [('COT', 'ana'), ('DOT', 'leo'), ('DOG', 'ana')]);
    expect(s.done, isTrue);
    expect(s.players, {'ana', 'leo'});
    expect(addStep(s, 'DIG', 'leo', t0.add(const Duration(days: 1)), g3).refusal, SkelterRefusal.finished);
    expect(s.canStep('leo', t0), isFalse);
  });

  test('stars at par, par+2, par+3', () {
    Slide of(int n) => Slide(id: 'x', top: 'CAT', bottom: 'DOG', par: 3, steps: [
          for (var i = 0; i < n; i++) SlideStep(word: i == n - 1 ? 'DOG' : 'W$i', by: 'a', at: 0)
        ]);
    expect(starsFor(of(2)), 3);
    expect(starsFor(of(3)), 3);
    expect(starsFor(of(4)), 2);
    expect(starsFor(of(5)), 2);
    expect(starsFor(of(6)), 1);
    expect(starsFor(of(12)), 1);
  });

  test('feel and a slide that survives a restart', () {
    expect(feelOf(2, 1), SkelterFeel.closer);
    expect(feelOf(2, 2), SkelterFeel.same);
    expect(feelOf(2, 3), SkelterFeel.farther);
    final s = slide(steps: [('COT', 'ana'), ('DOT', 'leo')]);
    final again = Slide.tryParse(jsonEncode(s.toJson()))!;
    expect(again.words, ['CAT', 'COT', 'DOT']);
    expect(again.steps.last.by, 'leo');
    expect(again.par, 3);
    expect(Slide.tryParse('nonsense'), isNull);
    expect(Slide.tryParse(null), isNull);
  });

  test('recent pairs are kept to 100, newest last', () {
    var r = <String>[];
    for (var i = 0; i < 130; i++) {
      r = rememberPair(r, 'A$i-B$i');
    }
    expect(r.length, 100);
    expect(r.last, 'A129-B129');
    expect(rememberPair(r, 'A129-B129').length, 100);
  });

  group('300 random slides per size, Mr. W on every seat', () {
    for (final (n, par) in [(3, 3), (4, 4), (4, 5)]) {
      test('$n letters, par $par: all finish, Hint is always closer, par is reachable with everyday words', () {
        final g = n == 3 ? g3 : g4;
        final rng = Random(28 + n * 10 + par);
        var recent = <String>{};
        for (var k = 0; k < 300; k++) {
          var s = newSlide(g, par, endsOf(n), recent, rng, id: 's$k')!;
          recent = {...recent, pairKey(s)};
          expect(lettersApart(s.top, s.bottom), n, reason: 'every letter differs');
          expect(g.everydayStepsTo(s.top, s.bottom), par);
          expect(g.stepsTo(s.top, s.bottom), par);
          var t = t0;
          var guard = 0;
          while (!s.done) {
            expect(guard++, lessThan(60), reason: '${s.top}-${s.bottom} never finishes');
            final before = g.stepsTo(s.lastWord, s.bottom)!;
            final h = hint(s, g)!;
            expect(g.stepsTo(h.word, s.bottom)!, greaterThanOrEqualTo(0));
            expect(changedIndex(s.lastWord, h.word), h.index);
            expect(s.used.contains(h.word), isFalse);
            expect(before, greaterThan(0));
            final w = mrWStep(s, g, rng)!;
            final r = addStep(s, w, 'mrw$guard', t, g);
            expect(r.ok, isTrue, reason: '${s.lastWord} -> $w ${r.refusal}');
            s = r.slide!;
            t = t.add(const Duration(minutes: 1));
          }
          expect(s.steps.last.word, s.bottom);
        }
      });
    }
  });

  test('Hint takes you closer on a fresh slide', () {
    final rng = Random(3);
    for (var k = 0; k < 40; k++) {
      final s = newSlide(g4, 4, endsOf(4), {}, rng, id: 'h$k')!;
      final h = hint(s, g4)!;
      expect(g4.stepsTo(h.word, s.bottom)!, g4.stepsTo(s.top, s.bottom)! - 1);
      expect(g4.everyday.contains(h.word), isTrue, reason: 'everyday words first, ${h.word}');
    }
  });

  test('newSlide skips recent pairs, in either direction, and gives up on none', () {
    final rng = Random(1);
    final first = newSlide(g3, 3, endsOf(3), {}, rng, id: 'a')!;
    final recent = {'${first.top}-${first.bottom}'};
    for (var i = 0; i < 40; i++) {
      final s = newSlide(g3, 3, endsOf(3), recent, Random(i), id: 'b')!;
      expect({s.top, s.bottom}, isNot({first.top, first.bottom}));
    }
    expect(newSlide(g3, 99, endsOf(3), {}, rng, id: 'c'), isNull);
  });
}
