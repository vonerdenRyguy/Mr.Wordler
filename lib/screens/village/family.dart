part of '../infinite_estate_screen.dart';

// The family in your village (spec-19): their letters and fog, roads between
// villages, the clouds and the Great Lantern, and gifts of letters.

extension _Family on _InfiniteEstateBodyState {
  // The Cloud Cap refuses tiles to a family until its clouds open.
  bool get _cloudsClosed => cloudsClosedFor(ref.read(familyOnlineProvider), wallSeen: _wallSeen);

  bool _underClouds(int index) =>
      isUnderClouds(index ~/ InfiniteEstateScreen.boardSize, index % InfiniteEstateScreen.boardSize);

  // The pane squares: one for each person on the planet, with their name and
  // whether it glows. On your own, just yours.
  Map<int, ({String name, bool lit, Color color})> _panes() {
    final online = ref.read(familyOnlineProvider);
    if (!online.sharesPlanet) {
      return {paneCell(_slot): (name: 'Your', lit: _lanternSeen, color: WColors.sun)};
    }
    return {
      for (final m in online.family?.members ?? const <OnlineMember>[])
        if (online.slots?[m.uid] case final slot?)
          paneCell(slot): (
            name: m.uid == online.account?.uid ? 'Your' : "${m.name}'s",
            lit: online.planet?.panes.containsKey(m.uid) ?? false,
            color: familyPlayer(online, m.uid).color,
          ),
    };
  }

  Future<void> _openLantern() async {
    final cell = await Navigator.of(context).push<int>(MaterialPageRoute<int>(
        builder: (_) => LanternScreen(mySlot: _slot, soloShone: _lanternSeen)));
    if (cell != null && mounted) _openWordsAt(cell);
  }

  // Your light words light panes; when the Lantern shines, coins first, then
  // the moment.
  Future<void> _lightLantern() async {
    if (_restoring || _lighting) return;
    _lighting = true;
    try {
      final online = ref.read(familyOnlineProvider);
      String? word;
      if (online.sharesPlanet) {
        final lit = await ref.read(familyOnlineProvider.notifier).lightPanes(_myRuns);
        for (final pane in lit) {
          if (!mounted) return;
          final now = ref.read(familyOnlineProvider);
          await _inTurn(() => showPaneMoment(context, now, owner: pane.owner, word: pane.word));
        }
        if (!mounted) return;
        if (kCloudsTestOpen || !ref.read(familyOnlineProvider).lanternShinesForMe) return;
      } else {
        word = _myRuns.where((r) => isLightWord(r.word) && touchesPane(r, _slot)).firstOrNull?.word;
        if (word == null) return;
      }
      if (_lanternSeen || !mounted) return;
      _lanternSeen = true;
      ref.read(portfolioProvider.notifier).addCurrency(kLanternCoins);
      await _saveVillage();
      if (!mounted) return;
      _update(() {});
      await _inTurn(() => showLanternMoment(context, word: word));
    } finally {
      _lighting = false;
    }
  }

  // The clouds opening, once: when the family's open, or (on your own) when a
  // word of yours reaches them. Coins first, then the moment.
  Future<void> _claimClouds() async {
    if (_wallSeen || _clouding || _restoring || kCloudsTestOpen) return;
    final online = ref.read(familyOnlineProvider);
    String? ownWord;
    if (online.sharesPlanet) {
      if (!(online.planet?.wallOpen ?? false)) return;
    } else {
      ownWord = _myRuns.where((r) => r.positions.any(_underClouds)).firstOrNull?.word;
      if (ownWord == null) return;
    }
    _clouding = true;
    _wallSeen = true;
    ref.read(portfolioProvider.notifier).addCurrency(kCloudCoins);
    await _saveVillage();
    if (mounted) {
      _update(() {});
      var climb = false;
      await _inTurn(() => showCloudsMoment(context, online, ownWord: ownWord, onClimb: () => climb = true));
      if (climb && mounted) _update(() => _showPlanetAt(kLanternCell, kStreetZoom));
    }
    _clouding = false;
  }

