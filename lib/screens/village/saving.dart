part of '../infinite_estate_screen.dart';

// Opening the village from its save, tidying it, and saving it again.

extension _Saving on _InfiniteEstateBodyState {
  Future<void> _loadSavedVillage() async {
    // In an online family the village may need to slide to its harbor first
    // (spec-19). Offline, it opens where it is.
    await _familyPlanet.moveIn(fromVillage: true).timeout(const Duration(seconds: 4), onTimeout: () => false);
    if (!mounted) return;
    _familyPlanet.holdSave();
    final saved = await _saveController.load();
    _lastBuilt = (await SharedPreferences.getInstance()).getInt(_lastBuiltKey);
    if (!mounted) return;
    var needsSave = false;
    if (saved != null) {
      // Older saves (21-letter rack) are brought up to the current format
      // first; the extra letters go back to the pool, nothing is lost.
      final migrated = migrateVillageSave(saved,
          rackSize: InfiniteEstateScreen.rackSize, planetSlot: saved.planetSlot ?? 0);
      final controller = ref.read(gridGameControllerProvider.notifier);
      controller.restoreState(
        boardCells: migrated.boardCells,
        rackCells: migrated.rackCells,
        pool: migrated.pool,
        dealtLetters: migrated.dealtLetters,
        bag: migrated.bag,
      );
      // A migrated rack that held fewer than 10 letters is topped up.
      final rackBefore = ref.read(gridGameControllerProvider);
      controller.fillEmptyBaseRackSlots();
      final toppedUp = !identical(ref.read(gridGameControllerProvider), rackBefore);
      _lastCashedOutScore = migrated.lastCashedOutScore;
      _reachedLandmarks = migrated.reachedLandmarks;
      _discoveredWords = migrated.discoveredWords;
      _savedStanding = migrated.standing;
      // ── spec-15: restore explore state ──────────────────────────────────
      _mapSeed = migrated.mapSeed;
      _mapVersion = migrated.mapVersion;
      _everUsed = Set<int>.from(migrated.everUsed);
      _everWords = Set<String>.from(migrated.everWords);
      _foundSpecials = Set<String>.from(migrated.foundSpecials);
      _shrines = Set<ShrineKind>.from(migrated.shrines);
      _shrineDays = {...migrated.shrineDays};
      _levelTreats = Set<int>.from(migrated.levelTreats);
      _bookNotifier.value = migrated.villagers;
      setVillagerLooks(migrated.villagers.looks);
      _tidiedLoose = migrated.tidiedLoose;
      _joinRule = migrated.joinRule;
      _looseNote = migrated.looseNote;
      _keptRuns = migrated.keptRuns;
      _keptBuildings = migrated.keptBuildings;
      _homesPaid = migrated.homesPaid;
      _builtChests = migrated.builtChests;
      _decor = migrated.decor;
      _regionsDone = migrated.regionsDone;
      _claimedRoads = migrated.claimedRoads;
      _wallSeen = migrated.wallSeen;
      _lanternSeen = migrated.lanternSeen;
      _landSlots = migrated.landSlots;
      _held = migrated.held;
      _familyClearedText = migrated.familyCleared;
      _familyCleared = migrated.familyCleared == null ? null : FogMap.fromBase64(migrated.familyCleared!);
      _scannedBoard = migrated.boardCells;
      // Build the island map for the restored seed.
      _slot = migrated.planetSlot ?? 0;
      ownVillagerHarbor = _slot;
      _applyTurn();
      _migratedFrom = migrated.migratedFrom;
      _islandMap = IslandMap.letterra(seed: _mapSeed, slot: _slot, familySlots: _landSlots);
      // Restore fog; migration guarantees `cleared` is non-null for v3 saves.
      final clearedB64 = migrated.cleared;
      _fog = clearedB64 != null
          ? FogMap.fromBase64(clearedB64)
          : FogMap.empty();
      _starStart = migrated.starStart;
      _wellAt = migrated.wellAt;
      _swapUses = migrated.swapUses;
      _waitForRefill();
      _starDone = migrated.starDone;
      _bandsReached = migrated.bandsReached;
      _bandsQuiet = migrated.bandsReached == null;
      needsSave = saved.saveVersion != migrated.saveVersion ||
          migrated.starStart != saved.starStart ||
          toppedUp ||
          !identical(migrated.boardCells, saved.boardCells);
    }
    // spec-17: the first time an old village loads, any letters that aren't
    // in a real word go back to the rack. Nothing already earned is touched.
    if (saved != null && !_tidiedLoose) {
      final controller = ref.read(gridGameControllerProvider.notifier);
      // Every real word already standing is kept: its building stays even if
      // one of its letters also sits in a bad crossing (nothing breaks).
      final before = await controller.settledBoard(isValid: ref.read(wordCheckProvider));
      if (!mounted) return;
      _keptRuns = before.validRuns;
      final n = await controller.returnLooseToRack(
        isValid: ref.read(wordCheckProvider),
        keep: _protectedCells(),
      );
      if (!mounted) return;
      _looseNote += n;
      _tidiedLoose = true;
      needsSave = true;
    }
    // Every word must join the village (2026-12-10). The first time an older
    // village loads, a building word standing apart stays a building.
    if (saved != null && !_joinRule) {
      const size = InfiniteEstateScreen.boardSize;
      final cells = ref.read(gridGameControllerProvider).boardCells;
      final read = joinedOnly(await settle(cells, size, size, ref.read(wordCheckProvider), kept: _keptRuns, turn: _turn), cells, size,
          home: _harborIndex);
      if (!mounted) return;
      _keptBuildings = [
        ..._keptBuildings,
        for (final r in read.unjoinedRuns)
          if (!_keptBuildings.contains(r) && buildingAt(r.word, r.positions) != null) r,
      ];
      _joinRule = true;
      needsSave = true;
    }
    if (saved == null) {
      // A brand-new village in a family starts on the family's harbor.
      final online = ref.read(familyOnlineProvider);
      if (online.mySlot case final slot?) {
        _slot = slot;
        ownVillagerHarbor = slot;
        _applyTurn();
        _landSlots = {...?online.slots?.values};
        _islandMap = IslandMap.letterra(seed: _mapSeed, slot: _slot, familySlots: _landSlots);
      }
      // A brand-new village starts on the shore with a clear patch round it.
      _fog = FogMap.empty().clearAround([_harborIndex], radius: kStartClearRadius);
      _starStart = true;
      // The first word is never luck: the letters of a building are there.
      ref.read(gridGameControllerProvider.notifier).dealFirst(kFirstWord);
    }
    // Letters dealt while the village opens are saved with it: unsaved, the
    // shrine's letter was a different one on every visit.
    final bagBefore = ref.read(gridGameControllerProvider).bag.length;
    _useShrines();
    if (ref.read(gridGameControllerProvider).bag.length != bagBefore) needsSave = true;
    // The shore and the meadow are where everyone starts: never celebrated.
    _bandsReached ??= {0, 1, ...regionsCleared(_fog)};
    _placeStar();
    // The coast is painted before the board shows, so it never changes shape
    // in front of you.
    final art = GlobeArt.loaded;
    if (art != null && !art.hasMapFor(_landHarbors)) {
      // (A picture never holds the village up: past this it follows later.)
      await art.prepareMapFor(_landHarbors).catchError((_) {}).timeout(const Duration(milliseconds: 1500), onTimeout: () {});
      if (!mounted) return;
    }
    _update(() => _restoring = false);
    // The family as it stands now (changes arrive through build's listener).
    if (_inOnlineFamily) _applyFamily(read: false);
    unawaited(_claimRoads().then((_) => _claimClouds()).then((_) => _lightLantern()));
    // Write the migrated save straight away so migration only ever runs
    // once.
    if (needsSave) await _saveVillage();
    _showLooseNote();
    await _bringHomeFromOthersLand();
    // Bring score/structures in sync with whatever board we ended up
    // with (restored or fresh).
    await _refreshStructures();
    final widened = _widenFog();
    if (_bandsQuiet || widened) {
      _bandsQuiet = false;
      await _saveVillage();
    }
    await _refreshScore();
    // Left already, before the village finished loading.
    if (!mounted) return;
    // A chapter you haven't seen goes first; the village's own news can wait
    // until next time. (Not when you came here for something else.)
    final asked = widget.helpFor != null || widget.openVillagers || widget.focusCell != null || widget.placeDecor != null;
    final chapter = asked ? null : await _chapterNow();
    if (!mounted) return;
    if (chapter != null) {
      unawaited(_tellChapter(chapter));
    } else {
      _lookForNews();
    }
    unawaited(_freshenPlot());
    // The family sees this player is playing (spec-19).
    unawaited(ref.read(familyOnlineProvider.notifier).markSeen());
    await _takeGifts();
    await _takeFairHearts();
    if (widget.openVillagers && mounted) _openVillagersPage();
    if (widget.helpFor case final id? when mounted) unawaited(_inTurn(() => _helpOnArrival(id)));
  }

