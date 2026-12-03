// spec-28: Helter Skelter, a word ladder the family slides down together.
// Pure rules, no Flutter. A slide goes from a top word to a bottom word of the
// same length; each step changes exactly one letter and must be a real word.
// Anyone can add the next step (not two in a row unless 12 hours have passed).

import 'dart:convert';
import 'dart:math';

import '../settings/word_level.dart';

/// Two steps in a row by the same person are fine once this long has passed.
const Duration kSkelterWait = Duration(hours: 12);

/// Mr. W picks a closer word this often (4 times in 5).
const double kMrWCloserChance = 0.8;

/// How many recent pairs a family does not get again.
const int kSkelterRecentPairs = 100;

const String _kAZ = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

/// How big a slide is: letters in each word and par (fewest steps).
class SlideSize {
  const SlideSize(this.letters, this.par);
  final int letters;
  final int par;
}

/// The level mix is read when the slide starts: anyone a Sprout is 3 letters
/// par 3, Explorers (no Sprout) 4 letters par 4, only Builders and Wordsmiths
/// 4 letters par 5.
SlideSize slideSizeFor(Iterable<WordLevel> levels) {
  final all = levels.toList();
  if (all.isEmpty || all.contains(WordLevel.sprout)) return const SlideSize(3, 3);
  if (all.contains(WordLevel.explorer)) return const SlideSize(4, 4);
  return const SlideSize(4, 5);
}

/// The words of one length: the everyday ones (what Hint and par use) and
/// every real word of that length (a step may be any of these).
class SkelterGraph {
  SkelterGraph({required this.letters, required Iterable<String> everyday, required Iterable<String> all})
      : everyday = {for (final w in everyday) w.toUpperCase()},
        all = {for (final w in all) w.toUpperCase()} {
    this.all.addAll(this.everyday);
  }

  final int letters;
  final Set<String> everyday;
  final Set<String> all;

  final Map<String, Map<String, int>> _fromAll = {};
  final Map<String, Map<String, int>> _fromEveryday = {};

  final Map<String, List<String>> _nbrAll = {};
  final Map<String, List<String>> _nbrEveryday = {};

  /// Words one letter away from [word], inside [pool] (the whole list of
  /// this length, or just the everyday words). Remembered, so searches are fast.
  List<String> neighbours(String word, {Set<String>? pool}) {
    final cache = identical(pool, everyday) ? _nbrEveryday : _nbrAll;
    final inside = identical(pool, everyday) ? everyday : all;
    return cache[word] ??= _find(word, inside);
  }

  static List<String> _find(String word, Set<String> inside) {
    final out = <String>[];
    for (var i = 0; i < word.length; i++) {
      for (var k = 0; k < _kAZ.length; k++) {
        final c = _kAZ[k];
        if (c == word[i]) continue;
        final v = word.substring(0, i) + c + word.substring(i + 1);
        if (inside.contains(v)) out.add(v);
      }
    }
    return out;
  }

  static Map<String, int> _bfs(SkelterGraph g, String from, Set<String> pool, {Set<String> blocked = const {}}) {
    final d = <String, int>{from: 0};
    final queue = <String>[from];
    for (var i = 0; i < queue.length; i++) {
      final w = queue[i];
      for (final v in g.neighbours(w, pool: pool)) {
        if (d.containsKey(v) || blocked.contains(v)) continue;
        d[v] = d[w]! + 1;
        queue.add(v);
      }
    }
    return d;
  }

  /// Fewest steps from [word] to [bottom] using any real word, or null.
  int? stepsTo(String word, String bottom) => (_fromAll[bottom] ??= _bfs(this, bottom, all))[word];

  /// The same, using only everyday words (what par is counted on).
  int? everydayStepsTo(String word, String bottom) =>
      (_fromEveryday[bottom] ??= _bfs(this, bottom, everyday))[word];

  /// Distances to [bottom] without passing through the [used] words (the
  /// words already on the slide), so what is offered never leads nowhere.
  Map<String, int> _openFrom(String bottom, Set<String> used) =>
      _bfs(this, bottom, all, blocked: used.where((w) => w != bottom).toSet());

  /// The unused words one step from [current] that can still reach [bottom],
  /// each with its steps to go (never offering a dead end).
  Map<String, int> openSteps(String current, String bottom, Set<String> used) {
    final d = _openFrom(bottom, used);
    final out = <String, int>{};
    for (final v in neighbours(current)) {
      if (used.contains(v) && v != bottom) continue;
      final steps = d[v];
      if (steps != null) out[v] = steps;
    }
    return out;
  }
}

