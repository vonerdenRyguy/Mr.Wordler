part of 'fair_controller.dart';

// Big Balloon (spec-29): where the balloon lives (with Mr. W, on this phone,
// or with your family online), whose turn it is, and how a link is saved.

/// Who a balloon is shared with. Alone, you and Mr. W take turns.
enum BalloonMode { mrW, phone, online }

/// The everyday words a balloon deals from, and the dictionary a link is
/// checked against. Tests override [balloonDataProvider].
class BalloonData {
  BalloonData({required this.words, required this.isWord});
  final BalloonWords words;
  final bool Function(String word) isWord;
}

final balloonDataProvider = FutureProvider<BalloonData>((ref) async {
  final list = await loadWordList();
  final json = jsonDecode(await rootBundle.loadString('assets/words/balloon_words.json')) as Map<String, dynamic>;
  return BalloonData(
    words: BalloonWords([for (final v in json.values) ...(v as List).cast<String>()]),
    isWord: (w) => list.contains(w.toLowerCase()),
  );
});

/// The balloon in play as you see it.
class BalloonTable {
  const BalloonTable({
    required this.mode,
    required this.balloon,
    required this.me,
    this.names = const {},
    this.people = 1,
  });
  final BalloonMode mode;
  final Balloon? balloon;

  /// Your seat (a player id; a uid online).
  final String me;
  final Map<String, String> names;

  /// How many people share it (sets the goal when a week starts).
  final int people;

  bool get withMrW => mode == BalloonMode.mrW;
  String nameOf(String who) => who == kBalloonMrW ? 'Mr. W' : (names[who] ?? 'Someone');
}

/// What someone else just did to the balloon, for the fair card: the last link
/// when it is not yours and not the game's own first word. Null when there is
/// nothing to say (or the balloon has lifted off).
String? balloonFeedLine(BalloonTable table) {
  final b = table.balloon;
  if (b == null || b.done || b.links.isEmpty) return null;
  final last = b.links.last;
  if (last.by == kBalloonGame || last.by == table.me) return null;
  final n = last.bags;
  return '${table.nameOf(last.by)} added ${last.word}, +$n ${n == 1 ? 'sandbag' : 'sandbags'}.';
}

/// The one balloon shared by the players of this phone, saved once for the
/// phone (`fairPhoneBalloon`).
class PhoneBalloon {
  const PhoneBalloon({this.balloon});
  final Balloon? balloon;

  Map<String, dynamic> toJson() => {if (balloon != null) 'balloon': balloon!.toJson()};

  static PhoneBalloon fromJson(Object? j) {
    if (j is! Map) return const PhoneBalloon();
    return PhoneBalloon(balloon: j['balloon'] is Map ? _readBalloon(j['balloon']) : null);
  }
}

class FairPhoneBalloonController extends SavedController<PhoneBalloon> {
  FairPhoneBalloonController() : super(const PhoneBalloon(), saveKey: prefsKey);

  static const prefsKey = 'fairPhoneBalloon';

  @override
  PhoneBalloon fromSaved(Object? json) => PhoneBalloon.fromJson(json);

  @override
  Object toSaved(PhoneBalloon state) => state.toJson();

  Balloon? get balloon => state.balloon;

  /// Keeps [next] (after a link, a new week or a new balloon).
  Future<void> save(Balloon next) async {
    await ready;
    await change(PhoneBalloon(balloon: next));
  }
}

final fairPhoneBalloonProvider =
    StateNotifierProvider<FairPhoneBalloonController, PhoneBalloon>((ref) => FairPhoneBalloonController());

final balloonTableProvider = Provider<BalloonTable>((ref) {
  final fair = ref.watch(fairProvider);
  final players = ref.watch(playersProvider);
  final online = ref.watch(familyOnlineProvider);
  if (_onlineFamily(online)) {
    return BalloonTable(
      mode: BalloonMode.online,
      balloon: online.balloon,
      me: online.account?.uid ?? '',
      names: {for (final m in online.family!.members) m.uid: m.name},
      people: online.family!.members.length,
    );
  }
  if (_phoneFamily(players, online)) {
    final phone = ref.watch(fairPhoneBalloonProvider);
    return BalloonTable(
      mode: BalloonMode.phone,
      balloon: phone.balloon,
      me: players.currentId,
      names: {for (final p in players.players) p.id: p.name},
      people: players.players.length,
    );
  }
  return BalloonTable(
    mode: BalloonMode.mrW,
    balloon: fair.mrWBalloon,
    me: players.currentId,
    names: {players.currentId: players.current.name},
  );
});

