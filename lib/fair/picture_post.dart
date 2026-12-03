// spec-30: Picture Post. One player is given a word, picks one or two pictures
// as the clue and sends them; the other taps letters to spell it. Pure rules,
// no Flutter. A [Post] is never changed in place: every step returns a new one.

import 'dart:convert';
import 'dart:math';

import '../settings/word_level.dart';

/// Pictures offered to the sender, and the most they may send.
const int kPostOffered = 6;
const int kPostMaxSent = 2;

/// Wrong real words before the post opens by itself.
const int kPostTries = 3;

/// "Another word" can be used this many times per round.
const int kPostSwaps = 2;

/// Stars for a post spelled from one picture / two pictures.
const int kPostStarsOne = 3;
const int kPostStarsTwo = 2;

/// Mr. W sends a single picture this often, otherwise two.
const double kMrWOnePictureChance = 0.75;

/// Coins for a finished post (half with Mr. W), as in Word Bridge.
const int kPostCoins = 10;
const int kPostCoinsMrW = 5;

/// Mr. W's seat when nobody else is there.
const String kPostMrW = 'mrw';

/// Hours of quiet before "Ask Mr. W to help" can play for a partner.
const int kPostHelpAfterHours = 20;

/// Letters dealt as extras, roughly as common as in English words.
const String kPostMix =
    'AAAAAAAAABBCCCDDDDEEEEEEEEEEEEFFGGGHHIIIIIIIIIJKLLLLMMNNNNNNOOOOOOOOPPQRRRRRRSSSSSTTTTTTUUUUVVWWXYYZ';

// ---------------------------------------------------------------------------
// Levels

/// How long the speller's word is, and how many extra letters they get.
class PostLevelInfo {
  const PostLevelInfo(this.minLetters, this.maxLetters, this.extras);
  final int minLetters;
  final int maxLetters;
  final int extras;
}

PostLevelInfo postLevelInfo(WordLevel level) => switch (level) {
      WordLevel.sprout => const PostLevelInfo(3, 5, 0),
      WordLevel.explorer => const PostLevelInfo(4, 6, 2),
      WordLevel.builder => const PostLevelInfo(4, 7, 4),
      WordLevel.wordsmith => const PostLevelInfo(5, 7, 6),
    };

// ---------------------------------------------------------------------------
// The clue list

class PostPicture {
  const PostPicture({required this.id, required this.name});
  final String id;

  /// Plain name, read by a screen reader.
  final String name;
}

class PostWord {
  const PostWord({
    required this.word,
    required this.meaning,
    required this.good,
    this.own,
  });

  final String word;
  final String meaning;

  /// Pictures a family would think of for the word.
  final List<String> good;

  /// The thing's own picture, for words a Sprout can get.
  final String? own;

  /// Every picture that makes a fair clue.
  List<String> get clues => [if (own != null) own!, ...good];

  bool isClue(String pictureId) => clues.contains(pictureId);
}

/// The clue words and pictures, read from the two bundled JSON files.
class PostData {
  PostData({required Iterable<PostWord> words, required Iterable<PostPicture> pictures})
      : words = List.unmodifiable(words),
        pictures = {for (final p in pictures) p.id: p} {
    for (final w in this.words) {
      _byWord[w.word.toUpperCase()] = w;
    }
  }

  factory PostData.fromJson(String wordsJson, String picturesJson) {
    final ws = (jsonDecode(wordsJson) as List).cast<Map<String, dynamic>>();
    final ps = (jsonDecode(picturesJson) as List).cast<Map<String, dynamic>>();
    return PostData(
      words: [
        for (final w in ws)
          PostWord(
            word: (w['word'] as String).toUpperCase(),
            meaning: w['meaning'] as String,
            good: (w['good'] as List).cast<String>(),
            own: w['own'] as String?,
          ),
      ],
      pictures: [
        for (final p in ps) PostPicture(id: p['id'] as String, name: p['name'] as String),
      ],
    );
  }

  final List<PostWord> words;
  final Map<String, PostPicture> pictures;
  final Map<String, PostWord> _byWord = {};

  PostWord? wordOf(String word) => _byWord[word.toUpperCase()];

  String nameOf(String pictureId) => pictures[pictureId]?.name ?? pictureId;

