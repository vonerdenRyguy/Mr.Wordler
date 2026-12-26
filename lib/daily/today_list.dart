import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../fair/fair_homes.dart' show FairGame;
import '../players/players.dart';
import 'daily_seed.dart';

// Today's list (2026-12-24): the slim bar on Play. Two things a day, the Daily
// puzzle (win or lose) and three new words in your village, then a present.
// One Letter Fair game a day pays a little extra. Missing a day costs nothing.

/// New village words that finish the second thing.
const int kTodayWords = 3;

/// The present's coins, until Your road is built.
const int kTodayCoins = 25;

/// Coins for playing the day's extra game.
const int kTodayExtraCoins = 10;

/// The games that can be the extra.
const kTodayGames = [FairGame.tug, FairGame.slide];

/// The extra game of [now]'s day: the next one each day. The family's slide may
/// be waiting on someone else ([slideReady] false); then it is the Tug. Any
/// fair game played that day wins the prize.
FairGame todayGame(DateTime now, {bool slideReady = true}) {
  final game = kTodayGames[
      DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(2026)).inDays % kTodayGames.length];
  return game == FairGame.slide && !slideReady ? FairGame.tug : game;
}

class TodayData {
  const TodayData({
    this.day,
    this.words = const [],
    this.earned = false,
    this.waiting = false,
    this.extraDone = false,
    this.daysDone = 0,
  });

  /// The day [words], [earned] and [extraDone] belong to.
  final String? day;
  final List<String> words;

  /// Both things were done that day.
  final bool earned;

  /// A present is there to open (it waits, also past midnight).
  final bool waiting;
  final bool extraDone;

  /// Every day finished so far: the steps of Your road, when it comes.
  final int daysDone;

  /// This, as [today] sees it: a new day starts empty.
  TodayData on(String today) => day == today ? this : TodayData(day: today, waiting: waiting, daysDone: daysDone);

  TodayData copyWith({List<String>? words, bool? earned, bool? waiting, bool? extraDone, int? daysDone}) => TodayData(
        day: day,
        words: words ?? this.words,
        earned: earned ?? this.earned,
        waiting: waiting ?? this.waiting,
        extraDone: extraDone ?? this.extraDone,
        daysDone: daysDone ?? this.daysDone,
      );

  Map<String, dynamic> toJson() => {
        'day': day,
        'words': words,
        'earned': earned,
        'waiting': waiting,
        'extraDone': extraDone,
        'daysDone': daysDone,
      };

  factory TodayData.fromJson(Map<String, dynamic> j) => TodayData(
        day: j['day'] as String?,
        words: List<String>.from(j['words'] as List? ?? const []),
        earned: j['earned'] as bool? ?? false,
        waiting: j['waiting'] as bool? ?? false,
        extraDone: j['extraDone'] as bool? ?? false,
        daysDone: j['daysDone'] as int? ?? 0,
      );
}

/// Saved per player as `todayListData`.
class TodayListController extends StateNotifier<TodayData> {
  TodayListController() : super(const TodayData()) {
    loaded = _load();
  }

  final String _prefsKey = PlayerKeys.of('todayListData');

  /// Completes once the saved list has been read.
  late final Future<void> loaded;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_prefsKey);
    if (raw == null || !mounted) return;
    try {
      state = TodayData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      // Unreadable: today starts empty.
    }
  }

  Future<void> _set(TodayData next) async {
    state = next;
    await (await SharedPreferences.getInstance()).setString(_prefsKey, jsonEncode(next.toJson()));
  }

  /// Counts [words] just made in the village, each once a day. How many count
  /// now, or null when nothing was added or the three were there already.
  Future<int?> addWords(Iterable<String> words, DateTime now) async {
    await loaded;
    if (!mounted) return null;
    final today = state.on(dailyDateKey(now));
    if (today.words.length >= kTodayWords) return null;
    final all = {...today.words, for (final w in words) w.toUpperCase()}.toList();
    if (all.length == today.words.length) return null;
    await _set(today.copyWith(words: all));
    return all.length > kTodayWords ? kTodayWords : all.length;
  }

  /// Puts the present out once both things of the saved day are done.
  /// [lastDaily] is the last day the Daily was played, won or lost.
  Future<void> settle(String? lastDaily) async {
    await loaded;
    if (!mounted) return;
    if (state.day == null || state.day != lastDaily || state.earned || state.words.length < kTodayWords) return;
    await _set(state.copyWith(earned: true, waiting: true, daysDone: state.daysDone + 1));
  }

  /// Takes the present: true once, and the caller pays [kTodayCoins].
  Future<bool> openPresent() async {
    await loaded;
    if (!mounted || !state.waiting) return false;
    await _set(state.copyWith(waiting: false));
    return true;
  }

  /// The extra game was played: true the first time that day, and the caller
  /// pays [kTodayExtraCoins].
  Future<bool> claimExtra(DateTime now) async {
    await loaded;
    if (!mounted) return false;
    final today = state.on(dailyDateKey(now));
    if (today.extraDone) return false;
    await _set(today.copyWith(extraDone: true));
    return true;
  }
}

final todayListProvider = StateNotifierProvider<TodayListController, TodayData>((ref) {
  ref.watch(currentPlayerIdProvider);
  return TodayListController();
});
