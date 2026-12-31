import 'dart:math';

import 'package:flutter/material.dart';

import '../fair/fair_homes.dart' show fairGameAt;
import '../game/letter_tile.dart';
import '../game/word_runs.dart';
import '../letterra/planet.dart' show Band;
import '../letterra/town_layer.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import 'magic_word.dart';
import 'structures.dart' show notBuiltLine;
import '../ui/sheet_bars.dart';

// How many of `word`'s letters (two A's needed means two A's in hand) are in
// the player's rack: "3 of 4 letters needed" on a building's card.
int lettersTowardWord(String word, List<String?> rackCells) {
  final rackCounts = <String, int>{};
  for (final c in rackCells) {
    if (c != null) rackCounts[c] = (rackCounts[c] ?? 0) + 1;
  }
  final needed = <String, int>{};
  for (final ch in word.split('')) {
    needed[ch] = (needed[ch] ?? 0) + 1;
  }
  var have = 0;
  needed.forEach((letter, count) {
    have += count < (rackCounts[letter] ?? 0) ? count : (rackCounts[letter] ?? 0);
  });
  return have;
}

// The cards that open when you tap something on the planet's streets, plus the
// "Build your first building" helper. All are plain widgets; the screen
// decides what they do.

typedef DefinitionLoader = Future<String?> Function(String word);

Future<T?> showVillageSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => SheetBars(child: _SheetFrame(child: child)),
  );
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      // A long one scrolls, clear of the clock at the top.
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .88),
      decoration: const BoxDecoration(
        color: WColors.card,
        border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
        borderRadius: BorderRadius.vertical(top: Radius.circular(WSize.radiusHero)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 12, WSize.screenPadding, WSize.screenPadding),
          child: child,
        ),
      ),
    );
  }
}

/// The top line of a card: what it is about, and the close button.
class _CardTop extends StatelessWidget {
  const _CardTop(this.title);

  final Widget title;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Expanded(child: title), const _CloseButton()],
      );
}

class _CloseButton extends StatelessWidget {
  const _CloseButton();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: ChunkyIconButton(icon: Icons.close, tooltip: 'Close', onPressed: () => Navigator.of(context).pop()),
    );
  }
}

/// "WELL means ..." with loading and offline text.
class _MeaningBox extends StatelessWidget {
  const _MeaningBox({required this.word, required this.loadDefinition});

  final String word;
  final DefinitionLoader loadDefinition;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: WColors.paper,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$word means', style: WText.label),
          const SizedBox(height: 4),
          FutureBuilder<String?>(
            // Keyed by word so switching words in the card reloads it.
            key: ValueKey(word),
            future: loadDefinition(word),
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return Text('Looking it up...', style: WText.body.copyWith(color: WColors.muted));
              }
              final definition = snapshot.data;
              if (definition == null || definition.isEmpty) {
                return Text("We'll look this up next time you're online.",
                    style: WText.body.copyWith(color: WColors.muted));
              }
              return Text(definition, style: WText.body);
            },
          ),
        ],
      ),
    );
  }
}

/// What a building card's ability button does, if it has one.
class BuildingAbility {
  const BuildingAbility(this.label, this.onPressed);

  final String label;
  // Null = shown disabled.
  final VoidCallback? onPressed;
}

class BuildingCard extends StatelessWidget {
  const BuildingCard({
    super.key,
    required this.def,
    required this.cardImagePath,
    required this.loadDefinition,
    this.onShowInWords,
    this.ability,
  });

