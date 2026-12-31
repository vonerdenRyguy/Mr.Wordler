part of '../infinite_estate_screen.dart';

// "Where is Miss M?" (spec-49): a little movie for each part of the planet you
// reach (story/chapter_movies.dart).

extension _Chapters on _InfiniteEstateBodyState {
  /// The chapters you have come to. The Meadow is cleared from the start, so
  /// that one waits for a word of yours to stand there.
  Set<int> get _chaptersReached {
    // (A family's words can carry you past a region: its story still counts.)
    final furthest = (_bandsReached ?? const <int>{}).fold(0, math.max);
    final meadow = furthest > 1 || _myRuns.any((r) => r.positions.any((p) => _islandMap.bandAtIndex(p) == Band.meadow));
    return {0, if (meadow) 1, for (var r = 2; r <= furthest; r++) r, if (_lanternSeen) kEndingChapter};
  }

  /// The movie to play now, if any: never during your very first words.
  /// [arrived]: you just reached somewhere new.
  Future<int?> _chapterNow({bool arrived = false}) async {
    if (!mounted) return null;
    await ref.read(storyProgressProvider.notifier).ready;
    if (!mounted || !ref.read(chapterMoviesOnProvider) || _starActive || _nextStep != null) return null;
    final reached = _chaptersReached;
    return ref.read(storyProgressProvider).next(reached, DateTime.now(),
        // (The first word in the Meadow is an arrival too, for someone new.)
        arrived: arrived || (reached.length == 2 && reached.contains(1)));
  }

  Future<void> _tellChapter(int chapter) => _inTurn(() => tellChapter(context, ref, chapter));
}
