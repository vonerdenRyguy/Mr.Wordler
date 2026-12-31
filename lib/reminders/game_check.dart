import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:ui' show IsolateNameServer;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../online/firebase_family_backend.dart';
import '../players/players.dart';
import 'game_notes.dart';
import 'reminder_backend.dart';

// Looks at the family's games while the app is closed (2026-12-25), so a
// challenge reaches a phone nobody is holding. Android wakes it about every 15
// minutes, later when the phone is asleep. Telling someone the very moment it
// happens would need a server of our own to send it. iPhones have no such
// check yet.

const _workName = 'family-games';

/// Between these hours (the phone's own clock) the check looks at nothing:
/// nobody is woken, and the morning's first check tells it all.
const kGameCheckFrom = 8, kGameCheckTo = 21;

/// The name the open app leaves so the check keeps quiet: the app tells its
/// player itself.
const kAppOpenName = 'wordler-app-open';

/// Where Android starts the check. The two-phones test puts its own here.
Function gameCheckEntry = gameCheckMain;

@pragma('vm:entry-point')
void gameCheckMain() => runGameCheck(Firebase.initializeApp);

void runGameCheck(Future<Object?> Function() startFirebase, {bool anyHour = false}) =>
    Workmanager().executeTask((_, __) async {
      try {
        await _check(startFirebase, anyHour: anyHour);
      } catch (e) {
        debugPrint('Family games: $e');
      }
      // Never asked to try again: the next check comes soon enough.
      return true;
    });

/// Switches the check on or off.
Future<void> setGameCheck(bool on) async {
  if (!Platform.isAndroid) return;
  try {
    await Workmanager().initialize(gameCheckEntry);
    if (!on) return await Workmanager().cancelByUniqueName(_workName);
    await Workmanager().registerPeriodicTask(
      _workName,
      _workName,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingWorkPolicy.keep,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  } catch (e) {
    debugPrint('Family games: $e');
  }
}

Future<void> _check(Future<Object?> Function() startFirebase, {required bool anyHour}) async {
  final hour = DateTime.now().hour;
  if (!anyHour && (hour < kGameCheckFrom || hour >= kGameCheckTo)) return;
  if (IsolateNameServer.lookupPortByName(kAppOpenName) != null) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.reload();
  if (!gameNotesOn(prefs)) return;
  final raw = prefs.getString(PlayersController.prefsKey);
  final players = raw == null
      ? PlayersState.initial.players
      : [
          for (final p in (jsonDecode(raw) as Map)['players'] as List) Player.fromJson(p as Map<String, dynamic>),
        ];
  // Started once, and only when somebody is in a family.
  var started = false;
  for (final p in players) {
    final who = savedFamily(prefs, p.prefix);
    if (who == null) continue;
    try {
      if (!started) await startFirebase();
      started = true;
      final server = await FirebaseFamilyBackend.forPlayer(p.id);
      if (server.account?.uid != who.uid) continue;
      final notes = gameNotes(
        uid: who.uid,
        now: await server.gamesNow(who.familyId),
        claimed: claimedIn(prefs.getString('${p.prefix}fairData')),
        member: (uid) => who.members[uid],
        talkSeen: who.talkSeen,
      );
      final told = ToldNotes(p.prefix);
      final fresh = await told.fresh(notes);
      if (fresh.isEmpty) continue;
      // The app may have been opened while the server answered.
      if (IsolateNameServer.lookupPortByName(kAppOpenName) != null) return;
      final phone = PhoneReminders();
      await phone.start((_) {});
      for (final n in fresh) {
        await phone.showGame(n, forWhom: players.length > 1 ? p.name : null);
      }
      await told.tell(fresh);
    } catch (e) {
      debugPrint('Family games, ${p.id}: $e');
    }
  }
}
