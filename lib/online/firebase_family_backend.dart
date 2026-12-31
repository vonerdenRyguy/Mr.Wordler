import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_sign_in/google_sign_in.dart';

import '../fair/bottle_words.dart' show BottleResult;
import '../fair/big_balloon.dart' show Balloon, kBalloonGame, kBalloonMrW;
import '../fair/helter_skelter.dart' show Slide, SlideStep;
import '../players/players.dart';
import '../settings/word_level.dart';
import '../villagers/planet_news.dart' show NewsWeek;
import '../play/play_turn.dart';
import '../play/round_game.dart';
import '../talk/talk.dart';
import '../reminders/game_notes.dart' show GamesNow;
import 'family_online_models.dart';

// The real family server: Firebase Authentication and Cloud Firestore,
// following firebase/firestore.rules. Each player on the phone gets their
// own named FirebaseApp, so each keeps their own sign-in (the first player
// uses the default app).

/// True once Firebase.initializeApp() worked in main(). False in tests and
/// on a build made without google-services.json.
bool firebaseReady = false;

const kAndroidPackage = 'com.wordler.mrwordler';

/// The sign-in needs a fresh sign-in first (asked for before deleting).
class RecentSignInNeeded implements Exception {
  const RecentSignInNeeded();
}

class FirebaseFamilyBackend implements FamilyBackend {
  FirebaseFamilyBackend._(this._app)
      : _auth = FirebaseAuth.instanceFor(app: _app),
        _db = FirebaseFirestore.instanceFor(app: _app);

  static Future<FirebaseFamilyBackend> forPlayer(String playerId) async {
    if (playerId == kFirstPlayerId) return FirebaseFamilyBackend._(Firebase.app());
    final name = 'player_$playerId';
    for (final app in Firebase.apps) {
      if (app.name == name) return FirebaseFamilyBackend._(app);
    }
    final app = await Firebase.initializeApp(name: name, options: Firebase.app().options);
    return FirebaseFamilyBackend._(app);
  }

  final FirebaseApp _app;
  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final _random = Random.secure();

  String get _uid {
    final u = _auth.currentUser;
    if (u == null) throw StateError('not signed in');
    return u.uid;
  }

  /// Runs [body] as one step on the server. When two phones write the same
  /// thing at the very same moment, the rules can see the other's write first
  /// and refuse a step that was fair when it was worked out, so it is worked
  /// out again from what is there now. Something that really isn't allowed is
  /// still refused, a few seconds later.
  Future<T> _inOneStep<T>(Future<T> Function(Transaction tx) body) async {
    for (var tries = 1;; tries++) {
      try {
        return await _db.runTransaction(body);
      } on FirebaseException catch (e) {
        if (tries >= 8 || e.code != 'permission-denied') rethrow;
        await Future<void>.delayed(Duration(milliseconds: 80 * tries + _random.nextInt(250)));
      }
    }
  }

  DocumentReference<Map<String, dynamic>> _family(String fid) => _db.collection('families').doc(fid);
  DocumentReference<Map<String, dynamic>> _member(String fid, String uid) =>
      _family(fid).collection('members').doc(uid);
  DocumentReference<Map<String, dynamic>> _request(String fid, String uid) =>
      _family(fid).collection('requests').doc(uid);
  DocumentReference<Map<String, dynamic>> _code(String code) => _db.collection('codes').doc(code);
  DocumentReference<Map<String, dynamic>> _profile(String uid) => _db.collection('users').doc(uid);

  static bool _byApple(User u) => u.providerData.any((p) => p.providerId == 'apple.com');

  OnlineAccount? _toAccount(User? u) {
    if (u == null) return null;
    final SignInMethod method;
    if (u.isAnonymous) {
      method = SignInMethod.child;
    } else if (u.providerData.any((p) => p.providerId == 'google.com')) {
      method = SignInMethod.google;
    } else if (_byApple(u)) {
      method = SignInMethod.apple;
    } else {
      method = SignInMethod.email;
    }
    return OnlineAccount(uid: u.uid, method: method, email: u.email);
  }

  /// Member documents in the order they joined (the server lists them by uid).
  /// One whose join time hasn't come back yet is the newest.
  static List<T> _asJoined<T extends DocumentSnapshot<Map<String, dynamic>>>(List<T> docs) {
    int joined(T d) {
      final at = d.data()?['joinedAt'];
      return at is Timestamp ? at.millisecondsSinceEpoch : 1 << 52;
    }

    return [...docs]..sort((a, b) => joined(a).compareTo(joined(b)));
  }

  @override
  OnlineAccount? get account => _toAccount(_auth.currentUser);

  Future<AuthCredential?> _googleCredential() async {
    final google = GoogleSignIn(scopes: const ['email']);
    // Always show the account chooser, so each player picks their own.
    await google.signOut();
    final GoogleSignInAccount? picked;
    try {
      picked = await google.signIn();
    } on PlatformException catch (e) {
      if (e.code == GoogleSignIn.kNetworkError) rethrow;
      debugPrint('Google sign-in: $e');
      throw const GoogleSignInBroken();
    }
    if (picked == null) return null;
    final tokens = await picked.authentication;
    await google.signOut();
    return GoogleAuthProvider.credential(idToken: tokens.idToken, accessToken: tokens.accessToken);
  }

  @override
  Future<OnlineAccount?> signInWithGoogle() async {
    final credential = await _googleCredential();
    if (credential == null) return null;
    final result = await _auth.signInWithCredential(credential);
    return _toAccount(result.user);
  }

  /// Apple's own sheet, which Firebase opens itself. Null when the person
  /// backed out. Asks for the email (Apple lets them hide it) and no name.
  Future<UserCredential?> _appleSheet() async {
    try {
      return await _auth.signInWithProvider(AppleAuthProvider().addScope('email'));
    } on FirebaseAuthException catch (e) {
      if (e.code == 'canceled') return null;
      if (e.code == 'account-exists-with-different-credential') throw const OtherSignInNeeded();
      rethrow;
    }
  }

  @override
  Future<OnlineAccount?> signInWithApple() async => _toAccount((await _appleSheet())?.user);

