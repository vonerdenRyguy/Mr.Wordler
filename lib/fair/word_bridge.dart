import 'dart:math';

import '../settings/word_level.dart';

// Word Bridge (spec-21): two people build one word across the river, taking
// turns of 1-3 letters each from their own hidden hands. There is no set
// answer: any real word of the bridge's length that the two hands can still
// finish counts. Pure rules, no widgets and no saving.

/// The bridge's length for the lower of the two word levels.
int bridgeLengthFor(WordLevel a, WordLevel b) {
  int of(WordLevel l) => switch (l) {
        WordLevel.sprout => 4,
        WordLevel.explorer => 5,
        WordLevel.wordsmith => 7,
      };
  return min(of(a), of(b));
}

/// Letters in each hand when a bridge starts. No refills.
const int kBridgeHand = 5;

/// One letter on the bridge: who laid it, and in which move.
class Plank {
  const Plank(this.letter, this.seat, this.move);
  final String letter;
  final int seat;
  final int move;

  Map<String, Object> toJson() => {'l': letter, 's': seat, 'm': move};
  factory Plank.fromJson(Map<String, dynamic> j) => Plank(j['l'] as String, j['s'] as int, j['m'] as int);

  @override
  bool operator ==(Object other) =>
      other is Plank && other.letter == letter && other.seat == seat && other.move == move;
  @override
  int get hashCode => Object.hash(letter, seat, move);
}

/// A bridge between seats 0 and 1. Seat 0 starts.
class BridgeGame {
  const BridgeGame({
    required this.length,
    required this.hands,
    this.planks = const [],
    this.turn = 0,
    this.triedAgain = false,
  });

  final int length;

  /// Each seat's letters still in hand.
  final List<List<String>> hands;
  final List<Plank> planks;

  /// Whose turn it is (0 or 1).
  final int turn;

  /// "Try another way" was used (once per bridge).
  final bool triedAgain;

  String get word => planks.map((p) => p.letter).join();
  bool get done => planks.length == length;
  int get moves => planks.isEmpty ? 0 : planks.last.move + 1;

  BridgeGame copyWith({List<List<String>>? hands, List<Plank>? planks, int? turn, bool? triedAgain}) => BridgeGame(
        length: length,
        hands: hands ?? this.hands,
        planks: planks ?? this.planks,
        turn: turn ?? this.turn,
        triedAgain: triedAgain ?? this.triedAgain,
      );

  Map<String, Object> toJson() => {
        'length': length,
        'hands': [for (final h in hands) h.join()],
        'planks': [for (final p in planks) p.toJson()],
        'turn': turn,
        'triedAgain': triedAgain,
      };

  factory BridgeGame.fromJson(Map<String, dynamic> j) => BridgeGame(
        length: j['length'] as int,
        hands: [for (final h in j['hands'] as List) (h as String).split('')],
        planks: [for (final p in (j['planks'] as List? ?? const [])) Plank.fromJson(p as Map<String, dynamic>)],
        turn: j['turn'] as int? ?? 0,
        triedAgain: j['triedAgain'] as bool? ?? false,
      );
}

/// Why a turn was refused (nothing changes; try as often as you like).
enum BridgeRefusal { notYourTurn, tooMany, notInHand, cantCross, done }

/// The words a bridge may become, indexed by length once.
class BridgeWords {
  BridgeWords(Iterable<String> words) {
    for (final w in words) {
      final u = w.trim().toUpperCase();
      if (u.length < 4 || u.length > 7 || !_letters.hasMatch(u)) continue;
      (_byLength[u.length] ??= <String>{}).add(u);
    }
  }

  static final _letters = RegExp(r'^[A-Z]+$');
  final _byLength = <int, Set<String>>{};

  Set<String> ofLength(int n) => _byLength[n] ?? const {};
  bool isWord(String w) => ofLength(w.length).contains(w);
}

/// A word to start from or hint with, and what it means.
class BridgeWord {
  const BridgeWord(this.word, this.meaning);
  final String word;
  final String meaning;
}

// Letter counts of [letters].
Map<String, int> _count(Iterable<String> letters) {
  final m = <String, int>{};
  for (final l in letters) {
    m[l] = (m[l] ?? 0) + 1;
  }
  return m;
}

/// Whether [rest] can be laid from the two hands, in turns of 1-3 letters,
/// seats alternating starting with [turn].
bool _canLay(String rest, List<Map<String, int>> hands, int turn) {
  if (rest.isEmpty) return true;
  final hand = hands[turn];
  final used = <String, int>{};
  for (var n = 1; n <= 3 && n <= rest.length; n++) {
    final l = rest[n - 1];
    final have = (hand[l] ?? 0) - (used[l] ?? 0);
    if (have <= 0) return false;
    used[l] = (used[l] ?? 0) + 1;
    final left = Map.of(hand);
    used.forEach((k, v) => left[k] = left[k]! - v);
    if (_canLay(rest.substring(n), [if (turn == 0) left else hands[0], if (turn == 1) left else hands[1]], 1 - turn)) {
      return true;
    }
  }
  return false;
}

