part of 'fair_controller.dart';

// Games between two players who share this phone: Word Bridge and Tug of
// Words (Picture Post's are in fair_posts.dart).

/// Open fair games (bridges and tugs together) one person may have at a time.
const int kMaxOpenFairGames = 6;

/// A game between two players of this phone. [paid] lists who has collected the
/// finish; once both have, it goes.
abstract interface class PhoneGame<G> {
  String get id;
  List<String> get paid;
  G withPaid(List<String> paid);
  Map<String, Object> toJson();
}

/// The games of one kind between players of this phone. They are saved once for
/// the phone, not per player, so whoever holds it sees their own turns.
abstract class PhoneGamesController<G extends PhoneGame<G>> extends SavedController<List<G>> {
  PhoneGamesController({required super.saveKey}) : super(const []);

  G gameFrom(Map<String, dynamic> json);

  /// A game that can't be read (one from an older version) is left out.
  @override
  List<G> fromSaved(Object? json) => [
        for (final one in json as List)
          if (_tryRead(one) case final game?) game,
      ];

  G? _tryRead(Object? json) {
    try {
      return gameFrom(json as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Object toSaved(List<G> state) => [for (final game in state) game.toJson()];

  G? byId(String id) => state.where((game) => game.id == id).firstOrNull;

  /// [playerId] has collected finished game [id]; it goes once both have.
  Future<void> markPaid(String id, String playerId) async {
    await ready;
    final paid = {...?byId(id)?.paid, playerId}.toList();
    await change([
      for (final game in state)
        if (game.id != id) game else if (paid.length < 2) game.withPaid(paid),
    ]);
  }
}

/// A bridge between two players of this phone. Seat 0 started it and plays
/// first.
class PhoneBridge implements PhoneGame<PhoneBridge> {
  const PhoneBridge({required this.id, required this.seats, required this.game, this.paid = const []});
  @override
  final String id;
  final List<String> seats;
  final BridgeGame game;
  @override
  final List<String> paid;

  int seatOf(String playerId) => seats.indexOf(playerId);
  String partnerOf(String playerId) => seats[1 - seatOf(playerId)];

  /// Waiting on [playerId]: their turn, or finished and not yet collected.
  bool waitingOn(String playerId) =>
      seats.contains(playerId) &&
      (game.done
          ? !paid.contains(playerId)
          // One you started and haven't played yet isn't waiting on you.
          : game.turn == seatOf(playerId) && (game.planks.isNotEmpty || game.triedAgain));

  PhoneBridge withGame(BridgeGame game) => PhoneBridge(id: id, seats: seats, game: game, paid: paid);
  @override
  PhoneBridge withPaid(List<String> paid) => PhoneBridge(id: id, seats: seats, game: game, paid: paid);

  @override
  Map<String, Object> toJson() => {'id': id, 'seats': seats, 'game': game.toJson(), 'paid': paid};
  factory PhoneBridge.fromJson(Map<String, dynamic> j) => PhoneBridge(
        id: j['id'] as String,
        seats: [for (final s in j['seats'] as List) s as String],
        game: BridgeGame.fromJson(j['game'] as Map<String, dynamic>),
        paid: [for (final p in (j['paid'] as List? ?? const [])) p as String],
      );
}

/// Bridges between players of this phone, saved once for the phone
/// (`fairPhoneData`), so whoever holds it sees their own turns.
class FairPhoneController extends PhoneGamesController<PhoneBridge> {
  FairPhoneController() : super(saveKey: prefsKey);

  static const prefsKey = 'fairPhoneData';

  @override
  PhoneBridge gameFrom(Map<String, dynamic> json) => PhoneBridge.fromJson(json);

  /// The open bridge between [a] and [b], if any (one per pair).
  PhoneBridge? openBetween(String a, String b) {
    for (final x in state) {
      if (!x.game.done && x.seats.contains(a) && x.seats.contains(b)) return x;
    }
    return null;
  }

  /// A new bridge started by [me] with [partner]; an open one is reused.
  Future<PhoneBridge> start(String me, String partner, BridgeGame game, DateTime now) async {
    await ready;
    final open = openBetween(me, partner);
    if (open != null) return open;
    final bridge = PhoneBridge(id: 'f${now.millisecondsSinceEpoch}', seats: [me, partner], game: game);
    await change([...state, bridge]);
    return bridge;
  }

  Future<void> update(String id, BridgeGame game) => change([for (final b in state) b.id == id ? b.withGame(game) : b]);
}

final fairPhoneProvider = StateNotifierProvider<FairPhoneController, List<PhoneBridge>>((ref) => FairPhoneController());

/// A Tug of Words match between two players of this phone. Seat 0 started it.
class PhoneTug implements PhoneGame<PhoneTug> {
  const PhoneTug({required this.game, this.paid = const []});
  final TugGame game;
  @override
  final List<String> paid;

  @override
  String get id => game.id;
  bool has(String playerId) => game.seatOf(playerId) >= 0;
  String partnerOf(String playerId) => game.seats[1 - game.seatOf(playerId)].id;

  /// Waiting on [playerId]: their turn, or finished and not yet collected.
  bool waitingOn(String playerId) =>
      has(playerId) && (game.done ? !paid.contains(playerId) : game.waiting(game.seatOf(playerId)));

  @override
  PhoneTug withPaid(List<String> paid) => PhoneTug(game: game, paid: paid);

  @override
  Map<String, Object> toJson() => {'game': game.toJson(), 'paid': paid};
  factory PhoneTug.fromJson(Map<String, dynamic> j) => PhoneTug(
        game: TugGame.fromJson(j['game'] as Map<String, dynamic>),
        paid: [for (final p in (j['paid'] as List? ?? const [])) p as String],
      );
}

/// Matches between players of this phone, saved once for the phone under its
/// own key (`fairPhoneTugs`), so the bridges' save reads as before.
class FairPhoneTugController extends PhoneGamesController<PhoneTug> {
  FairPhoneTugController() : super(saveKey: prefsKey);

  static const prefsKey = 'fairPhoneTugs';

  @override
  PhoneTug gameFrom(Map<String, dynamic> json) => PhoneTug.fromJson(json);

  /// The open match between [a] and [b], if any (one per pair).
  PhoneTug? openBetween(String a, String b) {
    for (final t in state) {
      if (!t.game.done && t.has(a) && t.has(b)) return t;
    }
    return null;
  }

  /// Keeps the new match [game]; an open one between the two is reused.
  Future<PhoneTug> start(TugGame game) async {
    await ready;
    final open = openBetween(game.seats[0].id, game.seats[1].id);
    if (open != null) return open;
    final tug = PhoneTug(game: game);
    await change([...state, tug]);
    return tug;
  }

  Future<void> update(TugGame game) => change([for (final t in state) t.id == game.id ? PhoneTug(game: game, paid: t.paid) : t]);
}

final fairPhoneTugProvider =
    StateNotifierProvider<FairPhoneTugController, List<PhoneTug>>((ref) => FairPhoneTugController());
