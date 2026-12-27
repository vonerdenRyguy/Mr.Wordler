import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../util/saved_state.dart';
import 'mode_stats_data.dart';

class ModeStatsController extends SavedController<ModeStatsData> {
  ModeStatsController() : super(ModeStatsData.initial(), saveKey: PlayerKeys.of('modeStatsData'));

  @override
  ModeStatsData fromSaved(Object? json) => ModeStatsData.fromJson(json as Map<String, dynamic>);

  @override
  Object toSaved(ModeStatsData state) => state.toJson();

  // Returns true if this was a new high score.
  bool reportInfiniteEstateScore(int score) {
    if (score <= state.infiniteEstateHighScore) return false;
    change(state.copyWith(infiniteEstateHighScore: score));
    return true;
  }
}

final modeStatsProvider = StateNotifierProvider<ModeStatsController, ModeStatsData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return ModeStatsController();
});
