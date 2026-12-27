import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../players/players.dart';
import '../util/saved_state.dart';
import 'daily_seed.dart';

/// Coins for spelling the Word of the day in your village, once a day.
const int kWordOfDayCoins = 10;

// Remembers the last day the Word of the day reward was claimed. The state
// is that day's date key (see dailyDateKey), or null if never claimed.
// Saved under `wordOfDayData` as {"claimedDateKey": "2026-11-14"}.
class WordOfDayController extends SavedController<String?> {
  WordOfDayController() : super(null, saveKey: PlayerKeys.of('wordOfDayData'));

  // A claim made while the save was still being read stays.
  @override
  String? fromSaved(Object? json) => state ?? (json as Map<String, dynamic>)['claimedDateKey'] as String?;

  @override
  Object toSaved(String? state) => {'claimedDateKey': state};

  bool claimedToday(DateTime now) => state == dailyDateKey(now);

  /// Marks today's reward as claimed. True only the first time today; the
  /// caller pays the coins on true.
  bool claim(DateTime now) {
    if (claimedToday(now)) return false;
    change(dailyDateKey(now));
    return true;
  }
}

final wordOfDayProvider = StateNotifierProvider<WordOfDayController, String?>((ref) {
  ref.watch(currentPlayerIdProvider);
  return WordOfDayController();
});
