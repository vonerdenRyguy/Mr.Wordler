import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/board_letters.dart';
import '../game/word_runs.dart' show WordRun, joinedOnly, settle;
import '../daily/word_of_the_day.dart';
import '../game/word_landing.dart' show wordCheckProvider;
import '../players/family_widgets.dart';
import '../players/family_word.dart';
import '../players/player_summary.dart';
import '../play/hung_drawings.dart';
import '../play/plays.dart' show playTableProvider;
import '../players/players.dart';
import '../settings/word_level.dart';
import '../shop/shop_items.dart' show shopItemById;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../village/block_homes.dart';
import '../village/magic_word.dart';
import '../village/structures.dart';
import '../village/village_art.dart';
import '../village/village_cards.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../online/family_villages.dart';
import '../dictionary/definition_service.dart';
import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../explore/shrine_powers.dart';
import '../letterra/globe_view.dart';
import '../letterra/globe_painter.dart';
import '../letterra/planet.dart';
import '../letterra/planet_data.dart';
import '../letterra/street.dart';
import '../villagers/families.dart';
import '../villagers/family_walkers.dart';
import '../villagers/villager_scenes.dart' show TownNews;
import '../villagers/villager_look.dart' show setVillagerLooks;
import '../letterra/town_life.dart';
import '../settings/settings_controller.dart';
import '../online/family_online_controller.dart';
import 'family_online_screens.dart';
import 'family_word_online_screens.dart';
import 'family_word_play.dart';
import 'homes_screens.dart';
import 'infinite_estate_screen.dart';
import '../fair/fair_controller.dart' show footbridgesOf;
import 'players_screens.dart';

import '../shop/shop_controller.dart' show tileOf;

// The family screens (spec-07): today's family word, and the family page
// with everyone on this phone.

class FamilyWordScreen extends ConsumerStatefulWidget {
  const FamilyWordScreen({super.key});

  @override
  ConsumerState<FamilyWordScreen> createState() => _FamilyWordScreenState();
}

class _FamilyWordScreenState extends ConsumerState<FamilyWordScreen> with PlayerSummaries {
  List<String> get _ids => [for (final p in ref.read(playersProvider).players) p.id];

  /// Pays out if that guess found the word.
  bool _paid(bool right) {
    if (ref.read(familyWordProvider.notifier).today(DateTime.now()).solved) claimFamilyCoins(ref, context);
    return right;
  }

  @override
  Widget build(BuildContext context) {
    // In an online family, the family word is the online one (spec-09).
    if (ref.watch(familyOnlineProvider.select((s) => s.stage)) == OnlineStage.member) {
      return const OnlineFamilyWordScreen();
    }
    final players = ref.watch(playersProvider);
    ref.watch(familyWordProvider);
    final now = DateTime.now();
    final data = ref.read(familyWordProvider.notifier).today(now);
    final words = ref.watch(wordsOfTheDayProvider).valueOrNull;
    if (words == null || words.isEmpty) {
      return const WordlerScaffold(title: 'Our word', body: SizedBox.shrink());
    }
    final entry = familyWordFor(now, words);
    final word = entry.word;

    final me = players.current, family = ref.read(familyWordProvider.notifier);
    return FamilyWordPage(
      // Each person starts afresh when the phone is passed on.
      key: ValueKey(me.id),
      entryWord: word,
      meaning: entry.meaning,
      data: data,
      people: [
        for (final p in [me, ...players.players.where((p) => p.id != me.id)])
          WordPerson(player: p, name: p.name, guessesLeft: data.guessesLeft(p.id)),
      ],
      colorOf: (id) => players.byId(id)?.color,
      onPass: (p) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PassPhoneScreen(player: p, summary: summaries[p.id]),
      )),
      onLetter: (letter) async => _paid(family
          .guessLetter(playerId: me.id, letter: letter, now: DateTime.now(), word: word, playerIds: _ids)
          .isNotEmpty),
      onWord: (text) async => _paid(
          family.guess(text: text, playerId: me.id, now: DateTime.now(), word: word, playerIds: _ids)),
    );
  }
}

/// Everyone on this phone, with their level and progress. Reached from
/// Home's Family button, and from Settings when there is only one player.
class FamilyScreen extends ConsumerStatefulWidget {
  const FamilyScreen({super.key});

