// spec-29: Big Balloon, the family's week-long word chain. Pure rules, no
// Flutter. Each link is a word (3-8 letters) that starts with the last letter of
// the word before; every link adds sandbags (1, or 2 for the week's theme) and
// the balloon lifts off when the sandbags reach the goal. Nothing is lost at
// the end of a week: an unfinished balloon carries over.

import 'dart:convert';
import 'dart:math';

import '../villagers/topic_words.dart';

/// Letters in a hand, not counting the start letter that is already in place.
const int kBalloonHandSize = 8;

/// Shortest and longest word a link can be.
const int kBalloonMinLetters = 3;
const int kBalloonMaxLetters = 8;

/// A hand must let you make at least this many everyday words.
const int kBalloonMinWords = 3;

/// A deal is tried again up to this many times to reach [kBalloonMinWords].
const int kBalloonDealTries = 7;

/// Sandbags to fill per person in the family, and the smallest goal.
const int kBalloonBagsPerPerson = 4;
const int kBalloonMinGoal = 8;

/// Coins each person who added a link gets at lift-off.
const int kBalloonCoins = 15;

/// The "who" of the first word, which the game chose.
const String kBalloonGame = 'game';

/// Mr. W's seat when you play alone.
const String kBalloonMrW = 'mrw';

/// Mr. W adds a theme word this often, when one fits.
const double kMrWThemeChance = 0.5;

const String _kHardEnds = 'XJQVZ';

/// Letters dealt to fill a hand, roughly as common as in English words (a bag,
/// so a letter can repeat).
const String kBalloonMix =
    'AAAAAAAAABBCCCDDDDEEEEEEEEEEEEFFGGGHHIIIIIIIIIJKLLLLMMNNNNNNOOOOOOOOPPQRRRRRRSSSSSTTTTTTUUUUVVWWXYYZ';

const String _kVowels = 'AEIOU';

// ---------------------------------------------------------------------------
// Weeks and themes

/// The Monday of [now]'s UTC week, as `YYYY-MM-DD`: a week runs Monday to Sunday.
String weekKeyOf(DateTime now) {
  final d = now;
  final monday = DateTime.utc(d.year, d.month, d.day)
      .subtract(Duration(days: d.weekday - DateTime.monday));
  return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
}

DateTime _dateOfKey(String key) {
  final p = key.split('-').map(int.parse).toList();
  return DateTime.utc(p[0], p[1], p[2]);
}

/// The week of 2026-11-30 (the first one of Big Balloon) is animals; then the
/// villagers' eight topics in turn, the same for everyone.
final DateTime _kFirstWeek = DateTime.utc(2026, 11, 30);

Topic themeFor(String weekKey) {
  final weeks = _dateOfKey(weekKey).difference(_kFirstWeek).inDays ~/ 7;
  return kTopics[((weeks % kTopics.length) + kTopics.length) % kTopics.length];
}

/// 4 sandbags for each person in the family, at least 8.
int goalFor(int people) =>
    _kTestGoal > 0 ? _kTestGoal : max(kBalloonMinGoal, people * kBalloonBagsPerPerson);

/// `--dart-define=BALLOON_TEST_GOAL=n` makes every balloon's goal [n] (a test
/// build, so a balloon can be lifted off in a minute).
const int _kTestGoal = int.fromEnvironment('BALLOON_TEST_GOAL');

/// 2 sandbags for a word of the week's theme, 1 for any other word.
int bagsFor(String word, Topic theme) => theme.hasWord(word) ? 2 : 1;

// ---------------------------------------------------------------------------
// The words a balloon deals from

/// The everyday words (with a meaning), by start letter. Players may add any
/// real word; these are what hands are made from and what Hint and Mr. W offer.
class BalloonWords {
  BalloonWords(Iterable<String> everyday) {
    for (final w in everyday) {
      final up = w.toUpperCase();
      if (up.length < kBalloonMinLetters || up.length > kBalloonMaxLetters) {
        continue;
      }
      if (_everyday.add(up)) (_byStart[up[0]] ??= []).add(up);
    }
  }

  final Set<String> _everyday = {};
  final Map<String, List<String>> _byStart = {};

  Set<String> get everyday => _everyday;

  List<String> startingWith(String letter) =>
      _byStart[letter.toUpperCase()] ?? const [];

  bool isEveryday(String word) => _everyday.contains(word.toUpperCase());
}

// ---------------------------------------------------------------------------
// The balloon

class BalloonLink {
  const BalloonLink(
      {required this.word,
      required this.by,
      required this.day,
      required this.bags});

  final String word;
  final String by;

  /// The UTC day (`YYYY-MM-DD`) it was added; one link a day per person.
  final String day;
  final int bags;

  Map<String, dynamic> toJson() =>
      {'word': word, 'by': by, 'day': day, 'bags': bags};

