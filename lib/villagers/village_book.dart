import '../daily/daily_seed.dart';
import '../explore/island_map.dart';
import '../game/word_runs.dart';
import 'families.dart' show isKid, withBoysAndGirls;
import 'town_story.dart';
import 'villager_look.dart';
import 'wish.dart';

// The villagers who have moved in (spec-16), saved in the village save.
// Immutable: every change returns a new book, so the village screen can
// swap it in one setState and save it.

const kMaxHearts = 5;

/// Days of helping that fill the heart after the first [hearts]: the first
/// takes one, the last five, and a day counts once. A best friend takes 15.
int daysForHeart(int hearts) => hearts + 1;

/// What each number of hearts makes someone.
const kFriendNames = ['Just moved in', 'New friend', 'Friend', 'Good friend', 'Close friend', 'Best friend'];
const kWishCoins = 5;
const kWishXp = 10;
const kBestFriendCoins = 25;

class Villager {
  const Villager({
    required this.id,
    required this.name,
    required this.cell,
    this.hearts = 0,
    this.part = 0,
    this.helpedOn,
    this.wish,
    this.nextWishOn,
    this.granted = 0,
    this.movedInWord = '',
    this.presentClaimed = false,
    this.partner,
    this.since,
    this.look,
    this.house,
    bool? girl,
  }) : _girl = girl;

  /// The island map's special tile id (`v0`..`v19`).
  final String id;
  final String name;

  /// Where they moved in (their special tile's board cell). Never changes.
  final int cell;
  final int hearts;

  /// Days of helping in the heart that is filling now, and the last such day.
  final int part;
  final String? helpedOn;

  /// The wish they have now; null while they wait for tomorrow's.
  final Wish? wish;

  /// The Daily-day key (`2026-11-21`) on which the next wish arrives.
  final String? nextWishOn;

  /// Wishes that have come true.
  final int granted;

  /// The word that brought them home.
  final String movedInWord;
  final bool presentClaimed;

  /// Who they live with (families.dart), and the day they moved in together, or
  /// for a child the day they came.
  final String? partner, since;

  /// The look they were given (`VillagerLook.key`); null: as they came.
  final String? look;

  /// A square of the house they chose to live in (null: the nearest one).
  final int? house;

  // Null: as they were born (villager_look.dart).
  final bool? _girl;
  bool get girl => _girl ?? bornGirl(id);

  /// Whether it is settled which.
  bool get known => _girl != null;

  /// For talking about them.
  String get he => girl ? 'she' : 'he';
  String get him => girl ? 'her' : 'him';
  String get his => girl ? 'her' : 'his';

  bool get bestFriend => hearts >= kMaxHearts;

  String get friendName => kFriendNames[hearts.clamp(0, kMaxHearts)];

  /// How full the next heart is, 0 to 1.
  double get filling => bestFriend ? 0 : part / daysForHeart(hearts);

  /// Days of helping until the next heart (0 for a best friend).
  int get daysLeft => bestFriend ? 0 : daysForHeart(hearts) - part;

  bool helpedToday(DateTime now) => helpedOn == dailyDateKey(now);

  Villager copyWith({
    String? name,
    int? cell,
    int? hearts,
    int? part,
    String? helpedOn,
    Object? wish = _keep,
    Object? nextWishOn = _keep,
    int? granted,
    bool? presentClaimed,
    String? partner,
    String? since,
    String? look,
    Object? house = _keep,
    bool? girl,
  }) =>
      Villager(
        id: id,
        name: name ?? this.name,
        cell: cell ?? this.cell,
        hearts: hearts ?? this.hearts,
        part: part ?? this.part,
        helpedOn: helpedOn ?? this.helpedOn,
        wish: identical(wish, _keep) ? this.wish : wish as Wish?,
        nextWishOn: identical(nextWishOn, _keep) ? this.nextWishOn : nextWishOn as String?,
        granted: granted ?? this.granted,
        movedInWord: movedInWord,
        presentClaimed: presentClaimed ?? this.presentClaimed,
        partner: partner ?? this.partner,
        since: since ?? this.since,
        look: look ?? this.look,
        house: identical(house, _keep) ? this.house : house as int?,
        girl: girl ?? _girl,
      );

