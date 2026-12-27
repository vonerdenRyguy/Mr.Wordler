part of '../infinite_estate_screen.dart';

// The Build view: where it looks, its fog, and the land and houses under the
// letters.

extension _WordsView on _InfiniteEstateBodyState {
  bool _hasStructure(String magicWord) => _structures.any((s) => s.def.word == magicWord);

  // spec-15: returns a fog overlay color for a board cell index.
  //   - Solid fog (can't see): dark grey, mostly opaque.
  //   - Fuzzy edge (canSee but not cleared): lighter grey, semi-transparent.
  //   - Cleared: null (no overlay); water cells get a subtle blue tint.
  Color? _fogOverlay(int index) {
    // The painted land shows its own sea, river and fog; only a pier's letters
    // and land kept for someone still need a tint.
    if (_sceneOn) {
      if (ref.read(gridGameControllerProvider).boardCells[index] != null) {
        return _islandMap.isSeaIndex(index) ? const Color(0x66805A2A) : null;
      }
      return _islandMap.isReservedIndex(index) ? const Color(0x66F2C25B) : null;
    }
    final port = _portNow();
    if (index == port.boat || port.pier.contains(index)) return const Color(0x99286FA8);
    // The sea is always blue, fog or not: it is the sea friends' home, never
    // greyed out (it still refuses tiles). A letter already standing in it
    // is a pier: wood.
    if (_islandMap.isSeaIndex(index)) {
      return ref.read(gridGameControllerProvider).boardCells[index] != null
          ? const Color(0x88805A2A)
          : const Color(0xB32E86C8);
    }
    // Land kept free for someone who has not joined yet: a warm, empty tint.
    if (_islandMap.isReservedIndex(index) && ref.read(gridGameControllerProvider).boardCells[index] == null) {
      return const Color(0x66F2C25B);
    }
    // A family letter is always plain to see.
    if (_family.containsKey(index)) return null;
    // Closed clouds lie over the whole top of the planet (spec-19), but never
    // hide a letter already up there.
    if (_underClouds(index) && _cloudsClosed && ref.read(gridGameControllerProvider).boardCells[index] == null) {
      return (index + index ~/ InfiniteEstateScreen.boardSize).isEven
          ? const Color(0xF2E9EEF2)
          : const Color(0xF2DDE5EC);
    }
    final seen = _seenFog;
    if (!seen.isCleared(index)) {
      if (seen.canSee(index)) return const Color(0x55888888); // edge haze
      return const Color(0xCC555555); // solid fog
    }
    // Subtle ring tint for cleared cells (water = blue; others uncolored).
    if (_islandMap.isWaterIndex(index)) return const Color(0x44448BCA);
    return null;
  }

  // Off until the planet's pictures are loaded (and in most tests): then the
  // plain coloured squares, as before.
  bool get _sceneOn => GlobeArt.loaded != null;

  /// Harbors that are land on this board, not open sea.
  Set<int> get _landHarbors => {..._islandMap.takenSlots, ..._islandMap.familySlots};

  BuildScene? _sceneNow() {
    final art = GlobeArt.loaded;
    if (art == null) return null;
    _drawFog();
    final land = _landHarbors;
    final mapReady = art.hasMapFor(land);
    if (!mapReady) {
      // Someone just joined the shore: redraw once their land is painted.
      unawaited(art.prepareMapFor(land).then((_) {
        if (mounted) _update(() {});
      }).catchError((_) {}));
    }
    final key = [_structures, _homes, _fogPicture, _drop, _houseWaiting, _slot, _islandMap, LetterTile.faceTint, mapReady];
    if (_scene != null && _InfiniteEstateBodyState._sameItems(key, _sceneKey)) return _scene;
    _sceneKey = key;
    return _scene = BuildScene(
      art: art,
      slot: _slot,
      land: land,
      runs: [for (final b in _structures) (word: b.def.word, cells: b.ordered, color: b.def.color, icon: b.def.icon)],
      homes: _homes,
      fog: _fogPicture,
      waiting: _houseWaiting,
      drop: _drop,
    );
  }

