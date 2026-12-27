import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'villager_figure.dart';
import '../components/bananagramsTiles.dart';
import '../components/valid_word_check.dart' show initSpellCheck;
import '../daily/daily_seed.dart';
import '../daily/word_of_the_day.dart';
import '../daily/today_list.dart';
import '../daily/word_of_the_day_controller.dart';
import '../dictionary/definition_service.dart';
import '../dictionary/local_meanings.dart';
import '../explore/explore_rules.dart';
import '../fair/fair_controller.dart' show fairProvider;
import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../explore/shrine_powers.dart';
import '../letterra/band_info.dart';
import '../explore/regions.dart';
import '../fair/fair_homes.dart';
import '../letterra/build_scene.dart';
import '../letterra/close_up.dart' show myTileTint;
import '../letterra/find_scene.dart';
import '../letterra/globe_art.dart';
import '../letterra/globe_painter.dart';
import '../letterra/globe_view.dart';
import '../letterra/planet_data.dart';
import '../letterra/something_to_find.dart';
import '../letterra/street.dart';
import '../players/players.dart';
import '../letterra/gold_star.dart';
import '../letterra/planet.dart';
import '../letterra/port.dart';
import '../letterra/port_view.dart';
import '../portfolio/level_info.dart';
import '../settings/settings_controller.dart' show settingsProvider;
import '../game/board_turn.dart';
import '../game/letter_tile.dart' show LetterTile;
import '../village/drop_reasons.dart';
import '../game/grid_board_widget.dart';
import '../game/grid_config.dart';
import '../game/grid_game_state.dart';
import '../game/grid_providers.dart';
import '../game/held_tile.dart';
import '../game/tile_location.dart';
import '../game/word_landing_banner.dart' show showLandingHint, showLandingXp;
import '../game/word_landing.dart' show fixedLettersProvider, readingTurnProvider, startCellProvider, tileLandingProvider, wordCheckProvider;
import '../game/word_runs.dart';
import '../online/family_online_controller.dart';
import '../online/family_planet.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart';
import 'planet_moments.dart';
import '../letterra/light_words.dart';
import 'lantern_screens.dart';
import '../village/village_words.dart';
import 'family_online_screens.dart' show FamilyOnlineScreen;
import 'family_screens.dart' show FamilyScreen, VisitVillageScreen;
import 'helping_screens.dart' show showGiftsArrived;
import 'planet_bottom.dart';
import '../portfolio/portfolio_controller.dart';
import '../stats/mode_stats_controller.dart';
import '../village/block_homes.dart';
import '../village/bridge_transform.dart';
import '../village/village_layout.dart';
import '../village/words_camera.dart';
import '../village/magic_word.dart';
import '../village/structures.dart';
import '../village/village_art.dart';
import '../village/village_cards.dart';
import '../village/village_rewards.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../letterra/tiny_town.dart' show TinyTown;
import '../villagers/garden_job.dart';
import '../villagers/word_asks.dart';
import '../villagers/word_jobs.dart';
import 'word_job_card.dart';
import '../villagers/families.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_scenes.dart' show TownNews;
import 'garden_job_screen.dart';
import '../villagers/villager_look.dart';
import '../villagers/family_walkers.dart';
import '../letterra/town_life.dart';
import 'homes_screens.dart';
import '../letterra/town_layer.dart' show BuildingPicture, paintFind, paintTownPerson;
import 'island_sheet.dart';
import 'shrine_card.dart';
import 'journey_screen.dart';
import 'villager_album.dart';
import '../villagers/villager_names.dart';
import '../villagers/wish.dart';
import '../settings/word_level.dart' show WordLevel;
import 'villagers_screens.dart';

import '../tips/first_tips.dart';
import '../ui/chunky_button.dart';
import '../ui/letter_bag.dart';
import '../ui/home_nav.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_items.dart';
import '../sound/sound_service.dart';
import '../ui/gold_chest.dart';
import '../ui/reward_moment.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../lore/chapter_card.dart';
import '../lore/lore_data.dart';
import '../villagers/presents.dart';
import 'present_widgets.dart';
import '../ui/wordler_dialog.dart';

import 'package:flutter/foundation.dart' show ValueListenable, listEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/loading_screen.dart';

enum _ViewMode { words, planet }

// Infinite Estate / Village Builder: an endless-feeling session on a large
// (500x500, pannable/zoomable) board -- not literally unbounded, but big
// enough that a normal session never reaches an edge, with the same zoom
// feel as every other mode's board and generous pan range so the space
// reads as open rather than a small fixed grid. The rack refills itself
// the instant a tile leaves it for the board (GridConfig.refillRackOnPlace),
// with balanced draws (GridConfig.balancedRefill) so it never jams; a
// "Swap letters" button trades the whole unpinned rack for coins.
//
// 500x500 = 250,000 cells -- far too many to build eagerly (see every
// other mode's GridBoardView, which does exactly that and is fine at
// 10x10). Instead the board is rendered lazily via
// InteractiveViewer.builder: only cells that actually intersect the
// current viewport are ever built (see GridBoardView.cellSize), so
// panning/zooming stays smooth regardless of how much of the estate has
// been explored.
//
// The village persists across sessions: the board is saved after every
// change and restored on open, so structures a player builds stay built.
// There's no win condition -- "End Session" just cashes out the score
// growth since the last cash-out into currency/XP and lets the player
// leave; the village itself is never reset.
class InfiniteEstateScreen extends StatelessWidget {
  const InfiniteEstateScreen({
    super.key,
    this.openVillagers = false,
    this.focusCell,
    this.startOnPlanet = false,
    this.planet,
  });

  /// Open on the planet (a tap on Home's) instead of on Words.
  final bool startOnPlanet;

  /// Home's planet: the other players' villages, and yours until it has loaded.
  final ValueListenable<PlanetData?>? planet;

  /// Open looking at this board square (planet mode's Show me).
  final int? focusCell;

  /// Open straight onto the Your villagers page (Me's shortcut, spec-18).
  final bool openVillagers;

  static const int boardSize = 500;
  // 10 big tiles in 2 rows of 5 (was 21). Saves from the 21-tile days are
  // migrated on load -- see village_save_migration.dart.
  static const int rackSize = kVillageRackSize;
  static const int swapCost = 5;
  // Fixed on-screen size (at zoom scale 1.0) of one board cell, in logical
  // pixels -- see GridBoardView.cellSize. Chosen to be comfortably
  // tappable without the lazily-built board needing to know anything
  // about the viewport's own dimensions.
  static const double cellSize = 44.0;
  // Board centre cell index: the village starts here and the island map
  // is seeded around it.
  static const int homeIndex = boardSize ~/ 2 * boardSize + boardSize ~/ 2;
  // Comfortably more than a long session will draw through; the letter
  // pool repeats its weighted distribution to cover any size (see
  // LetterGenerator.generateLetters), so this just needs to be "a lot".
  static const int totalPoolSize = 3000;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        gridConfigProvider.overrideWithValue(
          const GridConfig(
            boardWidth: boardSize,
            boardHeight: boardSize,
            rackSize: rackSize,
            totalPoolSize: totalPoolSize,
            refillRackOnPlace: true,
            balancedRefill: true,
          ),
        ),
        startCellProvider.overrideWith((ref) => null),
        guideSpotProvider.overrideWith((ref) => null),
        fixedLettersProvider.overrideWith((ref) => const {}),
        readingTurnProvider.overrideWith((ref) => 0),
      ],
      child: _InfiniteEstateBody(
        openVillagers: openVillagers,
        focusCell: focusCell,
        startOnPlanet: startOnPlanet,
        planet: planet,
      ),
    );
  }
}

// A grass field: the grid lines (Sprint 1, picked by the player) are a darker
// brown than the grass, so every style shows on open ground.
const estateTheme = GridTheme(
  boardColor: WColors.grassFieldCell,
  boardBorderColor: WColors.soilDeep,
  rackColor: WColors.soilDeep,
);

// Weights a set of currently-valid board words by length x letter rarity.
int scoreForWords(List<String> words) {
  int total = 0;
  for (final word in words) {
    int letterScore = 0;
    for (final rune in word.split('')) {
      letterScore += LetterGenerator.letterPoints[rune] ?? 0;
    }
    total += letterScore * word.length;
  }
  return total;
}

class _InfiniteEstateBody extends ConsumerStatefulWidget {
  const _InfiniteEstateBody({this.openVillagers = false, this.focusCell, this.startOnPlanet = false, this.planet});

  final bool startOnPlanet;
  final ValueListenable<PlanetData?>? planet;

  final int? focusCell;

  final bool openVillagers;

  @override
  ConsumerState<_InfiniteEstateBody> createState() => _InfiniteEstateBodyState();
}

