import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/light_words.dart';
import '../players/player_summary.dart';
import '../portfolio/portfolio_controller.dart';
import '../sound/sound_service.dart' show Sfx;
import '../ui/reward_moment.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart';
import '../settings/settings_controller.dart' show settingsProvider;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../tips/first_tips.dart';
import 'helping_screens.dart' show CheerScreen, GiveLetterScreen;
import 'square_art.dart';
import '../ui/loading_screen.dart';

// spec-19: the family's side of one planet: the week's goal and its vote
// (Z195), and the Lantern itself (Y263 and Y265): who has lit their pane, how
// to light yours, and lighting one for someone away. "Go to my pane" and
// "Light it for ..." close the Lantern with the pane's square, for the village
// to show. (The Family tab itself is family_page.dart.)

class LanternScreen extends ConsumerWidget {
  const LanternScreen({super.key, required this.mySlot, this.soloShone = false});

  /// Your harbor: where your pane faces.
  final int mySlot;

  /// On your own: whether your one pane has been lit.
  final bool soloShone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FirstTipOnOpen(tip: FirstTip.lantern, child: _page(context, ref));

  Widget _page(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final level = ref.watch(settingsProvider.select((s) => s.wordLevel));
    final family = online.sharesPlanet ? online.family : null;
    final me = online.account?.uid;
    final planet = online.planet ?? const PlanetState();
    final now = DateTime.now();

    final panes = family == null
        ? [(uid: 'me', slot: mySlot, name: 'You', color: WColors.sun, word: null as String?, lit: soloShone)]
        : [
            for (final m in family.members)
              if (online.slots?[m.uid] case final slot?)
                (
                  uid: m.uid,
                  slot: slot,
                  name: m.uid == me ? 'You' : m.name,
                  color: familyPlayer(online, m.uid).color,
                  word: planet.panes[m.uid]?.word,
                  lit: planet.panes.containsKey(m.uid),
                ),
          ]..sort((a, b) => a.slot.compareTo(b.slot));
    final lit = panes.where((p) => p.lit).length;
    final shines = family == null ? soloShone : planet.lanternLit;
    final mine = panes.where((p) => p.uid == (family == null ? 'me' : me)).firstOrNull;
    final away = [
      if (family != null)
        for (final m in family.members)
          if (m.uid != me &&
              !planet.panes.containsKey(m.uid) &&
              online.slots?[m.uid] != null &&
              awayEnoughToLightFor(m.seenOn, m.playedDay, now))
            m,
    ];

    return WordlerScaffold(
      title: 'The Great Lantern',
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          Semantics(
            label: 'Panes lit: $lit of ${panes.length}',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 190,
                child: CustomPaint(
                  painter: LanternPainter([for (final p in panes) p.lit ? p.color : null], shines: shines),
                ),
              ),
            ),
          ),
          const SizedBox(height: WSize.gap2),
          Text('Panes lit: $lit of ${panes.length}', textAlign: TextAlign.center, style: WText.heading),
          const SizedBox(height: WSize.gap3),
          ChunkyCard(
            color: WColors.sunTint,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                shines
                    ? (mine?.lit ?? true ? 'The Lantern shines!' : 'The Lantern shines! Your pane is still dark.')
                    : (panes.length == 1 ? 'Your pane' : 'One pane for each of you'),
                style: WText.heading.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 4),
              Text(
                shines && (mine?.lit ?? true)
                    ? 'More of Letterra is coming.'
                    : 'Spell a word about light that touches your pane, from your side of the peak. '
                        '${panes.length == 1 ? 'Then the Lantern shines.' : 'When every pane glows, the Lantern shines.'}',
                style: WText.body,
              ),
              if (!(mine?.lit ?? true)) ...[
                const SizedBox(height: 4),
                Text('Light words: ${lightIdeas(level).join(', ')}...', style: WText.label.copyWith(color: WColors.ink)),
              ],
            ]),
          ),
          const SizedBox(height: WSize.gap3),
          for (final p in panes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: p.lit ? p.color : const Color(0xFF4A5568),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                  ),
                  child: p.lit ? const Icon(Icons.wb_sunny, size: 18, color: WColors.ink) : null,
                ),
                const SizedBox(width: WSize.gap3),
                Expanded(
                  child: Text(
                    p.lit
                        ? (p.word == null ? '${p.name}: lit' : '${p.name}: lit with ${p.word}')
                        : '${p.name}: still dark',
                    style: WText.bodyBold,
                  ),
                ),
              ]),
            ),
          for (final m in away) ...[
            const SizedBox(height: WSize.gap3),
            _LightFor(member: m, now: now, onGo: () => Navigator.of(context).pop(paneCell(online.slots![m.uid]!))),
          ],
          const SizedBox(height: WSize.gap4),
          if (mine != null && !mine.lit)
            ChunkyButton(
              label: 'Go to my pane',
              size: ChunkySize.big,
              expand: true,
              onPressed: () => Navigator.of(context).pop(paneCell(mine.slot)),
            )
          else
            ChunkyButton(label: 'Done', expand: true, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// Someone away whose pane is still dark.
class _LightFor extends ConsumerWidget {
  const _LightFor({required this.member, required this.now, required this.onGo});

  final OnlineMember member;
  final DateTime now;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = [daysSince(member.seenOn, now), daysSince(member.playedDay, now)].whereType<int>();
    final away = days.isEmpty ? null : days.reduce(math.min);
    final name = member.name;
    return ChunkyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text("$name's pane is still dark", style: WText.heading.copyWith(fontSize: 21)),
        const SizedBox(height: 4),
        Text(
          '${away == null ? "$name hasn't played in a while." : "$name hasn't played for $away days."} '
          'You can cheer them on, or light their pane for them with one more word about light.',
          style: WText.body,
        ),
        const SizedBox(height: WSize.gap2),
        Row(children: [
          Expanded(
            child: ChunkyButton(
              label: 'Cheer $name',
              kind: ChunkyKind.secondary,
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CheerScreen(uid: member.uid))),
            ),
          ),
          const SizedBox(width: WSize.gap2),
          Expanded(
            child: ChunkyButton(
              label: 'Give $name',
              kind: ChunkyKind.secondary,
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => GiveLetterScreen(uid: member.uid))),
            ),
          ),
        ]),
        const SizedBox(height: WSize.gap2),
        ChunkyButton(label: 'Light it for $name', expand: true, onPressed: onGo),
        const SizedBox(height: 4),
        Text('$name still shares the moment and the coins when the Lantern shines.', style: WText.label),
      ]),
    );
  }
}