  /// Clue words the speller's level can get. A Sprout also needs the thing's own
  /// picture. Falls back to every word if a short list leaves none.
  List<PostWord> forLevel(WordLevel level) {
    final info = postLevelInfo(level);
    final fit = words.where((w) {
      final n = w.word.length;
      if (n < info.minLetters || n > info.maxLetters) return false;
      return level != WordLevel.sprout || w.own != null;
    }).toList();
    return fit.isEmpty ? words : fit;
  }
}

// ---------------------------------------------------------------------------
// A post

/// What [check] decided.
enum PostCheckKind {
  /// Not a word we know: costs nothing.
  notAWord,

  /// A real word, but not the sender's: one try used.
  wrong,

  /// The word.
  right,

  /// The post was already finished; nothing changed.
  closed,
}

class PostCheck {
  const PostCheck(this.kind, this.post);
  final PostCheckKind kind;
  final Post post;
}

class Post {
  const Post({
    required this.id,
    required this.from,
    required this.to,
    required this.word,
    required this.offered,
    this.sent = const [],
    required this.letters,
    this.tries = 0,
    this.hintUsed = false,
    this.done = false,
    this.spelled = false,
    this.swaps = 0,
    this.movedAt,
  });

  final String id;

  /// Who chose the clue and who spells it (player ids; [kPostMrW] for Mr. W).
  final String from;
  final String to;
  final String word;

  /// The six pictures the sender could choose from (ids).
  final List<String> offered;

  /// The one or two they sent; empty while they are still choosing.
  final List<String> sent;

  /// The tiles the speller gets, already shuffled.
  final String letters;

  /// Wrong real words so far.
  final int tries;
  final bool hintUsed;
  final bool done;
  final bool spelled;

  /// "Another word" used this round.
  final int swaps;

  /// When it last changed (UTC); the 20 hour wait counts from here.
  final DateTime? movedAt;

  bool get isSent => sent.isNotEmpty;
  int get triesLeft => kPostTries - tries;

  /// A Hint puts the word's first letter in place.
  int get hintIndex => 0;

  /// 3 stars from one picture, 2 from two, less a star for each wrong word and
  /// for the Hint, never below 1 once spelled; 0 if it opened by itself.
  int get stars {
    if (!spelled) return 0;
    final base = sent.length <= 1 ? kPostStarsOne : kPostStarsTwo;
    return max(1, base - tries - (hintUsed ? 1 : 0));
  }

  Post copyWith({
    List<String>? offered,
    List<String>? sent,
    String? word,
    String? letters,
    int? tries,
    bool? hintUsed,
    bool? done,
    bool? spelled,
    int? swaps,
    DateTime? movedAt,
  }) =>
      Post(
        id: id,
        from: from,
        to: to,
        word: word ?? this.word,
        offered: offered ?? this.offered,
        sent: sent ?? this.sent,
        letters: letters ?? this.letters,
        tries: tries ?? this.tries,
        hintUsed: hintUsed ?? this.hintUsed,
        done: done ?? this.done,
        spelled: spelled ?? this.spelled,
        swaps: swaps ?? this.swaps,
        movedAt: movedAt ?? this.movedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        'word': word,
        'offered': offered,
        'sent': sent,
        'letters': letters,
        'tries': tries,
        'hintUsed': hintUsed,
        'done': done,
        'spelled': spelled,
        'swaps': swaps,
        if (movedAt != null) 'movedAt': movedAt!.toUtc().toIso8601String(),
      };

  static Post fromJson(Map<String, dynamic> j) => Post(
        id: j['id'] as String,
        from: j['from'] as String,
        to: j['to'] as String,
        word: j['word'] as String,
        offered: (j['offered'] as List).cast<String>(),
        sent: ((j['sent'] as List?) ?? const []).cast<String>(),
        letters: j['letters'] as String,
        tries: (j['tries'] as num?)?.toInt() ?? 0,
        hintUsed: j['hintUsed'] as bool? ?? false,
        done: j['done'] as bool? ?? false,
        spelled: j['spelled'] as bool? ?? false,
        swaps: (j['swaps'] as num?)?.toInt() ?? 0,
        movedAt: j['movedAt'] == null ? null : DateTime.tryParse(j['movedAt'] as String)?.toUtc(),
      );
}

/// The pair's key for the running star total, the same from both sides.
String postPairId(String a, String b) {
  final s = [a, b]..sort();
  return s.join('|');
}

