import 'dart:math';

import '../fair/big_balloon.dart' show Balloon;
import '../fair/bottle_words.dart';
import '../fair/helter_skelter.dart' show Slide, SlideStep;
import '../play/play_turn.dart';
import '../play/round_game.dart';
import '../talk/talk.dart';
import '../settings/word_level.dart';
import '../villagers/planet_news.dart' show NewsWeek;
import 'bridges_online.dart';
import 'posts_online.dart';
import 'land_sync.dart';
import 'planet_slots.dart';
import 'planet_state.dart';
import 'roads.dart';
import 'town_square.dart';
import 'tugs_online.dart';
import 'week_goal.dart';

export 'bridges_online.dart';
export 'posts_online.dart';
export 'tugs_online.dart';
export 'land_sync.dart';
export 'lantern.dart';
export 'planet_slots.dart';
export 'planet_state.dart';
export 'roads.dart';
export 'town_square.dart';
export 'week_goal.dart';

// Family online (spec-08): the shapes of the data that live on the server,
// and the one interface the app talks to. FirebaseFamilyBackend is the real
// one; FakeFamilyBackend is an in-memory stand-in for tests.
//
// What goes online is only the shared bits: first name, color, word level,
// grown-up or not, and the day someone last played; since spec-09 also the
// family word's letters and each member's list of buildings. Since spec-19 the
// family shares one planet, so each member's settled words, cleared fog,
// buildings and villager names go too. Coins and puzzles stay on each phone.

/// How old someone is, which decides how they get in.
enum AgeGroup {
  /// Under 13: never gives an email; a grown-up's yes lets them in.
  child,

  /// 13 to 17: signs in, but can't say yes for others.
  teen,

  /// 18 and over: can start a family and say yes to new members.
  adult,
}

AgeGroup ageGroupFor({required int birthYear, required int birthMonth, required DateTime now}) {
  var age = now.year - birthYear;
  if (now.month < birthMonth) age -= 1;
  if (age < 13) return AgeGroup.child;
  if (age < 18) return AgeGroup.teen;
  return AgeGroup.adult;
}

AgeGroup? ageGroupFromName(String? name) {
  for (final g in AgeGroup.values) {
    if (g.name == name) return g;
  }
  return null;
}

enum SignInMethod { google, apple, email, child }

/// The email already has an account, made with the other sign-in button.
class OtherSignInNeeded implements Exception {
  const OtherSignInNeeded();
}

/// Google itself turned the sign-in down, with the internet working: the app's
/// key isn't the one saved in Firebase, or the phone has no Google services.
class GoogleSignInBroken implements Exception {
  const GoogleSignInBroken();
}

class OnlineAccount {
  const OnlineAccount({required this.uid, required this.method, this.email});

  final String uid;
  final SignInMethod method;
  final String? email;

  /// "n•••@example.com": enough to recognise, not enough to read out. Null for
  /// the made-up address Apple gives someone who hides theirs.
  String? get maskedEmail {
    final e = email;
    if (e == null || !e.contains('@') || e.endsWith('@privaterelay.appleid.com')) return null;
    final at = e.indexOf('@');
    return '${e.substring(0, 1)}•••${e.substring(at)}';
  }
}

/// What a player shares when they ask to join.
class MemberInfo {
  const MemberInfo({required this.name, required this.colorIndex, required this.level});

  final String name;
  final int colorIndex;
  final WordLevel level;
}

class OnlineMember {
  const OnlineMember({
    required this.uid,
    required this.name,
    required this.colorIndex,
    required this.level,
    required this.adult,
    this.playedDay,
    this.buildings = const {},
    this.newBuildings = const [],
    this.newOn,
    this.wants,
    this.wantsOn,
    this.seenOn,
    this.bottle,
    this.look,
  });

  final String uid;
  final String name;
  final int colorIndex;
  final WordLevel level;

