import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_board_widget.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_providers.dart';

// Zoomed far out, the village's Words board paints its squares in one go
// instead of building a widget for each, and still takes rack letters.
void main() {
  const config = GridConfig(boardWidth: 60, boardHeight: 60, rackSize: 2, initialRack: ['A', 'B']);

  Future<(ProviderContainer, TransformationController)> pump(WidgetTester tester, double scale) async {
    final tc = TransformationController(Matrix4.identity()..scale(scale));
    await tester.pumpWidget(ProviderScope(
      overrides: [gridConfigProvider.overrideWithValue(config)],
      child: MaterialApp(
        home: Scaffold(
          body: Column(children: [
            Expanded(
              child: GridBoardView(
                cellSize: 44,
                farScale: 0.45,
                minScale: 0.2,
                transformController: tc,
              ),
            ),
            const SizedBox(height: 80, child: GridRackView(crossAxisCount: 8, childAspectRatio: 1)),
          ]),
        ),
      ),
    ));
    await tester.pump();
    return (ProviderScope.containerOf(tester.element(find.byType(GridBoardView))), tc);
  }

  testWidgets('zoomed far out: no widget per square; zoomed in: widgets again', (tester) async {
    final (_, tc) = await pump(tester, 0.25);
    final boardTiles = find.byWidgetPredicate((w) => w is GridTileWidget && w.isBoardStyle);
    expect(boardTiles, findsNothing);

    tc.value = Matrix4.identity();
    await tester.pump();
    expect(boardTiles, findsWidgets);
  });

  testWidgets('a rack letter dropped on the far board lands on the square under the finger', (tester) async {
    final (container, _) = await pump(tester, 0.25);
    // Square (row 10, col 12) at scale 0.25 is 11 px; its middle on screen:
    const target = Offset(12.5 * 44 * 0.25, 10.5 * 44 * 0.25);
    final rackA = find.byWidgetPredicate((w) => w is GridTileWidget && !w.isBoardStyle).first;
    final gesture = await tester.startGesture(tester.getCenter(rackA));
    await tester.pump(const Duration(milliseconds: 50));
    await gesture.moveTo(target + const Offset(5, 5));
    await tester.pump();
    await gesture.moveTo(target);
    await tester.pump();
    await gesture.up();
    await tester.pump();
    final cells = container.read(gridGameControllerProvider).boardCells;
    expect(cells[10 * 60 + 12], 'A');
  });
}
