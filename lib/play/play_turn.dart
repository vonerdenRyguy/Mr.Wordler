import 'dart:math' as math;

import '../settings/word_level.dart';

// The two family games of taking turns (Ryan, 2026-12-31): Hide the hen and
// Draw it. One person makes a turn for another, the other finds or guesses it,
// and then it is their turn to make one. Nothing is ever lost: you look, or
// guess, until you have it. Only the rules are here, no Flutter.

enum PlayKind {
  hen('Hide the hen'),
  draw('Draw it');

  const PlayKind(this.title);
  final String title;
}

/// Coins for a finished turn, for each of the two (within the carnival's
/// prizes of the day).
const int kPlayCoins = 10;

/// A found hen is tidied away after this long; a drawing hangs for two months.
const Duration kHenKeep = Duration(days: 7), kDrawingKeep = Duration(days: 60);

/// One turn between two people. Never changed in place: each step gives a new
/// one.
class PlayTurn {
  const PlayTurn({
    required this.id,
    required this.kind,
    required this.from,
    required this.to,
    this.at = 0,
    this.done = false,
    this.tries = 0,
    this.place = '',
    this.x = 0,
    this.y = 0,
    this.word = '',
    this.letters = '',
    this.ink = '',
  });

  /// [x] and [y] say where the hen is, in the picture of [to]'s village with
  /// the building [place] in the middle (see [henSpots]).
  const PlayTurn.hen({
    required String id,
    required String from,
    required String to,
    required String place,
    required int x,
    required int y,
    int at = 0,
  }) : this(id: id, kind: PlayKind.hen, from: from, to: to, place: place, x: x, y: y, at: at);

  const PlayTurn.drawing({
    required String id,
    required String from,
    required String to,
    required String word,
    required String letters,
    required String ink,
    int at = 0,
  }) : this(id: id, kind: PlayKind.draw, from: from, to: to, word: word, letters: letters, ink: ink, at: at);

  final String id;
  final PlayKind kind;

  /// Who hid or drew, and who finds or guesses.
  final String from, to;

  /// The last change, ms since 1970.
  final int at;
  final bool done;

  /// Looks for the hen, or guesses that weren't it.
  final int tries;

  final String place;
  final int x, y;

  /// What is drawn, the letters to spell it with, and the drawing itself
  /// (see [InkText]).
  final String word, letters, ink;

  bool has(String who) => who == from || who == to;
  bool between(String a, String b) => has(a) && has(b);
  String partnerOf(String who) => who == from ? to : from;

  /// Yours to find or guess.
  bool waitsFor(String who) => to == who && !done;

  PlayTurn finished(int tries) => _with(done: true, tries: tries);
  PlayTurn movedAt(int at) => _with(at: at);

  PlayTurn _with({bool? done, int? tries, int? at}) => PlayTurn(
        id: id,
        kind: kind,
        from: from,
        to: to,
        at: at ?? this.at,
        done: done ?? this.done,
        tries: tries ?? this.tries,
        place: place,
        x: x,
        y: y,
        word: word,
        letters: letters,
        ink: ink,
      );

  /// As it is saved, here and online (families/{fid}/plays/{id}); the time is
  /// kept beside it.
  Map<String, Object> toData() => {
        'kind': kind.name,
        'from': from,
        'to': to,
        'owners': [from, to],
        'done': done,
        'tries': tries,
        ...switch (kind) {
          PlayKind.hen => {'place': place, 'x': x, 'y': y},
          PlayKind.draw => {'word': word, 'letters': letters, 'ink': ink},
        },
      };

  static final _upper = RegExp(r'^[A-Z]*$');