/// The rules: which words still work, whether a turn is allowed, Mr. W, hints.
class BridgeRules {
  BridgeRules(this.words, {this.bundled = const [], this.hidden = const {}});

  final BridgeWords words;

  /// Everyday words with meanings: seeds for dealing, and hints.
  final List<BridgeWord> bundled;

  /// Real words Mr. W never finishes a bridge with (not for kids), uppercase.
  final Set<String> hidden;

  /// Every word the bridge can still become.
  List<String> answers(BridgeGame g) {
    if (g.done) return words.isWord(g.word) ? [g.word] : const [];
    final prefix = g.word;
    final hands = [_count(g.hands[0]), _count(g.hands[1])];
    final pool = _count([...g.hands[0], ...g.hands[1]]);
    final out = <String>[];
    for (final w in words.ofLength(g.length)) {
      if (!w.startsWith(prefix)) continue;
      final rest = w.substring(prefix.length);
      if (!_fits(rest, pool)) continue;
      if (_canLay(rest, hands, g.turn)) out.add(w);
    }
    return out;
  }

  static bool _fits(String rest, Map<String, int> pool) {
    final need = <String, int>{};
    for (final l in rest.split('')) {
      need[l] = (need[l] ?? 0) + 1;
      if (need[l]! > (pool[l] ?? 0)) return false;
    }
    return true;
  }

  /// Whether the bridge can still be finished.
  bool canFinish(BridgeGame g) => g.done ? words.isWord(g.word) : answers(g).isNotEmpty;

  /// Lays [letters] for whoever's turn it is: the new game, or why not.
  ({BridgeGame? game, BridgeRefusal? refused}) lay(BridgeGame g, List<String> letters) {
    if (g.done) return (game: null, refused: BridgeRefusal.done);
    if (letters.isEmpty || letters.length > 3 || g.planks.length + letters.length > g.length) {
      return (game: null, refused: BridgeRefusal.tooMany);
    }
    final hand = [...g.hands[g.turn]];
    for (final l in letters) {
      if (!hand.remove(l)) return (game: null, refused: BridgeRefusal.notInHand);
    }
    final move = g.moves;
    final next = g.copyWith(
      hands: [if (g.turn == 0) hand else g.hands[0], if (g.turn == 1) hand else g.hands[1]],
      planks: [...g.planks, for (final l in letters) Plank(l, g.turn, move)],
      turn: 1 - g.turn,
    );
    if (!canFinish(next)) return (game: null, refused: BridgeRefusal.cantCross);
    return (game: next, refused: null);
  }

  /// "Try another way": lifts the move just before this one; its letters go
  /// back to whoever laid them, and it is their turn again. Once per bridge.
  BridgeGame? tryAnotherWay(BridgeGame g) {
    if (g.triedAgain || g.done || g.planks.isEmpty) return null;
    final last = g.planks.last;
    if (last.seat == g.turn) return null;
    final lifted = [
      for (final p in g.planks)
        if (p.move == last.move) p.letter
    ];
    final kept = [
      for (final p in g.planks)
        if (p.move != last.move) p
    ];
    final hands = [
      for (var s = 0; s < 2; s++) [...g.hands[s], if (s == last.seat) ...lifted],
    ];
    return g.copyWith(hands: hands, planks: kept, turn: last.seat, triedAgain: true);
  }

  /// Every allowed move of [sizes] letters for the seat to play, with how many
  /// words each leaves.
  List<({List<String> letters, int left})> movesFor(BridgeGame g, {Iterable<int> sizes = const [1, 2, 3]}) {
    final hand = g.hands[g.turn];
    final seen = <String>{};
    final out = <({List<String> letters, int left})>[];
    void tryMove(List<String> letters) {
      if (!seen.add(letters.join())) return;
      final r = lay(g, letters);
      if (r.game != null) out.add((letters: letters, left: r.game!.done ? 1 : answers(r.game!).length));
    }

    void build(List<String> sofar, List<int> usedIdx, int size) {
      if (sofar.length == size) {
        tryMove(sofar);
        return;
      }
      for (var i = 0; i < hand.length; i++) {
        if (usedIdx.contains(i)) continue;
        build([...sofar, hand[i]], [...usedIdx, i], size);
      }
    }

    for (final n in sizes) {
      if (n <= g.length - g.planks.length) build([], [], n);
    }
    return out;
  }

