part of '../infinite_estate_screen.dart';

// The people in your village: villagers moving in, their homes, their requests
// (the word jobs and the garden) and the presents they leave.

extension _People on _InfiniteEstateBodyState {
  void _setBook(VillagerBook book) {
    if (!mounted) return;
    setVillagerLooks(book.looks);
    _update(() => _bookNotifier.value = book);
    _houseVillagers();
    _handOutAsks();
    _saveVillage();
  }

  // Who lives where.
  void _houseVillagers() {
    if (!mounted) return;
    // Only this village's own villagers walk here: a neighbour's never
    // visit (Ryan, 2026-12-10: every village looked like it had a double).
    _livesIn = _book.homesIn(_homes);
  }

  List<String> _rowsOf(BlockHome home) {
    final board = ref.read(gridGameControllerProvider).boardCells;
    return rowsOfHome(home, (i) => board[i], _turn);
  }

  // Homes that grew just now: coins first, then the best of them drops into
  // place on the planet. [before] is what stood at the last reading.
  Future<void> _celebrateHomes(List<BlockHome> before) async {
    final paid = _homesPaid;
    final reached = homesReached(paid ?? const [], _homes);
    final coins = newHomeCoins(paid ?? const [], _homes);
    if (paid != null && listEquals(paid, reached)) return;
    _homesPaid = reached;
    ref.read(portfolioProvider.notifier).addCurrency(coins);
    await _saveVillage();
    if (!mounted || coins == 0) return;
    final fresh = [for (final h in _homes) if (!before.contains(h)) h]
      ..sort((a, b) => b.kind.index.compareTo(a.kind.index));
    if (fresh.isEmpty) return;
    final home = _InfiniteEstateBodyState._bestNewHome(before, _homes)!;
    final name = homeName(home, _wordRuns);
    final who = [for (final v in _book.villagers) if (_livesIn[v.id] == home) v.name];
    // A village from before homes: they were there all along.
    final old = paid == null && fresh.length > 1;
    unawaited(_inTurn(() => _dropMoment(
          home.cells,
          home.door(_turn),
          _homes.contains(home),
          () => showRewardMoment(
            context,
            ribbon: old ? 'Your letters remembered!' : 'A home grew!',
            title: old ? '${fresh.length} villager homes' : name,
            message: [
              if (old)
                'Your words had homes in them all along.'
              else
                who.isEmpty
                    ? 'Letters this close remember being walls. The lamps are lit for someone.'
                    : '${nameList(who)} ${who.length == 1 ? 'has' : 'have'} a home again.',
              if (!old && nextHomeLine(home.kind) != null) nextHomeLine(home.kind)!,
              if (nextChestLine(_built) case final next?) next,
            ].join('\n'),
            coins: coins,
            buttonLabel: 'Hooray!',
            sound: Sfx.building,
            lookThrough: true,
          ),
        )));
  }

