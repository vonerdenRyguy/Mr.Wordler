// spec-27: Duck Pond, the family's daily word hunt. Pure rules; no Flutter.
import 'dart:math';

import '../settings/word_level.dart';

/// Day 0 of the ponds (UTC), like Bottle Words.
final DateTime kPondDayZero = DateTime.utc(2026, 12, 1);

/// How many words you keep.
const int kPondKeep = 3;

/// The fewest letters in a word.
const int kPondMinLetters = 3;

int pondDayNumber(DateTime now) {
  final u = now.toUtc();
  return DateTime.utc(u.year, u.month, u.day).difference(kPondDayZero).inDays;
}

/// One pond: eight letters (one per duck) and the everyday words they spell.
class Pond {
  const Pond({required this.letters, required this.everyday});
  final String letters;
  final List<String> everyday;

  factory Pond.fromJson(Map<String, dynamic> j) => Pond(
        letters: j['letters'] as String,
        everyday: [for (final w in j['everyday'] as List) w as String],
      );
}

/// Day n uses pond n mod the count (days before day 0 wrap the same way).
Pond pondFor(int day, List<Pond> ponds) => ponds[day % ponds.length];

/// "Another pond with Mr. W": a pond that isn't today's.
Pond otherPond(int today, List<Pond> ponds, Random rng) {
  final skip = today % ponds.length;
  var i = rng.nextInt(ponds.length - 1);
  if (i >= skip) i++;
  return ponds[i];
}

/// True when [word] can be spelled from [letters], each duck used once.
bool canSpell(String word, String letters) {
  final left = letters.toUpperCase().split('');
  for (final c in word.toUpperCase().split('')) {
    if (!left.remove(c)) return false;
  }
  return true;
}

/// Which ducks (indexes into [letters]) spell [word], first match, or null.
List<int>? ducksFor(String word, String letters) {
  final used = <int>[];
  for (final c in word.toUpperCase().split('')) {
    final i = [for (var k = 0; k < letters.length; k++) k]
        .firstWhere((k) => !used.contains(k) && letters[k] == c, orElse: () => -1);
    if (i < 0) return null;
    used.add(i);
  }
  return used;
}

/// 1-4 stars for a kept word of [length] at [level]; 0 under 3 letters.
int starsFor(WordLevel level, int length) {
  if (length < kPondMinLetters) return 0;
  switch (level) {
    case WordLevel.sprout:
      return length == 3 ? 2 : (length == 4 ? 3 : 4);
    case WordLevel.explorer:
      return length >= 6 ? 4 : length - 2;
    case WordLevel.builder:
    case WordLevel.wordsmith:
      return length >= 7 ? 4 : (length <= 4 ? 1 : length - 3);
  }
}

/// Words that exactly one player picked: player id -> their gold words.
Map<String, Set<String>> goldOf(Map<String, List<String>> picks) {
  final count = <String, int>{};
  for (final words in picks.values) {
    for (final w in words.toSet()) {
      count[w] = (count[w] ?? 0) + 1;
    }
  }
  return {
    for (final e in picks.entries) e.key: {for (final w in e.value) if (count[w] == 1) w},
  };
}

/// A player's three words, once they are done.
class PondPick {
  const PondPick({required this.player, required this.level, required this.words, this.doneAt = 0});
  final String player;
  final WordLevel level;
  final List<String> words;
  final int doneAt;
}

class PondChip {
  const PondChip({required this.word, required this.gold, required this.soFar, required this.stars});
  final String word;
  final bool gold;

  /// Gold but not final: someone may still pick today.
  final bool soFar;

  /// Stars it earns, already doubled when gold.
  final int stars;
}

class PondCard {
  const PondCard({required this.player, required this.chips});
  final String player;
  final List<PondChip> chips;
  int get stars => chips.fold(0, (a, c) => a + c.stars);
}

class PondReveal {
  const PondReveal({
    required this.cards,
    required this.familyStars,
    required this.complete,
    this.surprisePlayer,
    this.surpriseWord,
    this.missedWord,
  });
  final List<PondCard> cards;
  final int familyStars;

  /// Everyone expected has picked (or the day is over).
  final bool complete;

  /// The gold word with the most stars, and who found it.
  final String? surprisePlayer;
  final String? surpriseWord;

  /// The longest everyday word in the pond that nobody picked.
  final String? missedWord;
}

/// The reveal for [picks] (in the order given). [complete]: everyone has
/// picked or the day has ended, so gold is final.
PondReveal revealOf(Pond pond, List<PondPick> picks, {required bool complete}) {
  final gold = goldOf({for (final p in picks) p.player: p.words});
  final cards = <PondCard>[];
  String? surprisePlayer;
  String? surpriseWord;
  var surpriseStars = 0;
  for (final p in picks) {
    final chips = <PondChip>[];
    for (final w in p.words) {
      final isGold = gold[p.player]!.contains(w);
      final base = starsFor(p.level, w.length);
      final stars = isGold ? base * 2 : base;
      chips.add(PondChip(word: w, gold: isGold, soFar: isGold && !complete, stars: stars));
      if (isGold && stars > surpriseStars) {
        surpriseStars = stars;
        surprisePlayer = p.player;
        surpriseWord = w;
      }
    }
    cards.add(PondCard(player: p.player, chips: chips));
  }
  final picked = {for (final p in picks) ...p.words};
  String? missed;
  for (final w in pond.everyday) {
    if (picked.contains(w)) continue;
    if (missed == null || w.length > missed.length || (w.length == missed.length && w.compareTo(missed) < 0)) {
      missed = w;
    }
  }
  return PondReveal(
    cards: cards,
    familyStars: cards.fold(0, (a, c) => a + c.stars),
    complete: complete,
    surprisePlayer: surprisePlayer,
    surpriseWord: surpriseWord,
    missedWord: missed,
  );
}