  /// Mr. W's move: 1-2 letters, leaving the most words (3 only if he must).
  List<String> mrWMove(BridgeGame g, {Random? random}) {
    var moves = movesFor(g, sizes: const [1, 2]);
    if (moves.isEmpty) moves = movesFor(g, sizes: const [3]);
    if (moves.isEmpty) return const [];
    // Finishing the bridge is always best.
    final finish = moves.where((m) => g.planks.length + m.letters.length == g.length).toList();
    if (finish.isNotEmpty) {
      return finish
          .firstWhere((m) => !hidden.contains(g.word + m.letters.join()), orElse: () => finish.first)
          .letters;
    }
    final best = moves.map((m) => m.left).reduce(max);
    final top = moves.where((m) => m.left == best).toList();
    return top[(random ?? Random(g.word.hashCode)).nextInt(top.length)].letters;
  }

  /// A hint for the seat to play, one step further each time ([step] 1 or 2).
  /// Never shows a partner's letter: step 2 names a letter in your own hand.
  BridgeHint hint(BridgeGame g, int step) {
    final all = answers(g);
    final known = {for (final b in bundled) b.word: b};
    final good = [
      for (final w in all)
        if (known.containsKey(w)) known[w]!
    ]..sort((a, b) => a.word.compareTo(b.word));
    if (good.isNotEmpty) {
      final w = good.first;
      return step <= 1
          ? BridgeHint(meaning: w.meaning, count: all.length)
          : BridgeHint(meaning: w.meaning, count: all.length, letter: w.word[g.planks.length]);
    }
    // Only words whose next letter is in your hand (always at least one).
    final mine = [
      for (final w in all)
        if (g.hands[g.turn].contains(w[g.planks.length])) w
    ]..sort();
    return step <= 1
        ? BridgeHint(count: all.length)
        : BridgeHint(count: all.length, letter: mine.isEmpty ? null : mine.first[g.planks.length]);
  }

  /// A new bridge of [length]: a seed word cut into alternating chunks of 1-2
  /// letters for the two seats, hands filled to 5 with balanced letters,
  /// redrawn until at least 5 words work (best of 40 tries).
  BridgeGame deal(int length, Random random) {
    final seeds = [
      for (final b in bundled)
        if (b.word.length == length && words.isWord(b.word)) b.word
    ];
    final pool = seeds.isNotEmpty ? seeds : words.ofLength(length).toList();
    BridgeGame? best;
    var bestCount = -1;
    for (var tryNo = 0; tryNo < 40; tryNo++) {
      final seed = pool[random.nextInt(pool.length)];
      final hands = [<String>[], <String>[]];
      var i = 0, seat = 0;
      while (i < seed.length) {
        final n = min(seed.length - i, 1 + random.nextInt(2));
        hands[seat].addAll(seed.substring(i, i + n).split(''));
        i += n;
        seat = 1 - seat;
      }
      if (hands.any((h) => h.length > kBridgeHand)) continue;
      for (final h in hands) {
        while (h.length < kBridgeHand) {
          h.add(_balancedLetter(random, h));
        }
        h.shuffle(random);
      }
      final g = BridgeGame(length: length, hands: hands);
      final count = answers(g).length;
      if (count > bestCount) {
        best = g;
        bestCount = count;
      }
      if (count >= 5) break;
    }
    return best!;
  }

  // Common letters, vowels a little more often; no letter three times.
  static const _weights = {
    'E': 12,
    'A': 9,
    'I': 8,
    'O': 8,
    'U': 4,
    'R': 6,
    'T': 6,
    'N': 6,
    'S': 6,
    'L': 5,
    'D': 4,
    'C': 3,
    'M': 3,
    'P': 3,
    'H': 3,
    'G': 3,
    'B': 2,
    'F': 2,
    'Y': 2,
    'W': 2,
    'K': 1,
    'V': 1,
  };

  static String _balancedLetter(Random random, List<String> hand) {
    final vowels = hand.where('AEIOU'.contains).length;
    while (true) {
      final total = _weights.values.reduce((a, b) => a + b);
      var pick = random.nextInt(total);
      for (final e in _weights.entries) {
        pick -= e.value;
        if (pick < 0) {
          final isVowel = 'AEIOU'.contains(e.key);
          if (vowels < 2 && !isVowel && random.nextBool()) break; // lean to a vowel
          if (hand.where((l) => l == e.key).length >= 2) break;
          return e.key;
        }
      }
    }
  }
}

/// What a hint says. [letter] is in the asking seat's own hand.
class BridgeHint {
  const BridgeHint({this.meaning, required this.count, this.letter});
  final String? meaning;
  final int count;
  final String? letter;
}