/// Saves a link, rolls the week, or starts the next balloon, in whichever
/// place the balloon lives.
abstract class BalloonActions {
  /// The balloon to show. Starts the first one, carries an unfinished one into
  /// a new week, and starts the next after a lift-off ([afterLiftOff] is true
  /// when this seat may start it now).
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  });

  /// Saves [next] (the balloon with your new link). False: somebody else added
  /// first, so nothing changed.
  Future<bool> add(Balloon next);
}

/// What [BalloonActions.refresh] does to [b] on [now]: null when nothing changes.
Balloon? refreshedBalloon(
  Balloon? b, {
  required DateTime now,
  required BalloonData data,
  required int people,
  required Random rng,
  required bool afterLiftOff,
  required int nextNumber,
  String idStart = 'b',
}) {
  final week = weekKeyOf(now);
  if (b == null) {
    return newBalloon(idStart: idStart, number: nextNumber, weekKey: week, people: people, rng: rng, words: data.words);
  }
  if (b.done) {
    if (afterLiftOff || b.weekKey != week) {
      return newBalloon(idStart: idStart, number: nextNumber, weekKey: week, people: people, rng: rng, words: data.words, prev: b);
    }
    return null;
  }
  return b.weekKey == week ? null : rollWeek(b, week, people: people);
}

class _MrWBalloonActions implements BalloonActions {
  _MrWBalloonActions(this._fair);
  final FairController _fair;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    await _fair.ready;
    final b = _fair.mrWBalloon;
    final next = refreshedBalloon(b,
        now: now, data: data, people: people, rng: rng, afterLiftOff: afterLiftOff, idStart: 'w', nextNumber: (b?.number ?? 0) + 1);
    if (next != null) await _fair.saveMrWBalloon(next);
  }

  @override
  Future<bool> add(Balloon next) async {
    await _fair.saveMrWBalloon(next);
    return true;
  }
}

class _PhoneBalloonActions implements BalloonActions {
  _PhoneBalloonActions(this._phone);
  final FairPhoneBalloonController _phone;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    await _phone.ready;
    final b = _phone.balloon;
    // A phone family waits for Monday after a lift-off, so everyone sees it go.
    final next = refreshedBalloon(b,
        now: now, data: data, people: people, rng: rng, afterLiftOff: false, idStart: 'p', nextNumber: (b?.number ?? 0) + 1);
    if (next != null) await _phone.save(next);
  }

  @override
  Future<bool> add(Balloon next) async {
    await _phone.save(next);
    return true;
  }
}

class _OnlineBalloonActions implements BalloonActions {
  _OnlineBalloonActions(this._ref);
  final Ref _ref;

  @override
  Future<void> refresh({
    required DateTime now,
    required BalloonData data,
    required int people,
    required Random rng,
    required bool afterLiftOff,
  }) async {
    // Worked out from the server's balloon, so two phones never start two.
    await _ref.read(familyOnlineProvider.notifier).changeBalloon((current) => refreshedBalloon(current,
        now: now,
        data: data,
        people: people,
        rng: rng,
        afterLiftOff: false,
        nextNumber: (current?.number ?? 0) + 1));
  }

  @override
  Future<bool> add(Balloon next) => _ref.read(familyOnlineProvider.notifier).changeBalloon((current) {
        if (current == null || current.id != next.id || current.links.length != next.links.length - 1) return null;
        return next;
      });
}

final balloonActionsProvider = Provider<BalloonActions>((ref) {
  final table = ref.watch(balloonTableProvider);
  if (table.mode == BalloonMode.online) return _OnlineBalloonActions(ref);
  if (table.mode == BalloonMode.phone) return _PhoneBalloonActions(ref.read(fairPhoneBalloonProvider.notifier));
  return _MrWBalloonActions(ref.read(fairProvider.notifier));
});

/// The lift-off this seat has not seen yet: the balloon itself when it is done,
/// else the one before it. Null when there is none (or you added no link to it).
Balloon? unseenLiftOff(Balloon? b, String me, List<String> seen) {
  if (b == null) return null;
  for (final c in [b, b.prev]) {
    if (c != null && c.done && !seen.contains(c.id) && c.people.contains(me)) return c;
  }
  return null;
}

/// Big Balloon waiting: you can add today's link, or a lift-off is waiting.
/// With no balloon yet, one is waiting to be started.
final balloonWaitingProvider = Provider<int>((ref) {
  ref.watch(todayKeyProvider);
  final table = ref.watch(balloonTableProvider);
  final fair = ref.watch(fairProvider);
  final b = table.balloon;
  if (b == null) return 1;
  var n = unseenLiftOff(b, table.me, fair.balloonSeen) == null ? 0 : 1;
  if (!b.done && !addedToday(b, table.me, utcDayKey(DateTime.now()))) n++;
  return n > 0 ? 1 : 0;
});
