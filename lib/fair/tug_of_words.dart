import 'dart:math';

import '../components/bananagramsTiles.dart';
import '../game/balanced_draw.dart';
import '../settings/word_level.dart';

// Tug of Words (spec-25): a friendly match. Two seats take turns spelling a
// word from their own seven letters; each word pulls a marker along a rope of
// nine squares toward the one who played it. No timers, nothing taken away.
// Pure rules, no widgets and no saving.

/// Letters in each hand.
const int kTugHand = 7;

/// This many steps from the middle wins at once.
const int kTugGoal = 4;

/// Turns in a match (6 each).
const int kTugTurns = 12;

/// The word length that pulls 2 steps at [level] (the head start).
int normalLengthFor(WordLevel level) => switch (level) {
      WordLevel.sprout => 3,
      WordLevel.explorer => 3,
      WordLevel.builder => 4,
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

/// One turn: a word and how far it pulled, or new letters (no word).
class TugMove {
  const TugMove(this.seat, [this.word, this.steps = 0]);

  final int seat;
  final String? word;
  final int steps;

  bool get newLetters => word == null;

  Map<String, Object> toJson() => {'s': seat, 'w': word ?? '', 'n': steps};

  factory TugMove.fromJson(Map<String, dynamic> j) {
    final word = j['w'] as String? ?? '';
    return TugMove(j['s'] as int, word.isEmpty ? null : word, j['n'] as int? ?? 0);
  }

  @override
  bool operator ==(Object other) =>
      other is TugMove && other.seat == seat && other.word == word && other.steps == steps;
  @override
  int get hashCode => Object.hash(seat, word, steps);
}

/// A match between seats 0 and 1. Seat 0 started it; [turn] says who pulls.
class TugGame {
  const TugGame({
    required this.id,
    required this.seats,
    required this.hands,
    this.marker = 0,
    this.turn = 0,
    this.moves = const [],
    this.movedAt = 0,
  });

  final String id;
  final List<TugSeat> seats;
  final List<List<String>> hands;

  /// -4..4: above zero is toward seat 0, below toward seat 1.
  final int marker;

  /// Whose turn it is (0 or 1).
  final int turn;
  final List<TugMove> moves;

  /// Last change, ms since 1970.
  final int movedAt;

  int get turnsPlayed => moves.length;
  bool get done => marker.abs() >= kTugGoal || turnsPlayed >= kTugTurns;

  /// The seat that won; null while playing, or when it ended dead even.
  int? get winner => !done || marker == 0 ? null : (marker > 0 ? 0 : 1);

  int seatOf(String id) => seats.indexWhere((s) => s.id == id);

  /// Where the marker is for [seat]: above zero is toward them.
  int markerFor(int seat) => seat == 0 ? marker : -marker;

  /// Every word played in this match, by either seat.
  Set<String> get played => {
        for (final m in moves)
          if (m.word != null) m.word!
      };

  List<String> wordsOf(int seat) => [
        for (final m in moves)
          if (m.seat == seat && m.word != null) m.word!
      ];

  /// Waiting on [seat] to play. A match you started and haven't touched isn't
  /// waiting on you; one where your partner has you pull first is.
  bool turnIsWaiting(int seat) => !done && turn == seat && (moves.isNotEmpty || seat != 0);

  TugGame copyWith({List<List<String>>? hands, int? marker, int? turn, List<TugMove>? moves, int? movedAt}) => TugGame(
        id: id,
        seats: seats,
        hands: hands ?? this.hands,
        marker: marker ?? this.marker,
        turn: turn ?? this.turn,
        moves: moves ?? this.moves,
        movedAt: movedAt ?? this.movedAt,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'seats': [for (final s in seats) s.toJson()],
        'hands': [for (final h in hands) h.join()],
        'marker': marker,
        'turn': turn,
        'moves': [for (final m in moves) m.toJson()],
        'movedAt': movedAt,
      };

  factory TugGame.fromJson(Map<String, dynamic> j) => TugGame(
        id: j['id'] as String,
        seats: [for (final s in j['seats'] as List) TugSeat.fromJson(s as Map<String, dynamic>)],
        hands: [for (final h in j['hands'] as List) (h as String).split('')],
        marker: j['marker'] as int? ?? 0,
        turn: j['turn'] as int? ?? 0,
        moves: [for (final m in (j['moves'] as List? ?? const [])) TugMove.fromJson(m as Map<String, dynamic>)],
        movedAt: j['movedAt'] as int? ?? 0,
      );
}

/// Why a word was refused (nothing changes; try as often as you like).
enum TugRefusal { notAWord, alreadyPlayed, notInHand, done }

/// What a hint knows: a [word] the hand can make (null: none, so take new
/// letters), what it means, and where its first letter sits in the hand.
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
}

