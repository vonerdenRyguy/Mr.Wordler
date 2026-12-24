import 'dart:math';

import '../components/bananagramsTiles.dart';
import '../game/balanced_draw.dart';
import '../settings/word_level.dart';

// Tug of Words (spec-25b): a friendly race. Two seats get the same 7 letters
// and each has a countdown to spell as many words as they can; every word
// pulls a rope. The second one to play sees the first one's pulls arrive at
// the moments they happened (a replay), so it feels live without both being
// there. Whoever pulled more wins. Pure rules, no widgets and no saving.

/// Letters both seats get.
const int kTugHand = 7;

/// The rope's end squares from the middle.
const int kTugGoal = 4;

/// Seconds in a round: more time for the younger levels.
int tugSecondsFor(WordLevel level) => switch (level) {
      WordLevel.sprout => 90,
      WordLevel.explorer => 90,
      WordLevel.wordsmith => 60,
    };

/// The word length that pulls 2 (the head start by word level).
int normalLengthFor(WordLevel level) => switch (level) {
      WordLevel.sprout => 3,
      WordLevel.explorer => 3,
      WordLevel.wordsmith => 5,
    };

/// How far a word of [length] letters pulls: shorter than your normal word 1,
/// your normal word 2, longer 3. Under 2 letters nothing.
int stepsFor(WordLevel level, int length) {
  if (length < 2) return 0;
  final normal = normalLengthFor(level);
  if (length < normal) return 1;
  return length == normal ? 2 : 3;
}

/// Where the marker sits for a lead of [difference] pulls: one square for
/// every 2 (a lead of 1 already moves it), stopping at the end squares.
int ropeSquares(int difference) =>
    (difference.sign * ((difference.abs() + 1) ~/ 2)).clamp(-kTugGoal, kTugGoal);

/// One side of the rope.
class TugSeat {
  const TugSeat({required this.id, required this.level, this.name = '', this.colorIndex = 0});

  /// A player of this phone, a family member's uid, or '' for Mr. W.
  final String id;
  final String name;
  final int colorIndex;

  /// The level when the match began.
  final WordLevel level;

  Map<String, Object> toJson() => {'id': id, 'name': name, 'color': colorIndex, 'level': level.name};

  factory TugSeat.fromJson(Map<String, dynamic> j) => TugSeat(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        colorIndex: j['color'] as int? ?? 0,
        level: wordLevelFromName(j['level'] as String?) ?? WordLevel.wordsmith,
      );
}

/// One word in a round: how many seconds in, the word, how far it pulled.
class TugPlay {
  const TugPlay(this.second, this.word, this.pulls);

  final int second;
  final String word;
  final int pulls;

  Map<String, Object> toJson() => {'t': second, 'w': word, 'n': pulls};
  factory TugPlay.fromJson(Map<String, dynamic> j) => TugPlay(j['t'] as int, j['w'] as String, j['n'] as int);

  @override
  bool operator ==(Object other) =>
      other is TugPlay && other.second == second && other.word == word && other.pulls == pulls;
  @override
  int get hashCode => Object.hash(second, word, pulls);
}

/// A match between seats 0 and 1. Seat 0 started it; [first] plays first.
class TugGame {
  const TugGame({
    required this.id,
    required this.seats,
    required this.letters,
    this.plays = const [<TugPlay>[], <TugPlay>[]],
    this.finished = const [false, false],
    this.first = 0,
    this.movedAt = 0,
  });

  final String id;
  final List<TugSeat> seats;

  /// The 7 letters both seats get.
  final List<String> letters;

  /// Each seat's words, in the order they were played.
  final List<List<TugPlay>> plays;

  /// Whether each seat's round is over.
  final List<bool> finished;

  /// Who plays first (0 or 1); the other one sees the replay.
  final int first;

  /// Last change, ms since 1970.
  final int movedAt;

  bool get done => finished[0] && finished[1];

  int totalOf(int seat) => plays[seat].fold(0, (sum, p) => sum + p.pulls);

  /// Pulls [seat] had made by [second] seconds into their round.
  int pullsAt(int seat, int second) =>
      plays[seat].fold(0, (sum, p) => p.second <= second ? sum + p.pulls : sum);

  /// The seat that pulled more; null while playing, or when it is dead even.
  int? get winner {
    if (!done) return null;
    final a = totalOf(0), b = totalOf(1);
    return a == b ? null : (a > b ? 0 : 1);
  }

  /// Whose round is next: the first player's, then the other's; null when
  /// both are over.
  int? get roundOf => !finished[first] ? first : (!finished[1 - first] ? 1 - first : null);

  /// Waiting on [seat] to play. A match you started and haven't played is
  /// not waiting on you; one where your partner has played, or has you play
  /// first, is.
  bool waiting(int seat) => roundOf == seat && !(seat == 0 && first == 0);

  int seatOf(String id) => seats.indexWhere((s) => s.id == id);

  List<String> wordsOf(int seat) => [for (final p in plays[seat]) p.word];

