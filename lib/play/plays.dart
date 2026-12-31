import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../explore/fog.dart';
import '../fair/fair_controller.dart';
import '../game/board_letters.dart';
import '../letterra/globe_painter.dart' show magicRunsOn;
import '../letterra/planet.dart';
import '../letterra/planet_data.dart';
import '../online/bridges_online.dart' show nextGameNumber;
import '../online/family_online_controller.dart';
import '../online/family_villages.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../screens/infinite_estate_screen.dart' show InfiniteEstateScreen;
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../util/saved_state.dart';
import '../village/magic_word.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import 'play_turn.dart';

// Where the turns of Hide the hen and Draw it are kept (on the phone, for a
// family that shares it, or in the online family), who there is to play with,
// and the village a hen hides in.

/// Turns between players of this phone, kept once for the phone so whoever
/// holds it finds their own.
class PhonePlays extends SavedController<List<PlayTurn>> {
  PhonePlays() : super(const [], saveKey: prefsKey);

  static const prefsKey = 'familyPlays';

  @override
  List<PlayTurn> fromSaved(Object? json) {
    final all = [
      for (final one in json as List)
        if (one case {'id': final String id, 'at': final int at})
          if (PlayTurn.fromData(id, one.cast<String, Object?>(), at: at) case final t?) t,
    ];
    final old = playsToTidy(all, DateTime.now()).toSet();
    return [for (final t in all) if (!old.contains(t.id)) t];
  }

  @override
  Object toSaved(List<PlayTurn> state) => [for (final t in state) {...t.toData(), 'id': t.id, 'at': t.at}];

  Future<void> put(PlayTurn turn) async {
    await ready;
    await change([for (final t in state) if (t.id != turn.id) t, turn.movedAt(DateTime.now().millisecondsSinceEpoch)]);
  }

  Future<void> remove(String id) async {
    await ready;
    await change([for (final t in state) if (t.id != id) t]);
  }
}

final phonePlaysProvider = StateNotifierProvider<PhonePlays, List<PlayTurn>>((ref) => PhonePlays());

/// The turns you are part of, and everyone you can play with.
class PlayTable {
  const PlayTable({required this.online, required this.me, this.people = const [], this.turns = const []});

  final bool online;

  /// You: a player id, or your account in an online family.
  final Player me;

  /// The others.
  final List<Player> people;
  final List<PlayTurn> turns;

  Player who(String id) =>
      id == me.id ? me : people.where((p) => p.id == id).firstOrNull ?? const Player(id: '', name: 'Someone', colorIndex: 1);

  PlayTurn? byId(String id) => turns.where((t) => t.id == id).firstOrNull;
}

final playTableProvider = Provider<PlayTable>((ref) {
  final online = ref.watch(familyOnlineProvider), players = ref.watch(playersProvider);
  final uid = online.account?.uid, family = online.family;
  if (online.stage == OnlineStage.member && uid != null && family != null) {
    final mine = myPlanetPlayer(players.current, online);
    return PlayTable(
      online: true,
      me: Player(id: uid, name: mine.name, colorIndex: mine.colorIndex, look: mine.look),
      people: [for (final m in family.members) if (m.uid != uid) familyPlayer(online, m.uid)],
      turns: online.plays,
    );
  }
  final me = players.currentId;
  return PlayTable(
    online: false,
    me: players.current,
    people: [for (final p in players.players) if (p.id != me) phonePlanetPlayer(p)],
    turns: [for (final t in ref.watch(phonePlaysProvider)) if (t.has(me)) t],
  );
});

/// What waits for you: a hen to find, a drawing to guess, or the end of a turn
/// you made. The oldest first.
final playWaitingProvider = Provider<List<PlayTurn>>((ref) {
  final table = ref.watch(playTableProvider), claimed = ref.watch(fairProvider).claimed;
  final now = DateTime.now(), me = table.me.id;
  return [
    for (final t in table.turns)
      if (table.people.any((p) => p.id == t.partnerOf(me)))
        if (t.waitsFor(me) || playEndWaits(t, me, claimed, now)) t,
  ]..sort((a, b) => a.at.compareTo(b.at));
});

/// Sends a turn, finishes one, and pays for it.
class PlayActions {
  PlayActions(this._ref);
  final Ref _ref;

  PlayTable get _table => _ref.read(playTableProvider);

  String _newId(PlayKind kind, String to) {
    final me = _table.me.id;
    return playId(kind, me, to,
        nextGameNumber([for (final t in _table.turns) if (t.kind == kind && t.between(me, to)) playNumber(t.id)], DateTime.now()));
  }