/// The rules: dealing, playing a word, new letters, hints and Mr. W.
class TugRules {
  TugRules(this.words, {this.everyday = const {}, this.meanings = const {}});

  final TugWords words;

  /// Everyday words, which Mr. W and the hint like best.
  final Set<String> everyday;

  /// Meanings keyed by lowercase word.
  final Map<String, String> meanings;

  /// Words [hand] can make that haven't been played.
  List<String> playable(List<String> hand, Set<String> used) => [
        for (final w in words.from(hand))
          if (!used.contains(w)) w
      ]..sort();

  /// A new match. [firstTurn] is 1 when the partner pulls first.
  TugGame deal(String id, List<TugSeat> seats, Random random, {int firstTurn = 0, int now = 0}) => TugGame(
        id: id,
        seats: seats,
        hands: [
          for (final s in seats) fill(List<String?>.filled(kTugHand, null), s.level, const {}, random),
        ],
        turn: firstTurn,
        movedAt: now,
      );

  /// Draws letters into the empty places of [hand]. Draws them again (up to
  /// 40 tries, keeping the best) until the hand can make an unused word of
  /// the level's normal length; it can always make at least one unused word.
  List<String> fill(List<String?> hand, WordLevel level, Set<String> used, Random random) {
    final normal = normalLengthFor(level);
    List<String>? best;
    var bestScore = -1;
    for (var attempt = 0; attempt < 400; attempt++) {
      if (attempt >= 40 && best != null) break;
      final slots = [...hand];
      // The village's letter mix, less the letters kept.
      final bag = [
        for (final e in LetterGenerator.letterCounts.entries)
          for (var i = 0; i < e.value; i++) e.key
      ];
      for (final l in hand.whereType<String>()) {
        bag.remove(l);
      }
      for (var i = 0; i < slots.length; i++) {
        if (slots[i] == null) slots[i] = drawBalanced(bag, slots, random);
      }
      final drawn = slots.cast<String>().toList();
      final can = playable(drawn, used);
      if (can.isEmpty) continue;
      if (can.any((w) => w.length == normal)) return drawn;
      final longest = can.map((w) => min(w.length, normal)).reduce((a, b) => a > b ? a : b);
      final score = longest * 10000 + can.length;
      if (score > bestScore) {
        best = drawn;
        bestScore = score;
      }
    }
    return best ?? _force(hand, used, random);
  }

  // Next to impossible: no draw made a word. Put an unused word's letters in.
  List<String> _force(List<String?> hand, Set<String> used, Random random) {
    final slots = [...hand];
    final free = [
      for (var i = 0; i < slots.length; i++)
        if (slots[i] == null) i
    ];
    final fits = [
      for (final list in words._bySignature.values)
        for (final w in list)
          if (!used.contains(w) && w.length <= free.length) w
    ];
    if (fits.isNotEmpty) {
      final w = fits[random.nextInt(fits.length)];
      for (var i = 0; i < w.length; i++) {
        slots[free[i]] = w[i];
      }
    }
    return [for (final l in slots) l ?? 'E'];
  }

