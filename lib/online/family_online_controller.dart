import 'dart:async';
import 'dart:convert';
import 'dart:math' show max;

import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart' show addCalendarDays, dailyDateKey;
import '../fair/bottle_words.dart' show BottleResult, BottleSend, kBottlesWaiting;
import '../fair/duck_pond.dart' show pondDayNumber;
import '../fair/big_balloon.dart' show Balloon;
import '../fair/helter_skelter.dart' show Slide, SlideStep;
import '../fair/picture_post.dart' show Post;
import '../players/family_word.dart' show familyRevealOrder, kFamilyWordCoins, kFamilyWordEarlyCoins;
import '../play/play_turn.dart';
import '../play/round_game.dart';
import '../talk/talk.dart';
import '../players/players.dart';
import '../settings/word_level.dart' show WordLevel;
import '../fair/tug_of_words.dart' show TugGame, TugPlay;
import '../fair/word_bridge.dart' show BridgeGame;
import '../game/word_runs.dart' show WordRun;
import '../util/saved_state.dart';
import '../villagers/planet_news.dart' show NewsWeek, newsSaturday;
import 'family_online_models.dart';
import 'firebase_family_backend.dart';
import 'helping.dart';

// Family online for the player holding the phone (spec-08): their sign-in,
// their family, and a request to join that is waiting for a grown-up.
//
// Saved per player under PlayerKeys.of('familyOnlineData'), so the screens
// can show the family straight away and remember a request across restarts.
// The server is the truth; this is only what we last knew.

enum OnlineStage {
  /// Firebase isn't set up in this build (or failed to start).
  unavailable,

  /// Still reading the save / starting the backend.
  loading,

  signedOut,

  /// Signed in, not in a family and not waiting.
  noFamily,

  /// Asked to join; waiting for a grown-up's yes.
  waiting,

  /// In a family.
  member,
}

class FamilyOnlineState {
  const FamilyOnlineState({
    this.stage = OnlineStage.loading,
    this.account,
    this.birthYear,
    this.group,
    this.familyId,
    this.family,
    this.waitingFor,
    this.declined = false,
    this.emailSentTo,
    this.day,
    this.notes = const [],
    this.square,
    this.bridges = const [],
    this.tugs = const [],
    this.posts = const [],
    this.plays = const [],
    this.rounds = const [],
    this.talk = const Talk(),
    this.typers = const {},
    this.talkSeen = 0,
    this.bottles = const [],
    this.pond = const {},
    this.slides = const [],
    this.balloon,
    this.news,
    this.slots,
    this.lands = const {},
    this.roads = const [],
    this.planet,
    this.week,
    this.seenNotes = const {},
  });

  final OnlineStage stage;
  final OnlineAccount? account;
  final int? birthYear;
  final AgeGroup? group;
  final String? familyId;
  final OnlineFamily? family;

  /// The family a request is waiting on.
  final FamilyPreview? waitingFor;

  /// The last request was turned down (shown once, then cleared).
  final bool declined;

  /// An emailed sign-in link is on its way to this address.
  final String? emailSentTo;

  /// Today's family word online (spec-09), once it has loaded.
  final FamilyDay? day;

  /// Today's and yesterday's gifts and cheers in the family (spec-10).
  final List<FamilyNote> notes;

  /// The old Town Square (spec-13, retired by spec-19), once it has loaded.
  final TownSquare? square;

  /// This week's family goal (spec-19), once it has loaded.
  final FamilyWeek? week;

  /// Gifts and cheers this player has looked at (spec-24), by note id.
  final Set<String> seenNotes;

  /// Word Bridges this account is on (spec-21).
  final List<OnlineBridge> bridges;

  /// Picture Posts this account is on (spec-30).
  final List<OnlinePost> posts;

  /// Hide the hen and Draw it: the turns this account is one of the two of.
  final List<PlayTurn> plays;

  /// The family's rounds of Pass it on and Who said it? (spec-48).
  final List<FamilyRound> rounds;

  /// Family talk (spec-48): the last messages, who under 18 may type, and the
  /// number of the last message this player has seen.
  final Talk talk;
  final Set<String> typers;
  final int talkSeen;

  /// This player may type words of their own.
  bool get mayType => (me?.adult ?? false) || typers.contains(account?.uid);

  /// Messages from the others not seen yet.
  List<TalkMessage> get unreadTalk => talk.unread(account?.uid ?? '', talkSeen);

  /// How many wait in the talk: new ones, and for a grown-up those somebody
  /// asked about.
  int get talkWaiting => {
        for (final m in unreadTalk) m.n,
        if (me?.adult ?? false) for (final m in talk.toLookAt) m.n,
      }.length;

  /// Tug of Words matches this account is on (spec-25).
  final List<OnlineTug> tugs;

  /// Bottle Words bottles in the family (spec-26): sent, not yet opened.
  final List<FamilyNote> bottles;

  /// Today's Duck Pond picks (spec-27), by account id.
  final Map<String, OnlinePondPick> pond;

  /// The family's Helter Skelter slides (spec-28), oldest first; the last is in play.
  final List<Slide> slides;

  /// The family's Big Balloon (spec-29), or null until one is started.
  final Balloon? balloon;

  /// The story and the votes of the last Saturday's Planet News (spec-46), or
  /// null until somebody in the family has watched it.
  final NewsWeek? news;

  /// Everyone's harbor (spec-19), once it has loaded.
  final Map<String, int>? slots;

  /// This player's harbor, or null until they have one.
  int? get mySlot => slots?[account?.uid];

  /// Everyone's village on the family planet (uid -> land).
  final Map<String, FamilyLand> lands;

  /// The roads between family members' villages.
  final List<Road> roads;

  /// The clouds and the Lantern, once they have loaded.
  final PlanetState? planet;

  /// Whether this player shares the planet with others (and so waits for the
  /// clouds to open). On your own the Cloud Cap opens by reaching it.
  bool get sharesPlanet => stage == OnlineStage.member && (family == null || family!.members.length >= 2);

  /// The Great Lantern shines and your own pane is one of those glowing.
  bool get lanternShinesForMe =>
      sharesPlanet && (planet?.lanternLit ?? false) && (planet?.panes.containsKey(account?.uid) ?? false);

  /// The roads that start at this player's village.
  List<Road> get myRoads {
    final me = account?.uid;
    return me == null ? const [] : [for (final road in roads) if (road.has(me)) road];
  }

  /// Building bonuses shared with this player along their roads.
  ({bool farm}) get bonuses => sharedBonuses(account?.uid ?? '', roads, lands);

  /// The others' villages: current members only.
  List<FamilyLand> get familyLands {
    final me = account?.uid;
    final f = family;
    return [
      for (final land in lands.values)
        if (land.uid != me && (f == null || f.member(land.uid) != null)) land,
    ];
  }

  bool get isAdult => group == AgeGroup.adult;

  OnlineMember? get me {
    final a = account;
    return a == null ? null : family?.member(a.uid);
  }

  FamilyOnlineState copyWith({
    OnlineStage? stage,
    OnlineAccount? account,
    int? birthYear,
    AgeGroup? group,
    String? familyId,
    OnlineFamily? family,
    FamilyPreview? waitingFor,
    bool? declined,
    String? emailSentTo,
    FamilyDay? day,
    List<FamilyNote>? notes,
    TownSquare? square,
    List<OnlineBridge>? bridges,
    List<OnlineTug>? tugs,
    List<OnlinePost>? posts,
    List<PlayTurn>? plays,
    List<FamilyRound>? rounds,
    Talk? talk,
    Set<String>? typers,
    int? talkSeen,
    List<FamilyNote>? bottles,
    Map<String, OnlinePondPick>? pond,
    List<Slide>? slides,
    Balloon? balloon,
    NewsWeek? news,
    Map<String, int>? slots,
    Map<String, FamilyLand>? lands,
    List<Road>? roads,
    PlanetState? planet,
    FamilyWeek? week,
    Set<String>? seenNotes,
    bool clearFamily = false,
    bool clearWaiting = false,
    bool clearAccount = false,
    bool clearEmail = false,
  }) =>
      FamilyOnlineState(
        stage: stage ?? this.stage,
        account: clearAccount ? null : (account ?? this.account),
        birthYear: clearAccount ? null : (birthYear ?? this.birthYear),
        group: clearAccount ? null : (group ?? this.group),
        familyId: clearFamily ? null : (familyId ?? this.familyId),
        family: clearFamily ? null : (family ?? this.family),
        waitingFor: clearWaiting ? null : (waitingFor ?? this.waitingFor),
        declined: declined ?? this.declined,
        emailSentTo: clearEmail ? null : (emailSentTo ?? this.emailSentTo),
        day: clearFamily ? null : (day ?? this.day),
        notes: clearFamily ? const [] : (notes ?? this.notes),
        square: clearFamily ? null : (square ?? this.square),
        bridges: clearFamily ? const [] : (bridges ?? this.bridges),
        tugs: clearFamily ? const [] : (tugs ?? this.tugs),
        posts: clearFamily ? const [] : (posts ?? this.posts),
        plays: clearFamily ? const [] : (plays ?? this.plays),
        rounds: clearFamily ? const [] : (rounds ?? this.rounds),
        talk: clearFamily ? const Talk() : (talk ?? this.talk),
        typers: clearFamily ? const {} : (typers ?? this.typers),
        talkSeen: clearFamily ? 0 : (talkSeen ?? this.talkSeen),
        bottles: clearFamily ? const [] : (bottles ?? this.bottles),
        pond: clearFamily ? const {} : (pond ?? this.pond),
        slides: clearFamily ? const [] : (slides ?? this.slides),
        balloon: clearFamily ? null : (balloon ?? this.balloon),
        news: clearFamily ? null : (news ?? this.news),
        slots: clearFamily ? null : (slots ?? this.slots),
        lands: clearFamily ? const {} : (lands ?? this.lands),
        roads: clearFamily ? const [] : (roads ?? this.roads),
        planet: clearFamily ? null : (planet ?? this.planet),
        week: clearFamily ? null : (week ?? this.week),
        seenNotes: seenNotes ?? this.seenNotes,
      );
}