  void _syncFamilyVillagers(FamilyOnlineState online) => _familyFolk = {
        for (final land in online.stage == OnlineStage.member ? online.familyLands : const <FamilyLand>[])
          land.slot: folkOfLand(land),
      };

  // The family letters your words may use.
  Map<int, String> _familyText() => {for (final e in _family.entries) e.key: e.value.letter};

  // The family's villages changed (or just arrived). With [read] false the
  // words are about to be read anyway.
  void _applyFamily({bool read = true}) {
    final online = ref.read(familyOnlineProvider);
    _syncFamilyVillagers(online);
    if (online.stage != OnlineStage.member) {
      if (_family.isEmpty) return;
      _family = const {};
      ref.read(fixedLettersProvider.notifier).state = const {};
      _update(() {});
      _refreshStructures();
      return;
    }
    final slots = {...?online.slots?.values, for (final land in online.familyLands) land.slot};
    if (!_landSlots.containsAll(slots)) {
      _landSlots = {..._landSlots, ...slots};
      _islandMap = IslandMap.letterra(seed: _mapSeed, slot: _slot, familySlots: _landSlots);
    }
    final theirs = familyFogOf(online);
    var fogChanged = false;
    if (theirs != null) {
      final all = _familyCleared?.union(theirs) ?? theirs;
      final text = all.toBase64();
      if (text != _familyClearedText) {
        _familyCleared = all;
        _familyClearedText = text;
        fogChanged = true;
      }
    }
    // Their letters count only once this village stands on its own harbor:
    // before that (offline at the move) the two could lie on top of each other.
    _family = online.mySlot == _slot ? familyLettersOf(online) : const {};
    ref.read(fixedLettersProvider.notifier).state = _familyText();
    _update(() {});
    if (fogChanged) _saveVillage();
    if (read) {
      _refreshStructures();
      // Their harbor may only now be known: anything of yours on their land
      // goes home.
      unawaited(_bringHomeFromOthersLand());
    }
  }

  // Their letters as Words draws them, and faint ones your words still use.
  Map<int, GuestLetter> _guests(List<String?> board) {
    final out = <int, GuestLetter>{
      for (final e in _family.entries)
        if (board[e.key] == null)
          e.key: GuestLetter(e.value.letter,
              color: Color.lerp(e.value.color, WColors.white, 0.45)!,
              label: "${e.value.name}'s letter ${e.value.letter}"),
    };
    for (final e in ghostLetters(_held, board, _familyText()).entries) {
      out[e.key] = GuestLetter(e.value,
          color: WColors.boardCell, label: 'Borrowed letter ${e.value}, still part of your word', faded: true);
    }
    return out;
  }

