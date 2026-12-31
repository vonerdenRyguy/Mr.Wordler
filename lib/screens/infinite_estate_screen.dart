import 'dart:async' show Timer, unawaited;
import 'dart:math' as math;
import 'dart:ui' as ui;

import '../game/board_letters.dart';
import 'villager_figure.dart';
import '../components/letter_generator.dart';
import '../components/valid_word_check.dart' show initSpellCheck;
import '../daily/daily_seed.dart';
import '../dictionary/word_list.dart' show loadNotForKids, loadWordList;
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
import '../play/hung_drawings.dart';
import '../play/plays.dart' show playTableProvider;
import '../players/players.dart';
import '../letterra/gold_star.dart';
import '../letterra/planet.dart';
import '../letterra/port.dart';
import '../letterra/port_view.dart';
import '../portfolio/level_info.dart';
import '../settings/settings_controller.dart' show settingsProvider;
import '../game/spell_along.dart';
import '../game/board_turn.dart';
import '../game/letter_tile.dart' show LetterTile;
import '../village/decorations.dart';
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
import 'decor_cards.dart';
import 'planet_moments.dart';
import 'planet_news_painter.dart' show NewsStayPainter;
import 'planet_news_show.dart';
import '../villagers/planet_news.dart';
import '../villagers/planet_news_phone.dart';
import '../letterra/light_words.dart';
import 'lantern_screens.dart';
import '../village/village_words.dart';
import 'family_online_screens.dart' show FamilyOnlineScreen;
import 'family_screens.dart' show FamilyScreen, VisitVillageScreen;
import 'family_word_online_screens.dart' show PlotScreen;
import 'helping_screens.dart' show showGiftsArrived;
import '../fair/fair_controller.dart' show fairWaitingProvider;
import '../fair/carnival.dart' show WaitingDot;
import '../fair/fair_screen.dart' show FairScreen;
import '../fair/turn_news.dart' show takeTurnNews;
import '../reminders/reminder_controller.dart' show reminderQuestionProvider;
import '../reminders/reminder_screens.dart' show askAboutGames;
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
import '../story/chapter_movies.dart' show kEndingChapter;
import '../story/story_progress.dart';
import '../villagers/town_story.dart';
import '../villagers/story_movies.dart';
import '../village/house_plot.dart';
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
import 'village_news.dart';
import 'villager_album.dart';
import '../villagers/catch_up.dart';
import '../villagers/villager_names.dart';
import '../villagers/wish.dart';
import '../settings/word_level.dart' show WordLevel;
import 'villagers_screens.dart';

import '../tips/first_tips.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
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

part 'village/chapters.dart';
part 'village/decorate.dart';
part 'village/family.dart';
part 'village/letters.dart';
part 'village/news.dart';
part 'village/planet_news.dart';
part 'village/people.dart';
part 'village/pieces.dart';
part 'village/planet.dart';
part 'village/rewards.dart';
part 'village/saving.dart';
part 'village/stories.dart';
part 'village/words_view.dart';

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
    this.placeDecor,
    this.helpFor,
  });

  /// Open with what this villager needs help with ("Let's go!" on their card).
  final String? helpFor;

  /// Open on the planet to find a place for this decoration (the shop).
  final String? placeDecor;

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
        placeDecor: placeDecor,
        helpFor: helpFor,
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
  const _InfiniteEstateBody({this.openVillagers = false, this.focusCell, this.startOnPlanet = false, this.planet, this.placeDecor, this.helpFor});

  final String? helpFor;

  final String? placeDecor;
  final bool startOnPlanet;
  final ValueListenable<PlanetData?>? planet;

  final int? focusCell;

  final bool openVillagers;

  @override
  ConsumerState<_InfiniteEstateBody> createState() => _InfiniteEstateBodyState();
}