  static BalloonLink fromJson(Map<String, dynamic> j) => BalloonLink(
        word: j['word'] as String,
        by: j['by'] as String,
        day: j['day'] as String,
        bags: (j['bags'] as num).toInt(),
      );
}

class Balloon {
  const Balloon({
    required this.id,
    required this.number,
    required this.weekKey,
    required this.theme,
    required this.goal,
    required this.links,
    this.carried = 0,
    this.done = false,
    this.prev,
  });

  /// `b1`, `b2`...: the balloon's own id (the family's number of balloons so far).
  final String id;
  final int number;
  final String weekKey;

  /// A topic id (`animals`...).
  final String theme;
  final int goal;
  final List<BalloonLink> links;

  /// Weeks this balloon has carried over unfinished.
  final int carried;
  final bool done;

  /// The balloon that lifted off just before this one (its chain and who
  /// added to it), kept so everyone can still see their lift-off moment.
  final Balloon? prev;

  Topic get topic => topicById(theme);

  int get bags => links.fold(0, (a, l) => a + l.bags);
  String get lastWord => links.last.word;

  /// The letter the next word starts with.
  String get startLetter => lastWord[lastWord.length - 1];

  Set<String> get usedWords => {for (final l in links) l.word};

  bool hasAddedOn(String who, String day) =>
      links.any((l) => l.by == who && l.day == day);

  /// Everyone who added a link (not the game's first word, not Mr. W).
  Set<String> get people => {
        for (final l in links)
          if (l.by != kBalloonGame && l.by != kBalloonMrW) l.by
      };

  Balloon copyWith(
          {String? weekKey,
          String? theme,
          int? goal,
          List<BalloonLink>? links,
          int? carried,
          bool? done}) =>
      Balloon(
        id: id,
        number: number,
        weekKey: weekKey ?? this.weekKey,
        theme: theme ?? this.theme,
        goal: goal ?? this.goal,
        links: links ?? this.links,
        carried: carried ?? this.carried,
        done: done ?? this.done,
        prev: prev,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'weekKey': weekKey,
        'theme': theme,
        'goal': goal,
        'links': [for (final l in links) l.toJson()],
        'carried': carried,
        'done': done,
        if (prev != null) 'prev': prev!.toJson(),
      };

  static Balloon fromJson(Map<String, dynamic> j) => Balloon(
        id: j['id'] as String,
        number: (j['number'] as num).toInt(),
        weekKey: j['weekKey'] as String,
        theme: j['theme'] as String,
        goal: (j['goal'] as num).toInt(),
        links: [
          for (final l in (j['links'] as List))
            BalloonLink.fromJson(Map<String, dynamic>.from(l as Map))
        ],
        carried: (j['carried'] as num?)?.toInt() ?? 0,
        done: j['done'] as bool? ?? false,
        prev: j['prev'] is Map
            ? fromJson(Map<String, dynamic>.from(j['prev'] as Map))
            : null,
      );

  static Balloon? tryParse(String? text) {
    if (text == null) return null;
    try {
      final b = fromJson(Map<String, dynamic>.from(jsonDecode(text) as Map));
      return b.links.isEmpty ? null : b;
    } catch (_) {
      return null;
    }
  }
}

/// Whether [who] already added a link today: to this balloon, or to the one
/// that just lifted off (a new balloon doesn't give a second link the same day).
bool addedToday(Balloon b, String who, String day) => b.hasAddedOn(who, day) || (b.prev?.hasAddedOn(who, day) ?? false);

enum BalloonRefusal {
  notAWord,
  wrongLength,
  wrongStart,
  usedThisBalloon,
  addedToday,
  finished
}

class BalloonAdd {
  const BalloonAdd._(this.balloon, this.refusal, this.liftedOff);
  const BalloonAdd.ok(Balloon b, {bool liftedOff = false})
      : this._(b, null, liftedOff);
  const BalloonAdd.refused(BalloonRefusal r) : this._(null, r, false);

  final Balloon? balloon;
  final BalloonRefusal? refusal;

  /// This link filled the last sandbag.
  final bool liftedOff;

  bool get ok => balloon != null;
}

/// Adds [word] by [who] on [day] (a UTC day key), or says why not. The old
/// balloon is never changed. [isWord] is the dictionary.
BalloonAdd addLink(Balloon b, String word, String who, String day,
    {required bool Function(String) isWord}) {
  if (b.done) return const BalloonAdd.refused(BalloonRefusal.finished);
  final w = word.toUpperCase();
  if (w.length < kBalloonMinLetters || w.length > kBalloonMaxLetters) {
    return const BalloonAdd.refused(BalloonRefusal.wrongLength);
  }
  if (w[0] != b.startLetter) {
    return const BalloonAdd.refused(BalloonRefusal.wrongStart);
  }
  if (b.usedWords.contains(w)) {
    return const BalloonAdd.refused(BalloonRefusal.usedThisBalloon);
  }
  if (addedToday(b, who, day)) {
    return const BalloonAdd.refused(BalloonRefusal.addedToday);
  }
  if (!isWord(w)) return const BalloonAdd.refused(BalloonRefusal.notAWord);
  final links = [
    ...b.links,
    BalloonLink(word: w, by: who, day: day, bags: bagsFor(w, b.topic))
  ];
  final total = links.fold(0, (a, l) => a + l.bags);
  final lifted = total >= b.goal;
  return BalloonAdd.ok(b.copyWith(links: links, done: lifted),
      liftedOff: lifted);
}

