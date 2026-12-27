import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vector_math/vector_math_64.dart' show Quad, Vector3;

import '../dictionary/definition_service.dart';
import 'board_grid.dart';
import 'board_scene.dart';
import 'board_turn.dart';
import 'grid_config.dart';
import 'grid_providers.dart';
import 'held_tile.dart';
import 'letter_tile.dart';
import 'tile_location.dart';
import 'word_landing.dart';
import 'word_landing_banner.dart';
import '../settings/settings_controller.dart';
import '../ui/bob.dart' show ambientMotionProvider;
import '../village/bridge_transform.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';

// The (possibly rotated) Quad InteractiveViewer.builder reports isn't
// axis-aligned in general, but our board never rotates, so the bounding
// box of its four corners is exactly the visible rectangle in content
// coordinates. Used by GridBoardView's lazy path.
Rect axisAlignedBoundingBox(Quad quad) {
  double xMin = quad.point0.x, xMax = quad.point0.x;
  double yMin = quad.point0.y, yMax = quad.point0.y;
  for (final Vector3 point in [quad.point1, quad.point2, quad.point3]) {
    if (point.x < xMin) xMin = point.x;
    if (point.x > xMax) xMax = point.x;
    if (point.y < yMin) yMin = point.y;
    if (point.y > yMax) yMax = point.y;
  }
  return Rect.fromLTRB(xMin, yMin, xMax, yMax);
}

// Long-press a board tile that's part of a currently valid word to see a
// short definition. Fails silently (no dialog at all) if the word isn't
// valid right now, or no definition is available/cached and the device
// is offline -- this must never interrupt gameplay with an error.
Future<void> _showDefinitionIfAny(BuildContext context, WidgetRef ref, int boardIndex) async {
  final controller = ref.read(gridGameControllerProvider.notifier);
  final word = await controller.validWordAtBoardIndex(boardIndex);
  if (word == null) return;

  final definition = await ref.read(definitionServiceProvider).getDefinition(word);
  if (definition == null) return;
  if (!context.mounted) return;

  showWordlerDialog<void>(
    context,
    title: word,
    bodyText: definition,
    actions: [WordlerDialogAction('Close', () {})],
  );
}

/// A letter on the board that isn't yours to move (spec-19: a family
/// member's). [faded] marks one that has left but that your word still uses;
/// a tile may be dropped there.
class GuestLetter {
  const GuestLetter(this.letter, {required this.color, required this.label, this.faded = false});

  final String letter;
  final Color color;

  /// What a screen reader says for it.
  final String label;
  final bool faded;
}

// Board/rack color theme. Defaults are the 10x10 modes' token colors; a
// mode can pass its own (e.g. Infinite Estate's grass field) without
// affecting the others, since they all share this widget.
class GridTheme {
  final Color boardColor;
  final Color rackColor;
  final Color boardBorderColor;

  const GridTheme({
    this.boardColor = WColors.boardCell,
    this.rackColor = WColors.soilDeep,
    this.boardBorderColor = WColors.boardBed,
  });

  static const classic = GridTheme();
}

// One board cell or rack slot: a drag source/target holding the letter
// (if any) at `location`, drawn as a LetterTile that sizes itself to the
// slot, so it stays legible on a 10x10 phone board or a big tablet one.
class GridTileWidget extends ConsumerWidget {
  const GridTileWidget({
    super.key,
    required this.location,
    required this.isBoardStyle,
    this.theme = GridTheme.classic,
    this.isPinned = false,
    this.onTogglePin,
    this.stripe,
    this.cellOverlay,
    this.canDropAt,
    this.marker,
    this.loose = false,
    this.onLooseTap,
    this.guest,
    this.onGuestTap,
    this.paintSlot = true,
    this.onRefusedDrop,
    this.scene,
    this.onLetterTap,
  });

  /// The painted land and houses this square is part of (the village).
  final BoardScene? scene;

  /// A settled board letter was tapped.
  final ValueChanged<int>? onLetterTap;

  /// Sprint 1: a letter let go over a board square [canDropAt] refuses. It
  /// still goes back to the rack, but this is told which square, so the
  /// screen can say why (the sea, fog, someone's land...). Null keeps the
  /// old silent bounce.
  final ValueChanged<int>? onRefusedDrop;

  /// False when the board paints its own ground and grid under the squares
  /// ([BoardGridPainter]), so an empty board square draws nothing itself.
  final bool paintSlot;

  /// Someone else's letter on this square, shown while you have none there.
  final GuestLetter? guest;
  final ValueChanged<int>? onGuestTap;

