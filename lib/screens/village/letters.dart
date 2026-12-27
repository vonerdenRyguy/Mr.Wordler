part of '../infinite_estate_screen.dart';

// The letters in your hand: kept in place, swapped, or drawn from the Well.

extension _Letters on _InfiniteEstateBodyState {
  Duration get _wellWait => wellWait(_wellAt, DateTime.now());

  void _waitForRefill() {
    _refill?.cancel();
    final now = DateTime.now();
    final waits = [
      for (final at in swapsResting(_swapUses, now)) kSwapRest - now.difference(at),
      if (_wellWait > Duration.zero) _wellWait,
    ];
    if (waits.isEmpty) return;
    final next = waits.reduce((a, b) => a < b ? a : b);
    _refill = Timer(next + const Duration(seconds: 1), () {
      if (!mounted) return;
      _update(() {});
      _waitForRefill();
    });
  }

  void _togglePin(int rackIndex) {
    _update(() {
      if (_pinnedRackIndices.contains(rackIndex)) {
        _pinnedRackIndices.remove(rackIndex);
      } else {
        _pinnedRackIndices.add(rackIndex);
      }
    });
  }

  // Pins are keyed by rack slot, but the player pinned a *letter*. Keep
  // them attached to it: a pinned tile moved to another rack slot carries
  // its pin along, and one that leaves the rack (placed on the board)
  // loses it -- otherwise the auto-refilled letter that lands in its old
  // slot would show up pinned even though the player never pinned it.
  // One unavoidable blind spot: if a pinned letter is placed and the
  // refill happens to draw the identical letter into the same slot, the
  // two are indistinguishable and the pin stays.
  void _updatePinsAfterRackChange(GridGameState previous, GridGameState next) {
    // Gift stripes (spec-10) follow their letters the same way pins do.
    if (_giftRackIndices.isNotEmpty) {
      final gifts = _followLetters(_giftRackIndices, previous, next);
      if (gifts.length != _giftRackIndices.length || !gifts.containsAll(_giftRackIndices)) {
        _update(() => _giftRackIndices = gifts);
      }
    }
    if (_pinnedRackIndices.isEmpty) return;
    final updated = _followLetters(_pinnedRackIndices, previous, next);
    if (updated.length != _pinnedRackIndices.length || !updated.containsAll(_pinnedRackIndices)) {
      _update(() {
        _pinnedRackIndices
          ..clear()
          ..addAll(updated);
      });
    }
  }

  Set<int> _followLetters(Set<int> indices, GridGameState previous, GridGameState next) {
    final before = previous.rackCells;
    final after = next.rackCells;
    final boardChanged = previous.boardCells != next.boardCells;
    final updated = <int>{};
    for (final i in indices) {
      final letter = i < before.length ? before[i] : null;
      if (letter == null) continue;
      if (i < after.length && after[i] == letter) {
        updated.add(i);
        continue;
      }
      if (boardChanged) continue; // left the rack for the board
      // Rack-to-rack move: the letter appeared in a slot that was empty.
      for (int j = 0; j < after.length; j++) {
        final wasEmpty = j >= before.length || before[j] == null;
        if (j != i && wasEmpty && after[j] == letter) {
          updated.add(j);
          break;
        }
      }
    }
    return updated;
  }

  int get _freeSwapsLeft => freeSwapsLeft(
      used: swapsResting(_swapUses, DateTime.now()).length, hasFarm: _hasFarm, hasWind: _shrines.contains(ShrineKind.wind));

