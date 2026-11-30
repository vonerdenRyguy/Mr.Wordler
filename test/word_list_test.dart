// spec-23: the new word list keeps every word the game names, and leaves out
// names, junk, odd two-letter words and rude words.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_easy_words.dart';
import 'package:namer_app/dictionary/local_meanings.dart';
import 'package:namer_app/dictionary/word_list.dart';
import 'package:namer_app/village/magic_word.dart';
import 'package:namer_app/villagers/topic_words.dart';

void main() {
  final words = parseWordList(File('assets/words/words.txt').readAsStringSync());

  test('the list is a sensible size, lowercase a-z only', () {
    expect(words.length, inInclusiveRange(40000, 70000));
    expect(words.every((w) => RegExp(r'^[a-z]{2,}$').hasMatch(w)), isTrue);
  });

  test('every word the game names is a word', () {
    final named = <String>{
      for (final m in kMagicWords) m.word,
      for (final list in kEasyWords.values)
        for (final e in list) e.word,
      for (final t in kTopics)
        for (final w in t.words) w,
      for (final name in ['bridge_words.json', 'word_of_the_day.json'])
        for (final e in jsonDecode(File('assets/words/$name').readAsStringSync()) as List) e['word'] as String,
    };
    final missing = [for (final w in named) if (!words.contains(w.toLowerCase())) w];
    expect(missing, isEmpty);
  });

  test('everyday words are in; names and junk are out', () {
    for (final w in ['cat', 'canoe', 'igloo', 'running', 'rock', 'bat', 'fair', 'kayak', 'colour', 'color', 'ox', 'go']) {
      expect(words, contains(w), reason: w);
    }
    for (final w in ['otto', 'nike', 'ucla', 'java', 'alop', 'eet', 'daur', 'qi', 'za', 'aa']) {
      expect(words, isNot(contains(w)), reason: w);
    }
  });

  test('two-letter words are only everyday ones', () {
    const everyday = {
      'am', 'an', 'as', 'at', 'be', 'by', 'do', 'go', 'he', 'hi', 'if', 'in', 'is', 'it', //
      'me', 'my', 'no', 'of', 'oh', 'ok', 'on', 'or', 'ox', 'so', 'to', 'up', 'us', 'we',
    };
    expect(words.where((w) => w.length == 2).toSet().difference(everyday), isEmpty);
  });

  test('no rude words', () {
    final bad = File('tool/dictionary/sources/bad_words.txt').readAsLinesSync().map((l) => l.trim().toLowerCase()).toSet()
      ..addAll(File('tool/dictionary/sources/hand_bad_words.txt').readAsLinesSync())
      ..removeAll(File('tool/dictionary/sources/not_bad_words.txt').readAsLinesSync());
    expect(words.intersection(bad), isEmpty);
    // Other forms of rude words are out too, but not words that only look
    // like them.
    for (final w in ['fags', 'whores', 'fucked', 'sexier', 'crappy', 'piss', 'idiots']) {
      expect(words, isNot(contains(w)), reason: w);
    }
    for (final w in ['butter', 'spicy', 'titter', 'cocktail', 'assess', 'sextet', 'class']) {
      expect(words, contains(w), reason: w);
    }
  });

  // spec-23: every word has a plain meaning in the app, so a tap always
  // shows one, even offline.
  test('every word has a shipped meaning, short and in one line', () {
    final meanings = parseMeaningsJson(File('assets/words/meanings.json').readAsStringSync());
    final hand = <String>{
      for (final list in kEasyWords.values)
        for (final e in list) e.word.toLowerCase(),
      for (final name in ['bridge_words.json', 'word_of_the_day.json'])
        ...parseHandMeanings(File('assets/words/$name').readAsStringSync()).keys,
    };
    final missing = [for (final w in words) if (!meanings.containsKey(w) && !hand.contains(w)) w];
    expect(missing, isEmpty);
    for (final e in meanings.entries) {
      expect(words, contains(e.key));
      expect(e.value.length, lessThanOrEqualTo(110), reason: e.key);
      expect(e.value, isNot(contains('\n')), reason: e.key);
    }
  });
}
