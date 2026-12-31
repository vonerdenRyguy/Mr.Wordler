part of '../infinite_estate_screen.dart';

// What you find and what you get for it: clearing fog, chests and shrines,
// regions, new buildings, coins, XP and the moments that show them.

extension _Rewards on _InfiniteEstateBodyState {
  // Words from before the fog stood further off clear as much as new ones do.
  // Nothing is paid for it.
  bool _widenFog() {
    if (!mounted) return false;
    final level = ref.read(settingsProvider).wordLevel;
    final cells = [
      for (final run in _myRuns)
        if (wordClearsFog(run, ringAt: _islandMap.climbRingAt, isWater: _islandMap.isWaterIndex, level: level))
          ...run.positions,
    ];
    final wider = _fog.clearAround(cells, radius: clearRadius(level));
    if (wider.clearedCount == _fog.clearedCount) return false;
    _update(() => _fog = wider);
    return true;
  }

  // spec-15: process fog clearing, XP, and special tile activation after
  // any board change. Called from _refreshStructures once currentWordRuns
  // has the latest valid words.
  //
  // - Clears fog around any run that satisfies wordClearsFog.
  // - Awards XP for words never spelled before (xpFor in explore_rules.dart).
  // - Activates special tiles that sit under any new cell:
  //     treasure chest  → 20 coins
  //     golden square   → marks the cell as golden (boosts XP formula)
  //     shrine          → its gift starts at once, and a moment says what it is
  //     boulder/landmark → noted in foundSpecials (rewards in later commits)
  // - Updates _everUsed and _everWords so each reward fires only once.
  Future<void> _processExploreRewards(List<WordRun> runs, Set<int> placed) async {
    if (runs.isEmpty) return;
    final level = ref.read(settingsProvider).wordLevel;
    final radius = clearRadius(level);
    final board = ref.read(gridGameControllerProvider).boardCells;

    var fogChanged = false;
    var newXp = 0;
    var newCoins = 0;
    final newlyActivated = <String>[];
    final newShrines = <ShrineKind>[];
    String? hint;
    // spec-19: towards the family's week: squares nobody had cleared, and
    // new words of 4 or more letters.
    final family = _inOnlineFamily;
    final seenBefore = family ? _seenFog.clearedCount : 0;
    var longWords = 0;
    final todayWords = <String>[];
    final meadowBefore = _everUsed.any(_inMeadow);

    for (final run in runs) {
      // spec-19: a family member's letter in your word earns you nothing, but
      // your word does reach what lies under it.
      final reached = run.positions.where((p) => !_everUsed.contains(p)).toList();
      final theirs = {for (final p in run.positions) if (board[p] == null) p};

      // spec-36: a riddle stone opens when its answer is spelled over it.
      for (final cell in run.positions) {
        final tablet = _islandMap.specialAt(cell);
        if (tablet == null || tablet.kind != SpecialKind.lore) continue;
        final lore = loreTabletById(tablet.id);
        if (lore == null || _foundSpecials.contains(tablet.id)) continue;
        if (run.word.toUpperCase() != lore.answer) continue;
        _foundSpecials = {..._foundSpecials, tablet.id};
        newlyActivated.add(tablet.id);
        newCoins += kLoreCoins;
        newXp += kLoreXp;
        _newLore.add(lore);
      }
      final newCells = reached.where((p) => !theirs.contains(p)).toList();
      // ── XP ──────────────────────────────────────────────────────────────
      // Only a word never spelled before counts: for XP, for today's list and
      // for the family's week. On old squares it has to be laid just now.
      final isNew =
          !_everWords.contains(run.word) && (newCells.isNotEmpty || run.positions.any(placed.contains));
      if (isNew) {
        todayWords.add(run.word);
        newXp += xpFor(
          run: run,
          everUsed: theirs.isEmpty ? _everUsed : {..._everUsed, ...theirs},
          everWords: _everWords,
          goldenCells: _goldenCells,
          hasGoldenLetter: false, // golden letter tiles tracked in a later commit
        );
        if (run.word.length >= 4) longWords++;
        _everWords = {..._everWords, run.word};
      }
      if (newCells.isEmpty) continue;

      // ── Fog clearing ────────────────────────────────────────────────────
      final clears = wordClearsFog(
        run,
        ringAt: _islandMap.climbRingAt,
        isWater: _islandMap.isWaterIndex,
        level: level,
      );
      if (clears) {
        final before = _fog.clearedCount;
        _fog = _fog.clearAround(run.positions, radius: radius);
        if (_fog.clearedCount != before) fogChanged = true;
      } else if (_fog.clearAround(run.positions, radius: radius).clearedCount != _fog.clearedCount) {
        // There was fog to clear here: say why it stayed.
        hint = fogNote(run, ringAt: _islandMap.climbRingAt, isWater: _islandMap.isWaterIndex, level: level);
      }

      // ── Specials ────────────────────────────────────────────────────────
      for (final cell in reached) {
        final special = _islandMap.specialAt(cell);
        if (special == null) continue;
        if (special.kind == SpecialKind.villager || special.kind == SpecialKind.lore) continue; // villagers: their book; tablets: above
        if (_foundSpecials.contains(special.id)) continue;
        _foundSpecials = {..._foundSpecials, special.id};
        newlyActivated.add(special.id);
        switch (special.kind) {
          case SpecialKind.chest:
            newCoins += 20;
          case SpecialKind.goldenSquare:
            _goldenCells.add(cell); // already there, but ensures mutable set
          case SpecialKind.boulder:
            newXp += 10;
          case SpecialKind.landmark:
            newCoins += 50;
          case SpecialKind.shrine:
            final kind = special.shrine!;
            _shrines = {..._shrines, kind};
            newShrines.add(kind);
          case SpecialKind.villager:
          case SpecialKind.lore:
            break;
        }
      }

      // ── Track usage ─────────────────────────────────────────────────────
      _everUsed = {..._everUsed, ...run.positions.where((p) => !theirs.contains(p))};
    }

    if (family && (longWords > 0 || fogChanged)) {
      unawaited(ref.read(familyOnlineProvider.notifier).addGoalProgress(
            fog: fogChanged ? _seenFog.clearedCount - seenBefore : 0,
            words: longWords,
          ));
    }

    if (todayWords.isNotEmpty) unawaited(_countToday(todayWords, quiet: hint != null && !fogChanged));
    if (newXp <= 0 && newCoins <= 0 && !fogChanged && newlyActivated.isEmpty)  return;

    if (newXp > 0) {
      ref.read(portfolioProvider.notifier).addXp(newXp);
      _showXpFloat(newXp);
    }
    if (hint != null && !fogChanged) showLandingHint(ref, hint);
    if (newShrines.isNotEmpty) _useShrines();
    if (newCoins > 0) ref.read(portfolioProvider.notifier).addCurrency(newCoins);
    if (fogChanged) _update(() {}); // redraw fog overlay
    // Regions reached are your own climbing, not the family's.
    final reached = fogChanged ? regionsCleared(_fog).difference(_bandsReached ?? const {}) : const <int>{};
    _bandsReached = {...?_bandsReached, ...reached};
    final celebrate = reached.isNotEmpty && !_bandsQuiet;
    if (celebrate) {
      ref.read(portfolioProvider.notifier).addCurrency(kRegionCoins * reached.length);
    }
    await _saveVillage();
    if (await _chapterNow(arrived: celebrate || (!meadowBefore && _everUsed.any(_inMeadow))) case final chapter?) await _tellChapter(chapter);
    if (!mounted) return;
    if (celebrate) await _celebrateRegion(reached);
    if (!mounted) return;
    for (final shrine in newShrines) {
      final cell = _shrineCell(shrine);
      Future<void> moment() => showRewardMoment(
            context,
            ribbon: 'You found a shrine!',
            title: shrine.displayName,
            message: '${shrine.gift}\nTap it on the planet once a day.',
            buttonLabel: 'Hooray!',
            sound: Sfx.magic,
            // The real one stands above the card, so no picture on it.
            picture: cell == null
                ? BuildingPicture(shrine.pic, fallback: const Icon(Icons.auto_awesome, size: 96, color: WColors.sun))
                : null,
            lookThrough: true,
          );
      // It rises on the planet, where it will stand.
      await _inTurn(() => cell == null ? moment() : _dropOnPlanet([cell], cell, moment));
      if (!mounted) return;
    }
    await _showNewLore();
    if (!mounted) return;

    if (newXp > 0) await _payLevels();
  }