class FamilyOnlineController extends StateNotifier<FamilyOnlineState> {
  FamilyOnlineController({required Future<FamilyBackend?> backend, String? prefix, DateTime Function()? clock})
      : _prefix = prefix ?? PlayerKeys.prefix,
        _clock = clock ?? DateTime.now,
        super(const FamilyOnlineState()) {
    _ready = _start(backend);
  }

  static const prefsKey = 'familyOnlineData';
  final String _prefix;
  final DateTime Function() _clock;
  FamilyBackend? _backend;
  StreamSubscription<OnlineFamily?>? _familySub;
  StreamSubscription<RequestStatus>? _requestSub;
  StreamSubscription<FamilyDay>? _daySub;
  StreamSubscription<List<FamilyNote>>? _notesSub;
  StreamSubscription<TownSquare>? _squareSub;
  StreamSubscription<List<OnlineBridge>>? _bridgesSub;
  StreamSubscription<List<OnlineTug>>? _tugsSub;
  StreamSubscription<List<OnlinePost>>? _postsSub;
  StreamSubscription<List<PlayTurn>>? _playsSub;
  StreamSubscription<List<FamilyRound>>? _roundsSub;
  StreamSubscription<Talk>? _talkSub;
  StreamSubscription<Set<String>>? _typersSub;
  StreamSubscription<Map<String, OnlinePondPick>>? _pondSub;
  StreamSubscription<List<Slide>>? _slidesSub;
  StreamSubscription<Balloon?>? _balloonSub;
  StreamSubscription<NewsWeek?>? _newsSub;
  StreamSubscription<List<FamilyNote>>? _bottlesSub;
  StreamSubscription<Map<String, int>>? _slotsSub;
  StreamSubscription<Map<String, FamilyLand>>? _landsSub;
  StreamSubscription<List<Road>>? _roadsSub;
  StreamSubscription<PlanetState>? _planetSub;
  StreamSubscription<FamilyWeek>? _weekSub;
  String? _dayKey;
  bool _opening = false;

  /// Panes lit in a CLOUDS_TEST build, which never reach the server.
  PlanetState? _testPlanet;

  /// Roads being made right now, so one is never sent twice at once.
  final Set<String> _making = {};

  /// Sends this player's land, at most once a minute (spec-19).
  late final LandUploader _uploader = LandUploader((land) async {
    final fid = state.familyId;
    if (!mounted || !_inFamily || fid == null) throw StateError('not in a family');
    await _backend!.putLand(fid, land);
  }, clock: _clock);

  /// The family this player has seen the "Neighbours now!" card for, and
  /// whether their village slid to get there.
  String? _neighboursSeen;
  bool _villageSlid = false;

  /// Gifts already added to this player's village rack (spec-10).
  List<String> _claimedGifts = const [];
  late final Future<void> _ready;

  /// Family-word days this player has collected coins for (spec-09).
  List<String> _paidDays = const [];
  Future<int>? _claiming;

  /// Buildings waiting to be sent once the family has loaded.
  Map<String, int>? _pendingBuildings;

  /// How this player's character looks here; what the family has of it may be
  /// older. [_lookSent] is the last one sent, so a refusal isn't tried again
  /// and again.
  String? _myLook, _lookSent;

  /// The email the link was sent to, kept until the link comes back.
  String? _pendingEmail;

  Future<void> get ready => _ready;
  FamilyBackend? get backend => _backend;

  String get _key => '$_prefix$prefsKey';

  Future<void> _start(Future<FamilyBackend?> backendFuture) async {
    FamilyBackend? backend;
    try {
      backend = await backendFuture;
    } catch (_) {
      backend = null;
    }
    if (!mounted) return;
    _backend = backend;
    if (backend == null) {
      state = const FamilyOnlineState(stage: OnlineStage.unavailable);
      return;
    }
    final saved = await _readSave(_key);
    if (!mounted) return;
    _pendingEmail = saved['pendingEmail'] as String?;
    _paidDays = [for (final d in (saved['paidWordDays'] as List? ?? const [])) d as String];
    _claimedGifts = [for (final d in (saved['claimedGifts'] as List? ?? const [])) d as String];
    _neighboursSeen = saved['neighboursSeen'] as String?;
    _paidWeeks = [for (final w in (saved['paidGoalWeeks'] as List? ?? const [])) w as String];
    if (saved['goalPending'] case final Map pending) {
      _pendingWeek = pending['week'] as String?;
      _pendingGoal = {
        for (final k in GoalKind.values)
          if (pending[k.name] case final num n) k: n.toInt(),
      };
    }
    _villageSlid = saved['villageSlid'] as bool? ?? false;
    final seen = saved['squareSeen'];
    if (seen is Map && seen['familyId'] is String && seen['count'] is int) {
      _squareSeen = (familyId: seen['familyId'] as String, count: seen['count'] as int);
    }
    final account = backend.account;
    if (account == null) {
      state = FamilyOnlineState(stage: OnlineStage.signedOut, emailSentTo: _pendingEmail);
      return;
    }
    final waiting = saved['waitingFamilyId'] as String?;
    state = FamilyOnlineState(
      stage: OnlineStage.noFamily,
      account: account,
      birthYear: saved['birthYear'] as int?,
      group: ageGroupFromName(saved['group'] as String?),
      seenNotes: {for (final id in (saved['seenNotes'] as List? ?? const [])) id as String},
      talkSeen: saved['talkSeen'] as int? ?? 0,
    );
    final familyId = saved['familyId'] as String?;
    if (familyId != null) {
      _watchFamily(familyId);
    } else if (waiting != null) {
      _watchRequest(FamilyPreview(
        familyId: waiting,
        name: saved['waitingFamilyName'] as String? ?? 'your family',
        adultNames: [for (final n in (saved['waitingAdultNames'] as List? ?? const [])) n as String],
      ));
    }
  }

  static Future<Map<String, dynamic>> _readSave(String key) async =>
      await readSaved(key, (json) => json as Map<String, dynamic>) ?? const {};

  Future<void> _save() {
    final s = state;
    return writeSaved(
      _key,
      {
        if (s.birthYear != null) 'birthYear': s.birthYear,
        if (s.group != null) 'group': s.group!.name,
        if (s.familyId != null) 'familyId': s.familyId,
        if (s.waitingFor != null) ...{
          'waitingFamilyId': s.waitingFor!.familyId,
          'waitingFamilyName': s.waitingFor!.name,
          'waitingAdultNames': s.waitingFor!.adultNames,
        },
        if (_pendingEmail != null) 'pendingEmail': _pendingEmail,
        // So other players on this phone can tell this account is here.
        if (s.account != null) 'uid': s.account!.uid,
        if (_paidDays.isNotEmpty) 'paidWordDays': _paidDays,
        if (_claimedGifts.isNotEmpty) 'claimedGifts': _claimedGifts,
        if (s.seenNotes.isNotEmpty) 'seenNotes': s.seenNotes.toList(),
        if (s.talkSeen > 0) 'talkSeen': s.talkSeen,
        if (_squareSeen != null) 'squareSeen': {'familyId': _squareSeen!.familyId, 'count': _squareSeen!.count},
        if (_neighboursSeen != null) 'neighboursSeen': _neighboursSeen,
        if (_villageSlid) 'villageSlid': true,
        if (_paidWeeks.isNotEmpty) 'paidGoalWeeks': _paidWeeks,
        if (_pendingWeek != null)
          'goalPending': {'week': _pendingWeek, for (final e in _pendingGoal.entries) e.key.name: e.value},
      },
    );
  }

  /// The online uid of each player on this phone who is signed in:
  /// uid -> player id. Read from each player's own save.
  static Future<Map<String, String>> localUids(List<Player> players) async {
    final out = <String, String>{};
    for (final p in players) {
      if ((await _readSave('${p.prefix}$prefsKey'))['uid'] case final String uid) out[uid] = p.id;
    }
    return out;
  }