/// A new balloon for the week: the game's first word from the theme list
/// (never one that ends on a hard letter), no sandbags yet. [idStart] tells
/// balloons apart that you fly alone, on this phone and online, so each pays.
Balloon newBalloon({
  required int number,
  required String weekKey,
  required int people,
  required Random rng,
  required BalloonWords words,
  String day = '',
  Balloon? prev,
  String idStart = 'b',
}) {
  final theme = themeFor(weekKey);
  final pool = [
    for (final w in theme.words)
      if (w.length >= kBalloonMinLetters &&
          w.length <= 6 &&
          words.isEveryday(w) &&
          !_kHardEnds.contains(w[w.length - 1]))
        w
  ];
  final all = pool.isNotEmpty
      ? pool
      : [
          for (final w in words.everyday)
            if (!_kHardEnds.contains(w[w.length - 1]) && w.length <= 6) w
        ]
    ..sort();
  final first = all[rng.nextInt(all.length)];
  return Balloon(
    id: '$idStart$number',
    number: number,
    weekKey: weekKey,
    theme: theme.id,
    goal: goalFor(people),
    links: [
      BalloonLink(
          word: first,
          by: kBalloonGame,
          day: day.isEmpty ? weekKey : day,
          bags: 0)
    ],
    prev: prev == null
        ? null
        : Balloon(
            id: prev.id,
            number: prev.number,
            weekKey: prev.weekKey,
            theme: prev.theme,
            goal: prev.goal,
            links: prev.links,
            carried: prev.carried,
            done: prev.done,
          ),
  );
}

/// A new week for an unfinished balloon: every link and sandbag carries over,
/// with the new week's theme and goal. A balloon that already lifted off, or
/// already belongs to this week, is returned as it is.
Balloon rollWeek(Balloon b, String weekKey, {required int people}) {
  if (b.done || b.weekKey == weekKey) return b;
  return b.copyWith(
      weekKey: weekKey,
      theme: themeFor(weekKey).id,
      goal: goalFor(people),
      carried: b.carried + 1);
}

/// Who gets the lift-off coins: everyone who added a link to this balloon.
Set<String> liftOffPayees(Balloon b) => b.done ? b.people : const {};

// ---------------------------------------------------------------------------
// Hands

class BalloonHand {
  const BalloonHand(this.letters, this.start, this.playable);

  /// The tiles on offer (not counting the start letter).
  final List<String> letters;
  final String start;

  /// Everyday words that fit, theme words first.
  final List<String> playable;
}

bool _fits(String word, List<String> letters) {
  final left = [...letters];
  for (var i = 1; i < word.length; i++) {
    final at = left.indexOf(word[i]);
    if (at < 0) return false;
    left.removeAt(at);
  }
  return true;
}

/// Everyday words starting with [balloon]'s start letter that [letters] can
/// spell (the start letter is already in place), not used yet, theme first.
List<String> playableWords(
    Balloon balloon, List<String> letters, BalloonWords words) {
  final used = balloon.usedWords;
  final out = [
    for (final w in words.startingWith(balloon.startLetter))
      if (!used.contains(w) && _fits(w, letters)) w
  ];
  final theme = balloon.topic;
  out.sort((a, b) {
    final ta = theme.hasWord(a) ? 0 : 1, tb = theme.hasWord(b) ? 0 : 1;
    return ta != tb ? ta - tb : a.compareTo(b);
  });
  return out;
}

/// The letters of [word] (after its first) that [hand] does not already cover.
List<String> _missing(String word, List<String> hand) {
  final left = [...hand];
  final out = <String>[];
  for (var i = 1; i < word.length; i++) {
    final at = left.indexOf(word[i]);
    if (at < 0) {
      out.add(word[i]);
    } else {
      left.removeAt(at);
    }
  }
  return out;
}

String _drawLetter(Random rng, List<String> hand) {
  final vowels = hand.where(_kVowels.contains).length;
  for (var i = 0; i < 12; i++) {
    final c = kBalloonMix[rng.nextInt(kBalloonMix.length)];
    // Keep the hand playable: 2 to 4 vowels, and no more than 2 of a hard letter.
    if (vowels < 2 && !_kVowels.contains(c) && i < 8) continue;
    if (vowels >= 4 && _kVowels.contains(c) && i < 8) continue;
    if ('JQXZ'.contains(c) && hand.contains(c)) continue;
    return c;
  }
  return kBalloonMix[rng.nextInt(kBalloonMix.length)];
}

