import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../screens/players_screens.dart' show PassPhoneScreen;
import '../ui/choose_sheet.dart';
import '../ui/chunky_button.dart';
import '../ui/wordler_dialog.dart';
import 'draw_screens.dart';
import 'hen_screens.dart';
import 'play_turn.dart';
import 'plays.dart';

// The ways into Hide the hen and Draw it.

/// Finding, guessing, or seeing how [turn] ended.
Widget playScreen(PlayTurn turn) =>
    turn.kind == PlayKind.hen ? FindHenScreen(turn: turn) : GuessScreen(turn: turn);

/// Making a turn for [to].
Widget newPlayScreen(PlayKind kind, Player to) => kind == PlayKind.hen ? HideHenScreen(to: to) : DrawScreen(to: to);

Future<void> _push(BuildContext context, Widget screen) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

/// Plays [kind] with [who]: a turn that waits for you, else a new one. While
/// they still have yours, says so.
Future<void> playWith(BuildContext context, WidgetRef ref, PlayKind kind, Player who) async {
  final table = ref.read(playTableProvider), me = table.me.id;
  final open = openPlay(table.turns, kind, me, who.id);
  if (open != null && open.from == me) {
    final hen = kind == PlayKind.hen;
    return showWordlerDialog<void>(
      context,
      title: hen ? 'Still hidden!' : 'Still a secret!',
      bodyText: hen ? '${who.name} is looking for your hen. You will hear when she is found.' : '${who.name} is guessing your drawing. You will hear when they know.',
      actions: [WordlerDialogAction('Good to know', () {})],
    );
  }
  await _push(context, open != null ? playScreen(open) : newPlayScreen(kind, who));
}

/// From the Games page: what waits for you first, else who with.
Future<void> playKind(BuildContext context, WidgetRef ref, PlayKind kind) async {
  final waits = ref.read(playWaitingProvider).where((t) => t.kind == kind).firstOrNull;
  if (waits != null) return _push(context, playScreen(waits));
  final people = ref.read(playTableProvider).people;
  if (people.isEmpty) return;
  final who = people.length == 1
      ? people.first
      : await showChooseSheet<Player>(
          context,
          title: kind == PlayKind.hen ? 'Whose village?' : 'Who is it for?',
          choices: (sheet) => [
            for (final p in people)
              ChunkyButton(
                key: ValueKey('play-with-${p.id}'),
                label: p.name,
                expand: true,
                onPressed: () => Navigator.of(sheet).pop(p),
              ),
          ],
        );
  if (who != null && context.mounted) await playWith(context, ref, kind, who);
}

/// After sending: on one phone it goes to the other, else you are done.
List<Widget> sentButtons(BuildContext context, WidgetRef ref, Player to) {
  final online = ref.read(playTableProvider).online;
  return [
    if (!online)
      ChunkyButton(
        key: const ValueKey('play-pass'),
        label: 'Pass the phone to ${to.name}',
        size: ChunkySize.big,
        expand: true,
        onPressed: () => _push(context, PassPhoneScreen(player: to)),
      ),
    ChunkyButton(
      key: const ValueKey('play-done'),
      label: online ? 'Done' : 'Later',
      size: online ? ChunkySize.big : ChunkySize.normal,
      kind: online ? ChunkyKind.primary : ChunkyKind.secondary,
      expand: true,
      onPressed: () => Navigator.of(context).pop(),
    ),
  ];
}

void playNotSent(BuildContext context) => ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text("Couldn't reach the family just now. Try again in a moment.")));
