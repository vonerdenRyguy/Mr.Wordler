import 'dart:math';

import '../settings/word_level.dart';

// Bottle Words (spec-26): the daily word guess. Pure rules: no screens, no
// saving. Everyone with the same word length gets the same word each UTC day.

/// How one letter of a guess matched the answer.
enum Mark { right, inWord, absent }

/// What a word level plays with.
class BottleLevel {
  const BottleLevel({required this.letters, required this.tries, required this.firstShown});
  final int letters;
  final int tries;

  /// The first letter is already in place in every row (Sprout).
  final bool firstShown;
}

BottleLevel bottleLevelFor(WordLevel level) => switch (level) {
      WordLevel.sprout => const BottleLevel(letters: 4, tries: 7, firstShown: true),
      WordLevel.explorer => const BottleLevel(letters: 5, tries: 7, firstShown: false),
      WordLevel.wordsmith => const BottleLevel(letters: 5, tries: 6, firstShown: false),
    };

/// The level for a bottle of [letters] letters when only the length is known
/// (a bottle from family): the tries of the matching level.
BottleLevel bottleLevelForLength(int letters, {required WordLevel mine}) =>
    letters == 4 ? bottleLevelFor(WordLevel.sprout) : bottleLevelFor(mine == WordLevel.sprout ? WordLevel.explorer : mine);

class BottleEntry {
  const BottleEntry(this.word, this.meaning);
  final String word; // capitals
  final String meaning;
}

/// The answers (by length, in play order) and every word a guess may be.
class BottleWords {
  BottleWords({required this.answers, required Iterable<String> guesses})
      : _guesses = {for (final w in guesses) w.toUpperCase()};
  final Map<int, List<BottleEntry>> answers;
  final Set<String> _guesses;

  bool isWord(String w) => _guesses.contains(w.toUpperCase());

  BottleEntry? entryFor(String word) {
    for (final list in answers.values) {
      for (final e in list) {
        if (e.word == word.toUpperCase()) return e;
      }
    }
    return null;
  }
}

/// Day 0 of the answer lists.
final DateTime kBottleDayZero = DateTime.utc(2026, 12, 1);

/// Days since day 0 (UTC), may be negative for earlier days.
int bottleDayNumber(DateTime day) {
  final d = day;
  return DateTime.utc(d.year, d.month, d.day).difference(kBottleDayZero).inDays;
}

/// Today's bottle word of [letters] letters; the same for everyone.
BottleEntry bottleWordFor(DateTime day, int letters, BottleWords list) {
  final all = list.answers[letters]!;
  return all[bottleDayNumber(day) % all.length];
}

/// Bottles a person may have waiting at once.
const kBottlesWaiting = 3;

/// How sending a bottle went.
enum BottleSend { sent, full, failed }

/// Three words to choose from when sending a bottle to someone whose bottle
/// is [letters] long: the same three on the same day for the same [seed]
/// (the receiver's id), never [avoid] (today's word) nor tomorrow's, which
/// would give away the sender's own next bottle.
List<BottleEntry> bottleChoices(BottleWords list, int letters, DateTime day, String seed, {String? avoid}) {
  final words = list.answers[letters] ?? const <BottleEntry>[];
  final next = words.length > 4 ? words[(bottleDayNumber(day) + 1) % words.length].word : null;
  final all = [
    for (final e in words)
      if (e.word != avoid && e.word != next) e
  ];
  if (all.length <= 3) return all;
  final n = seed.codeUnits.fold<int>(bottleDayNumber(day) * 7919, (a, c) => (a * 31 + c) & 0x7fffffff);
  final random = Random(n);
  final picked = <BottleEntry>[];
  while (picked.length < 3) {
    final e = all[random.nextInt(all.length)];
    if (!picked.contains(e)) picked.add(e);
  }
  return picked;
}

