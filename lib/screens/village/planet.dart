part of '../infinite_estate_screen.dart';

// The planet seen from your village, and the cards for what you tap there.

extension _Planet on _InfiniteEstateBodyState {
  // Words' Planet button: down in your streets, at the same spot.
  Future<void> _openPlanet() async {
    final back = await _takeBackUnused();
    if (!mounted) return;
    if (back > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(unusedLettersNote(back))));
    }
    final viewport = _boardViewportSize;
    var cell = _harborIndex;
    if (viewport != null) {
      const bw = InfiniteEstateScreen.boardSize;
      final c = centerCellOfFlatView(_transformController.value, viewport, InfiniteEstateScreen.cellSize,
          boardWidth: bw, boardHeight: bw, turn: _turn);
      cell = c.r * bw + c.c;
    }
    _update(() => _showPlanetAt(cell, kStreetZoom));
  }

  void _showPlanetAt(int cell, double zoom) {
    _globe = GlobalKey<GlobeViewState>();
    _planetCell = cell;
    _planetZoom = zoom;
    _viewMode = _ViewMode.planet;
    // What's new up close (requests, the living town) says so once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _nextFirstTip());
  }

  PlanetData _livePlanet() {
    final board = ref.read(gridGameControllerProvider).boardCells;
    // spec-19: an online family shares one planet; on one phone the others are
    // the players on it.
    final online = ref.read(familyOnlineProvider);
    final family = online.stage == OnlineStage.member;
    final Object others =
        family ? online.lands : widget.planet?.value?.others ?? const <PlanetVillage>[];
    final key = [
      board, _structures, _looseCells, _seenFog, _foundSpecials, _shrines, _book, others, online.family, online.roads, //
      online.slots, online.planet, _lanternSeen, _decor, _placing?.moving,
    ];
    var same = _planetData != null && key.length == _planetKey.length;
    for (var i = 0; same && i < key.length; i++) {
      same = identical(key[i], _planetKey[i]);
    }
    if (same) return _planetData!;
    _planetKey = key;
    _planetMarks = _markers();
    _shownMarks = [
      ..._planetMarks,
      for (final e in _panes().entries)
        GroundMark(e.key, e.value.lit ? WColors.sun : const Color(0xFF4A5568), seen: true),
    ];
    final letters = board.letters;
    return _planetData = PlanetData.of(
      PlanetVillage(
        player: myPlanetPlayer(ref.read(playersProvider).current, online),
        slot: _slot,
        letters: letters,
        runs: [for (final b in _structures) (word: b.def.word, cells: b.ordered)],
        fog: _seenFog,
        loose: _looseCells,
        footbridges: ref.read(fairProvider).bridgesBuilt,
        shrines: shrineSpots(_islandMap, _shrines),
        decor: _placing?.moving == null ? _decor : ([..._decor]..removeAt(_placing!.moving!)),
      ),
      family ? familyVillagesOf(online) : others as List<PlanetVillage>,
      thingsToFind(
        map: _islandMap,
        count: _shrines.contains(ShrineKind.sight) ? 3 : 1,
        unfound: [for (final m in _planetMarks) m.cell],
        letters: letters.keys,
        level: ref.read(settingsProvider).wordLevel,
      ),
      roadSlotsOf(online),
    );
  }

  void _onStreetTap(StreetHit hit) {
    switch (hit) {
      case StreetVillager(:final id):
        // Whoever waits by a building is there for that.
        if (_teller?.teller.id == id) return unawaited(_playNews());
        final ask = _openAsks().where((a) => a.who?.id == id).firstOrNull;
        ask == null ? _meetVillager(id) : _openAsk(ask.word);
      case StreetBuilding(:final run):
        if (run < _structures.length) _openBuildingCard(_structures[run]);
      case StreetHome(:final home):
        _openHomeCard(home);
      case StreetLetter(:final cell):
        _openWordCard(cell);
      case StreetDecor(:final index):
        if (index < _decor.length) _openDecorCard(index);
      case StreetShrine(:final pic):
        _openShrine(ShrineKind.values.firstWhere((k) => k.pic == pic));
    }
  }

  // Your own village: down to the streets, and stay. Another player's: fly
  // down and look.
  Future<void> _dive(PlanetData data, int slot) async {
    if (_planetBusy) return;
    final who = data.players[slot];
    if (slot != data.mySlot && who != null && _inOnlineFamily && notBuiltYet(ref.read(familyOnlineProvider), who.id)) {
      return _justMovedIn(who);
    }
    _update(() => _planetBusy = true);
    final reduce = ref.read(settingsProvider).reduceMotion;
    if (!reduce) ref.read(soundProvider).play(Sfx.whoosh);
    await _globe.currentState?.diveTo(slot);
    if (!mounted) return;
    final player = data.players[slot];
    if (slot != data.mySlot && player != null) {
      final theirs = ref.read(familyOnlineProvider).lands.containsKey(player.id) ? player.id : null;
      await Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: Duration(milliseconds: reduce ? 0 : 280),
        reverseTransitionDuration: Duration(milliseconds: reduce ? 0 : 220),
        pageBuilder: (_, __, ___) => VisitVillageScreen(player: player, familyUid: theirs),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ));
      if (!mounted) return;
      _globe.currentState?.showWhole(slot);
    }
    _update(() => _planetBusy = false);
  }

  // My village from the whole planet: down past the streets to where the
  // villagers walk, and stay there.
  Future<void> _intoMyVillage(PlanetData data) async {
    if (_planetBusy) return;
    _update(() => _planetBusy = true);
    if (!ref.read(settingsProvider).reduceMotion) ref.read(soundProvider).play(Sfx.whoosh);
    await _globe.currentState?.diveTo(data.mySlot, zoom: kHouseZoom, milliseconds: 1400);
    if (!mounted) return;
    _update(() => _planetBusy = false);
  }

  // The carnival's games, from the raft at the South Pole.
  Future<void> _openCarnival() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FairScreen()));
    if (!mounted) return;
    // Turns seen there need no scene on Home.
    await takeTurnNews(ref);
    if (mounted && ref.read(reminderQuestionProvider)) await askAboutGames(context, ref);
  }

  void _toCarnival() {
    if (!ref.read(settingsProvider).reduceMotion) ref.read(soundProvider).play(Sfx.whoosh);
    _globe.currentState?.goToCarnival();
  }

  Widget _planetPage() {
    ref.watch(openAsksProvider);
    ref.watch(presentsProvider);
    ref.watch(playTableProvider);
    final games = ref.watch(fairWaitingProvider);
    final reduce = ref.watch(settingsProvider.select((st) => st.reduceMotion));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: kGlobeSky,
        body: AnimatedBuilder(
          animation: widget.planet ?? _bookNotifier,
          builder: (context, _) {
            final data = _restoring ? widget.planet?.value : _livePlanet();
            if (data == null) return const WordlerLoading();
            final text = MediaQuery.textScalerOf(context).scale(1);
            final low = MediaQuery.paddingOf(context).bottom;
            final helper = !_restoring && _structures.isEmpty;
            return IgnorePointer(
              ignoring: _planetBusy,
              child: GlobeView(
                key: _globe,
                villages: data.villages,
                takenSlots: data.takenSlots,
                focusSlot: data.mySlot,
                isHushed: data.isHushed,
                reduceMotion: reduce,
                alwaysPan: true,
                closeUp: true,
                initialCell: _planetCell,
                initialZoom: _planetZoom,
                showTags: !_planetBusy || _drop == null,
                marks: _restoring ? const [] : _shownMarks,
                highlight: _highlight,
                starCell: _starStart ? _starCell : null,
                starQuiet: _starDone,
                drop: _drop,
                showZoomButtons: !_planetBusy,
                // In one place at every zoom, clear of the tallest box below:
                // they used to jump up as you zoomed out, and the next tap on
                // the minus opened the Journey.
                zoomButtonsBottomFor: (_) =>
                    low + (_restoring ? 84 : math.max(162 + 62 * text, helper ? 110 + 110 * text : 0.0)),
                glowCells: _planetBusy || _placing != null ? const [] : _glowCellsFor(data),
                onGlowTap: (cell) => _showFind(data, cell),
                onVillageTap: (slot) => _dive(data, slot),
                onEmptyHarborTap: _restoring ? null : (_) => _roomForFamily(),
                carnival: (waiting: games, onTap: _openCarnival),
                onStreetTap: _restoring ? (_) {} : _onStreetTap,
                placing: _placing == null ? null : (what: _placing!.what, cell: _placing!.cell),
                onGroundTap: _placing == null ? null : _tryPlace,
                helper: _helper,
                news: _restoring ? null : townNews,
                teller: _tellerNow(),
                // One thing at a time: their news first, then one ! a day.
                needMarks: _teller == null && (ref.read(wordAsksProvider)?.mayMark(DateTime.now()) ?? false) ? 1 : 0,
                needs: [
                  if (!_planetBusy && _placing == null)
                    for (final a in _openAsks())
                      // (One thing at a time: first their news.)
                      if (_teller == null || a.who?.id != _teller!.teller.id)
                      (
                        run: a.run,
                        who: a.who?.id,
                        label: switch (jobFor(a.word)) {
                          final kind? => [if (a.who case final who?) '${who.name} is waiting', jobNeedLabel(kind)].join('. '),
                          _ => '${a.who?.name} needs a hand in the garden',
                        },
                        onTap: () => _openAsk(a.word),
                      ),
                ],
                gifts: _restoring || _planetBusy || _placing != null ? const [] : _townGifts(reduce),
                folk: _restoring ? const {} : {..._familyFolk, data.mySlot: _folk()},
                overlay: (proj, cell) => [
                  if (!_planetBusy) _planetControls(data, proj, cell, helper, games),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _planetControls(PlanetData data, GlobeProjection proj, int cell, bool helper, int games) {
    if (_placing != null) return _placingControls();
    final near = proj.zoom >= kBuildZoom;
    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                ChunkyIconButton(
                  icon: Icons.arrow_back,
                  tooltip: 'Back',
                  onPressed: _leaveVillage,
                ),
                Expanded(
                  child: near && !_restoring
                      ? Center(child: FittedBox(fit: BoxFit.scaleDown, child: _bandChipAt(cell)))
                      // (On a chip once trees and hills are behind it.)
                      : Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                            decoration: BoxDecoration(
                              color: WColors.white.withOpacity(proj.zoom > 1.3 ? 0.92 : 0),
                              border: Border.all(
                                  color: WColors.ink.withOpacity(proj.zoom > 1.3 ? 1 : 0), width: WSize.outlineSmall),
                              borderRadius: BorderRadius.circular(WSize.radiusChip),
                            ),
                            child: Text(
                              kPlanetName,
                              maxLines: 1,
                              style: WText.heading.copyWith(fontSize: 26, color: WColors.ink),
                            ),
                          ),
                        ),
                ),
                const SizedBox(width: WSize.tapTarget),
              ]),
              // The way to the news, while their bubble is out of sight.
              if (_tellerNow() case final teller?
                  when proj.centerLat >= kCarnivalNear && !(_globe.currentState?.seesTeller(proj, teller) ?? true)) ...[
                const SizedBox(height: WSize.gap2),
                _newsPill(),
              ],
              const Spacer(),
              if (!near && proj.centerLat < kCarnivalNear)
                CarnivalBottom(
                  onPlay: _openCarnival,
                  onUp: () => _globe.currentState?.backUpTo(data.mySlot),
                )
              else if (!near)
                PlanetBottom(
                  // Folded away on the way down, so it never hides your village.
                  open: proj.zoom < 1.8,
                  goal: _restoring ? null : townGoalFor(_bandsReached ?? const {0, 1}, _discoveredWords),
                  made: _discoveredWords,
                  onVisit: () => _intoMyVillage(data),
                  onCarnival: _toCarnival,
                  games: games,
                  onGoal: () => _openGoal(townGoalFor(_bandsReached ?? const {0, 1}, _discoveredWords)!.reach),
                )
              else if (helper)
                _firstBuildingHelper(cell)
              else if (!_restoring && !_onOthersGround(cell))
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.15,
                  child: Row(children: [
                    Expanded(
                      flex: 5,
                      child: ChunkyButton(
                        key: const ValueKey('planet-build'),
                        label: 'Build',
                        icon: Icons.grid_view_rounded,
                        kind: ChunkyKind.mode,
                        modeColor: WColors.sun,
                        size: ChunkySize.big,
                        expand: true,
                        onPressed: () => _openWordsAt(cell),
                      ),
                    ),
                    if (_boxed().isNotEmpty) ...[
                      const SizedBox(width: WSize.gap2),
                      Expanded(flex: 6, child: _boxButton()),
                    ],
                  ]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  BuildingAbility? _abilityFor(MagicWordDef def, BuildContext sheetContext) {
    switch (def.word) {
      case 'WELL':
        return BuildingAbility(
          _wellWait > Duration.zero ? wellWaitLabel(_wellWait) : (_bagFull ? 'Your bag is full' : 'Draw a free letter'),
          _wellWait > Duration.zero || _bagFull
              ? null
              : () {
                  _drawFromWell();
                  Navigator.of(sheetContext).pop();
                },
        );
      case 'GARDEN':
        final need = _gardenNeed();
        if (need == null || _viewMode != _ViewMode.planet) return null;
        return BuildingAbility('Help ${need.who.name}', () {
          Navigator.of(sheetContext).pop();
          _helpGarden();
        });
      case final w when jobFor(w) != null:
        final kind = jobFor(w)!;
        final ask = _askAt(w);
        final helped = (ref.read(wordJobsProvider)?.roundsToday(kind, DateTime.now()) ?? 0) > 0;
        return BuildingAbility(
          ask == null
              ? helped
                  ? 'All done here for now'
                  : 'Nobody needs a hand right now'
              : ask.who == null
                  ? 'Help at the ${w.toLowerCase()}'
                  : 'Help ${ask.who!.name}',
          ask == null
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  _openWordJob(kind);
                },
        );
      case 'BRIDGE':
        return BuildingAbility(
          'Jump to a place',
          _foundPlaces().isEmpty
              ? null
              : () {
                  Navigator.of(sheetContext).pop();
                  _openBridgeJumpMenu();
                },
        );
      default:
        return null;
    }
  }

  Future<void> _openBuildingCard(BoardStructure structure) async {
    _update(() => _highlight = structure.positions);
    await showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => BuildingCard(
          def: structure.def,
          cardImagePath: _spriteMeta[structure.def.word]?.cardPath,
          loadDefinition: _loadDefinition,
          ability: _abilityFor(structure.def, sheetContext),
          onShowInWords: () {
            Navigator.of(sheetContext).pop();
            _showInWords(structure.ordered);
          },
        ),
      ),
    );
    if (mounted) _update(() => _highlight = const {});
  }

  Future<void> _openWordCard(int index) async {
    final runs = _wordRuns.where((r) => r.positions.contains(index)).toList()
      ..sort((a, b) => (a.across ? 0 : 1).compareTo(b.across ? 0 : 1));
    if (runs.isEmpty || _looseCells.contains(index)) {
      final bad = _badRuns.where((r) => r.positions.contains(index)).toList();
      final apart = _apartRuns.where((r) => r.positions.contains(index)).toList();
      final move = await showVillageSheet<bool>(context, NotAWordCard(
            run: bad.isEmpty ? null : bad.first.word,
            offStar: _offStarCells.contains(index),
            apart: apart.isEmpty ? null : apart.first.word,
            canMove: true,
          ));
      if (move == true && mounted) {
        ref.read(heldTileProvider.notifier).hold(TileLocation(TileZone.board, index));
      }
      return;
    }
    _update(() => _highlight = runs.first.positions.toSet());
    await showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => WordCard(
          runs: runs,
          loadDefinition: _loadDefinition,
          houseCells: homeCellsOf(_homes),
          onWordChanged: (run) => _update(() => _highlight = run.positions.toSet()),
          onShowInWords: (run) {
            Navigator.of(sheetContext).pop();
            _showInWords(run.positions);
          },
        ),
      ),
    );
    if (mounted) _update(() => _highlight = const {});
  }
}
