import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/held_tile.dart';
import 'package:namer_app/game/tile_location.dart';

// Every letter can be moved with two taps: the letter, then a square.
void main() {
  final rackTiles = find.byWidgetPredicate((w) => w is GridTileWidget && !w.isBoardStyle);
  final boardTiles = find.byWidgetPredicate((w) => w is GridTileWidget && w.isBoardStyle);

  Future<ProviderContainer> pump(
    WidgetTester tester, {
    required GridConfig config,
    required Widget board,
  }) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [gridConfigProvider.overrideWithValue(config)],
      child: MaterialApp(
        home: Scaffold(
          body: Column(children: [
            Expanded(child: board),
            const SizedBox(height: 80, child: GridRackView(crossAxisCount: 8, childAspectRatio: 1)),
          ]),
        ),
      ),
    ));
    await tester.pump();
    return ProviderScope.containerOf(tester.element(find.byType(GridBoardView)));
  }

  const small = GridConfig(boardWidth: 4, boardHeight: 4, rackSize: 3, initialRack: ['A', 'B', 'C']);

  testWidgets('a round: tap a letter, tap a square; move it again; send it back', (tester) async {
    final c = await pump(tester, config: small, board: const GridBoardView(cellGap: 2));
    List<String?> board() => c.read(gridGameControllerProvider).boardCells;
    List<String?> rack() => c.read(gridGameControllerProvider).rackCells;

    // Nothing in hand: a square does nothing.
    await tester.tap(boardTiles.at(5));
    await tester.pump();
    expect(board().whereType<String>(), isEmpty);

    // A second tap on the same letter lets go; another letter changes hands.
    await tester.tap(rackTiles.at(0));
    await tester.pump();
    expect(c.read(heldTileProvider), const TileLocation(TileZone.rack, 0));
    await tester.tap(rackTiles.at(0));
    await tester.pump();
    expect(c.read(heldTileProvider), isNull);
    await tester.tap(rackTiles.at(0));
    await tester.tap(rackTiles.at(1));
    await tester.pump();

    await tester.tap(boardTiles.at(6));
    await tester.pumpAndSettle();
    expect(board()[6], 'B');
    expect(rack()[1], isNull);
    expect(c.read(heldTileProvider), isNull, reason: 'one letter at a time');
    await tester.tap(boardTiles.at(7));
    await tester.pump();
    expect(board()[7], isNull);

    // From one square to another, then back to an empty rack slot.
    await tester.tap(boardTiles.at(6));
    await tester.pump();
    await tester.tap(boardTiles.at(15));
    await tester.pumpAndSettle();
    expect(board()[6], isNull);
    expect(board()[15], 'B');
    await tester.tap(boardTiles.at(15));
    await tester.pump();
    await tester.tap(rackTiles.at(1));
    await tester.pumpAndSettle();
    expect(rack()[1], 'B');
    expect(board().whereType<String>(), isEmpty);
  });

  const big = GridConfig(boardWidth: 60, boardHeight: 60, rackSize: 2, initialRack: ['A', 'B']);

  testWidgets('the village: a refused square says why and keeps the letter in hand', (tester) async {
    int? refused;
    final c = await pump(tester,
        config: big,
        board: GridBoardView(cellSize: 44, canDropAt: (i) => i != 61, onRefusedDrop: (i) => refused = i));
    await tester.tap(rackTiles.first);
    await tester.pump();
    await tester.tapAt(const Offset(1.5 * 44, 1.5 * 44));
    await tester.pump();
    expect(refused, 61);
    expect(c.read(heldTileProvider), isNotNull);
    await tester.tapAt(const Offset(2.5 * 44, 1.5 * 44));
    await tester.pumpAndSettle();
    expect(c.read(gridGameControllerProvider).boardCells[62], 'A');
  });

  testWidgets('holding a letter, a tap on a marked square places it; otherwise the marker is tapped', (tester) async {
    var marks = 0;
    final c = await pump(tester,
        config: big,
        board: GridBoardView(
          cellSize: 44,
          cellMarker: (i) => i == 61
              ? GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => marks++, child: const SizedBox.expand())
              : null,
        ));
    const spot = Offset(1.5 * 44, 1.5 * 44);
    await tester.tapAt(spot);
    await tester.pump();
    expect(marks, 1);
    await tester.tap(rackTiles.first);
    await tester.pump();
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    expect(marks, 1);
    expect(c.read(gridGameControllerProvider).boardCells[61], 'A');
  });

  testWidgets('zoomed far out, a tap comes closer first with the letter still in hand', (tester) async {
    final tc = TransformationController(Matrix4.identity()..scale(0.25));
    final c = await pump(tester,
        config: big, board: GridBoardView(cellSize: 44, farScale: 0.45, minScale: 0.2, transformController: tc));
    const spot = Offset(30.5 * 11, 20.5 * 11);
    await tester.tapAt(spot);
    await tester.pump();
    expect(tc.value.getMaxScaleOnAxis(), closeTo(0.25, 1e-6), reason: 'nothing in hand');
    await tester.tap(rackTiles.first);
    await tester.pump();
    await tester.tapAt(spot);
    await tester.pumpAndSettle();
    expect(tc.value.getMaxScaleOnAxis(), 1);
    expect(c.read(heldTileProvider), isNotNull);
    expect(c.read(gridGameControllerProvider).boardCells.whereType<String>(), isEmpty);
    // The square tapped is now in the middle.
    final area = tester.getRect(find.byType(GridBoardView));
    await tester.tapAt(area.center);
    await tester.pumpAndSettle();
    expect(c.read(gridGameControllerProvider).boardCells[20 * 60 + 30], 'A');
  });
}