  /// The same villager with a new home cell (spec-18's move to Letterra).
  Villager moved(int newCell, {int? house}) => copyWith(cell: newCell, house: house);

  static const _keep = Object();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cell': cell,
        'hearts': hearts,
        if (part > 0) 'part': part,
        if (helpedOn != null) 'helpedOn': helpedOn,
        if (wish != null) 'wish': wish!.toJson(),
        if (nextWishOn != null) 'nextWishOn': nextWishOn,
        'granted': granted,
        'movedInWord': movedInWord,
        'presentClaimed': presentClaimed,
        if (partner != null) 'partner': partner,
        if (since != null) 'since': since,
        if (look != null) 'look': look,
        if (house != null) 'house': house,
        if (_girl != null) 'girl': _girl,
      };

  static Villager? fromJson(Object? raw) {
    if (raw is! Map) return null;
    try {
      return Villager(
        id: raw['id'] as String,
        name: raw['name'] as String,
        cell: raw['cell'] as int,
        hearts: ((raw['hearts'] as int?) ?? 0).clamp(0, kMaxHearts),
        part: raw['part'] as int? ?? 0,
        helpedOn: raw['helpedOn'] as String?,
        wish: Wish.fromJson(raw['wish']),
        nextWishOn: raw['nextWishOn'] as String?,
        granted: raw['granted'] as int? ?? 0,
        movedInWord: raw['movedInWord'] as String? ?? '',
        presentClaimed: raw['presentClaimed'] as bool? ?? false,
        partner: raw['partner'] as String?,
        since: raw['since'] as String?,
        look: raw['look'] as String?,
        house: raw['house'] as int?,
        girl: raw['girl'] as bool?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// What helping someone did to your friendship.
class Kindness {
  const Kindness({required this.book, this.gained = false, this.newHeart = false, this.becameBestFriend = false});

  final VillagerBook book;

  /// Their heart is a day fuller (once a day), and it is full now.
  final bool gained, newHeart, becameBestFriend;
}

/// A wish that just came true, for the reward moment.
class WishGranted {
  const WishGranted({
    required this.villager,
    required this.wish,
    required this.word,
    required this.kindness,
    this.homeBonus = 0,
  });

  /// The villager as they are now (hearts already added).
  final Villager villager;
  final Wish wish;
  final String word;
  final Kindness kindness;
  bool get becameBestFriend => kindness.becameBestFriend;

  /// Extra coins for living in a villager home (`HomeKind.wishBonus`).
  final int homeBonus;

  WishGranted withHome(int bonus) => WishGranted(
      villager: villager, wish: wish, word: word, kindness: kindness, homeBonus: bonus);

  int get coins => kWishCoins + homeBonus + (becameBestFriend ? kBestFriendCoins : 0);
  int get xp => kWishXp;
}

class VillagerBook {
  const VillagerBook([this.villagers = const [], this.notes = const TownNotes()]);

  final List<Villager> villagers;

  /// The story going on, and who is on their way (town_story.dart).
  final TownNotes notes;

  VillagerBook noting(TownNotes notes) => VillagerBook(villagers, notes);

  bool get isEmpty => villagers.isEmpty;
  int get count => villagers.length;

  Villager? byId(String id) {
    for (final v in villagers) {
      if (v.id == id) return v;
    }
    return null;
  }

  bool isMet(String id) => byId(id) != null;

  Set<String> get names => {for (final v in villagers) v.name};

  VillagerBook _replace(Villager v) =>
      VillagerBook([for (final o in villagers) o.id == v.id ? v : o], notes);

  /// [villager] moves in (once; a second call for the same id changes nothing).
  /// From now on they stay who they are and how they look, wherever your
  /// village goes.
  VillagerBook moveIn(Villager villager) => isMet(villager.id)
      ? this
      : VillagerBook([
          ...villagers,
          villager.copyWith(girl: villager.girl, look: villager.look ?? VillagerLook.of(villager.id).key),
        ], notes);

  /// [id] is a girl, or a boy, after all: hair to match. Not once they share
  /// their life with somebody (families.dart: one of each).
  VillagerBook turn(String id, {required bool girl}) {
    final v = byId(id);
    if (v == null || v.girl == girl || !canTurn(id)) return this;
    return dress(id, VillagerLook.of(id).asGirl(girl).key, girl: girl);
  }

  bool canTurn(String id) => byId(id)?.partner == null && !(notes.story?.about(id) ?? false);

  VillagerBook rename(String id, String name) {
    final v = byId(id);
    return v == null ? this : _replace(v.copyWith(name: name));
  }

  VillagerBook dress(String id, String look, {bool? girl}) {
    final v = byId(id);
    return v == null ? this : _replace(v.copyWith(look: look, girl: girl));
  }

  /// The looks given so far, by id.
  Map<String, String> get looks => {for (final v in villagers) if (v.look case final look?) v.id: look};

  /// Swaps [id]'s wish for [wish]: free, any time, as often as wanted, but
  /// only while they have one (after a wish comes true the next waits for
  /// tomorrow).
  VillagerBook swapWish(String id, Wish wish) {
    final v = byId(id);
    return v == null || v.wish == null ? this : _replace(v.copyWith(wish: wish));
  }

  /// Marks every villager's wish that [runs] make true, once each.
  ({VillagerBook book, List<WishGranted> granted}) checkWishes(
    List<WordRun> runs, {
    required DateTime now,
    required Ring Function(int cell) ringAt,
    int boardWidth = 500,
  }) {
    var book = this;
    final granted = <WishGranted>[];
    final tomorrow = dailyDateKey(addCalendarDays(now, 1));
    for (final v in villagers) {
      final wish = v.wish;
      if (wish == null) continue;
      final hit = runs.where((r) => wishMetBy(wish, r, homeCell: v.cell, ringAt: ringAt, boardWidth: boardWidth));
      if (hit.isEmpty) continue;
      final kind = book.thank(v.id, now);
      final updated = kind.book.byId(v.id)!.copyWith(wish: null, nextWishOn: tomorrow, granted: v.granted + 1);
      book = kind.book._replace(updated);
      granted.add(WishGranted(villager: updated, wish: wish, word: hit.first.word, kindness: kind));
    }
    return (book: book, granted: granted);
  }

  /// [id] was helped: their heart fills a little, once a day, and so does the
  /// story they are in. A best friend's hearts stay full.
  Kindness thank(String id, DateTime now) {
    final v = byId(id);
    if (v == null || isKid(id)) return Kindness(book: this);
    final today = dailyDateKey(now), on = story;
    final book = on != null && on.about(id) && !on.done && (on.on ?? '').compareTo(today) < 0
        ? noting(notes.copyWith(story: on.step(now)))
        : this;
    if (v.bestFriend || (v.helpedOn ?? '').compareTo(today) >= 0) return Kindness(book: book);
    final full = v.daysLeft <= 1, hearts = v.hearts + (full ? 1 : 0);
    final best = hearts >= kMaxHearts && !v.presentClaimed;
    return Kindness(
      book: book._replace(v.copyWith(
          hearts: hearts, part: full ? 0 : v.part + 1, helpedOn: today, presentClaimed: v.presentClaimed || best)),
      gained: true,
      newHeart: full,
      becameBestFriend: best,
    );
  }

  /// Gives a new wish to everyone whose day has come (`nextWishOn` is today
  /// or earlier). [newWish] picks one for a villager.
  VillagerBook refreshWishes(DateTime now, Wish Function(Villager v) newWish) {
    final today = dailyDateKey(now);
    var book = this;
    for (final v in villagers) {
      if (v.wish != null || isKid(v.id)) continue;
      final due = v.nextWishOn;
      if (due == null || due.compareTo(today) <= 0) {
        book = book._replace(v.copyWith(wish: newWish(v), nextWishOn: null));
      }
    }
    return book;
  }

  // The notes go in as one more entry, which an older version of the app skips.
  List<dynamic> toJson() => [for (final v in villagers) v.toJson(), if (!notes.isEmpty) {'notes': notes.toJson()}];

  /// [harbor] is where the village stands.
  static VillagerBook fromJson(Object? raw, {int harbor = 0}) {
    if (raw is! List) return const VillagerBook();
    return withBoysAndGirls(VillagerBook([
      for (final e in raw)
        if (Villager.fromJson(e) case final v?) v,
    ], [
      for (final e in raw)
        if (e case {'notes': final Map<dynamic, dynamic> n}) TownNotes.fromJson(n),
    ].firstOrNull ?? const TownNotes()), harbor);
  }
}
