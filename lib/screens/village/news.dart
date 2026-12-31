part of '../infinite_estate_screen.dart';

// The news of the village (spec-45): what happened since you were last here,
// told by a villager in a little movie (screens/village_news.dart).

extension _News on _InfiniteEstateBodyState {
  // All that stands here now, for the news. The pictures are the town's own.
  List<NewsThing> _newsThings() {
    final mine = _livePlanet().villages.where((v) => v.slot == _slot).firstOrNull;
    if (mine == null) return const [];
    return [
      for (final t in TinyTown.of(mine).things)
        if (t.run case final run? when run < _structures.length)
          NewsThing(
            key: _structures[run].def.word,
            name: _structures[run].def.word.toLowerCase(),
            pic: t.pic,
            band: _islandMap.bandAtIndex(_middleOf(_structures[run].positions)),
            // The higher up the planet, the bigger the news.
            big: 20 + kMagicWords.indexWhere((m) => m.word == _structures[run].def.word),
            run: run,
          )
        else if (t.block case final home?)
          NewsThing(
            key: '#${home.kind.name}',
            name: home.kind.title.toLowerCase(),
            pic: t.pic,
            band: home.band,
            big: home.kind.index * 14 + 5,
            home: home.cell,
          ),
    ];
  }

  static int _middleOf(Iterable<int> cells) => cells.elementAt(cells.length ~/ 2);

  /// Looks once, as you arrive: is there enough to tell?
  void _lookForNews() {
    _countNewsVotes();
    if (!mounted || _restoring || _teller != null) return;
    // Two of them with something big to say go first. A question you answered
    // "not yet" yesterday waits when there is other news.
    final tale = _storyNow();
    final asked = _book.notes.askedOn == dailyDateKey(addCalendarDays(DateTime.now(), -1));
    if (tale != null && !(tale.canWait && asked)) return _update(() => _teller = tale);
    // Then the show everyone watches (spec-46), unless you left it halfway.
    final desk = _planetNewsNow()?.staff.first.who, show = desk == null ? null : ShowTale(desk);
    if (show != null && _book.notes.show?.left != newsSaturday(DateTime.now())) return _update(() => _teller = show);
    final news = villageNews(
      book: _book,
      now: DateTime.now(),
      things: _newsThings(),
      words: [..._everWords],
      busy: {for (final a in _openAsks()) if (a.who case final who?) who.id},
    );
    final next = news ?? tale ?? show;
    if (next != null) _update(() => _teller = next);
  }

  Future<void> _playNews([Offset? from]) async {
    final news = _teller;
    if (news == null || _planetBusy || _newsPlaying) return;
    _newsPlaying = true;
    playSfx(context, Sfx.whoosh);
    try {
      if (news is StoryTale) return await _playTale(news, from);
      if (news is ShowTale) return await _playPlanetNews(from);
      if (news is! VillageNews) return;
      final gift = await _inTurn(() => showMovie(context, MovieShow.news(news), from: from));
      if (!mounted) return;
      _update(() => _teller = null);
      _setBook(news.seen(_book, gift == null ? null : newsGiftById(gift)));
    } finally {
      _newsPlaying = false;
    }
  }

  // Where whoever has news waits for you on the planet: by the newest thing,
  // or by any other when it is about somebody.
  TownTeller? _tellerNow() {
    final news = _teller;
    if (news == null || _planetBusy || _placing != null || _restoring) return null;
    var run = news.run, home = news.home;
    if (run == null && home == null) {
      if (_structures.isNotEmpty) {
        run = 0;
      } else if (_homes.isNotEmpty) {
        home = _homes.first.cell;
      } else {
        return null;
      }
    }
    return (
      run: run,
      home: home,
      who: news.teller.id,
      label: news is ShowTale ? 'Planet News is on. Tap to watch.' : '${news.teller.name} has news. Tap to watch.',
      bubble: TellerBubble(teller: news.teller, still: ref.read(settingsProvider).reduceMotion),
      onTap: _playNews,
    );
  }

  Widget _newsPill() => Center(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: NewsPill(
            teller: _teller!.teller,
            title: _teller is ShowTale ? 'Planet News is on!' : null,
            still: ref.read(settingsProvider).reduceMotion,
            onTap: _playNews,
          ),
        ),
      );
}
