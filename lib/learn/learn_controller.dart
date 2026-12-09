import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';

/// Coins (and twice as much XP) for finishing the day's Word to Learn.
const int kLearnCoins = 10;

/// One word in the Word Book.
class BookEntry {
  const BookEntry({required this.word, required this.learned, this.stage = 0, this.sentence});

  final String word; // lowercase
  final String learned; // dateKey
  /// 0 bronze (just learned), 1 silver (remembered after 3 days), 2 gold
  /// (remembered after 10 days).
  final int stage;
  final String? sentence; // the player's own, kept on this phone only

  BookEntry copyWith({int? stage, String? sentence}) =>
      BookEntry(word: word, learned: learned, stage: stage ?? this.stage, sentence: sentence ?? this.sentence);

  Map<String, dynamic> toJson() =>
      {'word': word, 'learned': learned, 'stage': stage, if (sentence != null) 'sentence': sentence};

  factory BookEntry.fromJson(Map<String, dynamic> j) => BookEntry(
        word: j['word'] as String,
        learned: j['learned'] as String,
        stage: (j['stage'] as int?) ?? 0,
        sentence: j['sentence'] as String?,
      );

  /// Whole days between [learned] and [now].
  int daysSince(DateTime now) {
    final p = learned.split('-').map(int.parse).toList();
    return dayNumber(now) - dayNumber(DateTime.utc(p[0], p[1], p[2]));
  }

  /// A review is due after 3 days (bronze) and after 10 (silver).
  bool dueForReview(DateTime now) {
    final d = daysSince(now);
    return (stage == 0 && d >= 3) || (stage == 1 && d >= 10);
  }
}

class LearnSave {
  const LearnSave({this.doneDay, this.streak = 0, this.book = const []});

  /// dateKey of the last finished lesson.
  final String? doneDay;
  final int streak;
  final List<BookEntry> book;

  bool doneToday(DateTime now) => doneDay == dailyDateKey(now);

  /// The streak as it reads today: it ends if a whole day was missed.
  int liveStreak(DateTime now) {
    if (doneDay == null) return 0;
    return doneToday(now) || isConsecutiveDay(doneDay, now) ? streak : 0;
  }

  List<BookEntry> due(DateTime now) => [for (final e in book) if (e.dueForReview(now)) e];

  BookEntry? entryFor(String word) {
    for (final e in book) {
      if (e.word == word) return e;
    }
    return null;
  }

  Map<String, dynamic> toJson() =>
      {'doneDay': doneDay, 'streak': streak, 'book': [for (final e in book) e.toJson()]};

  factory LearnSave.fromJson(Map<String, dynamic> j) => LearnSave(
        doneDay: j['doneDay'] as String?,
        streak: (j['streak'] as int?) ?? 0,
        book: [for (final e in (j['book'] as List? ?? const [])) BookEntry.fromJson(e as Map<String, dynamic>)],
      );
}

// Saved per player under `learnData`.
class LearnController extends StateNotifier<LearnSave> {
  LearnController() : super(const LearnSave()) {
    _loaded = _load();
  }

  final String _key = PlayerKeys.of('learnData');
  late final Future<void> _loaded;
  Future<void> get loaded => _loaded;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      final saved = LearnSave.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (mounted && state.doneDay == null && state.book.isEmpty) state = saved;
    } catch (_) {
      // Corrupt data: start fresh.
    }
  }

  /// Finishes today's lesson. True only the first time today; the caller
  /// pays the coins on true. [sentence] is the player's own, if they wrote one.
  bool complete(String word, DateTime now, {String? sentence}) {
    if (state.doneToday(now)) return false;
    final w = word.toLowerCase();
    final streak = isConsecutiveDay(state.doneDay, now) ? state.streak + 1 : 1;
    final book = [
      for (final e in state.book)
        if (e.word != w) e,
      state.entryFor(w)?.copyWith(sentence: sentence) ??
          BookEntry(word: w, learned: dailyDateKey(now), sentence: sentence),
    ];
    state = LearnSave(doneDay: dailyDateKey(now), streak: streak, book: book);
    _save();
    return true;
  }

  /// A review answered right moves the stamp up one step.
  void remembered(String word) {
    final e = state.entryFor(word.toLowerCase());
    if (e == null || e.stage >= 2) return;
    state = LearnSave(
      doneDay: state.doneDay,
      streak: state.streak,
      book: [for (final b in state.book) b.word == e.word ? b.copyWith(stage: e.stage + 1) : b],
    );
    _save();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(state.toJson()));
  }
}

final learnProvider = StateNotifierProvider<LearnController, LearnSave>((ref) {
  ref.watch(currentPlayerIdProvider);
  return LearnController();
});
