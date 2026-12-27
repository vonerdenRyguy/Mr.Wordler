import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/grid_config.dart';
import 'package:namer_app/game/grid_providers.dart';
import 'package:namer_app/game/tile_location.dart';
import 'package:namer_app/game/word_landing.dart';
import 'package:namer_app/game/word_landing_banner.dart';

import 'sound_test.dart' show FakeSoundBackend;
import 'package:namer_app/sound/sound_service.dart';

/// A hint and XP can be worked out before the banner has checked the word.
/// They must still be read with it.
void main() {
  testWidgets('a hint and XP that come before their word stay up with it, and go with the next word', (tester) async {
    late WidgetRef ref;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        soundBackendProvider.overrideWithValue(FakeSoundBackend()),
        gridConfigProvider.overrideWithValue(const GridConfig(
            boardWidth: 6, boardHeight: 6, rackSize: 4, initialRack: ['A', 'T', 'E', 'S'])),
        // Slow enough for the hint and the XP to win the race.
        wordCheckProvider.overrideWithValue((w) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return const {'AT', 'ATE'}.contains(w);
        }),
      ],
      child: MaterialApp(
        home: Consumer(builder: (_, r, __) {
          ref = r;
          return const Material(child: WordLandingBanner());
        }),
      ),
    ));
    final game = ref.read(gridGameControllerProvider.notifier);
    void place(int from, int to) =>
        game.moveTile(TileLocation(TileZone.rack, from), TileLocation(TileZone.board, to));

    place(0, 0);
    await tester.pump(const Duration(milliseconds: 400));
    place(1, 1);
    showLandingHint(ref, 'Longer words clear the fog.');
    showLandingXp(ref, 12);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('AT'), findsOneWidget);
    expect(find.text('Longer words clear the fog.'), findsOneWidget);
    expect(find.textContaining('12'), findsOneWidget);

    place(2, 2);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ATE'), findsOneWidget);
    expect(find.text('Longer words clear the fog.'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
  });
}