  final TileLocation location;
  final bool isBoardStyle;
  final GridTheme theme;
  // Rack "pin" (Infinite Estate/Village only): a UI-only marker the
  // player toggles via long-press to remind themselves they're saving
  // this letter for something -- it doesn't affect gameplay at all.
  // onTogglePin null (the default, every other mode) disables the
  // gesture entirely rather than just no-op'ing it.
  final bool isPinned;
  final ValueChanged<int>? onTogglePin;
  // Building stripe color for this board cell, if it's part of one.
  final Color? stripe;
  // spec-15 explore: overlay color for fog/ring tinting. Null = no overlay.
  // Drawn as a semi-transparent layer on top of the cell content.
  final Color? cellOverlay;
  // spec-15 explore: when non-null, gates whether a drop is accepted here.
  // If the callback returns false the drop is silently refused (tile bounces
  // back). Only meaningful for board cells; rack cells ignore it.
  final bool Function(int boardIndex)? canDropAt;
  // spec-16: drawn over an empty cell, above the fog: a faint outline of a
  // special tile, or a villager standing there.
  final Widget? marker;
  // spec-17: this board letter isn't in a real word yet; tapping it calls
  // [onLooseTap] (the "Not a word yet" card).
  final bool loose;
  final ValueChanged<int>? onLooseTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final letter = ref.watch(gridGameControllerProvider.select((s) => s.letterAt(location)));
    final controller = ref.read(gridGameControllerProvider.notifier);
    final isBoard = location.zone == TileZone.board;
    // Only the tiles a landing actually involves rebuild (see fxFor).
    final fx = isBoard ? ref.watch(tileLandingProvider.select((l) => fxFor(l, location.index))) : null;
    final showPin = !isBoard && isPinned && letter != null;
    final held = letter != null && ref.watch(heldTileProvider.select((h) => h == location));
    // Holding a letter, a tap on a faded letter or a marker means the square.
    final holding = (guest != null || marker != null) && ref.watch(heldTileProvider.select((h) => h != null));

    final pointedAt = ref.watch(guideSpotProvider.select((s) => s == location));

    // The cell is just the slot; the letter is drawn by LetterTile inside.
    // Only asked while a letter is held over the square (it can be costly).
    bool refusedHere() => isBoard && canDropAt != null && !canDropAt!(location.index);
    BoxDecoration slotDecoration({required bool dropping}) {
      final radius = isBoardStyle ? BorderRadius.zero : BorderRadius.circular(8.0);
      if (dropping && refusedHere()) {
        // Held over a square that won't take it: it will go back to the rack.
        return BoxDecoration(
          color: WColors.coral.withOpacity(0.18),
          border: Border.all(color: WColors.coral, width: 3),
          borderRadius: radius,
        );
      }
      if (dropping) {
        return BoxDecoration(
          color: Colors.blue.shade50,
          border: Border.all(color: Colors.blue.shade700, width: 3),
          borderRadius: radius,
        );
      }
      if (isBoardStyle && !paintSlot) return const BoxDecoration();
      if (isBoardStyle) {
        return BoxDecoration(
          color: theme.boardColor,
          border: Border.all(color: theme.boardBorderColor.withOpacity(0.25), width: 0.5),
        );
      }
      return BoxDecoration(
        color: theme.rackColor,
        border: Border.all(color: Colors.black.withOpacity(0.2), width: 1),
        borderRadius: radius,
      );
    }

    Widget placed(Widget tile) => isBoardStyle ? Padding(padding: const EdgeInsets.all(2), child: tile) : tile;