  final MagicWordDef def;
  final String? cardImagePath;
  final DefinitionLoader loadDefinition;
  /// Null when only looking (another player's village): no Build here.
  final VoidCallback? onShowInWords;
  final BuildingAbility? ability;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: const Color(0xFFCFE9F7),
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(4),
                // Just as it stands on the planet.
                child: BuildingPicture(
                  def.word,
                  fallback: cardImagePath == null
                      ? Icon(def.icon, size: 48, color: WColors.ink)
                      : Image.asset(cardImagePath!, fit: BoxFit.contain, excludeFromSemantics: true),
                ),
              ),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(def.displayName, style: WText.heading)),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: def.hasAbility || fairGameAt(def.word) != null ? WColors.sun : WColors.boardCell,
                      border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(def.hasAbility || fairGameAt(def.word) != null ? 'Ability' : 'Decor', style: WText.label.copyWith(color: WColors.ink)),
                  ),
                  const SizedBox(height: 6),
                  Text(def.description, style: WText.body),
                  const SizedBox(height: 4),
                  Text('Builds ${whereToBuild(def.band)}', style: WText.label),
                  if (fairGameAt(def.word) case final game?) ...[
                    const SizedBox(height: 4),
                    Text(game.cardLine, key: const ValueKey('card-fair-home'), style: WText.label),
                  ],
                ],
              ),
            ),
            const _CloseButton(),
          ],
        ),
        const SizedBox(height: WSize.gap3),
        _MeaningBox(word: def.word, loadDefinition: loadDefinition),
        if (onShowInWords != null || ability != null) ...[
          const SizedBox(height: WSize.gap3),
          Row(
            children: [
              if (onShowInWords != null)
                Expanded(
                  child: ChunkyButton(
                    label: 'Build here',
                    kind: ChunkyKind.secondary,
                    expand: true,
                    onPressed: onShowInWords,
                  ),
                ),
              if (onShowInWords != null && ability != null) const SizedBox(width: WSize.gap3),
              if (ability != null)
                Expanded(
                  child: ChunkyButton(label: ability!.label, expand: true, onPressed: ability!.onPressed),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// A word as small path-style tiles.
class PathWordTiles extends StatelessWidget {
  const PathWordTiles({super.key, required this.word, this.have});

  final String word;
  // For the helper: which letters you have (solid) vs. still need
  // (dashed). Null = all solid.
  final List<bool>? have;

  @override
  Widget build(BuildContext context) {
    final letters = word.split('');
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (int i = 0; i < letters.length; i++)
          _PathTile(letter: letters[i], missing: have != null && !have![i]),
      ],
    );
  }
}

class _PathTile extends StatelessWidget {
  const _PathTile({required this.letter, required this.missing});

  final String letter;
  final bool missing;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      letter,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontFamily: WFonts.display,
        fontSize: 22,
        color: missing ? WColors.muted : const Color(0xFF4A3A2C),
      ),
    );
    if (missing) {
      return CustomPaint(
        foregroundPainter: _DashedRRectPainter(),
        child: SizedBox(width: 40, height: 40, child: Center(child: text)),
      );
    }
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFD9CBB0),
        border: Border.all(color: const Color(0xFF6B5A48), width: 1.5),
        borderRadius: BorderRadius.circular(8),
        boxShadow: wLip(3, color: const Color(0xFF8F8068)),
      ),
      child: text,
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = WColors.muted
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)));
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, min(d + 5, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRectPainter oldDelegate) => false;
}

/// The card for an ordinary word. [runs] is every word through the tapped
/// letter, across first; with two, an "Also: X" chip switches between them.
class WordCard extends StatefulWidget {
  const WordCard({
    super.key,
    required this.runs,
    required this.loadDefinition,
    this.onShowInWords,
    this.onWordChanged,
    this.houseCells = const {},
  });

  final List<WordRun> runs;

  /// Letters that hold up a house: a building word there is part of it.
  final Set<int> houseCells;
  final DefinitionLoader loadDefinition;
  /// Null when only looking (another player's village).
  final ValueChanged<WordRun>? onShowInWords;
  final ValueChanged<WordRun>? onWordChanged;

  @override
  State<WordCard> createState() => _WordCardState();
}

class _WordCardState extends State<WordCard> {
  int _current = 0;

