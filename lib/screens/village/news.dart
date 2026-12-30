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
    if (!mounted || _restoring || _teller != null) return;
    final news = villageNews(
      book: _book,
      now: DateTime.now(),
      things: _newsThings(),
      words: [..._everWords],
      busy: {for (final a in _openAsks()) if (a.who case final who?) who.id},
    );
    if (news != null) _update(() => _teller = news);
  }

  Future<void> _playNews([Offset? from]) async {
    final news = _teller;
    if (news == null || _planetBusy || _newsPlaying) return;
    _newsPlaying = true;
    playSfx(context, Sfx.whoosh);
    final gift = await _inTurn(() => showVillageNews(context, news, from: from));
    _newsPlaying = false;
    if (!mounted) return;
    _update(() => _teller = null);
    _setBook(news.seen(_book, gift));
  }

  // Where whoever has news waits for you on the planet: by the newest thing,
  // or by any other when it is about somebody.
  TownTeller? _tellerNow() {
    final news = _teller;
    if (news == null || _planetBusy || _placing != null || _restoring) return null;
    var run = news.thing?.run, home = news.thing?.home;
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
      label: '${news.teller.name} has news. Tap to watch.',
      bubble: TellerBubble(teller: news.teller, still: ref.read(settingsProvider).reduceMotion),
      onTap: _playNews,
    );
  }

  Widget _newsPill() => Center(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: NewsPill(
            teller: _teller!.teller,
            still: ref.read(settingsProvider).reduceMotion,
            onTap: _playNews,
          ),
        ),
      );
}
