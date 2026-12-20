// spec-30 commit 2: the pure rules of Picture Post.

import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/picture_post.dart';
import 'package:namer_app/settings/word_level.dart';

PostData _data() => PostData.fromJson(
      File('assets/fair/post_words.json').readAsStringSync(),
      File('assets/fair/pictures.json').readAsStringSync(),
    );

final Set<String> _real = {
  for (final l in File('assets/words/words.txt').readAsLinesSync()) l.trim().toUpperCase(),
};
bool _isWord(String w) => _real.contains(w.toUpperCase());

Post _round(PostData d, WordLevel l, int seed, {String word = ''}) {
  final rng = Random(seed);
  var p = newRound(d, id: 'p1', from: 'a', to: 'b', spellerLevel: l, rng: rng);
  if (word.isNotEmpty) {
    final w = d.wordOf(word)!;
    p = p.copyWith(
        word: w.word,
        offered: offerPictures(d, w, l, rng),
        letters: dealLetters(w.word, l, rng));
  }
  return p;
}

void main() {
  final d = _data();

  test('six offered always include a good picture, never repeat, Sprout has its own', () {
    for (final l in WordLevel.values) {
      for (var seed = 0; seed < 150; seed++) {
        final p = _round(d, l, seed);
        final w = d.wordOf(p.word)!;
        expect(p.offered.length, kPostOffered, reason: '${p.word} at ${l.name}');
        expect(p.offered.toSet().length, p.offered.length, reason: p.word);
        expect(p.offered.any(w.isClue), isTrue, reason: p.word);
        expect(p.offered.every(d.pictures.containsKey), isTrue, reason: p.word);
        if (l == WordLevel.sprout) {
          expect(p.offered, contains(w.own), reason: p.word);
        }
        // Never a decoy that is a clue for the word, beyond the 2-3 chosen.
        final goodCount = p.offered.where(w.isClue).length;
        expect(goodCount, inInclusiveRange(1, 4), reason: p.word);
        for (final id in p.offered) {
          if (!w.isClue(id)) {
            expect(d.nameOf(id).toLowerCase().contains(p.word.toLowerCase()), isFalse);
          }
        }
      }
    }
  });

  test('words fit the speller level', () {
    for (final l in WordLevel.values) {
      final info = postLevelInfo(l);
      for (var seed = 0; seed < 100; seed++) {
        final p = _round(d, l, seed);
        expect(p.word.length, inInclusiveRange(info.minLetters, info.maxLetters));
        if (l == WordLevel.sprout) expect(d.wordOf(p.word)!.own, isNotNull);
      }
    }
  });

  test('letters always spell the word; extras by level; the word never appears twice', () {
    for (final l in WordLevel.values) {
      final extras = postLevelInfo(l).extras;
      for (var seed = 0; seed < 100; seed++) {
        final p = _round(d, l, seed);
        expect(p.letters.length, p.word.length + extras);
        expect(fitsLetters(p, p.word), isTrue);
        if (extras == 0) {
          expect(p.letters.split('')..sort(), p.word.split('')..sort());
        } else {
          final have = <String, int>{};
          for (final c in p.letters.split('')) {
            have[c] = (have[c] ?? 0) + 1;
          }
          final need = <String, int>{};
          for (final c in p.word.split('')) {
            need[c] = (need[c] ?? 0) + 1;
          }
          expect(need.entries.every((e) => (have[e.key] ?? 0) >= 2 * e.value), isFalse);
        }
      }
    }
  });

  test('Another word: a different word, twice at most, never after sending', () {
    final rng = Random(3);
    var p = _round(d, WordLevel.wordsmith, 3);
    final first = p.word;
    final a = anotherWord(d, p, WordLevel.wordsmith, rng)!;
    expect(a.word, isNot(first));
    expect(a.swaps, 1);
    final b = anotherWord(d, a, WordLevel.wordsmith, rng)!;
    expect(b.word, isNot(a.word));
    expect(b.swaps, 2);
    expect(anotherWord(d, b, WordLevel.wordsmith, rng), isNull);
    p = send(p, [p.offered.first])!;
    expect(anotherWord(d, p, WordLevel.wordsmith, rng), isNull);
  });

  test('send: one or two offered pictures only', () {
    final p = _round(d, WordLevel.wordsmith, 5);
    expect(send(p, const []), isNull);
    expect(send(p, p.offered.take(3).toList()), isNull);
    expect(send(p, ['not-offered']), isNull);
    expect(send(p, [p.offered[0], p.offered[0]]), isNull);
    final one = send(p, [p.offered[0]])!;
    expect(one.sent, [p.offered[0]]);
    expect(one.movedAt, isNotNull);
    expect(p.sent, isEmpty, reason: 'the old post is not changed');
    expect(send(one, [p.offered[1]]), isNull, reason: 'already sent');
    expect(send(p, p.offered.take(2).toList())!.sent.length, 2);
  });

  group('check', () {
    late Post p;
    late String realOther;
    setUp(() {
      p = send(_round(d, WordLevel.wordsmith, 7), [_round(d, WordLevel.wordsmith, 7).offered.first])!;
      realOther = d.words.firstWhere((w) => w.word.length == p.word.length && w.word != p.word).word;
    });

    test('a non-word costs nothing and changes nothing', () {
      final r = check(p, 'ZZQXJ', _isWord);
      expect(r.kind, PostCheckKind.notAWord);
      expect(identical(r.post, p), isTrue);
      expect(r.post.tries, 0);
    });

    test('a real word that is not it costs a try; the third opens the post', () {
      var r = check(p, realOther, _isWord);
      expect(r.kind, PostCheckKind.wrong);
      expect(r.post.tries, 1);
      expect(r.post.triesLeft, 2);
      expect(r.post.done, isFalse);
      expect(p.tries, 0, reason: 'old post unchanged');
      r = check(r.post, realOther, _isWord);
      r = check(r.post, realOther, _isWord);
      expect(r.post.tries, 3);
      expect(r.post.done, isTrue);
      expect(r.post.spelled, isFalse);
      expect(r.post.stars, 0);
      expect(check(r.post, p.word, _isWord).kind, PostCheckKind.closed);
    });

    test('the word finishes it', () {
      final r = check(p, p.word.toLowerCase(), _isWord);
      expect(r.kind, PostCheckKind.right);
      expect(r.post.done, isTrue);
      expect(r.post.spelled, isTrue);
    });

    test('nothing to check before it is sent', () {
      final unsent = _round(d, WordLevel.wordsmith, 7);
      expect(check(unsent, unsent.word, _isWord).kind, PostCheckKind.closed);
    });
  });

  test('stars: 3 / 2, minus a star per wrong word and the Hint, never below 1', () {
    final base = _round(d, WordLevel.wordsmith, 9);
    Post spelled(List<String> sent, {int tries = 0, bool hint = false}) => base.copyWith(
        sent: sent, tries: tries, hintUsed: hint, done: true, spelled: true);
    final a = base.offered[0], b = base.offered[1];
    expect(spelled([a]).stars, 3);
    expect(spelled([a, b]).stars, 2);
    expect(spelled([a], tries: 1).stars, 2);
    expect(spelled([a], hint: true).stars, 2);
    expect(spelled([a], tries: 2, hint: true).stars, 1);
    expect(spelled([a, b], tries: 2, hint: true).stars, 1);
    expect(base.copyWith(sent: [a], done: true, spelled: false, tries: 3).stars, 0);
  });

  test('Hint: once, free, takes a star', () {
    final p = send(_round(d, WordLevel.wordsmith, 11), [_round(d, WordLevel.wordsmith, 11).offered.first])!;
    final h = hint(p)!;
    expect(h.hintUsed, isTrue);
    expect(p.hintUsed, isFalse);
    expect(hint(h), isNull);
    final done = check(h, h.word, _isWord).post;
    expect(done.stars, 2);
  });

  test('Mr. W spells a post with a good picture first time', () {
    final rng = Random(1);
    for (var seed = 0; seed < 60; seed++) {
      final base = _round(d, WordLevel.wordsmith, seed);
      final w = d.wordOf(base.word)!;
      final good = base.offered.firstWhere(w.isClue);
      final p = send(base, [good])!;
      final r = mrWSpell(d, p, _isWord, rng);
      expect(r.spelled, isTrue);
      expect(r.tries, 0, reason: base.word);
      expect(r.stars, 3);
    }
  });

  test('Mr. W never fails a 2-picture post, and with one off picture he takes 1-2 wrong tries', () {
    final rng = Random(2);
    for (var seed = 0; seed < 80; seed++) {
      final base = _round(d, WordLevel.wordsmith, seed);
      final w = d.wordOf(base.word)!;
      final off = base.offered.where((p) => !w.isClue(p)).toList();
      if (off.length < 2) continue;
      final two = mrWSpell(d, send(base, off.take(2).toList())!, _isWord, rng);
      expect(two.spelled, isTrue, reason: base.word);
      expect(two.tries, lessThanOrEqualTo(1));
      final one = mrWSpell(d, send(base, [off.first])!, _isWord, rng);
      expect(one.spelled, isTrue, reason: base.word);
      expect(one.tries, lessThanOrEqualTo(2));
    }
  });

  test('Mr. W sends one picture three times in four, the best good one', () {
    var ones = 0;
    const n = 400;
    final rng = Random(4);
    for (var i = 0; i < n; i++) {
      final base = _round(d, WordLevel.explorer, i);
      final w = d.wordOf(base.word)!;
      final sent = mrWSend(d, base, rng);
      expect(sent.isSent, isTrue);
      expect(w.isClue(sent.sent.first), isTrue, reason: base.word);
      if (sent.sent.length == 1) ones++;
    }
    expect(ones / n, closeTo(0.75, 0.08));
  });

  test('Post survives JSON; old posts without new fields load', () {
    final p = send(_round(d, WordLevel.wordsmith, 13), [_round(d, WordLevel.wordsmith, 13).offered.first])!
        .copyWith(tries: 2, hintUsed: true);
    final back = Post.fromJson(p.toJson());
    expect(back.toJson(), p.toJson());
    final minimal = Post.fromJson({
      'id': 'x', 'from': 'a', 'to': 'b', 'word': 'CAT',
      'offered': ['cat'], 'letters': 'ACT',
    });
    expect(minimal.sent, isEmpty);
    expect(minimal.tries, 0);
    expect(minimal.done, isFalse);
  });

  test('pair id is the same from both sides; help after 20 hours', () {
    expect(postPairId('b', 'a'), postPairId('a', 'b'));
    final t = DateTime.utc(2026, 12, 2, 8);
    final p = send(_round(d, WordLevel.wordsmith, 1), [_round(d, WordLevel.wordsmith, 1).offered.first], now: t)!;
    expect(postNeedsHelp(p, t.add(const Duration(hours: 19))), isFalse);
    expect(postNeedsHelp(p, t.add(const Duration(hours: 20))), isTrue);
    expect(postCoins(withMrW: true), 5);
    expect(postCoins(withMrW: false), 10);
  });
}
