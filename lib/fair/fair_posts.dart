part of 'fair_controller.dart';

// Picture Post (spec-30): where posts live (with Mr. W, on this phone, or
// with your family online), whose turn it is, and how one is saved.

/// Who a post is shared with. Alone, you and Mr. W post to each other.
enum PostMode { mrW, phone, online }

/// The clue words and pictures, loaded once. Tests override it.
final postDataProvider = FutureProvider<PostData>((ref) async => PostData.fromJson(
      await rootBundle.loadString('assets/fair/post_words.json'),
      await rootBundle.loadString('assets/fair/pictures.json'),
    ));

/// The dictionary a guess is checked against. Tests override it.
final postIsWordProvider = FutureProvider<bool Function(String)>((ref) async {
  final list = await loadWordList();
  return (w) => list.contains(w.toLowerCase());
});

/// The posts you are part of, as you see them.
class PostTable {
  const PostTable({required this.mode, required this.me, this.names = const {}, this.posts = const []});
  final PostMode mode;

  /// Your seat (a player id; a uid online).
  final String me;
  final Map<String, String> names;
  final List<Post> posts;

  bool get withMrW => mode == PostMode.mrW;
  String nameOf(String who) => who == kPostMrW ? 'Mr. W' : (names[who] ?? 'Someone');

  /// Everyone you can post to (Mr. W when you are alone).
  List<String> get partners =>
      [for (final id in names.keys) if (id != me && id != kPostMrW) id, kPostMrW];

  Post? byId(String id) => posts.where((p) => p.id == id).firstOrNull;

  /// A post [partner] sent you that you have yet to spell.
  Post? incoming(String partner) {
    for (final p in posts) {
      if (p.from == partner && p.to == me && p.isSent && !p.done) return p;
    }
    return null;
  }

  /// Your post to [partner] that you have started and not yet sent.
  Post? draft(String partner) {
    for (final p in posts) {
      if (p.from == me && p.to == partner && !p.isSent && !p.done) return p;
    }
    return null;
  }

  /// Your post to [partner] that they are yet to spell.
  Post? outgoing(String partner) {
    for (final p in posts) {
      if (p.from == me && p.to == partner && p.isSent && !p.done) return p;
    }
    return null;
  }

  /// A finished post with [partner] whose result you haven't collected.
  Post? result(String partner, Set<String> claimed) {
    for (final p in posts) {
      if (p.done && !claimed.contains(postClaimKey(p.id)) && ((p.from == me && p.to == partner) || (p.to == me && p.from == partner))) {
        return p;
      }
    }
    return null;
  }
}

final postTableProvider = Provider<PostTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    final uid = online.account?.uid ?? '';
    return PostTable(
      mode: PostMode.online,
      me: uid,
      names: {for (final m in online.family!.members) m.uid: m.name, kPostMrW: 'Mr. W'},
      posts: [
        for (final p in online.posts) p.post,
        ...ref.watch(onlinePostDraftsProvider),
        ...fair.mrWPosts,
      ],
    );
  }
  if (_phoneFamily(players, online)) {
    return PostTable(
      mode: PostMode.phone,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name, kPostMrW: 'Mr. W'},
      posts: [for (final x in ref.watch(fairPhonePostProvider)) x.post, ...fair.mrWPosts],
    );
  }
  return PostTable(
    mode: PostMode.mrW,
    me: players.currentId,
    names: {players.currentId: players.current.name, kPostMrW: 'Mr. W'},
    posts: fair.mrWPosts,
  );
});

/// Posts an online player has started and not yet sent. They live only here:
/// a post goes to the server when it is sent.
final onlinePostDraftsProvider = StateProvider<List<Post>>((ref) => const []);

/// A post between two players of this phone.
class PhonePost implements PhoneGame<PhonePost> {
  const PhonePost({required this.post, this.paid = const []});
  final Post post;
  @override
  final List<String> paid;

  @override
  String get id => post.id;

  @override
  PhonePost withPaid(List<String> paid) => PhonePost(post: post, paid: paid);

  @override
  Map<String, Object> toJson() => {'post': post.toJson(), 'paid': paid};

