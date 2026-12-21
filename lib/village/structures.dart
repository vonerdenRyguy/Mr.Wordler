import 'package:flutter/painting.dart' show Color;

import '../game/word_runs.dart';
import 'magic_word.dart';

// One structure currently built on the board: a magic word's footprint
// plus which structure it is. Purely derived from the current board state
// -- if the word's letters get moved away, the structure disappears next
// recompute. Village view is a rendering of the same grid data, not a
// separate data model; there's no persisted "structures list".
class BoardStructure {
  final MagicWordDef def;
  final Set<int> positions;
  // The footprint in reading order, and which way the word runs.
  final List<int> ordered;
  final bool across;

  BoardStructure({required this.def, required this.positions, List<int>? ordered, this.across = true})
      : ordered = ordered ?? (positions.toList()..sort());

  /// The footprint cell nearest the middle of the word.
  int get middle => ordered[(ordered.length - 1) ~/ 2];
}

/// Board index -> its building's color, for the stripe on Words view
/// tiles that belong to a built magic word.
Map<int, Color> buildingStripes(List<BoardStructure> structures) => {
      for (final structure in structures)
        for (final position in structure.positions) position: structure.def.color,
    };

/// One structure per magic-word run. Every copy of a word is its own run,
/// so two WELLs are two buildings. spec-22 E: a word builds only in its own
/// region, unless it is one of the [kept] buildings that stood before. A word
/// with a letter in a house ([houseCells]) is part of the house, not a
/// building (Ryan, 2026-12-21).
List<BoardStructure> computeStructures(List<WordRun> runs,
    {List<WordRun> kept = const [], Set<int> houseCells = const {}}) {
  final structures = <BoardStructure>[];
  for (final run in runs) {
    if (run.positions.any(houseCells.contains)) continue;
    final def = kept.contains(run) ? magicWordFor(run.word) : buildingAt(run.word, run.positions);
    if (def != null) {
      structures.add(BoardStructure(
        def: def,
        positions: run.positions.toSet(),
        ordered: run.positions,
        across: run.across,
      ));
    }
  }
  return structures;
}

/// The line to show when a letter in [placed] has just finished a building
/// word that can't build where it stands, or null. [built] are the buildings
/// standing now, so a kept one says nothing.
String? wrongRegionNote(List<WordRun> runs, Set<int> placed, List<BoardStructure> built,
    {Set<int> houseCells = const {}}) {
  for (final run in runs) {
    if (!run.positions.any(placed.contains)) continue;
    final def = magicWordFor(run.word);
    if (def == null) continue;
    if (built.any((b) => b.def.word == def.word && b.positions.containsAll(run.positions))) continue;
    return notBuiltLine(def, run.positions, houseCells);
  }
  return null;
}

/// Why a building word on the board isn't a building: it is part of a house,
/// or it is in the wrong region.
String notBuiltLine(MagicWordDef def, List<int> cells, Set<int> houseCells) =>
    cells.any(houseCells.contains) ? houseLine(def) : wrongRegionLine(def);

/// "This DOCK is part of a house. Spell DOCK on its own to build it."
String houseLine(MagicWordDef def) =>
    'This ${def.word} is part of a house. Spell ${def.word} on its own to build it.';

/// "GARDEN is a Meadow building. Spell it in the Meadow to build it."
String wrongRegionLine(MagicWordDef def) =>
    '${def.word} is ${regionBuildingName(def.band)}. Spell it ${whereToBuild(def.band)} to build it.';