  // Swap letters: pinned letters stay, the rest are traded for balanced
  // draws. The Farm's free swap is used first if available; otherwise it
  // costs swapCost coins, spent only once the swap actually happened. Coins
  // are never spent without asking.
  void _onSwap() {
    const cost = InfiniteEstateScreen.swapCost;
    final coins = ref.read(portfolioProvider).currency;
    if (_freeSwapsLeft > 0 || ref.read(shopProvider).heldOf(kSwapPack) > 0 || coins >= cost) return _swapRack();
    // Never a warning first (Ryan, 2026-12-25), only why it can't be done.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('You can\'t swap yet. It costs $cost coins and you have $coins.'),
      ));
  }

  void _swapRack() {
    final free = _freeSwapsLeft > 0;
    final packs = ref.read(shopProvider).heldOf(kSwapPack);
    if (!free && packs == 0 && ref.read(portfolioProvider).currency < InfiniteEstateScreen.swapCost) return;
    final before = _swapUses;
    // Set first, so the save the new letters make carries it.
    if (free) _swapUses = [...swapsResting(before, DateTime.now()), DateTime.now()];
    final swapped = ref.read(gridGameControllerProvider.notifier).swapRack(keepIndices: _pinnedRackIndices);
    if (!swapped) {
      _swapUses = before;
      return;
    }
    if (free) {
      _update(() {});
      _waitForRefill();
    } else if (packs > 0) {
      ref.read(shopProvider.notifier).useSwap();
    } else {
      ref.read(portfolioProvider.notifier).spendCurrency(InfiniteEstateScreen.swapCost);
    }
  }

  // True when no base rack letter is left unpinned, i.e. Swap would have
  // nothing to trade.
  bool _allBaseSlotsPinned(List<String?> rack) {
    for (int i = 0; i < InfiniteEstateScreen.rackSize && i < rack.length; i++) {
      if (rack[i] != null && !_pinnedRackIndices.contains(i)) return false;
    }
    return true;
  }

  // Until there's a building: which one you are nearest to.
  Widget _firstBuildingHelper(int cell) {
    final grid = ref.read(gridGameControllerProvider);
    final closest = closestBuilding(grid.rackCells, grid.boardCells);
    return FirstBuildingHelper(
      def: closest.def,
      have: closest.have,
      haveEach: closest.haveEach,
      spritePath: _spriteMeta[closest.def.word]?.spritePath,
      onGoToWords: () => _openWordsAt(cell),
    );
  }

  // Sprint 1: the region of a square for the Words view's border glow; the
  // sea and bays have none (the coast is plain to see).
  int? _regionOfCell(int i) {
    if (_islandMap.isSeaIndex(i)) return null;
    final band = bandAt(i ~/ kPlanetBoard, i % kPlanetBoard);
    return band == Band.deep ? null : band.index;
  }

  // Sprint 1: a letter let go on a square that can't take it goes back to the
  // rack; say why in a line, in the same order Words' drop gate checks.
  void _explainRefusedDrop(int i) {
    final why = refusedDropReason(
      fogged: !_seenFog.canSee(i),
      sea: _islandMap.isSeaIndex(i),
      savedForFriend: _islandMap.isReservedIndex(i),
      familyLetter: _family.containsKey(i),
      othersLand: _onOthersGround(i) ? _ownerNameOf(i) ?? '' : null,
      cloudsClosed: _underClouds(i) && _cloudsClosed,
    );
    if (why == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(why)));
  }

  void _drawFromWell() {
    if (_wellWait > Duration.zero) return;
    // Only start the wait if a letter actually arrived
    // (it can't when the pool is empty or the bag is full).
    final before = _wellAt;
    // Set first, so the save the new letter makes carries it.
    _wellAt = DateTime.now();
    final gotLetter = ref.read(gridGameControllerProvider.notifier).drawBonusLetter();
    _update(() => gotLetter ? null : _wellAt = before);
    _waitForRefill();
    if (gotLetter) HapticFeedback.lightImpact();
    final String said;
    if (gotLetter) {
      said = 'You got the letter ${ref.read(gridGameControllerProvider).dealtLetters.last}! It\'s in your bag.';
    } else if (_bagFull) {
      said = _InfiniteEstateBodyState._bagFullNote;
    } else {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(said)));
  }

  bool get _bagFull => ref.read(gridGameControllerProvider).bag.length >= kBagSize;

  Future<void> _noteBuilt(List<String?> before, List<String?> after) async {
    if (before.length != after.length) return;
    for (var i = 0; i < after.length; i++) {
      if (after[i] == null || before[i] != null) continue;
      _lastBuilt = i;
      await (await SharedPreferences.getInstance()).setInt(_lastBuiltKey, i);
      return;
    }
  }
}
