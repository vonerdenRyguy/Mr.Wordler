import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../daily/today_list.dart';
import '../daily/word_of_the_day_controller.dart';
import '../fair/carnival.dart' show WaitingDot;
import '../fair/fair_homes.dart' show FairGame;
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/home_rows.dart';
import '../ui/next_daily.dart';
import '../ui/tokens.dart';
import '../villagers/presents.dart' show kPresentAsset;

// Today on Play. Until both daily things are done they stand on the screen
// themselves, each with its own button, the next one gold (Ryan, 2026-12-28:
// it should be obvious what to do). After that it is the slim bar of 2026-12-24.
// Either one opens the whole list.

/// What the bar and the list say, worked out in one place.
class TodayFacts {
  const TodayFacts({
    required this.dailyDone,
    required this.words,
    required this.present,
    required this.extraDone,
    required this.game,
    this.waiting = 0,
    this.streak = 0,
    this.bonusWord,
    this.bonusDone = false,
  });

  final bool dailyDone;

  /// New village words today (may be more than three).
  final int words;

  /// A present is there to open.
  final bool present;
  final bool extraDone;
  final FairGame game;

  /// Carnival games where it is your turn.
  final int waiting;

  /// Daily puzzle days in a row.
  final int streak;

  /// The word of the day: a bonus, never a must.
  final String? bonusWord;
  final bool bonusDone;

  bool get villageDone => words >= kTodayWords;
  bool get allDone => dailyDone && villageDone;

  String get waitingLine => waiting == 1 ? 'A game waits for you' : '$waiting games wait for you';

  String get barText {
    if (present) return 'Your present is here!';
    if (!dailyDone) return 'Next: Daily puzzle';
    if (!villageDone) {
      final left = kTodayWords - words;
      return left == 1 ? 'Next: 1 new village word' : 'Next: $left new village words';
    }
    return extraDone ? 'All done for today!' : 'All done! Extra: ${game.title}';
  }
}

/// The bar's height, so the planet can make room for it.
double todayBarHeight(double textScale) => math.max(46, 20 + 24 * textScale) + WSize.lipSmall;

class TodayBar extends StatelessWidget {
  const TodayBar({super.key, required this.facts, required this.onTap, this.pop = 0});

  final TodayFacts facts;
  final VoidCallback onTap;

  /// Goes up when a turn was just saved here for later.
  final int pop;

  @override
  Widget build(BuildContext context) {
    final count = (facts.dailyDone ? 1 : 0) + (facts.villageDone ? 1 : 0);
    return Semantics(
      button: true,
      label: 'Today, $count of 2 done. ${facts.barText}${facts.waiting > 0 ? '. ${facts.waitingLine}' : ''}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: Container(
          height: todayBarHeight(MediaQuery.textScalerOf(context).scale(1)) - WSize.lipSmall,
          margin: const EdgeInsets.only(bottom: WSize.lipSmall),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: WColors.card,
            borderRadius: BorderRadius.circular(WSize.radiusCard),
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Row(children: [
            if (facts.present)
              Image.asset(kPresentAsset, width: 30, height: 30)
            else if (facts.allDone)
              const TodayTick(done: true, size: 26)
            else ...[
              TodayTick(done: facts.dailyDone, size: 24),
              const SizedBox(width: 5),
              TodayTick(done: facts.villageDone, size: 24),
            ],
            const SizedBox(width: 10),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(facts.barText, maxLines: 1, style: WText.heading.copyWith(fontSize: 18)),
              ),
            ),
            const SizedBox(width: 6),
            if (facts.waiting > 0) WaitingDot(facts.waiting, pop: pop),
            const Icon(Icons.keyboard_arrow_up_rounded, color: WColors.ink, size: 28),
          ]),
        ),
      ),
    );
  }
}

/// Today's two things, side by side, and the present for doing both.
class TodayCard extends StatelessWidget {
  const TodayCard({
    super.key,
    required this.facts,
    required this.onList,
    required this.onDaily,
    required this.onVillage,
    this.villageKey,
    this.pop = 0,
  });

  final TodayFacts facts;
  final VoidCallback onList, onDaily, onVillage;

  /// For the first tour.
  final GlobalKey? villageKey;

  /// Goes up when a turn was just saved here for later.
  final int pop;