  /// A grown-up: can say yes to new members and change the code.
  final bool adult;

  /// The UTC day (dailyDateKey) this member last finished a Daily.
  final String? playedDay;

  /// The buildings in this member's village: magic word -> how many
  /// (spec-09). Only this summary is shared, never the village itself.
  final Map<String, int> buildings;

  /// Buildings raised on the day [newOn].
  final List<String> newBuildings;
  final String? newOn;

  /// The letter this member asked the family for (spec-10), on [wantsOn].
  final String? wants;
  final String? wantsOn;

  /// The UTC day this member last opened the village or played the Daily
  /// (spec-19): it says who counts as active.
  final String? seenOn;

  /// How this member's Bottle Words went (spec-26), set when it opens.
  final BottleResult? bottle;

  /// How their character looks (PersonLook.code); null until they share it.
  final String? look;

  bool playedOn(String dayKey) => playedDay == dayKey;

  /// Their request, if it's from [dayKey] (requests last one day).
  String? wantsOnDay(String dayKey) => wantsOn == dayKey ? wants : null;

  OnlineMember copyWith({
    String? name,
    int? colorIndex,
    WordLevel? level,
    String? playedDay,
    Map<String, int>? buildings,
    List<String>? newBuildings,
    String? newOn,
    String? wants,
    String? wantsOn,
    String? seenOn,
    BottleResult? bottle,
    String? look,
    bool clearWants = false,
  }) =>
      OnlineMember(
        uid: uid,
        name: name ?? this.name,
        colorIndex: colorIndex ?? this.colorIndex,
        level: level ?? this.level,
        adult: adult,
        playedDay: playedDay ?? this.playedDay,
        buildings: buildings ?? this.buildings,
        newBuildings: newBuildings ?? this.newBuildings,
        newOn: newOn ?? this.newOn,
        wants: clearWants ? null : (wants ?? this.wants),
        wantsOn: clearWants ? null : (wantsOn ?? this.wantsOn),
        seenOn: seenOn ?? this.seenOn,
        bottle: bottle ?? this.bottle,
        look: look ?? this.look,
      );

  int get buildingCount => buildings.values.fold(0, (a, b) => a + b);

  List<String> newOnDay(String dayKey) => newOn == dayKey ? newBuildings : const [];
}

/// One day of the family word, online (spec-09). The word itself isn't
/// stored: every phone works it out from the date.
class FamilyDay {
  const FamilyDay({
    this.found = const {},
    this.solved = false,
    this.solvedEarly = false,
    this.solvedBy,
    this.streak = 0,
    this.missed = const [],
    this.guesses = const {},
  });

  /// Letters guessed today that are not in the word (spec-38).
  final List<String> missed;

  /// Guesses used today by each member, by uid; each person has
  /// [kWordGuessesPerDay] a day (spec-38).
  final Map<String, int> guesses;

  /// Letter positions uncovered, by the uid of the member who found them.
  final Map<String, List<int>> found;
  final bool solved;

  /// Found by a guess before all the letters were out.
  final bool solvedEarly;

  /// Who guessed it, or who uncovered the last letters.
  final String? solvedBy;

  /// Days in a row (this one included) the family found the word.
  final int streak;

  Set<int> get revealed => {for (final list in found.values) ...list};

  String? finderOf(int index) {
    for (final e in found.entries) {
      if (e.value.contains(index)) return e.key;
    }
    return null;
  }

  Map<String, dynamic> toData() => {
        'found': found,
        'solved': solved,
        'solvedEarly': solvedEarly,
        if (solvedBy != null) 'solvedBy': solvedBy,
        'streak': streak,
        'missed': missed,
        'guesses': guesses,
      };