  @override
  ConsumerState<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends ConsumerState<FamilyScreen> with PlayerSummaries {
  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<Object?>(builder: (_) => screen));
    refreshSummaries();
  }

  @override
  Widget build(BuildContext context) {
    final players = ref.watch(playersProvider);
    final family = ref.watch(familyWordProvider);
    return WordlerScaffold(
      title: players.isFamily ? 'The family' : 'Players on this phone',
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          if (players.isFamily) ...[
            ChunkyCard(
              color: WColors.sunTint,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Family words found', style: WText.heading.copyWith(fontSize: 20)),
                        Text(
                          family.total == 0
                              ? 'None yet. Today could be the first.'
                              : '${family.streak} day${family.streak == 1 ? '' : 's'} in a row · ${family.total} in all',
                          style: WText.bodyBold.copyWith(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                  Text('${family.total}', style: WText.number),
                ],
              ),
            ),
            const SizedBox(height: WSize.gap3),
          ] else ...[
            const Text(
              'Add the people you share this phone with. Each one gets their own village, coins and puzzles, '
              'and you all work on a family word together.',
              style: WText.body,
            ),
            const SizedBox(height: WSize.gap3),
          ],
          for (final p in players.players)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap3),
              child: _FamilyRow(
                player: p,
                summary: summaries[p.id],
                isMe: p.id == players.currentId,
                onEdit: () => _push(AddPlayerScreen(editing: p)),
                onVisit: p.id == players.currentId ? null : () => _push(VisitVillageScreen(player: p)),
              ),
            ),
          if (players.isFamily)
            const Text(
              "Visit shows someone's village. You can look around, but only they can build there.",
              style: WText.label,
            ),
          const SizedBox(height: WSize.gap3),
          if (players.canAdd)
            ChunkyButton(
              label: 'Add a player',
              kind: ChunkyKind.secondary,
              expand: true,
              onPressed: () => _push(const AddPlayerScreen()),
            ),
          const SizedBox(height: WSize.gap4),
          const ChunkyCard(
            padding: EdgeInsets.symmetric(horizontal: WSize.gap4, vertical: 4),
            child: FamilyOnlineRow(),
          ),
        ],
      ),
    );
  }
}

class _FamilyRow extends StatelessWidget {
  const _FamilyRow({
    required this.player,
    required this.summary,
    required this.isMe,
    required this.onEdit,
    required this.onVisit,
  });

  final Player player;
  final PlayerSummary? summary;
  final bool isMe;
  final VoidCallback onEdit;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) {
    final summary = this.summary;
    return ChunkyCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          PlayerAvatar(player: player, size: 48),
          const SizedBox(width: WSize.gap3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isMe ? '${player.name} (you)' : player.name, style: WText.heading.copyWith(fontSize: 20)),
                if (summary != null) ...[
                  Text(summary.level.info.name, style: WText.bodyBold.copyWith(fontSize: 15)),
                  Text('Journal ${summary.journal}/${kMagicWords.length}', style: WText.label),
                ],
              ],
            ),
          ),
          ChunkyIconButton(icon: Icons.edit, tooltip: 'Change ${player.name}', onPressed: onEdit),
          if (onVisit != null) ...[
            const SizedBox(width: WSize.gap2),
            ChunkyButton(label: 'Visit', kind: ChunkyKind.secondary, size: ChunkySize.small, onPressed: onVisit),
          ],
        ],
      ),
    );
  }
}

/// Where a visit looks: the newest building, or the letter nearest the middle
/// of the village, but always a square that has a letter on it. [now] is where
/// it looks already, kept while a letter still stands there.
int visitFocus(Map<int, String> letters, List<BoardStructure> buildings, {int? now}) {
  if (now != null && letters.containsKey(now)) return now;
  for (final b in buildings.reversed) {
    if (letters.containsKey(b.middle)) return b.middle;
  }
  final list = letters.keys.toList();
  final r = list.fold<double>(0, (t, i) => t + i ~/ kPlanetBoard) / list.length;
  final c = list.fold<double>(0, (t, i) => t + i % kPlanetBoard) / list.length;
  double d(int i) => math.pow(i ~/ kPlanetBoard - r, 2) + math.pow(i % kPlanetBoard - c, 2).toDouble();
  return list.reduce((a, b) => d(a) <= d(b) ? a : b);
}

/// Another player's village, to look at (spec-22 C): their streets on the
/// planet, close up. Pan and zoom, tap a building or word for its card;
/// nothing can be moved or built.
class VisitVillageScreen extends ConsumerStatefulWidget {
  const VisitVillageScreen({super.key, required this.player, this.familyUid});

  final Player player;

  /// spec-19: an online family member's uid. Their village is then read from
  /// what they shared, not from a save on this phone.
  final String? familyUid;

  @override
  ConsumerState<VisitVillageScreen> createState() => _VisitVillageScreenState();
}

class _VisitVillageScreenState extends ConsumerState<VisitVillageScreen> {
  PlanetData? _planet;
  int? _focus;
  bool _loaded = false;
  List<BoardStructure> _structures = const [];
  List<WordRun> _words = const [];
  Map<String, SpriteMeta> _meta = const {};
  Set<int> _highlight = const {};