/// The Lantern drawn with a pane for each person: [panes] are their colours,
/// null for a dark one.
class LanternPainter extends CustomPainter {
  LanternPainter(this.panes, {this.shines = false});

  final List<Color?> panes;
  final bool shines;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, mid = size.width / 2;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = WColors.ink;
    Paint fill(Color c) => Paint()..color = c;
    final lampWidth = math.min(size.width * 0.7, h * 0.95);
    final lamp = Rect.fromCenter(center: Offset(mid, h * 0.46), width: lampWidth, height: h * 0.46);
    if (shines || panes.any((p) => p != null)) {
      canvas.drawCircle(
        lamp.center,
        lampWidth * (shines ? 0.95 : 0.7),
        Paint()
          ..shader = RadialGradient(colors: [Color(shines ? 0xEEFFE08A : 0x88FFE08A), const Color(0x00FFE08A)])
              .createShader(Rect.fromCircle(center: lamp.center, radius: lampWidth * (shines ? 0.95 : 0.7))),
      );
    }
    final tower = Path()
      ..moveTo(mid - lampWidth * 0.22, lamp.bottom)
      ..lineTo(mid - lampWidth * 0.34, h - 2)
      ..lineTo(mid + lampWidth * 0.34, h - 2)
      ..lineTo(mid + lampWidth * 0.22, lamp.bottom)
      ..close();
    canvas.drawPath(tower, fill(WColors.card));
    canvas.drawPath(tower, ink);
    final n = math.max(1, panes.length);
    for (var i = 0; i < n; i++) {
      final pane = Rect.fromLTWH(lamp.left + i * lamp.width / n, lamp.top, lamp.width / n, lamp.height);
      canvas.drawRect(pane, fill((i < panes.length ? panes[i] : null) ?? const Color(0xFF4A5568)));
      canvas.drawRect(pane, ink);
    }
    final roof = Path()
      ..moveTo(lamp.left - 10, lamp.top)
      ..lineTo(mid, 4)
      ..lineTo(lamp.right + 10, lamp.top)
      ..close();
    canvas.drawPath(roof, fill(WColors.brick));
    canvas.drawPath(roof, ink);
  }

  @override
  bool shouldRepaint(LanternPainter oldDelegate) =>
      oldDelegate.shines != shines || oldDelegate.panes.join() != panes.join();
}