/// Deals [kBalloonHandSize] letters. When a theme word starts with the start
/// letter its letters are put in the hand (else an everyday word's), the rest
/// is dealt from the letter mix, and the deal is repeated (at most
/// [kBalloonDealTries] times) until [kBalloonMinWords] or more words fit.
BalloonHand dealFor(Balloon balloon, Random rng, BalloonWords words,
    {int tries = kBalloonDealTries}) {
  final start = balloon.startLetter;
  final used = balloon.usedWords;
  final theme = balloon.topic;
  bool roomFor(String w) => w.length - 1 <= kBalloonHandSize;
  final candidates = [
    for (final w in words.startingWith(start))
      if (!used.contains(w) && roomFor(w)) w
  ];
  final themed = [
    for (final w in candidates)
      if (theme.hasWord(w)) w
  ];
  BalloonHand? best;
  for (var t = 0; t < tries; t++) {
    final hand = <String>[];
    void seed(String w) => hand.addAll(w.substring(1).split(''));
    if (themed.isNotEmpty) {
      seed(themed[rng.nextInt(themed.length)]);
    } else if (candidates.isNotEmpty) {
      final short = [
        for (final w in candidates)
          if (w.length <= 6) w
      ];
      final pool = short.isNotEmpty ? short : candidates;
      seed(pool[rng.nextInt(pool.length)]);
    }
    // Not enough words yet? Put in letters for another word that needs few
    // new ones (this is what keeps a hard start letter like X or I playable).
    final order = [...candidates]..shuffle(rng);
    var extra = 0;
    while (extra < 4 &&
        playableWords(
                    balloon,
                    [
                      ...hand,
                      ...List.filled(kBalloonHandSize - hand.length, '?')
                    ],
                    words)
                .length <
            kBalloonMinWords * 2) {
      String? pick;
      List<String> pickNeeds = const [];
      for (final w in order) {
        final needs = _missing(w, hand);
        if (needs.isEmpty || hand.length + needs.length > kBalloonHandSize) {
          continue;
        }
        if (pick == null || needs.length < pickNeeds.length) {
          pick = w;
          pickNeeds = needs;
        }
      }
      if (pick == null) break;
      hand.addAll(pickNeeds);
      extra++;
    }
    while (hand.length < kBalloonHandSize) {
      hand.add(_drawLetter(rng, hand));
    }
    hand.shuffle(rng);
    final fit = playableWords(balloon, hand, words);
    final candidate = BalloonHand(hand, start, fit);
    if (best == null || fit.length > best.playable.length) best = candidate;
    if (fit.length >= kBalloonMinWords) break;
  }
  return best!;
}

// ---------------------------------------------------------------------------
// Hint and Mr. W

/// A word the player could make: a theme word if there is one, else the
/// longest everyday word that fits (ties by the alphabet).
String? hintWord(Balloon balloon, List<String> letters, BalloonWords words) {
  final fit = playableWords(balloon, letters, words);
  if (fit.isEmpty) return null;
  final theme = [
    for (final w in fit)
      if (balloon.topic.hasWord(w)) w
  ];
  if (theme.isNotEmpty) return theme.first;
  fit.sort(
      (a, b) => a.length != b.length ? b.length - a.length : a.compareTo(b));
  return fit.first;
}

/// The letter that comes next when [typed] (after the start letter) is a
/// beginning of [word]; the first letter after the start when nothing is typed.
String? nextLetterOf(String word, String typed) {
  final upTyped = typed.toUpperCase();
  final full = word.toUpperCase();
  if (!full.startsWith(upTyped)) return null;
  if (upTyped.length >= full.length) return null;
  return full[upTyped.length];
}

/// Mr. W's link: an everyday word (a theme word half the time when one fits),
/// not used, preferring an easy letter to end on. Null when nothing fits.
String? mrWLink(Balloon balloon, Random rng, BalloonWords words) {
  final used = balloon.usedWords;
  final all = [
    for (final w in words.startingWith(balloon.startLetter))
      if (!used.contains(w)) w
  ];
  if (all.isEmpty) return null;
  final easy = [
    for (final w in all)
      if (!_kHardEnds.contains(w[w.length - 1])) w
  ];
  final base = easy.isNotEmpty ? easy : all;
  final themed = [
    for (final w in base)
      if (balloon.topic.hasWord(w)) w
  ];
  final pool =
      themed.isNotEmpty && rng.nextDouble() < kMrWThemeChance ? themed : base;
  return pool[rng.nextInt(pool.length)];
}