    return _withOverlay(DragTarget<TileLocation>(
      builder: (context, candidateData, rejectedData) {
        final Widget content;
        if (letter != null) {
          content = Draggable<TileLocation>(
            data: location,
            // A tiny tick under the finger: you have it.
            onDragStarted: () {
              HapticFeedback.selectionClick();
              ref.read(heldTileProvider.notifier).letGo();
            },
            // A fixed, big tile under the finger, so it stays readable
            // even when the board is zoomed far out.
            dragAnchorStrategy: (draggable, context, position) => const Offset(28, 28),
            feedback: Material(
              color: Colors.transparent,
              child: Transform.scale(
                scale: 1.1,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [BoxShadow(blurRadius: 12, offset: const Offset(0, 6), color: Colors.black.withOpacity(0.3))],
                  ),
                  child: LetterTile(letter: letter),
                ),
              ),
            ),
            // A faint face shows where the tile came from.
            childWhenDragging: placed(LetterTile.ghost()),
            child: GestureDetector(
              // Tap a letter, then a square. In the village a letter on the
              // board opens its card instead.
              onTap: isBoard && loose && onLooseTap != null
                  ? () => onLooseTap!(location.index)
                  : isBoard && onLetterTap != null
                      ? () => onLetterTap!(location.index)
                      : () {
                          HapticFeedback.selectionClick();
                          ref.read(heldTileProvider.notifier).toggle(location);
                        },
              // Board tiles can be part of a placed word (long-press for a
              // definition); rack tiles can be pinned instead, if enabled.
              onLongPress: isBoard
                  ? () => _showDefinitionIfAny(context, ref, location.index)
                  : (onTogglePin != null ? () => onTogglePin!(location.index) : null),
              child: _HeldLook(
                held: held,
                child: placed(LetterTile(
                    letter: letter,
                    isBoard: isBoard,
                    isPinned: showPin,
                    fx: fx,
                    stripe: stripe,
                    loose: isBoard && loose,
                    soft: scene != null)),
              ),
            ),
          );
        } else if (guest case final guest?) {
          content = Semantics(
            button: onGuestTap != null,
            label: guest.label,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onGuestTap == null || (holding && guest.faded) ? null : () => onGuestTap!(location.index),
              child: Opacity(
                opacity: guest.faded ? 0.5 : 1,
                child: placed(LetterTile(letter: guest.letter, isBoard: isBoard, faceColor: guest.color, soft: scene != null)),
              ),
            ),
          );
        } else if (!isBoard) {
          // An empty rack slot takes the held letter back.
          content = GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () {
              final from = ref.read(heldTileProvider);
              if (from != null) controller.moveTile(from, location);
            },
            child: const SizedBox.expand(),
          );
        } else {
          content = const SizedBox.expand();
        }
        return Container(
          decoration: slotDecoration(dropping: candidateData.isNotEmpty),
          child: content,
        );
      },
      onWillAcceptWithDetails: (details) {
        // A bag letter and a rack letter trade places.
        final from = details.data.zone;
        if (location.zone == TileZone.bag) return from == TileZone.rack;
        if (location.zone == TileZone.rack && from == TileZone.bag) return true;
        if (ref.read(gridGameControllerProvider).letterAt(location) != null) return false;
        if (guest != null && !guest!.faded) return false;
        // spec-15: board cells behind solid fog refuse drops (taken, then
        // handed back with a word of why, when the screen can say it).
        if (isBoard && canDropAt != null && !canDropAt!(location.index)) return onRefusedDrop != null;
        return true;
      },
      onAcceptWithDetails: (details) {
        if (isBoard && canDropAt != null && !canDropAt!(location.index)) {
          onRefusedDrop?.call(location.index);
          return;
        }
        controller.moveTile(details.data, location);
      },
    ), holding: holding, pointedAt: pointedAt);
  }

  // Wraps [child] with an optional semi-transparent fog overlay. Called
  // by build() when cellOverlay is set.
  Widget _withOverlay(Widget child, {required bool holding, required bool pointedAt}) {
    if (cellOverlay == null && marker == null && !pointedAt) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (cellOverlay != null)
          IgnorePointer(
            child: ColoredBox(color: cellOverlay!),
          ),
        if (marker != null) IgnorePointer(ignoring: holding, child: marker!),
        if (pointedAt) const IgnorePointer(child: _PointRing()),
      ],
    );
  }
}

/// A gold ring that breathes round what to tap next.
class _PointRing extends ConsumerStatefulWidget {
  const _PointRing();

  @override
  ConsumerState<_PointRing> createState() => _PointRingState();
}

class _PointRingState extends ConsumerState<_PointRing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !_c.isAnimating) _c.repeat(reverse: true);
    if (!on && _c.isAnimating) _c.stop();
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) => Transform.scale(
        scale: 1.02 + .12 * _c.value,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(color: WColors.sun, width: 5),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: WColors.sun.withOpacity(.8), blurRadius: 10, blurStyle: BlurStyle.outer)],
          ),
        ),
      ),
    );
  }
}

/// The letter picked up with a tap: a little bigger, with a blue ring.
class _HeldLook extends StatelessWidget {
  const _HeldLook({required this.held, required this.child});

  final bool held;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
        selected: held ? true : null,
        child: Transform.scale(
          scale: held ? 1.12 : 1,
          child: Container(
            foregroundDecoration: held
                ? BoxDecoration(
                    border: Border.all(color: Colors.blue.shade700, width: 4),
                    borderRadius: BorderRadius.circular(10),
                  )
                : null,
            child: child,
          ),
        ),
      );
}

