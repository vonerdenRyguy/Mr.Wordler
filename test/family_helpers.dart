// An online family on the fake server, for the spec-19 tests.

import 'dart:convert';

import 'package:namer_app/online/fake_family_backend.dart';
import 'package:namer_app/online/family_online_controller.dart';
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/settings/word_level.dart';

const kFamilyNames = ['Nana', 'Ryan', 'Sam', 'Leo', 'Ada', 'Max', 'Ivy', 'Bo', 'Cal'];

class FakeFamily {
  FakeFamily(this.server, this.id, this.code, this.members);

  final FakeFamilyServer server;
  final String id;
  final String code;

  /// One backend per person, in the order they joined. The first started the
  /// family.
  final List<FakeFamilyBackend> members;

  String uid(int i) => members[i].account!.uid;
}

Future<FakeFamilyBackend> _signedIn(FakeFamilyServer server, String name) async {
  final b = FakeFamilyBackend(server)..googleEmail = '${name.toLowerCase()}@example.com';
  await b.signInWithGoogle();
  return b;
}

/// [name] signs in and asks to join, without an answer yet.
Future<FakeFamilyBackend> asking(FakeFamily f, String name, {bool kid = false}) async {
  final b = await _signedIn(f.server, name);
  await b.requestToJoin(
    family: (await b.findFamily(f.code))!,
    code: f.code,
    me: MemberInfo(name: name, colorIndex: f.members.length % 6, level: WordLevel.wordsmith),
    birthYear: kid ? 2020 : 1990,
    group: kid ? AgeGroup.child : AgeGroup.adult,
  );
  return b;
}

/// [name] joins and gets a yes.
Future<FakeFamilyBackend> joined(FakeFamily f, String name, {bool kid = false}) async {
  final b = await asking(f, name, kid: kid);
  final family = (await f.members.first.watchFamily(f.id).first)!;
  await f.members.first.approve(f.id, family.requests.firstWhere((r) => r.uid == b.account!.uid));
  f.members.add(b);
  return b;
}

/// A family of [size] on a new fake server.
Future<FakeFamily> fakeFamily(int size) async {
  final server = FakeFamilyServer();
  final first = await _signedIn(server, kFamilyNames.first);
  final made = await first.createFamily(
    name: 'The Rivera family',
    me: MemberInfo(name: kFamilyNames.first, colorIndex: 0, level: WordLevel.wordsmith),
  );
  final f = FakeFamily(server, made.id, made.code, [first]);
  for (var i = 1; i < size; i++) {
    await joined(f, kFamilyNames[i]);
  }
  return f;
}

/// The saved preferences of a phone whose first player is [me] in [f].
Map<String, Object> savedMember(FakeFamily f, FakeFamilyBackend me, {bool neighboursSeen = false}) => {
      FamilyOnlineController.prefsKey: jsonEncode({
        'familyId': f.id,
        'uid': me.account!.uid,
        'group': 'adult',
        'birthYear': 1990,
        // With [neighboursSeen] the "Neighbours now!" card won't show.
        if (neighboursSeen) 'neighboursSeen': f.id,
      }),
    };

/// Lets the fake server's streams deliver.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