  // spec-22 E: +50 coins, once, for every building of a region. Already paid
  // before the moment opens; one moment at a time.
  Future<void> _checkRegionsDone() async {
    final done = newlyDoneRegions(_discoveredWords, _regionsDone);
    if (done.isEmpty || !mounted) return;
    _regionsDone = {..._regionsDone, ...done};
    ref.read(portfolioProvider.notifier).addCurrency(regionDoneCoins * done.length);
    await _saveVillage();
    for (final reach in done.toList()..sort()) {
      final band = kBuildingBands[reach];
      await _inTurn(() => showRewardMoment(
            context,
            ribbon: 'Region complete!',
            title: 'Every ${band.displayName} building!',
            message: 'You built all ${buildingsOf(band).length} of them.',
            coins: regionDoneCoins,
            buttonLabel: 'Hooray!',
          ));
    }
  }

  // The first time cleared land reaches a region (spec-18b); already paid.
  Future<void> _celebrateRegion(Set<int> reached) async {
    final furthest = reached.reduce(math.max);
    final shapes = furthest < kBuildingBands.length ? buildingsOf(kBuildingBands[furthest]).length : 0;
    final keeper = kKeepers[furthest.clamp(0, kKeepers.length - 1)];
    final beacon = _beacon(furthest);
    await _inTurn(() => showRewardMoment(
          context,
          ribbon: 'New region!',
          title: 'You reached ${reachName(furthest)}!',
          message: (shapes > 0
                  ? 'New land, and $shapes new buildings to find here. See them on Me.'
                  : '${keeper.name} is glad you came.') +
              (beacon == null
                  ? ''
                  : ' You can see the ${beacon.landmark!.displayName} in ${reachName(furthest + 1)}.'),
          picture: ChapterBanner(reach: furthest, shapes: shapes),
          coins: kRegionCoins * reached.length,
        ));
  }

