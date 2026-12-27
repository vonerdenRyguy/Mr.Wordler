import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/fair/fair_homes.dart';
import 'package:namer_app/fair/fair_island.dart';

/// Opens the games hidden since 2026-12-25, for their own tests.
void openAllFairGames() => openFairGames = FairGame.values.toSet();

/// Every game's buttons and lines are in its sheet on the Letter Fair.
/// Opens the sheet of [game] (bridge, tug, post, pond, skelter, balloon,
/// bottle) unless the widget [key] is already on screen; any other sheet is
/// closed first.
Future<void> openTent(WidgetTester tester, String game, String key) async {
  if (find.byKey(ValueKey(key)).evaluate().isNotEmpty) return;
  if (find.byType(FairGameSheet).evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }
  final card = find.byKey(ValueKey('fair-card-$game'));
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  // Its top left: the middle of a card can be its button.
  await tester.tapAt(tester.getTopLeft(card) + const Offset(24, 24));
  await tester.pumpAndSettle();
}

/// Opens [game]'s sheet whatever is showing (for checks of its lines).
Future<void> lookAt(WidgetTester tester, String game) async {
  if (find.byType(FairGameSheet).evaluate().isNotEmpty) {
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
  }
  final card = find.byKey(ValueKey('fair-card-$game'));
  await tester.ensureVisible(card);
  await tester.pumpAndSettle();
  // Its top left: the middle of a card can be its button.
  await tester.tapAt(tester.getTopLeft(card) + const Offset(24, 24));
  await tester.pumpAndSettle();
}

/// [text] on the open sheet (the card behind it may say it too).
Finder onSheet(String text) => find.descendant(of: find.byType(FairGameSheet), matching: find.text(text));

/// [text] on the card of [game].
Finder onCard(String game, String text) =>
    find.descendant(of: find.byKey(ValueKey('fair-card-$game')), matching: find.text(text));

/// Taps Play on [game]'s card.
Future<void> playCard(WidgetTester tester, String game) async {
  final play = find.byKey(ValueKey('fair-play-$game'));
  await tester.ensureVisible(play);
  await tester.pumpAndSettle();
  await tester.tap(play);
  await tester.pumpAndSettle();
}