  // Their villagers, about their own town only (Ryan, 2026-12-10).
  List<TownFolk> _folk = const [];
  // Their villager homes: who lives in which.
  Map<String, BlockHome> _livesIn = const {};
  List<Resident> _people = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // Only the cards' pictures: the planet doesn't wait for them.
    VillageArt.loadMeta().then((meta) => _meta = meta, onError: (_) {});
    final uid = widget.familyUid;
    if (uid != null) return _loadShared(uid);
    final raw = await VillageSaveController(prefix: widget.player.prefix).load();
    PlanetData? planet;
    int? focus;
    if (raw != null && raw.boardCells.any((c) => c != null)) {
      // Only read: the save is laid on the planet the way the village does,
      // and nothing is written back.
      final saved =
          migrateVillageSave(raw, rackSize: InfiniteEstateScreen.rackSize, planetSlot: raw.planetSlot ?? 0);
      const size = InfiniteEstateScreen.boardSize;
      final board = saved.starActive
          ? null
          : joinedOnly(await settle(saved.boardCells, size, size, ref.read(wordCheckProvider), kept: saved.keptRuns, turn: harborTurn(saved.planetSlot ?? 0)),
              saved.boardCells, size,
              exempt: saved.keptBuildings,
              home: harborCell(saved.planetSlot ?? 0));
      _structures = computeStructures(board?.settledRuns ?? const [],
          kept: saved.keptBuildings, houseCells: houseCellsOnBoard(saved.boardCells, board?.looseCells));
      _words = board?.settledRuns ?? const [];
      final letters = saved.boardCells.letters;
      planet = PlanetData.of(PlanetVillage(
        player: widget.player,
        yours: false, // visiting: their letters keep their own look
        slot: saved.planetSlot ?? 0,
        letters: letters,
        runs: [for (final b in _structures) (word: b.def.word, cells: b.ordered)],
        fog: saved.cleared == null ? null : FogMap.fromBase64(saved.cleared!),
        loose: board?.looseCells ?? letters.keys.toSet(),
        footbridges: await footbridgesOf(widget.player),
        shrines: shrineSpots(IslandMap.letterra(seed: saved.mapSeed, slot: saved.planetSlot ?? 0), saved.shrines),
        decor: saved.decor,
        tile: await tileOf(widget.player),
      ));
      focus = visitFocus(letters, _structures);
      final villagers = saved.villagers.villagers;
      final homes = blockHomesOf(planet.villages.first);
      setVillagerLooks(saved.villagers.looks, harbor: saved.planetSlot ?? 0);
      _livesIn = saved.villagers.homesIn(homes);
      _people = [
        for (final v in villagers) (id: v.id, name: v.name, best: v.bestFriend, harbor: saved.planetSlot ?? 0),
      ];
      _folk = [
        for (final v in villagers)
          TownFolk(id: v.id, name: v.name, best: v.bestFriend, harbor: saved.planetSlot ?? 0, home: _livesIn[v.id], partner: v.partner, look: v.look),
      ];
    }
    if (mounted) {
      setState(() {
        _planet = planet;
        _focus = focus;
        _loaded = true;
      });
    }
  }

  // spec-19: a family member's village on the family planet.
  // Read again whenever their shared village changes while you look (the first
  // copy right after the app starts can be an old one kept on this phone).
  int _reading = 0;
  Future<void> _loadShared(String uid) async {
    final reading = ++_reading;
    final online = ref.read(familyOnlineProvider);
    final land = online.lands[uid];
    if (land == null && _planet != null) return; // signed out meanwhile: keep the picture
    PlanetData? planet;
    int? focus;
    if (land != null && land.letters.isNotEmpty) {
      final others = [
        for (final other in online.lands.values)
          if (other.uid != uid && online.family?.member(other.uid) != null) other,
      ];
      const size = InfiniteEstateScreen.boardSize;
      final board = List<String?>.filled(size * size, null);
      land.letters.forEach((i, letter) => board[i] = letter);
      final words = await settle(board, size, size, ref.read(wordCheckProvider),
          fixed: {for (final other in others) ...other.letters}, turn: harborTurn(land.slot));
      if (!mounted || reading != _reading) return; // newer news is being read
      _words = words.settledRuns;
      _structures = [
        for (final b in land.buildings)
          if (magicWordFor(b.word) case final def?)
            BoardStructure(
              def: def,
              positions: b.cells.toSet(),
              ordered: b.cells,
              across: b.cells.length < 2 || b.cells[1] - b.cells[0] == 1,
            ),
      ];
      planet = PlanetData.of(
        PlanetVillage(
          player: widget.player,
          yours: false, // visiting: their letters keep their own look
          slot: land.slot,
          letters: land.letters,
          runs: [for (final b in _structures) (word: b.def.word, cells: b.ordered)],
          fog: land.fogMap,
          tile: land.tile,
        ),
        [for (final other in others) familyVillage(online, other)],
      );
      // Stay where you are looking while their letters are still there.
      focus = visitFocus(land.letters, _structures, now: _focus);
      _livesIn = residentsOf(land, blockHomesOn(land.letters.keys.toSet()));
      _people = [for (final v in land.villagers) (id: v.id, name: v.name, best: false, harbor: land.slot)];
      _folk = folkOfLand(land);
    }
    if (mounted) {
      setState(() {
        _planet = planet;
        _focus = focus;
        _loaded = true;
      });
    }
  }

  Future<String?> _meaning(String word) => ref.read(definitionServiceProvider).getDefinition(word);

  Future<void> _tap(StreetHit hit, PlanetData data) async {
    switch (hit) {
      case StreetBuilding(:final run) when run < _structures.length:
        final structure = _structures[run];
        setState(() => _highlight = structure.positions);
        await showVillageSheet<void>(
          context,
          BuildingCard(
            def: structure.def,
            cardImagePath: _meta[structure.def.word]?.cardPath,
            loadDefinition: _meaning,
          ),
        );
      case StreetHome(:final home):
        final v = data.villages.first;
        setState(() => _highlight = home.cells.toSet());
        await showVillageSheet<void>(
          context,
          HomeCard(
            home: home,
            name: homeName(home, _words),
            rows: rowsOfHome(home, (i) => v.letters[i], harborTurn(v.slot)),
            tile: v.tile == null ? null : shopItemById(v.tile!)?.color,
            residents: [
              for (final p in _people)
                if (_livesIn[p.id] == home) p,
            ],
          ),
        );
      case StreetLetter(:final cell):
        final runs = _words.where((r) => r.positions.contains(cell)).toList()
          ..sort((a, b) => (a.across ? 0 : 1).compareTo(b.across ? 0 : 1));
        if (runs.isEmpty) return; // a loose letter: nothing to say about it here
        setState(() => _highlight = runs.first.positions.toSet());
        await showVillageSheet<void>(
          context,
          WordCard(
            runs: runs,
            loadDefinition: _meaning,
            onWordChanged: (run) => setState(() => _highlight = run.positions.toSet()),
          ),
        );
      default:
        return;
    }
    if (mounted) setState(() => _highlight = const {});
  }

  @override
  Widget build(BuildContext context) {
    if (widget.familyUid case final uid?) {
      ref.listen(familyOnlineProvider.select((s) => s.lands), (_, __) => unawaited(_loadShared(uid)));
    }
    final data = _planet;
    if (!_loaded || data == null) {
      return WordlerScaffold(
        title: "${widget.player.name}'s village",
        body: !_loaded
            ? const SizedBox.shrink()
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(WSize.screenPadding),
                  child: Text(
                    "${widget.player.name} hasn't built anything yet.",
                    style: WText.body,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
      );
    }
    final reduce = ref.watch(settingsProvider.select((st) => st.reduceMotion)), table = ref.watch(playTableProvider);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: kGlobeSky,
        body: GlobeView(
          // Their village moved while you looked: look again where it is now.
          key: ValueKey('visit-$_focus'),
          villages: data.villages,
          takenSlots: data.takenSlots,
          focusSlot: data.mySlot,
          isHushed: data.isHushed,
          reduceMotion: reduce,
          alwaysPan: true,
          closeUp: true,
          initialCell: _focus,
          initialZoom: kStreetZoom,
          highlight: _highlight,
          zoomButtonsBottomFor: (_) => MediaQuery.paddingOf(context).bottom + 24,
          onStreetTap: (hit) => _tap(hit, data),
          folk: {data.mySlot: _folk},
          gifts: drawingGifts(
            table,
            widget.familyUid ?? widget.player.id,
            buildings: [for (final b in _structures) b.def.word],
            taken: {},
            onTap: (t) => showDrawing(context, ref, t),
          ),
          news: TownNews(spelled: [for (final r in _words) r.word], me: widget.player.name),
          overlay: (proj, cell) => [
            Positioned.fill(
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(WSize.screenPadding),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Row(children: [
                      ChunkyIconButton(
                        icon: Icons.arrow_back,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          "${widget.player.name}'s village",
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: WText.heading.copyWith(fontSize: 26, color: WColors.ink),
                        ),
                      ),
                      const SizedBox(width: WSize.tapTarget),
                    ]),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