class _InfiniteEstateBodyState extends ConsumerState<_InfiniteEstateBody>
    with WidgetsBindingObserver, TickerProviderStateMixin
    implements VillagerHost, VillagerHomes, VillagerNews, VillagerHelp {
  /// Who has news for you, and what (village/news.dart).
  VillagerTale? _teller;
  bool _newsPlaying = false;

  @override
  Future<void> helpVillager(String id) async {
    final ask = _openAsks().where((a) => a.who?.id == id).firstOrNull;
    if (ask == null) return;
    if (ask.word != 'GARDEN') return _openAsk(ask.word);
    // The garden is grown on the planet, where you can see it. (They have
    // asked on their card already, so no second card.)
    if (_viewMode != _ViewMode.planet) {
      await _openPlanet();
      await WidgetsBinding.instance.endOfFrame;
    }
    if (mounted) await _helpGarden();
  }

  @override
  void buildHouse() => _goBuildHouse();

  @override
  void spellFor(String id) {
    if (_viewMode == _ViewMode.planet) _openWordsAt(_book.byId(id)?.cell ?? _harborIndex);
  }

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
      _port = portFor(_slot, board.letterCells);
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

  // The bag's letters are showing above the rack.
  bool _bagOpen = false;

  // Free Swaps used and not back yet: each comes back an hour after it was
  // used (kSwapRest). Saved with the village.
  List<DateTime> _swapUses = const [];

  // Shows a Swap or the Well's letter the moment it is back.
  Timer? _refill;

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

  // What you put on the grass, and the piece you are finding a place for
  // ([moving]: its place in [_decor], when it stood somewhere already).
  List<Placed> _decor = const [];
  ({String what, int cell, int? moving})? _placing;

  // The last tap was no place for it.
  bool _placeMissed = false;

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

  bool _clouding = false;

  bool _lighting = false;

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
    _loadSavedVillage().then((_) {
      // The whole planet for the first time: the carnival is shown.
      if (widget.placeDecor case final what?) return _placeFromShop(what);
      if (widget.startOnPlanet) return _nextFirstTip();
    });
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

  AnimationController? _glide;

  // spec-15: golden special tile cells, for the XP multiplier.
  late final Set<int> _goldenCells = {
    for (final s in _islandMap.specials)
      if (s.kind == SpecialKind.goldenSquare) s.cell,
  };

  // spec-36: riddle stones solved by the last word; coins and XP are paid.
  final List<LoreTablet> _newLore = [];

  // ── Villager homes (blocks of letters) ───────────────────────────────────

  @override
  String? homeLine(String id) {
    final home = _livesIn[id];
    if (home != null) return 'Lives in ${homeName(home, _wordRuns)}';
    return _homes.isEmpty ? 'Dreams of a home: fill a 2 by 2 block' : 'Waiting for room in a home';
  }

  @override
  List<int> get homesSoFar => _homesPaid ?? const [];

  // The grandest home in [now] that wasn't there [before].
  static BlockHome? _bestNewHome(List<BlockHome> before, List<BlockHome> now) {
    final fresh = [for (final h in now) if (!before.contains(h)) h]
      ..sort((a, b) => b.kind.index.compareTo(a.kind.index));
    return fresh.firstOrNull;
  }

  // ── spec-19: roads ──────────────────────────────────────────────────────

  bool _claiming = false;

  // VillagerHost: what the card and the Your villagers page ask of the screen.
  @override
  ValueListenable<VillagerBook> get villagerBook => _bookNotifier;

  @override
  WordLevel get wordLevel => ref.read(settingsProvider).wordLevel;

  @override
  IslandMap get islandMap => _islandMap;

  @override
  void renameVillager(String id, String name, {bool? girl}) {
    final book = _book.rename(id, name);
    _setBook(girl == null ? book : book.turn(id, girl: girl));
  }

  @override
  void dressVillager(String id, String look) => _setBook(_book.dress(id, look));

  @override
  void openVillagerCard(String id) => showVillagerCard(context, this, id);

  @override
  void findVillager(String id) {
    final v = _book.byId(id);
    if (v == null) return;
    if (_viewMode == _ViewMode.words) return _centerOn(v.cell);
    _globe.currentState?.goToVillager(id);
  }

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

  // Centers whichever view is showing on board cell [index].
  void _centerOn(int index) {
    if (_viewMode == _ViewMode.words) {
      _centerWordsOn(index, transformScale(_transformController.value));
      return;
    }
    _globe.currentState?.walkTo(index, math.max(kStreetZoom, _globe.currentState!.zoom));
  }

  // Letters of yours that stand on someone else's land (built there before
  // the own-land rule) go back into your bag, with a note. Their land is
  // theirs: your letters there would only sit in the middle of their village.
  bool _bringingHome = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Going to the background may be for good: keep the tidied village on disk
    // (the screen itself keeps its letters if the player comes straight back).
    if (state == AppLifecycleState.paused) _saveTidiedForLeaving();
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
          for (final i in cellsNow.letterCells)
            if (cellsNow[i] != scanned[i]) i,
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
        for (final i in cellsNow.letterCells)
          if (!loose.contains(i)) i,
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
      _houseReady();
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
    if (_farOut && want(FirstTip.carnival)) return FirstTip.carnival;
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
      if (!_farOut && want(FirstTip.planet)) return FirstTip.planet;
      if (_openAsks().isNotEmpty && want(FirstTip.villagerAsk)) return FirstTip.villagerAsk;
      if (!_book.isEmpty && want(FirstTip.townLife)) return FirstTip.townLife;
    } else if (ref.read(gridGameControllerProvider).bag.isNotEmpty && want(FirstTip.letterBag)) {
      return FirstTip.letterBag;
    } else if (_myRuns.length >= 3 && want(FirstTip.swap)) {
      return FirstTip.swap;
    }
    return null;
  }

  /// The whole planet is in view.
  bool get _farOut => _viewMode == _ViewMode.planet && (_globe.currentState?.zoom ?? _planetZoom) < kBuildZoom;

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
        // "Let me show you": down to the South Pole by itself.
        if (tip == FirstTip.carnival && mounted && _farOut) _toCarnival();
      });
    } finally {
      _tipQueued = false;
    }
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

  // Set while the Shrine of Songs' music plays here.
  SoundController? _songs;

  static const _bagFullNote = 'Your bag is full ($kBagSize letters). Use a few, then come back.';

  // The square of the letter you last put down: the village opens there.
  int? _lastBuilt;

  final _lastBuiltKey = PlayerKeys.of('lastBuilt');

  // ── The Garden's word job (spec-42) ──────────────────────────────────────

  // The villager on the planet who is being helped just now.
  TownHelper? _helper;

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
          if (_placing != null) {
            _stopPlacing();
          } else if (_bagOpen && _viewMode == _ViewMode.words) {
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
    // Votes for how Planet News ends (spec-46).
    ref.listen(familyOnlineProvider.select((s) => s.news), (_, __) => _countNewsVotes());
    ref.listen(phoneNewsProvider, (_, __) => _countNewsVotes());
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
                              canDropAt: _mayBuildOn,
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
                          if (_teller != null && !_starActive && _nextStep == null)
                            Positioned(top: 8, left: 12, right: 12, child: _newsPill()),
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

  /// setState for the parts of this screen in village/.
  void _update(VoidCallback change) => setState(change);
}
