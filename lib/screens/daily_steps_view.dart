import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_challenge_controller.dart';
import '../daily/daily_steps.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/gold_coin.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

const _stepColors = [WColors.leaf, WColors.sky, WColors.sun, WColors.coral];

/// The four steps as a staircase, the player standing on [at]. Locked steps
/// are plain with a padlock. [onTap] null = just a picture.
class StepStairs extends ConsumerWidget {
  const StepStairs({super.key, required this.level, required this.at, required this.progress, this.onTap});

  final WordLevel level;
  final DailyStep at;
  final StepProgress progress;
  final ValueChanged<DailyStep>? onTap;

  static const _avatar = 48.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(playersProvider).current;
    // Taller with big text, so a name and a number always fit.
    final scale = min(MediaQuery.textScalerOf(context).scale(10) / 10, 1.5);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final step in DailyStep.values) ...[
          if (step != DailyStep.easy) const SizedBox(width: 6),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (step == at)
                  Padding(padding: const EdgeInsets.only(bottom: 6), child: PlayerAvatar(player: player, size: _avatar)),
                _Step(
                  step: step,
                  letters: dailyRulesFor(level, step).letters,
                  open: progress.isOpen(step),
                  here: step == at,
                  height: 92 * scale + step.index * 42,
                  onTap: onTap == null || !progress.isOpen(step) ? null : () => onTap!(step),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.step,
    required this.letters,
    required this.open,
    required this.here,
    required this.height,
    required this.onTap,
  });

  final DailyStep step;
  final int letters;
  final bool open;
  final bool here;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = open ? WColors.ink : WColors.muted;
    return Semantics(
      button: onTap != null,
      selected: here,
      label: open ? '${step.label}, $letters letters' : '${step.label}, locked',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('daily-step-${step.name}'),
        onTap: onTap,
        child: Container(
          height: height,
          alignment: Alignment.topCenter,
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          decoration: BoxDecoration(
            color: open ? _stepColors[step.index] : WColors.boardCell,
            border: Border.all(
              color: here ? WColors.ink : color.withOpacity(open ? 1 : 0.45),
              width: here ? WSize.outline + 1.5 : WSize.outlineSmall,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16), bottom: Radius.circular(6)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(step.label, style: WText.button.copyWith(fontSize: 18, color: color)),
                if (open) ...[
                  Text('$letters', style: WText.number.copyWith(fontSize: 26, color: color)),
                  Text('letters', style: WText.label.copyWith(color: color)),
                ] else
                  Padding(padding: const EdgeInsets.only(top: 6), child: Icon(Icons.lock, color: color, size: 24)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three ticks: how many of the wins that open the next step are in.
class WinTicks extends StatelessWidget {
  const WinTicks({super.key, required this.wins});

  final int wins;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$wins of $kWinsToOpen wins',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < kWinsToOpen; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                i < wins ? Icons.check_circle : Icons.circle_outlined,
                color: i < wins ? WColors.grass : WColors.muted,
                size: 32,
              ),
            ),
        ],
      ),
    );
  }
}

/// A page whose content sits in the middle and scrolls only when it must.
class _StepPage extends StatelessWidget {
  const _StepPage({required this.title, required this.children, required this.buttons, this.showBack = true});

  final String title;
  final List<Widget> children;
  final List<Widget> buttons;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return WordlerScaffold(
      title: title,
      showBack: showBack,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding, vertical: 12),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, WSize.screenPadding),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: buttons),
            ),
          ],
        ),
      ),
    );
  }
}

/// Before the round: the staircase, what today's step is, and Play. The step
/// from last time is already picked, so most days it's one tap.
class DailyStartView extends ConsumerWidget {
  const DailyStartView({super.key, required this.level, required this.themeName, required this.onPlay, this.extra});

  final WordLevel level;
  final String themeName;
  final ValueChanged<DailyStep> onPlay;

  /// The test page's button, in a test build only.
  final Widget? extra;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(dailyChallengeProvider).stepsOf(level);
    final at = progress.at;
    final opening = progress.opening(at);
    final toGo = kWinsToOpen - progress.wins[at.index];
    return _StepPage(
      title: 'Daily puzzle',
      buttons: [
        if (extra != null) ...[extra!, const SizedBox(height: WSize.gap2)],
        ChunkyButton(label: 'Play', size: ChunkySize.big, expand: true, onPressed: () => onPlay(at)),
      ],
      children: [
        const Text("Today's theme", style: WText.label, textAlign: TextAlign.center),
        Text(themeName, style: WText.heading, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        StepStairs(
          level: level,
          at: at,
          progress: progress,
          onTap: (step) => ref.read(dailyChallengeProvider.notifier).chooseStep(level, step),
        ),
        const SizedBox(height: 16),
        ChunkyCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(at.label, style: WText.heading),
                    Text(dailyRulesFor(level, at).line, style: WText.body),
                  ],
                ),
              ),
              if (at.coins > 0) ...[
                const GoldCoin(size: 24),
                const SizedBox(width: 4),
                Text('+${at.coins} extra', style: WText.bodyBold),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (opening != null) ...[
          Text(
            toGo == 1 ? 'Win one more to open ${opening.label}' : 'Win $toGo more to open ${opening.label}',
            style: WText.bodyBold,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          WinTicks(wins: progress.wins[at.index]),
        ] else
          const Text('Tap any open step to change.', style: WText.body, textAlign: TextAlign.center),
      ],
    );
  }
}

/// After the round, only when there is something to decide: a new step just
/// opened, or a hard day with an easier step below. One tap either way.
class StepAskView extends ConsumerWidget {
  const StepAskView({super.key, required this.level, required this.played, this.opened});

  final WordLevel level;
  final DailyStep played;

  /// The step this win opened. Null = the round was lost.
  final DailyStep? opened;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(dailyChallengeProvider).stepsOf(level);
    final opened = this.opened;
    void pick(DailyStep step) {
      ref.read(dailyChallengeProvider.notifier).chooseStep(level, step);
      Navigator.of(context).popUntil((route) => route.isFirst);
    }

    return _StepPage(
      title: opened != null ? 'You did it!' : 'Tomorrow',
      showBack: false,
      buttons: [
        ChunkyButton(
          label: opened != null ? 'Try ${opened.label} tomorrow' : '${played.label} again',
          size: ChunkySize.big,
          expand: true,
          onPressed: () => pick(opened ?? played),
        ),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(
          label: opened != null ? 'Stay on ${played.label}' : '${played.lower!.label} tomorrow',
          kind: ChunkyKind.secondary,
          expand: true,
          onPressed: () => pick(opened != null ? played : played.lower!),
        ),
      ],
      children: [
        if (opened != null) ...[const WinTicks(wins: kWinsToOpen), const SizedBox(height: 16)],
        StepStairs(level: level, at: played, progress: progress),
        const SizedBox(height: 16),
        ChunkyCard(
          child: Column(
            children: opened != null
                ? [
                    Text('${opened.label} is open!', style: WText.heading, textAlign: TextAlign.center),
                    const SizedBox(height: 4),
                    Text('${dailyRulesFor(level, opened).line}.', style: WText.body, textAlign: TextAlign.center),
                    Text('Pays +${opened.coins} extra coins.', style: WText.body, textAlign: TextAlign.center),
                  ]
                : const [
                    Text('What about tomorrow?', style: WText.heading, textAlign: TextAlign.center),
                    SizedBox(height: 4),
                    Text('Your wins are safe either way.', style: WText.body, textAlign: TextAlign.center),
                  ],
          ),
        ),
      ],
    );
  }
}