// ---------------------------------------------------------------------------
// Dealing a round

/// The word's letters plus the level's extras, shuffled. The extras are redone
/// if they would let the word itself be spelled twice over, or if the shuffle
/// would leave the word already in order.
String dealLetters(String word, WordLevel level, Random rng) {
  final w = word.toUpperCase();
  final extras = postLevelInfo(level).extras;
  final need = <String, int>{};
  for (final c in w.split('')) {
    need[c] = (need[c] ?? 0) + 1;
  }
  for (var attempt = 0; attempt < 50; attempt++) {
    final bag = w.split('');
    for (var i = 0; i < extras; i++) {
      bag.add(kPostMix[rng.nextInt(kPostMix.length)]);
    }
    final have = <String, int>{};
    for (final c in bag) {
      have[c] = (have[c] ?? 0) + 1;
    }
    final twice = need.entries.every((e) => (have[e.key] ?? 0) >= 2 * e.value);
    if (extras > 0 && twice) continue;
    for (var s = 0; s < 20; s++) {
      bag.shuffle(rng);
      if (w.length < 2 || bag.join() != w) break;
    }
    return bag.join();
  }
  final bag = w.split('')..shuffle(rng);
  return bag.join();
}

/// Six pictures: two or three good ones (the thing's own picture first for a
/// Sprout's word) plus others from other words. Never repeats a picture.
List<String> offerPictures(PostData data, PostWord word, WordLevel level, Random rng) {
  final goods = [...word.good]..shuffle(rng);
  final take = min(goods.length, 2 + rng.nextInt(2));
  final offered = <String>[
    if (level == WordLevel.sprout && word.own != null) word.own!,
    ...goods.take(take),
  ];
  final spell = word.word.toLowerCase();
  final pool = <String>{};
  for (final w in data.words) {
    if (w.word == word.word) continue;
    pool.addAll(w.good);
  }
  for (final p in word.clues) {
    pool.remove(p);
  }
  // A decoy whose name is the word itself would give it away.
  pool.removeWhere((p) => data.nameOf(p).toLowerCase().contains(spell));
  final decoys = pool.toList()..sort();
  decoys.shuffle(rng);
  for (final d in decoys) {
    if (offered.length >= kPostOffered) break;
    offered.add(d);
  }
  offered.shuffle(rng);
  return offered;
}

/// A fresh round for [from] to send to [to], who spells at [spellerLevel]. The
/// word is not one of [skip]; the post has not been sent yet.
Post newRound(
  PostData data, {
  required String id,
  required String from,
  required String to,
  required WordLevel spellerLevel,
  required Random rng,
  Set<String> skip = const {},
  int swaps = 0,
}) {
  final all = data.forLevel(spellerLevel);
  final fresh = all.where((w) => !skip.contains(w.word)).toList();
  final pick = (fresh.isEmpty ? all : fresh)[rng.nextInt((fresh.isEmpty ? all : fresh).length)];
  return Post(
    id: id,
    from: from,
    to: to,
    word: pick.word,
    offered: offerPictures(data, pick, spellerLevel, rng),
    letters: dealLetters(pick.word, spellerLevel, rng),
    swaps: swaps,
  );
}

/// "Another word": the sender gets a different word, up to [kPostSwaps] times.
/// Returns null once they are used up.
Post? anotherWord(PostData data, Post post, WordLevel spellerLevel, Random rng) {
  if (post.isSent || post.swaps >= kPostSwaps) return null;
  return newRound(data,
      id: post.id,
      from: post.from,
      to: post.to,
      spellerLevel: spellerLevel,
      rng: rng,
      skip: {post.word},
      swaps: post.swaps + 1);
}

// ---------------------------------------------------------------------------
// Playing it

/// Sends the post with one or two of the offered pictures. Returns null if the
/// choice isn't allowed (none, more than two, not offered, repeated, or already
/// sent).
Post? send(Post post, List<String> ids, {DateTime? now}) {
  if (post.isSent || post.done) return null;
  if (ids.isEmpty || ids.length > kPostMaxSent) return null;
  if (ids.toSet().length != ids.length) return null;
  if (!ids.every(post.offered.contains)) return null;
  return post.copyWith(sent: List.unmodifiable(ids), movedAt: (now ?? DateTime.now()).toUtc());
}

