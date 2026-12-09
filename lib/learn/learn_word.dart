import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_seed.dart';
import '../settings/word_level.dart';

// Word to Learn (spec-39): one uncommon word a day, taught in four quick
// cards. This file is the pure part: the words, the day's pick and the two
// little quizzes. Words are in assets/words/learn_words.json, written by
// tool/learn/make_learn_words.py.

class LearnWord {
  const LearnWord({
    required this.word,
    required this.pos,
    required this.level,
    required this.theme,
    required this.meaning,
    required this.wrong,
    required this.hook,
    required this.origin,
    required this.cousin,
    required this.fits,
    required this.decoys,
    required this.starter,
    required this.endings,
  });

  final String word; // lowercase
  final String pos;
  final int level; // 1 (easy) .. 4 (rare)
  final String theme;
  final String meaning;
  final List<String> wrong; // two believable wrong meanings
  final String hook;
  final String origin;
  final String cousin;
  final String fits; // a sentence with ____ where the word fits
  final List<String> decoys; // two sentences with ____ where it does not
  final String starter; // "I whisper when" ...
  final List<String> endings;

  /// The word as a title: "Petrichor".
  String get title => word[0].toUpperCase() + word.substring(1);

  /// The fitting sentence with the word in it.
  String get example => fits.replaceAll('____', word);

  factory LearnWord.fromJson(Map<String, dynamic> j) => LearnWord(
        word: (j['word'] as String).toLowerCase(),
        pos: j['pos'] as String,
        level: j['level'] as int,
        theme: j['theme'] as String,
        meaning: j['meaning'] as String,
        wrong: List<String>.from(j['wrong'] as List),
        hook: j['hook'] as String,
        origin: j['origin'] as String,
        cousin: j['cousin'] as String,
        fits: j['fits'] as String,
        decoys: List<String>.from(j['decoys'] as List),
        starter: j['starter'] as String,
        endings: List<String>.from(j['endings'] as List),
      );
}

List<LearnWord> parseLearnWords(String json) =>
    [for (final e in jsonDecode(json) as List) LearnWord.fromJson(e as Map<String, dynamic>)];

final learnWordsProvider = FutureProvider<List<LearnWord>>(
    (ref) async => parseLearnWords(await rootBundle.loadString('assets/words/learn_words.json', cache: false)));

/// The hardest word a level is given: Sprout 1, Explorer 2, Builder 3,
/// Wordsmith 4.
int maxLearnLevel(WordLevel level) => switch (level) {
      WordLevel.sprout => 1,
      WordLevel.explorer => 2,
      WordLevel.builder => 3,
      WordLevel.wordsmith => 4,
    };

/// Today's word for a level: the words the level may have, one a day in
/// order (the local calendar day), starting over at the end.
LearnWord learnWordFor(DateTime date, WordLevel level, List<LearnWord> all) {
  final pool = [for (final w in all) if (w.level <= maxLearnLevel(level)) w];
  final use = pool.isEmpty ? all : pool;
  return use[dayNumber(date) % use.length];
}

/// A word by its text, or null.
LearnWord? learnWordNamed(String word, List<LearnWord> all) {
  for (final w in all) {
    if (w.word == word.toLowerCase()) return w;
  }
  return null;
}

class LearnChoice {
  const LearnChoice(this.text, this.right);
  final String text;
  final bool right;
}

/// The three meanings to pick from, in an order that is the same all day.
List<LearnChoice> meaningChoices(LearnWord w, int seed) {
  final all = [LearnChoice(w.meaning, true), for (final t in w.wrong) LearnChoice(t, false)];
  all.shuffle(Random(seed));
  return all;
}

/// The three sentences to pick from (one fits), same order all day.
List<LearnChoice> sentenceChoices(LearnWord w, int seed) {
  final all = [LearnChoice(w.fits, true), for (final t in w.decoys) LearnChoice(t, false)];
  all.shuffle(Random(seed + 7));
  return all;
}

/// Meanings for a review: the right one and two wrong ones from other words
/// (so the question is not the same as the lesson's).
List<LearnChoice> reviewChoices(LearnWord w, List<LearnWord> all, int seed) {
  final others = [for (final o in all) if (o.word != w.word) o.meaning]..shuffle(Random(seed));
  final list = [LearnChoice(w.meaning, true), for (final t in others.take(2)) LearnChoice(t, false)];
  list.shuffle(Random(seed + 3));
  return list;
}