  Future<void> _openHomeCard(BlockHome home) async {
    _update(() => _highlight = home.cells.toSet());
    await showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => HomeCard(
          home: home,
          name: homeName(home, _wordRuns),
          rows: _rowsOf(home),
          tile: myTileTint,
          residents: [
            for (final v in _book.villagers)
              if (_livesIn[v.id] == home) (id: v.id, name: v.name, best: v.bestFriend, harbor: null),
          ],
          onResident: (id) {
            Navigator.of(sheetContext).pop();
            _meetVillager(id);
          },
          onAllHomes: () {
            Navigator.of(sheetContext).pop();
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => HomesPage(reached: homesSoFar, band: home.band),
            ));
          },
          onBuild: () {
            Navigator.of(sheetContext).pop();
            _openWordsAt(home.door(_turn));
          },
        ),
      ),
    );
    if (mounted) _update(() => _highlight = const {});
  }

  // Whether you may put a letter on square [i].
  bool _mayBuildOn(int i) =>
      _seenFog.canSee(i) &&
      !_islandMap.isSeaIndex(i) &&
      !_islandMap.isReservedIndex(i) &&
      !_family.containsKey(i) &&
      !_onOthersGround(i) &&
      !(_underClouds(i) && _cloudsClosed);

  // The block's edge in Words, the way the board is turned on this harbor.
  Widget? _homeEdge(int i) {
    for (final h in _homes) {
      if (!h.contains(i)) continue;
      const bw = InfiniteEstateScreen.boardSize;
      final down = switch (_turn % 4) { 0 => bw, 1 => 1, 2 => -bw, _ => -1 };
      final right = switch (_turn % 4) { 0 => 1, 1 => -bw, 2 => -1, _ => bw };
      return HomeEdge(
        top: !h.contains(i - down),
        right: !h.contains(i + right),
        bottom: !h.contains(i + down),
        left: !h.contains(i - right),
      );
    }
    return null;
  }

  // The rings the player can already see (fog cleared somewhere), for wishes
  // about places. Looks at the area around home, where all the rings are.
  Set<Ring> _seenRings() {
    const bw = InfiniteEstateScreen.boardSize;
    final homeR = _harborIndex ~/ bw;
    final homeC = _harborIndex % bw;
    final seen = <Ring>{};
    for (var dr = -110; dr <= 110 && seen.length < 4; dr += 2) {
      for (var dc = -110; dc <= 110; dc += 2) {
        if (homeR + dr < 0 || homeR + dr >= bw || homeC + dc < 0 || homeC + dc >= bw) continue;
        final idx = (homeR + dr) * bw + homeC + dc;
        if (!_seenFog.isCleared(idx)) continue;
        seen.add(_islandMap.ringAtIndex(idx));
      }
    }
    return seen;
  }

  Wish _newWishFor(int homeCell, List<WordRun> runs, {Wish? previous}) {
    return chooseWish(
      ref.read(settingsProvider).wordLevel,
      math.Random(),
      seenRings: _seenRings(),
      previous: previous,
      alreadyMet: (w) => runs.any((r) => wishMetBy(w, r, homeCell: homeCell, ringAt: _islandMap.ringAtIndex)),
    );
  }

  // [tile]'s villager moves in and gets a name. False: the page has closed.
  Future<bool> _welcome(SpecialTile tile, String word, List<WordRun> runs) async {
    final names = nameChoicesFor(tile.id, girl: bornGirl(tile.id), taken: _book.names);
    final villager = Villager(
      id: tile.id,
      name: names.first,
      cell: tile.cell,
      movedInWord: word,
      wish: _newWishFor(tile.cell, runs),
    );
    _setBook(_book.moveIn(villager).came(villager.id, DateTime.now()));
    final name = await _inTurn(() => showMoveIn(context, villager: villager, word: word, nameChoices: names));
    if (!mounted || name == null) return false;
    _setBook(_book.rename(villager.id, name));
    return true;
  }

  // Villagers: anyone whose square now holds a letter of a real word moves
  // in; wishes whose day has come arrive; wishes the board now answers come
  // true. All three work from the words on the board, so an older village
  // (or a word that was already there) counts too.
  Future<void> _processVillagers(List<WordRun> runs) async {
    // 1. Move in: the very first at once, everyone after that the day after you
    // found them, one a day.
    for (final tile in _islandMap.villagers) {
      if (_book.isMet(tile.id) || _book.isPacking(tile.id)) continue;
      // A word of 3+ letters, so a 2-letter word on the way to a longer one
      // doesn't interrupt the player.
      final hit = runs.where((r) => r.word.length >= 3 && r.positions.contains(tile.cell)).toList();
      if (hit.isEmpty) continue;
      final word = hit.first.word;
      if (_book.isEmpty) {
        if (!await _welcome(tile, word, runs)) return;
        continue;
      }
      final ahead = _book.notes.packing.length;
      _setBook(_book.pack(tile.id, word, DateTime.now()));
      await _inTurn(() => showPacking(context, tile.id, word, ahead: ahead));
      if (!mounted) return;
    }
    if (_book.arriving(DateTime.now()) case final guest?) {
      final tile = _islandMap.villagers.where((t) => t.id == guest.id).firstOrNull;
      if (tile == null) {
        // Not on this planet any more: nobody waits behind them.
        _setBook(_book.came(guest.id, DateTime.now()));
      } else if (!await _welcome(tile, guest.word, runs)) {
        return;
      }
    }
    if (_book.isEmpty) return;

    // 2. Wishes that were waiting for today.
    final now = DateTime.now();
    final refreshed = _book.refreshWishes(now, (v) => _newWishFor(v.cell, runs));
    if (refreshed.villagers.where((v) => v.wish != null).length != _book.villagers.where((v) => v.wish != null).length) {
      _setBook(refreshed);
    }

    // 3. Wishes that came true.
    final checked = _book.checkWishes(runs, now: now, ringAt: _islandMap.ringAtIndex);
    final result = (
      book: checked.book,
      // Someone with a home of their own is a little more generous.
      granted: [for (final g in checked.granted) g.withHome(_livesIn[g.villager.id]?.kind.wishBonus ?? 0)],
    );
    if (result.granted.isEmpty) return _tellStory();
    _setBook(result.book);
    final portfolio = ref.read(portfolioProvider.notifier);
    for (final g in result.granted) {
      portfolio.addCurrency(g.coins); // paid first, as a moment requires
    }
    for (final g in result.granted) {
      await _inTurn(() => showWishGranted(context, g));
      if (!mounted) return;
    }
    for (final g in result.granted) {
      await _giveXp(g.xp);
    }
    await _tellStory();
  }

  // A villager tapped in the village: their news first, else their card.
  void _meetVillager(String id) =>
      _teller?.teller.id == id ? unawaited(_playNews()) : unawaited(showVillagerCard(context, this, id));

  // Outlines through the fog for everything not found yet, and villagers not
  // met yet.
  List<GroundMark> _markers() => [
        for (final sp in _islandMap.specials)
          if (sp.kind == SpecialKind.villager ? !_book.isMet(sp.id) && !_book.isPacking(sp.id) : !_foundSpecials.contains(sp.id))
            GroundMark(sp.cell, specialMarkerColor(sp.kind),
                seen: _seenFog.canSee(sp.cell), find: findScene(sp, _islandMap.bandAtIndex(sp.cell), _slot)),
      ];

  // Your own villagers, for the town.
  List<TownFolk> _folk() => [
        for (final v in _book.villagers)
          TownFolk(
              id: v.id,
              name: v.name,
              best: v.bestFriend,
              home: _livesIn[v.id],
              wish: v.wish?.describe(),
              hearts: v.hearts,
              partner: v.partner,
              pal: _book.notes.palOf(v.id),
              look: v.look),
      ];

  // Words view: a villager stands still on an empty square beside their word.
  Map<int, String> _standCells() {
    final board = ref.read(gridGameControllerProvider).boardCells;
    const bw = InfiniteEstateScreen.boardSize;
    final out = <int, String>{};
    for (final v in _book.villagers) {
      var spot = v.cell;
      if (board[v.cell] != null) {
        // On the painted land, never over a house's roof, foot or letters.
        if (_sceneOn) {
          final open = _openGrassBy(v.cell, out);
          if (open != null) {
            out[open] = v.id;
            continue;
          }
        }
        for (final d in const [1, bw, -1, -bw, bw + 1, bw - 1, -bw + 1, -bw - 1]) {
          final n = v.cell + d;
          if (n >= 0 && n < board.length && board[n] == null && !out.containsKey(n)) {
            spot = n;
            break;
          }
        }
      }
      out[spot] = v.id;
    }
    return out;
  }

  // The nearest square to stand on by [cell], with no letter on it or just
  // above it, and clear of every house.
  int? _openGrassBy(int cell, Map<int, String> taken) {
    final board = ref.read(gridGameControllerProvider).boardCells;
    const bw = InfiniteEstateScreen.boardSize;
    final at = screenOfBoard(cell ~/ bw, cell % bw, _turn, bw);
    int? on(int r, int c) => r < 0 || c < 0 || r >= bw || c >= bw ? null : boardIndexAtScreen(r, c, _turn, bw);
    final housed = {for (final h in _homes) ...h.cells, for (final b in _structures) ...b.positions};
    int? best;
    var near = 1 << 20;
    for (var dr = -3; dr <= 3; dr++) {
      for (var dc = -3; dc <= 3; dc++) {
        final r = at.row + dr, c = at.col + dc;
        final here = on(r, c);
        if (here == null || board[here] != null || taken.containsKey(here) || _family.containsKey(here)) continue;
        if (_islandMap.isSeaIndex(here) || !_seenFog.isCleared(here) || _islandMap.specialAt(here) != null) continue;
        if (on(r - 1, c) case final up? when board[up] != null) continue;
        if ([(1, 0), (2, 0), (-1, 0)].any((d) => housed.contains(on(r + d.$1, c + d.$2)))) continue;
        final far = dr * dr + dc * dc;
        if (far < near) {
          near = far;
          best = here;
        }
      }
    }
    return best;
  }

  Widget? _wordsMarker(
      int index, Map<int, String> standing, Map<int, ({String name, bool lit, Color color})> panes) {
    if (!_sceneOn) {
      if (_homeEdge(index) case final edge?) return edge;
    }
    if (portTile(_portNow(), index) case final tile?) return tile;
    if (_plotMark(index) case final mark?) return mark;
    // An empty Lantern pane: tap it for the Lantern. The picture takes no
    // touches, so a letter can still be dropped there.
    if (panes[index] case final pane? when ref.read(gridGameControllerProvider).boardCells[index] == null) {
      if (_family.containsKey(index) || (_underClouds(index) && _cloudsClosed)) return null;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _openLantern,
        child: Semantics(
          button: true,
          label: '${pane.name} Lantern pane, ${pane.lit ? 'lit' : 'dark'}',
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: pane.lit ? pane.color : const Color(0xCC4A5568),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: WColors.sun, width: 3),
                ),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(pane.lit ? Icons.wb_sunny : Icons.wb_incandescent_outlined,
                        color: pane.lit ? WColors.ink : WColors.sun, size: 24),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (_starStart && index == _starCell && ref.read(gridGameControllerProvider).boardCells[index] == null) {
      return GoldStarMark(quiet: _starDone);
    }
    final id = standing[index];
    if (id != null) {
      final v = _book.byId(id)!;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _meetVillager(id),
        child: Semantics(
          button: true,
          label: '${v.name}, ${isKid(id) ? 'a child. Tap to say hello.' : 'villager. Tap for their wish.'}',
          child: _teller?.teller.id == id
              ? Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
                  if (_sceneOn)
                    CustomPaint(painter: _StandingVillager(v.id, v.bestFriend))
                  else
                    FittedBox(child: Padding(padding: const EdgeInsets.all(4), child: VillagerFace(id: v.id, name: v.name, size: 44))),
                  const Align(
                    alignment: Alignment.topRight,
                    child: FractionallySizedBox(
                      widthFactor: .5,
                      heightFactor: .5,
                      child: FittedBox(child: Icon(Icons.sms_rounded, color: WColors.coral, shadows: [Shadow(color: WColors.ink, blurRadius: 2)])),
                    ),
                  ),
                ])
              : _sceneOn
              ? CustomPaint(painter: _StandingVillager(v.id, v.bestFriend))
              : FittedBox(child: Padding(padding: const EdgeInsets.all(4), child: VillagerFace(id: v.id, name: v.name, size: 44, happy: v.bestFriend))),
        ),
      );
    }
    final sp = _islandMap.specialAt(index);
    if (sp == null) return null;
    final unfound = sp.kind == SpecialKind.villager ? !_book.isMet(sp.id) && !_book.isPacking(sp.id) : !_foundSpecials.contains(sp.id);
    if (!unfound) return null;
    if (_family.containsKey(index)) return null;
    final seen = _seenFog.canSee(index);
    if (_sceneOn) {
      final find = findScene(sp, _islandMap.bandAtIndex(index), _slot);
      return IgnorePointer(
        child: Semantics(
          label: 'Something to find: ${find.label}',
          child: CustomPaint(painter: _FindOnSquare(find, seen), size: Size.infinite),
        ),
      );
    }
    final color = specialMarkerColor(sp.kind);
    return IgnorePointer(
      child: Center(
        child: FractionallySizedBox(
          widthFactor: 0.6,
          heightFactor: 0.6,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withOpacity(seen ? 0.3 : 0.15),
              border: Border.all(color: color.withOpacity(seen ? 0.95 : 0.5), width: 2.5),
            ),
          ),
        ),
      ),
    );
  }

  void _openVillagersPage() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VillagerAlbumPage(host: this)));
  }

  /// [who] was just helped at [word]: they promise a present. The first
  /// time ever, a note says what that means.
  Future<void> _promisePresent(Villager who, String word) async {
    final presents = ref.read(presentsProvider.notifier);
    final first = (ref.read(presentsProvider)?.nextId ?? 1) == 1;
    final promised = await presents.promise(who.id, word, DateTime.now(), bestFriend: who.bestFriend);
    if (!mounted || !promised || !first) return;
    await showWordlerDialog<void>(
      context,
      title: '${who.name} will leave you a present',
      icon: Image.asset(kPresentAsset, width: 72, height: 72),
      bodyText: 'Villagers you help say thank you with a present. In a little while it will be '
          'waiting by the ${word.toLowerCase()}. Tap it to open it!',
      actions: [WordlerDialogAction('Got it', () {})],
    );
  }

  /// Ready presents (wiggling, tap to open) and keepsakes by their buildings.
  List<TownGift> _townGifts(bool reduce) {
    final data = ref.read(presentsProvider);
    final spots = <String, int>{}, out = <TownGift>[];
    int runOf(String word) => _structures.indexWhere((b) => b.def.word == word);
    void addFreeLetter() {
      if (!_hasWell || _wellWait > Duration.zero) return;
      out.add((
        run: runOf('WELL'),
        home: null,
        big: 1,
        spot: spots['WELL'] = (spots['WELL'] ?? -1) + 1,
        label: 'A free letter. Tap to take it',
        build: (size) => FreeLetterDrop(size: size),
        onTap: _drawFromWell,
      ));
    }

    if (data == null) {
      addFreeLetter();
      return [...out, ..._newsGifts(spots), ..._drawings(spots)];
    }
    final now = DateTime.now();
    for (final k in data.kept) {
      final run = runOf(k.word);
      if (run < 0) continue;
      final spot = spots[k.word] = (spots[k.word] ?? -1) + 1;
      final name = _book.byId(k.from)?.name;
      out.add((
        run: run,
        home: null,
        big: 1,
        spot: spot,
        label: name == null ? k.what.label : '${k.what.label} from $name',
        build: (size) => Image.asset(k.what.asset, width: size, height: size, fit: BoxFit.contain),
        onTap: null,
      ));
    }
    for (final p in data.readyBy(now)) {
      final run = runOf(p.word);
      if (run < 0) continue;
      final spot = spots[p.word] = (spots[p.word] ?? -1) + 1;
      final name = _book.byId(p.from)?.name ?? 'a friend';
      out.add((
        run: run,
        home: null,
        big: 1,
        spot: spot,
        label: 'A present from $name. Tap to open',
        build: (size) => WigglingPresent(size: size, reduceMotion: reduce),
        onTap: () => _openPresent(p),
      ));
    }
    addFreeLetter();
    return [...out, ..._newsGifts(spots), ..._drawings(spots)];
  }

  // What you and your family drew for each other (play/hung_drawings.dart).
  List<TownGift> _drawings(Map<String, int> taken) {
    final table = ref.read(playTableProvider);
    return drawingGifts(
      table,
      table.me.id,
      buildings: [for (final b in _structures) b.def.word],
      taken: taken,
      onTap: (t) => showDrawing(context, ref, t),
    );
  }

  Future<void> _openPresent(Present waiting) async {
    if (_planetBusy) return;
    final first = (ref.read(presentsProvider)?.opened ?? 0) == 0;
    final p = await ref.read(presentsProvider.notifier).open(waiting.id);
    if (p == null || !mounted) return;
    final name = _book.byId(p.from)?.name ?? 'A friend';
    switch (p.kind) {
      case PresentKind.letter:
        ref.read(gridGameControllerProvider.notifier).addGiftLetter(p.letter ?? 'E');
        unawaited(_saveVillage());
      case PresentKind.coins:
        ref.read(portfolioProvider.notifier).addCurrency(p.amount); // paid first, as a moment requires
      case PresentKind.xp || PresentKind.keepsake:
        break;
    }
    _update(() => _planetBusy = true);
    await showPresentOpening(context, p,
        name: name,
        reduceMotion: ref.read(settingsProvider).reduceMotion,
        sound: ref.read(soundProvider),
        first: first);
    if (!mounted) return;
    _update(() => _planetBusy = false);
    if (p.kind == PresentKind.xp) await _giveXp(p.amount);
  }

  /// Today's open requests (word_asks.dart): the building, and who waits by
  /// it (null while nobody has moved in).
  List<({int run, String word, Villager? who})> _openAsks() {
    if (_restoring) return const [];
    return [
      for (final e in ref.read(openAsksProvider).entries)
        if (_structures.indexWhere((b) => b.def.word == e.value) case final run when run >= 0)
          if (_book.byId(e.key) case final who when who != null || (e.key == kNobody && e.value != 'GARDEN'))
            (run: run, word: e.value, who: who),
    ];
  }

  ({int run, String word, Villager? who})? _askAt(String word) =>
      _openAsks().where((a) => a.word == word).firstOrNull;

  // One request for each villager without one, once the village is read.
  void _handOutAsks() {
    if (!mounted || _restoring || _structures.isEmpty) return;
    unawaited(ref.read(presentsProvider.notifier).tidy({for (final b in _structures) b.def.word}));
    unawaited(ref.read(wordAsksProvider.notifier).handOutToday(
        [for (final v in _book.grownUps) v.id], [for (final b in _structures) b.def.word], DateTime.now()));
  }

  /// Opens the request at [word]. After the first one of the day there is no !
  /// over anybody else.
  void _openAsk(String word) {
    unawaited(ref.read(wordAsksProvider.notifier).wentToSee(DateTime.now()));
    if (word == 'GARDEN') {
      _needGarden();
    } else if (jobFor(word) case final kind?) {
      _openWordJob(kind);
    }
  }

  Future<void> _openWordJob(WordJobKind kind) async {
    unawaited(ref.read(wordAsksProvider.notifier).wentToSee(DateTime.now()));
    final who = _askAt(kind.building)?.who;
    final round = ref.read(wordJobsProvider)?.roundsToday(kind, DateTime.now()) ?? 0;
    Kindness? kindness;
    var helped = false;
    await showVillageSheet<void>(
      context,
      WordJobCard(
        kind: kind,
        who: who?.name,
        round: round,
        onDone: () {
          if (!ref.read(wordJobsProvider.notifier).finish(kind, DateTime.now(), round: round)) {
            return (coins: 0, heart: false);
          }
          helped = true;
          if (who != null) kindness = _beKind(who.id);
          final coins = round > 0 ? kLaterRoundCoins : kWordJobCoins;
          ref.read(portfolioProvider.notifier).addCurrency(coins);
          return (coins: coins, heart: kindness?.gained ?? false);
        },
      ),
    );
    if (!mounted) return;
    if (kindness != null) await _tellKindness(who!.id, kindness!);
    if (helped && who != null && mounted) await _promisePresent(who, kind.building);
  }

  /// [id] was helped just now: their heart, and the story they are in. A best
  /// friend's present is paid here, before its moment.
  Kindness _beKind(String id) {
    final kindness = _book.thank(id, DateTime.now());
    if (!identical(kindness.book, _book)) _setBook(kindness.book);
    if (kindness.becameBestFriend) ref.read(portfolioProvider.notifier).addCurrency(kBestFriendCoins);
    return kindness;
  }

  /// What came of it: a full heart, a best friend, the next step of a story.
  Future<void> _tellKindness(String id, Kindness kindness) async {
    final v = _book.byId(id);
    if (v == null || !mounted) return;
    if (kindness.becameBestFriend) {
      await _bestFriendMoment(v);
    } else if (kindness.newHeart) {
      await _inTurn(() => showNewHeart(context, v));
    }
    if (mounted) await _tellStory();
  }

  Future<void> _bestFriendMoment(Villager who) async {
    await showRewardMoment(
      context,
      ribbon: 'Best friends!',
      title: '${who.name} loves your village',
      message: '${who.name} is now your best friend and brought a present!',
      coins: kBestFriendCoins,
      picture: VillagerFace(id: who.id, name: who.name, size: 80, happy: true),
      buttonLabel: 'Hooray!',
    );
  }

  /// Today's job: the first GARDEN, and who asks; null when nobody asks there
  /// today, or it is done.
  ({int run, Villager who})? _gardenNeed() {
    final garden = ref.read(gardenProvider), now = DateTime.now();
    if (_restoring || garden == null || garden.doneToday(now) || _book.isEmpty) return null;
    final run = _structures.indexWhere((b) => b.def.word == 'GARDEN');
    if (run < 0) return null;
    final who = _askAt('GARDEN')?.who;
    return who == null ? null : (run: run, who: who);
  }

  Future<void> _needGarden() async {
    final need = _gardenNeed();
    if (need == null || _planetBusy) return;
    final go = await showVillageSheet<bool>(context, GardenNeedCard(name: need.who.name));
    if (go == true && mounted) await _helpGarden();
  }

  Future<void> _helpGarden() async {
    final need = _gardenNeed();
    if (need == null || _planetBusy) return;
    unawaited(ref.read(wordAsksProvider.notifier).wentToSee(DateTime.now()));
    unawaited(loadLocalMeanings()); // (ready by the time they ask)
    final mine = _livePlanet().villages.where((v) => v.slot == _slot).firstOrNull;
    if (mine == null) return;
    final town = TinyTown.of(mine), thing = town.things.where((t) => t.run == need.run).firstOrNull;
    final garden = ref.read(gardenProvider.notifier);
    if (thing == null || garden.begin(DateTime.now(), wordLevel, need.who.id) == null) return;
    // They stand by its front corner.
    final at = thing.far + town.front * 1.75 + town.right * 1.1;
    Future<void> look(GardenStage stage) {
      final (pose, held, down, zoom) = switch (stage) {
        GardenStage.ask => ('wave', null, 2.6, 1.35),
        GardenStage.grow => ('idle_f', null, 4.6, 1.0),
        GardenStage.bloom => ('cheer', 'bunch', 3.4, 1.35),
      };
      _update(() => _helper = (id: need.who.id, at: at, pose: pose, held: held));
      return _globe.currentState?.walkToSpot(thing.far + town.front * down, kTownZoom * zoom,
              closer: true, milliseconds: stage == GardenStage.ask ? 1100 : 600) ??
          Future.value();
    }

    _update(() => _planetBusy = true);
    await look(GardenStage.ask);
    if (!mounted) return;
    Kindness? kindness;
    var gardenHelped = false;
    final reduce = ref.read(settingsProvider).reduceMotion;
    await Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      transitionDuration: Duration(milliseconds: reduce ? 0 : 220),
      reverseTransitionDuration: Duration(milliseconds: reduce ? 0 : 160),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      pageBuilder: (_, __, ___) => GardenJobScreen(
        name: need.who.name,
        onStage: (stage) {
          if (mounted) look(stage);
        },
        onDone: () {
          if (!garden.finish(DateTime.now())) return (coins: 0, heart: false);
          gardenHelped = true;
          ref.read(portfolioProvider.notifier).addCurrency(kGardenCoins);
          kindness = _beKind(need.who.id);
          return (coins: kGardenCoins, heart: kindness!.gained);
        },
      ),
    ));
    if (!mounted) return;
    if (kindness != null) await _tellKindness(need.who.id, kindness!);
    if (gardenHelped && mounted) await _promisePresent(need.who, 'GARDEN');
    if (!mounted) return;
    _update(() {
      _helper = null;
      _planetBusy = false;
    });
    await _globe.currentState?.walkToSpot(thing.far, kHouseZoom);
  }
}
