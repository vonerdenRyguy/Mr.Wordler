import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../letterra/town_layer.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../village/magic_word.dart';
import '../villagers/word_jobs.dart';

// The Mill's and the Dock's word jobs (spec-43), in a sheet from the building.
// Three of the six picks fit; a wrong one only says why, and costs nothing.

/// What a finished job gave.
typedef WordJobReward = ({int coins, bool heart});

String jobTitle(WordJobKind k) => 'The ${k.building[0]}${k.building.substring(1).toLowerCase()}';

IconData jobIcon(WordJobKind k) => magicWordFor(k.building)?.icon ?? Icons.work_outline;

/// The planet's bubble over a building with a job still to do today.
String jobNeedLabel(WordJobKind k) => switch (k) {
      WordJobKind.mill => 'The mill needs a hand',
      WordJobKind.dock => 'Boats are waiting at the dock',
      WordJobKind.hut => 'The beach signs are mixed up',
      WordJobKind.boat => 'The boat needs loading',
      WordJobKind.shell => 'The shells lost their twins',
      WordJobKind.barn => 'The barn needs sorting',
      WordJobKind.house => 'The house needs a hand',
      WordJobKind.lodge => 'Travelers at the lodge',
      WordJobKind.tower => 'The tower needs a hand',
      WordJobKind.cave => 'Something echoes in the cave',
    };

/// The question, with today's base word.
String jobAsk(WordJobKind k, String base) => switch (k) {
      WordJobKind.mill => 'The mill joins two words into one. Which ones make a new word after $base?',
      WordJobKind.dock => 'Three boats can tie up here. Which words rhyme with $base?',
      WordJobKind.hut => 'The beach signs got mixed up. Which words are spelled right?',
      WordJobKind.boat => 'Load the boat. Which words start with the same sound as $base?',
      WordJobKind.shell => 'Each shell has a twin that sounds the same. Which pairs sound alike?',
      WordJobKind.barn => 'Fill the barn. Which three are a kind of ${base.toLowerCase()}?',
      WordJobKind.house => 'One and many: which ones say "more than one" the right way?',
      WordJobKind.lodge => 'Travelers say it different ways. Which words mean about the same as $base?',
      WordJobKind.tower => 'Top and bottom: which pairs are opposites?',
      WordJobKind.cave => 'Shout into the cave. Which words make a word backwards?',
    };

String _a(String w) => 'AEIOU'.contains(w[0]) ? 'an' : 'a';

/// What a right pick teaches.
String jobRightNote(WordJobKind k, String base, String w) {
  final p = w.split(' ');
  return switch (k) {
    WordJobKind.mill => '$base + $w = $base$w',
    WordJobKind.dock => '$w rhymes with $base!',
    WordJobKind.hut => '$w is spelled right!',
    WordJobKind.boat => '$w starts like $base!',
    WordJobKind.shell => '${p.first} and ${p.last} sound the same!',
    WordJobKind.barn => '$w is ${_a(base)} ${base.toLowerCase()}!',
    WordJobKind.house =>
      p.first == p.last ? 'One ${p.first}, two ${p.last}: it stays the same!' : 'One ${p.first}, two ${p.last}!',
    WordJobKind.lodge => '$w means about the same as $base!',
    WordJobKind.tower => '${p.first} and ${p.last} are opposites!',
    WordJobKind.cave => backwards(w) == w ? '$w backwards is still $w!' : '$w backwards is ${backwards(w)}!',
  };
}

/// Why a wrong pick doesn't fit.
String jobWrongNote(WordJobKind k, String base, String w) {
  final p = w.split(' ');
  return switch (k) {
    WordJobKind.mill => '$base$w isn\'t a word. Try another!',
    WordJobKind.dock => '$w doesn\'t rhyme with $base. Say them both out loud.',
    WordJobKind.hut => '$w isn\'t spelled right. Look again!',
    WordJobKind.boat => '$w starts with a different sound. Say them both out loud.',
    WordJobKind.shell => '${p.first} and ${p.last} sound different. Say them out loud.',
    WordJobKind.barn => '$w isn\'t ${_a(base)} ${base.toLowerCase()}.',
    WordJobKind.house => '${p.last} isn\'t how we say more than one ${p.first}.',
    WordJobKind.lodge => '$w doesn\'t mean $base.',
    WordJobKind.tower => '${p.first} and ${p.last} go together, but they aren\'t opposites.',
    WordJobKind.cave => '$w backwards is ${backwards(w)}. That isn\'t a word.',
  };
}

String jobDoneLine(WordJobKind k) => switch (k) {
      WordJobKind.mill => 'The mill is turning!',
      WordJobKind.dock => 'All the boats are tied up!',
      WordJobKind.hut => 'The signs are fixed!',
      WordJobKind.boat => 'The boat is loaded!',
      WordJobKind.shell => 'The shells found their twins!',
      WordJobKind.barn => 'The barn is sorted!',
      WordJobKind.house => 'Everyone has a room!',
      WordJobKind.lodge => 'The travelers are resting!',
      WordJobKind.tower => 'The tower stands tall!',
      WordJobKind.cave => 'The cave echoes back!',
    };

class WordJobCard extends ConsumerStatefulWidget {
  const WordJobCard(
      {super.key, required this.kind, required this.who, required this.onDone, this.round = 0, this.now = DateTime.now});
  final WordJobKind kind;

  /// How many times this job was done today already: its puzzle.
  final int round;

  /// The villager asking, or null for nobody in particular.
  final String? who;