  /// Null for anything that doesn't add up: the phone shows nothing for it.
  static PlayTurn? fromData(String id, Map<String, Object?> d, {required int at}) {
    final kind = PlayKind.values.where((k) => k.name == d['kind']).firstOrNull;
    final from = d['from'], to = d['to'], tries = d['tries'];
    if (kind == null || from is! String || to is! String || from == to || tries is! int || tries < 0) return null;
    final done = d['done'] == true;
    if (kind == PlayKind.hen) {
      final place = d['place'], x = d['x'], y = d['y'];
      if (place is! String || !_upper.hasMatch(place) || x is! int || y is! int) return null;
      if (x.abs() > kHenReach.$1 || y.abs() > kHenReach.$2) return null;
      return PlayTurn(id: id, kind: kind, from: from, to: to, at: at, done: done, tries: tries, place: place, x: x, y: y);
    }
    final word = d['word'], letters = d['letters'], ink = d['ink'];
    if (word is! String || letters is! String || ink is! String) return null;
    if (word.length < 3 || word.length > letters.length || !_upper.hasMatch(word) || !_upper.hasMatch(letters)) return null;
    return PlayTurn(id: id, kind: kind, from: from, to: to, at: at, done: done, tries: tries, word: word, letters: letters, ink: ink);
  }
}

/// The key that says a turn was paid, or that you saw how it ended.
String playClaimKey(String id) => 'play:$id';

/// The n-th turn of [kind] between two people, by the same name on both phones.
String playId(PlayKind kind, String a, String b, int n) {
  final pair = [a, b]..sort();
  return '${kind.name}_${pair[0]}_${pair[1]}_$n';
}

int playNumber(String id) => int.tryParse(id.split('_').last) ?? 0;

/// A turn between two that isn't over, whoever's it is.
PlayTurn? openPlay(Iterable<PlayTurn> turns, PlayKind kind, String a, String b) {
  for (final t in turns) {
    if (t.kind == kind && !t.done && t.between(a, b)) return t;
  }
  return null;
}

/// The last finished turn [from] made for [to], before [but].
PlayTurn? lastPlay(Iterable<PlayTurn> turns, PlayKind kind, {required String from, required String to, String? but}) {
  PlayTurn? last;
  for (final t in turns) {
    if (t.kind == kind && t.done && t.from == from && t.to == to && t.id != but && (last == null || t.at > last.at)) last = t;
  }
  return last;
}

/// Finished drawings, the newest first: they hang in both villages.
List<PlayTurn> drawingsOf(Iterable<PlayTurn> turns, String who) =>
    [for (final t in turns) if (t.kind == PlayKind.draw && t.done && t.has(who)) t]..sort((a, b) => b.at.compareTo(a.at));

/// What [who] has not seen the end of yet: they made it, and it was found or
/// guessed. [claimed] is what they were paid for already. (That list only goes
/// so far back, so old ones no longer count.)
bool playEndWaits(PlayTurn t, String who, Iterable<String> claimed, DateTime now) =>
    t.done &&
    t.from == who &&
    now.millisecondsSinceEpoch - t.at < const Duration(days: 4).inMilliseconds &&
    !claimed.contains(playClaimKey(t.id));

/// What to make next, and for whom: somebody without a turn from you, today a
/// hen and tomorrow a drawing. Null once everyone has one. [hasVillage]: is
/// there somewhere to hide her?
({PlayKind kind, String who})? playIdea({
  required String me,
  required List<String> people,
  required List<PlayTurn> turns,
  required DateTime now,
  required bool Function(String who) hasVillage,
}) {
  bool today(PlayTurn t) {
    final at = DateTime.fromMillisecondsSinceEpoch(t.at);
    return at.year == now.year && at.month == now.month && at.day == now.day;
  }

  final day = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(2026)).inDays;
  for (final (i, who) in people.indexed) {
    if (turns.any((t) => t.between(me, who) && (!t.done || (t.from == me && today(t))))) continue;
    final hen = (day + i).isEven && hasVillage(who);
    return (kind: hen ? PlayKind.hen : PlayKind.draw, who: who);
  }
  return null;
}

/// Which turns can go: hens found long ago, and drawings that hung for two
/// months, or that have ten newer ones over them.
List<String> playsToTidy(List<PlayTurn> turns, DateTime now) {
  bool old(PlayTurn t, Duration keep) => t.done && now.millisecondsSinceEpoch - t.at >= keep.inMilliseconds;
  final drawings = [for (final t in turns) if (t.kind == PlayKind.draw && t.done) t]..sort((a, b) => b.at.compareTo(a.at));
  return [
    for (final t in turns) if (t.kind == PlayKind.hen && old(t, kHenKeep)) t.id,
    for (final (i, t) in drawings.indexed) if (i >= 10 && old(t, const Duration(days: 4)) || old(t, kDrawingKeep)) t.id,
  ];
}