/// One step on a slide.
class SlideStep {
  const SlideStep({required this.word, required this.by, required this.at});
  final String word;
  final String by;
  final int at; // milliseconds since epoch

  Map<String, dynamic> toJson() => {'word': word, 'by': by, 'at': at};

  static SlideStep fromJson(Map<String, dynamic> j) =>
      SlideStep(word: j['word'] as String, by: j['by'] as String, at: (j['at'] as num).toInt());
}

/// A slide: top, bottom, par and the steps so far. Never changed in place.
class Slide {
  const Slide({
    required this.id,
    required this.top,
    required this.bottom,
    required this.par,
    this.steps = const [],
  });

  final String id;
  final String top;
  final String bottom;
  final int par;
  final List<SlideStep> steps;

  int get letters => top.length;
  String get lastWord => steps.isEmpty ? top : steps.last.word;
  bool get done => steps.isNotEmpty && steps.last.word == bottom;

  /// Every word on the slide, top first.
  List<String> get words => [top, ...steps.map((s) => s.word)];
  Set<String> get used => words.toSet();

  /// People who added a step.
  Set<String> get players => {for (final s in steps) s.by};

  Slide withStep(SlideStep step) =>
      Slide(id: id, top: top, bottom: bottom, par: par, steps: [...steps, step]);

  Map<String, dynamic> toJson() => {
        'id': id,
        'top': top,
        'bottom': bottom,
        'letters': letters,
        'par': par,
        'steps': [for (final s in steps) s.toJson()],
        'done': done,
      };

  static Slide fromJson(Map<String, dynamic> j) => Slide(
        id: j['id'] as String,
        top: j['top'] as String,
        bottom: j['bottom'] as String,
        par: (j['par'] as num).toInt(),
        steps: [
          for (final s in (j['steps'] as List? ?? const [])) SlideStep.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
      );

  static Slide? tryParse(String? text) {
    if (text == null) return null;
    try {
      return fromJson(Map<String, dynamic>.from(jsonDecode(text) as Map));
    } catch (_) {
      return null;
    }
  }

  /// Whether [who] may add the next step at [now] (not two in a row until
  /// 12 hours have passed). Always true on a finished slide's blank start.
  bool canStep(String who, DateTime now) {
    if (done) return false;
    if (steps.isEmpty || steps.last.by != who) return true;
    return now.millisecondsSinceEpoch - steps.last.at >= kSkelterWait.inMilliseconds;
  }
}

enum SkelterRefusal { notAWord, notOneLetter, alreadyOnSlide, twoInARow, finished }

/// What [addStep] gives back: the new slide, or why not.
class SkelterAdd {
  const SkelterAdd.ok(Slide this.slide) : refusal = null;
  const SkelterAdd.no(SkelterRefusal this.refusal) : slide = null;
  final Slide? slide;
  final SkelterRefusal? refusal;
  bool get ok => slide != null;
}

/// How many letters differ (same length), or -1 if the lengths differ.
int lettersApart(String a, String b) {
  if (a.length != b.length) return -1;
  var n = 0;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) n++;
  }
  return n;
}

/// The place of the one changed letter, or -1 if not exactly one apart.
int changedIndex(String a, String b) {
  if (lettersApart(a, b) != 1) return -1;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return i;
  }
  return -1;
}

/// Adds [word] as [who]'s step. Returns a refusal (and changes nothing) if
/// the slide is finished, it is not a word of this length, not one letter
/// from the last word, already on the slide, or it is your second in a row
/// before 12 hours have passed.
SkelterAdd addStep(Slide slide, String word, String who, DateTime now, SkelterGraph graph) {
  final w = word.toUpperCase();
  if (slide.done) return const SkelterAdd.no(SkelterRefusal.finished);
  if (w.length != slide.letters || !graph.all.contains(w)) return const SkelterAdd.no(SkelterRefusal.notAWord);
  if (slide.used.contains(w)) return const SkelterAdd.no(SkelterRefusal.alreadyOnSlide);
  if (lettersApart(slide.lastWord, w) != 1) return const SkelterAdd.no(SkelterRefusal.notOneLetter);
  if (!slide.canStep(who, now)) return const SkelterAdd.no(SkelterRefusal.twoInARow);
  return SkelterAdd.ok(slide.withStep(SlideStep(word: w, by: who, at: now.millisecondsSinceEpoch)));
}