  /// All three found for the first time today: pays, and says what.
  final WordJobReward Function() onDone;
  final DateTime Function() now;

  @override
  ConsumerState<WordJobCard> createState() => _WordJobCardState();
}

class _WordJobCardState extends ConsumerState<WordJobCard> {
  late final DateTime _today = widget.now();
  late final JobPuzzle _puzzle = jobPuzzleFor(widget.kind, _today, ref.read(settingsProvider).wordLevel, round: widget.round);
  late final List<String> _choices = jobChoices(_puzzle, _today, round: widget.round);
  String? _note;
  String? _wrong;
  WordJobReward? _reward;

  bool get _mill => widget.kind == WordJobKind.mill;

  List<String> get _found => ref.read(wordJobsProvider)?.pickedToday(widget.kind, _today, round: widget.round) ?? const [];

  void _pick(String w) {
    if (_found.contains(w) || _reward != null) return;
    if (_puzzle.right.contains(w)) {
      playSfx(context, Sfx.clack);
      ref.read(wordJobsProvider.notifier).pick(widget.kind, w, _today, round: widget.round);
      setState(() {
        _wrong = null;
        _note = jobRightNote(widget.kind, _puzzle.base, w);
      });
      if (_found.length >= kJobPicks) {
        final r = widget.onDone();
        playSfx(context, Sfx.reward);
        setState(() => _reward = r);
      }
    } else {
      setState(() {
        _wrong = w;
        _note = jobWrongNote(widget.kind, _puzzle.base, w);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(wordJobsProvider);
    final found = _found, reward = _reward;
    final done = reward != null || found.length >= kJobPicks;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          SizedBox(
            width: 52,
            height: 52,
            child: BuildingPicture(widget.kind.building,
                fallback: Icon(jobIcon(widget.kind), color: WColors.ink, size: 28)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
                header: true,
                child: Text(
                    widget.who == null
                        ? jobTitle(widget.kind)
                        : '${widget.who} at ${jobTitle(widget.kind).toLowerCase()}',
                    style: WText.heading)),
          ),
          Text('${found.length} of $kJobPicks', style: WText.bodyBold),
        ]),
        const SizedBox(height: WSize.gap2),
        Text(done ? jobDoneLine(widget.kind) : jobAsk(widget.kind, _puzzle.base), style: WText.body),
        if (_puzzle.base.isNotEmpty) ...[
          const SizedBox(height: WSize.gap3),
          Center(
            child: FittedBox(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final l in _puzzle.base.split(''))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: SizedBox(width: 42, height: 42, child: LetterTile(letter: l)),
                  ),
              ]),
            ),
          ),
        ],
        const SizedBox(height: WSize.gap3),
        // What has been made so far.
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < kJobPicks; i++)
              Container(
                key: ValueKey('job-made-$i'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: i < found.length ? WColors.leafTint : WColors.boardCell,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: i < found.length ? WColors.ink : WColors.muted, width: 2),
                ),
                child: Text(i < found.length ? jobWord(widget.kind, _puzzle, found[i]) : '?',
                    style: WText.bodyBold.copyWith(color: i < found.length ? WColors.ink : WColors.muted)),
              ),
          ],
        ),
        const SizedBox(height: WSize.gap3),
        if (!done)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final w in _choices)
                _Choice(
                  word: _mill ? '+ $w' : jobShown(widget.kind, w),
                  key: ValueKey('job-choice-$w'),
                  used: found.contains(w),
                  wrong: _wrong == w,
                  onTap: () => _pick(w),
                ),
            ],
          ),
        // Room for the note is kept from the start, so the choices never
        // move when it appears (a tap aimed at one would miss).
        if (!done) ...[
          const SizedBox(height: WSize.gap2),
          Stack(alignment: Alignment.center, children: [
            // Every note this card could show, unseen: the box is as tall
            // as the longest.
            for (final w in _choices)
              Opacity(
                opacity: 0,
                child: Text(
                    _puzzle.right.contains(w)
                        ? jobRightNote(widget.kind, _puzzle.base, w)
                        : jobWrongNote(widget.kind, _puzzle.base, w),
                    textAlign: TextAlign.center,
                    style: WText.bodyBold),
              ),
            if (_note != null)
              Text(_note!, key: const ValueKey('job-note'), textAlign: TextAlign.center, style: WText.bodyBold),
          ]),
        ],
        if (done) ...[
          Text(
            reward == null || reward.coins == 0
                ? 'Done for today. Come back tomorrow for more!'
                : '+${reward.coins} coins!${reward.heart ? ' ${widget.who} likes you a little more.' : ''}',
            key: const ValueKey('job-reward'),
            textAlign: TextAlign.center,
            style: WText.heading,
          ),
          const SizedBox(height: WSize.gap3),
          ChunkyButton(label: 'Hooray!', expand: true, onPressed: () => Navigator.of(context).pop()),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.word, required this.used, required this.wrong, required this.onTap});
  final String word;
  final bool used, wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: !used,
        label: word,
        child: GestureDetector(
          onTap: used ? null : onTap,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: 64, minHeight: 52),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: used
                    ? WColors.boardCell
                    : wrong
                        ? WColors.coralTint
                        : WColors.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: used ? WColors.muted : WColors.ink, width: used ? 2 : WSize.outline),
                boxShadow: used ? null : wLip(WSize.lipSmall),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(word, style: WText.buttonBig.copyWith(color: used ? WColors.muted : WColors.ink)),
              ),
            ),
          ),
        ),
      );
}