  // The fog's picture, made again whenever some of it clears.
  void _drawFog() {
    final key = [_seenFog, _cloudsClosed, _islandMap];
    if (_InfiniteEstateBodyState._sameItems(key, _fogKey)) return;
    _fogKey = key;
    if (!identical(_seaFor, _islandMap)) {
      _seaFor = _islandMap;
      _seaMask = Uint8List(kPlanetBoard * kPlanetBoard);
      for (var i = 0; i < _seaMask!.length; i++) {
        if (_islandMap.isSeaIndex(i)) _seaMask![i] = 1;
      }
    }
    final clouds = _cloudsClosed;
    fogPicture(_seenFog, closed: (i) => clouds && _underClouds(i), sea: _seaMask!).then((image) {
      if (mounted && identical(_fogKey, key)) {
        _update(() => _fogPicture = image);
      } else {
        image.dispose();
      }
    });
  }

  // A letter in Build: its building's card, its home's, or its word's.
  void _onLetterTap(int index) {
    final home = _homes.where((h) => h.contains(index)).firstOrNull;
    if (home != null) {
      _openHomeCard(home);
      return;
    }
    final built = _structures.where((b) => b.positions.contains(index)).firstOrNull;
    built != null ? _openBuildingCard(built) : _openWordCard(index);
  }

  // Slides the board until square [index] is in the middle.
  Future<void> _glideWordsTo(int index, {bool jump = false}) async {
    final viewport = _boardViewportSize;
    if (viewport == null) return;
    final from = _transformController.value.clone();
    final to = computeCenterTransform(
      viewportSize: viewport,
      boardIndex: index,
      boardWidth: InfiniteEstateScreen.boardSize,
      cellSize: InfiniteEstateScreen.cellSize,
      scale: transformScale(from).clamp(0.8, 1.3).toDouble(),
      turn: _turn,
    );
    if (jump) {
      _transformController.value = to;
      return;
    }
    final glide = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    final way = Matrix4Tween(begin: from, end: to).animate(CurvedAnimation(parent: glide, curve: Curves.easeInOut));
    way.addListener(() => _transformController.value = way.value);
    _glide = glide;
    await glide.forward().orCancel.catchError((_) {});
    if (_glide == glide) _glide = null;
    if (mounted) glide.dispose();
  }

  // Runs once, the first time the board area's real size is known, to
  // start the player looking at the village's origin instead of the
  // board's empty top-left corner (InteractiveViewer's default).
  void _centerViewIfNeeded(Size viewportSize) {
    if (_viewCentered) return;
    _viewCentered = true;
    final centerIndex = widget.focusCell ??
        villageOpening(ref.read(gridGameControllerProvider).boardCells, InfiniteEstateScreen.boardSize,
            last: _lastBuilt, emptyCell: _starActive ? _starCell : _harborIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _transformController.value = computeCenterTransform(
        viewportSize: viewportSize,
        boardIndex: centerIndex,
        boardWidth: InfiniteEstateScreen.boardSize,
        cellSize: InfiniteEstateScreen.cellSize,
        scale: 1.0,
        turn: _turn,
      );
    });
  }

  // Build: Words at the square in the middle of the planet's view.
  void _openWordsAt(int cell) => _centerWordsOn(cell, transformScale(_transformController.value));

  // Switches to Words view centered on board cell [index].
  void _centerWordsOn(int index, double scale) {
    final fallback = _boardViewportSize;
    _viewCentered = true;
    _update(() => _viewMode = _ViewMode.words);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewport = _boardViewportSize ?? fallback;
      if (!mounted || viewport == null) return;
      _transformController.value = computeCenterTransform(
        viewportSize: viewport,
        boardIndex: index,
        boardWidth: InfiniteEstateScreen.boardSize,
        cellSize: InfiniteEstateScreen.cellSize,
        scale: scale,
        turn: _turn,
      );
    });
  }

  void _showInWords(List<int> positions) {
    _openWordsAt(positions[(positions.length - 1) ~/ 2]);
  }

  Future<String?> _loadDefinition(String word) => ref.read(definitionServiceProvider).getDefinition(word);
}