  /// False when it couldn't go.
  Future<bool> hideHen(String to, {required String place, required int x, required int y}) =>
      _send(PlayTurn.hen(id: _newId(PlayKind.hen, to), from: _table.me.id, to: to, place: place, x: x, y: y));

  Future<bool> sendDrawing(String to, {required String word, required String ink}) => _send(PlayTurn.drawing(
      id: _newId(PlayKind.draw, to),
      from: _table.me.id,
      to: to,
      word: word,
      letters: drawLetters(word, math.Random()),
      ink: ink));

  Future<bool> _send(PlayTurn turn) async {
    if (_table.online) return _ref.read(familyOnlineProvider.notifier).sendPlay(turn);
    await _ref.read(phonePlaysProvider.notifier).put(turn);
    return true;
  }

  /// You found it, or guessed it. Gives the coins.
  Future<int> finish(PlayTurn turn, int tries) async {
    _table.online
        ? await _ref.read(familyOnlineProvider.notifier).finishPlay(turn.id, tries)
        : await _ref.read(phonePlaysProvider.notifier).put(turn.finished(tries));
    return collect(turn);
  }

  /// Your coins for a turn that is over, once.
  Future<int> collect(PlayTurn turn) async {
    final portfolio = _ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final coins = await _ref.read(fairProvider.notifier).claimPlay(turn.id, DateTime.now());
    if (coins > 0) portfolio.addPlayReward(coins);
    return coins;
  }

  /// Takes a drawing down, for both of you.
  Future<void> takeDown(PlayTurn turn) async {
    _table.online
        ? await _ref.read(familyOnlineProvider.notifier).deletePlay(turn.id)
        : await _ref.read(phonePlaysProvider.notifier).remove(turn.id);
  }

  /// How well someone spells.
  Future<WordLevel> levelOf(String who) async {
    if (who == _table.me.id) return _ref.read(settingsProvider).wordLevel;
    if (_table.online) return _ref.read(familyOnlineProvider).family?.member(who)?.level ?? WordLevel.explorer;
    final player = _ref.read(playersProvider).byId(who);
    return (player == null ? null : await savedWordLevelOf(player)) ?? WordLevel.explorer;
  }

  /// The village of [who], to hide a hen in or look for one; null when there is
  /// nothing on it yet.
  Future<PlayVillage?> villageOf(String who) async {
    final online = _ref.read(familyOnlineProvider);
    final PlanetVillage? v;
    if (_table.online && who != _table.me.id) {
      final land = online.lands[who];
      v = land == null ? null : familyVillage(online, land);
    } else {
      final players = _ref.read(playersProvider);
      final player = who == _table.me.id ? players.current : players.byId(who);
      v = player == null ? null : await _saved(player);
    }
    return v == null || v.letters.isEmpty ? null : PlayVillage(v);
  }

  Future<PlanetVillage?> _saved(Player player) async {
    final raw = await VillageSaveController(prefix: player.prefix).load();
    if (raw == null) return null;
    final saved = migrateVillageSave(raw, rackSize: InfiniteEstateScreen.rackSize, planetSlot: raw.planetSlot ?? 0);
    final slot = saved.planetSlot ?? 0, letters = saved.boardCells.letters;
    return PlanetVillage(
      player: player,
      slot: slot,
      letters: letters,
      runs: magicRunsOn(letters, kept: saved.keptBuildings, turn: harborTurn(slot)),
      fog: saved.cleared == null ? null : FogMap.fromBase64(saved.cleared!),
      decor: saved.decor,
    );
  }
}

final playActionsProvider = Provider<PlayActions>(PlayActions.new);

/// Somebody's village alone on the planet.
class PlayVillage {
  PlayVillage(this.village) : planet = PlanetData.of(village);

  final PlanetVillage village;
  final PlanetData planet;

  int get slot => planet.mySlot;

  /// The buildings a picture can be taken at, each word once ('' is the middle
  /// of the letters, for a village with no building).
  late final List<String> places =
      village.runs.isEmpty ? const [''] : {for (final r in village.runs) r.word}.toList();

  /// The board square in the middle of the picture at [place]. A building that
  /// has gone since makes way for another.
  int cellOf(String place) {
    final run = village.runs.where((r) => r.word == place).firstOrNull ?? village.runs.firstOrNull;
    if (run != null) return run.cells[run.cells.length ~/ 2];
    final all = village.letters.keys.toList()..sort();
    return all[all.length ~/ 2];
  }

  /// "the barn", or null for a village without buildings.
  String? nameOf(String place) {
    final word = village.runs.any((r) => r.word == place) ? place : village.runs.firstOrNull?.word;
    return word == null ? null : 'the ${(magicWordFor(word)?.displayName ?? word).toLowerCase()}';
  }
}