/// How a word compares with the one before, in steps to the bottom.
enum SkelterFeel { closer, same, farther }

SkelterFeel feelOf(int before, int after) =>
    after < before ? SkelterFeel.closer : (after == before ? SkelterFeel.same : SkelterFeel.farther);

/// Stars: 3 at par or fewer steps, 2 up to 2 over, 1 after that.
int starsFor(Slide slide) {
  final n = slide.steps.length;
  if (n <= slide.par) return 3;
  if (n <= slide.par + 2) return 2;
  return 1;
}

/// A hint: which letter to change, and a closer word (everyday if there is
/// one) to try. Null only if nothing is left to try.
class SkelterHint {
  const SkelterHint({required this.index, required this.word});
  final int index;
  final String word;
}

SkelterHint? hint(Slide slide, SkelterGraph graph) {
  final options = graph.openSteps(slide.lastWord, slide.bottom, slide.used);
  if (options.isEmpty) return null;
  final best = options.values.reduce(min);
  final closest = [for (final e in options.entries) if (e.value == best) e.key]..sort();
  final everyday = closest.where(graph.everyday.contains).toList();
  final word = (everyday.isNotEmpty ? everyday : closest).first;
  return SkelterHint(index: changedIndex(slide.lastWord, word), word: word);
}

/// Mr. W's step: a closer word [kMrWCloserChance] of the time, otherwise
/// another way. Everyday words first, never one that leads nowhere. Null
/// only if nothing is left.
String? mrWStep(Slide slide, SkelterGraph graph, Random rng) {
  final options = graph.openSteps(slide.lastWord, slide.bottom, slide.used);
  if (options.isEmpty) return null;
  final best = options.values.reduce(min);
  List<String> pick(bool Function(String) test) => ([
        for (final e in options.entries) if (test(e.key)) e.key
      ]..sort());
  final closer = rng.nextDouble() < kMrWCloserChance;
  var pool = closer
      ? pick((w) => options[w] == best && graph.everyday.contains(w))
      : pick((w) => options[w]! > best && graph.everyday.contains(w));
  // A closer step is always found (a rare word if need be); another way
  // falls back to any everyday word, then anything.
  if (pool.isEmpty && closer) pool = pick((w) => options[w] == best);
  if (pool.isEmpty) pool = pick((w) => graph.everyday.contains(w));
  if (pool.isEmpty) pool = pick((w) => true);
  return pool[rng.nextInt(pool.length)];
}

/// A new slide: a top and bottom from [ends] that differ in every letter,
/// are exactly [par] steps apart using everyday words, and can't be done in
/// fewer with any real word, and not a pair in [recent] ("TOP-BOTTOM").
/// Null if no pair fits.
Slide? newSlide(SkelterGraph graph, int par, Iterable<String> ends, Set<String> recent, Random rng,
    {required String id}) {
  final pool = ends.map((w) => w.toUpperCase()).where(graph.everyday.contains).toList()..sort();
  if (pool.isEmpty) return null;
  final order = [...pool]..shuffle(rng);
  for (final a in order) {
    final candidates = <String>[];
    for (final b in pool) {
      if (b == a || lettersApart(a, b) != a.length) continue;
      if (recent.contains('$a-$b') || recent.contains('$b-$a')) continue;
      // Distances are the same both ways; asking from [a] keeps one search per a.
      if (graph.everydayStepsTo(b, a) != par) continue;
      if (graph.stepsTo(b, a) != par) continue;
      candidates.add(b);
    }
    if (candidates.isEmpty) continue;
    final b = candidates[rng.nextInt(candidates.length)];
    return rng.nextBool()
        ? Slide(id: id, top: a, bottom: b, par: par)
        : Slide(id: id, top: b, bottom: a, par: par);
  }
  return null;
}

/// The pair key kept in the "recent" list.
String pairKey(Slide slide) => '${slide.top}-${slide.bottom}';

/// Keeps the last [kSkelterRecentPairs] pairs, newest last.
List<String> rememberPair(List<String> recent, String key) {
  final out = [...recent.where((k) => k != key), key];
  return out.length > kSkelterRecentPairs ? out.sublist(out.length - kSkelterRecentPairs) : out;
}
