import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_island.dart';

/// spec-37: every game's buttons and lines are in its sheet on the island.
/// Opens the sheet of [game] (bridge, tug, post, pond, skelter, balloon,
/// bottle) unless the widget [key] is already on screen; any other sheet is
/// closed first.
Future<void> openTent(WidgetTester tester, String game, String key) async {
  if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) return;
  if (find.byType(FairGameSheet).evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(ValueKey('flag-$game')));
  await tester.pumpAndSettle();
}

/// Opens [game]'s sheet whatever is showing (for checks of its lines).
Future<void> lookAt(WidgetTester tester, String game) async {
  if (find.byType(FairGameSheet).evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(ValueKey('flag-$game')));
  await tester.pumpAndSettle();
}