  /// [seat]'s countdown, in seconds.
  int clockFor(int seat) => tugSecondsFor(seats[seat].level);

  /// [seat]'s round over, with their words.
  TugGame withRound(int seat, List<TugPlay> words, {int? movedAt}) => TugGame(
        id: id,
        seats: seats,
        letters: letters,
        plays: [for (var s = 0; s < 2; s++) s == seat ? words : plays[s]],
        finished: [for (var s = 0; s < 2; s++) s == seat ? true : finished[s]],
        first: first,
        movedAt: movedAt ?? this.movedAt,
      );

  TugGame withTime(int movedAt) =>
      TugGame(id: id, seats: seats, letters: letters, plays: plays, finished: finished, first: first, movedAt: movedAt);

  Map<String, Object> toJson() => {
        'id': id,
        'seats': [for (final s in seats) s.toJson()],
        'letters': letters.join(),
        'plays': [
          for (final side in plays) [for (final p in side) p.toJson()]
        ],
        'finished': finished,
        'first': first,
        'movedAt': movedAt,
      };

  /// Throws for a match saved by the turn-based version.
  factory TugGame.fromJson(Map<String, dynamic> j) => TugGame(
        id: j['id'] as String,
        seats: [for (final s in j['seats'] as List) TugSeat.fromJson(s as Map<String, dynamic>)],
        letters: (j['letters'] as String).split(''),
        plays: [
          for (final side in j['plays'] as List)
            [for (final p in side as List) TugPlay.fromJson(p as Map<String, dynamic>)]
        ],
        finished: [for (final f in j['finished'] as List) f as bool],
        first: j['first'] as int? ?? 0,
        movedAt: j['movedAt'] as int? ?? 0,
      );
}

/// Why a word was refused (nothing changes; try as often as you like).
enum TugRefusal { notAWord, alreadyPlayed, notInHand }

/// What a hint knows: a [word] the letters can still make (null: none), what
/// it means, and where its first letter sits.
class TugHint {
  const TugHint({this.word, this.meaning, this.tile});
  final String? word;
  final String? meaning;
  final int? tile;
}

String _signature(String word) => String.fromCharCodes(word.codeUnits.toList()..sort());

/// The words a hand could spell, indexed once by their sorted letters, so
/// looking through a hand is a handful of lookups.
class TugWords {
  TugWords(Iterable<String> words) {
    for (final w in words) {
      final u = w.trim().toUpperCase();
      if (u.length < 2 || u.length > kTugHand || !_letters.hasMatch(u)) continue;
      (_bySignature[_signature(u)] ??= <String>{}).add(u);
    }
  }

  static final _letters = RegExp(r'^[A-Z]+$');
  final _bySignature = <String, Set<String>>{};

  bool isWord(String w) => _bySignature[_signature(w)]?.contains(w) ?? false;

  /// Every word that can be spelled from some of [hand].
  Set<String> from(List<String> hand) {
    final letters = [...hand]..sort();
    final out = <String>{};
    for (var mask = 1; mask < (1 << letters.length); mask++) {
      final key = StringBuffer();
      for (var i = 0; i < letters.length; i++) {
        if (mask & (1 << i) != 0) key.write(letters[i]);
      }
      final words = _bySignature[key.toString()];
      if (words != null) out.addAll(words);
    }
    return out;
  }

  Iterable<String> get all => [for (final set in _bySignature.values) ...set];
}

/// The rules: dealing, checking a word, hints and Mr. W's round.
class TugRules {
  TugRules(this.words, {this.everyday = const {}, this.meanings = const {}, this.hidden = const {}});

  final TugWords words;

  /// Everyday words, which Mr. W and the hint like best.
  final Set<String> everyday;

  /// Meanings keyed by lowercase word.
  final Map<String, String> meanings;

  /// Real words the game itself never says (not for kids), uppercase.
  final Set<String> hidden;

  /// [playable] without the [hidden] ones: what a hint or Mr. W may say.
  List<String> _sayable(List<String> letters, Set<String> used) => [
        for (final w in playable(letters, used))
          if (!hidden.contains(w)) w
      ];

  /// Words [letters] can make that aren't in [used].
  List<String> playable(List<String> letters, Set<String> used) => [
        for (final w in words.from(letters))
          if (!used.contains(w)) w
      ]..sort();

  /// A new match. [first] is who plays first (1: the partner starts).
  /// Every deal can make at least 10 words, 2 or more at each seat's normal
  /// length (best of 80 tries), so nobody has a dull round.
  TugGame deal(String id, List<TugSeat> seats, Random random, {int first = 0, int now = 0}) {
    List<String>? best;
    var bestScore = -1;
    for (var attempt = 0; attempt < 80; attempt++) {
      final bag = [
        for (final e in LetterGenerator.letterCounts.entries)
          for (var i = 0; i < e.value; i++) e.key
      ];
      final slots = List<String?>.filled(kTugHand, null);
      for (var i = 0; i < slots.length; i++) {
        slots[i] = drawBalanced(bag, slots, random);
      }
      final letters = slots.cast<String>().toList();
      final can = words.from(letters);
      if (can.isEmpty) continue;
      var score = min(can.length, 10);
      for (final s in seats) {
        score += min(2, can.where((w) => w.length == normalLengthFor(s.level)).length) * 5;
      }
      if (score > bestScore) {
        best = letters;
        bestScore = score;
      }
      if (score >= 10 + 5 * 2 * seats.length) break;
    }
    return TugGame(id: id, seats: seats, letters: best ?? _force(random), first: first, movedAt: now);
  }