// ---- Hide the hen ----

/// How far from the middle she can be, in hundredths of the picture's shorter
/// side: across, and up or down.
const (int, int) kHenReach = (42, 46);

/// A look this near finds her.
const double kHenFound = 8.5;

/// Places to hide her in, round the building in the middle. They differ a
/// little each time ([seed]).
List<(int, int)> henSpots(int seed) {
  final rng = math.Random(seed);
  int near(int v) => v + rng.nextInt(9) - 4;
  return [
    for (final (x, y) in const [(-31, -33), (24, -36), (-33, 2), (33, -4), (-24, 31), (28, 30)]) (near(x), near(y)),
  ];
}

enum Warmth {
  found(''),
  hot('Hot!'),
  warm('Warm'),
  warmer('Warmer!'),
  colder('Colder'),
  cold('Cold');

  const Warmth(this.says);
  final String says;
}

double henDistance(PlayTurn hen, double x, double y) => math.sqrt(math.pow(hen.x - x, 2) + math.pow(hen.y - y, 2));

/// What a look [distance] from her says; [before] is how far the last one was.
Warmth warmthOf(double distance, {double? before}) {
  if (distance <= kHenFound) return Warmth.found;
  if (distance <= 18) return Warmth.hot;
  if (before != null && (distance - before).abs() > 2) return distance < before ? Warmth.warmer : Warmth.colder;
  return distance <= 34 ? Warmth.warm : Warmth.cold;
}

/// Her footprints: they start away from her and walk towards her, one more for
/// every look, so everyone finds her in the end. Each is a place and which way
/// it points (radians, 0 is up).
List<({double x, double y, double turn})> henTracks(PlayTurn hen, int looks) {
  final rng = math.Random(hen.id.codeUnits.fold<int>(7, (h, c) => (h * 31 + c) & 0xFFFFFF));
  // From the far side of the picture, a little to one side of the middle.
  final side = rng.nextBool() ? 1 : -1;
  final from = (x: hen.x > 0 ? -26.0 : 26.0, y: (hen.y > 0 ? -20.0 : 24.0) + side * 6.0);
  const steps = 11;
  final shown = math.min(steps - 2, 4 + looks);
  final bend = side * 7.0;
  final double dx = hen.x - from.x, dy = hen.y - from.y, long = math.sqrt(dx * dx + dy * dy);
  ({double x, double y}) at(double k) {
    final out = bend * math.sin(math.pi * k);
    return (x: from.x + dx * k - dy / long * out, y: from.y + dy * k + dx / long * out);
  }

  return [
    for (var i = 0; i < shown; i++)
      () {
        final p = at(i / steps), next = at((i + 1) / steps), foot = i.isEven ? 1.3 : -1.3;
        return (x: p.x - dy / long * foot, y: p.y + dx / long * foot, turn: math.atan2(next.x - p.x, -(next.y - p.y)));
      }(),
  ];
}

// ---- Draw it ----

/// How long a word is for whoever guesses it.
(int, int) drawLengths(WordLevel guesser) => switch (guesser) {
      WordLevel.sprout => (3, 4),
      WordLevel.explorer => (3, 5),
      WordLevel.wordsmith => (4, 5),
    };