// Renders the board as a `boardWidth`-column square grid, pannable/
// zoomable via InteractiveViewer (so a larger-than-phone board, like
// Infinite Estate's, still fits and stays usable on any screen size).
// `boundaryMargin`/`minScale` are configurable so a mode with a much
// larger board (Infinite Estate) can allow zooming further out and
// panning further past the edges, making the space feel more expansive.
class GridBoardView extends ConsumerWidget {
  const GridBoardView({
    super.key,
    this.theme = GridTheme.classic,
    this.minScale = 0.2,
    this.maxScale = 2.5,
    this.boundaryMargin = EdgeInsets.zero,
    this.transformController,
    this.cellSize,
    this.cellGap = 0,
    this.stripes = const {},
    this.cellOverlay,
    this.canDropAt,
    this.cellMarker,
    this.looseCells = const {},
    this.onLooseTap,
    this.farScale,
    this.guests = const {},
    this.onGuestTap,
    this.turn = 0,
    this.gridStyle,
    this.regionOf,
    this.onRefusedDrop,
    this.scene,
    this.onLetterTap,
  });

  /// Lazy path only: painted land and houses round the letters. Null: the
  /// plain coloured board.
  final BoardScene? scene;

  /// See [GridTileWidget.onLetterTap].
  final ValueChanged<int>? onLetterTap;

  /// See [GridTileWidget.onRefusedDrop].
  final ValueChanged<int>? onRefusedDrop;

  /// spec-41: quarter turns the board is drawn turned by (the harbor's).
  final int turn;

  /// Lazy path only (Sprint 1): how the squares are marked out, painted in
  /// one go under the letters. Null keeps each square's own thin border.
  final BoardGridStyle? gridStyle;

  /// Lazy path only (Sprint 1): the region of a board square, or null (sea).
  /// A faint glow runs along every border between two regions, with the grid
  /// on or off.
  final int? Function(int boardIndex)? regionOf;

  /// Board index -> a letter that isn't yours (see [GuestLetter]).
  final Map<int, GuestLetter> guests;
  final ValueChanged<int>? onGuestTap;

  final GridTheme theme;
  // Lazy path only: zoomed out below this, the visible squares are painted
  // in one go instead of built as a widget each (thousands of them), and a
  // single drop target takes rack letters. Null = always widgets.
  final double? farScale;
  final double minScale;
  final double maxScale;
  final EdgeInsets boundaryMargin;
  // Bridge structure ability: lets the caller programmatically pan/zoom
  // (e.g. jump to a landmark) by driving this controller. Null (the
  // default, every other mode) lets InteractiveViewer manage its own
  // internal controller as usual -- passing one in doesn't change
  // anything about normal manual pan/zoom, it just also allows external
  // control.
  final TransformationController? transformController;
  // Null (the default, every mode except Infinite Estate/Village) keeps
  // the original behavior: the whole board is built eagerly and scaled
  // via AspectRatio to exactly fill the viewport -- fine for a 10x10
  // board, but building hundreds of thousands of widgets eagerly for a
  // much larger board would be janky/slow. A non-null cellSize switches
  // to InteractiveViewer.builder instead: each board cell is a fixed
  // `cellSize` logical pixels, laid out at its real (col*cellSize,
  // row*cellSize) position, and only cells that actually intersect the
  // current viewport are built -- so the board can be arbitrarily large
  // while only ever rendering a screenful of cells at a time.
  final double? cellSize;
  // Space between cells on the eager (10x10) path, so the board's bed
  // shows through as thin lines between them.
  final double cellGap;
  // Board index -> building stripe color (Infinite Estate's built magic
  // words). Empty for every other mode.
  final Map<int, Color> stripes;
  // spec-15 explore: returns overlay color for a board cell index.
  // Null return = no overlay (cleared / in-view). Used for fog and ring tints.
  final Color? Function(int boardIndex)? cellOverlay;
  // spec-15 explore: returns false for cells that must not accept drops
  // (solid fog). Null = all board cells accept drops.
  final bool Function(int boardIndex)? canDropAt;
  // spec-16: a widget for an empty board cell (outline or villager), or null.
  final Widget? Function(int boardIndex)? cellMarker;
  // spec-17: board indices of letters that aren't in a real word yet.
  final Set<int> looseCells;
  final ValueChanged<int>? onLooseTap;

