// The real game, twice, as two friends in one family on LOCAL Firebase test
// servers (never the family's server): build it once with WHO=Ana and once
// with WHO=Ben and another applicationId, and both run on the simulator at
// the same time. See README.md beside this file. Never put it on a phone.

import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:namer_app/main.dart' as game;
import 'package:namer_app/online/family_online_models.dart';
import 'package:namer_app/online/firebase_family_backend.dart';
import 'package:namer_app/players/players.dart';
import 'package:namer_app/settings/word_level.dart';
import 'package:namer_app/reminders/game_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _who = String.fromEnvironment('WHO', defaultValue: 'Ana');
const _host = '10.0.2.2', _authPort = 9099, _dbPort = 8089, _project = 'demo-mr-wordler';

Future<FirebaseFamilyBackend> _signIn(String playerId, String name) async {
  const options = FirebaseOptions(
      apiKey: 'demo-key', appId: '1:1234567890:android:abcdef', messagingSenderId: '1234567890', projectId: _project);
  final app = playerId == kFirstPlayerId
      ? await Firebase.initializeApp(options: options)
      : await Firebase.initializeApp(name: 'player_$playerId', options: options);
  if (app.options.projectId != _project) throw StateError('not the demo project');
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(_host, _authPort);
  FirebaseFirestore.instanceFor(app: app).useFirestoreEmulator(_host, _dbPort);
  final backend = await FirebaseFamilyBackend.forPlayer(playerId);
  if (auth.currentUser != null) return backend;
  final email = '${name.toLowerCase()}@example.com';
  await backend.sendEmailLink(email);
  final client = HttpClient();
  final reply = await (await client
          .getUrl(Uri.parse('http://$_host:$_authPort/emulator/v1/projects/$_project/oobCodes')))
      .close();
  final codes = (jsonDecode(await reply.transform(utf8.decoder).join()) as Map)['oobCodes'] as List;
  client.close();
  final link = codes.cast<Map<String, dynamic>>().lastWhere((c) => c['email'] == email)['oobLink'] as String;
  await backend.finishEmailLink(email: email, link: link);
  await backend.saveProfile(birthYear: 1980, group: AgeGroup.adult);
  return backend;
}

MemberInfo _info(String name) =>
    MemberInfo(name: name, colorIndex: name == 'Ana' ? 2 : 1, level: WordLevel.wordsmith);

// The check that runs while the app is closed, on the same local servers.
@pragma('vm:entry-point')
void checkOnTestServers() => runGameCheck(() => _signIn(kFirstPlayerId, _who), anyHour: true);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  gameCheckEntry = checkOnTestServers;
  final me = await _signIn(kFirstPlayerId, _who);
  var fid = await me.savedFamilyId();
  if (fid == null && _who == 'Ana') {
    final family = await me.createFamily(name: 'Test', me: _info('Ana'));
    fid = family.id;
    final ben = await _signIn('p9', 'Ben');
    final code = family.code;
    final preview = (await ben.findFamily(code))!;
    await ben.requestToJoin(
        family: preview, code: code, me: _info('Ben'), birthYear: 1980, group: AgeGroup.adult);
    final asked = (await me.watchFamily(fid).firstWhere((f) => f != null && f.requests.isNotEmpty))!;
    await me.approve(fid, asked.requests.first);
    await ben.watchRequest(fid).firstWhere((s) => s == RequestStatus.accepted);
    await ben.saveProfile(familyId: fid);
  }
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getString('playersData') == null) {
    await prefs.setString(
        'playersData',
        jsonEncode({
          'players': [Player(id: kFirstPlayerId, name: _who, colorIndex: _info(_who).colorIndex).toJson()],
          'currentId': kFirstPlayerId,
          'nextNumber': 2,
        }));
    await prefs.setString(
        'familyOnlineData', jsonEncode({'birthYear': 1980, 'group': 'adult', 'familyId': fid, 'uid': me.account!.uid}));
    await prefs.setBool('homeIntroSeen', true);
    await prefs.setBool('showTips', false);
    await prefs.setString('wordLevel', WordLevel.wordsmith.name);
  }
  game.main();
}