  /// Plays [word] for whoever's turn it is: the new game, or why not. [tiles]
  /// are the places in the hand the letters were taken from, if they matter.
  ({TugGame? game, TugRefusal? refused}) play(TugGame g, String word, Random random, {List<int>? tiles}) {
    if (g.done) return (game: null, refused: TugRefusal.done);
    final hand = g.hands[g.turn];
    final places = <int>[];
    for (var i = 0; i < word.length; i++) {
      final asked = tiles != null && i < tiles.length ? tiles[i] : -1;
      var at = asked >= 0 && asked < hand.length && hand[asked] == word[i] && !places.contains(asked) ? asked : -1;
      for (var j = 0; at < 0 && j < hand.length; j++) {
        if (hand[j] == word[i] && !places.contains(j)) at = j;
      }
      if (at < 0) return (game: null, refused: TugRefusal.notInHand);
      places.add(at);
    }
    if (word.length < 2 || !words.isWord(word)) return (game: null, refused: TugRefusal.notAWord);
    if (g.played.contains(word)) return (game: null, refused: TugRefusal.alreadyPlayed);
    final seat = g.turn;
    final level = g.seats[seat].level;
    final steps = stepsFor(level, word.length);
    final left = <String?>[for (var i = 0; i < hand.length; i++) places.contains(i) ? null : hand[i]];
    final next = fill(left, level, {...g.played, word}, random);
    return (
      game: g.copyWith(
        hands: [if (seat == 0) next else g.hands[0], if (seat == 1) next else g.hands[1]],
        marker: (g.marker + (seat == 0 ? steps : -steps)).clamp(-kTugGoal, kTugGoal),
        turn: 1 - seat,
        moves: [...g.moves, TugMove(seat, word, steps)],
      ),
      refused: null,
    );
  }

  /// Swaps all seven letters; the turn passes without a pull. Null once done.
  TugGame? newLetters(TugGame g, Random random) {
    if (g.done) return null;
    final seat = g.turn;
    final next = fill(List<String?>.filled(kTugHand, null), g.seats[seat].level, g.played, random);
    return g.copyWith(
      hands: [if (seat == 0) next else g.hands[0], if (seat == 1) next else g.hands[1]],
      turn: 1 - seat,
      moves: [...g.moves, TugMove(seat)],
    );
  }

  /// A hint for the seat to play, from its own letters only: a word at its
  /// normal length (a shorter one if there is none, then any), preferring
  /// everyday words whose meaning doesn't give the word away. The same hand
  /// always gets the same word, so a second tap stays on it.
  TugHint hint(TugGame g) {
    final hand = g.hands[g.turn];
    final can = playable(hand, g.played);
    if (g.done || can.isEmpty) return const TugHint();
    final normal = normalLengthFor(g.seats[g.turn].level);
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
    final word = from[hand.join().codeUnits.fold<int>(0, (a, b) => a * 31 + b & 0x3fffffff) % from.length];
    return TugHint(word: word, meaning: meaningOf(word), tile: hand.indexOf(word[0]));
  }

  /// Mr. W's turn (or his help with a partner's): gentle. He pulls 1 step 3
  /// times in 5 and 2 steps otherwise (Sprout and Explorer: 3 in 4 and 1 in
  /// 4), never 3, with everyday words when he can. No such word: new letters.
  TugGame mrWMove(TugGame g, Random random) {
    if (g.done) return g;
    final level = g.seats[g.turn].level;
    final young = level == WordLevel.sprout || level == WordLevel.explorer;
    final two = random.nextInt(young ? 4 : 5) < (young ? 1 : 2);
    final can = playable(g.hands[g.turn], g.played);
    for (final steps in two ? const [2, 1] : const [1, 2]) {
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
      return play(g, from[random.nextInt(from.length)], random).game!;
    }
    return newLetters(g, random)!;
  }
}
