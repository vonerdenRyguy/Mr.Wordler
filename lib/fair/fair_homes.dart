import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';
import '../village/magic_word.dart';
import '../village/village_save.dart';

// spec-44 B: each Letter Fair game has a home building in the village.
// Build it and the game gets a small helper (never more time, so playing
// together stays fair). Play the game and a villager gives a heart, once a
// day a game, paid the next time the village opens.

/// The games the Letter Fair offers (Ryan, 2026-12-25): the simplest two, good
/// for several people. The rest are kept to unlock later. A hidden game can't
/// be started, but one already going can be finished, and its save stays.
const Set<FairGame> kOpenFairGames = {FairGame.tug, FairGame.slide};

/// [kOpenFairGames]; the hidden games' own tests open them all.
Set<FairGame> openFairGames = kOpenFairGames;

/// The Letter Fair's games, each with its home building.
enum FairGame {
  bottle('DOCK', 'Bottle Words'),
  bridge('BRIDGE', 'Word Bridge'),
  tug('FORT', 'Tug of Words'),
  // POND isn't a building word yet (spec-44 D); the Well holds water till then.
  pond('WELL', 'Duck Pond'),
  slide('TOWER', 'Helter Skelter'),
  balloon('BALLOON', 'Big Balloon'),
  post('HOUSE', 'Picture Post');

  const FairGame(this.home, this.title);

  /// The building word that is this game's home.
  final String home;
  final String title;

  /// Whether the fair offers it now.
  bool get isOpen => openFairGames.contains(this);

  /// Its picture in assets/fair/pictures.
  String get picture => switch (this) {
        FairGame.bottle => 'wave',
        FairGame.bridge => 'bridge',
        FairGame.tug => 'trophy',
        FairGame.pond => 'duck',
        FairGame.slide => 'ladder',
        FairGame.balloon => 'balloon',
        FairGame.post => 'envelope',
      };

  /// The picture on its carnival card.
  String get art => switch (this) {
        FairGame.tug => 'assets/fair/tug.webp',
        FairGame.slide => 'assets/fair/tower.webp',
        _ => 'assets/fair/pictures/$picture.png',
      };

  /// The home building's name, as cards say it ("the Fort").
  String get homeName => magicWordFor(home)?.displayName ?? home;

  /// What the home building does for the game, said in a few words.
  String get helper => switch (this) {
        FairGame.bottle => 'One more letter shows at the start.',
        FairGame.bridge => 'Hint shows which letter to try straight away.',
        FairGame.tug => 'Hint points to a letter straight away.',
        FairGame.pond => 'Hint gives the meaning and a glowing duck at once.',
        FairGame.slide => 'Hint shows a closer word straight away.',
        FairGame.balloon => 'Hint lights the next letter straight away.',
        FairGame.post => 'Hint also tells you what the word means.',
      };

  /// The line a game shows when its home is built.
  String get helpLine => 'Your $homeName helps: $helper';

  /// The line a building card shows.
  String get cardLine => 'Helps at the carnival: $title. $helper';
}

/// The open Fair game this building word is the home of, if any.
FairGame? fairGameAt(String building) {
  for (final g in FairGame.values) {
    if (g.isOpen && g.home == building) return g;
  }
  return null;
}

/// Which games were played on which day, and which hearts were paid.
class FairHomesData {
  const FairHomesData({this.played = const {}, this.paid = const {}});

  /// Game name -> the last local day it was played / its heart was paid.
  final Map<String, String> played;
  final Map<String, String> paid;

  factory FairHomesData.fromJson(Map<String, dynamic> j) => FairHomesData(
        played: Map<String, String>.from(j['played'] as Map? ?? const {}),
        paid: Map<String, String>.from(j['paid'] as Map? ?? const {}),
      );

  Map<String, dynamic> toJson() => {'played': played, 'paid': paid};

  /// The games whose heart is waiting: played on a day not yet paid.
  List<FairGame> owed() => [
        for (final g in FairGame.values)
          if (played[g.name] != null && played[g.name] != paid[g.name]) g,
      ];
}

String _key() => PlayerKeys.of('fairHomesData');

Future<FairHomesData> loadFairHomes() async {
  final raw = (await SharedPreferences.getInstance()).getString(_key());
  if (raw == null) return const FairHomesData();
  try {
    return FairHomesData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return const FairHomesData();
  }
}

Future<void> _store(FairHomesData d) async =>
    (await SharedPreferences.getInstance()).setString(_key(), jsonEncode(d.toJson()));

/// [game] was played today (a word added, a game finished).
Future<void> recordFairPlay(FairGame game, {DateTime? now}) async {
  final d = await loadFairHomes();
  final day = dailyDateKey(now ?? DateTime.now());
  if (d.played[game.name] == day) return;
  await _store(FairHomesData(played: {...d.played, game.name: day}, paid: d.paid));
}

/// The hearts to give now: games played whose home stands in [standing].
/// Every owed game is marked paid, so a game whose home isn't built yet
/// doesn't save hearts up for later.
Future<List<FairGame>> takeFairHearts(Set<String> standing) async {
  final d = await loadFairHomes();
  final owed = d.owed();
  if (owed.isEmpty) return const [];
  await _store(FairHomesData(played: d.played, paid: {
    ...d.paid,
    for (final g in owed) g.name: d.played[g.name]!,
  }));
  return [
    for (final g in owed)
      if (standing.contains(g.home)) g
  ];
}

/// The Fair games whose home the player holding the phone has built. The
/// Fair page refreshes it each time it opens.
final fairHomesProvider = FutureProvider<Set<FairGame>>((ref) async {
  ref.watch(currentPlayerIdProvider);
  final save = await VillageSaveController().load();
  final built = save?.builtNow ?? const <String>{};
  return {
    for (final g in FairGame.values)
      if (built.contains(g.home)) g
  };
});

/// Whether [game]'s home is built (false while still loading). For taps and
/// other moments outside build.
bool hasFairHome(WidgetRef ref, FairGame game) => ref.read(fairHomesProvider).valueOrNull?.contains(game) ?? false;