  /// Signs [user] in with Apple once more before the account goes: Apple wants
  /// its own side ended too, and that takes a code only the sheet gives.
  ///
  /// Not reauthenticateWithProvider: in firebase_auth 5.4 that one always
  /// checks the phone's first player, and stays stuck after "Cancel".
  Future<String?> _appleAgain(User user) async {
    final again = await _appleSheet();
    if (again == null) throw const RecentSignInNeeded();
    if (again.user?.uid != user.uid) {
      // Another Apple account: undo it, and delete nothing of the first one.
      if (again.additionalUserInfo?.isNewUser ?? false) await again.user?.delete();
      await _auth.signOut();
      throw const RecentSignInNeeded();
    }
    return again.additionalUserInfo?.authorizationCode;
  }

  ActionCodeSettings get _linkSettings => ActionCodeSettings(
        url: 'https://${_app.options.projectId}.firebaseapp.com/finishSignIn',
        handleCodeInApp: true,
        androidPackageName: kAndroidPackage,
        androidInstallApp: true,
        androidMinimumVersion: '1',
      );

  @override
  Future<void> sendEmailLink(String email) =>
      _auth.sendSignInLinkToEmail(email: email, actionCodeSettings: _linkSettings);

  @override
  bool isEmailLink(String link) => _auth.isSignInWithEmailLink(link);

  @override
  Future<OnlineAccount> finishEmailLink({required String email, required String link}) async {
    final result = await _auth.signInWithEmailLink(email: email, emailLink: link);
    return _toAccount(result.user)!;
  }