  Future<void> _showNewLore() async {
    if (_newLore.isEmpty) return;
    final pages = List<LoreTablet>.of(_newLore);
    _newLore.clear();
    for (final t in pages) {
      await _inTurn(() => showRewardMoment(
            context,
            ribbon: 'Riddle solved!',
            title: t.answer,
            message: t.page,
            coins: kLoreCoins,
          ));
      if (!mounted) return;
    }
  }

  // XP outside a word (a wish), with the same level-up treats.
  Future<void> _giveXp(int xp) async {
    if (!mounted || xp <= 0) return;
    ref.read(portfolioProvider.notifier).addXp(xp);
    await _payLevels();
  }

  // spec-44 B: a Letter Fair game played since the last visit, whose home
  // building stands here, pleases a villager (once a day a game).
  Future<void> _takeFairHearts() async {
    if (!mounted || _book.isEmpty) return;
    // Still working out what stands: a heart taken now could be lost.
    if (_computingStructures) {
      _heartsWaiting = true;
      return;
    }
    final games = await takeFairHearts({for (final b in _structures) b.def.word});
    if (!mounted || games.isEmpty) return;
    final lines = <String>[], pleased = <(String, Kindness)>[];
    for (final g in games) {
      final who = _book.grownUps[(dayNumber(DateTime.now()) + g.index + 3) % _book.grownUps.length];
      final kindness = _beKind(who.id);
      if (!kindness.gained) continue;
      pleased.add((who.id, kindness));
      lines.add('${who.name} loved your ${g.title} game at the ${g.homeName}. Their heart is a little fuller!');
    }
    if (lines.isEmpty) return;
    await _saveVillage();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lines.join('\n'))));
    for (final (id, kindness) in pleased) {
      await _tellKindness(id, kindness);
    }
  }

  // The goal card on the planet: that region's own card, right here. (The
  // whole climb is on Me; a second page of it here was the same thing twice.)
  Future<void> _openGoal(int reach) async {
    await showFirstTip(context, ref, FirstTip.journey);
    if (!mounted) return;
    final save = _snapshot(ref.read(gridGameControllerProvider));
    final wall = ref.read(familyOnlineProvider).planet?.wallOpen ?? false;
    final stops = stopsFromSave(save,
        cloudsOpen: save.wallSeen || kCloudsTestOpen || wall, level: ref.read(settingsProvider).wordLevel);
    await showIslandCard(
      context,
      IslandSheet(
        stop: stops.firstWhere((s) => s.band == kBuildingBands[reach]),
        stops: stops,
        found: _foundSpecials,
        onBuild: (band) {
          Navigator.of(context).pop();
          _openWordsAt(_builtIn(band));
        },
      ),
    );
  }

  // One of your letters in [band], in the middle of what stands there; else
  // where the village opens.
  int _builtIn(Band band) {
    final board = ref.read(gridGameControllerProvider).boardCells;
    final there = [
      for (final i in board.letterCells)
        if (_islandMap.bandAtIndex(i) == band) i,
    ];
    return there.isNotEmpty
        ? there[there.length ~/ 2]
        : villageOpening(board, InfiniteEstateScreen.boardSize, last: _lastBuilt, emptyCell: _harborIndex);
  }

  /// Adds [words] to today's list and says how far it is. [quiet]: something
  /// more useful is being said under the word.
  Future<void> _countToday(List<String> words, {required bool quiet}) async {
    final n = await ref.read(todayListProvider.notifier).addWords(words, DateTime.now());
    if (n == null || quiet || !mounted) return;
    showLandingHint(
        ref, n >= kTodayWords ? "Today's $kTodayWords new words are done!" : 'Today: $n of $kTodayWords new words');
  }

  // Word of the day (spec-05): the first time today that the word is
  // spelled anywhere in the village, +10 coins. A word that was already on
  // the board when the day started counts too -- rewards are only upside.
  Future<void> _claimWordOfDay(List<WordRun> runs) async {
    final List<WordOfDay> words;
    try {
      words = await ref.read(wordsOfTheDayProvider.future);
    } catch (_) {
      return; // No list, no reward; never an error for the player.
    }
    if (!mounted || words.isEmpty) return;
    final now = DateTime.now();
    final today = wordOfDayFor(now, words).word;
    if (!runs.any((run) => run.word.toUpperCase() == today)) return;
    final claims = ref.read(wordOfDayProvider.notifier);
    await claims.ready;
    if (!mounted || !claims.claim(now)) return;
    ref.read(portfolioProvider.notifier).addCurrency(kWordOfDayCoins);
    await _inTurn(() => showRewardMoment(
          context,
          title: 'Word of the day!',
          word: today,
          message: 'You spelled it in your village.',
          coins: kWordOfDayCoins,
        ));
  }

  // The shrines that act by themselves: the song and the extra letter (Wind
  // and Sight are asked about where they count).
  void _useShrines() {
    if (_shrines.contains(ShrineKind.songs) && _songs == null) {
      final sound = ref.read(soundProvider);
      _songs = sound;
      sound.enterMusic(MusicTrack.songs);
    }
    if (_shrines.contains(ShrineKind.plenty)) {
      ref.read(gridGameControllerProvider.notifier).addPlentyLetter();
    }
  }

  // A small gold "+N XP" sticker under the word banner (was a purple
  // SnackBar until 2026-12-10: Ryan found it too big).
  void _showXpFloat(int xp) {
    if (!mounted || xp <= 0) return;
    showLandingXp(ref, xp);
  }

  // Coins for every level reached and not yet paid, in one moment. Paid
  // before it opens. Levels from the Daily or the fair are caught up here.
  Future<void> _payLevels() async {
    final level = levelInfoForXp(ref.read(portfolioProvider).totalXp).level;
    final due = unpaidLevels(level, _levelTreats);
    if (due.isEmpty) return;
    _levelTreats = {..._levelTreats, ...due};
    final coins = due.fold<int>(0, (sum, lv) => sum + levelCoins(lv));
    ref.read(portfolioProvider.notifier).addCurrency(coins);
    await _saveVillage();
    if (!mounted) return;
    unawaited(_inTurn(() => showRewardMoment(
          context,
          ribbon: 'Level up!',
          title: 'Level $level!',
          message: 'Your village is growing.',
          coins: coins,
        )));
  }

  // spec-18: the band under the centre of the view, with its word length.
  Widget _bandChip(Size viewport) {
    const bw = InfiniteEstateScreen.boardSize;
    final cell = centerCellOfFlatView(_transformController.value, viewport, InfiniteEstateScreen.cellSize,
        boardWidth: bw, boardHeight: bw, turn: _turn);
    return _bandChipAt(cell.r * bw + cell.c);
  }

  Widget _bandChipAt(int index) {
    final text = bandChipText(
      _islandMap.bandAtIndex(index),
      ref.read(settingsProvider).wordLevel,
      bay: _islandMap.isSeaIndex(index) && _islandMap.bandAtIndex(index) != Band.deep,
      clouds: _cloudsClosed,
      reserved: _islandMap.isReservedIndex(index),
    );
    return Container(
      key: const ValueKey('band-chip'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: WColors.white.withOpacity(0.92),
        border: Border.all(color: WColors.ink, width: 2),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(text, style: WText.bodyBold.copyWith(fontSize: 14, color: WColors.ink)),
    );
  }

  // +10 coins the first time each building is ever built, with the new
  // building moment (spec-12). Words already discovered (older saves
  // included) never pay again.
  void _celebrateNewBuildings(Set<String> words) {
    final coins = coinsForDiscoveries(words);
    ref.read(portfolioProvider.notifier).addCurrency(coins);
    if (!mounted) return;
    final defs = [for (final w in words) magicWordFor(w)!];
    final names = defs.map((d) => d.displayName).toList();
    final title = names.length == 1
        ? 'You built a ${names.first}!'
        : 'You built a ${names.sublist(0, names.length - 1).join(', a ')} and a ${names.last}!';
    final what = names.length == 1 ? defs.first.description : null;
    // The very first one says what just happened, and where the rest are.
    final first = names.length == 1 && {for (final b in _structures) b.def.word}.length == 1;
    unawaited(_inTurn(() => _newBuildingMoment(
          defs.first.word,
          () => showRewardMoment(
            context,
            ribbon: 'New building!',
            title: title,
            message: [
              if (first) ...[
                'Your word became a real ${names.first.toLowerCase()}!',
                'Tap Planet to see it up close.',
              ] else ...[
                if (what != null) what,
                if (nextChestLine(_built) case final next?) next else 'Tap ${names.length == 1 ? 'it' : 'them'} to see more.',
              ],
            ].join('\n'),
            coins: coins,
            buttonLabel: 'Hooray!',
            sound: Sfx.building,
            lookThrough: true,
          ),
        )));
  }

  // A gold chest for every five things built. A village from before chests opens
  // all of its own at once.
  Future<void> _openBuiltChests() async {
    final built = _built, chests = chestsWaiting(built, _builtChests);
    if (chests == 0 || _restoring) return;
    _builtChests += chests;
    final coins = chests * kChestCoins;
    ref.read(portfolioProvider.notifier).addCurrency(coins); // paid first, as a moment requires
    await _saveVillage();
    if (!mounted) return;
    unawaited(_inTurn(() => showRewardMoment(
          context,
          ribbon: chests == 1 ? 'Gold chest!' : '$chests gold chests!',
          title: '$built things built',
          message: 'Every $kBuiltPerChest buildings and houses bring a gold chest.',
          coins: coins,
          picture: const GoldChest(),
        )));
  }

  // The planet's close-up, the building dropping into place beside its word,
  // then [moment] over it, and back to Words just as it was. The coins are
  // already paid, however this ends.
  Future<void> _newBuildingMoment(String word, Future<void> Function() moment) async {
    final built = _structures.where((b) => b.def.word == word).toList();
    if (built.isEmpty) return moment();
    final cells = built.last.ordered;
    return _dropMoment(cells, built.last.middle, true, moment);
  }

  // The same for anything that stands on [cells], looking at square [home].
  // Not [standing] any more (its letters moved while it waited): only the card.
  Future<void> _dropMoment(List<int> cells, int home, bool standing, Future<void> Function() moment) async {
    void arrived() => _houseWaiting = [for (final w in _houseWaiting) if (!listEquals(w, cells)) w];
    if (!standing) {
      if (mounted) _update(arrived);
      return moment();
    }
    final reduce = ref.read(settingsProvider).reduceMotion;
    final fromWords = _viewMode == _ViewMode.words;
    // In Build it drops into place right where you are playing.
    if (fromWords && _sceneOn) {
      _update(() {
        arrived();
        _drop = reduce ? null : (cells: cells, t: 0);
      });
      await _glideWordsTo(home, jump: reduce);
      if (!mounted) return;
      if (!reduce) {
        void move() => _update(() => _drop = (cells: cells, t: Curves.bounceOut.transform(_dropAnim.value)));
        _dropAnim.addListener(move);
        await _dropAnim.forward(from: 0).orCancel.catchError((_) {});
        _dropAnim.removeListener(move);
        if (!mounted) return;
        _update(() => _drop = null);
      }
      return moment();
    }
    if (_houseWaiting.isNotEmpty) _update(arrived);
    return _dropOnPlanet(cells, home, moment);
  }

  Future<void> _dropOnPlanet(List<int> cells, int home, Future<void> Function() moment) async {
    final reduce = ref.read(settingsProvider).reduceMotion;
    final fromWords = _viewMode == _ViewMode.words;
    _update(() {
      _planetBusy = true;
      if (fromWords) _showPlanetAt(home, reduce ? kHouseZoom : kStreetZoom);
      _drop = reduce ? null : (cells: cells, t: 0);
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _globe.currentState?.walkTo(home, kHouseZoom, milliseconds: 900);
    if (!mounted) return;
    if (!reduce) {
      void move() => _update(() => _drop = (cells: cells, t: Curves.bounceOut.transform(_dropAnim.value)));
      _dropAnim.addListener(move);
      await _dropAnim.forward(from: 0).orCancel.catchError((_) {});
      _dropAnim.removeListener(move);
      if (!mounted) return;
    }
    _update(() => _drop = null);
    await moment();
    if (!mounted) return;
    _update(() {
      _planetBusy = false;
      if (fromWords) _viewMode = _ViewMode.words;
    });
  }

  int? _shrineCell(ShrineKind kind) => _islandMap.specials.where((s) => s.shrine == kind).firstOrNull?.cell;

  // The nearest thing still hidden that this shrine can help with.
  SpecialTile? _hiddenNear({bool inFog = false}) {
    final board = ref.read(gridGameControllerProvider).boardCells;
    final near = thingsToFind(
      map: _islandMap,
      count: 1,
      unfound: [
        for (final m in _markers())
          if (!inFog ||
              (!_seenFog.canSee(m.cell) &&
                  (_bandsReached ?? const {0, 1}).contains(reachOfBand(_islandMap.bandAtIndex(m.cell)))))
            m.cell,
      ],
      letters: board.letterCells,
      level: ref.read(settingsProvider).wordLevel,
    ).firstOrNull;
    return near == null ? null : _islandMap.specialAt(near.cell);
  }

  Future<void> _openShrine(ShrineKind kind) async {
    final today = dailyDateKey(DateTime.now());
    final hidden = switch (kind) {
      ShrineKind.sight => _hiddenNear(),
      ShrineKind.wind => _hiddenNear(inFog: true),
      _ => null,
    };
    final now = DateTime.now();
    // Whoever is nearest to being a best friend, and had no help today.
    final friend = kind != ShrineKind.songs
        ? null
        : ([
            for (final v in _book.grownUps)
              if (!v.bestFriend && !v.helpedToday(now)) v,
          ]..sort((a, b) => b.hearts.compareTo(a.hearts)))
            .firstOrNull;
    final waiting = switch (kind) {
      ShrineKind.sight when hidden == null => 'You have found everything!',
      ShrineKind.wind when hidden == null => 'No fog to blow away here. Climb to a new region first.',
      ShrineKind.songs when friend == null =>
        _book.villagers.isEmpty
          ? 'It will sing when a villager moves in.'
          : _book.grownUps.every((v) => v.bestFriend)
              ? 'Everyone is your best friend!'
              : 'You helped everyone today. Come back tomorrow.',
      ShrineKind.plenty when _bagFull => 'Your bag is full. Use a letter first.',
      _ => null,
    };
    // Used up only when it really does something.
    void used() {
      _shrineDays = {..._shrineDays, kind.name: today};
      unawaited(_saveVillage());
      ref.read(soundProvider).play(Sfx.magic);
      HapticFeedback.lightImpact();
    }

    final picked = await showVillageSheet<String>(
      context,
      Builder(
        builder: (sheet) => ShrineCard(
          kind: kind,
          ready: _shrineDays[kind.name] != today,
          waiting: waiting,
          onUse: () => Navigator.of(sheet).pop('use'),
          onLetter: kind == ShrineKind.plenty ? (l) => Navigator.of(sheet).pop(l) : null,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    void say(String text) => ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: const Duration(seconds: 4), content: Text(text)));
    switch (kind) {
      case ShrineKind.sight:
        used();
        say('Here is ${hiddenName(hidden!.kind)}! '
            '${hidden.kind == SpecialKind.lore ? 'Tap it to read its riddle.' : 'Spell a word over it.'}');
        await _globe.currentState?.walkTo(hidden.cell, kStreetZoom);
      case ShrineKind.wind:
        await _globe.currentState?.walkTo(hidden!.cell, kStreetZoom);
        if (!mounted) return;
        _update(() => _fog = _fog.clearAround([hidden!.cell], radius: 4));
        used();
        say('Whoosh! The fog is gone from ${hiddenName(hidden!.kind)}.');
      case ShrineKind.songs:
        final kindness = _beKind(friend!.id);
        if (!kindness.gained) return;
        used();
        if (!kindness.newHeart) say('${friend.name} loved the song. Their heart is a little fuller!');
        await _tellKindness(friend.id, kindness);
      case ShrineKind.plenty:
        ref.read(gridGameControllerProvider.notifier).addGiftLetter(picked);
        used();
        say('Here is your $picked!');
    }
  }

  // Something to find: fly there, then Words at that square.
  // spec-36: what glows on the planet, plus a beacon on the next region's
  // landmark once the region before it is cleared.
  List<int> _glowCellsFor(PlanetData data) {
    final cells = [for (final f in data.finds) f.cell];
    final beacon = _beacon()?.cell;
    if (beacon != null && !cells.contains(beacon)) cells.add(beacon);
    return cells;
  }

  SpecialTile? _beacon([int? afterReach]) {
    final next = (afterReach ?? (_bandsReached ?? const {0, 1}).fold<int>(0, math.max)) + 1;
    for (final sp in _islandMap.specials) {
      if (sp.kind != SpecialKind.landmark || _foundSpecials.contains(sp.id)) continue;
      if (reachOfBand(_islandMap.bandAtIndex(sp.cell)) == next) return sp;
    }
    return null;
  }

  Future<void> _showFind(PlanetData data, int cell) async {
    if (_planetBusy) return;
    _update(() => _planetBusy = true);
    if (!ref.read(settingsProvider).reduceMotion) {
      ref.read(soundProvider).play(Sfx.whoosh);
      await _globe.currentState?.diveTo(data.mySlot, cell: cell);
      if (!mounted) return;
    }
    _planetBusy = false;
    _openWordsAt(cell);
  }

  // Landmarks and shrines found so far, in the order the map lists them.
  List<SpecialTile> _foundPlaces() => [
        for (final sp in _islandMap.specials)
          if ((sp.kind == SpecialKind.landmark || sp.kind == SpecialKind.shrine) && _foundSpecials.contains(sp.id)) sp,
      ];

  // Bridge: jump to the landmarks and shrines you have found (spec-16).
  void _openBridgeJumpMenu() {
    final places = _foundPlaces();
    showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(header: true, child: const Text('Bridge: jump to...', style: WText.heading)),
            const SizedBox(height: 4),
            const Text('Your Bridge takes you straight to places you\'ve found on the island.', style: WText.label),
            const SizedBox(height: WSize.gap3),
            if (places.isEmpty)
              const Text('Nothing found yet. Landmarks and shrines show up here once you reach them.', style: WText.body),
            for (final sp in places)
              Padding(
                padding: const EdgeInsets.only(bottom: WSize.gap2),
                child: ChunkyButton(
                  label: sp.kind == SpecialKind.landmark ? sp.landmark!.displayName : sp.shrine!.displayName,
                  icon: sp.kind == SpecialKind.landmark ? Icons.flag : Icons.auto_awesome,
                  kind: ChunkyKind.mode,
                  modeColor: sp.kind == SpecialKind.landmark ? WColors.sun : WColors.lilac,
                  expand: true,
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _centerOn(sp.cell);
                  },
                ),
              ),
            ChunkyButton(
              label: 'Close',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => Navigator.pop(sheetContext),
            ),
          ],
        ),
      ),
    );
  }
}