class _InfiniteEstateBodyState extends ConsumerState<_InfiniteEstateBody>
    with WidgetsBindingObserver, TickerProviderStateMixin
    implements VillagerHost, VillagerHomes, VillagerNews {
  int _score = 0;
  // Score value already paid out as currency/XP -- End Session only
  // rewards growth past this, so re-visiting an unchanged village and
  // ending again doesn't re-pay the same structures.
  int _lastCashedOutScore = 0;
  late _ViewMode _viewMode = widget.startOnPlanet ? _ViewMode.planet : _ViewMode.words;
  List<BoardStructure> _structures = [];
  bool _computingStructures = false;

  final _saveController = VillageSaveController();
  bool _restoring = true;
  // spec-19: only one thing writes the village at a time (see FamilyPlanet).
  late final FamilyPlanet _familyPlanet = ref.read(familyPlanetProvider);

  // ── spec-15 explore state ────────────────────────────────────────────────
  late IslandMap _islandMap;
  FogMap _fog = FogMap.empty(); // replaced once the save loads
  int _mapSeed = VillageSaveData.kDefaultMapSeed;
  // spec-18: the harbor spot this village sits on, and (for a moved village)
  // the save version it came from.
  int _slot = 0;
  int? _migratedFrom;
  int get _harborIndex => harborCell(_slot);
  // spec-41: this harbor's quarter turns; words are read (and the board drawn) in it.
  int get _turn => harborTurn(_slot);
  void _applyTurn() {
    ref.read(gridGameControllerProvider.notifier).readingTurn = _turn;
    ref.read(readingTurnProvider.notifier).state = _turn;
  }

  // spec-18b: a brand-new village's first word must cover the gold star.
  bool _starStart = false;
  bool _starDone = false;
  bool get _starActive => _starStart && !_starDone;

  /// After the very first word: what to do next, until someone moves in or it
  /// is plain they have got it.
  String? get _nextStep {
    if (!_starStart || _starActive || !_scanned || !_book.isEmpty) return null;
    // A word half spelled across another makes that one unsure for a moment:
    // what he says never goes back a step.
    if (_myRuns.length > _mostRuns) _mostRuns = _myRuns.length;
    return switch (_mostRuns) {
      0 => null,
      1 => 'Now cross a new word over ${_myRuns.isEmpty ? 'it' : _myRuns.first.word}. Words share letters!',
      < 7 => 'Someone is stuck nearby! Reach them with a word to help them out.',
      _ => null,
    };
  }
  int _mostRuns = 0;
  late int _starCell = _harborIndex;
  Set<int> _offStarCells = const {};
  // Regions already celebrated (see regions.dart).
  Set<int>? _bandsReached;
  // An older save's first visit fills them in without a word.
  bool _bandsQuiet = false;
  // The port, worked out again only when the letters change.
  Port? _port;
  List<String?>? _portBoard;

  Port _portNow() {
    final board = ref.read(gridGameControllerProvider).boardCells;
    if (_port == null || !identical(board, _portBoard)) {
      _portBoard = board;
      _port = portFor(_slot, [
        for (var i = 0; i < board.length; i++)
          if (board[i] != null) i,
      ]);
    }
    return _port!;
  }

  void _placeStar() {
    if (!_starStart) return;
    _starCell = goldStarCell(_slot,
        isSea: _islandMap.isSeaIndex, taken: {for (final s in _islandMap.specials) s.cell});
    ref.read(startCellProvider.notifier).state = _starActive ? _starCell : null;
  }
  int _mapVersion = VillageSaveData.kDefaultMapVersion;
  Set<int> _everUsed = {};
  Set<String> _everWords = {};
  Set<String> _foundSpecials = {};
  Set<ShrineKind> _shrines = {};

  // The day each shrine's power was last used.
  Map<String, String> _shrineDays = {};
  Set<int> _levelTreats = {};
  // spec-16: the villagers who have moved in. A notifier so the card and the
  // Your villagers page update live; saved with the village.
  final ValueNotifier<VillagerBook> _bookNotifier = ValueNotifier(const VillagerBook());
  VillagerBook get _book => _bookNotifier.value;

  // Who lives in each family member's town, by its harbor. Everyone's villagers
  // keep to their own town (Ryan, 2026-12-10).
  Map<int, List<TownFolk>> _familyFolk = const {};
  Set<int> _reachedLandmarks = {};
  Set<String> _discoveredWords = {};
  // The standing buildings the save last had (null: never stored).
  Set<String>? _savedStanding;
  // Whether the words have been read once this visit; until then nothing is
  // known to stand, so the save keeps what it had.
  bool _scanned = false;
  // Rack pinning is a pure UI affordance (no mechanical effect), so it's
  // deliberately not persisted -- it's about tracking intent within a
  // single visit, not a permanent record.
  final Set<int> _pinnedRackIndices = {};
  // Rack slots holding a letter gift from the family this visit (spec-10),
  // shown with a gold stripe. Like pins, not saved.
  Set<int> _giftRackIndices = {};

  // Your own Well gives a free letter, then needs a few hours (kWellRest).
  // Saved with the village.
  DateTime? _wellAt;
  Duration get _wellWait => wellWait(_wellAt, DateTime.now());
  // The bag's letters are showing above the rack.
  bool _bagOpen = false;

  // Free Swaps used and not back yet: each comes back an hour after it was
  // used (kSwapRest). Saved with the village.
  List<DateTime> _swapUses = const [];

  // Shows a Swap or the Well's letter the moment it is back.
  Timer? _refill;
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
      setState(() {});
      _waitForRefill();
    });
  }

  // Bridge structure ability: drives GridBoardView's InteractiveViewer to
  // jump/pan to a reached landmark. _boardViewportSize is captured by the
  // LayoutBuilder wrapping the board area and used to compute the jump
  // transform (see bridge_transform.dart) -- it's only known once that
  // area has actually been laid out, hence nullable.
  final _transformController = TransformationController();
  // The planet (spec-22): made afresh each time it opens, looking at
  // [_planetCell] (null: the whole planet).
  GlobalKey<GlobeViewState> _globe = GlobalKey<GlobeViewState>();
  int? _planetCell;
  double _planetZoom = 1;
  // Flying down to another village, or a new building landing.
  bool _planetBusy = false;
  PlanetData? _planetData;
  List<Object?> _planetKey = const [];
  List<GroundMark> _planetMarks = const [];
  // The same with the Lantern's panes (spec-19), as the planet draws them.
  List<GroundMark> _shownMarks = const [];
  // A new building dropping into place.
  ({List<int> cells, double t})? _drop;
  late final AnimationController _dropAnim;
  // The villager homes standing on blocks of your letters, who lives where,
  // and how many of each kind have been paid for (null: never counted).
  List<BlockHome> _homes = const [];
  Map<String, BlockHome> _livesIn = const {};
  List<int>? _homesPaid;

  // Gold chests opened for things built, and how many things that is so far.
  int _builtChests = 0;
  int get _built => builtSoFar(_discoveredWords, _homesPaid ?? const []);
  Map<String, SpriteMeta> _spriteMeta = const {};
  // Every valid word on the board (repeats included), for tap cards.
  List<WordRun> _wordRuns = const [];
  // spec-17: runs that aren't words, and letters that aren't settled.
  List<WordRun> _badRuns = const [];
  // Real words that don't touch the rest of the village yet.
  List<WordRun> _apartRuns = const [];
  Set<int> _looseCells = const {};
  // Loose letters that are in no real word at all: the only ones tidied away.
  Set<int> _strayCells = const {};
  // Words standing when the real-words rule arrived (see settle's `kept`).
  List<WordRun> _keptRuns = const [];
  // spec-22 E: buildings standing before the region rule, and regions whose
  // every building has been built.
  List<WordRun> _keptBuildings = const [];
  Set<int> _regionsDone = const {};
  // spec-19: family roads already celebrated, whether the clouds and the
  // Lantern have had their moment, and the harbors shared with family.
  Set<String> _claimedRoads = const {};
  bool _wallSeen = false;
  bool _lanternSeen = false;
  Set<int> _landSlots = const {};

  // ── spec-19: the family on the same planet ──────────────────────────────
  // Their letters (never over yours), the fog they cleared, and your words as
  // they last counted.
  Map<int, FamilyLetter> _family = const {};
  FogMap? _familyCleared;
  String? _familyClearedText;
  List<HeldRun> _held = const [];
  // The board as the words were last read, to know which letters are new.
  List<String?>? _scannedBoard;
  // The settled words that count for you (your own, and the ones you
  // completed through family letters).
  List<WordRun> _myRuns = const [];
  bool _refreshAgain = false;
  // Fair hearts to hand out once the buildings have been read.
  bool _heartsWaiting = false;

  // Everything you can see: your cleared land and the family's.
  FogMap get _seenFog {
    final theirs = _familyCleared;
    if (theirs == null) return _fog;
    if (!identical(_seenFrom.$1, _fog) || !identical(_seenFrom.$2, theirs)) {
      _seenFrom = (_fog, theirs);
      _seen = _fog.union(theirs);
    }
    return _seen!;
  }

  (FogMap?, FogMap?) _seenFrom = (null, null);
  FogMap? _seen;

  bool get _inOnlineFamily => ref.read(familyOnlineProvider).stage == OnlineStage.member;

  // ── spec-19: the clouds ─────────────────────────────────────────────────

  // The Cloud Cap refuses tiles to a family until its clouds open.
  bool get _cloudsClosed => cloudsClosedFor(ref.read(familyOnlineProvider), wallSeen: _wallSeen);

  bool _underClouds(int index) =>
      isUnderClouds(index ~/ InfiniteEstateScreen.boardSize, index % InfiniteEstateScreen.boardSize);

  bool _clouding = false;

  // ── spec-19: the Great Lantern ──────────────────────────────────────────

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

  bool _lighting = false;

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
      setState(() {});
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
      setState(() {});
      var climb = false;
      await _inTurn(() => showCloudsMoment(context, online, ownWord: ownWord, onClimb: () => climb = true));
      if (climb && mounted) setState(() => _showPlanetAt(kLanternCell, kStreetZoom));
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
      setState(() {});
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
    setState(() {});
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

  // spec-17: an old village is tidied once; the note about letters Mr. W put
  // back waits here (and in the save) until the player has seen it.
  bool _tidiedLoose = true;
  // Every word must join the village; false only on an older save's first load.
  bool _joinRule = true;
  // The latest board/rack/pool, kept so leaving can save without touching ref
  // (which dispose() may not use).
  GridGameState? _lastGrid;
  int _looseNote = 0;
  // The word whose card is open, lit up on the map.
  Set<int> _highlight = const {};
  Size? _boardViewportSize;
  // The board is far too large to show all at once, so the very first
  // frame instead centers the view on the village's origin (the board's
  // center -- the same point landmark.dart spreads landmarks out from)
  // rather than defaulting to InteractiveViewer's identity transform,
  // which would leave a fresh player looking at the board's empty
  // top-left corner. Set once; the player's own panning/zooming after
  // that is never overridden.
  bool _viewCentered = false;

  @override
  void initState() {
    super.initState();
    if (widget.startOnPlanet && widget.focusCell != null) {
      _planetCell = widget.focusCell;
      _planetZoom = kStreetZoom;
    }
    _dropAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
    initSpellCheck();
    WidgetsBinding.instance.addObserver(this);
    _familyPlanet.villageOpened();
    _islandMap = IslandMap.letterra(seed: _mapSeed, slot: _slot);
    _loadSavedVillage();
    VillageArt.loadMeta().then((meta) {
      if (mounted) setState(() => _spriteMeta = meta);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTidiedForLeaving();
    _songs?.leaveMusic(MusicTrack.songs);
    _familyPlanet.villageClosed();
    _transformController.dispose();
    _glide?.dispose();
    _refill?.cancel();
    _dropAnim.dispose();
    _bookNotifier.dispose();
    super.dispose();
  }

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

  // ── The Build view's land and houses (2026-12-15) ─────────────────────────

  // Off until the planet's pictures are loaded (and in most tests): then the
  // plain coloured squares, as before.
  bool get _sceneOn => GlobeArt.loaded != null;

  /// Harbors that are land on this board, not open sea.
  Set<int> get _landHarbors => {..._islandMap.takenSlots, ..._islandMap.familySlots};

  BuildScene? _scene;
  List<Object?> _sceneKey = const [];
  ui.Image? _fogPicture;
  List<Object?> _fogKey = const [];
  Uint8List? _seaMask;
  IslandMap? _seaFor;

  // Houses whose moment is still to come: only letters until they drop in.
  List<List<int>> _houseWaiting = const [];

  static bool _sameItems(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i]) && a[i] != b[i]) return false;
    }
    return true;
  }

  BuildScene? _sceneNow() {
    final art = GlobeArt.loaded;
    if (art == null) return null;
    _drawFog();
    final land = _landHarbors;
    final mapReady = art.hasMapFor(land);
    if (!mapReady) {
      // Someone just joined the shore: redraw once their land is painted.
      unawaited(art.prepareMapFor(land).then((_) {
        if (mounted) setState(() {});
      }).catchError((_) {}));
    }
    final key = [_structures, _homes, _fogPicture, _drop, _houseWaiting, _slot, _islandMap, LetterTile.faceTint, mapReady];
    if (_scene != null && _sameItems(key, _sceneKey)) return _scene;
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
    if (_sameItems(key, _fogKey)) return;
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
        setState(() => _fogPicture = image);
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

  AnimationController? _glide;

  // spec-15: golden special tile cells, for the XP multiplier.
  late final Set<int> _goldenCells = {
    for (final s in _islandMap.specials)
      if (s.kind == SpecialKind.goldenSquare) s.cell,
  };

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
    setState(() => _fog = wider);
    return true;
  }

  // spec-15: process fog clearing, XP, and special tile activation after
  // any board change. Called from _refreshStructures once currentWordRuns
  // has the latest valid words.
  //
  // - Clears fog around any run that satisfies wordClearsFog.
  // - Awards XP for newly-covered cells (via xpFor from explore_rules.dart).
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
    // words of 4 or more letters.
    final family = _inOnlineFamily;
    final seenBefore = family ? _seenFog.clearedCount : 0;
    var longWords = 0;
    final todayWords = <String>[];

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
      // Today's list: a word on a new square, or one never spelled before.
      if (newCells.isNotEmpty || (!_everWords.contains(run.word) && run.positions.any(placed.contains))) {
        todayWords.add(run.word);
      }
      if (newCells.isEmpty) continue;

      // ── XP ──────────────────────────────────────────────────────────────
      newXp += xpFor(
        run: run,
        everUsed: theirs.isEmpty ? _everUsed : {..._everUsed, ...theirs},
        everWords: _everWords,
        goldenCells: _goldenCells,
        hasGoldenLetter: false, // golden letter tiles tracked in a later commit
      );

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

      if (run.word.length >= 4) longWords++;

      // ── Track usage ─────────────────────────────────────────────────────
      _everUsed = {..._everUsed, ...run.positions.where((p) => !theirs.contains(p))};
      _everWords = {..._everWords, run.word};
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
    if (fogChanged) setState(() {}); // redraw fog overlay
    // Regions reached are your own climbing, not the family's.
    final reached = fogChanged ? regionsCleared(_fog).difference(_bandsReached ?? const {}) : const <int>{};
    _bandsReached = {...?_bandsReached, ...reached};
    final celebrate = reached.isNotEmpty && !_bandsQuiet;
    if (celebrate) {
      ref.read(portfolioProvider.notifier).addCurrency(kRegionCoins * reached.length);
    }
    await _saveVillage();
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

  // spec-36: riddle stones solved by the last word; coins and XP are paid.
  final List<LoreTablet> _newLore = [];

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

  // ── spec-16 villagers ────────────────────────────────────────────────────

  void _setBook(VillagerBook book) {
    if (!mounted) return;
    setVillagerLooks(book.looks);
    setState(() => _bookNotifier.value = book);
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

  // ── Villager homes (blocks of letters) ───────────────────────────────────

  @override
  String? homeLine(String id) {
    final home = _livesIn[id];
    if (home != null) return 'Lives in ${homeName(home, _wordRuns)}';
    return _homes.isEmpty ? 'Dreams of a home: fill a 2 by 2 block' : 'Waiting for room in a home';
  }

  @override
  List<int> get homesSoFar => _homesPaid ?? const [];

  List<String> _rowsOf(BlockHome home) {
    final board = ref.read(gridGameControllerProvider).boardCells;
    return rowsOfHome(home, (i) => board[i], _turn);
  }

  // The grandest home in [now] that wasn't there [before].
  static BlockHome? _bestNewHome(List<BlockHome> before, List<BlockHome> now) {
    final fresh = [for (final h in now) if (!before.contains(h)) h]
      ..sort((a, b) => b.kind.index.compareTo(a.kind.index));
    return fresh.firstOrNull;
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
    final home = _bestNewHome(before, _homes)!;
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
    setState(() => _highlight = home.cells.toSet());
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
    if (mounted) setState(() => _highlight = const {});
  }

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

  // ── spec-19: roads ──────────────────────────────────────────────────────

  bool _claiming = false;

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
    for (final mine in [
      for (var i = 0; i < board.length; i++)
        if (board[i] != null) i,
    ]) {
      for (final theirs in land?.letters.keys ?? const <int>[]) {
        final d = (mine ~/ bw - theirs ~/ bw).abs() + (mine % bw - theirs % bw).abs();
        if (d < best) {
          best = d;
          cell = mine;
        }
      }
    }
    setState(() => _showPlanetAt(cell, kStreetZoom));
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

  // Villagers: anyone whose square now holds a letter of a real word moves
  // in; wishes whose day has come arrive; wishes the board now answers come
  // true. All three work from the words on the board, so an older village
  // (or a word that was already there) counts too.
  Future<void> _processVillagers(List<WordRun> runs) async {
    // 1. Move in.
    for (final tile in _islandMap.villagers) {
      if (_book.isMet(tile.id)) continue;
      // A word of 3+ letters, so a 2-letter word on the way to a longer one
      // doesn't interrupt the player.
      final hit = runs.where((r) => r.word.length >= 3 && r.positions.contains(tile.cell)).toList();
      if (hit.isEmpty) continue;
      final names = nameChoicesFor(tile.id, taken: _book.names);
      final villager = Villager(
        id: tile.id,
        name: names.first,
        cell: tile.cell,
        movedInWord: hit.first.word,
        wish: _newWishFor(tile.cell, runs),
      );
      _setBook(_book.moveIn(villager));
      final name = await _inTurn(
          () => showMoveIn(context, villager: villager, word: hit.first.word, nameChoices: names));
      if (!mounted || name == null) return;
      _setBook(_book.rename(villager.id, name));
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
    if (result.granted.isEmpty) return _familyNews();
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
    await _familyNews();
  }

  // Two friends move in together, or a child comes to an empty house: one such
  // thing a visit, as you arrive (never in the middle of building).
  Future<void> _familyNews() async {
    if (_familyNewsRead || _restoring || _homes.isEmpty) return;
    _familyNewsRead = true;
    final now = DateTime.now(), empty = emptyHomes(_homes, _livesIn);
    if (empty.isNotEmpty) {
      if (_book.nextKid(now) case (final a, final b, final id)) {
        final names = nameChoicesFor(id, taken: _book.names);
        _setBook(_book.addKid(id, names.first, now));
        final home = _livesIn[id] ?? empty.first;
        final name = await _inTurn(() => showLittleOne(context, a, b, _book.byId(id)!,
            home: homeName(home, _wordRuns), nameChoices: names));
        if (mounted && name != null) _setBook(_book.rename(id, name));
        return;
      }
    }
    if (_book.nextCouple case (final a, final b)) {
      _setBook(_book.pair(a.id, b.id, now));
      final home = _livesIn[a.id];
      await _inTurn(
          () => showMovedInTogether(context, a, b, home: home == null ? null : homeName(home, _wordRuns)));
    }
  }

  bool _familyNewsRead = false;

  // XP outside a word (a wish), with the same level-up treats.
  Future<void> _giveXp(int xp) async {
    if (!mounted || xp <= 0) return;
    ref.read(portfolioProvider.notifier).addXp(xp);
    await _payLevels();
  }

  // VillagerHost: what the card and the Your villagers page ask of the screen.
  @override
  ValueListenable<VillagerBook> get villagerBook => _bookNotifier;

  @override
  WordLevel get wordLevel => ref.read(settingsProvider).wordLevel;

  @override
  IslandMap get islandMap => _islandMap;

  @override
  void renameVillager(String id, String name) => _setBook(_book.rename(id, name));

  @override
  void dressVillager(String id, String look) => _setBook(_book.dress(id, look));

  @override
  void openVillagerCard(String id) => showVillagerCard(context, this, id);

  // A villager tapped in the village: their card also leads to the others.
  void _meetVillager(String id) => showVillagerCard(context, this, id, onSeeOthers: _openVillagersPage);

  @override
  void findVillager(String id) {
    final v = _book.byId(id);
    if (v == null) return;
    if (_viewMode == _ViewMode.words) return _centerOn(v.cell);
    _globe.currentState?.goToVillager(id);
  }

  // Outlines through the fog for everything not found yet, and villagers not
  // met yet.
  List<GroundMark> _markers() => [
        for (final sp in _islandMap.specials)
          if (sp.kind == SpecialKind.villager ? !_book.isMet(sp.id) : !_foundSpecials.contains(sp.id))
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
              look: v.look),
      ];

  @override
  TownNews get townNews {
    final words = _everWords;
    if (!identical(words, _newsFrom)) {
      _newsFrom = words;
      _news = TownNews(spelled: words, me: ref.read(playersProvider).current.name);
    }
    return _news;
  }

  Set<String>? _newsFrom;
  TownNews _news = TownNews();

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
          child: _sceneOn
              ? CustomPaint(painter: _StandingVillager(v.id, v.bestFriend))
              : FittedBox(child: Padding(padding: const EdgeInsets.all(4), child: VillagerFace(id: v.id, name: v.name, size: 44, happy: v.bestFriend))),
        ),
      );
    }
    final sp = _islandMap.specialAt(index);
    if (sp == null) return null;
    final unfound = sp.kind == SpecialKind.villager ? !_book.isMet(sp.id) : !_foundSpecials.contains(sp.id);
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

  // Centers whichever view is showing on board cell [index].
  void _centerOn(int index) {
    if (_viewMode == _ViewMode.words) {
      _centerWordsOn(index, transformScale(_transformController.value));
      return;
    }
    _globe.currentState?.walkTo(index, math.max(kStreetZoom, _globe.currentState!.zoom));
  }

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
    setState(() => _restoring = false);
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
    // The family sees this player is playing (spec-19).
    unawaited(ref.read(familyOnlineProvider.notifier).markSeen());
    await _takeGifts();
    await _takeFairHearts();
    if (widget.openVillagers && mounted) _openVillagersPage();
  }

  // spec-44 B: a Letter Fair game played since the last visit, whose home
  // building stands here, gives a villager a heart (once a day a game).
  Future<void> _takeFairHearts() async {
    if (!mounted || _book.isEmpty) return;
    // Still working out what stands: a heart taken now could be lost.
    if (_computingStructures) {
      _heartsWaiting = true;
      return;
    }
    final games = await takeFairHearts({for (final b in _structures) b.def.word});
    if (!mounted || games.isEmpty) return;
    final lines = <String>[];
    var present = 0;
    for (final g in games) {
      final who = _book.grownUps[(dayNumber(DateTime.now()) + g.index + 3) % _book.grownUps.length];
      final thanks = _book.thank(who.id);
      if (!thanks.gained) continue;
      _setBook(thanks.book);
      if (thanks.becameBestFriend) present += kBestFriendCoins;
      lines.add('${who.name} loved your ${g.title} game at the ${g.homeName}: +1 heart'
          '${thanks.becameBestFriend ? ', best friends now (+$kBestFriendCoins coins)' : ''}');
    }
    if (lines.isEmpty) return;
    if (present > 0) ref.read(portfolioProvider.notifier).addCurrency(present);
    await _saveVillage();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(lines.join('\n'))));
  }

  // Letters of yours that stand on someone else's land (built there before
  // the own-land rule) go back into your bag, with a note. Their land is
  // theirs: your letters there would only sit in the middle of their village.
  bool _bringingHome = false;
  Future<void> _bringHomeFromOthersLand() async {
    if (!mounted || _restoring || _bringingHome) return;
    final data = _livePlanet();
    if (data.takenSlots.length < 2) return;
    final board = ref.read(gridGameControllerProvider).boardCells;
    final cells = <int>{};
    final owners = <int>{};
    for (var i = 0; i < board.length; i++) {
      if (board[i] == null || _family.containsKey(i)) continue;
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

  // "Mr. W put 3 letters back in your rack", once.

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
          if (sp.kind == SpecialKind.villager ? _book.isMet(sp.id) : _foundSpecials.contains(sp.id)) sp.cell,
        for (final r in _keptRuns) ...r.positions,
        for (final r in _wordRuns) ...r.positions,
      };

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Going to the background may be for good: keep the tidied village on disk
    // (the screen itself keeps its letters if the player comes straight back).
    if (state == AppLifecycleState.paused) _saveTidiedForLeaving();
  }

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

  void _togglePin(int rackIndex) {
    setState(() {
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
        setState(() => _giftRackIndices = gifts);
      }
    }
    if (_pinnedRackIndices.isEmpty) return;
    final updated = _followLetters(_pinnedRackIndices, previous, next);
    if (updated.length != _pinnedRackIndices.length || !updated.containsAll(_pinnedRackIndices)) {
      setState(() {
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
    setState(() => _giftRackIndices = {..._giftRackIndices, ...added});
    await _saveVillage();
    if (!mounted) return;
    HapticFeedback.lightImpact();
    await showGiftsArrived(context, ref, gifts);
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
      for (var i = 0; i < board.length; i++)
        if (board[i] != null && _islandMap.bandAtIndex(i) == band) i,
    ];
    return there.isNotEmpty
        ? there[there.length ~/ 2]
        : villageOpening(board, InfiniteEstateScreen.boardSize, last: _lastBuilt, emptyCell: _harborIndex);
  }

  // Re-derives which magic words are currently built (see BoardStructure's
  // doc comment: this is a rendering computation over the live board, not
  // a separately persisted structures list). Triggered after every board
  // change via ref.listen in build(); guarded against overlapping runs the
  // same way Theme Rush guards its own auto-check.
  //
  // "Discovered" (for the Discovery Journal) is a separate, permanent
  // record: once a magic word has been built at least once, it stays
  // marked discovered even if its letters are later moved away and the
  // structure itself disappears.
  Future<void> _refreshStructures() async {
    // One reading at a time; a change that arrives meanwhile is read after.
    if (_computingStructures) {
      _refreshAgain = true;
      return;
    }
    _computingStructures = true;
    try {
      do {
        _refreshAgain = false;
        await _readBoard();
      } while (_refreshAgain && mounted);
    } finally {
      _computingStructures = false;
    }
    if (_heartsWaiting && mounted) {
      _heartsWaiting = false;
      unawaited(_takeFairHearts());
    }
  }

  Future<void> _readBoard() async {
      // A kept word stops being kept as soon as a letter of it moves.
      final cellsNow = ref.read(gridGameControllerProvider).boardCells;
      final stillKept = pruneKept(_keptRuns, cellsNow);
      final stillBuildings = pruneKept(_keptBuildings, cellsNow);
      final keptChanged = stillKept.length != _keptRuns.length || stillBuildings.length != _keptBuildings.length;
      if (keptChanged) {
        _keptRuns = stillKept;
        _keptBuildings = stillBuildings;
      }
      // spec-19: which letters are new since the last reading.
      final scanned = _scannedBoard;
      final placed = <int>{
        if (scanned != null && !identical(scanned, cellsNow))
          for (var i = 0; i < cellsNow.length; i++)
            if (cellsNow[i] != null && cellsNow[i] != scanned[i]) i,
      };
      const size = InfiniteEstateScreen.boardSize;
      final words = await readVillageWords(
        cellsNow,
        size,
        size,
        ref.read(wordCheckProvider),
        kept: _keptRuns,
        family: _familyText(),
        held: _held,
        placed: placed,
        inFamily: _inOnlineFamily,
        joinExempt: _keptBuildings,
        home: _starStart ? _starCell : _harborIndex,
        turn: _turn,
      );
      if (!mounted) return;
      _scannedBoard = cellsNow;
      final heldChanged = !_sameHeld(_held, words.held);
      _held = words.held;
      final board = words.board;
      var runs = board.settledRuns;
      var mine = words.mine;
      // The first word must cover the gold star; after that it never matters.
      var offStar = const <int>{};
      if (_starActive) {
        if (mine.any((r) => r.positions.contains(_starCell))) {
          _starDone = true;
          ref.read(startCellProvider.notifier).state = null;
          ref.read(guideSpotProvider.notifier).state = null;
          await _saveVillage();
          if (!mounted) return;
        } else {
          offStar = {
            for (final r in runs)
              for (final p in r.positions)
                if (cellsNow[p] != null) p,
          };
          runs = const [];
          mine = const [];
        }
      }
      if (keptChanged || heldChanged) await _saveVillage();
      if (!mounted) return;
      final loose = {...board.looseCells, ...offStar};
      final homesBefore = _homes;
      // A house comes first (Ryan, 2026-12-21): homes are found on every
      // letter, and a building word inside one is part of the house.
      final homes = blockHomesOn({
        for (var i = 0; i < cellsNow.length; i++)
          if (cellsNow[i] != null && !loose.contains(i)) i,
      });
      final structures = computeStructures(mine, kept: _keptBuildings, houseCells: homeCellsOf(homes));
      final newlyDiscovered = newDiscoveries(structures, _discoveredWords);
      // "Built" means standing (Ryan, 2026-12-21): save when that changes, so
      // the Fair and the Journey see it.
      final standingNow = {for (final b in structures) b.def.word};
      final standingChanged = _savedStanding == null || !setEquals(_savedStanding, standingNow);
      final waiting = _sceneOn && !ref.read(settingsProvider).reduceMotion
          ? [
              if (newlyDiscovered.isNotEmpty) structures.lastWhere((b) => b.def.word == newlyDiscovered.first).ordered,
              if (_homesPaid case final paid? when newHomeCoins(paid, homes) > 0)
                if (_bestNewHome(homesBefore, homes) case final home?) home.cells,
            ]
          : const <List<int>>[];
      setState(() {
        if (waiting.isNotEmpty) _houseWaiting = [..._houseWaiting, ...waiting];
        _scanned = true;
        _structures = structures;
        _homes = homes;
        _wordRuns = runs;
        _myRuns = mine;
        _badRuns = board.badRuns;
        _apartRuns = board.unjoinedRuns;
        _looseCells = offStar.isEmpty ? board.looseCells : {...board.looseCells, ...offStar};
        _offStarCells = offStar;
        _strayCells = board.strayCells;
        if (newlyDiscovered.isNotEmpty) {
          _discoveredWords = {..._discoveredWords, ...newlyDiscovered};
        }
      });
      if (newlyDiscovered.isNotEmpty || standingChanged) {
        await _saveVillage();
        _savedStanding = standingNow;
      }
      if (newlyDiscovered.isNotEmpty) {
        _celebrateNewBuildings(newlyDiscovered);
      }
      _houseVillagers();
      _handOutAsks();
      await _celebrateHomes(homesBefore);
      if (!mounted) return;
      await _openBuiltChests();
      if (!mounted) return;
      // A building word that just landed outside its region: say where it goes.
      if (wrongRegionNote(mine, placed, structures, houseCells: homeCellsOf(homes)) case final note? when mounted) {
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(SnackBar(duration: const Duration(seconds: 5), content: Text(note)));
      }
      await _checkRegionsDone();
      // A road is made as soon as a word of yours reaches them; its moment
      // waits its turn. (Never awaited: offline it can take a long while.)
      unawaited(_joinNeighbours(mine));
      await _processExploreRewards(mine, placed);
      await _processVillagers(mine);
      await _claimWordOfDay(mine);
      await _claimClouds();
      unawaited(_lightLantern());
      unawaited(_nextFirstTip());
  }

  // First-time tips (Sprint 1): at most one per quiet moment, after any
  // moment already waiting. The first that applies wins; the rest wait for
  // the next word or visit.
  bool _tipQueued = false;

  FirstTip? _firstTipNow() {
    bool want(FirstTip t) => firstTipWanted(ref, t);
    // (Where the first word is walked through, that says it all.)
    if (!(_starStart && harborTurn(_slot) == 0) && want(FirstTip.village)) return FirstTip.village;
    if (!_book.isEmpty && want(FirstTip.villager)) return FirstTip.villager;
    if ((!_book.isEmpty || _homes.isNotEmpty) && want(FirstTip.villagerHome)) return FirstTip.villagerHome;
    if ((_bandsReached ?? const {}).any((b) => b >= 2) && want(FirstTip.newRegion)) return FirstTip.newRegion;
    if (want(FirstTip.riddleStone) &&
        _islandMap.specials.any((s) =>
            s.kind == SpecialKind.lore && !_foundSpecials.contains(s.id) && _fog.isCleared(s.cell))) {
      return FirstTip.riddleStone;
    }
    if (_viewMode == _ViewMode.planet) {
      if (want(FirstTip.planet)) return FirstTip.planet;
      if (_openAsks().isNotEmpty && want(FirstTip.villagerAsk)) return FirstTip.villagerAsk;
      if (!_book.isEmpty && want(FirstTip.townLife)) return FirstTip.townLife;
    } else if (ref.read(gridGameControllerProvider).bag.isNotEmpty && want(FirstTip.letterBag)) {
      return FirstTip.letterBag;
    } else if (_myRuns.length >= 3 && want(FirstTip.swap)) {
      return FirstTip.swap;
    }
    return null;
  }

  Future<void> _nextFirstTip() async {
    if (_tipQueued || !mounted) return;
    await ref.read(settingsProvider.notifier).ready;
    if (!mounted) return;
    await ref.read(firstTipsProvider.notifier).ready;
    if (!mounted || _firstTipNow() == null) return;
    _tipQueued = true;
    try {
      await _inTurn(() async {
        // Worked out again: a moment may have changed what is new.
        final tip = _firstTipNow();
        if (tip == null || !mounted) return;
        await showFirstTip(context, ref, tip,
            text: tip == FirstTip.village && !_starActive
                ? 'Every new word must touch your village. Words standing apart earn nothing.'
                : null);
      });
    } finally {
      _tipQueued = false;
    }
  }

  /// Adds [words] to today's list and says how far it is. [quiet]: something
  /// more useful is being said under the word.
  Future<void> _countToday(List<String> words, {required bool quiet}) async {
    final n = await ref.read(todayListProvider.notifier).addWords(words, DateTime.now());
    if (n == null || quiet || !mounted) return;
    showLandingHint(
        ref, n >= kTodayWords ? "Today's $kTodayWords new words are done!" : 'Today: $n of $kTodayWords new words');
  }

  static bool _sameHeld(List<HeldRun> a, List<HeldRun> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].run != b[i].run || a[i].mine != b[i].mine || a[i].borrowed.length != b[i].borrowed.length) {
        return false;
      }
    }
    return true;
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
    await claims.loaded;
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

  // The moments (new building, region, road...), one at a time.
  Future<void> _rewardsShowing = Future.value();

  // Opens [show] once every moment asked for before it has closed. Null if the
  // village was left meanwhile.
  Future<T?> _inTurn<T>(Future<T> Function() show) {
    final next = _rewardsShowing.then<T?>((_) => mounted ? show() : Future<T?>.value());
    _rewardsShowing = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _refreshScore() async {
    if (_starActive) return;
    // Words through family letters aren't whole on your own board: score your
    // settled words once nothing is loose (spec-19).
    final shared = _held.any((h) => h.borrowed.isNotEmpty);
    List<String>? words;
    if (shared) {
      if (_looseCells.isEmpty) words = [for (final r in _myRuns) r.word];
    } else {
      final controller = ref.read(gridGameControllerProvider.notifier);
      final result = await controller.checkWords();
      if (!mounted) return;
      // Only a fully-valid, connected board's word list is meaningful as a
      // score -- an in-progress invalid word shouldn't count yet.
      if (result.areValid && result.areConnected) words = result.words;
    }
    if (words == null) return;
    final newScore = scoreForWords(words);
    if (newScore != _score) {
      setState(() => _score = newScore);
      ref.read(modeStatsProvider.notifier).reportInfiniteEstateScore(newScore);
    }
  }

  int get _freeSwapsLeft => freeSwapsLeft(
      used: swapsResting(_swapUses, DateTime.now()).length, hasFarm: _hasFarm, hasWind: _shrines.contains(ShrineKind.wind));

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

  // Set while the Shrine of Songs' music plays here.
  SoundController? _songs;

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
      if (mounted) setState(arrived);
      return moment();
    }
    final reduce = ref.read(settingsProvider).reduceMotion;
    final fromWords = _viewMode == _ViewMode.words;
    // In Build it drops into place right where you are playing.
    if (fromWords && _sceneOn) {
      setState(() {
        arrived();
        _drop = reduce ? null : (cells: cells, t: 0);
      });
      await _glideWordsTo(home, jump: reduce);
      if (!mounted) return;
      if (!reduce) {
        void move() => setState(() => _drop = (cells: cells, t: Curves.bounceOut.transform(_dropAnim.value)));
        _dropAnim.addListener(move);
        await _dropAnim.forward(from: 0).orCancel.catchError((_) {});
        _dropAnim.removeListener(move);
        if (!mounted) return;
        setState(() => _drop = null);
      }
      return moment();
    }
    if (_houseWaiting.isNotEmpty) setState(arrived);
    return _dropOnPlanet(cells, home, moment);
  }

  Future<void> _dropOnPlanet(List<int> cells, int home, Future<void> Function() moment) async {
    final reduce = ref.read(settingsProvider).reduceMotion;
    final fromWords = _viewMode == _ViewMode.words;
    setState(() {
      _planetBusy = true;
      if (fromWords) _showPlanetAt(home, reduce ? kHouseZoom : kStreetZoom);
      _drop = reduce ? null : (cells: cells, t: 0);
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await _globe.currentState?.walkTo(home, kHouseZoom, milliseconds: 900);
    if (!mounted) return;
    if (!reduce) {
      void move() => setState(() => _drop = (cells: cells, t: Curves.bounceOut.transform(_dropAnim.value)));
      _dropAnim.addListener(move);
      await _dropAnim.forward(from: 0).orCancel.catchError((_) {});
      _dropAnim.removeListener(move);
      if (!mounted) return;
    }
    setState(() => _drop = null);
    await moment();
    if (!mounted) return;
    setState(() {
      _planetBusy = false;
      if (fromWords) _viewMode = _ViewMode.words;
    });
  }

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
      setState(() {});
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

  // Whose land board square [i] is (own-land rule), or null.
  String? _ownerNameOf(int i) {
    final data = _livePlanet();
    final owner = landOwner(i ~/ kPlanetBoard, i % kPlanetBoard, _slot, data.takenSlots);
    return owner == null ? null : data.players[owner]?.name;
  }

  void _drawFromWell() {
    if (_wellWait > Duration.zero) return;
    // Only start the wait if a letter actually arrived
    // (it can't when the pool is empty or the bag is full).
    final before = _wellAt;
    // Set first, so the save the new letter makes carries it.
    _wellAt = DateTime.now();
    final gotLetter = ref.read(gridGameControllerProvider.notifier).drawBonusLetter();
    setState(() => gotLetter ? null : _wellAt = before);
    _waitForRefill();
    if (gotLetter) HapticFeedback.lightImpact();
    final String said;
    if (gotLetter) {
      said = 'You got the letter ${ref.read(gridGameControllerProvider).dealtLetters.last}! It\'s in your bag.';
    } else if (_bagFull) {
      said = _bagFullNote;
    } else {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(duration: const Duration(seconds: 3), content: Text(said)));
  }

  bool get _bagFull => ref.read(gridGameControllerProvider).bag.length >= kBagSize;
  static const _bagFullNote = 'Your bag is full ($kBagSize letters). Use a few, then come back.';

  // The square of the letter you last put down: the village opens there.
  int? _lastBuilt;
  final _lastBuiltKey = PlayerKeys.of('lastBuilt');

  Future<void> _noteBuilt(List<String?> before, List<String?> after) async {
    if (before.length != after.length) return;
    for (var i = 0; i < after.length; i++) {
      if (after[i] == null || before[i] != null) continue;
      _lastBuilt = i;
      await (await SharedPreferences.getInstance()).setInt(_lastBuiltKey, i);
      return;
    }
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
    setState(() => _showPlanetAt(cell, kStreetZoom));
  }

  void _showPlanetAt(int cell, double zoom) {
    _globe = GlobalKey<GlobeViewState>();
    _planetCell = cell;
    _planetZoom = zoom;
    _viewMode = _ViewMode.planet;
    // What's new up close (requests, the living town) says so once.
    WidgetsBinding.instance.addPostFrameCallback((_) => _nextFirstTip());
  }

  // Build: Words at the square in the middle of the planet's view.
  void _openWordsAt(int cell) => _centerWordsOn(cell, transformScale(_transformController.value));

  // Switches to Words view centered on board cell [index].
  void _centerWordsOn(int index, double scale) {
    final fallback = _boardViewportSize;
    _viewCentered = true;
    setState(() => _viewMode = _ViewMode.words);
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

  // ── The planet (spec-22) ──────────────────────────────────────────────────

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
      online.planet, _lanternSeen,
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
    final letters = {
      for (var i = 0; i < board.length; i++)
        if (board[i] != null) i: board[i]!,
    };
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
        final ask = _openAsks().where((a) => a.who?.id == id).firstOrNull;
        ask == null ? _meetVillager(id) : _openAsk(ask.word);
      case StreetBuilding(:final run):
        if (run < _structures.length) _openBuildingCard(_structures[run]);
      case StreetHome(:final home):
        _openHomeCard(home);
      case StreetLetter(:final cell):
        _openWordCard(cell);
      case StreetShrine(:final pic):
        _openShrine(ShrineKind.values.firstWhere((k) => k.pic == pic));
    }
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
      letters: [
        for (var i = 0; i < board.length; i++)
          if (board[i] != null) i,
      ],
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
    // Whoever is nearest to being a best friend.
    final friend = kind != ShrineKind.songs
        ? null
        : ([
            for (final v in _book.grownUps)
              if (!v.bestFriend) v,
          ]..sort((a, b) => b.hearts.compareTo(a.hearts)))
            .firstOrNull;
    final waiting = switch (kind) {
      ShrineKind.sight when hidden == null => 'You have found everything!',
      ShrineKind.wind when hidden == null => 'No fog to blow away here. Climb to a new region first.',
      ShrineKind.songs when friend == null =>
        _book.villagers.isEmpty ? 'It will sing when a villager moves in.' : 'Everyone is your best friend!',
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
        setState(() => _fog = _fog.clearAround([hidden!.cell], radius: 4));
        used();
        say('Whoosh! The fog is gone from ${hiddenName(hidden!.kind)}.');
      case ShrineKind.songs:
        final thanks = _book.thank(friend!.id);
        if (!thanks.gained) return;
        _setBook(thanks.book);
        if (thanks.becameBestFriend) ref.read(portfolioProvider.notifier).addCurrency(kBestFriendCoins);
        used();
        if (thanks.becameBestFriend) return _bestFriendMoment(_book.byId(friend.id)!);
        say('${friend.name} loved the song. +1 heart!');
      case ShrineKind.plenty:
        ref.read(gridGameControllerProvider.notifier).addGiftLetter(picked);
        used();
        say('Here is your $picked!');
    }
  }

  // Your own village: down to the streets, and stay. Another player's: fly
  // down and look.
  Future<void> _dive(PlanetData data, int slot) async {
    if (_planetBusy) return;
    setState(() => _planetBusy = true);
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
    setState(() => _planetBusy = false);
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
    setState(() => _planetBusy = true);
    if (!ref.read(settingsProvider).reduceMotion) {
      ref.read(soundProvider).play(Sfx.whoosh);
      await _globe.currentState?.diveTo(data.mySlot, cell: cell);
      if (!mounted) return;
    }
    _planetBusy = false;
    _openWordsAt(cell);
  }

  // My village from the whole planet: down past the streets to where the
  // villagers walk, and stay there.
  Future<void> _intoMyVillage(PlanetData data) async {
    if (_planetBusy) return;
    setState(() => _planetBusy = true);
    if (!ref.read(settingsProvider).reduceMotion) ref.read(soundProvider).play(Sfx.whoosh);
    await _globe.currentState?.diveTo(data.mySlot, zoom: kHouseZoom, milliseconds: 1400);
    if (!mounted) return;
    setState(() => _planetBusy = false);
  }

  Widget _planetPage() {
    ref.watch(openAsksProvider);
    ref.watch(presentsProvider);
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
                glowCells: _planetBusy ? const [] : _glowCellsFor(data),
                onGlowTap: (cell) => _showFind(data, cell),
                onVillageTap: (slot) => _dive(data, slot),
                onEmptyHarborTap: _restoring ? null : (_) => _roomForFamily(),
                onStreetTap: _restoring ? (_) {} : _onStreetTap,
                helper: _helper,
                news: _restoring ? null : townNews,
                needs: [
                  if (!_planetBusy)
                    for (final a in _openAsks())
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
                gifts: _restoring || _planetBusy ? const [] : _townGifts(reduce),
                folk: _restoring ? const {} : {..._familyFolk, data.mySlot: _folk()},
                overlay: (proj, cell) => [
                  if (!_planetBusy) _planetControls(data, proj.zoom, cell, helper),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _planetControls(PlanetData data, double zoom, int cell, bool helper) {
    final near = zoom >= kBuildZoom;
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
                      : Text(
                          kPlanetName,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: WText.heading.copyWith(fontSize: 28, color: WColors.ink),
                        ),
                ),
                const SizedBox(width: WSize.tapTarget),
              ]),
              const Spacer(),
              if (!near)
                PlanetBottom(
                  goal: _restoring ? null : townGoalFor(_bandsReached ?? const {0, 1}, _discoveredWords),
                  made: _discoveredWords,
                  onMyVillage: () => _intoMyVillage(data),
                  onGoal: () => _openGoal(townGoalFor(_bandsReached ?? const {0, 1}, _discoveredWords)!.reach),
                )
              else if (helper)
                _firstBuildingHelper(cell)
              else if (!_restoring && !_onOthersGround(cell))
                ChunkyButton(
                  key: const ValueKey('planet-build'),
                  label: 'Build',
                  icon: Icons.grid_view_rounded,
                  kind: ChunkyKind.mode,
                  modeColor: WColors.sun,
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: () => _openWordsAt(cell),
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

  // ── Thank-you presents (boards VL1-VL5) ──────────────────────────────────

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
        spot: (spots['WELL'] ?? -1) + 1,
        label: 'A free letter. Tap to take it',
        build: (size) => FreeLetterDrop(size: size),
        onTap: _drawFromWell,
      ));
    }

    if (data == null) {
      addFreeLetter();
      return out;
    }
    final now = DateTime.now();
    for (final k in data.kept) {
      final run = runOf(k.word);
      if (run < 0) continue;
      final spot = spots[k.word] = (spots[k.word] ?? -1) + 1;
      final name = _book.byId(k.from)?.name;
      out.add((
        run: run,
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
        spot: spot,
        label: 'A present from $name. Tap to open',
        build: (size) => WigglingPresent(size: size, reduceMotion: reduce),
        onTap: () => _openPresent(p),
      ));
    }
    addFreeLetter();
    return out;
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
    setState(() => _planetBusy = true);
    await showPresentOpening(context, p,
        name: name,
        reduceMotion: ref.read(settingsProvider).reduceMotion,
        sound: ref.read(soundProvider),
        first: first);
    if (!mounted) return;
    setState(() => _planetBusy = false);
    if (p.kind == PresentKind.xp) await _giveXp(p.amount);
  }

  // ── The Mill's and the Dock's word jobs (spec-43) ────────────────────────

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

  void _openAsk(String word) {
    if (word == 'GARDEN') {
      _needGarden();
    } else if (jobFor(word) case final kind?) {
      _openWordJob(kind);
    }
  }

  Future<void> _openWordJob(WordJobKind kind) async {
    final who = _askAt(kind.building)?.who;
    final round = ref.read(wordJobsProvider)?.roundsToday(kind, DateTime.now()) ?? 0;
    var best = false, helped = false;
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
          if (round > 0) {
            ref.read(portfolioProvider.notifier).addCurrency(kLaterRoundCoins);
            return (coins: kLaterRoundCoins, heart: false);
          }
          var heart = false;
          if (who != null) {
            final thanks = _book.thank(who.id);
            best = thanks.becameBestFriend;
            heart = thanks.gained;
            if (thanks.gained) {
              _setBook(thanks.book);
              unawaited(_saveVillage());
            }
          }
          ref.read(portfolioProvider.notifier).addCurrency(kWordJobCoins + (best ? kBestFriendCoins : 0));
          return (coins: kWordJobCoins, heart: heart);
        },
      ),
    );
    if (!mounted) return;
    if (best && who != null) await _bestFriendMoment(who);
    if (helped && who != null && mounted) await _promisePresent(who, kind.building);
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

  // ── The Garden's word job (spec-42) ──────────────────────────────────────

  // The villager on the planet who is being helped just now.
  TownHelper? _helper;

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
      setState(() => _helper = (id: need.who.id, at: at, pose: pose, held: held));
      return _globe.currentState?.walkToSpot(thing.far + town.front * down, kTownZoom * zoom,
              closer: true, milliseconds: stage == GardenStage.ask ? 1100 : 600) ??
          Future.value();
    }

    setState(() => _planetBusy = true);
    await look(GardenStage.ask);
    if (!mounted) return;
    var best = false, gardenHelped = false;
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
          final thanks = _book.thank(need.who.id);
          best = thanks.becameBestFriend;
          ref.read(portfolioProvider.notifier).addCurrency(kGardenCoins + (best ? kBestFriendCoins : 0));
          if (thanks.gained) {
            _setBook(thanks.book);
            unawaited(_saveVillage());
          }
          return (coins: kGardenCoins, heart: thanks.gained);
        },
      ),
    ));
    if (!mounted) return;
    if (best) {
      final v = _book.byId(need.who.id)!;
      await showRewardMoment(
        context,
        ribbon: 'Best friends!',
        title: '${v.name} loves your village',
        message: '${v.name} is now your best friend and brought a present!',
        coins: kBestFriendCoins,
        picture: VillagerFace(id: v.id, name: v.name, size: 80, happy: true),
        buttonLabel: 'Hooray!',
      );
      if (!mounted) return;
    }
    if (gardenHelped && mounted) await _promisePresent(need.who, 'GARDEN');
    if (!mounted) return;
    setState(() {
      _helper = null;
      _planetBusy = false;
    });
    await _globe.currentState?.walkToSpot(thing.far, kHouseZoom);
  }

  Future<void> _openBuildingCard(BoardStructure structure) async {
    setState(() => _highlight = structure.positions);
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
    if (mounted) setState(() => _highlight = const {});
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
    setState(() => _highlight = runs.first.positions.toSet());
    await showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => WordCard(
          runs: runs,
          loadDefinition: _loadDefinition,
          houseCells: homeCellsOf(_homes),
          onWordChanged: (run) => setState(() => _highlight = run.positions.toSet()),
          onShowInWords: (run) {
            Navigator.of(sheetContext).pop();
            _showInWords(run.positions);
          },
        ),
      ),
    );
    if (mounted) setState(() => _highlight = const {});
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

  bool _cashingOut = false;

  /// Every way out (the arrows and the phone's own Back) comes through here.
  /// Leaving pays out what the village grew since the last visit, with no
  /// questions (the red End button and its dialog are gone, 2026-12-07).
  Future<void> _leaveVillage() async {
    if (_cashingOut) return;
    _cashingOut = true;
    final back = await _takeBackUnused();
    if (!mounted) return;
    final coins = _restoring ? 0 : (_score - _lastCashedOutScore).clamp(0, 1 << 30) ~/ 20;
    ref.read(modeStatsProvider.notifier).reportInfiniteEstateScore(_score);
    if (coins > 0) {
      ref.read(portfolioProvider.notifier).addCurrency(coins);
      // What doesn't make a whole coin yet counts next time.
      _lastCashedOutScore += coins * 20;
      await _saveVillage();
    }
    if (!mounted) return;
    if (coins > 0 || back > 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text([
          if (coins > 0) '+$coins coins for growing your village.',
          if (back > 0) unusedLettersNote(back),
        ].join(' '))));
    }
    _cashingOut = false;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (gone, _) {
          if (gone) return;
          // The phone's Back closes an open bag first.
          if (_bagOpen && _viewMode == _ViewMode.words) {
            setState(() => _bagOpen = false);
          } else {
            _leaveVillage();
          }
        },
        child: _page(context),
      );

  Widget _page(BuildContext context) {
    // Recompute which magic words are currently built, and re-save, any
    // time the board/rack/pool changes -- keeps the planet in sync and
    // keeps the persisted village current without the player needing to
    // press anything or remember to save before leaving.
    ref.listen(gridGameControllerProvider, (previous, next) {
      _lastGrid = next;
      // While the save is loading, the load reads the words itself.
      if (previous?.boardCells != next.boardCells && !_restoring) {
        _refreshStructures();
        if (previous != null) unawaited(_noteBuilt(previous.boardCells, next.boardCells));
      }
      if (previous != null && previous.rackCells != next.rackCells) {
        _updatePinsAfterRackChange(previous, next);
      }
      if (!_restoring) _saveVillage();
    });
    ref.listen(familyOnlineProvider.select((s) => s.roads), (_, __) {
      _houseVillagers();
      setState(() {});
      unawaited(_claimRoads());
    });
    ref.listen(familyOnlineProvider.select((s) => s.planet), (_, __) {
      setState(() {});
      unawaited(_claimClouds().then((_) => _lightLantern()));
    });
    // spec-19: the family's villages arriving or changing.
    ref.listen(familyOnlineProvider.select((s) => (s.stage, s.lands, s.slots, s.family?.members.length)), (_, __) {
      if (!_restoring) _applyFamily();
    });

    if (_viewMode == _ViewMode.planet) return _planetPage();

    if (_restoring) {
      return const WordlerScaffold(title: 'My village', body: WordlerLoading());
    }

    final stripes = buildingStripes(_structures);
    final standing = _standCells();
    final guests = _guests(ref.watch(gridGameControllerProvider.select((s) => s.boardCells)));
    final panes = _panes();
    final scene = _sceneNow();

    // Leaving never needs a confirm: the village saves after every change.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayOnSoil,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: WColors.paper,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(WSize.gamePadding, WSize.gamePadding, WSize.gamePadding, WSize.gap2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // No back arrow: the phone's own Back leaves, and so does
                    // the planet's arrow.
                    Expanded(
                      child: _TwoLineButton(
                        buttonKey: const ValueKey('words-planet'),
                        semantics: 'Planet',
                        icon: Icons.public,
                        label: 'Planet',
                        ink: WColors.ink,
                        color: WColors.sun,
                        raised: true,
                        onTap: _openPlanet,
                      ),
                    ),
                    const SizedBox(width: WSize.gap2),
                    Expanded(
                      child: _SwapButton(
                        allPinned: _allBaseSlotsPinned(
                            ref.watch(gridGameControllerProvider.select((s) => s.rackCells))),
                        freeLeft: _freeSwapsLeft,
                        packs: ref.watch(shopProvider.select((s) => s.heldOf(kSwapPack))),
                        canAfford:
                            ref.watch(portfolioProvider.select((p) => p.currency)) >= InfiniteEstateScreen.swapCost,
                        onSwap: _onSwap,
                      ),
                    ),
                    const SizedBox(width: WSize.gap2),
                    Expanded(
                      child: _BagButton(
                        count: ref.watch(gridGameControllerProvider.select((s) => s.bag.length)),
                        open: _bagOpen,
                        onTap: () => setState(() => _bagOpen = !_bagOpen),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: WColors.grassField,
                    border: Border.symmetric(horizontal: BorderSide(color: WColors.ink, width: WSize.outline)),
                  ),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      // Recorded (not setState'd -- this must never trigger a
                      // rebuild mid-layout) purely so the Bridge jump ability
                      // knows the current viewport size when it's used later.
                      _boardViewportSize = constraints.biggest;
                      _centerViewIfNeeded(constraints.biggest);
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: GridBoardView(
                              key: const ValueKey('words'),
                              theme: estateTheme,
                              // Same zoom feel as every other mode's board; the
                              // generous pan boundary past the lazily-built
                              // board's own huge extent keeps panning to an edge
                              // from ever feeling like hitting a wall.
                              minScale: 0.2,
                              maxScale: 2.5,
                              // Tiles under ~20 px: painted in one go.
                              farScale: 0.45,
                              boundaryMargin: const EdgeInsets.all(400),
                              transformController: _transformController,
                              cellSize: InfiniteEstateScreen.cellSize,
                              turn: _turn,
                              stripes: scene == null ? stripes : const {},
                              // Sprint 1: grid style and the region-border glow.
                              gridStyle: ref.watch(settingsProvider.select((s) => s.boardGrid)),
                              regionOf: _regionOfCell,
                              // spec-15: fog overlay and drop gate.
                              cellOverlay: _fogOverlay,
                              canDropAt: (i) =>
                                  _seenFog.canSee(i) &&
                                  !_islandMap.isSeaIndex(i) &&
                                  !_islandMap.isReservedIndex(i) &&
                                  !_family.containsKey(i) &&
                                  !_onOthersGround(i) &&
                                  !(_underClouds(i) && _cloudsClosed),
                              guests: guests,
                              onGuestTap: _openFamilyLetter,
                              cellMarker: (i) => _wordsMarker(i, standing, panes),
                              scene: scene,
                              onLetterTap: _onLetterTap,
                              looseCells: _looseCells,
                              onLooseTap: _openWordCard,
                              onRefusedDrop: _explainRefusedDrop,
                            ),
                          ),
                          if (_starActive || _nextStep != null)
                            Positioned(
                              top: 8,
                              left: 12,
                              right: 12,
                              child: IgnorePointer(
                                child: _FirstSteps(
                                  star: _starActive ? _starCell : null,
                                  guide: harborTurn(_slot) == 0,
                                  after: _nextStep,
                                ),
                              ),
                            ),
                          // spec-19: whose letters are in view.
                          Positioned(
                            right: 8,
                            bottom: 8,
                            child: IgnorePointer(
                              child: ValueListenableBuilder<Matrix4>(
                                valueListenable: _transformController,
                                builder: (context, _, __) => _familyChip(constraints.biggest),
                              ),
                            ),
                          ),
                          // spec-18: which band is under the middle of the view.
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: IgnorePointer(
                              child: _WhileMoving(
                                moves: _transformController,
                                child: ValueListenableBuilder<Matrix4>(
                                  valueListenable: _transformController,
                                  builder: (context, _, __) => _bandChip(constraints.biggest),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              if (_bagOpen) LetterBagTray(theme: estateTheme),
              _RackTray(
                child: GridRackView(
                  theme: estateTheme,
                  crossAxisCount: 5,
                  childAspectRatio: 1.0,
                  bordered: false,
                  cellPadding: 3,
                  pinnedIndices: _pinnedRackIndices,
                  onTogglePin: _togglePin,
                  stripes: {for (final i in _giftRackIndices) i: WColors.sun},
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shows while the board moves and a few seconds after, then fades, so it
/// never sits on the letters under it.
class _WhileMoving extends StatefulWidget {
  const _WhileMoving({required this.moves, required this.child});
  final Listenable moves;
  final Widget child;

  @override
  State<_WhileMoving> createState() => _WhileMovingState();
}

class _WhileMovingState extends State<_WhileMoving> {
  bool _shown = true;
  Timer? _rest;

  @override
  void initState() {
    super.initState();
    widget.moves.addListener(_moved);
    _wait();
  }

  void _wait() {
    _rest?.cancel();
    _rest = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _shown = false);
    });
  }

  void _moved() {
    _wait();
    if (_shown) return;
    // The board may be moved while the page is being laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_shown) setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    widget.moves.removeListener(_moved);
    _rest?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedOpacity(opacity: _shown ? 1 : 0, duration: const Duration(milliseconds: 300), child: widget.child);
}

/// What Mr. W says in a brand-new village, and what he points at: [kFirstWord]
/// letter by letter, then a second word, then someone who is stuck nearby.
typedef FirstStep = ({String text, TileLocation? spot});

/// The next step of the first word, from what is on the board from the [star]
/// on, what is in the rack and what is [held].
FirstStep firstWordStep(GridGameState s, int star, TileLocation? held, {required bool guide}) {
  const plain = (text: 'Your first word must cover the gold star', spot: null);
  if (!guide) return plain;
  final down = [for (var i = 0; i < s.boardCells.length; i++) if (s.boardCells[i] != null) i];
  // Anything else on the board: they are on their own way, and that's fine.
  for (final i in down) {
    final at = i - star;
    if (at < 0 || at >= kFirstWord.length || s.boardCells[i] != kFirstWord[at]) return plain;
  }
  // The first letter still missing, whichever order they went in.
  final missing = [for (var i = 0; i < kFirstWord.length; i++) if (s.boardCells[star + i] == null) i];
  if (missing.isEmpty) return (text: 'You spelled $kFirstWord!', spot: null);
  final n = missing.first;
  final rest = [...s.rackCells];
  for (final letter in missing.map((i) => kFirstWord[i])) {
    final at = rest.indexOf(letter);
    if (at < 0) return plain;
    rest[at] = null;
  }
  final letter = kFirstWord[n], square = TileLocation(TileZone.board, star + n);
  if (held != null && s.letterAt(held) == letter) {
    return (text: n == 0 ? 'Now tap the gold star!' : 'Now tap the square after the ${kFirstWord[n - 1]}.', spot: square);
  }
  return (
    text: switch (missing.length) {
      3 => "Let's spell $kFirstWord! First, tap the $letter.",
      2 => 'Good! Now tap the $letter.',
      _ => 'One more: tap the $letter.',
    },
    spot: TileLocation(TileZone.rack, s.rackCells.indexOf(letter)),
  );
}

class _FirstSteps extends ConsumerStatefulWidget {
  const _FirstSteps({required this.star, required this.guide, this.after});

  /// The gold star's square while the first word is still to come.
  final int? star;

  /// Whether words read across the board from left to right here, so Mr. W can
  /// point at squares.
  final bool guide;

  /// What to say once the first word is down.
  final String? after;

  @override
  ConsumerState<_FirstSteps> createState() => _FirstStepsState();
}

class _FirstStepsState extends ConsumerState<_FirstSteps> {
  // While a word lands, its own banner is there.
  Timer? _quiet;

  void _hush() {
    _quiet?.cancel();
    _quiet = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _quiet = null);
    });
  }

  @override
  void initState() {
    super.initState();
    if (ref.read(tileLandingProvider) != null) _hush();
  }

  @override
  void dispose() {
    _quiet?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tileLandingProvider, (_, landed) {
      if (landed != null && landed.words.isNotEmpty) setState(_hush);
    });
    final star = widget.star;
    final FirstStep step = star == null
        ? (text: widget.after!, spot: null)
        : firstWordStep(ref.watch(gridGameControllerProvider), star, ref.watch(heldTileProvider), guide: widget.guide);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(guideSpotProvider.notifier).state = step.spot;
    });
    return Center(
      child: AnimatedOpacity(
        opacity: _quiet == null ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: MrWNote(text: step.text),
      ),
    );
  }
}