  @override
  Widget build(BuildContext context) {
    final f = facts, big = MediaQuery.textScalerOf(context).scale(1) > 1.4;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusHero),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          label: 'Today. Do both for a present.${f.waiting > 0 ? ' ${f.waitingLine}.' : ''} See everything',
          excludeSemantics: true,
          onTap: onList,
          child: GestureDetector(
            key: const ValueKey('today-more'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              playSfx(context, Sfx.tap);
              onList();
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 0, 6),
              child: Row(children: [
                Image.asset(kPresentAsset, width: 34, height: 34),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('Do both for a present', maxLines: 1, style: WText.heading.copyWith(fontSize: 19)),
                  ),
                ),
                const SizedBox(width: 6),
                if (f.waiting > 0) WaitingDot(f.waiting, pop: pop),
                const Icon(Icons.keyboard_arrow_up_rounded, color: WColors.ink, size: 28),
              ]),
            ),
          ),
        ),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _TodayThing(
                key: const ValueKey('play-daily'),
                picture: big ? null : 'book',
                color: WColors.sunTint,
                title: 'Daily puzzle',
                below: Text(f.dailyDone ? 'Done!' : 'A new one!', maxLines: 1, style: WText.label),
                done: f.dailyDone,
                next: !f.dailyDone,
                button: f.dailyDone ? null : 'Play',
                onTap: onDaily,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: KeyedSubtree(
                key: villageKey,
                child: _TodayThing(
                  key: const ValueKey('play-village'),
                  picture: big ? null : 'house',
                  color: WColors.leafTint,
                  title: '$kTodayWords new words',
                  below: f.villageDone
                      ? const Text('Done!', maxLines: 1, style: WText.label)
                      : Semantics(
                          label: '${f.words} of $kTodayWords done',
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            for (var i = 0; i < kTodayWords; i++)
                              Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: TodayTick(done: i < f.words, size: 18)),
                          ]),
                        ),
                  done: f.villageDone,
                  next: f.dailyDone && !f.villageDone,
                  // Building is always one tap away.
                  button: 'Build',
                  buttonKey: const ValueKey('home-build'),
                  onTap: onVillage,
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// One of the two: a picture, its name, how far it is and its button.
class _TodayThing extends StatelessWidget {
  const _TodayThing({
    super.key,
    required this.picture,
    required this.color,
    required this.title,
    required this.below,
    required this.done,
    required this.next,
    required this.button,
    required this.onTap,
    this.buttonKey,
  });

  /// A picture's name in assets/fair/pictures (none with very large text).
  final String? picture;
  final Color color;
  final String title;
  final Widget below;

  /// [next]: the one to do now, so its button is gold.
  final bool done, next;
  final String? button;
  final Key? buttonKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: double.infinity,
            height: double.infinity,
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
            child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
              if (picture case final name?) ...[
                Image.asset('assets/fair/pictures/$name.png', height: 46, excludeFromSemantics: true),
                const SizedBox(height: 4),
              ],
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(title, maxLines: 1, style: WText.heading.copyWith(fontSize: 18)),
              ),
              const SizedBox(height: 2),
              below,
              if (button case final label?) ...[
                const SizedBox(height: 6),
                ChunkyButton(
                  key: buttonKey,
                  label: label,
                  kind: next ? ChunkyKind.mode : ChunkyKind.secondary,
                  modeColor: WColors.sun,
                  expand: true,
                  onPressed: onTap,
                ),
              ],
            ]),
          ),
          if (done) const Positioned(right: -4, top: -4, child: TodayTick(done: true, size: 28)),
        ]),
      );
}

/// An empty circle, or a green one with a tick.
class TodayTick extends StatelessWidget {
  const TodayTick({super.key, required this.done, this.size = 32});

  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: done ? WColors.grass : WColors.white,
          shape: BoxShape.circle,
          border: Border.all(color: done ? WColors.grassLip : WColors.muted, width: 2),
        ),
        child: done ? Icon(Icons.check_rounded, size: size * 0.7, color: WColors.white) : null,
      );
}

/// What the player chose in the list.
enum TodayChoice { daily, village, bonus, extra }

/// The list itself, in a sheet. A tap closes it with a [TodayChoice].
class TodaySheet extends StatelessWidget {
  const TodaySheet({super.key, required this.facts});

  final TodayFacts facts;