  // Puts the letter picked up with a tap on square [index], under the same
  // rules as a drop. A refused square says why and keeps the letter in hand.
  void _placeHeld(WidgetRef ref, int index) {
    final from = ref.read(heldTileProvider);
    if (from == null || ref.read(gridGameControllerProvider).boardCells[index] != null) return;
    if (guests[index] case final g? when !g.faded) return;
    if (canDropAt != null && !canDropAt!(index)) {
      onRefusedDrop?.call(index);
      return;
    }
    ref.read(gridGameControllerProvider.notifier).moveTile(from, TileLocation(TileZone.board, index));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(gridGameControllerProvider.select((s) => s.config));

    // The word banner sits over the board but outside its zoom, so it's
    // always full size, on both the eager and the lazy path.
    Widget withBanner(Widget board) => Stack(
          fit: StackFit.passthrough,
          children: [
            board,
            const Positioned(top: 8, left: 0, right: 0, child: Center(child: WordLandingBanner())),
          ],
        );

    final size = cellSize;
    if (size == null) {
      return withBanner(InteractiveViewer(
        transformationController: transformController,
        boundaryMargin: boundaryMargin,
        minScale: minScale,
        maxScale: maxScale,
        child: Center(
          child: AspectRatio(
            aspectRatio: config.boardWidth / config.boardHeight,
            child: _SquareTaps(
              columns: config.boardWidth,
              rows: config.boardHeight,
              onSquare: (row, col) => _placeHeld(ref, row * config.boardWidth + col),
              child: GridView.count(
                crossAxisCount: config.boardWidth,
                physics: const NeverScrollableScrollPhysics(),
                children: List.generate(config.boardCellCount, (index) {
                  return Padding(
                    padding: EdgeInsets.all(cellGap / 2),
                    child: AspectRatio(
                      aspectRatio: 1.0,
                      child: GridTileWidget(
                        location: TileLocation(TileZone.board, index),
                        isBoardStyle: true,
                        theme: theme,
                        stripe: stripes[index],
                        cellOverlay: cellOverlay?.call(index),
                        canDropAt: canDropAt,
                        marker: cellMarker?.call(index),
                        loose: looseCells.contains(index),
                        onLooseTap: onLooseTap,
                        guest: guests[index],
                        onGuestTap: onGuestTap,
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ));
    }

    return withBanner(LayoutBuilder(builder: (context, outer) => InteractiveViewer.builder(
      transformationController: transformController,
      boundaryMargin: boundaryMargin,
      minScale: minScale,
      maxScale: maxScale,
      builder: (context, viewport) {
        final visible = axisAlignedBoundingBox(viewport);
        final firstCol = (visible.left / size).floor().clamp(0, config.boardWidth - 1);
        final lastCol = (visible.right / size).ceil().clamp(0, config.boardWidth);
        final firstRow = (visible.top / size).floor().clamp(0, config.boardHeight - 1);
        final lastRow = (visible.bottom / size).ceil().clamp(0, config.boardHeight);

        final scale = visible.width > 0 ? outer.maxWidth / visible.width : 1.0;
        final far = farScale != null && scale < farScale!;
        final scene = this.scene;
        final window = scene == null
            ? null
            : BoardWindow(
                firstRow: firstRow,
                lastRow: lastRow,
                firstCol: firstCol,
                lastCol: lastCol,
                cell: size,
                turn: turn,
                grid: gridStyle ?? BoardGridStyle.off,
                far: far,
              );
        void onSquare(int row, int col) {
          final index = boardIndexAtScreen(row, col, turn, config.boardWidth);
          final view = transformController;
          if (!far || view == null) return _placeHeld(ref, index);
          // Squares this small are too easy to miss: come closer first, the
          // letter still in hand.
          if (ref.read(heldTileProvider) == null) return;
          view.value = computeCenterTransform(
            viewportSize: outer.biggest,
            boardIndex: index,
            boardWidth: config.boardWidth,
            cellSize: size,
            scale: 1,
            turn: turn,
          );
        }

        Widget tappable(Widget board) =>
            _SquareTaps(columns: config.boardWidth, rows: config.boardHeight, onSquare: onSquare, child: board);

        if (far) {
          return tappable(_FarBoard(
            config: config,
            size: size,
            theme: theme,
            firstRow: firstRow,
            lastRow: lastRow,
            firstCol: firstCol,
            lastCol: lastCol,
            stripes: stripes,
            cellOverlay: cellOverlay,
            canDropAt: canDropAt,
            cellMarker: cellMarker,
            looseCells: looseCells,
            guests: guests,
            turn: turn,
            regionOf: regionOf,
            onRefusedDrop: onRefusedDrop,
            scene: scene,
            window: window,
          ));
        }

        final grid = gridStyle;
        final region = regionOf;

        return tappable(SizedBox(
          width: config.boardWidth * size,
          height: config.boardHeight * size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (scene != null) ..._under(scene, window!),
              if (scene == null && grid != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: BoardGridPainter(
                        style: grid,
                        cell: size,
                        ground: theme.boardColor,
                        line: theme.boardBorderColor,
                        firstRow: firstRow,
                        lastRow: lastRow,
                        firstCol: firstCol,
                        lastCol: lastCol,
                      ),
                    ),
                  ),
                ),
              for (int row = firstRow; row < lastRow; row++)
                for (int col = firstCol; col < lastCol; col++)
                  Positioned(
                    left: col * size,
                    top: row * size,
                    width: size,
                    height: size,
                    child: Builder(builder: (_) {
                      final index = boardIndexAtScreen(row, col, turn, config.boardWidth);
                      return GridTileWidget(
                        location: TileLocation(TileZone.board, index),
                        isBoardStyle: true,
                        theme: theme,
                        stripe: stripes[index],
                        cellOverlay: cellOverlay?.call(index),
                        canDropAt: canDropAt,
                        marker: cellMarker?.call(index),
                        loose: looseCells.contains(index),
                        onLooseTap: onLooseTap,
                        guest: guests[index],
                        onGuestTap: onGuestTap,
                        paintSlot: grid == null && scene == null,
                        onRefusedDrop: onRefusedDrop,
                        scene: scene,
                        onLetterTap: onLetterTap,
                      );
                    }),
                  ),
              if (region != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: RegionGlowPainter(
                        cell: size,
                        edges: regionEdges(
                          firstRow: firstRow,
                          lastRow: lastRow,
                          firstCol: firstCol,
                          lastCol: lastCol,
                          boardWidth: config.boardWidth,
                          boardHeight: config.boardHeight,
                          turn: turn,
                          regionOf: region,
                        ),
                      ),
                    ),
                  ),
                ),
              if (scene != null) _over(scene, window!),
            ],
          ),
        ));
      },
    )));
  }
}

/// Says which square of the board was tapped. Letters, villagers and other
/// things on it take their own taps first.
class _SquareTaps extends StatelessWidget {
  const _SquareTaps({required this.columns, required this.rows, required this.onSquare, required this.child});

  final int columns;
  final int rows;
  final void Function(int row, int col) onSquare;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (d) {
          final size = context.size;
          if (size == null || size.isEmpty) return;
          final col = (d.localPosition.dx / size.width * columns).floor();
          final row = (d.localPosition.dy / size.height * rows).floor();
          if (col < 0 || row < 0 || col >= columns || row >= rows) return;
          onSquare(row, col);
        },
        child: child,
      );
}

// The scene's land and mats, each kept as its own picture while the board is
// only being moved about.
List<Widget> _under(BoardScene scene, BoardWindow window) => [
      Positioned.fill(
        child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: scene.ground(window)))),
      ),
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: Consumer(
              builder: (context, ref, _) => CustomPaint(
                painter: scene.mats(window, ref.watch(gridGameControllerProvider.select((s) => s.boardCells))),
              ),
            ),
          ),
        ),
      ),
    ];