/// The letters, filling the whole bottom of the screen edge to edge (Ryan,
/// 2026-12-24). On a wide screen the tiles stop growing and sit in the middle.
class _RackTray extends StatelessWidget {
  const _RackTray({required this.child});

  final Widget child;

  static const _maxWidth = 520.0;

  @override
  Widget build(BuildContext context) => Container(
        key: const ValueKey('rack-tray'),
        padding: EdgeInsets.fromLTRB(6, 6, 6, 6 + MediaQuery.paddingOf(context).bottom),
        decoration: const BoxDecoration(
          color: WColors.soil,
          border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth),
            // The grid would add the bottom inset a second time.
            child: MediaQuery.removePadding(context: context, removeBottom: true, removeTop: true, child: child),
          ),
        ),
      );
}

/// Swap, in the top row: trade the letters you haven't pinned, and what it
/// costs this time.
class _SwapButton extends StatelessWidget {
  const _SwapButton({
    required this.allPinned,
    required this.freeLeft,
    required this.packs,
    required this.canAfford,
    required this.onSwap,
  });

  final bool allPinned;
  final int freeLeft;

  /// Swaps bought in the Shop.
  final int packs;
  final bool canAfford;
  final VoidCallback onSwap;

  @override
  Widget build(BuildContext context) {
    const cost = InfiniteEstateScreen.swapCost;
    final free = freeLeft > 0;
    final enabled = !allPinned && (free || packs > 0 || canAfford);
    // Short of coins it still takes the tap, to say so.
    final tappable = !allPinned;
    final String chip = allPinned
        ? 'All letters pinned'
        : (free
            ? (freeLeft > 1 ? 'Free x$freeLeft' : 'Free')
            : (packs > 0 ? 'Pack x$packs' : (canAfford ? '$cost coins' : 'Need $cost coins')));
    final chipColor = !enabled ? WColors.boardCell : ((free || packs > 0) ? WColors.leaf : WColors.sun);
    final ink = enabled ? WColors.ink : WColors.muted;
    return _TwoLineButton(
      buttonKey: const ValueKey('swap-letters'),
      semantics: 'Swap letters, $chip',
      icon: allPinned ? Icons.push_pin : Icons.swap_horiz,
      label: 'Swap',
      chip: chip,
      chipColor: chipColor,
      ink: ink,
      color: enabled ? WColors.card : WColors.boardCell,
      raised: enabled,
      onTap: tappable ? onSwap : null,
    );
  }
}

