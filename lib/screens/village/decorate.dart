part of '../infinite_estate_screen.dart';

// Putting what you bought in Mr. W's Shop out on the grass: the planet close
// up, one tap for where it should go, one button to leave it there.

extension _Decorate on _InfiniteEstateBodyState {
  // What is in your box: bought, and not standing in the village (or built over
  // since).
  Map<String, int> _boxed() {
    final shop = ref.read(shopProvider);
    final standing = _restoring ? const <Placed>[] : [for (final p in _myTown().placed) (what: p.what, cell: 0)];
    return {
      for (final what in kDecorKinds.keys)
        if (inTheBox(what, shop.heldOf(decorId(what)), standing) case final n when n > 0) what: n,
    };
  }

  TinyTown _myTown() => TinyTown.of(_livePlanet().villages.firstWhere((v) => v.mine));

  // Grass anyone may stand something on: yours, out of the fog, and clear of
  // what is still to be found.
  bool _freeGround(String what, int cell) {
    final kind = kDecorKinds[what]!, at = TinyTown.spot(cell);
    if (!_seenFog.isCleared(cell) || _onOthersGround(cell)) return false;
    if (_starActive && (TinyTown.spot(_starCell) - at).distance < kind.wide + 1) return false;
    return _islandMap.specials
        .every((s) => (TinyTown.spot(s.cell) - at).distance > kind.wide + 0.9 || _foundSpecials.contains(s.id));
  }

  Future<void> _placeFromShop(String what) async {
    // The houses must be standing before a free spot can be found.
    for (var i = 0; i < 40 && mounted && !_scanned; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    if (mounted) await _startPlacing(what);
  }

  // Close up at the middle of the town (or where you are looking), with the
  // piece on the nearest free grass.
  Future<void> _startPlacing(String what, {int? moving}) async {
    final town = _myTown();
    if (town.cells.isEmpty) return _tell('Build your first word, then there is a village to put it in.');
    final from = moving != null
        ? TinyTown.spot(_decor[moving].cell)
        : widget.placeDecor != null && _placing == null
            ? town.middle
            : TinyTown.spot(_globe.currentState?.centerCell ?? _harborIndex);
    final cell = moving != null
        ? _decor[moving].cell
        : town.roomNear(what, from, ok: (c) => _freeGround(what, c)) ??
            town.roomNear(what, town.middle, ok: (c) => _freeGround(what, c));
    if (cell == null) return _tell('No free grass here. Look at another part of your village first.');
    _placeMissed = false;
    _update(() => _placing = (what: what, cell: cell, moving: moving));
    await _globe.currentState?.diveTo(_slot, cell: cell, zoom: kHouseZoom * 1.15, milliseconds: 900);
  }

  void _tryPlace(Offset at) {
    final now = _placing!;
    final cell = _myTown().roomNear(now.what, at, ok: (c) => _freeGround(now.what, c));
    if (cell == null || (TinyTown.spot(cell) - at).distance > 5) return _update(() => _placeMissed = true);
    ref.read(soundProvider).play(Sfx.tap);
    _placeMissed = false;
    _update(() => _placing = (what: now.what, cell: cell, moving: now.moving));
  }

  void _stopPlacing() => _update(() => _placing = null);

  Future<void> _putItHere() async {
    final now = _placing!;
    final piece = (what: now.what, cell: now.cell);
    _update(() {
      _decor = [
        for (final (i, d) in _decor.indexed)
          if (i != now.moving) d,
        piece,
      ];
      _placing = null;
    });
    ref.read(soundProvider).play(Sfx.building);
    HapticFeedback.mediumImpact();
    await _saveVillage();
    if (mounted) _tell('There! Tap your ${kDecorKinds[now.what]!.name} any time to move it.');
  }

  void _tell(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  // While a piece is looking for its place.
  Widget _placingControls() {
    final now = _placing!;
    return Positioned.fill(
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(WSize.screenPadding),
          child: Column(children: [
            IgnorePointer(
              child: ChunkyCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                // (Said up here: a message at the bottom would cover the buttons.)
                child: Text(
                    _placeMissed
                        ? 'Not there. Tap open grass near your words.'
                        : 'Tap where your ${kDecorKinds[now.what]!.name} should go',
                    textAlign: TextAlign.center, style: WText.bodyBold),
              ),
            ),
            const Spacer(),
            Row(children: [
              Expanded(
                flex: 2,
                child: ChunkyButton(
                  key: const ValueKey('place-later'),
                  label: 'Not now',
                  kind: ChunkyKind.secondary,
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: _stopPlacing,
                ),
              ),
              const SizedBox(width: WSize.gap2),
              Expanded(
                flex: 3,
                child: ChunkyButton(
                  key: const ValueKey('place-here'),
                  label: 'Put it here',
                  icon: Icons.check_rounded,
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: _putItHere,
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  // Beside Build, only while something waits in the box.
  Widget _boxButton() {
    final n = _boxed().values.fold(0, (a, b) => a + b);
    return Stack(clipBehavior: Clip.none, children: [
      ChunkyButton(
        key: const ValueKey('planet-decorate'),
        label: 'Decorate',
        icon: Icons.yard_rounded,
        kind: ChunkyKind.secondary,
        size: ChunkySize.big,
        expand: true,
        onPressed: _openBox,
      ),
      Positioned(right: -6, top: -8, child: IgnorePointer(child: WaitingDot(n))),
    ]);
  }

  Future<void> _openBox() async {
    final box = _boxed();
    final what = box.length == 1 ? box.keys.first : await showVillageSheet<String>(context, DecorBoxCard(box: box));
    if (what != null && mounted) await _startPlacing(what);
  }

  Future<void> _openDecorCard(int index) async {
    final what = _decor[index].what;
    final move = await showVillageSheet<bool>(context, DecorCard(what: what));
    if (move == null || !mounted) return;
    if (move) return _startPlacing(what, moving: index);
    _update(() => _decor = [..._decor]..removeAt(index));
    await _saveVillage();
    if (mounted) _tell('Put away. Tap Decorate to put it out again.');
  }
}
