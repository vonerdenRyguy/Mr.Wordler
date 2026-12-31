part of '../infinite_estate_screen.dart';

// Planet News in the village (spec-46): when it is on, what goes into it, the
// family's votes, and what stands here afterwards. The show itself is
// villagers/planet_news.dart and screens/planet_news_show.dart.

/// The one at the news desk is waiting for you to watch.
class ShowTale implements VillagerTale {
  const ShowTale(this.teller);

  @override
  final Villager teller;
  @override
  int? get run => null;
  @override
  int? get home => null;
}

extension _PlanetNews on _InfiniteEstateBodyState {
  // Who you are in the votes: your account in an online family, else the
  // player on this phone.
  String get _newsMe {
    final online = ref.read(familyOnlineProvider);
    return (_inOnlineFamily ? online.account?.uid : null) ?? ref.read(playersProvider).current.id;
  }

  // Every village on the planet, yours first.
  List<NewsPlace> _newsPlaces() {
    final data = _livePlanet(), online = _inOnlineFamily;
    NewsPlace place(GlobeVillage v) {
      final player = data.players[v.slot]!;
      return NewsPlace(
        id: v.mine ? _newsMe : player.id,
        name: v.name,
        slot: v.slot,
        me: v.mine,
        buildings: v.buildingRuns,
        words: newsWordsOn({
          for (final e in v.letters.entries)
            if (!v.loose.contains(e.key)) e.key: e.value,
        }, harborTurn(v.slot)),
        cleared: (v.mine ? _fog : data.others.where((o) => o.player.id == player.id).firstOrNull?.fog)?.clearedCount ?? 0,
        people: v.mine || !online
            ? const []
            : [for (final f in _familyFolk[v.slot] ?? const <TownFolk>[]) Villager(id: f.id, name: f.name, cell: 0, look: f.look)],
      );
    }

    return [
      for (final v in data.villages) if (v.mine) place(v),
      for (final v in data.villages) if (!v.mine) place(v),
    ];
  }

  // Everyone who can vote, you first.
  List<Player> _newsFamily() {
    final players = ref.read(playersProvider);
    if (!_inOnlineFamily) return [players.current, for (final p in players.players) if (p.id != players.current.id) p];
    final online = ref.read(familyOnlineProvider), me = _newsMe, mine = myPlanetPlayer(players.current, online);
    return [
      Player(id: me, name: mine.name, colorIndex: mine.colorIndex, look: mine.look),
      for (final m in online.family?.members ?? const <OnlineMember>[]) if (m.uid != me) familyPlayer(online, m.uid),
    ];
  }

  // The week as whoever you share it with has it so far.
  NewsWeek? _sharedWeek() {
    final week = _inOnlineFamily ? ref.read(familyOnlineProvider).news : ref.read(phoneNewsProvider);
    return week?.on == newsSaturday(DateTime.now()) ? week : null;
  }

  PlanetNews? _planetNewsNow({bool Function(String word)? real}) =>
      planetNews(book: _book, now: DateTime.now(), places: _newsPlaces(), week: _sharedWeek(), real: real);