  void _watchFamily(String familyId) {
    _requestSub?.cancel();
    _requestSub = null;
    _familySub?.cancel();
    state = state.copyWith(stage: OnlineStage.member, familyId: familyId, clearWaiting: true);
    _familySub = _backend!.watchFamily(familyId).listen((family) {
      if (!mounted) return;
      if (family == null) {
        // Removed from the family, or it was closed.
        _familySub?.cancel();
        _familySub = null;
        _stopDay();
        _uploader.reset();
        state = state.copyWith(stage: OnlineStage.noFamily, clearFamily: true);
        _save();
        _backend?.saveProfile(clearFamily: true).catchError((Object _) {});
        return;
      }
      final first = state.family == null || _daySub == null;
      final mine = _myLook, uid = state.account?.uid;
      // This phone always shows its own player as they are here.
      final shown = mine == null || uid == null ? family : family.withLook(uid, mine);
      state = state.copyWith(stage: OnlineStage.member, familyId: familyId, family: shown);
      if (mine != null && uid != null && family.member(uid)?.look != mine) unawaited(_sendLook(mine));
      unawaited(openCloudsIfJoined());
      unawaited(_shineIfComplete());
      if (first) {
        watchToday();
        // The account's uid goes into the save for the other players here.
        _save();
      }
      final pending = _pendingBuildings;
      if (pending != null) {
        _pendingBuildings = null;
        syncBuildings(pending);
      }
    }, onError: (Object _) {});
  }

  // ---- The family word and map (spec-09) ----

  void _stopDay() {
    unawaited(_squareSub?.cancel());
    _squareSub = null;
    unawaited(_bridgesSub?.cancel());
    _bridgesSub = null;
    unawaited(_tugsSub?.cancel());
    _tugsSub = null;
    unawaited(_postsSub?.cancel());
    _postsSub = null;
    unawaited(_playsSub?.cancel());
    _playsSub = null;
    unawaited(_roundsSub?.cancel());
    _roundsSub = null;
    unawaited(_talkSub?.cancel());
    _talkSub = null;
    unawaited(_typersSub?.cancel());
    _typersSub = null;
    unawaited(_bottlesSub?.cancel());
    _bottlesSub = null;
    unawaited(_pondSub?.cancel());
    _pondSub = null;
    unawaited(_slidesSub?.cancel());
    _slidesSub = null;
    unawaited(_balloonSub?.cancel());
    _balloonSub = null;
    unawaited(_newsSub?.cancel());
    _newsSub = null;
    unawaited(_daySub?.cancel());
    _daySub = null;
    unawaited(_notesSub?.cancel());
    _notesSub = null;
    unawaited(_slotsSub?.cancel());
    _slotsSub = null;
    unawaited(_landsSub?.cancel());
    _landsSub = null;
    unawaited(_roadsSub?.cancel());
    _roadsSub = null;
    unawaited(_planetSub?.cancel());
    _planetSub = null;
    unawaited(_weekSub?.cancel());
    _weekSub = null;
    _dayKey = null;
  }

  /// Follows today's family word. Cheap to call often: it only starts again
  /// when the day has changed.
  void watchToday() {
    final fid = state.familyId;
    if (state.stage != OnlineStage.member || fid == null || _backend == null) return;
    final key = dailyDateKey(_clock());
    if (_dayKey == key && _daySub != null) return;
    _stopDay();
    _watchSquare(fid);
    _watchBridges(fid);
    _watchTugs(fid);
    _watchPosts(fid);
    _watchPlays(fid);
    _watchRounds(fid);
    _watchTalk(fid);
    _watchPlanet(fid);
    _watchWeek(fid, weekKeyFor(_clock()));
    _dayKey = key;
    state = state.copyWith(day: const FamilyDay());
    _daySub = _backend!.watchDay(fid, key).listen((day) {
      if (mounted && _dayKey == key) state = state.copyWith(day: day);
    }, onError: (Object _) {});
    // Gifts and cheers (spec-10): today's and yesterday's.
    final days = [key, _yesterdayKey(_clock())];
    _notesSub = _backend!.watchNotes(fid, days).listen((notes) {
      if (mounted && _dayKey == key) state = state.copyWith(notes: notes);
    }, onError: (Object _) {});
    unawaited(_backend!.cleanUpNotes(fid, days).catchError((Object _) {}));
    _bottlesSub = _backend!.watchBottles(fid).listen((bottles) {
      if (mounted && _dayKey == key) state = state.copyWith(bottles: bottles);
    }, onError: (Object _) {});
    // Duck Pond (spec-27): today's picks; ponds over a week old go.
    final pondDay = pondDayNumber(_clock());
    state = state.copyWith(pond: const {});
    _pondSub = _backend!.watchPond(fid, pondDay).listen((pond) {
      if (mounted && _dayKey == key) state = state.copyWith(pond: pond);
    }, onError: (Object _) {});
    unawaited(_backend!.cleanUpPonds(fid, pondDay).catchError((Object _) {}));
    // Helter Skelter (spec-28): the family's slides; finished ones go after a week.
    state = state.copyWith(slides: const []);
    _slidesSub = _backend!.watchSlides(fid).listen((slides) {
      if (mounted && _dayKey == key) state = state.copyWith(slides: slides);
    }, onError: (Object _) {});
    unawaited(_backend!.cleanUpSlides(fid, _clock().millisecondsSinceEpoch).catchError((Object _) {}));
    // Big Balloon (spec-29): the family's one balloon.
    _balloonSub = _backend!.watchBalloon(fid).listen((balloon) {
      if (mounted && _dayKey == key && balloon != null) state = state.copyWith(balloon: balloon);
    }, onError: (Object _) {});
    // Planet News (spec-46): the last Saturday's; older ones go.
    final saturday = newsSaturday(_clock());
    _newsSub = _backend!.watchNews(fid, saturday).listen((news) {
      if (mounted && _dayKey == key && news != null) state = state.copyWith(news: news);
    }, onError: (Object _) {});
    unawaited(_backend!.cleanUpNews(fid, saturday).catchError((Object _) {}));
  }

  // ---- One planet (spec-19) ----