  // "Let's go!" from outside the village: once the planet has flown here and
  // everyone's requests are read (at once, mostly).
  Future<void> _helpOnArrival(String id) async {
    bool ready() => !_planetBusy && !_computingStructures && _openAsks().any((a) => a.who?.id == id);
    for (var i = 0; i < 60 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted) return;
    }
    await helpVillager(id);
  }

  void _showLooseNote() {
    if (!mounted || _looseNote <= 0) return;
    final n = _looseNote;
    _looseNote = 0;
    _saveVillage();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(tidiedLettersNote(n)),
    ));
  }

  // spec-17: on leaving, loose letters go back to the rack. The village saves
  // after every change, so this writes the tidied board straight to disk
  // (using the last scan's loose cells; no dictionary needed, nothing waits).
  // The note is kept in the save for the next visit.
  void _saveTidiedForLeaving() {
    final stray = {..._strayCells}..removeAll(_protectedCells());
    if (_restoring || stray.isEmpty) return;
    final g = _lastGrid;
    // (A letter put down this very moment may have finished a word.)
    if (g == null || !identical(g.boardCells, _scannedBoard)) return;
    final moved = returnLoose(g.boardCells, g.rackCells, g.bag, stray, rackSize: InfiniteEstateScreen.rackSize);
    if (moved.count == 0) return;
    _saveController.save(_snapshot(g, board: moved.board, rack: moved.rack, bag: moved.bag, note: _looseNote + moved.count));
  }

  /// Leaving the build area: letters in no word go back to the player, here
  /// and now. Returns how many.
  Future<int> _takeBackUnused() async {
    if (_restoring) return 0;
    bool read() =>
        !_computingStructures && identical(ref.read(gridGameControllerProvider).boardCells, _scannedBoard);
    // The last letter put down may just have finished a word: read it first.
    for (var i = 0; i < 20 && !read(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
      if (!mounted) return 0;
    }
    if (!read()) return 0;
    final n = ref
        .read(gridGameControllerProvider.notifier)
        .returnCellsToBag({..._strayCells}..removeAll(_protectedCells()));
    _strayCells = const {};
    return n;
  }

  // Squares the tidy-up never touches: found specials, the squares villagers
  // came from, and every word kept from before the rule.
  Set<int> _protectedCells() => {
        for (final sp in _islandMap.specials)
          if (sp.kind == SpecialKind.villager ? _book.isMet(sp.id) || _book.isPacking(sp.id) : _foundSpecials.contains(sp.id)) sp.cell,
        for (final r in _keptRuns) ...r.positions,
        for (final r in _wordRuns) ...r.positions,
      };

  Future<void> _saveVillage() async {
    await _saveController.save(_snapshot(ref.read(gridGameControllerProvider)));
  }

  VillageSaveData _snapshot(GridGameState gridState,
      {List<String?>? board, List<String?>? rack, List<String>? bag, int? note}) {
    _lastGrid = gridState;
    return (VillageSaveData(
      boardCells: board ?? gridState.boardCells,
      rackCells: rack ?? gridState.rackCells,
      pool: gridState.pool,
      dealtLetters: gridState.dealtLetters,
      lastCashedOutScore: _lastCashedOutScore,
      reachedLandmarks: _reachedLandmarks,
      discoveredWords: _discoveredWords,
      standing: _scanned ? {for (final b in _structures) b.def.word} : _savedStanding,
      // spec-15 explore state
      mapSeed: _mapSeed,
      mapVersion: _mapVersion,
      cleared: _fog.toBase64(),
      familyCleared: _familyClearedText,
      held: _held,
      everUsed: Set<int>.unmodifiable(_everUsed),
      everWords: Set<String>.unmodifiable(_everWords),
      foundSpecials: Set<String>.unmodifiable(_foundSpecials),
      shrines: Set<ShrineKind>.unmodifiable(_shrines),
      shrineDays: Map<String, String>.unmodifiable(_shrineDays),
      levelTreats: Set<int>.unmodifiable(_levelTreats),
      villagers: _book,
      tidiedLoose: _tidiedLoose,
      joinRule: _joinRule,
      wellAt: _wellAt,
      swapUses: swapsResting(_swapUses, DateTime.now()),
      looseNote: note ?? _looseNote,
      bag: bag ?? gridState.bag,
      keptRuns: _keptRuns,
      keptBuildings: _keptBuildings,
      homesPaid: _homesPaid,
      builtChests: _builtChests,
      decor: _decor,
      regionsDone: _regionsDone,
      planetSlot: _slot,
      turn: _turn,
      migratedFrom: _migratedFrom,
      starStart: _starStart,
      starDone: _starDone,
      bandsReached: _bandsReached,
      claimedRoads: _claimedRoads,
      wallSeen: _wallSeen,
      lanternSeen: _lanternSeen,
      landSlots: _landSlots,
    ));
  }
}
