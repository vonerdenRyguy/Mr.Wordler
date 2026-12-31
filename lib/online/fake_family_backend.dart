import 'dart:async';
import 'dart:math';

import '../fair/bottle_words.dart' show BottleResult;
import '../fair/big_balloon.dart' show Balloon, BalloonLink;
import '../fair/helter_skelter.dart' show Slide, SlideStep;
import '../fair/picture_post.dart' show kPostTries;
import '../play/play_turn.dart';
import '../play/round_game.dart';
import '../talk/talk.dart';
import '../settings/word_level.dart' show WordLevel;
import '../villagers/planet_news.dart' show NewsWeek;
import 'family_online_models.dart';

// An in-memory family server for tests: several FakeFamilyBackends (one
// per player or phone) share one FakeFamilyServer, so a test can play out
// "Nana starts a family, Leo asks, Nana says yes" without a network. It
// follows the same rules as firebase/firestore.rules.

class _FakeFamily {
  _FakeFamily(this.id, this.name, this.code);

  final String id;
  String name;
  String code;
  final Map<String, OnlineMember> members = {};
  final Map<String, JoinRequest> requests = {};
  final Map<String, FamilyDay> days = {};
  final Map<String, FamilyNote> notes = {};
  TownSquare square = const TownSquare();
  final Map<String, OnlineBridge> bridges = {};
  final Map<String, OnlineTug> tugs = {};
  final Map<String, OnlinePost> posts = {};
  final Map<String, PlayTurn> plays = {};
  final Map<String, FamilyRound> rounds = {};
  Talk talk = const Talk();
  Set<String> typers = const {};
  final Map<int, Map<String, OnlinePondPick>> ponds = {};
  final Map<String, Slide> slides = {};
  Balloon? balloon;
  final Map<String, NewsWeek> news = {};
  final Map<String, int> slots = {};
  final Map<String, FamilyLand> lands = {};
  final Map<String, Road> roads = {};
  PlanetState planet = const PlanetState();
  final Map<String, FamilyWeek> weeks = {};
}

class FakeFamilyServer {
  FakeFamilyServer({int seed = 1}) : _random = Random(seed);

  final Random _random;
  final Map<String, _FakeFamily> _families = {};
  final Map<String, String> _codes = {}; // code -> family id
  final Map<String, Map<String, Object?>> profiles = {};
  final Map<String, String> _uidByEmail = {}; // the same Google or email account signs back in as itself
  final _changes = StreamController<void>.broadcast();
  int _next = 1;

  /// How many times a land has been written, for tests.
  int landWrites = 0;

  /// The server's clock (bridges' movedAt, Mr. W's 20 hours).
  DateTime Function() now = DateTime.now;

  /// Set to make every call fail, as if the phone were offline.
  bool offline = false;

  String newId(String kind) => '$kind${_next++}';

  void _changed() => _changes.add(null);

  void _check() {
    if (offline) throw StateError('offline');
  }

  OnlineFamily? _snapshot(String familyId, String uid) {
    final f = _families[familyId];
    if (f == null || !f.members.containsKey(uid)) return null;
    final adult = f.members[uid]!.adult;
    return OnlineFamily(
      id: f.id,
      name: f.name,
      code: f.code,
      members: f.members.values.toList(),
      requests: adult ? f.requests.values.toList() : const [],
    );
  }

  String _uniqueCode() {
    while (true) {
      final code = newFamilyCode(_random);
      if (!_codes.containsKey(code)) return code;
    }
  }

  int get familyCount => _families.length;
}

class FakeFamilyBackend implements FamilyBackend {
  FakeFamilyBackend(this.server);

  final FakeFamilyServer server;
  OnlineAccount? _account;

  /// What the Google sheet hands back next (null: the person backs out).
  String? googleEmail = 'grownup@example.com';
  /// What Apple's sheet hands back next (null: the person backs out).
  String? appleEmail = 'x1y2@privaterelay.appleid.com';
  String? lastEmailLinkSentTo;

  @override
  OnlineAccount? get account => _account;

  String get _uid {
    final a = _account;
    if (a == null) throw StateError('not signed in');
    return a.uid;
  }

  _FakeFamily _family(String id) {
    final f = server._families[id];
    if (f == null) throw StateError('no such family');
    return f;
  }

  bool _isAdult(_FakeFamily f) => f.members[_uid]?.adult ?? false;

  /// Set to have Google turn everyone down, internet or not.
  bool googleBroken = false;

  @override
  Future<OnlineAccount?> signInWithGoogle() async {
    server._check();
    if (googleBroken) throw const GoogleSignInBroken();
    final email = googleEmail;
    if (email == null) return null;
    final uid = server._uidByEmail.putIfAbsent(email, () => server.newId('u'));
    return _account = OnlineAccount(uid: uid, method: SignInMethod.google, email: email);
  }

  @override
  Future<OnlineAccount?> signInWithApple() async {
    server._check();
    final email = appleEmail;
    if (email == null) return null;
    final uid = server._uidByEmail.putIfAbsent(email, () => server.newId('u'));
    return _account = OnlineAccount(uid: uid, method: SignInMethod.apple, email: email);
  }

  @override
  Future<void> sendEmailLink(String email) async {
    server._check();
    lastEmailLinkSentTo = email;
  }

  @override
  bool isEmailLink(String link) => link.startsWith('https://fake.link/');

  @override
  Future<OnlineAccount> finishEmailLink({required String email, required String link}) async {
    server._check();
    if (!isEmailLink(link)) throw ArgumentError('not a sign-in link');
    final uid = server._uidByEmail.putIfAbsent(email, () => server.newId('u'));
    return _account = OnlineAccount(uid: uid, method: SignInMethod.email, email: email);
  }

