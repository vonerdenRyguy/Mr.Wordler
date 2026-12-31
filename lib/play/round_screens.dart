import 'package:flutter/widgets.dart';

import 'pass_screen.dart';
import 'round_game.dart';

// The ways into Pass it on and Who said it?

/// Your turn in [round], or how it went.
Widget roundScreen(FamilyRound round) => switch (round) {
      PassRound _ => PassScreen(id: round.id),
      WhoRound _ => PassScreen(id: round.id),
    };

/// The round that waits for you, the one going on, or a new one.
Widget roundScreenFor(RoundKind kind) => switch (kind) {
      RoundKind.pass => const PassScreen(),
      RoundKind.who => const PassScreen(),
    };