  @override
  Widget build(BuildContext context) {
    final run = widget.runs[_current];
    final other = widget.runs.length > 1 ? widget.runs[1 - _current] : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CardTop(Semantics(label: run.word, child: PathWordTiles(word: run.word))),
        if (other != null) ...[
          const SizedBox(height: WSize.gap2),
          Align(
            alignment: Alignment.centerLeft,
            child: ChunkyButton(
              label: 'Also: ${other.word}',
              kind: ChunkyKind.secondary,
              size: ChunkySize.small,
              onPressed: () {
                setState(() => _current = 1 - _current);
                widget.onWordChanged?.call(widget.runs[_current]);
              },
            ),
          ),
        ],
        const SizedBox(height: WSize.gap3),
        _MeaningBox(word: run.word, loadDefinition: widget.loadDefinition),
        const SizedBox(height: WSize.gap2),
        if (magicWordFor(run.word) case final def?)
          // spec-22 E: a building word in the wrong region, or in a house.
          Text(
            notBuiltLine(def, run.positions, widget.houseCells),
            key: const ValueKey('wrong-region'),
            style: WText.bodyBold,
          )
        else
          Text(
              widget.onShowInWords == null
                  ? 'A path. Only building words become buildings.'
                  : 'A path in your village. Only building words become buildings.',
              style: WText.body.copyWith(color: WColors.muted)),
        if (widget.onShowInWords case final show?) ...[
          const SizedBox(height: WSize.gap3),
          ChunkyButton(
            label: 'Build here',
            kind: ChunkyKind.secondary,
            expand: true,
            onPressed: () => show(run),
          ),
        ],
      ],
    );
  }
}

/// Just a word and what it means (the Journal's "What it means" link).
class MeaningCard extends StatelessWidget {
  const MeaningCard({super.key, required this.word, required this.loadDefinition});

  final String word;
  final DefinitionLoader loadDefinition;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CardTop(PathWordTiles(word: word)),
        const SizedBox(height: WSize.gap3),
        _MeaningBox(word: word, loadDefinition: loadDefinition),
      ],
    );
  }
}

/// The Word of the day sheet on Home: the word as tiles, its meaning, and
/// what spelling it in the village earns.
class WordOfDayCard extends StatelessWidget {
  const WordOfDayCard({
    super.key,
    required this.word,
    required this.meaning,
    required this.claimed,
    required this.coins,
    required this.onVisit,
  });

  final String word;
  final String meaning;
  final bool claimed;
  final int coins;
  final VoidCallback onVisit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CardTop(Text('Word of the day', style: WText.heading)),
        const SizedBox(height: WSize.gap2),
        Semantics(
          label: word,
          excludeSemantics: true,
          child: Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final letter in word.split('')) SizedBox(width: 40, height: 40, child: LetterTile(letter: letter)),
            ],
          ),
        ),
        const SizedBox(height: WSize.gap3),
        Text(meaning, style: WText.body),
        const SizedBox(height: WSize.gap2),
        Text(
          claimed ? 'You spelled it today. +$coins coins earned.' : 'Spell it in your village today for +$coins coins.',
          style: WText.bodyBold.copyWith(fontSize: 16, color: claimed ? WColors.grass : WColors.ink),
        ),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Visit your village', expand: true, onPressed: onVisit),
      ],
    );
  }
}

/// A waiting shore (spec-22 C): a harbor nobody in the family lives at yet.
class RoomForFamilyCard extends StatelessWidget {
  const RoomForFamilyCard({super.key, required this.onInvite});

  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CardTop(Semantics(header: true, child: Text('Room for family', style: WText.heading))),
        const SizedBox(height: WSize.gap2),
        const Text(
          'This harbor is waiting. When someone in your family joins, their village starts here.',
          style: WText.body,
        ),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Invite family', icon: Icons.group_add, expand: true, onPressed: onInvite),
      ],
    );
  }
}

/// Someone in the family whose village has no words yet.
class JustMovedInCard extends StatelessWidget {
  const JustMovedInCard({super.key, required this.name, required this.onHello});

  final String name;
  final VoidCallback onHello;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _CardTop(Semantics(header: true, child: Text('$name just moved in!', style: WText.heading))),
        const SizedBox(height: WSize.gap2),
        const Text("They haven't built anything yet. After their first word, you can visit.", style: WText.body),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Say hello', expand: true, onPressed: onHello),
      ],
    );
  }
}

class NotAWordCard extends StatelessWidget {
  /// The misspelled run this letter is in ("AQ"), if any.
  const NotAWordCard({super.key, this.run, this.offStar = false, this.apart, this.canMove = false});
  final String? run;

  /// Offers "Move this letter", which closes the card with true.
  final bool canMove;

  /// A real word that doesn't touch the rest of the village ("MAIM").
  final String? apart;

