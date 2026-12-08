import 'package:flutter/material.dart';

import '../online/family_online_models.dart' show kWordGuessesPerDay;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';

// The family word is a shared guessing game (spec-38): each person has two
// guesses a day, a single letter or the whole word. A right letter fills the
// slots for everyone; a wrong one is listed as missed. This is the part of
// the screen where you guess, shared by the one-phone and online screens.

class WordGuessPanel extends StatefulWidget {
  const WordGuessPanel({
    super.key,
    required this.found,
    required this.missed,
    required this.guessesLeft,
    required this.onLetter,
    required this.onWord,
    this.who,
  });

  /// Letters that are in the word and already showing.
  final Set<String> found;

  /// Letters that are not in the word.
  final List<String> missed;
  final int guessesLeft;
  final ValueChanged<String> onLetter;
  final VoidCallback onWord;

  /// Whose guesses these are, when the phone is shared ("Mia"); null for "You".
  final String? who;

  @override
  State<WordGuessPanel> createState() => _WordGuessPanelState();
}

class _WordGuessPanelState extends State<WordGuessPanel> {
  String? _picked;

  static const _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  @override
  Widget build(BuildContext context) {
    final out = widget.guessesLeft <= 0;
    final subject = widget.who ?? 'You';
    final left = widget.guessesLeft;
    return ChunkyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            out
                ? '$subject ${widget.who == null ? 'have' : 'has'} used both guesses today.'
                : '$subject ${widget.who == null ? 'have' : 'has'} $left of $kWordGuessesPerDay guesses left today.',
            style: WText.bodyBold,
          ),
          const SizedBox(height: WSize.gap2),
          Text(
            widget.missed.isEmpty ? 'No wrong letters yet.' : 'Not in the word: ${widget.missed.join(' ')}',
            style: WText.label,
          ),
          const SizedBox(height: WSize.gap2),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final l in _letters.split(''))
                _Key(
                  letter: l,
                  state: widget.found.contains(l)
                      ? _KeyState.right
                      : widget.missed.contains(l)
                          ? _KeyState.wrong
                          : _picked == l
                              ? _KeyState.picked
                              : _KeyState.open,
                  enabled: !out && !widget.found.contains(l) && !widget.missed.contains(l),
                  onTap: () => setState(() => _picked = l),
                ),
            ],
          ),
          const SizedBox(height: WSize.gap3),
          ChunkyButton(
            label: _picked == null ? 'Pick a letter' : 'Guess the letter $_picked',
            size: ChunkySize.big,
            expand: true,
            onPressed: out || _picked == null
                ? null
                : () {
                    final l = _picked!;
                    setState(() => _picked = null);
                    widget.onLetter(l);
                  },
          ),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(
            label: 'We know it! Guess the word',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: out ? null : widget.onWord,
          ),
        ],
      ),
    );
  }
}

enum _KeyState { open, picked, right, wrong }

class _Key extends StatelessWidget {
  const _Key({required this.letter, required this.state, required this.enabled, required this.onTap});

  final String letter;
  final _KeyState state;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (fill, text) = switch (state) {
      _KeyState.right => (WColors.leaf, WColors.ink),
      _KeyState.wrong => (WColors.paper, WColors.muted),
      _KeyState.picked => (WColors.sun, WColors.ink),
      _KeyState.open => (WColors.card, WColors.ink),
    };
    return Semantics(
      button: true,
      enabled: enabled,
      label: switch (state) {
        _KeyState.right => 'Letter $letter, in the word',
        _KeyState.wrong => 'Letter $letter, not in the word',
        _ => 'Letter $letter',
      },
      excludeSemantics: true,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          width: 42,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: WColors.ink, width: 2),
          ),
          child: Text(
            letter,
            style: WText.button.copyWith(
              color: text,
              decoration: state == _KeyState.wrong ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
      ),
    );
  }
}