  @override
  Widget build(BuildContext context) {
    void choose(TodayChoice c) => Navigator.of(context).pop(c);
    final f = facts;
    final word = f.bonusWord;
    const rule = Divider(height: 2, thickness: 2, color: WColors.boardCell);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 48,
            height: 5,
            decoration: BoxDecoration(color: WColors.muted, borderRadius: BorderRadius.circular(3)),
          ),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(header: true, child: Text('Today', style: WText.heading.copyWith(fontSize: 26))),
              Text(f.allDone ? 'You did both. Well done!' : 'Do both for a present.', style: WText.label),
            ]),
          ),
          Image.asset(kPresentAsset, width: 46, height: 46, excludeFromSemantics: true),
        ]),
        const SizedBox(height: 4),
        _TodayRow(
          key: const ValueKey('today-daily'),
          done: f.dailyDone,
          picture: 'book',
          color: WColors.sunTint,
          title: 'Daily puzzle',
          line: f.dailyDone
              ? (f.streak >= 2 ? 'Done! ${f.streak} days in a row' : 'Done!')
              : (f.streak >= 2 ? '${f.streak} days in a row' : 'A new one is ready'),
          under: f.dailyDone ? const NextDailyText() : null,
          button: f.dailyDone ? null : 'Play',
          onTap: () => choose(TodayChoice.daily),
        ),
        rule,
        _TodayRow(
          key: const ValueKey('today-village'),
          done: f.villageDone,
          picture: 'house',
          color: WColors.leafTint,
          title: 'Your village',
          line: f.villageDone ? 'Done! $kTodayWords new words' : '${f.words} of $kTodayWords new words',
          button: f.villageDone ? null : 'Build',
          onTap: () => choose(TodayChoice.village),
        ),
        if (word != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              button: true,
              label: 'Bonus word $word. ${f.bonusDone ? 'Done' : '$kWordOfDayCoins coins for spelling it in your village'}',
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('today-bonus'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  playSfx(context, Sfx.tap);
                  choose(TodayChoice.bonus);
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(color: WColors.paper, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    Expanded(
                      child: Text.rich(TextSpan(children: [
                        const TextSpan(text: 'Bonus word: '),
                        TextSpan(text: word, style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
                      ]), style: WText.body),
                    ),
                    const SizedBox(width: 8),
                    if (f.bonusDone)
                      const RowDone()
                    else
                      const RowChip(text: '+$kWordOfDayCoins', icon: Icons.monetization_on),
                  ]),
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        const SectionHeading('EXTRA PRIZE', trailing: RowChip(text: '+$kTodayExtraCoins', icon: Icons.monetization_on)),
        rule,
        _TodayRow(
          key: const ValueKey('today-extra'),
          done: f.extraDone && f.waiting == 0,
          picture: f.game.picture,
          color: WColors.skyTint,
          title: f.waiting > 0 ? 'Your turn!' : f.extraDone ? 'A carnival game' : f.game.title,
          line: f.waiting > 0
              ? f.waitingLine
              : f.extraDone
              ? 'Done!'
              : 'With family or Mr. W',
          button: f.extraDone && f.waiting == 0 ? null : 'Play',
          onTap: () => choose(TodayChoice.extra),
        ),
      ],
    );
  }
}

class _TodayRow extends StatelessWidget {
  const _TodayRow({
    super.key,
    required this.done,
    required this.picture,
    required this.color,
    required this.title,
    required this.line,
    required this.onTap,
    this.under,
    this.button,
  });

  final bool done;

  /// A picture's name in assets/fair/pictures.
  final String picture;
  final Color color;
  final String title;
  final String line;
  final Widget? under;

  /// Null: finished. The row still opens it, to look back.
  final String? button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Big text needs the picture's room.
    final roomy = MediaQuery.textScalerOf(context).scale(1) < 1.4;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Semantics(label: done ? 'Done' : 'Not done yet', child: TodayTick(done: done)),
        const SizedBox(width: 10),
        if (roomy) ...[
          Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
            child: Image.asset('assets/fair/pictures/$picture.png', excludeFromSemantics: true),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: HomeRow.titleStyle),
            Text(line, style: HomeRow.subtitleStyle),
            if (under != null) under!,
          ]),
        ),
        if (button case final label?) ...[
          const SizedBox(width: 8),
          ChunkyButton(label: label, size: ChunkySize.small, onPressed: onTap),
        ],
      ]),
    ));
  }
}
