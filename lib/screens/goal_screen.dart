import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart';
import '../people/person_view.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../sound/sound_service.dart';
import '../ui/ambient_loop.dart';
import '../ui/chunky_button.dart';
import '../ui/loading_screen.dart';
import '../ui/scene_page.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import 'me_map.dart' show IslandPicture;

// Our goal (Ryan, 2026-12-28): one thing the whole family does this week.
// First three big pictures to pick from. Then a floating island that shows how
// far you are: the fog blows away, the buildings appear, or the letters come
// out. Underneath: one bar, who did how much, and the button to help. Pops
// with true when you tap that button.

class GoalScreen extends ConsumerStatefulWidget {
  const GoalScreen({super.key});

  @override
  ConsumerState<GoalScreen> createState() => _GoalScreenState();
}

class _GoalScreenState extends ConsumerState<GoalScreen> with SingleTickerProviderStateMixin, AmbientLoop<GoalScreen> {
  @override
  Duration get loopTime => Duration(seconds: kPersonClock.round());

  Future<void> _vote(GoalKind kind) async {
    HapticFeedback.selectionClick();
    playSfx(context, Sfx.magic);
    final ok = await ref.read(familyOnlineProvider.notifier).voteGoal(kind);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text("Couldn't vote. Check the internet and try again.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    watchMotion();
    final online = ref.watch(familyOnlineProvider);
    final family = online.family, me = online.account?.uid, week = online.week;
    if (family == null || me == null || week == null) {
      return const WordlerScaffold(title: 'Our goal', body: WordlerLoading());
    }
    // You first.
    final people = [
      for (final m in [...family.members.where((m) => m.uid == me), ...family.members.where((m) => m.uid != me)])
        (uid: m.uid, name: m.uid == me ? 'You' : m.name, player: familyPlayer(online, m.uid)),
    ];
    return week.goal == null ? _voting(week, people) : _working(week, people);
  }

  // ---- Picking ----------------------------------------------------------------

  Widget _voting(FamilyWeek week, List<_Who> people) {
    final mine = week.picks[people.first.uid];
    final waiting = [for (final p in people.skip(1)) if (!week.picks.containsKey(p.uid)) p.name];
    return ScenePage(
      title: 'Our goal',
      scene: Padding(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 4, WSize.screenPadding, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('What shall we do this week?',
              textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 24)),
          for (final kind in FamilyWeek.choices) ...[
            const SizedBox(height: 12),
            Expanded(
              child: _Choice(
                kind: kind,
                target: goalTarget(kind, people.length),
                picked: mine == kind,
                voters: [for (final p in people) if (week.picks[p.uid] == kind) p],
                onTap: () => _vote(kind),
              ),
            ),
          ],
        ]),
      ),
      panel: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Line(mine == null
            ? 'Tap the one you like!'
            : waiting.isEmpty
                ? 'Everyone has picked!'
                : 'Waiting for ${_names(waiting)}'),
        const SizedBox(height: 4),
        Text(
          mine == null
              ? "$kGoalCoins coins each when it's done!"
              : 'The most picks wins. It starts by Tuesday.',
          textAlign: TextAlign.center,
          style: WText.body.copyWith(color: WColors.card),
        ),
        if (mine != null) ...[const SizedBox(height: 12), _button('Done', () => Navigator.of(context).pop())],
      ]),
    );
  }

  static String _names(List<String> names) =>
      names.length < 3 ? names.join(' and ') : '${names.first} and ${names.length - 1} others';

  Widget _button(String label, VoidCallback onTap, {IconData? icon}) => ChunkyButton(
        key: const ValueKey('goal-do'),
        label: label,
        icon: icon,
        kind: ChunkyKind.mode,
        modeColor: WColors.sun,
        size: ChunkySize.big,
        expand: true,
        onPressed: onTap,
      );

  // ---- Working on it --------------------------------------------------------------

  Widget _working(FamilyWeek week, List<_Who> people) {
    final kind = week.goal!, done = week.done;
    final part = done ? 1.0 : (week.total / math.max(1, week.target)).clamp(0.0, 1.0);
    final left = 8 - DateTime.now().weekday;
    return ScenePage(
      title: 'Our goal',
      scene: Stack(children: [
        if (done) Positioned.fill(child: Confetti(clock: loop, turns: 9)),
        Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
            child: Text(done ? 'We did it!' : goalTitle(kind, week.target),
                textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: done ? 32 : 24)),
          ),
          if (!done) ...[
            const SizedBox(height: 6),
            _Tag(left == 1 ? 'Last day!' : '$left days left', icon: Icons.schedule_rounded),
          ],
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 230),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                child: FittedBox(child: _GoalIsland(week: week, part: part, clock: loop)),
              ),
            ),
          ),
        ]),
      ]),
      panel: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          label: '${week.total} of ${week.target}',
          excludeSemantics: true,
          child: _GoalBar(part: part, text: '${week.total} of ${week.target}'),
        ),
        const SizedBox(height: 12),
        // Everyone's part in it.
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final p in people)
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    PlayerAvatar(player: p.player, size: 52),
                    const SizedBox(height: 2),
                    Text(p.name, maxLines: 1, style: WText.buttonSmall.copyWith(color: WColors.card, fontSize: 16)),
                    Text('${week.progressOf(p.uid)}', style: WText.button.copyWith(color: WColors.sun, fontSize: 22)),
                  ]),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        if (done)
          _button('Done', () => Navigator.of(context).pop())
        else
          _button('Go and help', () => Navigator.of(context).pop(true), icon: Icons.grid_view_rounded),
      ]),
    );
  }
}

