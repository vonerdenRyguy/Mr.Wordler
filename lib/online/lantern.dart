import 'dart:math' as math;

import '../game/word_runs.dart' show WordRun;
import '../letterra/light_words.dart';
import '../letterra/planet.dart';
import 'planet_state.dart';
import 'roads.dart' show daysSince;

// spec-19: the Great Lantern on the North Peak: one pane for each person,
// facing their harbor. A word about light that touches a pane lights it; when
// every pane glows, the Lantern shines.

/// How far from the middle of the Lantern a pane's square is.
const int kPaneDistance = 9;

/// Coins each when the Lantern shines.
const int kLanternCoins = 100;

/// After this many days away, anyone may light a person's pane for them.
const int kLightForDays = 3;

/// The pane square facing harbor [slot].
int paneCell(int slot) {
  final a = slotAngle(slot);
  final r = (kLanternRow + kPaneDistance * math.cos(a)).round();
  final c = (kLanternCol + kPaneDistance * math.sin(a)).round();
  return r * kPlanetBoard + c;
}

/// Whether [run] stands on harbor [slot]'s pane or right beside it.
bool touchesPane(WordRun run, int slot) {
  final pane = paneCell(slot);
  final r = pane ~/ kPlanetBoard, c = pane % kPlanetBoard;
  return run.positions.any((p) => (p ~/ kPlanetBoard - r).abs() + (p % kPlanetBoard - c).abs() <= 1);
}

/// Which word this was, so one word never lights two panes.
int runKey(WordRun run) => run.positions.first * 2 + (run.across ? 0 : 1);

/// Whether someone has been away long enough for another to light their pane.
bool awayEnoughToLightFor(String? seenOn, String? playedDay, DateTime now) =>
    [daysSince(seenOn, now), daysSince(playedDay, now)].every((d) => d == null || d >= kLightForDays);

/// The panes your [runs] light now: your own first, then those of people in
/// [away], each with a word of its own. [dark] are the people whose panes
/// haven't been lit; [slots] says where everyone lives.
List<({String owner, WordRun run})> panesToLight(
  List<WordRun> runs, {
  required String me,
  required Map<String, int> slots,
  required Set<String> dark,
  Set<String> away = const {},
  Set<int> used = const {},
}) {
  final out = <({String owner, WordRun run})>[];
  final left = {...dark};
  final spent = {...used};
  final owners = [
    if (left.contains(me)) me,
    ...[
      for (final uid in away)
        if (uid != me) uid,
    ]..sort(),
  ];
  for (final owner in owners) {
    final slot = slots[owner];
    if (slot == null || !left.contains(owner)) continue;
    for (final run in runs) {
      if (spent.contains(runKey(run)) || !isLightWord(run.word) || !touchesPane(run, slot)) continue;
      out.add((owner: owner, run: run));
      left.remove(owner);
      spent.add(runKey(run));
      break;
    }
  }
  return out;
}

/// [now] with [owner]'s pane lit by [by] (unchanged if it already is), and the
/// Lantern shining once each of [members] has a lit pane.
PlanetState lightPane(
  PlanetState now, {
  required String owner,
  required String by,
  required WordRun run,
  required Iterable<String> members,
  required int at,
}) {
  if (now.panes.containsKey(owner)) return now;
  final panes = {...now.panes, owner: LitPane(word: run.word, by: by, run: runKey(run), at: at)};
  return now.copyWith(panes: panes, lastPane: owner, lanternLit: now.lanternLit || members.every(panes.containsKey));
}