  @override
  Future<OnlineAccount> signInAsChild() async {
    final result = await _auth.signInAnonymously();
    return _toAccount(result.user)!;
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> saveProfile({int? birthYear, AgeGroup? group, String? familyId, bool clearFamily = false}) =>
      _profile(_uid).set({
        if (birthYear != null) 'birthYear': birthYear,
        if (group != null) 'group': group.name,
        if (familyId != null || clearFamily) 'familyId': familyId,
      }, SetOptions(merge: true));

  @override
  Future<String?> savedFamilyId() async {
    final snap = await _profile(_uid).get();
    return snap.data()?['familyId'] as String?;
  }

  Future<String> _freeCode() async {
    for (int i = 0; i < 20; i++) {
      final code = newFamilyCode(_random);
      final snap = await _code(code).get();
      if (!snap.exists) return code;
    }
    throw StateError('could not find a free family code');
  }

  Map<String, dynamic> _memberData(MemberInfo me, {required bool adult, String? joinCode}) => {
        'name': me.name,
        'colorIndex': me.colorIndex,
        'level': me.level.name,
        'adult': adult,
        if (joinCode != null) 'joinCode': joinCode,
        'joinedAt': FieldValue.serverTimestamp(),
      };

  @override
  Future<OnlineFamily> createFamily({required String name, required MemberInfo me}) async {
    final uid = _uid;
    final ref = _db.collection('families').doc();
    final code = await _freeCode();
    final batch = _db.batch()
      ..set(ref, {'name': name, 'code': code, 'createdBy': uid, 'createdAt': FieldValue.serverTimestamp()})
      ..set(_member(ref.id, uid), _memberData(me, adult: true, joinCode: code))
      ..set(_code(code), {
        'familyId': ref.id,
        'familyName': name,
        'adultNames': [me.name],
      })
      ..set(_profile(uid), {'familyId': ref.id}, SetOptions(merge: true));
    await batch.commit();
    return OnlineFamily(
      id: ref.id,
      name: name,
      code: code,
      members: [OnlineMember(uid: uid, name: me.name, colorIndex: me.colorIndex, level: me.level, adult: true)],
    );
  }

  @override
  Future<FamilyPreview?> findFamily(String code) async {
    final snap = await _code(code).get();
    final data = snap.data();
    if (data == null) return null;
    return FamilyPreview(
      familyId: data['familyId'] as String,
      name: data['familyName'] as String? ?? 'Your family',
      adultNames: [for (final n in (data['adultNames'] as List? ?? const [])) n as String],
    );
  }

  @override
  Future<void> requestToJoin({
    required FamilyPreview family,
    required String code,
    required MemberInfo me,
    required int birthYear,
    required AgeGroup group,
  }) =>
      _request(family.familyId, _uid).set({
        'name': me.name,
        'colorIndex': me.colorIndex,
        'level': me.level.name,
        'birthYear': birthYear,
        'group': group.name,
        'joinCode': code,
        'at': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> cancelRequest(String familyId) => _request(familyId, _uid).delete();

  @override
  Stream<RequestStatus> watchRequest(String familyId) async* {
    final uid = _uid;
    await for (final snap in _request(familyId, uid).snapshots(includeMetadataChanges: true)) {
      // Without internet the phone only knows what it kept, which may not be
      // the request: that is no answer.
      if (snap.exists || snap.metadata.isFromCache) {
        yield RequestStatus.waiting;
        continue;
      }
      // The request is gone: either a grown-up said yes (and we can now
      // read our member page) or they said not now.
      for (var tries = 1;; tries++) {
        try {
          final member = await _member(familyId, uid).get(const GetOptions(source: Source.server));
          yield member.exists ? RequestStatus.accepted : RequestStatus.declined;
          break;
        } on FirebaseException catch (e) {
          // Only a member may read the page, so being refused means "not now".
          // Anything else is the internet: ask again.
          if (e.code == 'permission-denied') {
            yield RequestStatus.declined;
            break;
          }
          await Future<void>.delayed(Duration(seconds: min(30, 2 * tries)));
        }
      }
    }
  }

  OnlineMember _toMember(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    return OnlineMember(
      uid: d.id,
      name: data['name'] as String? ?? 'Player',
      colorIndex: (data['colorIndex'] as num?)?.toInt() ?? 0,
      level: wordLevelFromName(data['level'] as String?) ?? WordLevel.wordsmith,
      adult: data['adult'] as bool? ?? false,
      playedDay: data['playedDay'] as String?,
      buildings: {
        for (final e in (data['buildings'] as Map? ?? const {}).entries)
          e.key as String: (e.value as num?)?.toInt() ?? 0,
      },
      newBuildings: [for (final w in (data['newBuildings'] as List? ?? const [])) w as String],
      newOn: data['newOn'] as String?,
      wants: data['wants'] as String?,
      wantsOn: data['wantsOn'] as String?,
      seenOn: data['seenOn'] as String?,
      bottle: BottleResult.fromData(data['bottle']),
      look: data['look'] is String ? data['look'] as String : null,
    );
  }

  JoinRequest _toRequest(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data() ?? const {};
    return JoinRequest(
      uid: d.id,
      name: data['name'] as String? ?? 'Player',
      colorIndex: (data['colorIndex'] as num?)?.toInt() ?? 0,
      level: wordLevelFromName(data['level'] as String?) ?? WordLevel.wordsmith,
      birthYear: (data['birthYear'] as num?)?.toInt() ?? 0,
      group: ageGroupFromName(data['group'] as String?) ?? AgeGroup.child,
    );
  }

  @override
  Stream<OnlineFamily?> watchFamily(String familyId) {
    final uid = _uid;
    late final StreamController<OnlineFamily?> out;
    final subs = <StreamSubscription<Object?>>[];
    DocumentSnapshot<Map<String, dynamic>>? family;
    QuerySnapshot<Map<String, dynamic>>? members;
    QuerySnapshot<Map<String, dynamic>>? requests;
    var watchingRequests = false;

    void emit() {
      if (out.isClosed) return;
      final f = family;
      final m = members;
      if (f == null || m == null) return;
      final data = f.data();
      final list = [for (final d in _asJoined(m.docs)) _toMember(d)];
      final me = list.where((x) => x.uid == uid).firstOrNull;
      if (data == null || me == null) {
        out.add(null);
        return;
      }
      if (me.adult && !watchingRequests) {
        watchingRequests = true;
        subs.add(_family(familyId).collection('requests').snapshots().listen((s) {
          requests = s;
          emit();
        }, onError: (Object _) {}));
      }
      out.add(OnlineFamily(
        id: familyId,
        name: data['name'] as String? ?? 'Your family',
        code: data['code'] as String? ?? '',
        members: list,
        requests: [
          for (final d in requests?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) _toRequest(d)
        ],
      ));
    }

    // Permission errors mean this account is no longer in the family.
    void gone(Object _) {
      if (!out.isClosed) out.add(null);
    }

    out = StreamController<OnlineFamily?>(
      onListen: () {
        subs.add(_family(familyId).snapshots().listen((s) {
          family = s;
          emit();
        }, onError: gone));
        subs.add(_family(familyId).collection('members').snapshots().listen((s) {
          members = s;
          emit();
        }, onError: gone));
      },
      onCancel: () async {
        for (final s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  @override
  Future<void> approve(String familyId, JoinRequest request) async {
    final adult = request.group == AgeGroup.adult;
    final me = MemberInfo(name: request.name, colorIndex: request.colorIndex, level: request.level);
    final family = await _family(familyId).get();
    final code = family.data()?['code'] as String?;
    // One person per harbor (spec-19).
    final members = await _family(familyId).collection('members').get();
    if (members.docs.length >= kFamilySize) throw const FamilyFull();
    final batch = _db.batch()
      ..set(_member(familyId, request.uid), _memberData(me, adult: adult))
      ..delete(_request(familyId, request.uid));
    if (adult && code != null) {
      batch.update(_code(code), {
        'adultNames': FieldValue.arrayUnion([request.name]),
      });
    }
    await batch.commit();
  }

  @override
  Future<void> decline(String familyId, JoinRequest request) => _request(familyId, request.uid).delete();

  @override
  Future<void> updateMe(String familyId, MemberInfo me) => _member(familyId, _uid).update({
        'name': me.name,
        'colorIndex': me.colorIndex,
        'level': me.level.name,
      });

  @override
  Future<void> setPlayedDay(String familyId, String dayKey) => _member(familyId, _uid).update({'playedDay': dayKey});

  // On its own, not with updateMe: a server whose rules don't know `look` yet
  // refuses the whole write.
  @override
  Future<void> setLook(String familyId, String look) => _member(familyId, _uid).update({'look': look});

  // ---- The family word and map (spec-09) ----

  DocumentReference<Map<String, dynamic>> _day(String fid, String dayKey) =>
      _family(fid).collection('days').doc(dayKey);

  @override
  Stream<FamilyDay> watchDay(String familyId, String dayKey) =>
      _day(familyId, dayKey).snapshots().map((s) => FamilyDay.fromData(s.data()));

  @override
  Future<FamilyDay> getDay(String familyId, String dayKey) async =>
      FamilyDay.fromData((await _day(familyId, dayKey).get()).data());

  @override
  Future<FamilyDay> changeDay(
    String familyId,
    String dayKey, {
    required String yesterdayKey,
    required FamilyDay Function(FamilyDay today, FamilyDay yesterday) change,
  }) =>
      _inOneStep((tx) async {
        final today = await tx.get(_day(familyId, dayKey));
        final yesterday = await tx.get(_day(familyId, yesterdayKey));
        final after = change(FamilyDay.fromData(today.data()), FamilyDay.fromData(yesterday.data()));
        tx.set(_day(familyId, dayKey), after.toData());
        return after;
      });

  @override
  Future<void> setBottleResult(String familyId, BottleResult result) =>
      _member(familyId, _uid).update({'bottle': result.toData()});

  @override
  Future<void> updateBuildings(
    String familyId, {
    required Map<String, int> buildings,
    required List<String> newBuildings,
    required String newOn,
  }) =>
      _member(familyId, _uid).update({
        'buildings': buildings,
        'newBuildings': newBuildings,
        'newOn': newOn,
      });

  // ---- Helping (spec-10) ----

  CollectionReference<Map<String, dynamic>> _notes(String fid) => _family(fid).collection('notes');

  @override
  Stream<List<FamilyNote>> watchNotes(String familyId, List<String> days) =>
      _notes(familyId).where('day', whereIn: days).snapshots().map((s) => [
            for (final d in s.docs)
              if (FamilyNote.fromData(d.id, d.data()) case final note? when note.kind != NoteKind.bottle) note,
          ]);

  @override
  Stream<List<FamilyNote>> watchBottles(String familyId) =>
      _notes(familyId).where('kind', isEqualTo: 'bottle').snapshots().map((s) => [
            for (final d in s.docs)
              if (FamilyNote.fromData(d.id, d.data()) case final note?) note,
          ]);

  @override
  Future<void> deleteNote(String familyId, String id) => _notes(familyId).doc(id).delete();

  @override
  Future<FamilyNote> sendNote(String familyId, FamilyNote note) async {
    final ref = _notes(familyId).doc();
    await ref.set(note.toData());
    return note.withId(ref.id);
  }

  @override
  Future<void> cleanUpNotes(String familyId, List<String> keepDays) async {
    final old = await _notes(familyId).where('to', isEqualTo: _uid).get();
    final batch = _db.batch();
    var n = 0;
    for (final d in old.docs) {
      // Unopened bottles wait for as long as it takes.
      if (keepDays.contains(d.data()['day']) || d.data()['kind'] == 'bottle' || n >= 400) continue;
      batch.delete(d.reference);
      n++;
    }
    if (n > 0) await batch.commit();
  }

  // ---- Duck Pond (spec-27) ----

  DocumentReference<Map<String, dynamic>> _pond(String fid, int day) => _family(fid).collection('ponds').doc('$day');

  @override
  Stream<Map<String, OnlinePondPick>> watchPond(String familyId, int day) => _pond(familyId, day).snapshots().map((s) {
        final picks = s.data()?['picks'];
        if (picks is! Map) return <String, OnlinePondPick>{};
        final out = <String, OnlinePondPick>{};
        for (final e in picks.entries) {
          final v = e.value;
          if (v is! Map || v['words'] is! List) continue;
          final at = v['at'];
          out[e.key as String] = OnlinePondPick(
            words: [for (final w in v['words'] as List) w as String],
            // (2 was Builder and 3 Wordsmith before there were three levels.)
            level: switch (v['level']) {
              0 => WordLevel.sprout,
              1 => WordLevel.explorer,
              _ => WordLevel.wordsmith,
            },
            at: at is Timestamp ? at.millisecondsSinceEpoch : 0,
          );
        }
        return out;
      });

  @override
  Future<void> submitPond(String familyId, int day, List<String> words, WordLevel level) async {
    await _inOneStep((tx) async {
        final ref = _pond(familyId, day);
        final snap = await tx.get(ref);
        final picks = snap.data()?['picks'];
        if (picks is Map && picks.containsKey(_uid)) return false;
        tx.set(
          ref,
          {
            'picks': {
              _uid: {'words': words, 'level': level.index, 'at': FieldValue.serverTimestamp()},
            },
          },
          SetOptions(merge: true),
        );
        return true;
      });
  }

  @override
  Future<void> cleanUpPonds(String familyId, int today) async {
    final all = await _family(familyId).collection('ponds').get();
    final batch = _db.batch();
    var n = 0;
    for (final d in all.docs) {
      final day = int.tryParse(d.id);
      if (day == null || day >= today - 7 || n >= 400) continue;
      batch.delete(d.reference);
      n++;
    }
    if (n > 0) await batch.commit();
  }

  // ---- Helter Skelter (spec-28) ----

  CollectionReference<Map<String, dynamic>> _slides(String fid) => _family(fid).collection('slides');

  static int _slideNumber(String id) => int.tryParse(id.startsWith('s') ? id.substring(1) : id) ?? 0;

  static Map<String, dynamic> _slideData(Slide s) => {
        'top': s.top,
        'bottom': s.bottom,
        'letters': s.letters,
        'par': s.par,
        'steps': [for (final st in s.steps) st.toJson()],
        'done': s.done,
      };

  @override
  Stream<List<Slide>> watchSlides(String familyId) => _slides(familyId).snapshots().map(_toSlides);

  static List<Slide> _toSlides(QuerySnapshot<Map<String, dynamic>> snap) {
        final out = <Slide>[];
        for (final d in snap.docs) {
          try {
            out.add(Slide.fromJson({...d.data(), 'id': d.id}));
          } catch (_) {
            // A slide that can't be read is skipped.
          }
        }
        out.sort((a, b) => _slideNumber(a.id).compareTo(_slideNumber(b.id)));
        return out;
      }

  @override
  Future<void> startSlide(String familyId, Slide fresh) async {
    await _inOneStep((tx) async {
      final ref = _slides(familyId).doc(fresh.id);
      final snap = await tx.get(ref);
      if (snap.exists) return false;
      tx.set(ref, _slideData(fresh));
      return true;
    });
  }

  @override
  Future<bool> addSlideStep(String familyId, String slideId, SlideStep step, int before) =>
      _inOneStep((tx) async {
        final ref = _slides(familyId).doc(slideId);
        final snap = await tx.get(ref);
        final data = snap.data();
        if (data == null) return false;
        final slide = Slide.fromJson({...data, 'id': slideId});
        if (slide.done || slide.steps.length != before) return false;
        tx.update(ref, _slideData(slide.withStep(step)));
        return true;
      });

  // ---- Big Balloon (spec-29): families/{fid}/balloon/current ----

  DocumentReference<Map<String, dynamic>> _balloon(String fid) => _family(fid).collection('balloon').doc('current');

  /// The balloon as stored: its own fields plus `bags` (the sum) and `days`
  /// (each person's latest link day), which the rules use because they can't
  /// add up or loop over a list.
  static Map<String, dynamic> _balloonData(Balloon b) {
    final days = <String, String>{};
    for (final l in b.links) {
      if (l.by == kBalloonGame || l.by == kBalloonMrW) continue;
      if (days[l.by] == null || days[l.by]!.compareTo(l.day) < 0) days[l.by] = l.day;
    }
    return {...b.toJson(), 'bags': b.bags, 'days': days};
  }

  @override
  Stream<Balloon?> watchBalloon(String familyId) => _balloon(familyId).snapshots().map((snap) {
        final data = snap.data();
        if (data == null) return null;
        try {
          return Balloon.fromJson(data);
        } catch (_) {
          return null;
        }
      });

  @override
  Future<bool> changeBalloon(String familyId, Balloon? Function(Balloon? current) change) =>
      _inOneStep((tx) async {
        final ref = _balloon(familyId);
        final snap = await tx.get(ref);
        Balloon? current;
        final data = snap.data();
        if (data != null) {
          try {
            current = Balloon.fromJson(data);
          } catch (_) {
            current = null;
          }
        }
        final next = change(current);
        if (next == null) return false;
        tx.set(ref, _balloonData(next));
        return true;
      });

  // ---- Planet News (spec-46): families/{fid}/news/{saturday} ----

  CollectionReference<Map<String, dynamic>> _news(String fid) => _family(fid).collection('news');

  @override
  Stream<NewsWeek?> watchNews(String familyId, String saturday) =>
      _news(familyId).doc(saturday).snapshots().map((snap) => NewsWeek.fromJson(saturday, snap.data()));

  @override
  Future<NewsWeek?> changeNews(String familyId, String saturday, NewsWeek? Function(NewsWeek? current) change) =>
      _inOneStep((tx) async {
        final ref = _news(familyId).doc(saturday);
        final snap = await tx.get(ref);
        final current = NewsWeek.fromJson(saturday, snap.data());
        // (A story from a newer version of the game: leave it alone.)
        if (snap.exists && current == null) return null;
        final next = change(current);
        if (next == null) return current;
        tx.set(ref, next.toJson());
        return next;
      });

  @override
  Future<void> cleanUpNews(String familyId, String saturday) async {
    final all = await _news(familyId).get();
    for (final d in all.docs) {
      if (d.id.compareTo(saturday) < 0) await d.reference.delete();
    }
  }

  @override
  Future<void> cleanUpSlides(String familyId, int nowMs) async {
    final all = await _slides(familyId).get();
    final week = const Duration(days: 7).inMilliseconds;
    final batch = _db.batch();
    var n = 0;
    for (final d in all.docs) {
      try {
        final s = Slide.fromJson({...d.data(), 'id': d.id});
        if (!s.done || s.steps.last.at >= nowMs - week || n >= 400) continue;
      } catch (_) {
        continue;
      }
      batch.delete(d.reference);
      n++;
    }
    if (n > 0) await batch.commit();
  }

  @override
  Future<void> setWants(String familyId, String? letter, String dayKey) => _member(familyId, _uid).update({
        'wants': letter ?? FieldValue.delete(),
        'wantsOn': letter == null ? FieldValue.delete() : dayKey,
      });

  // ---- The Town Square (spec-13) ----

  DocumentReference<Map<String, dynamic>> _square(String fid) => _family(fid).collection('square').doc('state');

  @override
  Stream<TownSquare> watchSquare(String familyId) =>
      _square(familyId).snapshots().map((s) => TownSquare.fromData(s.data()));

  @override
  Future<TownSquare> changeSquare(String familyId, TownSquare Function(TownSquare square) change) =>
      _inOneStep((tx) async {
        final before = await tx.get(_square(familyId));
        final after = change(TownSquare.fromData(before.data()));
        tx.set(_square(familyId), after.toData());
        return after;
      });

  // ---- One planet (spec-19) ----

  DocumentReference<Map<String, dynamic>> _slots(String fid) => _family(fid).collection('planet').doc('slots');

  @override
  Stream<Map<String, int>> watchSlots(String familyId) =>
      _slots(familyId).snapshots().map((s) => slotsFromData(s.data()));

  @override
  Future<int?> claimSlot(String familyId) async {
    final uid = _uid;
    final members = await _family(familyId).collection('members').get();
    final order = _asJoined(members.docs);
    return _inOneStep((tx) async {
      final slots = slotsFromData((await tx.get(_slots(familyId))).data());
      final slot = slotToClaim(slots, uid: uid, joinOrder: [for (final d in order) d.id]);
      if (slot != null && slots[uid] != slot) tx.set(_slots(familyId), {...slots, uid: slot});
      return slot;
    });
  }

  @override
  Future<void> setSeen(String familyId, String dayKey) => _member(familyId, _uid).update({'seenOn': dayKey});

  @override
  Future<Map<String, int>> getSlots(String familyId) async => slotsFromData((await _slots(familyId).get()).data());

  CollectionReference<Map<String, dynamic>> _lands(String fid) => _family(fid).collection('land');

  Map<String, FamilyLand> _toLands(QuerySnapshot<Map<String, dynamic>> s) => {
        for (final d in s.docs)
          if (FamilyLand.fromData(d.id, d.data()) case final land?) d.id: land,
      };

  @override
  Stream<Map<String, FamilyLand>> watchLands(String familyId) => _lands(familyId).snapshots().map(_toLands);

  @override
  Future<Map<String, FamilyLand>> getLands(String familyId) async => _toLands(await _lands(familyId).get());

  @override
  Future<void> putLand(String familyId, FamilyLand land) => _lands(familyId).doc(_uid).set(land.toData());

  DocumentReference<Map<String, dynamic>> _planet(String fid) => _family(fid).collection('planet').doc('state');

  @override
  Stream<PlanetState> watchPlanet(String familyId) =>
      _planet(familyId).snapshots().map((s) => PlanetState.fromData(s.data()));

  @override
  Future<PlanetState> changePlanet(String familyId, PlanetState Function(PlanetState now) change) =>
      _inOneStep((tx) async {
        final before = PlanetState.fromData((await tx.get(_planet(familyId))).data());
        final after = change(before);
        if (!identical(after, before)) tx.set(_planet(familyId), after.toData());
        return after;
      });

  CollectionReference<Map<String, dynamic>> _roads(String fid) => _family(fid).collection('roads');

  @override
  Stream<List<Road>> watchRoads(String familyId) => _roads(familyId).snapshots().map((s) => [
        for (final d in s.docs)
          if (Road.fromData(d.data()) case final road?) road,
      ]);

  @override
  Future<void> createRoad(String familyId, Road road) => _inOneStep((tx) async {
        final ref = _roads(familyId).doc(road.id);
        if ((await tx.get(ref)).exists) return;
        tx.set(ref, road.toData());
      });

  // ---- This week's goal (spec-19) ----

  DocumentReference<Map<String, dynamic>> _week(String fid, String weekKey) =>
      _family(fid).collection('week').doc(weekKey);

  @override
  Stream<FamilyWeek> watchWeek(String familyId, String weekKey) =>
      _week(familyId, weekKey).snapshots().map((s) => FamilyWeek.fromData(weekKey, s.data()));

  @override
  Future<FamilyWeek> getWeek(String familyId, String weekKey) async =>
      FamilyWeek.fromData(weekKey, (await _week(familyId, weekKey).get()).data());

  @override
  Future<FamilyWeek> changeWeek(String familyId, String weekKey, FamilyWeek Function(FamilyWeek now) change) =>
      _inOneStep((tx) async {
        final before = FamilyWeek.fromData(weekKey, (await tx.get(_week(familyId, weekKey))).data());
        final after = change(before);
        if (!identical(after, before)) tx.set(_week(familyId, weekKey), after.toData());
        return after;
      });

  // ---- Word Bridge (spec-21) ----

  CollectionReference<Map<String, dynamic>> _bridges(String fid) => _family(fid).collection('bridges');

  OnlineBridge? _toBridge(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    if (data == null) return null;
    final at = data['movedAt'];
    return OnlineBridge.fromData(d.id, data, movedAt: at is Timestamp ? at.millisecondsSinceEpoch : 0);
  }

  @override
  Stream<List<OnlineBridge>> watchBridges(String familyId) =>
      _bridges(familyId).where('owners', arrayContains: _uid).snapshots().map((s) => [
            for (final d in s.docs)
              if (_toBridge(d) case final b?) b,
          ]);

  @override
  Future<OnlineBridge> startBridge(
    String familyId, {
    required String partner,
    required int from,
    required OnlineBridge Function(String id) make,
  }) =>
      _inOneStep((tx) async {
        final me = _uid;
        for (var n = from; n < from + 20; n++) {
          final ref = _bridges(familyId).doc(onlineBridgeId(me, partner, n));
          final snap = await tx.get(ref);
          if (snap.exists) {
            final there = _toBridge(snap);
            if (there != null && !there.game.done) return there;
            continue;
          }
          final made = make(ref.id);
          tx.set(ref, {...made.toData(), 'movedAt': FieldValue.serverTimestamp()});
          return made.withGame(made.game, movedAt: DateTime.now().millisecondsSinceEpoch);
        }
        throw StateError('too many bridges');
      });

  @override
  Future<OnlineBridge?> changeBridge(String familyId, String id, OnlineBridge? Function(OnlineBridge now) change) =>
      _inOneStep((tx) async {
        final ref = _bridges(familyId).doc(id);
        final before = _toBridge(await tx.get(ref));
        if (before == null) return null;
        final after = change(before);
        if (after == null) return null;
        tx.set(ref, {...after.toData(), 'movedAt': FieldValue.serverTimestamp()});
        return after.withGame(after.game, movedAt: DateTime.now().millisecondsSinceEpoch);
      });

  @override
  Future<void> deleteBridge(String familyId, String id) => _bridges(familyId).doc(id).delete();

  // ---- Picture Post (spec-30) ----

  CollectionReference<Map<String, dynamic>> _posts(String fid) => _family(fid).collection('posts');

  OnlinePost? _toPost(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    if (data == null) return null;
    final at = data['movedAt'];
    return OnlinePost.fromData(d.id, data, movedAt: at is Timestamp ? at.millisecondsSinceEpoch : 0);
  }

  @override
  Stream<List<OnlinePost>> watchPosts(String familyId) =>
      _posts(familyId).where('owners', arrayContains: _uid).snapshots().map((s) => [
            for (final d in s.docs)
              if (_toPost(d) case final p?) p,
          ]);

  @override
  Future<OnlinePost> createPost(String familyId, OnlinePost post) => _inOneStep((tx) async {
        final ref = _posts(familyId).doc(post.id);
        if ((await tx.get(ref)).exists) throw StateError('already there');
        tx.set(ref, {...post.toData(), 'movedAt': FieldValue.serverTimestamp()});
        return post.withMoved(DateTime.now().millisecondsSinceEpoch);
      });

  @override
  Future<OnlinePost?> changePost(String familyId, String id, OnlinePost? Function(OnlinePost now) change) =>
      _inOneStep((tx) async {
        final ref = _posts(familyId).doc(id);
        final before = _toPost(await tx.get(ref));
        if (before == null) return null;
        final after = change(before);
        if (after == null) return null;
        tx.set(ref, {...after.toData(), 'movedAt': FieldValue.serverTimestamp()});
        return after.withMoved(DateTime.now().millisecondsSinceEpoch);
      });

  @override
  Future<void> deletePost(String familyId, String id) => _posts(familyId).doc(id).delete();

  // ---- Hide the hen and Draw it ----

  CollectionReference<Map<String, dynamic>> _plays(String fid) => _family(fid).collection('plays');

  List<PlayTurn> _toPlays(QuerySnapshot<Map<String, dynamic>> s) => [
        for (final d in s.docs)
          if (d.data() case final data)
            // (The server's time isn't there yet on the phone that just sent it.)
            if (PlayTurn.fromData(d.id, data,
                at: switch (data['movedAt']) {
                  final Timestamp t => t.millisecondsSinceEpoch,
                  _ => DateTime.now().millisecondsSinceEpoch,
                })
                case final t?)
              t,
      ];

  @override
  Stream<List<PlayTurn>> watchPlays(String familyId) =>
      _plays(familyId).where('owners', arrayContains: _uid).snapshots().map(_toPlays);

  // (No transaction: one can't wait on the phone for the internet to be back.
  // The rules let nobody write over a turn that is there.)
  @override
  Future<void> createPlay(String familyId, PlayTurn turn) =>
      _plays(familyId).doc(turn.id).set({...turn.toData(), 'movedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> finishPlay(String familyId, String id, int tries) =>
      _plays(familyId).doc(id).update({'done': true, 'tries': tries, 'movedAt': FieldValue.serverTimestamp()});

  @override
  Future<void> deletePlay(String familyId, String id) => _plays(familyId).doc(id).delete();

  // ---- Pass it on and Who said it? (spec-48): families/{fid}/rounds/{id} ----

  CollectionReference<Map<String, dynamic>> _rounds(String fid) => _family(fid).collection('rounds');

  FamilyRound? _toRound(DocumentSnapshot<Map<String, dynamic>> d) => switch (d.data()) {
        null => null,
        final data => FamilyRound.fromData(d.id, data,
            at: switch (data['movedAt']) {
              final Timestamp t => t.millisecondsSinceEpoch,
              _ => DateTime.now().millisecondsSinceEpoch,
            }),
      };

  @override
  Stream<List<FamilyRound>> watchRounds(String familyId) => _rounds(familyId)
      .snapshots()
      .map((s) => [for (final d in s.docs) if (_toRound(d) case final r?) r]);

  @override
  Future<FamilyRound?> changeRound(String familyId, String id, FamilyRound? Function(FamilyRound? now) change) =>
      _inOneStep((tx) async {
        final ref = _rounds(familyId).doc(id), snap = await tx.get(ref), before = _toRound(snap);
        // (One from a newer version of the game: leave it alone.)
        if (snap.exists && before == null) return null;
        final after = change(before);
        if (after == null) return before;
        tx.set(ref, {...after.toData(), 'movedAt': FieldValue.serverTimestamp()});
        return after.movedAt(DateTime.now().millisecondsSinceEpoch);
      });

  @override
  Future<void> deleteRound(String familyId, String id) => _rounds(familyId).doc(id).delete();

  // ---- Family talk (spec-48): families/{fid}/talk/current and /typers ----

  DocumentReference<Map<String, dynamic>> _talk(String fid) => _family(fid).collection('talk').doc('current');
  DocumentReference<Map<String, dynamic>> _typers(String fid) => _family(fid).collection('talk').doc('typers');

  @override
  Stream<Talk> watchTalk(String familyId) => _talk(familyId).snapshots().map((d) => Talk.fromData(d.data()));

  @override
  Future<void> changeTalk(String familyId, Talk? Function(Talk now) change) => _inOneStep((tx) async {
        final after = change(Talk.fromData((await tx.get(_talk(familyId))).data()));
        if (after != null) tx.set(_talk(familyId), after.toData());
      });

  @override
  Stream<Set<String>> watchTypers(String familyId) => _typers(familyId).snapshots().map((d) => switch (d.data()?['uids']) {
        final List all => {for (final u in all) if (u is String) u},
        _ => const {},
      });

  @override
  Future<void> setTypers(String familyId, Set<String> uids) => _typers(familyId).set({'uids': uids.toList()});

  // ---- Notes about games, while the app is closed ----

  /// The games as the server has them this moment (never the phone's own copy).
  Future<GamesNow> gamesNow(String fid) async {
    final me = _uid;
    Future<QuerySnapshot<Map<String, dynamic>>> get(Query<Map<String, dynamic>> q) =>
        q.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 30));
    final (tugs, bridges, posts, plays, bottles, slides, rounds, talk) = await (
      get(_tugs(fid).where('owners', arrayContains: me)),
      get(_bridges(fid).where('owners', arrayContains: me)),
      get(_posts(fid).where('owners', arrayContains: me)),
      get(_plays(fid).where('owners', arrayContains: me)),
      get(_notes(fid).where('kind', isEqualTo: 'bottle')),
      get(_slides(fid)),
      get(_rounds(fid)),
      _talk(fid).get(),
    ).wait;
    // Only grown-ups may read who asks to join; anyone else has none.
    var asks = const <JoinRequest>[];
    try {
      asks = [for (final d in (await get(_family(fid).collection('requests'))).docs) _toRequest(d)];
    } on FirebaseException catch (_) {}
    return GamesNow(
      asks: asks,
      tugs: [for (final d in tugs.docs) if (_toTug(d) case final t?) t],
      bridges: [for (final d in bridges.docs) if (_toBridge(d) case final b?) b],
      posts: [for (final d in posts.docs) if (_toPost(d) case final p?) p],
      plays: _toPlays(plays),
      bottles: [for (final d in bottles.docs) if (FamilyNote.fromData(d.id, d.data()) case final n?) n],
      slides: _toSlides(slides),
      rounds: [for (final d in rounds.docs) if (_toRound(d) case final r?) r],
      talk: Talk.fromData(talk.data()),
    );
  }

  // ---- Tug of Words (spec-25) ----

  CollectionReference<Map<String, dynamic>> _tugs(String fid) => _family(fid).collection('tugs');

  OnlineTug? _toTug(DocumentSnapshot<Map<String, dynamic>> d) {
    final data = d.data();
    if (data == null) return null;
    final at = data['movedAt'];
    return OnlineTug.fromData(d.id, data, movedAt: at is Timestamp ? at.millisecondsSinceEpoch : 0);
  }

  @override
  Stream<List<OnlineTug>> watchTugs(String familyId) =>
      _tugs(familyId).where('owners', arrayContains: _uid).snapshots().map((s) => [
            for (final d in s.docs)
              if (_toTug(d) case final t?) t,
          ]);

  @override
  Future<OnlineTug> startTug(
    String familyId, {
    required String partner,
    required int from,
    required OnlineTug Function(String id) make,
  }) =>
      _inOneStep((tx) async {
        final me = _uid;
        for (var n = from; n < from + 20; n++) {
          final ref = _tugs(familyId).doc(onlineBridgeId(me, partner, n));
          final snap = await tx.get(ref);
          if (snap.exists) {
            final there = _toTug(snap);
            if (there != null && !there.game.done) return there;
            continue;
          }
          final made = make(ref.id);
          tx.set(ref, {...made.toData(), 'movedAt': FieldValue.serverTimestamp()});
          return made.withGame(made.game, movedAt: DateTime.now().millisecondsSinceEpoch);
        }
        throw StateError('too many matches');
      });

  @override
  Future<OnlineTug?> changeTug(String familyId, String id, OnlineTug? Function(OnlineTug now) change) =>
      _inOneStep((tx) async {
        final ref = _tugs(familyId).doc(id);
        final before = _toTug(await tx.get(ref));
        if (before == null) return null;
        final after = change(before);
        if (after == null) return null;
        tx.set(ref, {...after.toData(), 'movedAt': FieldValue.serverTimestamp()});
        return after.withGame(after.game, movedAt: DateTime.now().millisecondsSinceEpoch);
      });

  @override
  Future<void> deleteTug(String familyId, String id) => _tugs(familyId).doc(id).delete();

  Future<List<String>> _adultNames(String familyId) async {
    final members = await _family(familyId).collection('members').get();
    return [
      for (final d in members.docs)
        if (_toMember(d).adult) _toMember(d).name
    ];
  }

  @override
  Future<String> newCode(String familyId) async {
    final family = await _family(familyId).get();
    final data = family.data() ?? const {};
    final oldCode = data['code'] as String?;
    final code = await _freeCode();
    final batch = _db.batch()
      ..update(_family(familyId), {'code': code})
      ..set(_code(code), {
        'familyId': familyId,
        'familyName': data['name'] ?? 'Your family',
        'adultNames': await _adultNames(familyId),
      });
    if (oldCode != null) batch.delete(_code(oldCode));
    await batch.commit();
    return code;
  }

  @override
  Future<void> renameFamily(String familyId, String name) async {
    final family = await _family(familyId).get();
    final code = family.data()?['code'] as String?;
    final batch = _db.batch()..update(_family(familyId), {'name': name});
    if (code != null) batch.update(_code(code), {'familyName': name});
    await batch.commit();
  }

  @override
  Future<void> removeMember(String familyId, String uid) async {
    final family = await _family(familyId).get();
    final code = family.data()?['code'] as String?;
    final members = await _family(familyId).collection('members').get();
    final leaving = members.docs.where((d) => d.id == uid).map(_toMember).firstOrNull;
    if (leaving == null) return;
    final batch = _db.batch()..delete(_member(familyId, uid));
    // Their harbor is free again (spec-19).
    final slots = await _slots(familyId).get();
    if (members.docs.length > 1 && (slots.data()?.containsKey(uid) ?? false)) {
      batch.update(_slots(familyId), {uid: FieldValue.delete()});
    }
    // And their village leaves the family's planet.
    final land = await _lands(familyId).doc(uid).get();
    if (land.exists) batch.delete(land.reference);
    if (members.docs.length == 1) {
      if (slots.exists) batch.delete(_slots(familyId));
      if ((await _planet(familyId).get()).exists) batch.delete(_planet(familyId));
      // The last one out closes the family, and its family-word days and
      // gifts and cheers go too.
      final days = await _family(familyId).collection('days').get();
      final notes = await _notes(familyId).get();
      final square = await _family(familyId).collection('square').get();
      final bridges = await _bridges(familyId).get();
      final tugs = await _tugs(familyId).get();
      final posts = await _posts(familyId).get();
      final plays = await _plays(familyId).get();
      final rounds = await _rounds(familyId).get();
      final talk = await _family(familyId).collection('talk').get();
      final ponds = await _family(familyId).collection('ponds').get();
      final slides = await _slides(familyId).get();
      final balloon = await _balloon(familyId).get();
      final news = await _news(familyId).get();
      final roads = await _roads(familyId).get();
      final weeks = await _family(familyId).collection('week').get();
      for (final d in [
        ...square.docs,
        ...bridges.docs,
        ...tugs.docs,
        ...posts.docs,
        ...plays.docs,
        ...rounds.docs,
        ...talk.docs,
        ...ponds.docs,
        ...slides.docs,
        if (balloon.exists) balloon,
        ...news.docs,
        ...roads.docs,
        ...weeks.docs,
        ...days.docs,
        ...notes.docs
      ].take(450)) {
        batch.delete(d.reference);
      }
      batch.delete(_family(familyId));
      if (code != null) batch.delete(_code(code));
    } else if (leaving.adult && code != null) {
      batch.update(_code(code), {
        'adultNames': FieldValue.arrayRemove([leaving.name]),
      });
    }
    await batch.commit();
  }

  @override
  Future<void> leave(String familyId) async {
    await removeMember(familyId, _uid);
    await _profile(_uid).set({'familyId': null}, SetOptions(merge: true));
  }

  @override
  Future<void> deleteAccount(String? familyId) async {
    var user = _auth.currentUser;
    if (user == null) return;
    String? appleCode;
    if (_byApple(user)) {
      appleCode = await _appleAgain(user);
      user = _auth.currentUser!;
    }
    // Firebase only deletes an account that signed in a few minutes ago.
    // Check that first, so a cancelled Google sheet can't leave the family
    // closed and the profile gone with the account still there.
    final lastSignIn = user.metadata.lastSignInTime;
    final recent = lastSignIn != null && DateTime.now().difference(lastSignIn) < const Duration(minutes: 4);
    if (!recent && !user.isAnonymous) {
      if (!user.providerData.any((p) => p.providerId == 'google.com')) throw const RecentSignInNeeded();
      final credential = await _googleCredential();
      if (credential == null) throw const RecentSignInNeeded();
      await user.reauthenticateWithCredential(credential);
    }
    if (familyId != null) {
      try {
        await _request(familyId, user.uid).delete();
      } on FirebaseException {
        // Not waiting to join; nothing to delete.
      }
      try {
        await removeMember(familyId, user.uid);
      } on FirebaseException {
        // Already out of the family.
      }
    }
    await _profile(user.uid).delete();
    if (appleCode != null) {
      try {
        await _auth.revokeTokenWithAuthorizationCode(appleCode);
      } catch (e) {
        // Needs Apple's key in the Firebase console (docs/IPHONE.md). The
        // account here is deleted either way.
        debugPrint('Apple sign-in not ended: $e');
      }
    }
    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      if (user.providerData.any((p) => p.providerId == 'google.com')) {
        final credential = await _googleCredential();
        if (credential == null) throw const RecentSignInNeeded();
        await user.reauthenticateWithCredential(credential);
        await user.delete();
      } else {
        throw const RecentSignInNeeded();
      }
    }
  }
}