Widget _over(BoardScene scene, BoardWindow window) => Positioned.fill(
      child: IgnorePointer(
        child: Consumer(
          builder: (context, ref, _) => CustomPaint(
            painter: scene.badges(window, ref.watch(gridGameControllerProvider.select((s) => s.boardCells))),
          ),
        ),
      ),
    );

/// The board zoomed far out: the visible squares painted in one go (ground,
/// fog and sea tints, letters, building stripes, loose edges), the special
/// outlines still as widgets, and one drop target for the whole board.
class _FarBoard extends ConsumerWidget {
  const _FarBoard({
    required this.config,
    required this.size,
    required this.theme,
    required this.firstRow,
    required this.lastRow,
    required this.firstCol,
    required this.lastCol,
    required this.stripes,
    required this.cellOverlay,
    required this.canDropAt,
    required this.cellMarker,
    required this.looseCells,
    required this.guests,
    this.turn = 0,
    this.regionOf,
    this.onRefusedDrop,
    this.scene,
    this.window,
  });

  final BoardScene? scene;
  final BoardWindow? window;
  final int turn;
  final int? Function(int)? regionOf;
  final ValueChanged<int>? onRefusedDrop;
  final Map<int, GuestLetter> guests;

  final GridConfig config;
  final double size;
  final GridTheme theme;
  final int firstRow, lastRow, firstCol, lastCol;
  final Map<int, Color> stripes;
  final Color? Function(int)? cellOverlay;
  final bool Function(int)? canDropAt;
  final Widget? Function(int)? cellMarker;
  final Set<int> looseCells;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cells = ref.watch(gridGameControllerProvider.select((s) => s.boardCells));
    final w = config.boardWidth;
    final overlays = <int, Color>{};
    final markers = <Widget>[];
    for (int row = firstRow; row < lastRow; row++) {
      for (int col = firstCol; col < lastCol; col++) {
        final i = boardIndexAtScreen(row, col, turn, w);
        final o = cellOverlay?.call(i);
        if (o != null) overlays[i] = o;
        if (cells[i] == null) {
          final m = cellMarker?.call(i);
          if (m != null) {
            // Look only out here, so a drop on a special's square still lands.
            markers.add(Positioned(
                left: col * size, top: row * size, width: size, height: size, child: IgnorePointer(child: m)));
          }
        }
      }
    }
    return SizedBox(
      width: w * size,
      height: config.boardHeight * size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (scene case final scene?) ..._under(scene, window!),
          Positioned.fill(
            child: Builder(
              builder: (boardContext) => DragTarget<TileLocation>(
                onWillAcceptWithDetails: (_) => true,
                onAcceptWithDetails: (details) {
                  final box = boardContext.findRenderObject() as RenderBox?;
                  if (box == null) return;
                  // The dragged tile hangs 28 px up-left of the finger.
                  final local = box.globalToLocal(details.offset + const Offset(28, 28));
                  final col = (local.dx / size).floor();
                  final row = (local.dy / size).floor();
                  if (col < 0 || row < 0 || col >= w || row >= config.boardHeight) return;
                  final index = boardIndexAtScreen(row, col, turn, w);
                  final state = ref.read(gridGameControllerProvider);
                  if (state.boardCells[index] != null) return;
                  if (guests[index] case final g? when !g.faded) return;
                  if (canDropAt != null && !canDropAt!(index)) {
                    onRefusedDrop?.call(index);
                    return;
                  }
                  ref
                      .read(gridGameControllerProvider.notifier)
                      .moveTile(details.data, TileLocation(TileZone.board, index));
                },
                builder: (context, _, __) => CustomPaint(
                  foregroundPainter: regionOf == null
                      ? null
                      : RegionGlowPainter(
                          cell: size,
                          edges: regionEdges(
                            firstRow: firstRow,
                            lastRow: lastRow,
                            firstCol: firstCol,
                            lastCol: lastCol,
                            boardWidth: w,
                            boardHeight: config.boardHeight,
                            turn: turn,
                            regionOf: regionOf!,
                          ),
                        ),
                  painter: _FarBoardPainter(
                    cells: cells,
                    width: w,
                    size: size,
                    ground: theme.boardColor,
                    firstRow: firstRow,
                    lastRow: lastRow,
                    firstCol: firstCol,
                    lastCol: lastCol,
                    overlays: overlays,
                    stripes: stripes,
                    looseCells: looseCells,
                    guests: guests,
                    turn: turn,
                    scene: scene,
                  ),
                ),
              ),
            ),
          ),
          ...markers,
          if (scene case final scene?) _over(scene, window!),
        ],
      ),
    );
  }
}