/// Checks the speller's [guess]. A non-word costs nothing; a real word that
/// isn't it costs a try; after [kPostTries] the post opens with its word. The
/// old post is never changed.
PostCheck check(Post post, String guess, bool Function(String) isWord, {DateTime? now}) {
  if (post.done || !post.isSent) return PostCheck(PostCheckKind.closed, post);
  final g = guess.toUpperCase();
  final at = (now ?? DateTime.now()).toUtc();
  if (g == post.word.toUpperCase()) {
    return PostCheck(PostCheckKind.right, post.copyWith(done: true, spelled: true, movedAt: at));
  }
  if (!isWord(g)) return PostCheck(PostCheckKind.notAWord, post);
  final tries = post.tries + 1;
  return PostCheck(
    PostCheckKind.wrong,
    post.copyWith(tries: tries, done: tries >= kPostTries, movedAt: at),
  );
}

/// The free Hint: the first letter goes in place and a star is lost. Once only.
Post? hint(Post post, {DateTime? now}) {
  if (post.done || !post.isSent || post.hintUsed) return null;
  return post.copyWith(hintUsed: true, movedAt: (now ?? DateTime.now()).toUtc());
}

/// Whether [guess] can be made from the post's letters (each tile once).
bool fitsLetters(Post post, String guess) {
  final have = <String, int>{};
  for (final c in post.letters.split('')) {
    have[c] = (have[c] ?? 0) + 1;
  }
  for (final c in guess.toUpperCase().split('')) {
    final n = have[c] ?? 0;
    if (n == 0) return false;
    have[c] = n - 1;
  }
  return true;
}

// ---------------------------------------------------------------------------
// Mr. W

/// Mr. W's post for [to]: one picture, the best good one, three times in four;
/// otherwise two (the best good one and the next good, or any other offered).
Post mrWSend(PostData data, Post post, Random rng, {DateTime? now}) {
  final w = data.wordOf(post.word);
  final goods = [
    for (final p in post.offered)
      if (w != null && w.isClue(p)) p,
  ];
  // "Best" is the order of the word's own list, the own picture first.
  if (w != null) {
    goods.sort((a, b) => w.clues.indexOf(a).compareTo(w.clues.indexOf(b)));
  }
  final first = goods.isNotEmpty ? goods.first : post.offered.first;
  final ids = <String>[first];
  if (rng.nextDouble() >= kMrWOnePictureChance) {
    final second = goods.length > 1
        ? goods[1]
        : post.offered.firstWhere((p) => p != first, orElse: () => first);
    if (second != first) ids.add(second);
  }
  return send(post, ids, now: now) ?? post;
}

/// How many wrong real words Mr. W makes before he gets [post] right: none if
/// a sent picture is one of the word's clues, otherwise one or two, and one at
/// most for a 2-picture post, so he never fails one.
int mrWWrongTries(PostData data, Post post, Random rng) {
  final w = data.wordOf(post.word);
  if (w != null && post.sent.any(w.isClue)) return 0;
  return post.sent.length >= 2 ? 1 : 1 + rng.nextInt(2);
}

/// Mr. W spells [post] now: the wrong real words he tries (other everyday words
/// of the same length), then the word. Returns the finished post.
Post mrWSpell(PostData data, Post post, bool Function(String) isWord, Random rng, {DateTime? now}) {
  var p = post;
  var wrong = mrWWrongTries(data, post, rng);
  final others = [
    for (final w in data.words)
      if (w.word.length == post.word.length && w.word != post.word) w.word,
  ]..shuffle(rng);
  for (final o in others) {
    if (wrong <= 0) break;
    final r = check(p, o, isWord, now: now);
    if (r.kind == PostCheckKind.wrong) {
      p = r.post;
      wrong--;
    }
  }
  return check(p, post.word, isWord, now: now).post;
}

/// Coins for a finished post: 10 each, 5 with Mr. W.
int postCoins({required bool withMrW}) => withMrW ? kPostCoinsMrW : kPostCoins;

/// Whether a post that has waited this long may be played by Mr. W's helper.
bool postNeedsHelp(Post post, DateTime now) {
  final at = post.movedAt;
  if (at == null || post.done) return false;
  return now.toUtc().difference(at) >= const Duration(hours: kPostHelpAfterHours);
}
