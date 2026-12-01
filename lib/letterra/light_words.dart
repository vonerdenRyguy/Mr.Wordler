import '../settings/word_level.dart';

// spec-19: words about light, which light a pane of the Great Lantern. Every
// one is in the game's word list (a test checks).

/// The short ones come first: they are what Sprouts and Explorers are shown.
const List<String> kLightWords = [
  'SUN', 'DAY', 'LIT', 'RAY', 'GLOW', 'LAMP', 'STAR', 'BEAM', 'FIRE', 'DAWN', 'MOON', //
  'SPARK', 'SHINE', 'FLAME', 'TORCH', 'LIGHT', 'GLEAM', 'GLINT', 'BLAZE', 'FLASH', 'FLARE', 'GLARE', 'EMBER', 'SUNNY',
  'CANDLE', 'BRIGHT', 'BEACON', 'SUNSET', 'LANTERN', 'TWINKLE', 'SPARKLE', 'GLITTER', 'SHIMMER', 'GLIMMER', 'FLICKER',
  'SUNRISE', 'SUNBEAM', 'DAYLIGHT', 'SUNLIGHT', 'MOONLIGHT', 'STARLIGHT',
];

final Set<String> _all = kLightWords.toSet();

/// Whether [word] is a word about light (one S on the end counts too).
bool isLightWord(String word) {
  final w = word.toUpperCase();
  return _all.contains(w) || (w.endsWith('S') && _all.contains(w.substring(0, w.length - 1)));
}

/// Some light words to suggest: short ones for Sprouts and Explorers.
List<String> lightIdeas(WordLevel level) => level == WordLevel.sprout || level == WordLevel.explorer
    ? const ['SUN', 'DAY', 'GLOW', 'LAMP', 'STAR', 'FIRE', 'MOON']
    : const ['SUN', 'GLOW', 'LAMP', 'STAR', 'SPARK', 'SHINE', 'CANDLE', 'SUNRISE'];
