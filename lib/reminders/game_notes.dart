import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../fair/fair_controller.dart' show bottleClaimKey;
import '../fair/helter_skelter.dart' show Slide;
import '../fair/turn_news.dart';
import '../online/bridges_online.dart';
import '../online/family_online_models.dart' show FamilyNote, JoinRequest;
import '../online/posts_online.dart';
import '../online/tugs_online.dart';
import '../online/family_online_controller.dart' show FamilyOnlineController;
import '../play/play_turn.dart' show PlayTurn;
import '../play/round_game.dart' show FamilyRound;
import '../talk/talk.dart' show Talk;
import '../players/players.dart';
import 'reminder_controller.dart' show ReminderController;

// News from the fair's games with your family (Ryan, 2026-12-25): someone
// started a game with you, or answered your turn. Pure rules, and the phone's
// memory of which it has told. How they are shown is in game_notes_watch.dart
// (app open or just put away) and game_check.dart (app closed).

/// Everything the online games say right now.
class GamesNow {
  const GamesNow({
    this.tugs = const [],
    this.bridges = const [],
    this.posts = const [],
    this.plays = const [],
    this.rounds = const [],
    this.talk = const Talk(),
    this.bottles = const [],
    this.slides = const [],
    this.asks = const [],
  });

  final List<OnlineTug> tugs;
  final List<OnlineBridge> bridges;
  final List<OnlinePost> posts;
  final List<PlayTurn> plays;
  final List<FamilyRound> rounds;
  final Talk talk;
  final List<FamilyNote> bottles;
  final List<Slide> slides;

  /// People asking to join the family; only a grown-up's phone has any.
  final List<JoinRequest> asks;
}

/// One piece of news. [key] is told once; a newer one about the same [game]
/// takes the older one's place on the phone.
class GameNote {
  const GameNote({required this.key, required this.game, required this.title, required this.body, required this.who, this.scene = false, this.where = 'It waits for you in Games.'});

  final String key;
  final String game;
  final String title;
  final String body;

  /// Who played.
  final Player who;

  /// Home has a scene for it.
  final bool scene;

  /// Where to find it, for the strip shown while the app is open.
  final String where;

  /// Its number on the phone, clear of the reminders' (0 to 69, and 999).
  int get id => 1000 + game.codeUnits.fold(7, (h, c) => (h * 31 + c) % 100000);

  @override
  String toString() => '$key: $title / $body';
}

/// The news for [uid], oldest first. [member] is who a uid is, or null when
/// they have left the family; [claimed] is what the fair has already paid.
List<GameNote> gameNotes({
  required String uid,
  required GamesNow now,
  required Iterable<String> claimed,
  required Player? Function(String uid) member,
  int talkSeen = 0,
}) =>
    [
      // Family talk: one note, about the newest message not read yet.
      if (now.talk.unread(uid, talkSeen) case final unread when unread.isNotEmpty)
        if (member(unread.last.by) case final who?)
          GameNote(
            key: 'talk:${unread.last.n}',
            game: 'talk',
            who: who,
            title: '${who.name} says: ${unread.last.words}',
            body: unread.length > 1 ? 'Family talk. ${unread.length} new messages.' : 'Family talk.',
            where: 'It is in Talk, on the Family tab.',
          ),
      // They can do nothing until a grown-up says yes, so it is news.
      for (final a in now.asks)
        GameNote(
          key: 'join:${a.uid}',
          game: 'join:${a.uid}',
          who: Player(id: a.uid, name: a.name, colorIndex: a.colorIndex),
          title: '${a.name} wants to join your family!',
          body: 'Open the Family tab to say yes or not now.',
          where: 'Open the Family tab to say yes.',
        ),
      for (final b in now.bottles)
        if (b.to == uid && !claimed.contains(bottleClaimKey(b.id)))
          if (member(b.from) case final who?)
            GameNote(
              key: 'bottle:${b.id}',
              game: 'bottle:${b.id}',
              who: who,
              title: '${who.name} sent you a bottle!',
              body: 'Bottle Words. Open it and guess the word inside.',
            ),
      // The family's slide: only for someone who is on it already.
      for (final s in now.slides)
        if (s.steps.isNotEmpty && s.steps.last.by != uid && s.steps.any((x) => x.by == uid))
          if (member(s.steps.last.by) case final who?)
            GameNote(
              scene: true,
              key: 'slide:${s.id}:${s.steps.length}',
              game: 'slide:${s.id}',
              who: who,
              title: s.done ? '${who.name} finished the slide!' : '${who.name} slid down to ${s.lastWord}!',
              body: s.done ? 'Helter Skelter. Come and collect your stars.' : 'Helter Skelter. Your turn to change a letter.',
            ),
      for (final n in onlineTurnNews(
          uid: uid, tugs: now.tugs, bridges: now.bridges, posts: now.posts, plays: now.plays, rounds: now.rounds, claimed: claimed, member: member))
        GameNote(
          key: n.key,
          game: n.key.split(':').take(2).join(':'),
          who: n.partner,
          scene: true,
          title: n.headline,
          body: '${n.game}. ${n.line}',
        ),
    ];

