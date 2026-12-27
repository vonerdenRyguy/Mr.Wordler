import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

// Pick your word level (spec-06): the size of your Daily puzzle and of the
// words villagers wish for. Opened from Settings, right after the welcome
// story for a new player ([firstTime]), and before a new player's first
// Daily. Each player on the phone has their own level. Pops with true when
// a level was saved.
class WordLevelScreen extends ConsumerStatefulWidget {
  const WordLevelScreen({super.key, this.firstTime = false});

  /// A new player: a friendlier title and a note that this is their own.
  final bool firstTime;

  /// What the level changes, said on the screen.
  static const intro = 'Your word level sets the size of your Daily puzzle and the words your villagers wish for. '
      'It is not a test, and you can change it any time in Settings.';
  static const firstIntro = 'How big should your words be? You can change it any time in Settings.';
  static const ownLevel = 'Everyone on this phone has their own level.';

  @override
  ConsumerState<WordLevelScreen> createState() => _WordLevelScreenState();
}

class _WordLevelScreenState extends ConsumerState<WordLevelScreen> {
  // Nothing is picked for a new player: the biggest level isn't a default.
  late WordLevel? _picked = ref.read(settingsProvider).chosenWordLevel ??
      (widget.firstTime ? null : ref.read(settingsProvider).wordLevel);

  Future<void> _use() async {
    final picked = _picked;
    if (picked == null) return;
    await ref.read(settingsProvider.notifier).setWordLevel(picked);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return WordlerScaffold(
      title: widget.firstTime ? 'Pick your word level' : 'Your word level',
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(WSize.screenPadding),
              children: [
                Text(widget.firstTime ? WordLevelScreen.firstIntro : WordLevelScreen.intro,
                    key: const ValueKey('level-intro'), style: WText.body),
                if (!widget.firstTime) ...const [
                  SizedBox(height: WSize.gap1),
                  Text(WordLevelScreen.ownLevel, style: WText.bodyBold),
                ],
                const SizedBox(height: WSize.gap3),
                for (final level in WordLevel.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: WSize.gap3),
                    child: _LevelCard(
                      level: level,
                      firstTime: widget.firstTime,
                      selected: level == _picked,
                      onTap: () => setState(() => _picked = level),
                    ),
                  ),
                const Text('Every level earns the same coins.', style: WText.label, textAlign: TextAlign.center),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, WSize.screenPadding),
              child: ChunkyButton(
                label: _picked == null ? 'Tap a level' : 'Use ${_picked!.info.name}',
                size: ChunkySize.big,
                expand: true,
                onPressed: _picked == null ? null : _use,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.level, required this.firstTime, required this.selected, required this.onTap});

  final WordLevel level;

  /// Someone new only needs to know how long the words are.
  final bool firstTime;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final info = level.info;
    final example = switch (level) {
      WordLevel.sprout => 'Short words, like CAT.',
      WordLevel.explorer => 'Medium words, like TIGER.',
      WordLevel.wordsmith => 'Long words, like PENGUIN.',
    };
    return Semantics(
      button: true,
      selected: selected,
      label: firstTime
          ? '${info.name}. $example ${info.goodFor}.'
          : '${info.name}. ${info.howItPlays} ${info.summary} ${info.goodFor}.',
      excludeSemantics: true,
      child: ChunkyCard(
        color: selected ? WColors.sunTint : WColors.card,
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(width: 48, height: 48, child: LetterTile(letter: info.name[0], faceColor: info.color)),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(info.name, style: WText.heading.copyWith(fontSize: 22))),
                      if (selected) ...[
                        const SizedBox(width: WSize.gap2),
                        const Icon(Icons.check_circle, color: WColors.grass, size: 22),
                      ],
                    ],
                  ),
                  Text(firstTime ? example : info.howItPlays, style: WText.bodyBold.copyWith(fontSize: firstTime ? 17 : 15)),
                  if (!firstTime) Text(info.summary, style: WText.body.copyWith(fontSize: 15)),
                  Text(info.goodFor, style: WText.label),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