typedef _Who = ({String uid, String name, Player player});

class _Line extends StatelessWidget {
  const _Line(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1, style: WText.heading.copyWith(fontSize: 22, color: WColors.card)),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.icon});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        decoration: BoxDecoration(
          color: WColors.card,
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: WColors.ink),
          const SizedBox(width: 5),
          Text(text, style: WText.buttonSmall.copyWith(color: WColors.ink)),
        ]),
      );
}

/// One thing the family could do, as a big picture to tap, with the faces of
/// whoever picked it.
class _Choice extends StatelessWidget {
  const _Choice(
      {required this.kind, required this.target, required this.picked, required this.voters, required this.onTap});

  final GoalKind kind;
  final int target;
  final bool picked;
  final List<_Who> voters;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: picked,
        child: GestureDetector(
          key: ValueKey('goal-${kind.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            constraints: const BoxConstraints(minHeight: 112),
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            decoration: BoxDecoration(
              color: picked ? WColors.sun : WColors.card,
              borderRadius: BorderRadius.circular(WSize.radiusCard),
              border: Border.all(color: WColors.ink, width: WSize.outline),
              boxShadow: wLip(WSize.lipHero),
            ),
            child: Row(children: [
              SizedBox(
                width: 128,
                child: ExcludeSemantics(
                  child: Container(
                    height: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [WColors.wallSky, WColors.leafTint]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: FittedBox(child: _GoalPicture(kind)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(goalTitle(kind, target), style: WText.heading.copyWith(fontSize: 21)),
                    if (voters.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(spacing: 4, runSpacing: 4, children: [
                        for (final p in voters) PlayerAvatar(player: p.player, size: 34),
                      ]),
                    ],
                  ],
                ),
              ),
              if (picked) const Icon(Icons.check_circle_rounded, color: WColors.grass, size: 34),
            ]),
          ),
        ),
      );
}

Widget _art(String name, double height) =>
    Image.asset('assets/islands/$name.webp', height: height, gaplessPlayback: true);

/// A goal's own picture: a cloud, houses, or letters.
class _GoalPicture extends StatelessWidget {
  const _GoalPicture(this.kind);

  final GoalKind kind;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 110,
        height: 90,
        child: switch (kind) {
          GoalKind.fog => Stack(children: [
              Positioned(left: 24, top: 18, child: _art('house', 62)),
              Positioned(left: -14, top: 34, child: _art('puff', 58)),
              Positioned(left: 44, top: 6, child: _art('puff', 50)),
            ]),
          GoalKind.buildings => Stack(children: [
              Positioned(left: 36, top: 2, child: _art('tower', 66)),
              Positioned(left: -2, top: 26, child: _art('barn', 60)),
              Positioned(left: 58, top: 36, child: _art('house', 50)),
            ]),
          GoalKind.words => Stack(children: [
              for (final (i, l) in 'WORD'.split('').indexed)
                Positioned(
                  left: 3 + (i % 2) * 52,
                  top: 1 + (i ~/ 2) * 44,
                  child: SizedBox.square(
                      dimension: 42,
                      child: LetterTile(letter: l, faceColor: i == 1 || i == 2 ? WColors.sun : null)),
                ),
            ]),
        },
      );
}

/// The island at work: [part] of the way there.
class _GoalIsland extends StatelessWidget {
  const _GoalIsland({required this.week, required this.part, required this.clock});