  @override
  Future<OnlineAccount> signInAsChild() async {
    server._check();
    return _account = OnlineAccount(uid: server.newId('u'), method: SignInMethod.child);
  }

  @override
  Future<void> signOut() async => _account = null;

  @override
  Future<void> saveProfile({int? birthYear, AgeGroup? group, String? familyId, bool clearFamily = false}) async {
    server._check();
    final p = server.profiles.putIfAbsent(_uid, () => {});
    if (birthYear != null) p['birthYear'] = birthYear;
    if (group != null) p['group'] = group.name;
    if (familyId != null || clearFamily) p['familyId'] = familyId;
  }

  @override
  Future<String?> savedFamilyId() async {
    server._check();
    return server.profiles[_uid]?['familyId'] as String?;
  }

  @override
  Future<OnlineFamily> createFamily({required String name, required MemberInfo me}) async {
    server._check();
    if (_account?.method == SignInMethod.child) throw StateError('children cannot start a family');
    final f = _FakeFamily(server.newId('f'), name, server._uniqueCode());
    f.members[_uid] = OnlineMember(uid: _uid, name: me.name, colorIndex: me.colorIndex, level: me.level, adult: true);
    server._families[f.id] = f;
    server._codes[f.code] = f.id;
    server.profiles.putIfAbsent(_uid, () => {})['familyId'] = f.id;
    server._changed();
    return server._snapshot(f.id, _uid)!;
  }

  @override
  Future<FamilyPreview?> findFamily(String code) async {
    server._check();
    final id = server._codes[code];
    final f = id == null ? null : server._families[id];
    if (f == null) return null;
    return FamilyPreview(
      familyId: f.id,
      name: f.name,
      adultNames: [
        for (final m in f.members.values)
          if (m.adult) m.name
      ],
    );
  }

  @override
  Future<void> requestToJoin({
    required FamilyPreview family,
    required String code,
    required MemberInfo me,
    required int birthYear,
    required AgeGroup group,
  }) async {
    server._check();
    final f = _family(family.familyId);
    if (f.code != code) throw StateError('wrong code');
    f.requests[_uid] = JoinRequest(
      uid: _uid,
      name: me.name,
      colorIndex: me.colorIndex,
      level: me.level,
      birthYear: birthYear,
      group: group,
    );
    server._changed();
  }

  @override
  Future<void> cancelRequest(String familyId) async {
    server._check();
    server._families[familyId]?.requests.remove(_uid);
    server._changed();
  }

  RequestStatus _requestStatus(String familyId, String uid) {
    final f = server._families[familyId];
    if (f == null) return RequestStatus.declined;
    if (f.members.containsKey(uid)) return RequestStatus.accepted;
    if (f.requests.containsKey(uid)) return RequestStatus.waiting;
    return RequestStatus.declined;
  }

  // Both watchers keep the account they started with, like Firestore's
  // listeners, so a sign-out while one is open doesn't break it.
  @override
  Stream<RequestStatus> watchRequest(String familyId) async* {
    final uid = _uid;
    yield _requestStatus(familyId, uid);
    await for (final _ in server._changes.stream) {
      yield _requestStatus(familyId, uid);
    }
  }

  @override
  Stream<OnlineFamily?> watchFamily(String familyId) async* {
    final uid = _uid;
    yield server._snapshot(familyId, uid);
    await for (final _ in server._changes.stream) {
      yield server._snapshot(familyId, uid);
    }
  }

  @override
  Future<void> approve(String familyId, JoinRequest request) async {
    server._check();
    final f = _family(familyId);
    if (!_isAdult(f)) throw StateError('only grown-ups can say yes');
    if (!f.requests.containsKey(request.uid)) return;
    // One person per harbor (spec-19).
    if (f.members.length >= kFamilySize) throw const FamilyFull();
    f.requests.remove(request.uid);
    f.members[request.uid] = OnlineMember(
      uid: request.uid,
      name: request.name,
      colorIndex: request.colorIndex,
      level: request.level,
      adult: request.group == AgeGroup.adult,
    );
    server._changed();
  }

  @override
  Future<void> decline(String familyId, JoinRequest request) async {
    server._check();
    final f = _family(familyId);
    if (!_isAdult(f)) throw StateError('only grown-ups can say no');
    f.requests.remove(request.uid);
    server._changed();
  }