  factory PhonePost.fromJson(Map<String, dynamic> j) => PhonePost(
        post: Post.fromJson(j['post'] as Map<String, dynamic>),
        paid: [for (final p in (j['paid'] as List? ?? const [])) p as String],
      );
}

/// Posts between players of this phone, saved once for the phone under its own
/// key (`fairPhonePosts`), so whoever holds it sees their own.
class FairPhonePostController extends PhoneGamesController<PhonePost> {
  FairPhonePostController() : super(saveKey: prefsKey);

  static const prefsKey = 'fairPhonePosts';

  @override
  PhonePost gameFrom(Map<String, dynamic> json) => PhonePost.fromJson(json);

  /// Keeps [post] (new, or after a step).
  Future<void> save(Post post) async {
    await ready;
    final old = state.where((x) => x.post.id == post.id).firstOrNull;
    await change([
      for (final x in state)
        if (x.post.id != post.id) x,
      PhonePost(post: post, paid: old?.paid ?? const []),
    ]);
  }
}

final fairPhonePostProvider =
    StateNotifierProvider<FairPhonePostController, List<PhonePost>>((ref) => FairPhonePostController());

/// Saves a post, and pays for a finished one, in whichever place posts live.
abstract class PostActions {
  /// A new post's id.
  String newId(String from, String to);

  /// Saves [post] (new, or after a step).
  Future<void> save(Post post);

  /// Pays finished [post] to you once; returns the coins.
  Future<int> collect(Post post, {required DateTime now});

  /// [who]'s word level (what their word and letters are made for).
  Future<WordLevel> levelOf(String who);
}

String _localPostId(String from, String to) => 'q${DateTime.now().millisecondsSinceEpoch}_${from.hashCode.abs() % 997}';

class _MrWPostActions implements PostActions {
  _MrWPostActions(this._fair, this._me, this._level);
  final FairController _fair;
  final String _me;
  final WordLevel _level;

  @override
  String newId(String from, String to) => _localPostId(from, to);

  @override
  Future<void> save(Post post) => _fair.saveMrWPost(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) =>
      _fair.claimPost(post.id, withMrW: true, stars: post.stars, pair: postPairId(_me, kPostMrW), now: now);

  @override
  Future<WordLevel> levelOf(String who) async => _level;
}

class _PhonePostActions implements PostActions {
  _PhonePostActions(this._ref, this._phone, this._fair, this._me);
  final Ref _ref;
  final FairPhonePostController _phone;
  final FairController _fair;
  final String _me;

  @override
  String newId(String from, String to) => _localPostId(from, to);

  @override
  Future<void> save(Post post) => _phone.save(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) async {
    final partner = post.from == _me ? post.to : post.from;
    final coins = await _fair.claimPost(post.id,
        withMrW: false, stars: post.stars, pair: postPairId(_me, partner), now: now);
    await _phone.markPaid(post.id, _me);
    return coins;
  }

  @override
  Future<WordLevel> levelOf(String who) async {
    final player = _ref.read(playersProvider).byId(who);
    return (player == null ? null : await savedWordLevelOf(player)) ?? WordLevel.wordsmith;
  }
}

class _OnlinePostActions implements PostActions {
  _OnlinePostActions(this._ref, this._fair, this._me);
  final Ref _ref;
  final FairController _fair;
  final String _me;

  @override
  String newId(String from, String to) {
    final online = _ref.read(familyOnlineProvider);
    final there = [
      for (final p in [...online.posts.map((x) => x.post), ..._ref.read(onlinePostDraftsProvider)])
        if ((p.from == from && p.to == to) || (p.from == to && p.to == from)) onlinePostNumber(p.id),
    ];
    return onlinePostId(from, to, nextGameNumber(there, DateTime.now()));
  }

  void _setDraft(Post post, {required bool keep}) {
    final drafts = _ref.read(onlinePostDraftsProvider);
    _ref.read(onlinePostDraftsProvider.notifier).state = [
      for (final d in drafts)
        if (d.id != post.id) d,
      if (keep) post,
    ];
  }