/// The letter bag, in the top row: how many letters are in it. Opens and
/// closes [LetterBagTray].
class _BagButton extends StatelessWidget {
  const _BagButton({required this.count, required this.open, required this.onTap});

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _TwoLineButton(
        buttonKey: const ValueKey('letter-bag'),
        semantics: '${open ? 'Close' : 'Open'} your letter bag, $count of $kBagSize letters',
        icon: open ? Icons.keyboard_arrow_down_rounded : Icons.shopping_bag,
        label: 'Bag',
        chip: '$count/$kBagSize',
        chipColor: count == 0 ? WColors.boardCell : WColors.sun,
        ink: WColors.ink,
        color: open ? WColors.sunTint : WColors.card,
        raised: true,
        onTap: onTap,
      );
}

/// A top-row button, with a small chip under its word when it has one. What is
/// in it shrinks to fit, so the row stays one line on every phone.
class _TwoLineButton extends StatelessWidget {
  const _TwoLineButton({
    required this.buttonKey,
    required this.semantics,
    required this.icon,
    required this.label,
    this.chip,
    this.chipColor,
    required this.ink,
    required this.color,
    required this.raised,
    required this.onTap,
  });

  final Key buttonKey;
  final String semantics, label;
  final String? chip;

  final IconData icon;
  final Color? chipColor;
  final Color ink, color;
  final bool raised;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: semantics,
      excludeSemantics: true,
      child: GestureDetector(
        key: buttonKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: WSize.tapTarget + 8,
          margin: const EdgeInsets.only(bottom: WSize.lip),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            boxShadow: raised ? wLip(WSize.lip) : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, color: ink, size: 32),
                const SizedBox(width: 4),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: WText.buttonSmall.copyWith(color: ink, height: 1.1, fontSize: 21)),
                    if (chip case final chip?) Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: chipColor,
                        border: Border.all(color: ink, width: WSize.outlineSmall),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(chip, style: WText.label.copyWith(color: ink, height: 1.1)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A villager standing on their square, a little taller than it.
// Something still to find, standing on its square in Build.
class _FindOnSquare extends CustomPainter {
  const _FindOnSquare(this.find, this.seen);
  final FindScene find;
  final bool seen;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = GlobeArt.loaded?.life;
    if (sheet == null) return;
    // A little wider than its square, and a ruin wider still.
    final px = size.width * (find.who != null ? 0.66 : (find.pic.startsWith('find_') ? 1.05 : 1.45) / find.wide);
    paintFind(canvas, sheet, find, Offset(size.width / 2, size.height * 0.8), px, 0, seen: seen ? 1 : 0.88);
  }

  @override
  bool shouldRepaint(_FindOnSquare old) => old.seen != seen || old.find.pic != find.pic;
}

class _StandingVillager extends CustomPainter {
  _StandingVillager(this.id, this.best) : look = VillagerLook.of(id).key;

  final String look;

  final String id;
  final bool best;

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = GlobeArt.loaded?.life;
    if (sheet != null) {
      final walker = TownWalker.standing(TownFolk(id: id, name: '', best: best));
      return paintTownPerson(canvas, sheet, walker, Offset(size.width / 2, size.height * 0.92), size.width * 1.15, 0);
    }
    canvas.translate(size.width / 2, size.height * 0.92);
    canvas.scale(size.width / (isKid(id) ? 56 : 40));
    paintVillagerFigure(canvas, Offset.zero, id, '', best: best);
  }

  @override
  bool shouldRepaint(_StandingVillager old) => old.id != id || old.best != best || old.look != look;
}