  @override
  Future<void> updateMe(String familyId, MemberInfo me) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(name: me.name, colorIndex: me.colorIndex, level: me.level);
    server._changed();
  }

  @override
  Future<void> setPlayedDay(String familyId, String dayKey) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(playedDay: dayKey);
    server._changed();
  }

  // ---- spec-09 ----

  @override
  Stream<FamilyDay> watchDay(String familyId, String dayKey) async* {
    final uid = _uid;
    FamilyDay? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return f.days[dayKey] ?? const FamilyDay();
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final d = read();
      if (d == null) return;
      yield d;
    }
  }

  @override
  Future<FamilyDay> getDay(String familyId, String dayKey) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    return f.days[dayKey] ?? const FamilyDay();
  }

  @override
  Future<FamilyDay> changeDay(
    String familyId,
    String dayKey, {
    required String yesterdayKey,
    required FamilyDay Function(FamilyDay today, FamilyDay yesterday) change,
  }) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    final before = f.days[dayKey] ?? const FamilyDay();
    final after = change(before, f.days[yesterdayKey] ?? const FamilyDay());
    // As the rules: only your own letters, and a found word stays found.
    for (final e in after.found.entries) {
      if (e.key != _uid && !_sameList(before.found[e.key], e.value)) throw StateError('only your own letters');
    }
    if (before.solved && !after.solved) throw StateError('a found word stays found');
    f.days[dayKey] = after;
    server._changed();
    return after;
  }

  bool _sameList(List<int>? a, List<int> b) =>
      a != null && a.length == b.length && [for (int i = 0; i < b.length; i++) a[i] == b[i]].every((x) => x);

  @override
  Future<void> setBottleResult(String familyId, BottleResult result) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(bottle: result);
    server._changed();
  }

  @override
  Future<void> setLook(String familyId, String look) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(look: look);
    server._changed();
  }

  @override
  Future<void> updateBuildings(
    String familyId, {
    required Map<String, int> buildings,
    required List<String> newBuildings,
    required String newOn,
  }) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(buildings: buildings, newBuildings: newBuildings, newOn: newOn);
    server._changed();
  }

  // ---- spec-10 ----

  @override
  Stream<List<FamilyNote>> watchNotes(String familyId, List<String> days) async* {
    final uid = _uid;
    List<FamilyNote>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [
        for (final n in f.notes.values)
          if (days.contains(n.day) && n.kind != NoteKind.bottle) n
      ];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final n = read();
      if (n == null) return;
      yield n;
    }
  }

  @override
  Future<FamilyNote> sendNote(String familyId, FamilyNote note) async {
    server._check();
    final f = _family(familyId);
    // As the rules: members only, as yourself, to someone else in the family.
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    if (note.from != _uid) throw StateError('only as yourself');
    if (note.to == _uid || !f.members.containsKey(note.to)) throw StateError('only to someone in the family');
    if (note.kind == NoteKind.gift && !RegExp(r'^[A-Z]$').hasMatch(note.letter ?? '')) throw StateError('one letter');
    if (note.kind == NoteKind.bottle && !RegExp(r'^[A-Z]{4,5}$').hasMatch(note.word ?? '')) {
      throw StateError('a 4 or 5 letter word');
    }
    final saved = note.withId(server.newId('n'));
    f.notes[saved.id] = saved;
    server._changed();
    return saved;
  }

  @override
  Future<void> cleanUpNotes(String familyId, List<String> keepDays) async {
    server._check();
    final f = _family(familyId);
    final uid = _uid;
    f.notes.removeWhere((_, n) => n.to == uid && n.kind != NoteKind.bottle && !keepDays.contains(n.day));
    server._changed();
  }

  @override
  Stream<Map<String, OnlinePondPick>> watchPond(String familyId, int day) async* {
    final uid = _uid;
    Map<String, OnlinePondPick>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return {...?f.ponds[day]};
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  @override
  Future<void> submitPond(String familyId, int day, List<String> words, WordLevel level) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final ok = words.length == 3 && words.every((w) => RegExp(r'^[A-Z]{3,8}$').hasMatch(w));
    if (!ok) throw StateError('three words of 3-8 capital letters');
    final today = f.ponds.putIfAbsent(day, () => {});
    if (today.containsKey(_uid)) return;
    today[_uid] = OnlinePondPick(words: words, level: level, at: server.now().millisecondsSinceEpoch);
    server._changed();
  }

  @override
  Future<void> cleanUpPonds(String familyId, int today) async {
    server._check();
    final f = _family(familyId);
    f.ponds.removeWhere((day, _) => day < today - 7);
    server._changed();
  }

  // ---- Helter Skelter (spec-28), following firebase/firestore.rules ----

  static final _slideId = RegExp(r'^s[0-9]{1,5}$');
  static final _slideWord = RegExp(r'^[A-Z]{3,4}$');

  static int _slideNumber(String id) => int.tryParse(id.substring(1)) ?? 0;

  @override
  Stream<List<Slide>> watchSlides(String familyId) async* {
    final uid = _uid;
    List<Slide>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return f.slides.values.toList()..sort((a, b) => _slideNumber(a.id).compareTo(_slideNumber(b.id)));
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  @override
  Future<void> startSlide(String familyId, Slide fresh) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final ok = _slideId.hasMatch(fresh.id) &&
        fresh.steps.isEmpty &&
        _slideWord.hasMatch(fresh.top) &&
        _slideWord.hasMatch(fresh.bottom) &&
        fresh.top.length == fresh.bottom.length &&
        fresh.par >= 1 &&
        fresh.par <= 9;
    if (!ok) throw StateError('not a new slide');
    if (f.slides.containsKey(fresh.id)) return;
    f.slides[fresh.id] = fresh;
    server._changed();
  }

  @override
  Future<bool> addSlideStep(String familyId, String slideId, SlideStep step, int before) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final slide = f.slides[slideId];
    if (slide == null) throw StateError('no such slide');
    if (step.by != _uid) throw StateError('a step is added by you');
    if (!_slideWord.hasMatch(step.word) || step.word.length != slide.letters) throw StateError('not a word of this slide');
    if (slide.done || slide.steps.length != before) return false;
    f.slides[slideId] = slide.withStep(step);
    server._changed();
    return true;
  }

  @override
  Future<void> cleanUpSlides(String familyId, int nowMs) async {
    server._check();
    final f = _family(familyId);
    final week = const Duration(days: 7).inMilliseconds;
    f.slides.removeWhere((_, s) => s.done && s.steps.last.at < nowMs - week);
    server._changed();
  }

  // ---- Big Balloon (spec-29), following firebase/firestore.rules ----

  static final _balloonWord = RegExp(r'^[A-Z]{3,8}$');
  static final _balloonDay = RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$');

  @override
  Stream<Balloon?> watchBalloon(String familyId) async* {
    final uid = _uid;
    (bool, Balloon?) read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return (false, null);
      return (true, f.balloon);
    }

    final first = read();
    if (!first.$1) return;
    yield first.$2;
    await for (final _ in server._changes.stream) {
      final r = read();
      if (!r.$1) return;
      yield r.$2;
    }
  }

  static String _linksJson(Balloon b) => _linkText(b.links);
  static String _linkText(List<BalloonLink> links) => links.map((l) => '${l.word}|${l.by}|${l.day}|${l.bags}').join(',');
  static bool _sameLinks(List<BalloonLink> a, List<BalloonLink> b) => _linkText(a) == _linkText(b);

  bool _balloonAllowed(Balloon? old, Balloon next) {
    final firstLink = next.links.isNotEmpty ? next.links.first : null;
    bool gameStart() =>
        next.links.length == 1 &&
        firstLink!.by == 'game' &&
        firstLink.bags == 0 &&
        _balloonWord.hasMatch(firstLink.word) &&
        !next.done &&
        next.carried == 0;
    if (old == null) return gameStart() && next.prev == null;
    final n = old.links.length;
    if (!old.done &&
        next.links.length == n + 1 &&
        _sameLinks(next.links.sublist(0, n), old.links) &&
        next.weekKey == old.weekKey &&
        next.theme == old.theme &&
        next.goal == old.goal &&
        next.number == old.number &&
        next.carried == old.carried &&
        next.prev == null) {
      final l = next.links[n];
      final last = old.links.last.word;
      final days = {for (final k in old.links) if (k.by != 'game' && k.by != 'mrw') k.by: k.day};
      return l.by == _uid &&
          _balloonWord.hasMatch(l.word) &&
          l.word[0] == last[last.length - 1] &&
          (l.bags == 1 || l.bags == 2) &&
          _balloonDay.hasMatch(l.day) &&
          !old.links.any((k) => k.by == _uid && k.day == l.day) &&
          days[_uid] != l.day &&
          next.done == (next.bags >= old.goal);
    }
    if (!old.done &&
        _linksJson(next) == _linksJson(old) &&
        next.weekKey.compareTo(old.weekKey) > 0 &&
        next.carried == old.carried + 1 &&
        next.number == old.number &&
        !next.done) {
      return true;
    }
    if (old.done &&
        next.weekKey.compareTo(old.weekKey) > 0 &&
        next.number == old.number + 1 &&
        gameStart() &&
        next.prev != null &&
        next.prev!.done &&
        _linksJson(next.prev!) == _linksJson(old)) {
      return true;
    }
    return false;
  }

  @override
  Future<bool> changeBalloon(String familyId, Balloon? Function(Balloon? current) change) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final next = change(f.balloon);
    if (next == null) return false;
    if (!_balloonAllowed(f.balloon, next)) throw StateError('not an allowed balloon change');
    f.balloon = next;
    server._changed();
    return true;
  }

  // ---- Planet News (spec-46), following firebase/firestore.rules ----

  @override
  Stream<NewsWeek?> watchNews(String familyId, String saturday) async* {
    final uid = _uid;
    bool inside() => server._families[familyId]?.members.containsKey(uid) ?? false;
    if (!inside()) return;
    yield server._families[familyId]!.news[saturday];
    await for (final _ in server._changes.stream) {
      if (!inside()) return;
      yield server._families[familyId]!.news[saturday];
    }
  }

  @override
  Future<NewsWeek?> changeNews(String familyId, String saturday, NewsWeek? Function(NewsWeek? current) change) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final old = f.news[saturday], next = change(old);
    if (next == null) return old;
    final had = old?.votes ?? const <String, String>{};
    final mineOnly = next.votes.length <= had.length + 1 &&
        had.entries.every((e) => next.votes[e.key] == e.value) &&
        next.votes.keys.every((k) => had.containsKey(k) || k == _uid);
    if (!mineOnly || (old != null && !next.sameStory(old)) || (old != null && next.votes.length == had.length)) {
      throw StateError('not an allowed change of the news');
    }
    f.news[saturday] = next;
    server._changed();
    return next;
  }

  @override
  Future<void> cleanUpNews(String familyId, String saturday) async {
    _family(familyId).news.removeWhere((day, _) => day.compareTo(saturday) < 0);
  }

  @override
  Stream<List<FamilyNote>> watchBottles(String familyId) async* {
    final uid = _uid;
    List<FamilyNote>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [
        for (final n in f.notes.values)
          if (n.kind == NoteKind.bottle) n
      ];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final n = read();
      if (n == null) return;
      yield n;
    }
  }

  @override
  Future<void> deleteNote(String familyId, String id) async {
    server._check();
    final f = _family(familyId);
    final n = f.notes[id];
    if (n == null) return;
    if (n.to != _uid && n.from != _uid) throw StateError('only the sender or receiver');
    f.notes.remove(id);
    server._changed();
  }

  /// Every gift and cheer on the server, for tests.
  List<FamilyNote> allNotes(String familyId) => [...?server._families[familyId]?.notes.values];

  @override
  Future<void> setWants(String familyId, String? letter, String dayKey) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = letter == null ? m.copyWith(clearWants: true) : m.copyWith(wants: letter, wantsOn: dayKey);
    server._changed();
  }

  // ---- spec-13 ----

  @override
  Stream<TownSquare> watchSquare(String familyId) async* {
    final uid = _uid;
    TownSquare? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return f.square;
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  @override
  Future<TownSquare> changeSquare(String familyId, TownSquare Function(TownSquare square) change) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    final before = f.square;
    final after = change(before);
    // As the rules: nothing is taken away, and a retired square is left alone.
    if (before.retired) throw StateError('the Town Square is retired');
    if (after.bricks < before.bricks || after.bricks > before.bricks + 5) {
      throw StateError('bricks go up by at most 5');
    }
    if (after.spent < before.spent || after.built.length < before.built.length) {
      throw StateError('finished buildings stay finished');
    }
    f.square = after;
    server._changed();
    return after;
  }

  /// Puts the Town Square as an older version left it, for tests.
  void setSquare(String familyId, TownSquare square) {
    server._families[familyId]!.square = square;
    server._changed();
  }

  // ---- spec-19: this week's goal ----

  @override
  Stream<FamilyWeek> watchWeek(String familyId, String weekKey) =>
      _watch(familyId, (f) => f.weeks[weekKey] ?? FamilyWeek(week: weekKey));

  @override
  Future<FamilyWeek> getWeek(String familyId, String weekKey) async {
    server._check();
    return _family(familyId).weeks[weekKey] ?? FamilyWeek(week: weekKey);
  }

  @override
  Future<FamilyWeek> changeWeek(String familyId, String weekKey, FamilyWeek Function(FamilyWeek now) change) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    if (!f.members.containsKey(me)) throw StateError('members only');
    final before = f.weeks[weekKey] ?? FamilyWeek(week: weekKey);
    final after = change(before);
    if (identical(after, before)) return before;
    // As the rules: your own vote and your own progress, which only goes up; a
    // chosen goal stays chosen and a done one stays done.
    for (final uid in {...before.picks.keys, ...after.picks.keys}) {
      if (uid != me && before.picks[uid] != after.picks[uid]) throw StateError('only your own vote');
    }
    for (final uid in {...before.progress.keys, ...after.progress.keys}) {
      for (final kind in GoalKind.values) {
        final was = before.progress[uid]?[kind] ?? 0, now = after.progress[uid]?[kind] ?? 0;
        if (uid != me && was != now) throw StateError('only your own progress');
        if (now < was) throw StateError('progress only goes up');
      }
    }
    if (before.goal != null && (after.goal != before.goal || after.target != before.target)) {
      throw StateError('a chosen goal stays');
    }
    if (before.done && !after.done) throw StateError('done stays done');
    f.weeks[weekKey] = after;
    server._changed();
    return after;
  }

  /// A week as the server has it, for tests.
  FamilyWeek weekOf(String familyId, String weekKey) =>
      server._families[familyId]?.weeks[weekKey] ?? FamilyWeek(week: weekKey);

  /// The Town Square as the server has it, for tests.
  TownSquare squareOf(String familyId) => server._families[familyId]?.square ?? const TownSquare();

  // ---- spec-19 ----

  @override
  Stream<Map<String, int>> watchSlots(String familyId) => _watch(familyId, (f) => Map<String, int>.of(f.slots));

  @override
  Future<int?> claimSlot(String familyId) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    if (!f.members.containsKey(me)) throw StateError('members only');
    // Members are kept in the order they joined.
    final slot = slotToClaim(f.slots, uid: me, joinOrder: f.members.keys.toList());
    if (slot != null && f.slots[me] != slot) {
      f.slots[me] = slot;
      server._changed();
    }
    return slot;
  }

  @override
  Future<Map<String, int>> getSlots(String familyId) async {
    server._check();
    return Map<String, int>.of(_family(familyId).slots);
  }

  @override
  Stream<Map<String, FamilyLand>> watchLands(String familyId) =>
      _watch(familyId, (f) => Map<String, FamilyLand>.of(f.lands));

  @override
  Future<Map<String, FamilyLand>> getLands(String familyId) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    return Map<String, FamilyLand>.of(f.lands);
  }

  @override
  Future<void> putLand(String familyId, FamilyLand land) async {
    server._check();
    final f = _family(familyId);
    // As the rules: your own land only, and a sensible size.
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    if (land.uid != _uid) throw StateError('only your own land');
    final data = land.toData();
    if ((data['letters'] as String).length > 40000 || (data['fog'] as String).length > 50000) {
      throw StateError('too big');
    }
    // Stored the way it travels.
    f.lands[_uid] = FamilyLand.fromData(_uid, data)!;
    server.landWrites++;
    server._changed();
  }

  @override
  Stream<List<Road>> watchRoads(String familyId) => _watch(familyId, (f) => f.roads.values.toList());

  @override
  Future<void> createRoad(String familyId, Road road) async {
    server._check();
    final f = _family(familyId);
    // As the rules: your own road, between two members, made once.
    if (road.by != _uid || !road.has(_uid)) throw StateError('only your own road');
    if (road.a.compareTo(road.b) >= 0 || !f.members.containsKey(road.a) || !f.members.containsKey(road.b)) {
      throw StateError('between two of the family');
    }
    if (f.roads.containsKey(road.id)) return;
    f.roads[road.id] = road;
    server._changed();
  }

  @override
  Stream<PlanetState> watchPlanet(String familyId) => _watch(familyId, (f) => f.planet);

  @override
  Future<PlanetState> changePlanet(String familyId, PlanetState Function(PlanetState now) change) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid)) throw StateError('members only');
    final before = f.planet;
    final after = change(before);
    if (identical(after, before)) return before;
    // As the rules: nothing goes back, and you light one pane at a time, as
    // yourself.
    if (before.wallOpen && !after.wallOpen) throw StateError('open stays open');
    if (before.lanternLit && !after.lanternLit) throw StateError('lit stays lit');
    for (final e in before.panes.entries) {
      final now = after.panes[e.key];
      if (now == null || now.word != e.value.word || now.by != e.value.by) throw StateError('a lit pane stays lit');
    }
    final added = after.panes.keys.where((k) => !before.panes.containsKey(k)).toList();
    if (added.length > 1) throw StateError('one pane at a time');
    if (added.isNotEmpty && (after.panes[added.single]!.by != _uid || after.lastPane != added.single)) {
      throw StateError('only as yourself');
    }
    f.planet = after;
    server._changed();
    return after;
  }

  /// The clouds and the Lantern as the server has them, for tests.
  PlanetState planetOf(String familyId) => server._families[familyId]?.planet ?? const PlanetState();

  /// Every road on the server, for tests.
  List<Road> roadsOf(String familyId) => [...?server._families[familyId]?.roads.values];

  /// Everyone's harbor as the server has it, for tests.
  Map<String, int> slotsOf(String familyId) => {...?server._families[familyId]?.slots};

  @override
  Future<void> setSeen(String familyId, String dayKey) async {
    server._check();
    final f = _family(familyId);
    final m = f.members[_uid];
    if (m == null) return;
    f.members[_uid] = m.copyWith(seenOn: dayKey);
    server._changed();
  }

  /// Something in the family as it changes; ends if this account is out. Like
  /// Firestore's listeners it keeps the account it started with.
  Stream<T> _watch<T>(String familyId, T Function(_FakeFamily f) read) async* {
    final uid = _uid;
    var f = server._families[familyId];
    if (f == null || !f.members.containsKey(uid)) return;
    yield read(f);
    await for (final _ in server._changes.stream) {
      f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return;
      yield read(f);
    }
  }

  // ---- spec-21 ----

  @override
  Stream<List<OnlineBridge>> watchBridges(String familyId) async* {
    final uid = _uid;
    List<OnlineBridge>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [
        for (final b in f.bridges.values)
          if (b.has(uid)) b
      ];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  @override
  Future<OnlineBridge> startBridge(
    String familyId, {
    required String partner,
    required int from,
    required OnlineBridge Function(String id) make,
  }) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    if (!f.members.containsKey(me) || !f.members.containsKey(partner) || partner == me) {
      throw StateError('both must be in the family');
    }
    for (var n = from; n < from + 20; n++) {
      final id = onlineBridgeId(me, partner, n);
      final there = f.bridges[id];
      if (there != null && !there.game.done) return there;
      if (there != null) continue;
      final made = make(id);
      // As the rules: you are seat a, nothing laid yet, 5 letters each.
      if (made.a != me || made.b != partner || made.game.planks.isNotEmpty || made.game.turn != 0) {
        throw StateError('a new bridge starts empty, with you first');
      }
      if (!RegExp(r'^[A-Z]{5}$').hasMatch(made.startA) || !RegExp(r'^[A-Z]{5}$').hasMatch(made.startB)) {
        throw StateError('5 letters each');
      }
      final saved = made.withGame(made.game, movedAt: server.now().millisecondsSinceEpoch);
      f.bridges[id] = saved;
      server._changed();
      return saved;
    }
    throw StateError('too many bridges');
  }

  @override
  Future<OnlineBridge?> changeBridge(
      String familyId, String id, OnlineBridge? Function(OnlineBridge now) change) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    final before = f.bridges[id];
    if (before == null || !f.members.containsKey(me)) return null;
    final after = change(before);
    if (after == null) return null;
    // As the rules.
    if (!before.has(me)) throw StateError('only the two of you');
    if (before.game.done) throw StateError('a finished bridge never changes');
    if (after.a != before.a ||
        after.b != before.b ||
        after.game.length != before.game.length ||
        after.startA != before.startA ||
        after.startB != before.startB) {
      throw StateError('who, how long and the starting letters never change');
    }
    final myTurn = before.game.turn == before.seatOf(me);
    final away = server.now().millisecondsSinceEpoch - before.movedAt >= kMrWHelpsAfter.inMilliseconds;
    final gone = !f.members.containsKey(before.partnerOf(me));
    if (!myTurn && !away && !gone) throw StateError('not your turn');
    final saved = after.withGame(after.game, movedAt: server.now().millisecondsSinceEpoch);
    f.bridges[id] = saved;
    server._changed();
    return saved;
  }

  @override
  Future<void> deleteBridge(String familyId, String id) async {
    server._check();
    final f = _family(familyId);
    final b = f.bridges[id];
    if (b == null) return;
    if (!b.has(_uid)) throw StateError('only the two of you');
    f.bridges.remove(id);
    server._changed();
  }

  // ---- spec-30 ----

  @override
  Stream<List<OnlinePost>> watchPosts(String familyId) async* {
    final uid = _uid;
    List<OnlinePost>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [
        for (final p in f.posts.values)
          if (p.has(uid)) p
      ];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  @override
  Future<OnlinePost> createPost(String familyId, OnlinePost post) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    final p = post.post;
    // As the rules: you send it, to another member, with nothing done.
    if (!f.members.containsKey(me) || p.from != me || !f.members.containsKey(p.to) || p.to == me) {
      throw StateError('both must be in the family, and you send it');
    }
    if (f.posts.containsKey(p.id)) throw StateError('already there');
    if (p.offered.length != 6 || p.sent.isEmpty || p.sent.length > 2 || !p.sent.every(p.offered.contains)) {
      throw StateError('1 or 2 of the 6 offered pictures');
    }
    if (p.tries != 0 || p.hintUsed || p.done || p.spelled) throw StateError('a new post starts fresh');
    final saved = post.withMoved(server.now().millisecondsSinceEpoch);
    f.posts[p.id] = saved;
    server._changed();
    return saved;
  }

  @override
  Future<OnlinePost?> changePost(String familyId, String id, OnlinePost? Function(OnlinePost now) change) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    final before = f.posts[id];
    if (before == null || !f.members.containsKey(me)) return null;
    final after = change(before);
    if (after == null) return null;
    final b = before.post, a = after.post;
    // As the rules.
    if (!before.has(me)) throw StateError('only the two of you');
    if (b.done) throw StateError('a finished post never changes');
    if (a.from != b.from ||
        a.to != b.to ||
        a.word != b.word ||
        a.letters != b.letters ||
        a.offered.join(',') != b.offered.join(',') ||
        a.sent.join(',') != b.sent.join(',')) {
      throw StateError('who, the word, the letters and the pictures never change');
    }
    if (a.hintUsed != b.hintUsed && !(a.hintUsed && !b.hintUsed)) throw StateError('a hint is not taken back');
    if (a.tries < b.tries || a.tries > kPostTries) throw StateError('tries only go up');
    if (a.spelled && !a.done) throw StateError('spelled means done');
    if (a.done != (a.spelled || a.tries == kPostTries)) throw StateError('done once spelled or out of tries');
    if (b.to == me) {
      if (a.tries > b.tries + 1) throw StateError('one try at a time');
    } else {
      // The sender's Mr. W: the speller has been away 20 hours or has left.
      final away = server.now().millisecondsSinceEpoch - before.movedAt >= 20 * 3600 * 1000;
      final gone = !f.members.containsKey(b.to);
      if (!(away || gone)) throw StateError('not yours to spell');
      if (!a.spelled || a.tries > b.tries + 2) throw StateError('Mr. W spells it, in a try or two');
    }
    final saved = after.withMoved(server.now().millisecondsSinceEpoch);
    f.posts[id] = saved;
    server._changed();
    return saved;
  }

  @override
  Future<void> deletePost(String familyId, String id) async {
    server._check();
    final f = _family(familyId);
    final p = f.posts[id];
    if (p == null) return;
    if (!p.has(_uid)) throw StateError('only the two of you');
    f.posts.remove(id);
    server._changed();
  }

  /// Every post on the server, for tests.
  List<OnlinePost> allPosts(String familyId) => [...?server._families[familyId]?.posts.values];

  // ---- Hide the hen and Draw it, following firebase/firestore.rules ----

  @override
  Stream<List<PlayTurn>> watchPlays(String familyId) async* {
    final uid = _uid;
    List<PlayTurn>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [for (final t in f.plays.values) if (t.has(uid)) t];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final now = read();
      if (now == null) return;
      yield now;
    }
  }

  @override
  Future<void> createPlay(String familyId, PlayTurn turn) async {
    server._check();
    final f = _family(familyId);
    if (!f.members.containsKey(_uid) || turn.from != _uid || turn.to == _uid || !f.members.containsKey(turn.to)) {
      throw StateError('both must be in the family, and you send it');
    }
    if (f.plays.containsKey(turn.id)) throw StateError('already there');
    if (turn.done || turn.tries != 0) throw StateError('a new turn starts fresh');
    f.plays[turn.id] = turn.movedAt(server.now().millisecondsSinceEpoch);
    server._changed();
  }

  @override
  Future<void> finishPlay(String familyId, String id, int tries) async {
    server._check();
    final f = _family(familyId), t = f.plays[id];
    if (t == null || t.to != _uid || t.done) throw StateError('only whoever it is for, once');
    f.plays[id] = t.finished(tries).movedAt(server.now().millisecondsSinceEpoch);
    server._changed();
  }

  @override
  Future<void> deletePlay(String familyId, String id) async {
    server._check();
    final f = _family(familyId);
    if (!(f.plays[id]?.has(_uid) ?? true)) throw StateError('only the two of you');
    f.plays.remove(id);
    server._changed();
  }

  // ---- Pass it on and Who said it? (spec-48), following firebase/firestore.rules ----

  @override
  Stream<List<FamilyRound>> watchRounds(String familyId) => _follow(familyId, (f) => f.rounds.values.toList());

  /// Something of the family, as it changes, for as long as you are in it.
  Stream<T> _follow<T extends Object>(String familyId, T Function(_FakeFamily f) of) async* {
    final uid = _uid;
    T? read() {
      final f = server._families[familyId];
      return f == null || !f.members.containsKey(uid) ? null : of(f);
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final now = read();
      if (now == null) return;
      yield now;
    }
  }

  @override
  Future<FamilyRound?> changeRound(String familyId, String id, FamilyRound? Function(FamilyRound? now) change) async {
    server._check();
    final f = _family(familyId), before = f.rounds[id];
    if (!f.members.containsKey(_uid)) throw StateError('not a member');
    final after = change(before);
    if (after == null) return before;
    if (after.id != id || !roundStepAllowed(before, after, _uid, server.now(), mayType: _mayType(f))) throw StateError('not an allowed step');
    // Through its saved form, as the real server would give it back.
    f.rounds[id] = FamilyRound.fromData(id, after.toData(), at: server.now().millisecondsSinceEpoch)!;
    server._changed();
    return f.rounds[id];
  }

  @override
  Future<void> deleteRound(String familyId, String id) async {
    server._check();
    _family(familyId).rounds.remove(id);
    server._changed();
  }

  // ---- Family talk (spec-48), following firebase/firestore.rules ----

  bool _mayType(_FakeFamily f) => f.members[_uid]!.adult || f.typers.contains(_uid);

  @override
  Stream<Talk> watchTalk(String familyId) => _follow(familyId, (f) => f.talk);

  @override
  Future<void> changeTalk(String familyId, Talk? Function(Talk now) change) async {
    server._check();
    final f = _family(familyId), me = f.members[_uid];
    if (me == null) throw StateError('not a member');
    final after = change(f.talk);
    if (after == null) return;
    if (!talkStepAllowed(f.talk, after, _uid, adult: me.adult, mayType: _mayType(f))) throw StateError('not an allowed step');
    f.talk = Talk.fromData(after.toData());
    server._changed();
  }

  @override
  Stream<Set<String>> watchTypers(String familyId) => _follow(familyId, (f) => f.typers);

  @override
  Future<void> setTypers(String familyId, Set<String> uids) async {
    server._check();
    final f = _family(familyId);
    if (!(f.members[_uid]?.adult ?? false)) throw StateError('grown-ups only');
    f.typers = {...uids};
    server._changed();
  }

  // ---- spec-25 ----

  @override
  Stream<List<OnlineTug>> watchTugs(String familyId) async* {
    final uid = _uid;
    List<OnlineTug>? read() {
      final f = server._families[familyId];
      if (f == null || !f.members.containsKey(uid)) return null;
      return [
        for (final t in f.tugs.values)
          if (t.has(uid)) t
      ];
    }

    final first = read();
    if (first == null) return;
    yield first;
    await for (final _ in server._changes.stream) {
      final s = read();
      if (s == null) return;
      yield s;
    }
  }

  static final _tugHand = RegExp(r'^[A-Z]{7}$');

  @override
  Future<OnlineTug> startTug(
    String familyId, {
    required String partner,
    required int from,
    required OnlineTug Function(String id) make,
  }) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    if (!f.members.containsKey(me) || !f.members.containsKey(partner) || partner == me) {
      throw StateError('both must be in the family');
    }
    for (var n = from; n < from + 20; n++) {
      final id = onlineBridgeId(me, partner, n);
      final there = f.tugs[id];
      if (there != null && !there.game.done) return there;
      if (there != null) continue;
      final made = make(id);
      // As the rules: you are seat a, nothing played, 7 letters.
      if (made.a != me ||
          made.b != partner ||
          made.game.finished.any((f) => f) ||
          made.game.plays.any((p) => p.isNotEmpty)) {
        throw StateError('a new match starts with nothing played, with you as seat a');
      }
      if (!_tugHand.hasMatch(made.game.letters.join())) throw StateError('7 letters');
      final saved = made.withGame(made.game, movedAt: server.now().millisecondsSinceEpoch);
      f.tugs[id] = saved;
      server._changed();
      return saved;
    }
    throw StateError('too many matches');
  }

  @override
  Future<OnlineTug?> changeTug(String familyId, String id, OnlineTug? Function(OnlineTug now) change) async {
    server._check();
    final f = _family(familyId);
    final me = _uid;
    final before = f.tugs[id];
    if (before == null || !f.members.containsKey(me)) return null;
    final after = change(before);
    if (after == null) return null;
    // As the rules.
    final was = before.game, now = after.game;
    if (!before.has(me)) throw StateError('only the two of you');
    if (was.done) throw StateError('a finished match never changes');
    if (after.a != before.a ||
        after.b != before.b ||
        now.seats[0].level != was.seats[0].level ||
        now.seats[1].level != was.seats[1].level) {
      throw StateError('seats and levels never change');
    }
    if (now.letters.join() != was.letters.join() || now.first != was.first) {
      throw StateError('the letters and who plays first never change');
    }
    final played = [
      for (var s = 0; s < 2; s++)
        if (!was.finished[s] && now.finished[s]) s
    ];
    if (played.length != 1 || [for (var s = 0; s < 2; s++) if (was.finished[s] && !now.finished[s]) s].isNotEmpty) {
      throw StateError('one round at a time, and a finished round stays');
    }
    final side = played.single, other = 1 - side;
    final unchanged = now.plays[other].length == was.plays[other].length &&
        [for (var i = 0; i < was.plays[other].length; i++) now.plays[other][i] == was.plays[other][i]].every((x) => x);
    if (!unchanged) throw StateError("the other's words never change");
    if (now.plays[side].length > 40 || now.plays[side].any((p) => p.pulls < 1 || p.pulls > 3)) {
      throw StateError('too many words, or a pull that is not 1 to 3');
    }
    final away = server.now().millisecondsSinceEpoch - before.movedAt >= kMrWHelpsAfter.inMilliseconds;
    final gone = !f.members.containsKey(before.partnerOf(me));
    if (side != before.seatOf(me) && !away && !gone) throw StateError('not your round');
    final saved = after.withGame(now, movedAt: server.now().millisecondsSinceEpoch);
    f.tugs[id] = saved;
    server._changed();
    return saved;
  }

  @override
  Future<void> deleteTug(String familyId, String id) async {
    server._check();
    final f = _family(familyId);
    final t = f.tugs[id];
    if (t == null) return;
    if (!t.has(_uid)) throw StateError('only the two of you');
    f.tugs.remove(id);
    server._changed();
  }

  /// Every match on the server, for tests.
  List<OnlineTug> allTugs(String familyId) => [...?server._families[familyId]?.tugs.values];

  /// Every bridge on the server, for tests.
  List<OnlineBridge> allBridges(String familyId) => [...?server._families[familyId]?.bridges.values];

  @override
  Future<String> newCode(String familyId) async {
    server._check();
    final f = _family(familyId);
    if (!_isAdult(f)) throw StateError('only grown-ups can change the code');
    server._codes.remove(f.code);
    f.code = server._uniqueCode();
    server._codes[f.code] = f.id;
    server._changed();
    return f.code;
  }

  @override
  Future<void> renameFamily(String familyId, String name) async {
    server._check();
    final f = _family(familyId);
    if (!_isAdult(f)) throw StateError('only grown-ups can rename the family');
    f.name = name;
    server._changed();
  }

  @override
  Future<void> removeMember(String familyId, String uid) async {
    server._check();
    final f = _family(familyId);
    if (uid != _uid && !_isAdult(f)) throw StateError('only grown-ups can remove someone');
    f.members.remove(uid);
    // Their harbor is free again.
    f.slots.remove(uid);
    f.lands.remove(uid);
    if (f.members.isEmpty) {
      server._families.remove(f.id);
      server._codes.remove(f.code);
    }
    server._changed();
  }

  @override
  Future<void> leave(String familyId) async {
    await removeMember(familyId, _uid);
    server.profiles[_uid]?['familyId'] = null;
  }

  @override
  Future<void> deleteAccount(String? familyId) async {
    server._check();
    if (familyId != null) {
      server._families[familyId]?.requests.remove(_uid);
      if (server._families[familyId]?.members.containsKey(_uid) ?? false) await leave(familyId);
    }
    server.profiles.remove(_uid);
    server._uidByEmail.removeWhere((_, uid) => uid == _uid);
    _account = null;
  }
}
