import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../villagers/word_jobs.dart';

// The Mill's and the Dock's word jobs (spec-43), in a sheet from the building.
// Three of the six picks fit; a wrong one only says why, and costs nothing.

/// What a finished job gave.
typedef WordJobReward = ({int coins, bool heart});

String jobTitle(WordJobKind k) => switch (k) {
      WordJobKind.mill => 'The Mill',
      WordJobKind.dock => 'The Dock',
    };

/// What each building's job is, for its card, the Journey and the welcome.
String jobLine(WordJobKind k) => switch (k) {
      WordJobKind.mill => 'Join two words into one, like SUN + FLOWER.',
      WordJobKind.dock => 'Tie up the boats whose words rhyme.',
    };

class WordJobCard extends ConsumerStatefulWidget {
  const WordJobCard({super.key, required this.kind, required this.who, required this.onDone, this.now = DateTime.now});
  final WordJobKind kind;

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
  late final JobPuzzle _puzzle = jobPuzzleFor(widget.kind, _today, ref.read(settingsProvider).wordLevel);
  late final List<String> _choices = jobChoices(_puzzle, _today);
  String? _note;
  String? _wrong;
  WordJobReward? _reward;

  bool get _mill => widget.kind == WordJobKind.mill;

  List<String> get _found => ref.read(wordJobsProvider)?.pickedToday(widget.kind, _today) ?? const [];

  String get _ask {
    final b = _puzzle.base;
    return _mill
        ? 'The mill joins two words into one. Which ones make a new word after $b?'
        : 'Three boats can tie up here. Which words rhyme with $b?';
  }

  void _pick(String w) {
    if (_found.contains(w) || _reward != null) return;
    if (_puzzle.right.contains(w)) {
      playSfx(context, Sfx.clack);
      ref.read(wordJobsProvider.notifier).pick(widget.kind, w, _today);
      setState(() {
        _wrong = null;
        _note = _mill ? '${_puzzle.base} + $w = ${_puzzle.base}$w' : '$w rhymes with ${_puzzle.base}!';
      });
      if (_found.length >= kJobPicks) {
        final r = widget.onDone();
        playSfx(context, Sfx.reward);
        setState(() => _reward = r);
      }
    } else {
      setState(() {
        _wrong = w;
        _note = _mill
            ? '${_puzzle.base}$w isn\'t a word. Try another!'
            : '$w doesn\'t rhyme with ${_puzzle.base}. Say them both out loud.';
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
          Icon(_mill ? Icons.settings : Icons.anchor, color: WColors.ink, size: 28),
          const SizedBox(width: 10),
          Expanded(
            child: Semantics(
                header: true,
                child: Text(widget.who == null ? jobTitle(widget.kind) : '${widget.who} at ${jobTitle(widget.kind).toLowerCase()}',
                    style: WText.heading)),
          ),
          Text('${found.length} of $kJobPicks', style: WText.bodyBold),
        ]),
        const SizedBox(height: WSize.gap2),
        Text(done ? (_mill ? 'The mill is turning!' : 'All the boats are tied up!') : _ask, style: WText.body),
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
                  word: _mill ? '+ $w' : w,
                  key: ValueKey('job-choice-$w'),
                  used: found.contains(w),
                  wrong: _wrong == w,
                  onTap: () => _pick(w),
                ),
            ],
          ),
        if (_note != null && !done) ...[
          const SizedBox(height: WSize.gap2),
          Text(_note!, key: const ValueKey('job-note'), textAlign: TextAlign.center, style: WText.bodyBold),
        ],
        if (done) ...[
          Text(
            reward == null || reward.coins == 0
                ? 'Done for today. Come back tomorrow for more!'
                : '+${reward.coins} coins${reward.heart ? ' and a heart from ${widget.who}' : ''}!',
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