  void _watchPlanet(String familyId) {
    _slotsSub = _backend!.watchSlots(familyId).listen((slots) {
      if (mounted && state.familyId == familyId) state = state.copyWith(slots: slots);
    }, onError: (Object _) {});
    _landsSub = _backend!.watchLands(familyId).listen((lands) {
      if (mounted && state.familyId == familyId) state = state.copyWith(lands: lands);
    }, onError: (Object _) {});
    _roadsSub = _backend!.watchRoads(familyId).listen((roads) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(roads: roads);
      unawaited(openCloudsIfJoined());
    }, onError: (Object _) {});
    _planetSub = _backend!.watchPlanet(familyId).listen((planet) {
      if (!mounted || state.familyId != familyId) return;
      final test = _testPlanet;
      state = state.copyWith(
          planet: test == null ? planet : planet.copyWith(panes: {...test.panes, ...planet.panes}));
      unawaited(openCloudsIfJoined());
      unawaited(_shineIfComplete());
    }, onError: (Object _) {});
  }

  /// Lights what your [runs] can: your own pane, and those of anyone away,
  /// each with its own light word. Returns the panes lit now.
  Future<List<({String owner, String word})>> lightPanes(List<WordRun> runs) async {
    await _ready;
    final family = state.family;
    final planet = state.planet;
    final slots = state.slots;
    if (!mounted || !_inFamily || family == null || planet == null || slots == null) return const [];
    if (!planet.wallOpen && !kCloudsTestOpen) return const [];
    final me = state.account!.uid;
    final now = _clock();
    final members = _memberUids;
    final plan = panesToLight(
      runs,
      me: me,
      slots: slots,
      dark: {
        for (final uid in members)
          if (!planet.panes.containsKey(uid)) uid,
      },
      away: {
        for (final m in family.members)
          if (m.uid != me && awayEnoughToLightFor(m.seenOn, m.playedDay, now)) m.uid,
      },
      used: {
        for (final pane in planet.panes.values)
          if (pane.by == me) pane.run,
      },
    );
    final out = <({String owner, String word})>[];
    for (final p in plan) {
      PlanetState light(PlanetState s) => lightPane(s,
          owner: p.owner, by: me, run: p.run, members: members, at: now.millisecondsSinceEpoch);
      try {
        final PlanetState after;
        if (kCloudsTestOpen) {
          after = _testPlanet = light(state.planet ?? const PlanetState());
        } else {
          after = await _backend!.changePlanet(state.familyId!, light);
        }
        if (!mounted) return out;
        state = state.copyWith(planet: after);
        final lit = after.panes[p.owner];
        if (lit != null && lit.by == me && lit.run == runKey(p.run)) out.add((owner: p.owner, word: p.run.word));
      } catch (_) {
        break; // Offline: the word is still there next time.
      }
    }
    return out;
  }

  // Someone leaving can leave every remaining pane lit.
  Future<void> _shineIfComplete() async {
    final planet = state.planet;
    if (kCloudsTestOpen || !_inFamily || state.family == null || planet == null || planet.lanternLit) return;
    final members = _memberUids;
    if (members.length < 2 || !members.every(planet.panes.containsKey)) return;
    try {
      await _backend!.changePlanet(
          state.familyId!, (p) => p.lanternLit ? p : p.copyWith(lanternLit: true));
    } catch (_) {
      // Offline: another phone will.
    }
  }

  /// Opens the clouds once everyone who has played this week is joined into one
  /// family (spec-19). Once open they stay open.
  Future<void> openCloudsIfJoined() async {
    final family = state.family;
    final planet = state.planet;
    if (!mounted || !_inFamily || family == null || planet == null || planet.wallOpen || _opening) return;
    final now = _clock();
    if (!everyoneJoined(_memberUids, state.roads, activeMembers(family.members, now))) return;
    _opening = true;
    final last = [...state.roads]..sort((a, b) => a.at.compareTo(b.at));
    try {
      final after = await _backend!.changePlanet(
        state.familyId!,
        (p) => p.opened(by: last.last.by, word: last.last.word, at: now.millisecondsSinceEpoch),
      );
      if (mounted) state = state.copyWith(planet: after);
    } catch (_) {
      // Offline: the next phone to look opens them.
    } finally {
      _opening = false;
    }
  }

  /// Joins this player to everyone in [reached] (uid -> the word that got
  /// there) they aren't joined to yet. Offline ones are made next time.
  Future<void> makeRoads(Map<String, String> reached) async {
    await _ready;
    if (!mounted || !_inFamily) return;
    final me = state.account!.uid;
    final fid = state.familyId!;
    for (final e in reached.entries) {
      final id = roadId(me, e.key);
      if (e.key == me || state.family?.member(e.key) == null) continue;
      if (state.roads.any((r) => r.id == id) || !_making.add(id)) continue;
      try {
        await _backend!.createRoad(
            fid, Road.made(by: me, other: e.key, word: e.value, at: _clock().millisecondsSinceEpoch));
      } catch (_) {
        // Offline: the words are still there next time.
      } finally {
        _making.remove(id);
      }
    }
  }

  /// The family's harbors and villages as the server has them now. Null
  /// outside a family or when it can't be reached.
  Future<({String me, Map<String, int> slots, Map<String, FamilyLand> lands})?> fetchPlanet() async {
    await _ready;
    if (!_inFamily) return null;
    final fid = state.familyId!;
    try {
      final slots = await _backend!.getSlots(fid);
      final lands = await _backend!.getLands(fid);
      if (!mounted || state.familyId != fid) return null;
      return (me: state.account!.uid, slots: slots, lands: lands);
    } catch (_) {
      return null;
    }
  }

  /// Sends this player's village to the family planet. Only once it stands on
  /// their own harbor.
  Future<void> shareLand(FamilyLand Function(String uid) land) async {
    await _ready;
    if (!mounted || !_inFamily) return;
    final mine = land(state.account!.uid);
    if (mine.slot != state.mySlot) return;
    await _uploader.share(mine);
  }

  /// This player's village slid to a new harbor.
  Future<void> noteVillageMoved() async {
    _villageSlid = true;
    await _save();
  }

  /// The "Neighbours now!" card, once for each family, as soon as there is
  /// someone to be neighbours with. Null when it isn't due.
  Future<({String? neighbour, bool moved})?> takeNeighbours() async {
    await _ready;
    final family = state.family;
    final me = state.account?.uid;
    final slot = state.mySlot;
    if (!_inFamily || family == null || me == null || slot == null) return null;
    if (family.members.length < 2 || _neighboursSeen == family.id) return null;
    _neighboursSeen = family.id;
    final moved = _villageSlid;
    _villageSlid = false;
    await _save();
    // Whoever lives next door, else the first other person in the family.
    String? name;
    for (final m in family.members) {
      if (m.uid == me) continue;
      name ??= m.name;
      final theirs = state.slots?[m.uid];
      final gap = theirs == null ? null : (theirs - slot) % kFamilySize;
      if (gap == 1 || gap == kFamilySize - 1) {
        name = m.name;
        break;
      }
    }
    return (neighbour: name, moved: moved);
  }

  /// This player's harbor, taking one if they have none yet. Null outside a
  /// family, when it is full, or when the server can't be reached.
  Future<int?> ensureSlot() async {
    await _ready;
    if (!_inFamily) return null;
    final mine = state.mySlot;
    if (mine != null) return mine;
    final fid = state.familyId!;
    try {
      final slot = await _backend!.claimSlot(fid);
      if (slot != null && mounted && state.familyId == fid) {
        state = state.copyWith(slots: {...?state.slots, state.account!.uid: slot});
      }
      return slot;
    } catch (_) {
      return null; // Offline: next time.
    }
  }

  /// This player opened the village or played today (spec-19): they count as
  /// active, and the family waits for their road.
  Future<void> markSeen([DateTime? now]) async {
    await _ready;
    if (!_inFamily) return;
    final day = dailyDateKey(now ?? _clock());
    if (state.me?.seenOn == day) return;
    try {
      await _backend!.setSeen(state.familyId!, day);
    } catch (_) {
      // Offline: next time.
    }
  }

  // ---- The Town Square (spec-13) ----

  void _watchSquare(String familyId) {
    unawaited(_squareSub?.cancel());
    _squareSub = _backend!.watchSquare(familyId).listen((square) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(square: square);
      unawaited(_retireSquare());
    }, onError: (Object _) {});
  }

  // ---- Word Bridge (spec-21) ----

  void _watchBridges(String familyId) {
    unawaited(_bridgesSub?.cancel());
    var tidied = false;
    _bridgesSub = _backend!.watchBridges(familyId).listen((bridges) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(bridges: bridges);
      if (tidied) return;
      tidied = true;
      // Finished bridges go after a week.
      final now = _clock().millisecondsSinceEpoch;
      for (final b in bridges) {
        if (b.game.done && now - b.movedAt >= kBridgeKeep.inMilliseconds) {
          unawaited(_backend!.deleteBridge(familyId, b.id).catchError((Object _) {}));
        }
      }
    }, onError: (Object _) {});
  }

  OnlineBridge? bridge(String id) => state.bridges.where((b) => b.id == id).firstOrNull;

  void _putBridge(OnlineBridge b) {
    if (!mounted) return;
    state = state.copyWith(bridges: [...state.bridges.where((x) => x.id != b.id), b]);
  }

  /// Starts a bridge with [partnerUid] (or opens the one already going
  /// between you). Null when offline.
  Future<OnlineBridge?> startBridge(String partnerUid, BridgeGame game) async {
    await _ready;
    if (!_inFamily) return null;
    final me = state.account!.uid;
    final numbers = [
      for (final b in state.bridges)
        if (b.has(partnerUid)) onlineBridgeNumber(b.id),
    ];
    try {
      final b = await _backend!.startBridge(
        state.familyId!,
        partner: partnerUid,
        from: nextGameNumber(numbers, DateTime.now()),
        make: (id) => OnlineBridge.start(id: id, a: me, b: partnerUid, game: game),
      );
      _putBridge(b);
      return b;
    } catch (_) {
      return null;
    }
  }

  /// Saves a move on bridge [id], from [before] to [after]. Null if someone
  /// else moved first (the bridge on the server isn't [before]) or offline.
  Future<OnlineBridge?> moveBridge(String id, BridgeGame before, BridgeGame after) async {
    await _ready;
    if (!_inFamily) return null;
    final was = jsonEncode(before.toJson());
    try {
      final b = await _backend!.changeBridge(
        state.familyId!,
        id,
        (now) => jsonEncode(now.game.toJson()) == was ? now.withGame(after) : null,
      );
      if (b != null) _putBridge(b);
      return b;
    } catch (_) {
      return null;
    }
  }

  // ---- Picture Post (spec-30) ----

  void _watchPosts(String familyId) {
    unawaited(_postsSub?.cancel());
    var tidied = false;
    _postsSub = _backend!.watchPosts(familyId).listen((posts) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(posts: posts);
      if (tidied) return;
      tidied = true;
      // Finished posts go after a week.
      final now = _clock().millisecondsSinceEpoch;
      for (final p in posts) {
        if (p.post.done && now - p.movedAt >= kPostKeep.inMilliseconds) {
          unawaited(_backend!.deletePost(familyId, p.id).catchError((Object _) {}));
        }
      }
    }, onError: (Object _) {});
  }

  OnlinePost? post(String id) => state.posts.where((p) => p.id == id).firstOrNull;

  void _putPost(OnlinePost p) {
    if (!mounted) return;
    state = state.copyWith(posts: [...state.posts.where((x) => x.id != p.id), p]);
  }

  /// Sends a new post. Null when offline or refused.
  Future<OnlinePost?> sendPost(Post post) async {
    await _ready;
    if (!_inFamily) return null;
    try {
      final p = await _backend!.createPost(state.familyId!, OnlinePost(post: post));
      _putPost(p);
      return p;
    } catch (_) {
      return null;
    }
  }

  /// Saves a step on post [after.id]: the speller's try, Hint or the right
  /// word, or the sender's Mr. W. Null if it is no longer as [before] (someone
  /// else changed it first) or offline.
  Future<OnlinePost?> stepPost(Post before, Post after) async {
    await _ready;
    if (!_inFamily) return null;
    try {
      final p = await _backend!.changePost(
        state.familyId!,
        after.id,
        (now) => now.post.tries == before.tries && now.post.hintUsed == before.hintUsed && !now.post.done
            ? OnlinePost(post: after, movedAt: now.movedAt)
            : null,
      );
      if (p != null) _putPost(p);
      return p;
    } catch (_) {
      return null;
    }
  }

  // ---- Hide the hen and Draw it (play/play_turn.dart) ----

  void _watchPlays(String familyId) {
    unawaited(_playsSub?.cancel());
    var tidied = false;
    _playsSub = _backend!.watchPlays(familyId).listen((plays) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(plays: plays);
      if (tidied || plays.isEmpty) return;
      tidied = true;
      for (final id in playsToTidy(plays, _clock())) {
        unawaited(_backend!.deletePlay(familyId, id).catchError((Object _) {}));
      }
    }, onError: (Object _) {});
  }

  /// Sends a new turn. False when it could not be: no family, or the other one
  /// sent theirs at the same moment.
  Future<bool> sendPlay(PlayTurn turn) => _play((fid) => _backend!.createPlay(fid, turn));

  /// You found the hen, or guessed the drawing.
  Future<bool> finishPlay(String id, int tries) => _play((fid) => _backend!.finishPlay(fid, id, tries));

  Future<bool> deletePlay(String id) => _play((fid) => _backend!.deletePlay(fid, id));

  Future<bool> _play(Future<void> Function(String familyId) send) async {
    await _ready;
    if (!_inFamily) return false;
    try {
      // With no internet it is kept on the phone and goes out later.
      await send(state.familyId!).timeout(const Duration(seconds: 6), onTimeout: () {});
      return true;
    } catch (_) {
      return false;
    }
  }

  // ---- Pass it on and Who said it? (play/round_game.dart, spec-48) ----

  void _watchRounds(String familyId) {
    unawaited(_roundsSub?.cancel());
    var tidied = false;
    _roundsSub = _backend!.watchRounds(familyId).listen((rounds) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(rounds: rounds);
      if (tidied || rounds.isEmpty) return;
      tidied = true;
      for (final id in roundsToTidy(rounds, _clock())) {
        unawaited(_backend!.deleteRound(familyId, id).catchError((Object _) {}));
      }
    }, onError: (Object _) {});
  }

  /// Your step in round [id]. Null when it didn't arrive, or somebody else was
  /// first.
  Future<FamilyRound?> changeRound(String id, FamilyRound? Function(FamilyRound? now) change) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return null;
    var made = false;
    try {
      final now = await _backend!
          .changeRound(fid, id, (now) {
            final next = change(now);
            made = next != null;
            return next;
          })
          .timeout(const Duration(seconds: 15));
      if (!made || now == null) return null;
      if (mounted && state.familyId == fid) {
        state = state.copyWith(rounds: [for (final r in state.rounds) if (r.id != id) r, now]);
      }
      return now;
    } catch (_) {
      return null;
    }
  }

  // ---- Family talk (talk/talk.dart, spec-48) ----

  void _watchTalk(String familyId) {
    unawaited(_talkSub?.cancel());
    unawaited(_typersSub?.cancel());
    _talkSub = _backend!.watchTalk(familyId).listen((talk) {
      if (mounted && state.familyId == familyId) state = state.copyWith(talk: talk);
    }, onError: (Object _) {});
    _typersSub = _backend!.watchTypers(familyId).listen((typers) {
      if (mounted && state.familyId == familyId) state = state.copyWith(typers: typers);
    }, onError: (Object _) {});
  }

  /// Says [text] to the family. False when it couldn't go.
  Future<bool> say(String text) => _changeTalk((now, me) => now.said(me, text));

  /// Takes message [n] away: your own, or as a grown-up anybody's.
  Future<bool> takeAway(int n) => _changeTalk((now, me) => now.messages.any((m) => m.n == n) ? now.without(n) : null);

  /// Asks a grown-up to look at message [n].
  Future<bool> tellGrownUp(int n) => _changeTalk((now, me) => now.flags.containsKey(n) ? null : now.flagged(n, me));

  /// A grown-up looked at message [n], and it may stay.
  Future<bool> itIsFine(int n) => _changeTalk((now, me) => now.flags.containsKey(n) ? now.lookedAt(n) : null);

  Future<bool> _changeTalk(Talk? Function(Talk now, String me) change) async {
    await _ready;
    final fid = state.familyId, me = state.account?.uid;
    if (!_inFamily || fid == null || me == null) return false;
    try {
      await _backend!.changeTalk(fid, (now) => change(now, me)).timeout(const Duration(seconds: 15));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lets [uid] type, or not any more. Grown-ups only.
  Future<bool> letType(String uid, bool may) async {
    final fid = state.familyId;
    if (!_inFamily || fid == null) return false;
    final members = {for (final m in state.family?.members ?? const <OnlineMember>[]) m.uid};
    try {
      await _backend!
          .setTypers(fid, {...state.typers.where(members.contains), if (may) uid}..removeWhere((u) => u == uid && !may))
          .timeout(const Duration(seconds: 15));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// What you said goes with you when you leave.
  Future<void> _takeMineAway() async {
    final me = state.account?.uid;
    for (final m in state.talk.messages) {
      if (m.by == me && !await takeAway(m.n)) return;
    }
  }

  /// The messages are on your screen.
  Future<void> talkRead() async {
    final last = state.talk.last;
    if (last <= state.talkSeen) return;
    state = state.copyWith(talkSeen: last);
    await _save();
  }

  // ---- Tug of Words (spec-25) ----

  void _watchTugs(String familyId) {
    unawaited(_tugsSub?.cancel());
    var tidied = false;
    _tugsSub = _backend!.watchTugs(familyId).listen((tugs) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(tugs: tugs);
      if (tidied) return;
      tidied = true;
      // Finished matches go after a week.
      final now = _clock().millisecondsSinceEpoch;
      for (final t in tugs) {
        if (t.game.done && now - t.movedAt >= kTugKeep.inMilliseconds) {
          unawaited(_backend!.deleteTug(familyId, t.id).catchError((Object _) {}));
        }
      }
    }, onError: (Object _) {});
  }

  OnlineTug? tug(String id) => state.tugs.where((t) => t.id == id).firstOrNull;

  void _putTug(OnlineTug t) {
    if (!mounted) return;
    state = state.copyWith(tugs: [...state.tugs.where((x) => x.id != t.id), t]);
  }

  /// Starts a match with [partnerUid] from the deal [make] gives (or opens the
  /// one already going between you). Null when offline.
  Future<OnlineTug?> startTug(String partnerUid, TugGame Function(String id) make) async {
    await _ready;
    if (!_inFamily) return null;
    final between = [
      for (final t in state.tugs)
        if (t.has(partnerUid)) t,
    ];
    final open = between.where((t) => !t.game.done).firstOrNull;
    if (open != null) return open;
    try {
      final t = await _backend!.startTug(
        state.familyId!,
        partner: partnerUid,
        from: nextGameNumber(between.map((t) => onlineBridgeNumber(t.id)), DateTime.now()),
        make: (id) => OnlineTug(make(id)),
      );
      _putTug(t);
      return t;
    } catch (_) {
      return null;
    }
  }

  /// Saves [seat]'s finished round (their words) on match [id], onto whatever
  /// the server has now (the partner may have played meanwhile). Null if that
  /// round was already played, or offline.
  Future<OnlineTug?> finishTugRound(String id, int seat, List<TugPlay> plays) async {
    await _ready;
    if (!_inFamily) return null;
    try {
      final t = await _backend!.changeTug(
        state.familyId!,
        id,
        (now) => now.game.finished[seat] ? null : now.withGame(now.game.withRound(seat, plays)),
      );
      if (t != null) _putTug(t);
      return t;
    } catch (_) {
      return null;
    }
  }

  List<String> get _memberUids => [for (final m in state.family?.members ?? const <OnlineMember>[]) m.uid];

  /// How many finished Town Square buildings this player has celebrated,
  /// for the family it was counted in.
  ({String familyId, int count})? _squareSeen;

  /// Town Square buildings the family finished since this player last
  /// looked, now marked as seen (each is paid once, on each person's own
  /// phone). The first look at a square counts what's there as seen.
  Future<List<BuiltThing>> takeFinishedBuildings() async {
    await _ready;
    final square = state.square;
    final fid = state.familyId;
    if (!_inFamily || square == null || fid == null) return const [];
    final seen = _squareSeen;
    if (seen == null || seen.familyId != fid || seen.count > square.built.length) {
      _squareSeen = (familyId: fid, count: square.built.length);
      await _save();
      return const [];
    }
    if (square.built.length == seen.count) return const [];
    final fresh = square.built.sublist(seen.count);
    _squareSeen = (familyId: fid, count: square.built.length);
    await _save();
    return fresh;
  }

  // spec-19: bricks are gone. A building still going up is finished for free,
  // once, by whichever phone sees it first.
  Future<void> _retireSquare() async {
    final square = state.square;
    final fid = state.familyId;
    if (!_inFamily || square == null || fid == null || square.retired) return;
    // A square the family never used is left alone.
    if (square.building == null && square.bricks == 0 && square.built.isEmpty) return;
    // What was already built counts as seen first, so the free one is paid.
    if (_squareSeen == null || _squareSeen!.familyId != fid) {
      _squareSeen = (familyId: fid, count: square.built.length);
      await _save();
    }
    try {
      final now = _clock();
      final after = await _backend!.changeSquare(fid, (s) => retireSquare(s, now));
      if (mounted && state.familyId == fid) state = state.copyWith(square: after);
    } catch (_) {
      // Offline: next time.
    }
  }

  // ---- This week's goal (spec-19) ----

  void _watchWeek(String familyId, String key) {
    unawaited(_weekSub?.cancel());
    _weekSub = _backend!.watchWeek(familyId, key).listen((week) {
      if (!mounted || state.familyId != familyId) return;
      state = state.copyWith(week: week);
      unawaited(_settleWeekIfDue());
      unawaited(_flushGoalProgress());
    }, onError: (Object _) {});
  }

  Future<FamilyWeek?> _changeWeek(
      String key, FamilyWeek Function(FamilyWeek week, List<String> uids, DateTime now) change) async {
    await _ready;
    if (!_inFamily || state.family == null) return null;
    final uids = _memberUids;
    final now = _clock();
    try {
      final after = await _backend!.changeWeek(state.familyId!, key, (w) => change(w, uids, now));
      if (mounted && state.week?.week == key) state = state.copyWith(week: after);
      return after;
    } catch (_) {
      return null;
    }
  }

  // Closes the vote when it is due. Writes only when something changes.
  Future<void> _settleWeekIfDue() async {
    final week = state.week;
    if (!_inFamily || week == null || state.family == null) return;
    if (identical(settleWeek(week, memberUids: _memberUids, now: _clock()), week)) return;
    await _changeWeek(week.week, (w, uids, now) => settleWeek(w, memberUids: uids, now: now));
  }

  /// This player's vote for the week's goal.
  Future<bool> voteGoal(GoalKind kind) async {
    final me = state.account?.uid;
    if (me == null) return false;
    final after =
        await _changeWeek(weekKeyFor(_clock()), (w, uids, now) => pickGoal(w, me, kind, memberUids: uids, now: now));
    return after != null;
  }

  /// What this player has done this week that the family hasn't heard yet
  /// (kept until it can be sent).
  String? _pendingWeek;
  Map<GoalKind, int> _pendingGoal = const {};
  bool _flushing = false;

  /// Counts [fog] squares cleared, [buildings] raised and long [words] spelled
  /// towards the family's week.
  Future<void> addGoalProgress({int fog = 0, int buildings = 0, int words = 0}) async {
    await _ready;
    if (!mounted || !_inFamily || fog + buildings + words <= 0) return;
    final key = weekKeyFor(_clock());
    final before = _pendingWeek == key ? _pendingGoal : const <GoalKind, int>{};
    _pendingWeek = key;
    _pendingGoal = {
      GoalKind.fog: (before[GoalKind.fog] ?? 0) + fog,
      GoalKind.buildings: (before[GoalKind.buildings] ?? 0) + buildings,
      GoalKind.words: (before[GoalKind.words] ?? 0) + words,
    };
    await _save();
    await _flushGoalProgress();
  }

  Future<void> _flushGoalProgress() async {
    final key = _pendingWeek;
    if (_flushing || key == null || !_inFamily || state.family == null) return;
    _flushing = true;
    final sending = _pendingGoal;
    final me = state.account!.uid;
    final after = await _changeWeek(
        key, (w, uids, now) => addProgress(w, me, sending, memberUids: uids, now: now));
    _flushing = false;
    if (after == null || !mounted) return; // Offline: it waits.
    if (identical(_pendingGoal, sending)) {
      _pendingWeek = null;
      _pendingGoal = const {};
      await _save();
    } else {
      // More arrived while sending: send only the difference.
      _pendingGoal = {
        for (final e in _pendingGoal.entries) e.key: e.value - (sending[e.key] ?? 0),
      };
      await _save();
      await _flushGoalProgress();
    }
  }

  /// Weeks whose goal coins this player has collected.
  List<String> _paidWeeks = const [];
  Future<int>? _claimingGoal;

  /// Coins for this week's or last week's goal, if done and not collected yet
  /// (0 if none). The caller adds them to the Portfolio. Safe to call often.
  Future<int> claimGoalCoins() {
    final running = _claimingGoal;
    if (running != null) return running.then((_) => 0);
    final next = _claimGoal().whenComplete(() => _claimingGoal = null);
    _claimingGoal = next;
    return next;
  }

  Future<int> _claimGoal() async {
    await _ready;
    if (!mounted || !_inFamily) return 0;
    final now = _clock();
    var coins = 0;
    final paid = [..._paidWeeks];
    for (final key in [weekKeyFor(now), weekKeyFor(now.subtract(const Duration(days: 7)))]) {
      if (paid.contains(key)) continue;
      var week = state.week?.week == key ? state.week : null;
      if (week == null || !week.done) {
        try {
          week = await _backend!.getWeek(state.familyId!, key);
        } catch (_) {
          continue;
        }
      }
      if (!week.done) continue;
      coins += kGoalCoins;
      paid.add(key);
    }
    if (coins == 0 || !mounted) return 0;
    _paidWeeks = paid.length > 4 ? paid.sublist(paid.length - 4) : paid;
    await _save();
    return coins;
  }

  // ---- Helping (spec-10) ----

  String get _today => dailyDateKey(_clock());

  /// Letter gifts this player can still send today.
  int get giftsLeftToday {
    final me = state.account?.uid;
    return me == null ? 0 : giftsLeft(state.notes, me, _today);
  }

  /// Sends [letter] to [toUid]'s village rack. False when none are left
  /// today or it couldn't be sent (offline).
  Future<bool> giveLetter(String toUid, String letter) async {
    await _ready;
    if (!_inFamily || giftsLeftToday <= 0) return false;
    final note = FamilyNote(
      kind: NoteKind.gift,
      from: state.account!.uid,
      to: toUid,
      day: _today,
      letter: letter.toUpperCase(),
      at: _clock().millisecondsSinceEpoch,
    );
    try {
      final sent = await _backend!.sendNote(state.familyId!, note);
      // Counted straight away, before the server echoes it back.
      if (mounted && !state.notes.any((n) => n.id == sent.id)) state = state.copyWith(notes: [...state.notes, sent]);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Sends a sticker to [toUid], optionally about a building or the
  /// family word. False if it couldn't be sent.
  Future<bool> cheer(String toUid, String stickerId, {String? about}) async {
    await _ready;
    if (!_inFamily) return false;
    try {
      await _backend!.sendNote(
        state.familyId!,
        FamilyNote(
          kind: NoteKind.cheer,
          from: state.account!.uid,
          to: toUid,
          day: _today,
          sticker: stickerId,
          about: about,
          at: _clock().millisecondsSinceEpoch,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Asks the family for [letter] today; null takes the request back.
  Future<bool> askFor(String? letter) async {
    await _ready;
    if (!_inFamily) return false;
    try {
      await _backend!.setWants(state.familyId!, letter?.toUpperCase(), _today);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// This player's request that nobody has answered yet today.
  String? get myOpenRequest {
    final me = state.me;
    return me == null ? null : openRequest(me, state.notes, _today);
  }

  /// From your family was opened: the gifts and cheers there stop being new
  /// (spec-24). Only notes that still exist are remembered.
  Future<void> markNotesSeen() async {
    await _ready;
    if (!mounted) return;
    final me = state.account?.uid;
    // Before they have loaded there is nothing to see, or to forget.
    if (me == null || state.notes.isEmpty) return;
    final mine = {
      for (final n in state.notes)
        if (n.to == me) n.id,
    };
    if (setEquals(mine, state.seenNotes)) return;
    state = state.copyWith(seenNotes: mine);
    await _save();
  }

  /// Gifts sent to this player that aren't in their rack yet.
  List<FamilyNote> get waitingGiftsForMe {
    final me = state.account?.uid;
    if (me == null || !_inFamily) return const [];
    return waitingGifts(state.notes, me, _claimedGifts.toSet());
  }

  /// Takes up to [max] waiting gifts for the village rack and remembers
  /// them, so each gift arrives once.
  Future<List<FamilyNote>> takeGifts({int max = kGiftsPerVisit}) async {
    await _ready;
    final gifts = waitingGiftsForMe.take(max).toList();
    if (gifts.isEmpty) return const [];
    final keep = {for (final n in state.notes) n.id};
    _claimedGifts = [
      for (final id in _claimedGifts)
        if (keep.contains(id)) id,
      for (final g in gifts) g.id,
    ];
    await _save();
    return gifts;
  }

  bool get _inFamily => state.stage == OnlineStage.member && state.familyId != null && state.account != null;

  String _yesterdayKey(DateTime now) => dailyDateKey(addCalendarDays(now, -1));

  /// This player finished today's Daily: uncover their share of [word].
  /// Returns the letter positions they found (empty if they already had,
  /// the word is found, or the server couldn't be reached).
  Future<List<int>> recordPlayed({required DateTime now, required String word}) async {
    await _ready;
    final family = state.family;
    if (!_inFamily || family == null) return const [];
    final me = state.account!.uid;
    final key = dailyDateKey(now);
    try {
      final day = await _backend!.changeDay(
        state.familyId!,
        key,
        yesterdayKey: _yesterdayKey(now),
        change: (today, yesterday) => uncoverShare(
          today,
          uid: me,
          revealOrder: familyRevealOrder(word, now),
          memberUids: [for (final m in family.members) m.uid],
          yesterday: yesterday,
        ),
      );
      if (mounted && key == _dayKey) state = state.copyWith(day: day);
      return day.found[me] ?? const [];
    } catch (_) {
      return const [];
    }
  }

  /// A guess at today's [word] (spec-38). True if it was right and the family
  /// has it now; a wrong guess still uses one of this person's guesses. Throws
  /// if the server can't be reached.
  Future<bool> guess({required String text, required DateTime now, required String word}) async {
    await _ready;
    if (!_inFamily) return false;
    final me = state.account!.uid;
    final key = dailyDateKey(now);
    final day = await _backend!.changeDay(
      state.familyId!,
      key,
      yesterdayKey: _yesterdayKey(now),
      change: (today, yesterday) => guessWordOn(today, uid: me, text: text, word: word, yesterday: yesterday),
    );
    if (mounted && key == _dayKey) state = state.copyWith(day: day);
    return day.solved && day.solvedBy == me && day.solvedEarly;
  }

  /// A letter guess at today's [word] (spec-38). Returns the day afterwards.
  /// Throws if the server can't be reached.
  Future<FamilyDay> guessLetter({required String letter, required DateTime now, required String word}) async {
    await _ready;
    if (!_inFamily) return state.day ?? const FamilyDay();
    final me = state.account!.uid;
    final key = dailyDateKey(now);
    final day = await _backend!.changeDay(
      state.familyId!,
      key,
      yesterdayKey: _yesterdayKey(now),
      change: (today, yesterday) => guessLetterOn(today, uid: me, letter: letter, word: word, yesterday: yesterday),
    );
    if (mounted && key == _dayKey) state = state.copyWith(day: day);
    return day;
  }

  /// Coins for family words found today or yesterday that this player
  /// hasn't collected yet (0 if none). The caller adds them to the
  /// Portfolio. Safe to call often.
  Future<int> claimWordCoins() {
    final running = _claiming;
    if (running != null) return running.then((_) => 0);
    final next = _claim().whenComplete(() => _claiming = null);
    _claiming = next;
    return next;
  }

  Future<int> _claim() async {
    await _ready;
    if (!mounted || !_inFamily) return 0;
    final now = _clock();
    var coins = 0;
    final paid = [..._paidDays];
    for (final key in [dailyDateKey(now), _yesterdayKey(now)]) {
      if (paid.contains(key)) continue;
      FamilyDay day;
      final live = state.day;
      if (key == _dayKey && live != null && live.solved) {
        day = live;
      } else {
        try {
          day = await _backend!.getDay(state.familyId!, key);
        } catch (_) {
          continue;
        }
      }
      if (!day.solved) continue;
      coins += day.solvedEarly ? kFamilyWordEarlyCoins : kFamilyWordCoins;
      paid.add(key);
    }
    if (coins == 0 || !mounted) return 0;
    _paidDays = paid.length > 4 ? paid.sublist(paid.length - 4) : paid;
    await _save();
    return coins;
  }

  /// Shares this player's buildings (magic word -> count) with the family.
  /// Buildings that went up since the last time count as new today. Does
  /// nothing outside a family, or when nothing changed.
  Future<void> syncBuildings(Map<String, int> buildings) async {
    await _ready;
    if (!_inFamily) return;
    final me = state.me;
    if (me == null) {
      _pendingBuildings = buildings;
      return;
    }
    // Sent once even when empty, so a brand new village's first building
    // counts as new rather than as "already there".
    if (_sameCounts(me.buildings, buildings) && me.newOn != null) return;
    final key = dailyDateKey(_clock());
    // The very first time, nothing counts as new: it was all there before.
    final firstTime = me.newOn == null && me.buildings.isEmpty;
    final newly = firstTime
        ? const <String>[]
        : [
            for (final e in buildings.entries)
              if (e.value > (me.buildings[e.key] ?? 0)) e.key
          ];
    final newList = {...me.newOnDay(key), ...newly}.where(buildings.containsKey).toList();
    try {
      await _backend!.updateBuildings(state.familyId!, buildings: buildings, newBuildings: newList, newOn: key);
      // New buildings count towards the week's goal (spec-19).
      final added =
          firstTime ? 0 : buildings.entries.fold<int>(0, (n, e) => n + max(0, e.value - (me.buildings[e.key] ?? 0)));
      if (added > 0) unawaited(addGoalProgress(buildings: added));
    } catch (_) {
      // Offline: sent next time.
    }
  }

  static bool _sameCounts(Map<String, int> a, Map<String, int> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  void _watchRequest(FamilyPreview family) {
    _requestSub?.cancel();
    state = state.copyWith(stage: OnlineStage.waiting, waitingFor: family, declined: false);
    _requestSub = _backend!.watchRequest(family.familyId).listen((status) async {
      if (!mounted) return;
      switch (status) {
        case RequestStatus.waiting:
          break;
        case RequestStatus.accepted:
          _watchFamily(family.familyId);
          await _save();
          try {
            await _backend!.saveProfile(familyId: family.familyId);
          } catch (_) {
            // Offline: this phone knows its family all the same.
          }
        case RequestStatus.declined:
          _requestSub?.cancel();
          _requestSub = null;
          state = state.copyWith(stage: OnlineStage.noFamily, declined: true, clearWaiting: true);
          await _save();
      }
    }, onError: (Object _) {});
  }

  Future<void> _signedIn(OnlineAccount account, int birthYear, AgeGroup group) async {
    _pendingEmail = null;
    state = state.copyWith(
      stage: OnlineStage.noFamily,
      account: account,
      birthYear: birthYear,
      group: group,
      clearEmail: true,
    );
    await _backend!.saveProfile(birthYear: birthYear, group: group);
    // Signing back in: pick up the family this account is already in.
    String? familyId;
    try {
      familyId = await _backend!.savedFamilyId();
    } catch (_) {}
    if (familyId != null && mounted) _watchFamily(familyId);
    await _save();
  }

  /// Grown-ups and teens. False if they backed out of Google's sheet.
  Future<bool> signInWithGoogle({required int birthYear, required AgeGroup group}) async {
    final account = await _backend!.signInWithGoogle();
    if (account == null) return false;
    await _signedIn(account, birthYear, group);
    return true;
  }

  /// The same with Apple, on iPhones.
  Future<bool> signInWithApple({required int birthYear, required AgeGroup group}) async {
    final account = await _backend!.signInWithApple();
    if (account == null) return false;
    await _signedIn(account, birthYear, group);
    return true;
  }

  Future<void> sendEmailLink(String email, {required int birthYear, required AgeGroup group}) async {
    await _backend!.sendEmailLink(email);
    _pendingEmail = email;
    state = state.copyWith(emailSentTo: email, birthYear: birthYear, group: group);
    await writeSaved(_key, {'pendingEmail': email, 'birthYear': birthYear, 'group': group.name});
  }

  /// Called with every link the app is opened with. True if it signed in.
  Future<bool> handleLink(String link) async {
    await _ready;
    final backend = _backend;
    final email = _pendingEmail;
    if (backend == null || email == null || !backend.isEmailLink(link)) return false;
    final saved = await _readSave(_key);
    final account = await backend.finishEmailLink(email: email, link: link);
    await _signedIn(
      account,
      saved['birthYear'] as int? ?? state.birthYear ?? 1970,
      ageGroupFromName(saved['group'] as String?) ?? state.group ?? AgeGroup.adult,
    );
    return true;
  }

  /// Children under 13: no email, no Google.
  Future<void> signInAsChild({required int birthYear}) async {
    final account = await _backend!.signInAsChild();
    await _signedIn(account, birthYear, AgeGroup.child);
  }

  Future<void> createFamily({required String name, required MemberInfo me}) async {
    final family = await _backend!.createFamily(name: name, me: me);
    state = state.copyWith(family: family);
    _watchFamily(family.id);
    await _save();
  }

  Future<FamilyPreview?> findFamily(String code) => _backend!.findFamily(code);

  Future<void> requestToJoin({required FamilyPreview family, required String code, required MemberInfo me}) async {
    await _backend!.requestToJoin(
      family: family,
      code: code,
      me: me,
      birthYear: state.birthYear ?? 0,
      group: state.group ?? AgeGroup.child,
    );
    _watchRequest(family);
    await _save();
  }

  Future<void> cancelRequest() async {
    final waiting = state.waitingFor;
    if (waiting == null) return;
    await _backend!.cancelRequest(waiting.familyId);
    _requestSub?.cancel();
    _requestSub = null;
    state = state.copyWith(stage: OnlineStage.noFamily, clearWaiting: true);
    await _save();
  }

  void clearDeclined() => state = state.copyWith(declined: false);

  Future<void> approve(JoinRequest request) => _backend!.approve(state.familyId!, request);
  Future<void> decline(JoinRequest request) => _backend!.decline(state.familyId!, request);
  Future<String> newCode() => _backend!.newCode(state.familyId!);
  Future<void> renameFamily(String name) => _backend!.renameFamily(state.familyId!, name);
  Future<void> removeMember(String uid) => _backend!.removeMember(state.familyId!, uid);

  /// Keeps the family's copy of this player's name, color and level up to
  /// date with the phone's.
  Future<void> syncMe(MemberInfo info) async {
    final me = state.me;
    final fid = state.familyId;
    if (me == null || fid == null) return;
    if (me.name == info.name && me.colorIndex == info.colorIndex && me.level == info.level) return;
    try {
      await _backend!.updateMe(fid, info);
    } catch (_) {
      // Offline: try again next time.
    }
  }

  /// How this player's character looks now ([look], PersonLook.code): shown
  /// here straight away, and sent to the family.
  Future<void> syncLook(String look) async {
    await _ready;
    if (!mounted || look == _myLook) return;
    _myLook = look;
    final family = state.family, uid = state.account?.uid;
    // Not there yet: it goes along when the family arrives.
    if (state.stage != OnlineStage.member || family == null || uid == null) return;
    final known = family.member(uid)?.look == look;
    state = state.copyWith(family: family.withLook(uid, look));
    if (!known) await _sendLook(look);
  }

  Future<void> _sendLook(String look) async {
    final fid = state.familyId;
    if (fid == null || look == _lookSent) return;
    _lookSent = look;
    try {
      await _backend!.setLook(fid, look);
    } catch (_) {
      // Offline, or the server doesn't take looks yet: next start tries again.
    }
  }

  /// A finished Daily: the family sees this player has played today.
  Future<void> markPlayed(DateTime now) async {
    await _ready;
    final fid = state.familyId;
    if (state.stage != OnlineStage.member || fid == null) return;
    unawaited(markSeen(now));
    try {
      await _backend!.setPlayedDay(fid, dailyDateKey(now));
    } catch (_) {
      // Offline: the family just won't see it today.
    }
  }

  /// Sends a bottle (spec-26) with [word] to [toUid]. The app's rule: a
  /// receiver has at most [kBottlesWaiting] waiting.
  Future<BottleSend> sendBottle(String toUid, String word) async {
    await _ready;
    if (!_inFamily) return BottleSend.failed;
    final waiting = state.bottles.where((b) => b.to == toUid).length;
    if (waiting >= kBottlesWaiting) return BottleSend.full;
    final note = FamilyNote(
      kind: NoteKind.bottle,
      from: state.account!.uid,
      to: toUid,
      day: _today,
      word: word.toUpperCase(),
      at: _clock().millisecondsSinceEpoch,
    );
    try {
      final sent = await _backend!.sendNote(state.familyId!, note);
      if (mounted && !state.bottles.any((n) => n.id == sent.id)) {
        state = state.copyWith(bottles: [...state.bottles, sent]);
      }
      return BottleSend.sent;
    } catch (_) {
      return BottleSend.failed;
    }
  }

  /// A bottle you opened is deleted from the server.
  Future<void> deleteBottle(String id) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return;
    state = state.copyWith(bottles: [
      for (final b in state.bottles)
        if (b.id != id) b
    ]);
    try {
      await _backend!.deleteNote(fid, id);
    } catch (_) {
      // Offline: the server's copy stays; an opened bottle is remembered, so never shown twice.
    }
  }

  /// Sends your three Duck Pond words for today to the family (spec-27).
  Future<void> submitPond(List<String> words, WordLevel level) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return;
    final uid = state.account!.uid;
    final day = pondDayNumber(_clock());
    if (state.pond.containsKey(uid)) return;
    final mine = OnlinePondPick(words: words, level: level, at: _clock().millisecondsSinceEpoch);
    state = state.copyWith(pond: {...state.pond, uid: mine});
    try {
      await _backend!.submitPond(fid, day, words, level);
    } catch (_) {
      // Offline: it is sent the next time you open the pond.
      if (mounted) state = state.copyWith(pond: {...state.pond}..remove(uid));
    }
  }

  /// Starts a new Helter Skelter slide for the family (spec-28). Someone who
  /// started the same one first wins; nothing changes then.
  Future<void> startSlide(Slide fresh) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return;
    try {
      await _backend!.startSlide(fid, fresh);
    } catch (_) {
      // Offline: try again next time.
    }
  }

  /// Adds your step to the slide in play. False means somebody stepped first
  /// (or you are offline); the slide on the server stays as it is.
  Future<bool> addSlideStep(String slideId, SlideStep step, int before) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return false;
    try {
      return await _backend!.addSlideStep(fid, slideId, step, before);
    } catch (_) {
      return false;
    }
  }

  /// Changes the family's balloon in one step (spec-29): [change] is worked
  /// out from what is on the server now. False: nothing was written (nothing
  /// to do, somebody else got there first, or you are offline).
  Future<bool> changeBalloon(Balloon? Function(Balloon? current) change) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return false;
    try {
      return await _backend!.changeBalloon(fid, change);
    } catch (_) {
      return false;
    }
  }

  /// The family's story for Planet News (spec-46): [mine] when nobody has
  /// picked one yet, else theirs. Null: no family, or no internet.
  Future<NewsWeek?> claimNews(NewsWeek mine) => _changeNews(mine.on, (now) => now == null ? mine.blank : null);

  /// Your vote on how [week] ends, `a` or `b`. Only the first one counts. Null
  /// when it didn't arrive.
  Future<NewsWeek?> voteNews(NewsWeek week, String end) {
    final me = state.account?.uid;
    if (me == null) return Future.value();
    return _changeNews(week.on, (now) {
      if (now == null) return week.blank.voting(me, end);
      return now.votes.containsKey(me) || !now.sameStory(week) ? null : now.voting(me, end);
    });
  }

  Future<NewsWeek?> _changeNews(String saturday, NewsWeek? Function(NewsWeek? now) change) async {
    await _ready;
    final fid = state.familyId;
    if (!_inFamily || fid == null) return null;
    try {
      final now = await _backend!.changeNews(fid, saturday, change);
      if (mounted && now != null && state.familyId == fid) state = state.copyWith(news: now);
      return now;
    } catch (_) {
      return null;
    }
  }

  /// An opened Bottle Words: the family sees how it went (spec-26).
  Future<void> shareBottle(BottleResult result) async {
    await _ready;
    final fid = state.familyId;
    if (state.stage != OnlineStage.member || fid == null) return;
    try {
      await _backend!.setBottleResult(fid, result);
    } catch (_) {
      // Offline: the family just won't see it today.
    }
  }

  Future<void> leave() async {
    final fid = state.familyId;
    if (fid == null) return;
    await _takeMineAway();
    unawaited(_familySub?.cancel());
    _familySub = null;
    _stopDay();
    _uploader.reset();
    await _backend!.leave(fid);
    state = state.copyWith(stage: OnlineStage.noFamily, clearFamily: true);
    await _save();
  }

  Future<void> signOut() async {
    unawaited(_familySub?.cancel());
    unawaited(_requestSub?.cancel());
    _familySub = null;
    _requestSub = null;
    _stopDay();
    _uploader.reset();
    await _backend!.signOut();
    _pendingEmail = null;
    state = const FamilyOnlineState(stage: OnlineStage.signedOut);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  Future<void> deleteAccount() async {
    await _takeMineAway();
    // If this throws (a fresh sign-in is needed), nothing has changed yet.
    await _backend!.deleteAccount(state.familyId ?? state.waitingFor?.familyId);
    unawaited(_familySub?.cancel());
    unawaited(_requestSub?.cancel());
    _familySub = null;
    _requestSub = null;
    _stopDay();
    await _backend!.signOut();
    _pendingEmail = null;
    state = const FamilyOnlineState(stage: OnlineStage.signedOut);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  @override
  void dispose() {
    _familySub?.cancel();
    _requestSub?.cancel();
    _daySub?.cancel();
    _notesSub?.cancel();
    _squareSub?.cancel();
    _bridgesSub?.cancel();
    _tugsSub?.cancel();
    _postsSub?.cancel();
    _playsSub?.cancel();
    _roundsSub?.cancel();
    _talkSub?.cancel();
    _typersSub?.cancel();
    _bottlesSub?.cancel();
    _pondSub?.cancel();
    _slidesSub?.cancel();
    _balloonSub?.cancel();
    _newsSub?.cancel();
    _slotsSub?.cancel();
    _landsSub?.cancel();
    _roadsSub?.cancel();
    _planetSub?.cancel();
    _weekSub?.cancel();
    _uploader.reset();
    super.dispose();
  }
}

/// Makes the backend for a player. Overridden in tests with fakes.
final familyBackendFactoryProvider = Provider<Future<FamilyBackend?> Function(String playerId)>(
  (ref) => (playerId) async => firebaseReady ? await FirebaseFamilyBackend.forPlayer(playerId) : null,
);

final familyOnlineProvider = StateNotifierProvider<FamilyOnlineController, FamilyOnlineState>((ref) {
  final playerId = ref.watch(currentPlayerIdProvider);
  final factory = ref.watch(familyBackendFactoryProvider);
  return FamilyOnlineController(backend: factory(playerId));
});