  /// A real word that isn't on a new village's gold star.
  final bool offStar;

  @override
  Widget build(BuildContext context) {
    final words = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              if (apart != null && run == null) ...[
                TextSpan(text: '$apart needs to join your village. ', style: WText.bodyBold),
                TextSpan(
                    text: 'Every word must touch your other words. Spell a word that links $apart to them, '
                        'and it counts.',
                    style: WText.body),
              ] else if (run != null) ...[
                TextSpan(text: "$run isn't a word yet. ", style: WText.bodyBold),
                TextSpan(
                    text: 'Change a letter or move one away, and the words around it count again.',
                    style: WText.body),
              ] else if (offStar) ...[
                TextSpan(text: 'Start your first word on the gold star. ', style: WText.bodyBold),
                TextSpan(text: 'Cover the star with one of its letters and it counts.', style: WText.body),
              ] else ...[
                TextSpan(text: 'Not a word yet: ', style: WText.bodyBold),
                TextSpan(text: "this letter isn't part of a word on its own.", style: WText.body),
              ],
            ]),
          ),
        ),
        const _CloseButton(),
      ],
    );
    if (!canMove) return words;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        words,
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Move this letter', expand: true, onPressed: () => Navigator.of(context).pop(true)),
      ],
    );
  }
}

/// The magic word closest to being built from the letters you have (rack
/// plus board), ties broken by catalog order, and which of its letters you
/// have.
///
/// Only the Sunny Shore's (HUT, DOCK, BOAT, SHELL): every village starts on
/// the Shore and a building word builds only in its own region (Sprint 1;
/// it used to offer the Meadow's too, so a new player was sent after
/// GARDEN). "Closest" is fewest letters still missing, so a long word with
/// more letters in hand doesn't beat a short one that is nearly there.
({MagicWordDef def, int have, List<bool> haveEach}) closestBuilding(List<String?> rack, List<String?> board) {
  final letters = [...rack, ...board];
  final near = buildingsOf(Band.sunnyShore);
  MagicWordDef best = near.first;
  var bestHave = -1;
  var bestMissing = 1 << 30;
  for (final def in near) {
    final have = lettersTowardWord(def.word, letters);
    final missing = def.word.length - have;
    if (missing < bestMissing) {
      best = def;
      bestHave = have;
      bestMissing = missing;
    }
  }
  final counts = <String, int>{};
  for (final l in letters) {
    if (l != null) counts[l] = (counts[l] ?? 0) + 1;
  }
  final haveEach = <bool>[];
  for (final ch in best.word.split('')) {
    final left = counts[ch] ?? 0;
    haveEach.add(left > 0);
    if (left > 0) counts[ch] = left - 1;
  }
  return (def: best, have: bestHave, haveEach: haveEach);
}

/// "Build your first building": shown on the planet and in Words until there is one.
class FirstBuildingHelper extends StatelessWidget {
  const FirstBuildingHelper({
    super.key,
    required this.def,
    required this.have,
    required this.haveEach,
    required this.spritePath,
    required this.onGoToWords,
  });

  final MagicWordDef def;
  final int have;
  final List<bool> haveEach;
  final String? spritePath;
  final VoidCallback onGoToWords;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: WSize.lip),
      decoration: BoxDecoration(
        color: WColors.card,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusCard),
        boxShadow: wLip(WSize.lip),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              SizedBox(
                width: 64,
                height: 64,
                child: spritePath == null
                    ? Icon(def.icon, size: 40, color: WColors.ink)
                    : Image.asset(spritePath!, fit: BoxFit.contain, excludeFromSemantics: true),
              ),
              const SizedBox(width: WSize.gap3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Build your first building', style: WText.heading.copyWith(fontSize: 21)),
                    const SizedBox(height: 4),
                    PathWordTiles(word: def.word, have: haveEach),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text('You have $have of ${def.word.length} letters for ${def.word}', style: WText.bodyBold.copyWith(fontSize: 15)),
          Text('+10 coins for every new building', style: WText.label),
          const SizedBox(height: WSize.gap2),
          ChunkyButton(label: 'Go to Words', expand: true, onPressed: onGoToWords),
        ],
      ),
    );
  }
}
