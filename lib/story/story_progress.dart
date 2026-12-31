import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../daily/daily_seed.dart';
import '../online/family_online_controller.dart';
import '../players/players.dart';
import '../util/saved_state.dart';
import 'chapter_movies.dart';

/// Which chapter movies this player has seen, and the day of the last one.
class StoryProgress {
  const StoryProgress({this.seen = const {}, this.day});
  final Set<int> seen;
  final String? day;

  /// The oldest one you haven't seen of those you have [reached]. Anyone who
  /// was already further up the planet catches up with one a day; [arrived]:
  /// you got somewhere new just now, so it never waits.
  int? next(Set<int> reached, DateTime now, {bool arrived = false}) {
    if (!arrived && day == dailyDateKey(now)) return null;
    for (var i = 0; i < kStoryChapters.length; i++) {
      if (reached.contains(i) && !seen.contains(i)) return i;
    }
    return null;
  }
}

class StoryProgressController extends SavedController<StoryProgress> {
  StoryProgressController() : super(const StoryProgress(), saveKey: PlayerKeys.of('chapterMovies'));

  @override
  StoryProgress fromSaved(Object? json) {
    final map = json as Map<String, dynamic>;
    // (One seen while the save was still being read stays seen.)
    return StoryProgress(seen: {...state.seen, ...(map['seen'] as List).cast<int>()}, day: state.day ?? map['day'] as String?);
  }

  @override
  Object toSaved(StoryProgress state) => {'seen': state.seen.toList()..sort(), 'day': state.day};

  void markSeen(int chapter, DateTime now) => change(StoryProgress(seen: {...state.seen, chapter}, day: dailyDateKey(now)));
}

final storyProgressProvider = StateNotifierProvider<StoryProgressController, StoryProgress>((ref) {
  ref.watch(currentPlayerIdProvider);
  return StoryProgressController();
});

/// The movies play by themselves, but not in the middle of other tests.
final chapterMoviesOnProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Plays movie [chapter]; from now on it is seen.
Future<void> tellChapter(BuildContext context, WidgetRef ref, int chapter, {Offset? from}) async {
  final progress = ref.read(storyProgressProvider.notifier), online = ref.read(familyOnlineProvider);
  await progress.ready;
  if (!context.mounted) return;
  progress.markSeen(chapter, DateTime.now());
  final members = online.sharesPlanet ? online.family?.members ?? const [] : const [];
  await playChapter(context, chapter, from: from, panes: members.length < 2
      ? kPanesAlone
      : [
          for (final m in members)
            (name: m.name, lit: online.planet?.panes.containsKey(m.uid) ?? false, mine: m.uid == online.account?.uid),
        ]);
}