/// Easy to draw, and easy to know: each is one thing, of which there is a
/// picture in the head.
const List<String> kDrawWords = [
  'ANT', 'BAT', 'BEE', 'BIRD', 'CAT', 'COW', 'CRAB', 'DOG', 'DUCK', 'EGG', 'FISH', 'FROG', 'OWL', 'PIG', 'SWAN', //
  'WHALE', 'WORM', 'ZEBRA', 'SNAIL', 'SNAKE', 'HORSE', 'MOUSE', 'SHARK', 'HEN', 'FOX', 'APPLE', 'LEMON', 'PIZZA', //
  'CAKE', 'PIE', 'CANDY', 'MILK', 'SPOON', 'BELL', 'BOOK', 'BED', 'BOAT', 'DOOR', 'KEY', 'KITE', 'RING', 'SOCK', //
  'HAT', 'DRUM', 'TENT', 'TREE', 'NEST', 'ROSE', 'STAR', 'SUN', 'CLOUD', 'FIRE', 'GIFT', 'SHELL', 'SHOE', 'SHIP', //
  'CHAIR', 'CROWN', 'HOUSE', 'TRAIN', 'TRUCK', 'PLANE', 'CAR', 'BUS', 'BALL', 'MOON', 'HAND', 'FOOT', 'EYE', 'CUP', //
  'LEAF', 'PEAR', 'GHOST', 'ROBOT', 'BIKE', 'LAMP', 'CLOCK', 'BREAD', 'HEART', 'QUEEN', 'BEAR', 'LION', 'COMB', 'FORK',
];

/// A word to draw for someone, none of [used] while there are others.
String drawWordFor(WordLevel guesser, math.Random rng, {Iterable<String> used = const []}) {
  final (low, high) = drawLengths(guesser);
  final old = used.toSet();
  final fit = [for (final w in kDrawWords) if (w.length >= low && w.length <= high) w];
  final fresh = [for (final w in fit) if (!old.contains(w)) w];
  final from = fresh.isEmpty ? fit : fresh;
  return from[rng.nextInt(from.length)];
}

/// How many letters there are to pick from.
const int kDrawLetters = 8;

/// The letters of [word] with some more, mixed.
String drawLetters(String word, math.Random rng) {
  const more = 'AAAEEEEIIOOLLNNRRSSTTDDGMPBCUHKY';
  final all = [...word.split(''), for (var i = word.length; i < kDrawLetters; i++) more[rng.nextInt(more.length)]];
  return (all..shuffle(rng)).join();
}

/// "a snail", "an owl".
String aThing(String word) => '${'AEIOU'.contains(word[0]) ? 'an' : 'a'} ${word.toLowerCase()}';

/// One line of a drawing: its colour (a place in the drawing's colours) and
/// its points, each 0-1 across and down the paper.
class InkLine {
  const InkLine(this.color, this.points);
  final int color;
  final List<(double, double)> points;
}

/// A drawing as text, short enough to send: for each line its colour, then
/// every point as two pairs of digits in base 64; lines apart with a dot.
abstract final class InkText {
  static const _digits = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
  static const _most = 4095;

  /// The most text a drawing may be (about 3,000 points).
  static const int limit = 12000;

  static String write(List<InkLine> lines) => [
        for (final l in lines)
          if (l.points.isNotEmpty) '${l.color}${[for (final (x, y) in l.points) _pair(x) + _pair(y)].join()}',
      ].join('.');

  static String _pair(double v) {
    final n = (v.clamp(0.0, 1.0) * _most).round();
    return _digits[n >> 6] + _digits[n & 63];
  }

  /// Anything that can't be read is left out.
  static List<InkLine> read(String text) => [
        for (final part in text.split('.'))
          if (part.length >= 5 && int.tryParse(part[0]) != null)
            InkLine(int.parse(part[0]), [
              for (var i = 1; i + 4 <= part.length; i += 4)
                if ((_value(part, i), _value(part, i + 2)) case (final x?, final y?)) (x, y),
            ]),
      ];

  static double? _value(String s, int i) {
    final a = _digits.indexOf(s[i]), b = _digits.indexOf(s[i + 1]);
    return a < 0 || b < 0 ? null : (a * 64 + b) / _most;
  }

  /// How long the pen's way is, to draw it again at an even speed.
  static double length(List<InkLine> lines) {
    var sum = 0.0;
    for (final l in lines) {
      sum += .06; // a dot takes a moment too
      for (var i = 1; i < l.points.length; i++) {
        final (ax, ay) = l.points[i - 1];
        final (bx, by) = l.points[i];
        sum += math.sqrt(math.pow(ax - bx, 2) + math.pow(ay - by, 2));
      }
    }
    return sum;
  }
}
