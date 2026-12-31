import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../online/family_online_controller.dart';
import '../players/players.dart' show PlayerKeys;
import '../ui/wordler_dialog.dart';
import 'talk.dart' show TalkFilter;

// What keeps typed words and drawings safe and kind (spec-48).

/// The words that aren't sent.
final talkFilterProvider =
    FutureProvider<TalkFilter>((ref) async => TalkFilter(await rootBundle.loadString('assets/words/talk_filter.txt')));

/// Once for each player, before the first message or drawing for others: how to
/// be safe and kind here (the app stores ask for it, for kids).
Future<bool> safetyFirst(BuildContext context, WidgetRef ref) async {
  final online = ref.read(familyOnlineProvider);
  // On one shared phone nothing leaves the room.
  if (online.stage != OnlineStage.member) return true;
  final prefs = await SharedPreferences.getInstance(), key = PlayerKeys.of('safetySeen');
  if (prefs.getBool(key) ?? false) return true;
  if (!context.mounted) return false;
  final adult = online.me?.adult ?? false;
  var ok = false;
  await showWordlerDialog<void>(
    context,
    title: adult ? 'Only your family' : 'Be kind, be safe',
    bodyText: adult
        ? 'Only people in your family see messages and drawings. Kids use ready-made words until you let them type.'
        : 'Only your family sees this. Never share your address, phone number or passwords. If something feels wrong, tap it and tell a grown-up.',
    actions: [WordlerDialogAction(adult ? 'Good' : 'I will', () => ok = true)],
  );
  if (ok) await prefs.setBool(key, true);
  return ok;
}