// ---- This week's vote -----------------------------------------------------

class GoalVoteScreen extends ConsumerWidget {
  const GoalVoteScreen({super.key});

  static const _icons = {
    GoalKind.fog: Icons.cloud_off,
    GoalKind.buildings: Icons.cottage,
    GoalKind.words: Icons.abc,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final family = online.family;
    final me = online.account?.uid;
    final week = online.week;
    if (family == null || me == null || week == null) {
      return const WordlerScaffold(title: "This week's goal", body: WordlerLoading());
    }
    final n = family.members.length;
    final decided = week.goal;
    return WordlerScaffold(
      title: "This week's goal",
      body: ListView(padding: const EdgeInsets.all(WSize.screenPadding), children: [
        Text(
          decided == null
              ? 'The whole family works on it together. Finish it and everyone gets $kGoalCoins coins.'
              : week.done
                  ? 'Done! +$kGoalCoins coins each'
                  : '${week.total} of ${week.target} so far. Everyone helps just by playing!',
          style: WText.body.copyWith(fontSize: 17),
        ),
        const SizedBox(height: WSize.gap3),
        for (final kind in FamilyWeek.choices)
          if (decided == null || decided == kind)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap3),
              child: Semantics(
                button: decided == null,
                checked: week.picks[me] == kind,
                child: ChunkyCard(
                  color: week.picks[me] == kind ? WColors.sunTint : WColors.card,
                  onTap: decided != null
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          final ok = await ref.read(familyOnlineProvider.notifier).voteGoal(kind);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text("Couldn't vote. Check the internet and try again.")));
                          }
                        },
                  child: Row(children: [
                    Icon(_icons[kind], size: 36, color: WColors.ink),
                    const SizedBox(width: WSize.gap3),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(goalTitle(kind, decided == null ? goalTarget(kind, n) : week.target),
                            style: WText.heading.copyWith(fontSize: 21)),
                        Text(goalNote(kind), style: WText.label),
                        if (week.votesFor(kind) > 0) ...[
                          const SizedBox(height: 4),
                          Wrap(spacing: 4, runSpacing: 4, children: [
                            for (final m in family.members)
                              if (week.picks[m.uid] == kind)
                                PlayerAvatar(player: familyPlayer(online, m.uid), size: 28),
                          ]),
                        ],
                      ]),
                    ),
                    if (week.picks[me] == kind) const Icon(Icons.check_circle, color: WColors.grass, size: 30),
                  ]),
                ),
              ),
            ),
        if (decided == null)
          const Text(
            'Voting closes when everyone has voted, or on Tuesday. A tie goes to the first pick.',
            textAlign: TextAlign.center,
            style: WText.label,
          ),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Done', expand: true, onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}

// ---- We built it! ---------------------------------------------------------

bool _celebrating = false;

/// When a Town Square building has been finished since this player last looked
/// (the free one as the square retires, spec-19): +15 coins each and the We
/// built it! moment. Safe to call often.
Future<void> celebrateSquare(WidgetRef ref, BuildContext context) async {
  if (_celebrating) return;
  _celebrating = true;
  try {
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final fresh = await ref.read(familyOnlineProvider.notifier).takeFinishedBuildings();
    if (fresh.isEmpty || !context.mounted) return;
    final coins = kSquareCoins * fresh.length;
    portfolio.addCurrency(coins);
    final family = ref.read(familyOnlineProvider).family;
    final name = squareBuilding(fresh.last.id)?.name ?? 'building';
    await showRewardMoment(
      context,
      title: 'We built it!',
      ribbon: 'Town Square',
      message: '${family?.name ?? 'Your family'} built a $name. +$kSquareCoins coins each! '
          'You can see the Town Square buildings in your Journal.',
      coins: coins,
      buttonLabel: 'Hooray!',
      sound: Sfx.building,
      picture: SquareBuildingArt(id: fresh.last.id, size: 150),
    );
  } finally {
    _celebrating = false;
  }
}