  factory FamilyDay.fromData(Map<String, dynamic>? data) {
    if (data == null) return const FamilyDay();
    return FamilyDay(
      found: {
        for (final e in (data['found'] as Map? ?? const {}).entries)
          e.key as String: [for (final i in e.value as List) (i as num).toInt()],
      },
      solved: data['solved'] as bool? ?? false,
      solvedEarly: data['solvedEarly'] as bool? ?? false,
      solvedBy: data['solvedBy'] as String?,
      streak: (data['streak'] as num?)?.toInt() ?? 0,
      missed: [for (final l in (data['missed'] as List? ?? const [])) l as String],
      guesses: {
        for (final e in (data['guesses'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt(),
      },
    );
  }

  /// How many guesses [uid] has left today.
  int guessesLeft(String uid) => (kWordGuessesPerDay - (guesses[uid] ?? 0)).clamp(0, kWordGuessesPerDay);

  FamilyDay copyWith({
    Map<String, List<int>>? found,
    bool? solved,
    bool? solvedEarly,
    String? solvedBy,
    int? streak,
    List<String>? missed,
    Map<String, int>? guesses,
  }) =>
      FamilyDay(
        found: found ?? this.found,
        solved: solved ?? this.solved,
        solvedEarly: solvedEarly ?? this.solvedEarly,
        solvedBy: solvedBy ?? this.solvedBy,
        streak: streak ?? this.streak,
        missed: missed ?? this.missed,
        guesses: guesses ?? this.guesses,
      );
}

/// Guesses each person has a day at the family word (spec-38).
const int kWordGuessesPerDay = 2;

/// Every letter already tried today, right or wrong.
Set<String> lettersTried(FamilyDay day, String word) =>
    {...day.missed, for (final i in day.revealed) word[i].toUpperCase()};

/// [uid] guesses the letter [letter] (spec-38). A right letter fills every
/// slot it belongs in, found by [uid]; a wrong one is listed as missed. Costs
/// one of their guesses; a letter already tried, or no guesses left, changes
/// nothing. The last letter solves the day, and [yesterday] carries the streak.
FamilyDay guessLetterOn(
  FamilyDay day, {
  required String uid,
  required String letter,
  required String word,
  FamilyDay? yesterday,
}) {
  final l = letter.trim().toUpperCase();
  if (day.solved || day.guessesLeft(uid) == 0 || l.length != 1) return day;
  if (lettersTried(day, word).contains(l)) return day;
  final spots = [
    for (var i = 0; i < word.length; i++)
      if (word[i].toUpperCase() == l && !day.revealed.contains(i)) i,
  ];
  final guesses = {...day.guesses, uid: (day.guesses[uid] ?? 0) + 1};
  if (spots.isEmpty) return day.copyWith(missed: [...day.missed, l], guesses: guesses);
  final found = {
    ...day.found,
    uid: [...(day.found[uid] ?? const <int>[]), ...spots],
  };
  final done = {for (final list in found.values) ...list}.length >= word.length;
  return day.copyWith(
    found: found,
    guesses: guesses,
    solved: done,
    solvedBy: done ? uid : null,
    streak: done ? _streakAfter(yesterday) : 0,
  );
}

/// [uid] guesses the whole word (spec-38): right solves it early, wrong just
/// uses the guess.
FamilyDay guessWordOn(
  FamilyDay day, {
  required String uid,
  required String text,
  required String word,
  FamilyDay? yesterday,
}) {
  if (day.solved || day.guessesLeft(uid) == 0) return day;
  final guesses = {...day.guesses, uid: (day.guesses[uid] ?? 0) + 1};
  if (text.trim().toUpperCase() != word.toUpperCase()) return day.copyWith(guesses: guesses);
  final solved = solveByGuess(day, uid: uid, yesterday: yesterday);
  return solved.copyWith(guesses: guesses, missed: day.missed);
}

/// [uid] finishes their Daily: the day as it is afterwards. Their share is
/// the hidden letters (in [revealOrder]) split between everyone in
/// [memberUids] who hasn't played yet, rounded up, so the order people
/// play in never matters and the last one uncovers the rest. [yesterday]
/// carries the streak on.
FamilyDay uncoverShare(
  FamilyDay day, {
  required String uid,
  required List<int> revealOrder,
  required List<String> memberUids,
  FamilyDay? yesterday,
}) {
  if (day.solved || day.found.containsKey(uid)) return day;
  final revealed = day.revealed;
  final hidden = [
    for (final i in revealOrder)
      if (!revealed.contains(i)) i
  ];
  final everyone = {...memberUids, uid};
  final stillToPlay = everyone.where((u) => !day.found.containsKey(u)).length;
  final share = hidden.take((hidden.length / (stillToPlay < 1 ? 1 : stillToPlay)).ceil()).toList();
  final found = {...day.found, uid: share};
  final done = {for (final l in found.values) ...l}.length >= revealOrder.length;
  return FamilyDay(
    found: found,
    solved: done,
    solvedBy: done ? uid : null,
    streak: done ? _streakAfter(yesterday) : 0,
    missed: day.missed,
    guesses: day.guesses,
  );
}

/// A right guess: the day, found early (unchanged if already found).
FamilyDay solveByGuess(FamilyDay day, {required String uid, FamilyDay? yesterday}) {
  if (day.solved) return day;
  return FamilyDay(
    found: day.found,
    solved: true,
    solvedEarly: true,
    solvedBy: uid,
    streak: _streakAfter(yesterday),
    missed: day.missed,
    guesses: day.guesses,
  );
}

int _streakAfter(FamilyDay? yesterday) => (yesterday != null && yesterday.solved ? yesterday.streak : 0) + 1;

class JoinRequest {
  const JoinRequest({
    required this.uid,
    required this.name,
    required this.colorIndex,
    required this.level,
    required this.birthYear,
    required this.group,
  });

  final String uid;
  final String name;
  final int colorIndex;
  final WordLevel level;
  final int birthYear;
  final AgeGroup group;
}

class OnlineFamily {
  const OnlineFamily({
    required this.id,
    required this.name,
    required this.code,
    required this.members,
    this.requests = const [],
  });

  final String id;
  final String name;
  final String code;
  final List<OnlineMember> members;

  /// Only filled in for grown-ups (nobody else may read them).
  final List<JoinRequest> requests;

  /// The same family with [uid] looking like [look].
  OnlineFamily withLook(String uid, String look) => OnlineFamily(
        id: id,
        name: name,
        code: code,
        requests: requests,
        members: [for (final m in members) m.uid == uid ? m.copyWith(look: look) : m],
      );

  OnlineMember? member(String uid) {
    for (final m in members) {
      if (m.uid == uid) return m;
    }
    return null;
  }
}

/// What someone with the code sees before asking to join: the family's
/// name and its grown-ups' first names. Never the children's.
class FamilyPreview {
  const FamilyPreview({required this.familyId, required this.name, required this.adultNames});

  final String familyId;
  final String name;
  final List<String> adultNames;
}

/// Where a request to join stands, seen from the person who asked.
enum RequestStatus { waiting, accepted, declined }

/// The one way the app reaches the server. One instance per player on the
/// phone, so each player keeps their own sign-in.
abstract class FamilyBackend {
  /// The account this player is signed in with, if any.
  OnlineAccount? get account;

  /// Null when the person backed out of the Google sheet.
  Future<OnlineAccount?> signInWithGoogle();

  /// iPhones only. Null when the person backed out of Apple's sheet.
  Future<OnlineAccount?> signInWithApple();

  Future<void> sendEmailLink(String email);
  bool isEmailLink(String link);
  Future<OnlineAccount> finishEmailLink({required String email, required String link});

  /// For children under 13: an account with no email or name attached.
  Future<OnlineAccount> signInAsChild();

  Future<void> signOut();

  /// Saves the account's own birth year, age group and family (only this
  /// account can read it back). The family is left as it is unless
  /// [familyId] is given or [clearFamily] is set.
  Future<void> saveProfile({int? birthYear, AgeGroup? group, String? familyId, bool clearFamily = false});

  /// The family this account last joined, read back from its own profile:
  /// how a grown-up who signs out and back in finds their family again.
  Future<String?> savedFamilyId();

  /// Starts a family with this (grown-up) account as its first member.
  Future<OnlineFamily> createFamily({required String name, required MemberInfo me});

  Future<FamilyPreview?> findFamily(String code);

  Future<void> requestToJoin({
    required FamilyPreview family,
    required String code,
    required MemberInfo me,
    required int birthYear,
    required AgeGroup group,
  });

  Future<void> cancelRequest(String familyId);
  Stream<RequestStatus> watchRequest(String familyId);

  /// The family as it changes; ends with null if this account is removed.
  Stream<OnlineFamily?> watchFamily(String familyId);

  Future<void> approve(String familyId, JoinRequest request);
  Future<void> decline(String familyId, JoinRequest request);
  Future<void> updateMe(String familyId, MemberInfo me);
  Future<void> setPlayedDay(String familyId, String dayKey);
  Future<String> newCode(String familyId);
  Future<void> renameFamily(String familyId, String name);
  Future<void> removeMember(String familyId, String uid);
  Future<void> leave(String familyId);

  /// Leaves the family (if any) and deletes the account and its profile.
  Future<void> deleteAccount(String? familyId);

  // ---- The family word and map (spec-09) ----

  /// One day of the family word as it changes (an empty day until someone
  /// plays).
  Stream<FamilyDay> watchDay(String familyId, String dayKey);
  Future<FamilyDay> getDay(String familyId, String dayKey);

  /// Applies [change] to the day [dayKey] in one step on the server (so two
  /// phones finishing at once can't both take the same letters), reading
  /// [yesterdayKey] for the streak. Returns the day as saved.
  Future<FamilyDay> changeDay(
    String familyId,
    String dayKey, {
    required String yesterdayKey,
    required FamilyDay Function(FamilyDay today, FamilyDay yesterday) change,
  });

  /// Shares how this account's Bottle Words went (spec-26).
  Future<void> setBottleResult(String familyId, BottleResult result);

  /// Shares how this account's character looks (PersonLook.code).
  Future<void> setLook(String familyId, String look);

  /// Shares this account's buildings with the family.
  Future<void> updateBuildings(
    String familyId, {
    required Map<String, int> buildings,
    required List<String> newBuildings,
    required String newOn,
  });

  // ---- Helping (spec-10) ----

  /// The family's gifts and cheers from [days] (today and yesterday), as
  /// they change.
  Stream<List<FamilyNote>> watchNotes(String familyId, List<String> days);

  /// Sends a gift or cheer from this account. Returns it with its id.
  Future<FamilyNote> sendNote(String familyId, FamilyNote note);

  /// Deletes gifts and cheers sent to this account that aren't from
  /// [keepDays], so old ones don't pile up.
  Future<void> cleanUpNotes(String familyId, List<String> keepDays);

  /// Every bottle note in the family (any day: bottles wait until opened),
  /// as they change (spec-26).
  Stream<List<FamilyNote>> watchBottles(String familyId);

  /// Deletes one note you sent or received (an opened bottle).
  Future<void> deleteNote(String familyId, String id);

  // ---- Duck Pond (spec-27) ----

  /// The picks of everyone who has finished pond [day], by account id.
  Stream<Map<String, OnlinePondPick>> watchPond(String familyId, int day);

  /// Sends this account's three words for pond [day], once (a second call
  /// changes nothing).
  Future<void> submitPond(String familyId, int day, List<String> words, WordLevel level);

  /// Deletes pond days older than a week before [today].
  Future<void> cleanUpPonds(String familyId, int today);

  // ---- Helter Skelter (spec-28) ----

  /// Every slide of the family (the newest is the one in play), oldest first.
  Stream<List<Slide>> watchSlides(String familyId);

  /// Starts [fresh] (its id is `s1`, `s2`...). If that id exists already,
  /// someone started it first and nothing changes.
  Future<void> startSlide(String familyId, Slide fresh);

  /// Adds [step] (by this account) to slide [slideId] if it still has
  /// exactly [before] steps and is not finished. False means somebody else
  /// stepped first (nothing changed).
  Future<bool> addSlideStep(String familyId, String slideId, SlideStep step, int before);

  /// Deletes finished slides whose last step was over a week before [nowMs].
  Future<void> cleanUpSlides(String familyId, int nowMs);

  /// The family's Big Balloon (spec-29): null until someone starts one.
  Stream<Balloon?> watchBalloon(String familyId);

  /// Works out the balloon's next state with [change] from what is on the
  /// server right now, in one transaction, and writes it. [change] returns
  /// null for "nothing to do". True when something was written.
  Future<bool> changeBalloon(String familyId, Balloon? Function(Balloon? current) change);

  /// The family's Planet News of one Saturday (spec-46): null until somebody
  /// has watched it.
  Stream<NewsWeek?> watchNews(String familyId, String saturday);

  /// Works out that Saturday's next state with [change] from what is on the
  /// server right now, in one transaction, and writes it unless [change] gives
  /// null. What is on the server afterwards comes back.
  Future<NewsWeek?> changeNews(String familyId, String saturday, NewsWeek? Function(NewsWeek? current) change);

  /// Deletes the shows of other Saturdays than [saturday].
  Future<void> cleanUpNews(String familyId, String saturday);

  /// Asks the family for [letter] today, or takes the request back (null).
  Future<void> setWants(String familyId, String? letter, String dayKey);

  // ---- The Town Square (spec-13) ----

  /// The family's Town Square as it changes (empty until someone adds to it).
  Stream<TownSquare> watchSquare(String familyId);

  /// Applies [change] to the Town Square in one step on the server (since
  /// spec-19, only to retire it). Returns it as saved.
  Future<TownSquare> changeSquare(String familyId, TownSquare Function(TownSquare square) change);

  // ---- This week's goal (spec-19) ----

  /// The week [weekKey] as it changes (empty until someone plays or votes).
  Stream<FamilyWeek> watchWeek(String familyId, String weekKey);
  Future<FamilyWeek> getWeek(String familyId, String weekKey);

  /// Applies [change] to the week in one step on the server, so progress from
  /// two phones at once both counts. Returns it as saved.
  Future<FamilyWeek> changeWeek(String familyId, String weekKey, FamilyWeek Function(FamilyWeek now) change);

  // ---- One planet (spec-19) ----

  /// Everyone's harbor (uid -> slot), as it changes.
  Stream<Map<String, int>> watchSlots(String familyId);

  Future<Map<String, int>> getSlots(String familyId);

  /// Everyone's village on the planet (uid -> land), as it changes.
  Stream<Map<String, FamilyLand>> watchLands(String familyId);
  Future<Map<String, FamilyLand>> getLands(String familyId);

  /// Saves this account's own land.
  Future<void> putLand(String familyId, FamilyLand land);

  /// The clouds and the Lantern, as they change.
  Stream<PlanetState> watchPlanet(String familyId);

  /// Applies [change] to the planet's state in one step on the server.
  /// Returns it as saved.
  Future<PlanetState> changePlanet(String familyId, PlanetState Function(PlanetState now) change);

  /// The roads between family members' villages, as they change.
  Stream<List<Road>> watchRoads(String familyId);

  /// Saves [road] unless the two are joined already. This account must be one
  /// end of it and its maker.
  Future<void> createRoad(String familyId, Road road);

  /// Takes a harbor for this account in one step on the server (see
  /// [slotToClaim]), or returns the one it already holds. Null when the
  /// family is full.
  Future<int?> claimSlot(String familyId);

  /// This account opened the village or played today.
  Future<void> setSeen(String familyId, String dayKey);

  // ---- Word Bridge (spec-21) ----

  /// The bridges this account is one of the two people on, as they change.
  Stream<List<OnlineBridge>> watchBridges(String familyId);

  /// Starts a bridge with [partner] in one step: tries the ids
  /// `onlineBridgeId(me, partner, n)` from [from] up, and opens an
  /// unfinished one that is already there (so two phones starting at once
  /// land on the same bridge), else makes `make(id)` at the first free id.
  Future<OnlineBridge> startBridge(
    String familyId, {
    required String partner,
    required int from,
    required OnlineBridge Function(String id) make,
  });

  /// Applies [change] to bridge [id] in one step. [change] returns null to
  /// leave it as it is (someone else moved first). Returns it as saved.
  Future<OnlineBridge?> changeBridge(String familyId, String id, OnlineBridge? Function(OnlineBridge now) change);

  Future<void> deleteBridge(String familyId, String id);

  // ---- Picture Post (spec-30) ----

  /// The posts this account is one of the two people on, as they change.
  Stream<List<OnlinePost>> watchPosts(String familyId);

  /// Sends a new post, once: the id is `post.id`. Fails if it is already there.
  Future<OnlinePost> createPost(String familyId, OnlinePost post);

  /// Applies [change] to post [id] in one step. [change] returns null to leave
  /// it as it is. Returns it as saved.
  Future<OnlinePost?> changePost(String familyId, String id, OnlinePost? Function(OnlinePost now) change);

  Future<void> deletePost(String familyId, String id);

  // ---- Hide the hen and Draw it ----

  /// The turns this account is one of the two people of, as they change.
  Stream<List<PlayTurn>> watchPlays(String familyId);

  /// Sends a new turn, made by you. Fails if there is one of that id already.
  Future<void> createPlay(String familyId, PlayTurn turn);

  /// You found or guessed turn [id], after [tries].
  Future<void> finishPlay(String familyId, String id, int tries);

  Future<void> deletePlay(String familyId, String id);

  // ---- Pass it on and Who said it? (spec-48) ----

  /// The family's rounds, as they change.
  Stream<List<FamilyRound>> watchRounds(String familyId);

  /// Applies [change] to round [id] in one step (null: there is none yet).
  /// [change] returns null to leave it as it is. Returns it as saved.
  Future<FamilyRound?> changeRound(String familyId, String id, FamilyRound? Function(FamilyRound? now) change);

  Future<void> deleteRound(String familyId, String id);

  // ---- Family talk (talk/talk.dart, spec-48) ----

  /// The last messages, as they change (empty until somebody says something).
  Stream<Talk> watchTalk(String familyId);

  /// Applies [change] in one step; null leaves it as it is.
  Future<void> changeTalk(String familyId, Talk? Function(Talk now) change);

  /// Who isn't a grown-up but may type words of their own.
  Stream<Set<String>> watchTypers(String familyId);

  /// Grown-ups only.
  Future<void> setTypers(String familyId, Set<String> uids);

  // ---- Tug of Words (spec-25) ----

  /// The matches this account is one of the two people on, as they change.
  Stream<List<OnlineTug>> watchTugs(String familyId);

  /// Starts a match with [partner] in one step, naming it as bridges are
  /// named: opens an unfinished match found from [from] up, else makes
  /// `make(id)` at the first free id.
  Future<OnlineTug> startTug(
    String familyId, {
    required String partner,
    required int from,
    required OnlineTug Function(String id) make,
  });

  /// Applies [change] to match [id] in one step. [change] returns null to
  /// leave it as it is (someone else moved first).
  Future<OnlineTug?> changeTug(String familyId, String id, OnlineTug? Function(OnlineTug now) change);

  Future<void> deleteTug(String familyId, String id);
}

enum NoteKind { gift, cheer, bottle }

/// One member's three Duck Pond words for a day (spec-27).
class OnlinePondPick {
  const OnlinePondPick({required this.words, required this.level, this.at = 0});
  final List<String> words;
  final WordLevel level;
  final int at;
}

/// A gift (a letter for someone's village rack) or a cheer (a sticker)
/// from one family member to another (spec-10). Nothing is ever typed.
class FamilyNote {
  const FamilyNote({
    this.id = '',
    required this.kind,
    required this.from,
    required this.to,
    required this.day,
    this.letter,
    this.sticker,
    this.about,
    this.word,
    this.at = 0,
  });

  final String id;
  final NoteKind kind;
  final String from;
  final String to;

  /// The UTC day it was sent (dailyDateKey).
  final String day;

  /// A gift's letter, A-Z.
  final String? letter;

  /// A cheer's sticker id (see kStickers).
  final String? sticker;

  /// What a cheer is for: a building's word, or "family word". Optional.
  final String? about;

  /// A bottle's word (spec-26), 4 or 5 capital letters.
  final String? word;

  /// When it was sent, in milliseconds since 1970 (for newest first).
  final int at;

  Map<String, Object?> toData() => {
        'kind': kind.name,
        'from': from,
        'to': to,
        'day': day,
        if (letter != null) 'letter': letter,
        if (sticker != null) 'sticker': sticker,
        if (about != null) 'about': about,
        if (word != null) 'word': word,
        'at': at,
      };

  static FamilyNote? fromData(String id, Map<String, Object?> d) {
    final kind = NoteKind.values.where((k) => k.name == d['kind']).firstOrNull;
    final from = d['from'], to = d['to'], day = d['day'];
    if (kind == null || from is! String || to is! String || day is! String) return null;
    return FamilyNote(
      id: id,
      kind: kind,
      from: from,
      to: to,
      day: day,
      letter: d['letter'] as String?,
      sticker: d['sticker'] as String?,
      about: d['about'] as String?,
      word: d['word'] as String?,
      at: (d['at'] as num?)?.toInt() ?? 0,
    );
  }

  FamilyNote withId(String id) => FamilyNote(
      id: id, kind: kind, from: from, to: to, day: day, letter: letter, sticker: sticker, about: about, word: word, at: at);
}

// ---- Family codes ----------------------------------------------------------

/// Friendly words for the first half of a family code: easy to read out to
/// Nana over the phone, and nothing that could spell something rude.
const kCodeWords = [
  'BEAR', 'LION', 'FROG', 'DUCK', 'SEAL', 'WOLF', 'DEER', 'GOAT', 'LAMB', 'MOLE', //
  'CRAB', 'FISH', 'BIRD', 'MOON', 'STAR', 'TREE', 'LEAF', 'ROSE', 'SNOW', 'RAIN',
  'CAKE', 'PEAR', 'PLUM', 'KIWI', 'LAKE', 'HILL', 'SAND', 'BOAT', 'KITE', 'DRUM',
  'BELL', 'NEST', 'SEED', 'CORN', 'MINT', 'WAVE', 'POND', 'SHIP', 'LAMP', 'COAT',
];

/// A code like BEAR4821: a word and four digits (no 0 or 1, which look like
/// O and I).
String newFamilyCode(Random random) {
  final word = kCodeWords[random.nextInt(kCodeWords.length)];
  final digits = List.generate(4, (_) => 2 + random.nextInt(8)).join();
  return '$word$digits';
}

/// Uppercases, drops spaces and dashes. Null unless it looks like a code.
String? normalizeFamilyCode(String input) {
  final code = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return RegExp(r'^[A-Z]{4}[0-9]{4}$').hasMatch(code) ? code : null;
}

/// BEAR4821 -> "BEAR 4821".
String showFamilyCode(String code) => code.length == 8 ? '${code.substring(0, 4)} ${code.substring(4)}' : code;