/// Which news this phone has told a player, by app or by note.
class ToldNotes {
  const ToldNotes(this.prefix);

  /// The player's save prefix.
  final String prefix;

  static const key = 'gameNotesTold';

  /// Those of [notes] not told yet. A turn Home already played as a scene
  /// counts as told.
  Future<List<GameNote>> fresh(List<GameNote> notes) async {
    if (notes.isEmpty) return notes;
    final prefs = await SharedPreferences.getInstance();
    // The check that runs while the app is closed keeps the same list.
    await prefs.reload();
    final told = {...?prefs.getStringList('$prefix$key'), ...?prefs.getStringList('$prefix$turnScenesSeenKey')};
    return [for (final n in notes) if (!told.contains(n.key)) n];
  }

  Future<void> tell(Iterable<GameNote> notes) async {
    if (notes.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final all = {...?prefs.getStringList('$prefix$key'), for (final n in notes) n.key}.toList();
    await prefs.setStringList('$prefix$key', all.length > 120 ? all.sublist(all.length - 120) : all);
  }
}

/// Whether this phone may tell news of games while the app is put away. Not
/// asked yet: the same as Mr. W's other notes.
const kGameNotesOnKey = 'gameNotesOn';
bool gameNotesOn(SharedPreferences prefs) =>
    prefs.getBool(kGameNotesOnKey) ?? prefs.getBool(ReminderController.onKey) ?? false;

/// Who is in the family, kept beside the save so the check that runs while
/// the app is closed knows their names.
const _namesKey = 'gameNotesFamily';

String familyNames(Iterable<Player> members) => jsonEncode([for (final m in members) m.toJson()]);

Future<void> saveFamilyNames(String prefix, String names) async =>
    (await SharedPreferences.getInstance()).setString('$prefix$_namesKey', names);

/// A player's online family as this phone last knew it; null without one.
({String uid, String familyId, Map<String, Player> members, int talkSeen})? savedFamily(SharedPreferences prefs, String prefix) {
  try {
    final online = jsonDecode(prefs.getString('$prefix${FamilyOnlineController.prefsKey}') ?? '{}') as Map;
    final uid = online['uid'], fid = online['familyId'];
    if (uid is! String || fid is! String) return null;
    final members = [
      for (final m in jsonDecode(prefs.getString('$prefix$_namesKey') ?? '[]') as List)
        Player.fromJson(m as Map<String, dynamic>),
    ];
    final talkSeen = online['talkSeen'];
    return (uid: uid, familyId: fid, members: {for (final m in members) m.id: m}, talkSeen: talkSeen is int ? talkSeen : 0);
  } catch (_) {
    return null;
  }
}

/// The keys a saved fair has been paid for (a broken save has none).
List<String> claimedIn(String? fairSave) {
  if (fairSave == null) return const [];
  try {
    return [for (final c in ((jsonDecode(fairSave) as Map)['claimed'] as List? ?? const [])) c as String];
  } catch (_) {
    return const [];
  }
}
