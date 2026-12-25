import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_challenge_controller.dart';
import '../daily/daily_seed.dart';
import '../daily/word_of_the_day.dart';
import '../daily/word_of_the_day_controller.dart';
import '../players/players.dart';
import 'game_notes.dart' show kGameNotesOnKey;
import 'reminder_backend.dart';
import 'reminders.dart';

/// The player's choices about notes. Per phone.
class ReminderChoices {
  const ReminderChoices({
    this.on,
    this.time = ReminderTime.evening,
    this.kinds = const {...ReminderKind.values},
    this.loaded = false,
    this.games,
  });

  /// Null until Mr. W has asked.
  final bool? on;
  final ReminderTime time;
  final Set<ReminderKind> kinds;
  final bool loaded;

  /// News of the family's games. Null until asked: the same as [on].
  final bool? games;
  bool get gamesOn => games ?? on ?? false;

  bool get asked => on != null;

  ReminderChoices copyWith({bool? on, ReminderTime? time, Set<ReminderKind>? kinds, bool? games}) => ReminderChoices(
      on: on ?? this.on, time: time ?? this.time, kinds: kinds ?? this.kinds, loaded: loaded, games: games ?? this.games);
}

/// Your villagers, as Home last read them, for the notes they write.
final newsFromProvider = StateProvider<List<NewsFrom>>((ref) {
  ref.watch(currentPlayerIdProvider);
  return const [];
});

/// The kind of note just tapped; Home opens its page and clears it.
final tappedReminderProvider = StateProvider<ReminderKind?>((ref) => null);

class ReminderController extends StateNotifier<ReminderChoices> {
  ReminderController(this._ref) : super(const ReminderChoices()) {
    ready = _load();
  }

  final Ref _ref;
  late final Future<void> ready;

  static const onKey = 'remindersOn';
  static const timeKey = 'reminderTime';
  static const offKindsKey = 'reminderKindsOff';

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final off = prefs.getStringList(offKindsKey) ?? const [];
    state = ReminderChoices(
      on: state.on ?? prefs.getBool(onKey),
      time: ReminderTime.values.where((t) => t.name == prefs.getString(timeKey)).firstOrNull ?? ReminderTime.evening,
      kinds: {for (final k in ReminderKind.values) if (!off.contains(k.name)) k},
      loaded: true,
      games: state.games ?? prefs.getBool(kGameNotesOnKey),
    );
  }

  /// Turns notes on or off. Turning them on asks the phone; if it refuses they
  /// stay off, and this is false.
  Future<bool> setOn(bool value) async {
    final ok = !value || await _ref.read(reminderBackendProvider).askPermission();
    if (!mounted) return ok;
    state = state.copyWith(on: value && ok);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onKey, value && ok);
    // The games follow until they are switched on their own.
    await _ref.read(reminderBackendProvider).watchGames(state.gamesOn);
    await plan();
    return ok;
  }

  /// News of the family's games, on or off (the other notes stay as they are).
  /// False when the phone won't let notes through.
  Future<bool> setGames(bool value) async {
    final phone = _ref.read(reminderBackendProvider);
    final ok = !value || await phone.askPermission();
    if (!mounted) return ok;
    state = state.copyWith(games: value && ok);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(kGameNotesOnKey, value && ok);
    await phone.watchGames(value && ok);
    return ok;
  }

  Future<void> setTime(ReminderTime time) async {
    state = state.copyWith(time: time);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(timeKey, time.name);
    await plan();
  }

  Future<void> setKind(ReminderKind kind, bool on) async {
    state = state.copyWith(kinds: {
      for (final k in ReminderKind.values)
        if (k == kind ? on : state.kinds.contains(k)) k
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        offKindsKey, [for (final k in ReminderKind.values) if (!state.kinds.contains(k)) k.name]);
    await plan();
  }

  /// The notes as they stand now, for the player holding the phone.
  Future<List<Reminder>> notes([DateTime? at]) async {
    if (state.on != true) return const [];
    await _ref.read(wordOfDayProvider.notifier).loaded;
    var words = const <WordOfDay>[];
    try {
      words = await _ref.read(wordsOfTheDayProvider.future);
    } catch (_) {
      // No list, no word notes.
    }
    if (!mounted) return const [];
    final now = at ?? DateTime.now();
    final daily = _ref.read(dailyChallengeProvider);
    final played = daily.lastPlayedDateKey == dailyDateKey(now);
    final players = _ref.read(playersProvider);
    return planReminders(
      now: now,
      on: state.kinds,
      time: state.time,
      facts: ReminderFacts(
        dailyPlayedToday: played,
        wordSpelledToday: _ref.read(wordOfDayProvider.notifier).claimedToday(now),
        streak: played || isConsecutiveDay(daily.lastPlayedDateKey, now) ? daily.streak : 0,
        villagers: _ref.read(newsFromProvider),
        words: words,
        name: players.isFamily ? players.current.name : null,
      ),
    );
  }

  // Plans run one after another, so the phone always ends with the newest.
  Future<void> _last = Future.value();

  /// Works out the week again and hands it to the phone.
  Future<void> plan() => _last = _last.then((_) async {
        await ready;
        if (!mounted || !state.asked) return;
        final week = await notes();
        if (!mounted) return;
        await _ref.read(reminderBackendProvider).replaceAll(week);
      }).catchError((Object e) {
        debugPrint('Reminders: $e');
      });
}

final reminderProvider =
    StateNotifierProvider<ReminderController, ReminderChoices>((ref) => ReminderController(ref));

/// Whether Mr. W may ask about notes after a Daily. Off under tests, which
/// bring their own.
final reminderQuestionProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Plans the notes when the app starts and each time it is put away, and
/// hears taps on them.
class ReminderLifecycle extends ConsumerStatefulWidget {
  const ReminderLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ReminderLifecycle> createState() => _ReminderLifecycleState();
}

class _ReminderLifecycleState extends ConsumerState<ReminderLifecycle> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      // `hide` comes first on the way out, while there is still time to work.
      onHide: () => unawaited(ref.read(reminderProvider.notifier).plan()),
    );
    unawaited(ref.read(reminderBackendProvider).start((kind) {
      if (mounted) ref.read(tappedReminderProvider.notifier).state = kind;
    }));
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
