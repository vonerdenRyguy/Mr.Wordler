import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import 'fair_controller.dart';
import 'word_bridge.dart';
import 'word_bridge_screen.dart';

// The Letter Fair (spec-21 K332): the fair picture fills the page; Back, the
// title, and cards at the bottom: bridges waiting for you first, then Start a
// bridge. Only the Word Bridge tent is open; the others open later.

/// The fair picture.
const kFairPicture = 'assets/fair/fair.jpg';

class FairScreen extends ConsumerWidget {
  const FairScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fair = ref.watch(fairProvider);
    final open = [for (final b in fair.mrW) if (!b.game.done) b];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.skyTint,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Cut at the sides, never squeezed.
            Image.asset(kFairPicture, fit: BoxFit.cover, alignment: Alignment.topCenter, excludeFromSemantics: true),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(WSize.screenPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(children: [
                      ChunkyIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          'Letter Fair',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: WText.heading.copyWith(fontSize: 28, color: WColors.ink),
                        ),
                      ),
                      const SizedBox(width: WSize.tapTarget),
                    ]),
                    const Spacer(),
                    for (final b in open)
                      Padding(
                        padding: const EdgeInsets.only(bottom: WSize.gap2),
                        child: _BridgeRow(
                          partner: 'Mr. W',
                          game: b.game,
                          yourTurn: b.game.turn == 0,
                          onPlay: () => Navigator.of(context)
                              .push(MaterialPageRoute<void>(builder: (_) => WordBridgeScreen(bridgeId: b.id))),
                        ),
                      ),
                    ChunkyCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Word Bridge', style: WText.heading.copyWith(fontSize: 22)),
                          const SizedBox(height: 4),
                          const Text('Build one word across the river, taking turns.', style: WText.body),
                          const SizedBox(height: WSize.gap2),
                          if (open.isEmpty)
                            ChunkyButton(
                              key: const ValueKey('fair-start-mrw'),
                              label: 'Start a bridge with Mr. W',
                              expand: true,
                              onPressed: () => openBridgeWithMrW(context, ref),
                            ),
                          const SizedBox(height: WSize.gap2),
                          const Text('More tents are opening later.', style: WText.label),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One bridge: who with, the word so far (`PLAN _ _`), and Play.
class _BridgeRow extends StatelessWidget {
  const _BridgeRow({required this.partner, required this.game, required this.yourTurn, required this.onPlay});

  final String partner;
  final BridgeGame game;
  final bool yourTurn;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final sofar = [game.word, for (var i = game.planks.length; i < game.length; i++) '_'].join(' ').trim();
    return ChunkyCard(
      color: yourTurn ? WColors.sunTint : WColors.card,
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(yourTurn ? 'Your turn' : "$partner's turn", style: WText.bodyBold),
              Text('With $partner · $sofar', style: WText.body, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (yourTurn) ChunkyButton(label: 'Play', size: ChunkySize.small, onPressed: onPlay),
      ]),
    );
  }
}
