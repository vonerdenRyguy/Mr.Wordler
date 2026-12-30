part of '../infinite_estate_screen.dart';

// The story of two of them (town_story.dart, story_movies.dart): their dates,
// moving in together, the bigger house they ask for and a little one.

extension _Stories on _InfiniteEstateBodyState {
  // You helped one of the two: their date (or the day of getting ready) plays
  // at once, and you choose where they go.
  Future<void> _tellStory() async {
    final story = _book.story;
    if (_restoring || !mounted || story == null || !story.untold) return;
    final a = _book.byId(story.a), b = _book.byId(story.b);
    if (a == null || b == null) return;
    // Kept as told first, so nothing is ever shown twice.
    _setBook(_book.told());
    final movie = stepMovie(story, a, b, DateTime.now(),
        places: [for (final t in _newsThings()) if (!t.isHome) t],
        band: _livesIn[a.id]?.band ?? _bandOf(a.cell));
    await _inTurn(() => showMovie(context, MovieShow.story(movie, _rowsOf)));
  }

  Band _bandOf(int cell) => switch (_islandMap.bandAtIndex(cell)) { Band.deep => Band.sunnyShore, final band => band };

  // What two of them want to tell you, if anything.
  StoryTale? _storyNow() => storyTale(book: _book, now: DateTime.now(), homes: _homes, livesIn: _livesIn);

  Future<void> _playTale(StoryTale tale, Offset? from) async {
    final plot = tale.kind == TaleKind.needHouse ? await _plotFor(tale.need!, tale.home ?? tale.teller.cell, tale.a.id, tale.b.id) : null;
    if (!mounted) return;
    final choice = await _inTurn(() => showMovie(context, MovieShow.story(tale.movie(plot: plot != null), _rowsOf), from: from));
    if (!mounted) return;
    _update(() => _teller = null);
    _setBook(tale.seen(_book, choice, plot: plot));
    if (tale.baby case final baby?) {
      final name = await _inTurn(() => showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (_) => NameVillagerDialog(
                villager: baby, choices: nameChoicesFor(baby.id, girl: baby.girl, taken: {for (final n in _book.names) if (n != baby.name) n})),
          ));
      if (mounted && name != null) _setBook(_book.rename(baby.id, name));
    } else if (choice == 'build') {
      _goBuildHouse();
    }
  }

  // The house they asked for stands: they tell you so at once.
  void _houseReady() {
    if (!mounted || _restoring || _book.notes.want == null) return;
    final tale = _storyNow();
    if (tale != null && tale.kind == TaleKind.gotHouse) _update(() => _teller = tale);
  }

  /// To the spot for the house they asked for.
  void _goBuildHouse() {
    final want = _book.notes.want;
    if (want == null) return;
    final plot = want.plot;
    final at = plot != null ? plot.cells[plot.cells.length ~/ 2] : _livesIn[want.a]?.cell ?? _book.byId(want.a)?.cell;
    if (at == null) return;
    _centerWordsOn(at, 1.3);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 7),
        margin: EdgeInsets.fromLTRB(15, 0, 15, _RackTray.heightOn(context) + 10),
        content: Text(plot != null
            ? 'Fill the yellow squares with letters. All the words must be real!'
            : 'Fill a block of ${want.kind.size} letters. All the words must be real!'),
      ));
  }

  Future<BlockHome?> _plotFor(HomeKind kind, int near, String a, String b) async {
    final words = await loadWordList();
    if (!mounted) return null;
    return housePlot(
      board: ref.read(gridGameControllerProvider).boardCells,
      words: words,
      kind: kind,
      near: near,
      open: _mayBuildOn,
      avoid: _book.chosenByOthers({a, b, for (final k in _book.kidsOf(a)) k.id}, _livesIn),
      turn: _turn,
    );
  }

  // A village that moved, or built on the spot some other way: mark a new one.
  Future<void> _freshenPlot() async {
    final want = _book.notes.want;
    if (want == null || _restoring) return;
    final board = ref.read(gridGameControllerProvider).boardCells;
    if (want.plot case final plot? when plot.cells.any((i) => board[i] == null)) return;
    final near = _livesIn[want.a]?.cell ?? _book.byId(want.a)?.cell;
    if (near == null) return;
    final plot = await _plotFor(want.kind, near, want.a, want.b);
    if (!mounted || plot == null || !identical(_book.notes.want, want)) return;
    _setBook(_book.wanting(want.at(plot)));
  }

  // The marked squares in Build, until a letter stands on them.
  Widget? _plotMark(int index) {
    final plot = _book.notes.want?.plot;
    if (plot == null || !plot.contains(index) || ref.read(gridGameControllerProvider).boardCells[index] != null) return null;
    return const HousePlotMark();
  }
}