/// Marks [guess] against [answer] the usual way: right spots first, then a
/// letter is "in the word" only as many times as it is left in the answer.
List<Mark> markGuess(String guess, String answer) {
  final g = guess.toUpperCase();
  final a = answer.toUpperCase();
  final marks = List<Mark>.filled(g.length, Mark.absent);
  final left = <String, int>{};
  for (var i = 0; i < a.length; i++) {
    if (i < g.length && g[i] == a[i]) {
      marks[i] = Mark.right;
    } else {
      left[a[i]] = (left[a[i]] ?? 0) + 1;
    }
  }
  for (var i = 0; i < g.length; i++) {
    if (marks[i] == Mark.right) continue;
    final n = left[g[i]] ?? 0;
    if (n > 0) {
      marks[i] = Mark.inWord;
      left[g[i]] = n - 1;
    }
  }
  return marks;
}

enum BottleRefusal { notAWord, wrongLength, wrongFirstLetter, finished }

class BottleGuessResult {
  const BottleGuessResult.ok(BottleGame this.game) : refusal = null;
  const BottleGuessResult.refused(BottleRefusal this.refusal) : game = null;
  final BottleGame? game;
  final BottleRefusal? refusal;
}

class BottleGame {
  const BottleGame({required this.answer, required this.level, this.guesses = const []});

  final String answer; // capitals
  final BottleLevel level;
  final List<String> guesses; // capitals

  bool get found => guesses.isNotEmpty && guesses.last == answer;
  bool get done => found || guesses.length >= level.tries;
  int get triesLeft => level.tries - guesses.length;

  List<Mark> marksOf(int row) => markGuess(guesses[row], answer);

  /// The best mark each letter has had (right beats in the word beats not in
  /// it), for the A-Z tiles. Letters never tried are missing.
  Map<String, Mark> letterMarks() {
    final best = <String, Mark>{};
    for (var r = 0; r < guesses.length; r++) {
      final marks = marksOf(r);
      for (var i = 0; i < marks.length; i++) {
        final l = guesses[r][i];
        final old = best[l];
        if (old == null || marks[i].index < old.index) best[l] = marks[i];
      }
    }
    return best;
  }

  /// Tries [word]. A refusal costs nothing and the old game is untouched.
  BottleGuessResult tryGuess(String word, BottleWords list) {
    final w = word.toUpperCase();
    if (done) return const BottleGuessResult.refused(BottleRefusal.finished);
    if (w.length != level.letters) return const BottleGuessResult.refused(BottleRefusal.wrongLength);
    if (level.firstShown && w[0] != answer[0]) {
      return const BottleGuessResult.refused(BottleRefusal.wrongFirstLetter);
    }
    if (!list.isWord(w)) return const BottleGuessResult.refused(BottleRefusal.notAWord);
    return BottleGuessResult.ok(BottleGame(answer: answer, level: level, guesses: [...guesses, w]));
  }

  Map<String, Object> toJson() => {'answer': answer, 'guesses': guesses};

  factory BottleGame.fromJson(Map<String, dynamic> j, BottleLevel level) => BottleGame(
        answer: j['answer'] as String,
        level: level,
        guesses: [for (final g in (j['guesses'] as List? ?? const [])) g as String],
      );
}

/// How one person's bottle went on [day]: shared with the family only once
/// it is open (spec-26). [word] is the day's word, so someone with the other
/// length can see what it was.
class BottleResult {
  const BottleResult({required this.day, required this.letters, required this.tries, required this.found, required this.word});
  final String day;
  final int letters;
  final int tries;
  final bool found;
  final String word;

  Map<String, Object> toData() => {'day': day, 'letters': letters, 'tries': tries, 'found': found, 'word': word};

  static BottleResult? fromData(Object? data) {
    if (data is! Map) return null;
    try {
      return BottleResult(
        day: data['day'] as String,
        letters: (data['letters'] as num).toInt(),
        tries: (data['tries'] as num).toInt(),
        found: data['found'] as bool,
        word: data['word'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

/// One line of "Your family" on the opened page: "Nana: 3 tries", "Leo:
/// opened itself", "Sam: BOAT, 4 letters, in 5" (a different length shows
/// their word).
String bottleResultLine(String name, BottleResult r, {required int myLetters}) {
  if (r.letters == myLetters) {
    return r.found ? '$name: ${r.tries} ${r.tries == 1 ? 'try' : 'tries'}' : '$name: opened itself';
  }
  final how = r.found ? 'in ${r.tries}' : 'opened itself';
  return '$name: ${r.word}, ${r.letters} letters, $how';
}