  Future<void> _playPlanetNews(Offset? from) async {
    // Longest word of the week: a real one, and nothing rude.
    final (list, hidden) = await (loadWordList(), loadNotForKids()).wait;
    if (!mounted) return;
    bool real(String w) => list.contains(w.toLowerCase()) && !hidden.contains(w.toLowerCase());
    var news = _planetNewsNow(real: real);
    if (news == null) return _update(() => _teller = null);
    // The first of the family to watch picks the story for all of them. With no
    // internet you simply get your own.
    if (news.fresh) {
      final mine = news.week;
      _inOnlineFamily
          ? await ref
              .read(familyOnlineProvider.notifier)
              .claimNews(mine)
              .timeout(const Duration(milliseconds: 2500), onTimeout: () => null)
          : await ref.read(phoneNewsProvider.notifier).claim(mine);
      if (!mounted) return;
      if (_sharedWeek() != null) news = _planetNewsNow(real: real) ?? news;
    }
    final show = news, me = _newsMe, data = _livePlanet();
    NewsWeek? voted;
    final chosen = await _inTurn(() => showMovie(
          context,
          planetNewsShow(
            news: show,
            planet: data,
            family: _newsFamily(),
            folk: {..._familyFolk, data.mySlot: _folk()},
            vote: (end) {
              final now = _sharedWeek();
              final week = now != null && now.sameStory(show.week) ? now : show.week;
              unawaited(_sendNewsVote(show.week, end));
              return voted = week.voting(me, end);
            },
          ),
          from: from,
        ));
    if (!mounted) return;
    _update(() => _teller = null);
    final saturday = show.week.on, week = voted;
    if (chosen == null || week == null) {
      // Left halfway: it is still on, but other news goes first now.
      _setBook(_book.noting(_book.notes.copyWith(show: (_book.notes.show ?? const PlanetNewsMemory()).leaving(saturday))));
      return;
    }
    ref.read(portfolioProvider.notifier).addCurrency(kPlanetNewsCoins); // paid first, as a moment requires
    final sent = !_inOnlineFamily || (_sharedWeek()?.votes.containsKey(me) ?? false);
    _setBook(_book.noting(_book.notes.copyWith(
      show: show.seen(week, unsent: sent ? null : show.week.blank.voting(me, chosen)),
    )));
    final stay = week.stays.first;
    await _inTurn(() => showRewardMoment(
          context,
          title: 'Thanks for watching!',
          picture: CustomPaint(size: const Size(150, 150), painter: NewsStayPainter(stay)),
          message: '${stay.said} Look for it in your village.',
          coins: kPlanetNewsCoins,
        ));
  }

  Future<void> _sendNewsVote(NewsWeek week, String end) async {
    if (!_inOnlineFamily) return ref.read(phoneNewsProvider.notifier).vote(week, _newsMe, end);
    await ref.read(familyOnlineProvider.notifier).voteNews(week, end);
  }

  // More votes came in (or yours arrived at last): what stands here follows
  // whatever leads.
  void _countNewsVotes() {
    if (!mounted || _restoring) return;
    final had = _book.notes.show, now = _sharedWeek(), me = _newsMe;
    if (had == null || had.on != newsSaturday(DateTime.now())) return;
    var unsent = had.unsent, stays = had.stays;
    if (now != null && now.votes.containsKey(me)) {
      stays = now.stays;
      unsent = null;
    } else if (unsent != null) {
      if (now != null && !now.sameStory(unsent)) {
        unsent = null; // The family has another story; yours stays yours.
      } else if (unsent.votes[me] case final end?) {
        unawaited(_sendNewsVote(unsent, end));
      }
    }
    if (listEquals(stays, had.stays) && identical(unsent, had.unsent)) return;
    _setBook(_book.noting(_book.notes.copyWith(show: had.staying(stays, unsent: unsent))));
  }

  // What came of the last show stands by the building it was about, or by your
  // first one. [taken]: how many things stand by each building already.
  List<TownGift> _newsGifts(Map<String, int> taken) {
    final out = <TownGift>[];
    for (final stay in _book.notes.show?.stays ?? const <NewsStay>[]) {
      final own = _structures.indexWhere((b) => b.def.word == stay.word);
      final run = own >= 0 ? own : (_structures.isEmpty ? null : 0);
      if (run == null && _homes.isEmpty) break;
      final word = run == null ? '#' : _structures[run].def.word;
      final spot = taken[word] = (taken[word] ?? -1) + 1;
      out.add((
        run: run,
        home: run == null ? _homes.first.cell : null,
        spot: spot,
        big: 2,
        label: '${stay.said} From Planet News',
        build: (size) => CustomPaint(size: Size.square(size), painter: NewsStayPainter(stay)),
        onTap: () => _openNewsStay(stay),
      ));
    }
    return out;
  }

  Future<void> _openNewsStay(NewsStay stay) => showWordlerDialog<void>(
        context,
        title: 'From Planet News',
        icon: CustomPaint(size: const Size(88, 88), painter: NewsStayPainter(stay)),
        bodyText: '${stay.said}\nThe next show is on Saturday.',
        actions: [WordlerDialogAction('Good to know', () {})],
      );
}