  // Next to impossible: no draw made a word. Use a word's letters.
  List<String> _force(Random random) {
    final all = words.all.toList()..sort();
    final w = all.isEmpty ? 'AT' : all[random.nextInt(all.length)];
    return [...w.split(''), for (var i = w.length; i < kTugHand; i++) 'E'];
  }

  /// A new match against Mr. W: his round is played already, and shows on
  /// the rope as a replay while you play.
  TugGame dealWithMrW(String id, List<TugSeat> seats, Random random, {int now = 0}) {
    final game = deal(id, seats, random, now: now);
    return game.withRound(1, mrWRound(game.letters, seats[1].level, random));
  }

  /// Why [word] doesn't count in a round where [sofar] has been played, or null.
  TugRefusal? refuse(List<String> letters, List<TugPlay> sofar, String word) {
    final left = [...letters];
    for (final l in word.split('')) {
      if (!left.remove(l)) return TugRefusal.notInHand;
    }
    if (word.length < 2 || !words.isWord(word)) return TugRefusal.notAWord;
    if (sofar.any((p) => p.word == word)) return TugRefusal.alreadyPlayed;
    return null;
  }

  /// A hint from your own letters: a word at your normal length (a shorter
  /// one if there is none, then any), preferring everyday words whose meaning
  /// doesn't give the word away. The same letters and words played always
  /// get the same word, so a second tap stays on it.
  TugHint hint(List<String> letters, Set<String> used, WordLevel level) {
    final can = _sayable(letters, used);
    if (can.isEmpty) return const TugHint();
    final normal = normalLengthFor(level);
    var pool = [
      for (final w in can)
        if (w.length == normal) w
    ];
    if (pool.isEmpty) {
      final shorter = [
        for (final w in can)
          if (w.length < normal) w
      ];
      final from = shorter.isNotEmpty ? shorter : can;
      final length = shorter.isNotEmpty ? from.map((w) => w.length).reduce(max) : from.map((w) => w.length).reduce(min);
      pool = [
        for (final w in from)
          if (w.length == length) w
      ];
    }
    String? meaningOf(String w) {
      final lower = w.toLowerCase();
      final m = meanings[lower];
      // A two-letter word only gives itself away as a whole word ("at", not
      // "ate"); a longer one at the start of a word too ("sunlight").
      final given = RegExp(lower.length > 2 ? '\\b$lower' : '\\b$lower\\b', caseSensitive: false);
      if (m == null || given.hasMatch(m)) return null;
      return m;
    }

    final explained = [
      for (final w in pool)
        if (meaningOf(w) != null) w
    ];
    final liked = [
      for (final w in explained)
        if (everyday.contains(w)) w
    ];
    final from = liked.isNotEmpty ? liked : (explained.isNotEmpty ? explained : pool);
    final word = from[letters.join().codeUnits.fold<int>(0, (a, b) => a * 31 + b & 0x3fffffff) % from.length];
    return TugHint(word: word, meaning: meaningOf(word), tile: letters.indexOf(word[0]));
  }

  /// Mr. W's round: gentle. About one word every 8 seconds (10 for Sprout and
  /// Explorer), one pull 3 times in 5 and two otherwise (3 in 4 and 1 in 4
  /// for the young), never three, with everyday words when he can. He is a
  /// little slower than a keen player, so a child can win.
  List<TugPlay> mrWRound(List<String> letters, WordLevel level, Random random) {
    final total = tugSecondsFor(level);
    final young = level == WordLevel.sprout || level == WordLevel.explorer;
    final gap = young ? 10 : 8;
    final used = <String>{};
    final out = <TugPlay>[];
    var second = gap ~/ 2 + random.nextInt(3);
    while (second < total) {
      final one = random.nextInt(young ? 4 : 5) < 3;
      final can = _sayable(letters, used);
      String? pick;
      var pulls = 0;
      for (final steps in one ? const [1, 2] : const [2, 1]) {
        final fits = [
          for (final w in can)
            if (stepsFor(level, w.length) == steps) w
        ];
        if (fits.isEmpty) continue;
        final liked = [
          for (final w in fits)
            if (everyday.contains(w)) w
        ];
        final from = liked.isNotEmpty ? liked : fits;
        pick = from[random.nextInt(from.length)];
        pulls = steps;
        break;
      }
      if (pick == null) break;
      used.add(pick);
      out.add(TugPlay(second, pick, pulls));
      second += gap + random.nextInt(3) - 1;
    }
    return out;
  }
}