  // Theirs are theirs: you spell through them.
  Future<void> _openFamilyLetter(int index) async {
    final theirs = _family[index];
    final title = theirs == null ? 'A borrowed letter' : "${theirs.name}'s letters";
    final text = theirs == null
        ? 'Your family moved this letter. Your word keeps it.'
        : "${theirs.name}'s letters are ${theirs.name}'s: you can't move them, but you can spell through them. "
            'A word of yours that uses one joins your villages.';
    await showVillageSheet<void>(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: WText.heading)),
          const SizedBox(height: WSize.gap2),
          Text(text, style: WText.body),
          const SizedBox(height: WSize.gap3),
          Builder(
            builder: (sheet) => ChunkyButton(label: 'Got it', expand: true, onPressed: () => Navigator.of(sheet).pop()),
          ),
        ],
      ),
    );
  }

  // "Nana's letters", while some are near the middle of the view.
  Widget _familyChip(Size viewport) {
    if (_family.isEmpty) return const SizedBox.shrink();
    const bw = InfiniteEstateScreen.boardSize;
    final c = centerCellOfFlatView(_transformController.value, viewport, InfiniteEstateScreen.cellSize,
        boardWidth: bw, boardHeight: bw, turn: _turn);
    final near = <String, FamilyLetter>{};
    for (final e in _family.entries) {
      if ((e.key ~/ bw - c.r).abs() <= 10 && (e.key % bw - c.c).abs() <= 8) near[e.value.uid] = e.value;
    }
    if (near.isEmpty) return const SizedBox.shrink();
    return Column(
      key: const ValueKey('family-chip'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final who in near.values.take(3))
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Color.lerp(who.color, WColors.white, 0.45),
              border: Border.all(color: WColors.ink, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text("${who.name}'s letters", style: WText.bodyBold.copyWith(fontSize: 14, color: WColors.ink)),
          ),
      ],
    );
  }

  // Roads that reach this village and haven't had their moment: coins first,
  // then the moment, one at a time.
  Future<void> _claimRoads() async {
    if (_claiming || _restoring) return;
    _claiming = true;
    try {
      while (mounted) {
        final online = ref.read(familyOnlineProvider);
        final road = online.myRoads.where((r) => !_claimedRoads.contains(r.id)).firstOrNull;
        if (road == null) return;
        _claimedRoads = {..._claimedRoads, road.id};
        ref.read(portfolioProvider.notifier).addCurrency(kRoadCoins);
        await _saveVillage();
        var see = false;
        await _inTurn(() => showRoadMoment(context, online, road, onSee: () => see = true));
        if (see && mounted) _seeRoad(road.partnerOf(online.account!.uid));
      }
    } finally {
      _claiming = false;
    }
  }

  // The planet, looking at where your letters come closest to theirs.
  void _seeRoad(String uid) {
    final land = ref.read(familyOnlineProvider).lands[uid];
    final board = ref.read(gridGameControllerProvider).boardCells;
    const bw = InfiniteEstateScreen.boardSize;
    var cell = _harborIndex;
    var best = 1 << 30;
    for (final mine in board.letterCells) {
      for (final theirs in land?.letters.keys ?? const <int>[]) {
        final d = (mine ~/ bw - theirs ~/ bw).abs() + (mine % bw - theirs % bw).abs();
        if (d < best) {
          best = d;
          cell = mine;
        }
      }
    }
    _update(() => _showPlanetAt(cell, kStreetZoom));
  }

  // Your letters that reach a family member's join your villages.
  Future<void> _joinNeighbours(List<WordRun> runs) async {
    if (!_inOnlineFamily || _family.isEmpty) return;
    final reached = roadsMadeBy(
      runs,
      ref.read(gridGameControllerProvider).boardCells,
      {for (final e in _family.entries) e.key: e.value.uid},
    );
    if (reached.isEmpty) return;
    await ref.read(familyOnlineProvider.notifier).makeRoads(reached);
  }

  // A joined neighbour's Farm counts as yours (they don't stack). A Well
  // only works for the village it stands in (Ryan, 2026-12-25).
  bool get _hasFarm => _hasStructure('FARM') || ref.read(familyOnlineProvider).bonuses.farm;

  bool get _hasWell => _hasStructure('WELL');

  // The story going on in the village (town_story.dart): what those two did
  // since you last heard, and at its end they move in together or their little
  // one comes. With none going on, someone may ask you to start one: once a day,
  // as you arrive, never in the middle of building.
  Future<void> _tellStory() async {
    if (_restoring || !mounted) return;
    final now = DateTime.now(), story = _book.story;
    if (story == null) return _offerStory(now);
    final a = _book.byId(story.a), b = _book.byId(story.b);
    if (!story.untold || a == null || b == null) return;
    // Kept as told first, so nothing is ever shown twice.
    _setBook(_book.told());
    if (!story.done) return _inTurn(() => showStoryStep(context, a, b, story));
    if (!story.kid) {
      _setBook(_book.pair(a.id, b.id, now));
      return _inTurn(() => showMovedInTogether(context, a, b, home: _homeNameOf(a.id)));
    }
    final id = _book.nextKidId(a.id, b.id), names = nameChoicesFor(id, girl: bornGirl(id), taken: _book.names);
    _setBook(_book.addKid(id, names.first, now));
    final name = await _inTurn(() => showLittleOne(context, a, b, _book.byId(id)!,
        home: _homeNameOf(id) ?? 'house', nameChoices: names));
    if (mounted && name != null) _setBook(_book.rename(id, name));
  }

  Future<void> _offerStory(DateTime now) async {
    if (_storyAsked || _homes.isEmpty) return;
    _storyAsked = true;
    final empty = emptyHomes(_homes, _livesIn);
    final next = _book.askedToday(now) ? null : _book.nextStory(now, emptyHouse: empty.isNotEmpty);
    if (next == null) return;
    _setBook(_book.asked(now));
    final yes = await _inTurn(() => showStoryStart(context, _book.byId(next.a)!, _book.byId(next.b)!, next,
        home: empty.isEmpty ? null : homeName(empty.first, _wordRuns)));
    if (mounted && yes == true) _setBook(_book.begin(next));
  }

  String? _homeNameOf(String id) => switch (_livesIn[id]) { final home? => homeName(home, _wordRuns), null => null };

  Future<void> _bringHomeFromOthersLand() async {
    if (!mounted || _restoring || _bringingHome) return;
    final data = _livePlanet();
    if (data.takenSlots.length < 2) return;
    final board = ref.read(gridGameControllerProvider).boardCells;
    final cells = <int>{};
    final owners = <int>{};
    for (final i in board.letterCells) {
      if (_family.containsKey(i)) continue;
      final owner = landOwner(i ~/ kPlanetBoard, i % kPlanetBoard, _slot, data.takenSlots);
      if (owner == null) continue;
      cells.add(i);
      owners.add(owner);
    }
    if (cells.isEmpty) return;
    _bringingHome = true;
    try {
      final n = ref.read(gridGameControllerProvider.notifier).returnCellsToBag(cells);
      if (n == 0) return;
      await _refreshStructures();
      await _saveVillage();
      if (!mounted) return;
      final names = [for (final s in owners) data.players[s]?.name ?? 'someone'];
      final whose = names.length == 1 ? "${names.first}'s" : "other people's";
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 6),
        content: Text(
          n == 1
              ? "Mr. W brought 1 of your letters home from $whose land: it's in your bag."
              : "Mr. W brought $n of your letters home from $whose land: they're in your bag.",
        ),
      ));
    } finally {
      _bringingHome = false;
    }
  }

  // Letter gifts from the family (spec-10): any waiting ones land in the
  // rack as bonus tiles, on top of the 10, once the village has loaded.
  Future<void> _takeGifts() async {
    final online = ref.read(familyOnlineProvider.notifier);
    await online.ready;
    // The family's notes arrive a moment after the family itself.
    for (int i = 0; i < 20 && mounted; i++) {
      if (ref.read(familyOnlineProvider).stage != OnlineStage.member) return;
      if (online.waitingGiftsForMe.isNotEmpty) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted) return;
    final gifts = await online.takeGifts();
    if (!mounted || gifts.isEmpty) return;
    final controller = ref.read(gridGameControllerProvider.notifier);
    final added = <int>{};
    for (final g in gifts) {
      final slot = controller.addGiftLetter(g.letter!);
      if (slot >= 0) added.add(slot);
    }
    _update(() => _giftRackIndices = {..._giftRackIndices, ...added});
    await _saveVillage();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    await showGiftsArrived(context, ref, gifts);
  }

  // Whose land board square [i] is (own-land rule), or null.
  String? _ownerNameOf(int i) {
    final data = _livePlanet();
    final owner = landOwner(i ~/ kPlanetBoard, i % kPlanetBoard, _slot, data.takenSlots);
    return owner == null ? null : data.players[owner]?.name;
  }

  // The planet with your village as it is right now. The same object until
  // something on it changes, so nothing is worked out or painted again.
  /// Whether square [i] is someone else's land (a family member's, or another
  /// player's on this phone): you only build on your own side.
  bool _onOthersGround(int i) {
    if (_restoring) return false;
    final taken = _livePlanet().takenSlots;
    if (taken.length < 2) return false;
    return onOthersLand(i ~/ kPlanetBoard, i % kPlanetBoard, _slot, taken);
  }

  // A waiting shore: room for family, and the way to the family page.
  Future<void> _roomForFamily() => showVillageSheet<void>(
        context,
        Builder(
          builder: (sheetContext) => RoomForFamilyCard(onInvite: () {
            Navigator.of(sheetContext).pop();
            final online = ref.read(familyOnlineProvider).stage == OnlineStage.member;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => online ? const FamilyOnlineScreen() : const FamilyScreen(),
            ));
          }),
        ),
      );
}
