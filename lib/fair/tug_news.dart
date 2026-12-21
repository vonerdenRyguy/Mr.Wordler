import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../letterra/planet.dart';
import '../letterra/planet_data.dart';
import '../online/family_online_controller.dart';
import '../online/family_villages.dart';
import '../players/players.dart';
import 'fair_controller.dart';
import 'tug_of_words.dart';
import 'tug_screen.dart';

/// A Tug of Words turn someone took while you were away: Home plays it as a
/// scene on your planet, once (Ryan, 2026-12-21).
class TugNews {
  const TugNews({required this.game, required this.kind, required this.seat, required this.partner});

  final TugGame game;

  /// With another player of this phone, or online.
  final TugWith kind;

  /// Yours; the other one has just pulled.
  final int seat;
  final Player partner;

  /// The scene of a turn is played once.
  String get key => '${kind.name}:${game.id}:${game.done ? 'end' : 'turn'}';

  int get theirPull => game.totalOf(1 - seat);

  /// Squares the flag stands on your side before they pull, and after.
  int get before => game.done ? ropeSquares(game.totalOf(seat)) : 0;
  int get after => ropeSquares((game.done ? game.totalOf(seat) : 0) - theirPull);
}

/// Turns the others have taken that you haven't answered (or, for a match they
/// played last, haven't seen the end of), oldest first. Mr. W plays straight
/// away, so his are never news.
List<TugNews> tugNews(WidgetRef ref) {
  final players = ref.read(playersProvider), me = ref.read(currentPlayerIdProvider);
  final online = ref.read(familyOnlineProvider), uid = online.account?.uid;
  final claimed = ref.read(fairProvider).claimed;
  bool theyJustPulled(TugGame g, int seat) => g.finished[1 - seat] && (!g.finished[seat] || g.first == seat);
  final out = [
    for (final t in ref.read(fairPhoneTugProvider))
      if (t.waitingOn(me) && theyJustPulled(t.game, t.game.seatOf(me)))
        if (players.byId(t.partnerOf(me)) case final p?)
          TugNews(game: t.game, kind: TugWith.phone, seat: t.game.seatOf(me), partner: phonePlanetPlayer(p)),
    if (uid != null)
      for (final t in online.tugs)
        if (t.has(uid) &&
            theyJustPulled(t.game, t.seatOf(uid)) &&
            !claimed.contains(tugClaimKey(t.id)) &&
            online.family?.member(t.partnerOf(uid)) != null)
          TugNews(
              game: t.game, kind: TugWith.online, seat: t.seatOf(uid), partner: familyPlayer(online, t.partnerOf(uid))),
  ];
  // (A stable order: two at the same moment stay as they came.)
  final at = {for (final (i, n) in out.indexed) n: i};
  return out..sort((a, b) => a.game.movedAt != b.game.movedAt ? a.game.movedAt - b.game.movedAt : at[a]! - at[b]!);
}

const _seenKey = 'tugScenesSeen';

/// The newest turn not shown yet, or null. All of them count as shown from now
/// on: only the newest gets a scene, the rest wait on the Games button.
Future<TugNews?> takeTugNews(WidgetRef ref) async {
  final key = PlayerKeys.of(_seenKey);
  final news = tugNews(ref);
  final prefs = await SharedPreferences.getInstance();
  final seen = prefs.getStringList(key) ?? const [];
  final fresh = [for (final n in news) if (!seen.contains(n.key)) n];
  if (fresh.isEmpty) return null;
  // Enough to remember: matches are tidied away after a week.
  final all = [...seen, for (final n in fresh) n.key];
  await prefs.setStringList(key, all.length > 60 ? all.sublist(all.length - 60) : all);
  return fresh.last;
}

/// The harbor the other's rope comes from: where their village is shown, else
/// where it will be.
int tugHarbor(PlanetData data, Player partner, Map<String, int>? slots) {
  for (final e in data.players.entries) {
    if (e.value.id == partner.id && e.key != data.mySlot) return e.key;
  }
  if (slots?[partner.id] case final s? when s != data.mySlot) return s;
  final next = [for (final d in const [1, 7, 2, 6, 3, 5, 4]) (data.mySlot + d) % kHarborSlots];
  return next.firstWhere((s) => !data.takenSlots.contains(s), orElse: () => next.first);
}
