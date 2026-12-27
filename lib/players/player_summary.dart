import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../letterra/planet.dart' show Band;
import '../online/family_page_lines.dart' show savedRegion;
import '../portfolio/level_info.dart';
import '../screens/infinite_estate_screen.dart' show InfiniteEstateScreen;
import '../people/person_view.dart';
import '../settings/word_level.dart';
import '../ui/tokens.dart';
import '../village/village_save.dart';
import 'players.dart';

/// What the "Who's playing?" and Family screens show about a player,
/// read straight from that player's saves (they may not be the one
/// holding the phone, so their controllers aren't loaded).
class PlayerSummary {
  const PlayerSummary({
    required this.level,
    required this.portfolioLevel,
    required this.coins,
    required this.playedToday,
    required this.journal,
    this.region,
  });

  final WordLevel level;
  final int portfolioLevel;
  final int coins;
  final bool playedToday;

  /// Magic words discovered in their village.
  final int journal;

  /// How far their village has climbed (spec-24), or null with no village.
  final Band? region;

  static Future<PlayerSummary> load(Player player, DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> json(String key) {
      try {
        final raw = prefs.getString('${player.prefix}$key');
        return raw == null ? const {} : jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {
        return const {};
      }
    }

    final portfolio = json('portfolioData');
    final daily = json('dailyChallengeData');
    final village = json('infiniteEstateVillageSave');
    Band? region;
    try {
      final saved = await VillageSaveController(prefix: player.prefix).load();
      if (saved != null) region = savedRegion(saved, rackSize: InfiniteEstateScreen.rackSize);
    } catch (_) {
      // A save that can't be read says nothing about how far they are.
    }
    return PlayerSummary(
      level: wordLevelFromName(prefs.getString('${player.prefix}wordLevel')) ?? WordLevel.wordsmith,
      portfolioLevel: levelInfoForXp(portfolio['totalXp'] as int? ?? 0).level,
      coins: portfolio['currency'] as int? ?? 0,
      playedToday: daily['lastPlayedDateKey'] == dailyDateKey(now),
      journal: ((village['standing'] ?? village['discoveredWords']) as List?)?.length ?? 0,
      region: region,
    );
  }
}

/// A player's round picture: their character on their colour (their initial
/// while the pictures load, and for nobody in particular).
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.player, this.size = 36});

  final Player player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final border = size >= 60 ? WSize.outline : WSize.outlineSmall, small = size <= 72;
    final look = player.person;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: player.color,
          shape: BoxShape.circle,
          border: Border.all(color: WColors.ink, width: border),
        ),
        child: ListenableBuilder(
          listenable: PeopleArt.instance,
          builder: (_, __) => player.isSomebody && PeopleArt.instance.ready(look, small: small)
              ? ClipOval(child: PersonFace(look: look, letter: player.initial, size: size - border * 2))
              : Text(
                  player.initial,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(fontFamily: WFonts.display, fontSize: size * 0.55, color: WColors.ink, height: 1.0),
                ),
        ),
      ),
    );
  }
}