  final FamilyWeek week;
  final double part;
  final Animation<double> clock;

  static const _wide = 330.0, _high = _wide * 882 / 792;
  static const _buildings = ['HOUSE', 'WELL', 'BARN', 'FARM', 'GARDEN'];

  // The fog's puffs, in the order they blow away: middle, and how wide.
  static const _fog = [
    (.80, .42, .44), (.22, .62, .46), (.60, .66, .46), (.24, .36, .44), (.80, .60, .42), (.50, .40, .52), //
  ];

  @override
  Widget build(BuildContext context) {
    // Something always shows once there is a start, and the last piece only at
    // the end.
    int done(int pieces) => part >= 1 ? pieces : math.min(pieces - 1, (part * pieces).ceil());
    final kind = week.goal!;
    // Building by building, when there are few enough to count.
    final standing = part < 1 && week.target <= 5 ? math.min(week.total, 4) : done(5);
    final built = kind == GoalKind.buildings ? _buildings.take(standing).toSet() : _buildings.toSet();
    Widget drift(double phase, double by, Widget child, {bool sideways = false}) => AnimatedBuilder(
          animation: clock,
          child: child,
          builder: (_, child) {
            final v = by * math.sin(2 * math.pi * (clock.value * (sideways ? 7 : 18) + phase));
            return Transform.translate(offset: sideways ? Offset(v, 0) : Offset(0, v), child: child);
          },
        );
    return ExcludeSemantics(
      child: SizedBox(
        width: _wide,
        height: _high * .9,
        child: drift(
          0,
          3,
          Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: 0,
              top: -_high * .08,
              width: _wide,
              height: _high,
              child: kind == GoalKind.words
                  ? Image.asset('assets/islands/meadow.webp', fit: BoxFit.fill, gaplessPlayback: true)
                  : IslandPicture(picture: 'meadow', built: built),
            ),
            if (kind == GoalKind.fog)
              for (final (i, (x, y, w)) in _fog.indexed)
                Positioned(
                  left: (x - w / 2) * _wide,
                  top: (y - .08) * _high - w * .33 * _wide,
                  width: w * _wide,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 900),
                    opacity: i < done(_fog.length) ? 0 : 1,
                    child: drift(i * .31, 9, _art('puff', w * _wide * 2 / 3), sideways: true),
                  ),
                ),
            if (kind == GoalKind.words)
              for (final (i, l) in 'WORDS'.split('').indexed)
                Positioned(
                  left: _wide * .10 + i * _wide * .162,
                  // (In the sky over the island, clear of its tree.)
                  top: _high * (.055 - .045 * math.sin(math.pi * i / 4)),
                  child: SizedBox.square(
                    dimension: _wide * .15,
                    child: drift(
                      i * .13,
                      3,
                      i < done(5)
                          ? LetterTile(letter: l, faceColor: WColors.sun)
                          : const _Missing(),
                    ),
                  ),
                ),
          ]),
        ),
      ),
    );
  }
}

/// A letter still to come: the place it will take, waiting.
class _Missing extends StatelessWidget {
  const _Missing();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: WColors.white.withOpacity(.38),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: WColors.white, width: 3),
        ),
        child: Center(
          child: Text('?', textScaler: TextScaler.noScaling, style: WText.heading.copyWith(fontSize: 26, color: WColors.white)),
        ),
      );
}

/// How far the family is: a fat bar that ends at the coins.
class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.part, required this.text});

  final double part;
  final String text;

  static const _high = 40.0;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Container(
            height: _high,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: WColors.soilDeep, borderRadius: BorderRadius.circular(_high / 2)),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_high / 2),
              border: Border.all(color: WColors.ink, width: WSize.outline),
            ),
            child: Stack(fit: StackFit.expand, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: part),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, __) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFA9E36F), Color(0xFF6DB53A)])),
                  ),
                ),
              ),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
                  decoration: BoxDecoration(color: WColors.card, borderRadius: BorderRadius.circular(12)),
                  child: Text(text, style: WText.buttonSmall.copyWith(color: WColors.ink)),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          label: '$kGoalCoins coins each at the end',
          excludeSemantics: true,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: WColors.sun,
              borderRadius: BorderRadius.circular(WSize.radiusChip),
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            ),
            child: Text('+$kGoalCoins coins', style: WText.buttonSmall.copyWith(color: WColors.ink)),
          ),
        ),
      ]);
}
