// Nothing the game itself says to a player may be on the not-for-kids list
// (found 2026-12-24: Duck Pond could hint ARSE). To hide another word, add it
// to tool/dictionary/sources/not_for_kids.txt and run clean_game_words.py.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/daily/daily_easy_words.dart';
import 'package:namer_app/daily/daily_themes.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/settings/word_level.dart';

Set<String> _lines(String path) =>
    {for (final l in File(path).readAsLinesSync()) if (l.trim().isNotEmpty && !l.startsWith('#')) l.trim().toUpperCase()};

/// Every whole-word string in a JSON file (word lists and `word` fields).
Iterable<String> _words(Object? j) sync* {
  if (j is String && RegExp(r'^[A-Za-z]+$').hasMatch(j)) yield j.toUpperCase();
  if (j is List) yield* j.expand(_words);
  if (j is Map) {
    for (final e in j.entries) {
      if (const {'meaning', 'letters', 'theme', 'pos', 'hook', 'wrong'}.contains(e.key)) continue;
      yield* _words(e.value);
    }
  }
}

void main() {
  final hidden = _lines('assets/words/not_for_kids.txt');
  final real = _lines('assets/words/words.txt');

  test('the app has the same list as the word tools', () {
    expect(hidden, _lines('tool/dictionary/sources/not_for_kids.txt'));
    expect(hidden.length, greaterThan(900));
  });

  test('hurtful words are not words in this game', () {
    for (final w in ['ARSE', 'GOOK', 'SQUAW', 'COOLIE', 'RETARD', 'RETARDED']) {
      expect(real, isNot(contains(w)));
    }
  });

  for (final file in ['duck_ponds', 'balloon_words', 'skelter_words', 'bottle_words', 'bridge_words', 'word_of_the_day']) {
    test('$file offers only words fit for children', () {
      final said = _words(jsonDecode(File('assets/words/$file.json').readAsStringSync())).toSet();
      expect(said, isNotEmpty);
      expect(said.intersection(hidden), isEmpty);
    });
  }

  test('the Daily too', () {
    expect({
      for (final t in kDailyThemes) ...t.words.map((w) => w.toUpperCase()),
      for (final l in kEasyWords.values) ...l.map((e) => e.word.toUpperCase()),
    }.intersection(hidden), isEmpty);
  });

  test("Tug of Words: hints and Mr. W skip them, spelling one yourself still counts", () {
    final rules = TugRules(TugWords(['GUN', 'NUT']), hidden: hidden);
    const letters = ['G', 'U', 'N', 'T', 'X', 'X', 'X'];
    expect(rules.hint(letters, const {}, WordLevel.sprout).word, 'NUT');
    expect([for (final p in rules.mrWRound(letters, WordLevel.sprout, Random(1))) p.word], ['NUT']);
    expect(rules.playable(letters, const {}), ['GUN', 'NUT']);
  });
}