class _FarBoardPainter extends CustomPainter {
  _FarBoardPainter({
    required this.cells,
    required this.width,
    required this.size,
    required this.ground,
    required this.firstRow,
    required this.lastRow,
    required this.firstCol,
    required this.lastCol,
    required this.overlays,
    required this.stripes,
    required this.looseCells,
    required this.guests,
    this.turn = 0,
    this.scene,
  });

  final BoardScene? scene;
  final int turn;
  final Map<int, GuestLetter> guests;

  final List<String?> cells;
  final int width;
  final double size;
  final Color ground;
  final int firstRow, lastRow, firstCol, lastCol;
  final Map<int, Color> overlays;
  final Map<int, Color> stripes;
  final Set<int> looseCells;

  static const _face = Color(0xFFF3E3C3);
  static const _ink = Color(0xFF3B2A1E);
  static final Map<String, TextPainter> _letters = {};

  TextPainter _letter(String l) => _letters.putIfAbsent(l, () {
        return TextPainter(
          text: TextSpan(
            text: l,
            style: const TextStyle(fontFamily: 'LilitaOne', fontSize: 26, color: _ink, height: 1.0),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
      });

  @override
  void paint(Canvas canvas, Size _) {
    if (scene == null) {
      canvas.drawRect(
        Rect.fromLTRB(firstCol * size, firstRow * size, lastCol * size, lastRow * size),
        Paint()..color = ground,
      );
    }
    final paint = Paint();
    overlays.forEach((i, color) {
      final s = screenOfBoard(i ~/ width, i % width, turn, width);
      canvas.drawRect(Rect.fromLTWH(s.col * size, s.row * size, size, size), paint..color = color);
    });
    // The Shop's tile colour, as the close tiles wear it.
    final face = Paint()..color = LetterTile.faceTint ?? _face;
    final edge = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final looseEdge = Paint()
      ..color = WColors.coral
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    for (int row = firstRow; row < lastRow; row++) {
      for (int col = firstCol; col < lastCol; col++) {
        final i = boardIndexAtScreen(row, col, turn, width);
        final guest = cells[i] == null ? guests[i] : null;
        final l = cells[i] ?? guest?.letter;
        if (l == null) continue;
        final rect = Rect.fromLTWH(col * size + 2, row * size + 2, size - 4, size - 4);
        final rr = RRect.fromRectAndRadius(rect, const Radius.circular(7));
        if (scene != null) {
          canvas.drawRRect(rr.shift(const Offset(0, 4)), Paint()..color = softTileEdge(guest?.color ?? face.color));
        }
        canvas.drawRRect(
            rr, guest == null ? face : (Paint()..color = guest.color.withOpacity(guest.faded ? 0.5 : 1)));
        if (looseCells.contains(i)) {
          canvas.drawRRect(rr, looseEdge);
        } else if (scene == null) {
          canvas.drawRRect(rr, edge);
        }
        final stripe = stripes[i];
        if (stripe != null) {
          canvas.drawRect(
              Rect.fromLTWH(rect.left + 4, rect.bottom - 8, rect.width - 8, 5), paint..color = stripe);
        }
        final tp = _letter(l);
        tp.paint(canvas, rect.center - Offset(tp.width / 2, tp.height / 2 + 1));
      }
    }
  }

  @override
  bool shouldRepaint(_FarBoardPainter old) => true;
}

// Renders the player's rack.
class GridRackView extends ConsumerWidget {
  const GridRackView({
    super.key,
    this.crossAxisCount = 7,
    this.theme = GridTheme.classic,
    this.pinnedIndices = const {},
    this.onTogglePin,
    this.childAspectRatio = 0.7,
    this.bordered = true,
    this.cellPadding = 4.0,
    this.stripes = const {},
    this.centerLastRow = false,
  });

  // Centers a last row that isn't full, instead of leaving a gap on its
  // right (the Daily: every row must be on screen, nothing scrolls).
  final bool centerLastRow;

  // Rack index -> stripe color (Infinite Estate: a gift from the family).
  final Map<int, Color> stripes;

  final int crossAxisCount;
  // False when the caller draws its own frame around the rack.
  final bool bordered;
  final double cellPadding;
  // Width/height of each rack cell. Every 10x10 mode keeps the original
  // 0.7 (tall cells inside a fixed-flex rack area); Infinite Estate passes
  // 1.0 and lets the rack size itself to its content so all of its rows
  // always fit instead of being cut off.
  final double childAspectRatio;
  final GridTheme theme;
  // Rack pinning (Infinite Estate/Village only -- see GridTileWidget.isPinned).
  final Set<int> pinnedIndices;
  final ValueChanged<int>? onTogglePin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // rackCells.length rather than config.rackSize: the rack can hold
    // extra bonus slots beyond its base size (see drawBonusLetter).
    final rackSize = ref.watch(gridGameControllerProvider.select((s) => s.rackCells.length));
    final cells = List.generate(rackSize, (index) {
      return Padding(
        padding: EdgeInsets.all(cellPadding),
        child: AspectRatio(
          aspectRatio: 1.0,
          child: GridTileWidget(
            location: TileLocation(TileZone.rack, index),
            isBoardStyle: false,
            theme: theme,
            isPinned: pinnedIndices.contains(index),
            onTogglePin: onTogglePin,
            stripe: stripes[index],
          ),
        ),
      );
    });
    return Container(
      decoration: bordered ? BoxDecoration(border: Border.all(color: Colors.black, width: 2.0)) : null,
      child: Center(
        child: centerLastRow
            ? LayoutBuilder(builder: (context, constraints) {
                // Rounded down, or a hair of rounding drops a slot a row.
                final width = (constraints.maxWidth / crossAxisCount * 4).floorToDouble() / 4;
                return Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (final cell in cells) SizedBox(width: width, height: width / childAspectRatio, child: cell),
                  ],
                );
              })
            : GridView.count(
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: crossAxisCount,
                childAspectRatio: childAspectRatio,
                shrinkWrap: true,
                children: cells,
              ),
      ),
    );
  }
}
