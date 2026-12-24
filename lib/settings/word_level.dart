import 'package:flutter/painting.dart';

import '../ui/tokens.dart';

// Word levels (spec-06): which staircase of Daily puzzles the player has
// (daily_steps.dart). Picked by
// the player (never worked out from an age) and changeable any time in
// Settings. Every level earns the same coins.
enum WordLevel { sprout, explorer, wordsmith }

class WordLevelInfo {
  const WordLevelInfo({
    required this.name,
    required this.goodFor,
    required this.summary,
    required this.howItPlays,
    required this.color,
  });

  final String name;
  final String goodFor;
  final String summary;

  /// One line on how this level plays, for the level picker.
  final String howItPlays;

  final Color color;
}

extension WordLevelDetails on WordLevel {
  WordLevelInfo get info => switch (this) {
        WordLevel.sprout => const WordLevelInfo(
            name: 'Sprout',
            goodFor: 'Good for about 5 to 7',
            summary: 'Find the hidden word. No clock.',
            howItPlays: 'Short words, with the meaning shown.',
            color: WColors.leaf,
          ),
        WordLevel.explorer => const WordLevelInfo(
            name: 'Explorer',
            goodFor: 'Good for about 8 to 12',
            summary: '5 clues and no clock.',
            howItPlays: 'Medium words and a few more clues.',
            color: WColors.sky,
          ),
        WordLevel.wordsmith => const WordLevelInfo(
            name: 'Wordsmith',
            goodFor: 'Good for about 13 and up',
            summary: '3 clues, with a clock after the first step.',
            howItPlays: 'Longer words. Use every letter, with 3 clues to help.',
            color: WColors.sun,
          ),
      };
}

/// The level saved under [name], or null for anything unknown. (Builder, a
/// fourth level until 2026-12-20, is now part of Wordsmith.)
WordLevel? wordLevelFromName(String? name) {
  if (name == 'builder') return WordLevel.wordsmith;
  for (final level in WordLevel.values) {
    if (level.name == name) return level;
  }
  return null;
}