  @override
  Future<void> save(Post post) async {
    final controller = _ref.read(familyOnlineProvider.notifier);
    if (!post.isSent) {
      _setDraft(post, keep: true);
      return;
    }
    final there = controller.post(post.id);
    if (there == null) {
      final sent = await controller.sendPost(post);
      // Couldn't reach the family: the choice stays to send again.
      _setDraft(sent == null ? post.copyWith(sent: const []) : post, keep: sent == null);
    } else {
      await controller.stepPost(there.post, post);
    }
  }

  @override
  Future<int> collect(Post post, {required DateTime now}) {
    final partner = post.from == _me ? post.to : post.from;
    return _fair.claimPost(post.id, withMrW: false, stars: post.stars, pair: postPairId(_me, partner), now: now);
  }

  @override
  Future<WordLevel> levelOf(String who) async =>
      _ref.read(familyOnlineProvider).family?.member(who)?.level ?? WordLevel.wordsmith;
}

/// Posts with Mr. W live in your own save; the rest go where the family's do.
class _RoutedPostActions implements PostActions {
  _RoutedPostActions(this._mrW, this._other);
  final PostActions _mrW;
  final PostActions _other;

  bool _withMrW(Post p) => p.from == kPostMrW || p.to == kPostMrW;

  @override
  String newId(String from, String to) =>
      (from == kPostMrW || to == kPostMrW ? _mrW : _other).newId(from, to);

  @override
  Future<void> save(Post post) => (_withMrW(post) ? _mrW : _other).save(post);

  @override
  Future<int> collect(Post post, {required DateTime now}) => (_withMrW(post) ? _mrW : _other).collect(post, now: now);

  @override
  Future<WordLevel> levelOf(String who) => (who == kPostMrW ? _mrW : _other).levelOf(who);
}

final postActionsProvider = Provider<PostActions>((ref) {
  final table = ref.watch(postTableProvider);
  final fair = ref.read(fairProvider.notifier);
  final mrW = _MrWPostActions(fair, table.me, ref.read(settingsProvider).wordLevel);
  if (table.mode == PostMode.online) {
    return _RoutedPostActions(mrW, _OnlinePostActions(ref, fair, table.me));
  }
  if (table.mode == PostMode.phone) {
    return _RoutedPostActions(mrW, _PhonePostActions(ref, ref.read(fairPhonePostProvider.notifier), fair, table.me));
  }
  return mrW;
});

/// Picture Post waiting: a post to spell, or a finished one to collect.
final postWaitingProvider = Provider<int>((ref) {
  final table = ref.watch(postTableProvider);
  final claimed = ref.watch(fairProvider).claimed.toSet();
  var n = 0;
  for (final p in table.posts) {
    if (p.done) {
      if (!claimed.contains(postClaimKey(p.id)) && (p.from == table.me || p.to == table.me)) n++;
    } else if (p.isSent && p.to == table.me) {
      n++;
    }
  }
  return n;
});

/// Alone, Mr. W spells what you sent him and has a post for you. Called when
/// the fair opens.
Future<void> ensureMrWPosts(WidgetRef ref) async {
  final fairNotifier = ref.read(fairProvider.notifier);
  await fairNotifier.ready;
  await ref.read(settingsProvider.notifier).ready;
  final table = ref.read(postTableProvider);
  final data = await ref.read(postDataProvider.future);
  final rng = Random();
  for (final p in ref.read(fairProvider).mrWPosts) {
    if (p.to == kPostMrW && p.isSent && !p.done) {
      // The dictionary is only needed when Mr. W has something to spell.
      final isWord = await ref.read(postIsWordProvider.future);
      await fairNotifier.saveMrWPost(mrWSpell(data, p, isWord, rng));
    }
  }
  if (FairGame.post.isOpen && table.withMrW && !ref.read(fairProvider).mrWPosts.any((p) => p.from == kPostMrW)) {
    final level = ref.read(settingsProvider).wordLevel;
    final draft = newRound(data,
        id: _localPostId(kPostMrW, table.me), from: kPostMrW, to: table.me, spellerLevel: level, rng: rng);
    await fairNotifier.saveMrWPost(mrWSend(data, draft, rng));
  }
}