/// Word lengths a level thinks of as normal (for Mr. W and Hint).
(int, int) normalLengths(WordLevel level) {
  switch (level) {
    case WordLevel.sprout:
      return (3, 5);
    case WordLevel.explorer:
      return (3, 6);
    case WordLevel.builder:
    case WordLevel.wordsmith:
      return (4, 7);
  }
}

/// Mr. W's three words at [level]: real everyday words of a normal length,
/// not always the best, with at most one 4-star word.
List<String> mrWPicks(Pond pond, WordLevel level, Random rng) {
  final (lo, hi) = normalLengths(level);
  var pool = pond.everyday.where((w) => w.length >= lo && w.length <= hi).toList();
  if (pool.length < kPondKeep) pool = pond.everyday.toList();
  pool.shuffle(rng);
  final out = <String>[];
  var fours = 0;
  for (final w in pool) {
    final four = starsFor(level, w.length) == 4;
    if (four && fours >= 1) continue;
    out.add(w);
    if (four) fours++;
    if (out.length == kPondKeep) break;
  }
  return out;
}

/// A word for Hint: an everyday word of a normal length for [level] that
/// isn't in [kept]; null when there is none.
String? pondHintWord(Pond pond, WordLevel level, Set<String> kept, Random rng) {
  final (lo, hi) = normalLengths(level);
  var pool = pond.everyday.where((w) => !kept.contains(w) && w.length >= lo && w.length <= hi).toList();
  if (pool.isEmpty) pool = pond.everyday.where((w) => !kept.contains(w)).toList();
  if (pool.isEmpty) return null;
  return pool[rng.nextInt(pool.length)];
}

/// Why a word can't be kept.
enum PondRefusal { tooShort, notAWord, alreadyKept, full }

/// Today's pond for one player: the word being built, the kept words, done.
class PondSave {
  const PondSave({required this.day, this.word = '', this.kept = const [], this.done = false, this.paid = false});
  final int day;
  final String word;
  final List<String> kept;
  final bool done;

  /// The coins for this pond were paid.
  final bool paid;

  PondSave copyWith({String? word, List<String>? kept, bool? done, bool? paid}) => PondSave(
      day: day,
      word: word ?? this.word,
      kept: kept ?? this.kept,
      done: done ?? this.done,
      paid: paid ?? this.paid);

  Map<String, dynamic> toJson() => {'day': day, 'word': word, 'kept': kept, 'done': done, if (paid) 'paid': true};

  static PondSave? fromJson(Object? j) {
    if (j is! Map) return null;
    final day = j['day'];
    if (day is! int) return null;
    final kept = j['kept'];
    return PondSave(
      day: day,
      word: j['word'] is String ? j['word'] as String : '',
      kept: kept is List ? [for (final w in kept) if (w is String) w] : const [],
      done: j['done'] == true,
      paid: j['paid'] == true,
    );
  }
}

/// Tries to keep [word] in [save]: null (and the new save) when it works.
(PondRefusal?, PondSave) keepWord(
  PondSave save,
  String word,
  Pond pond,
  bool Function(String) isWord,
) {
  if (save.done || save.kept.length >= kPondKeep) return (PondRefusal.full, save);
  final w = word.toUpperCase();
  if (w.length < kPondMinLetters) return (PondRefusal.tooShort, save);
  if (!canSpell(w, pond.letters) || !isWord(w.toLowerCase())) return (PondRefusal.notAWord, save);
  if (save.kept.contains(w)) return (PondRefusal.alreadyKept, save);
  return (null, save.copyWith(word: '', kept: [...save.kept, w]));
}

/// "Another pond with Mr. W": a pond other than today's, in progress. [save]
/// uses `day` as the pond's index in the list.
class ExtraPond {
  const ExtraPond({required this.id, required this.save, required this.mrW});
  final String id;
  final PondSave save;

  /// Mr. W's three words, chosen when the pond is dealt.
  final List<String> mrW;

  ExtraPond copyWith({PondSave? save}) => ExtraPond(id: id, save: save ?? this.save, mrW: mrW);

  Map<String, dynamic> toJson() => {'id': id, 'save': save.toJson(), 'mrW': mrW};

  static ExtraPond? fromJson(Object? j) {
    if (j is! Map) return null;
    final save = PondSave.fromJson(j['save']);
    final id = j['id'];
    final mrW = j['mrW'];
    if (save == null || id is! String || mrW is! List) return null;
    return ExtraPond(id: id, save: save, mrW: [for (final w in mrW) if (w is String) w]);
  }
}
