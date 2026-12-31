part of '../infinite_estate_screen.dart';

// "Where is Miss M?" (spec-49): a little movie for each part of the planet you
// reach (story/chapter_movies.dart).

extension _Chapters on _InfiniteEstateBodyState {
  /// The chapters you have come to. The Meadow is cleared from the start, so
  /// that one waits for a word of yours to stand there.
  Set<int> get _chaptersReached {
    final further = (_bandsReached ?? const <int>{}).where((r) => r > 1).toSet();
    final meadow = further.isNotEmpty || _myRuns.any((r) => r.positions.any((p) => _islandMap.bandAtIndex(p) == Band.meadow));
    return {0, if (meadow) 1, ...further, if (_lanternSeen) kEndingChapter};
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
