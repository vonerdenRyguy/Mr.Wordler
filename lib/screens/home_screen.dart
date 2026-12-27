import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/word_runs.dart' show WordRun;
import '../ui/loading_screen.dart';
import '../daily/daily_challenge_controller.dart';
import '../daily/daily_seed.dart' show dailyDateKey, isConsecutiveDay;
import '../daily/today_list.dart';
import '../daily/word_of_the_day.dart';
import '../daily/word_of_the_day_controller.dart';
import '../game/word_landing.dart' show wordCheckProvider;
import '../people/person_look.dart';
import 'person_maker.dart';
import '../online/family_online_controller.dart';
import '../online/family_planet.dart';
import '../online/family_villages.dart';
import '../village/village_words.dart';
import '../online/family_online_models.dart';
import '../online/helping.dart' show HelpItem;
import '../portfolio/level_info.dart';
import '../players/family_widgets.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/coin_pill.dart';
import '../ui/home_nav.dart';
import '../ui/tokens.dart';
import '../ui/wallpaper.dart';
import '../ui/wordler_dialog.dart';
import '../explore/fog.dart';
import '../explore/shrine_powers.dart';
import '../explore/island_map.dart';
import '../village/block_homes.dart' show houseCellsOnBoard;
import '../village/structures.dart';
import '../village/village_cards.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../letterra/globe_painter.dart';
import '../letterra/globe_view.dart';
import '../letterra/planet.dart' show Band, harborCell, harborTurn, kLanternCell;
import '../letterra/planet_data.dart';
import '../letterra/something_to_find.dart';
import 'daily_challenge_screen.dart';
import 'family_online_screens.dart';
import 'family_page.dart';
import '../fair/fair_controller.dart';
import '../fair/fair_homes.dart';
import '../fair/fair_screen.dart';
import '../fair/turn_news.dart';
import 'family_screens.dart';
import 'helping_screens.dart';
import 'lantern_screens.dart';
import 'home_tips.dart';
import 'infinite_estate_screen.dart';
import 'planet_moments.dart';
import 'settings_screen.dart';
import 'turn_scene.dart';
import 'shop_screen.dart';
import 'today_view.dart';
import '../shop/shop_controller.dart';
import 'word_level_screen.dart';
import '../ui/reward_moment.dart';
import 'me_climb.dart';
import '../reminders/reminder_controller.dart';
import '../reminders/game_notes_watch.dart' show FairOpen;
import '../reminders/reminder_screens.dart' show askAboutGames, askAboutReminders;
import '../reminders/reminders.dart';
import '../villagers/word_asks.dart';
import '../villagers/families.dart';
import '../villagers/village_book.dart' show Villager;
import '../villagers/presents.dart' show kPresentAsset;
import 'saved_villagers_host.dart';
import 'villager_album.dart';
import '../ui/xp_pop.dart';

import '../shop/shop_items.dart' show kClassicTile;
import '../story/opening_story.dart';

import '../villagers/villager_look.dart' show ownVillagerHarbor, setVillagerLooks;
import '../tips/first_tips.dart';
import '../daily/new_day.dart';

typedef _Village = ({
  bool hasSave,
  int journal,
  int buildings,
  List<String?> rack,
  Set<String> discovered,
  // spec-16: the same fog and outlines as inside the village.
  FogMap? fog,
  // spec-18: where your harbor is on Letterra, your building words (for the
  // little houses on the globe) and how far up you have climbed.
  int slot,
  List<String> words,
  int reach,
  // spec-18: the letters and building runs, for the tiles on the zoomed globe.
  Map<int, String> letters,
  List<({String word, List<int> cells})> runs,
  // spec-22 E: regions whose every building has been built.
  Set<int> regionsDone,
  // spec-19: the clouds have opened for you.
  bool wallSeen,
  // spec-19: the Great Lantern has shone for you.
  bool lanternSeen,
});

// The app's one entry screen (spec-11): three pages you swipe between,
// Me | Play | Family, opening on Play. A slim tab bar and page dots show
// where you are; Mr. W sometimes leaves a tip. Each page fills one screen
// at normal text size and only scrolls when the text is very large.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with SingleTickerProviderStateMixin {
  _Village? _village;

  /// The slow loop behind Me and Family (clouds, drifting pattern). It only
  /// runs while one of those pages is showing and Reduce motion is off.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 90));

  /// A heart floats up from the Family tab once for each gift or cheer that
  /// is new: not yet seen in From your family (the saved `seenNotes`) and not
  /// already greeted by a heart since the app started. Counting the list
  /// instead made old gifts pop a heart on every start, as the family's notes
  /// load a moment after Home (Ryan, 2026-12-10).
  final _hearted = <String>{};
  int _heartTick = 0;

  // Yours first, then the other players on this phone; theirs can't change
  // while you hold it, so they are read once.
  final _planet = ValueNotifier<PlanetData?>(null);
  PlanetVillage? _mine;
  List<PlanetVillage> _others = const [];
  bool _othersRead = false;
  int _loadGeneration = 0;

  final _pages = PageController(initialPage: HomePage.play.index);
  int _page = HomePage.play.index;

  /// Gifts and cheers looked at on the Family page since the app started; with
  /// the saved `seenNotes` they stop counting in the tab's red number.
  final _tabSeen = <String>{};

  /// How many open letter requests were on screen when the Family page was
  /// last open; the tab's red number counts the ones since.
  int _requestsSeen = 0;

  bool _waited = false;

  @override
  void initState() {
    super.initState();
    // The loading screen gives way to Home once the planet's data is there.
    void firstPlanet() {
      if (_planet.value == null) return;
      _planet.removeListener(firstPlanet);
      if (mounted) setState(() {});
    }

    _planet.addListener(firstPlanet);
    // Never hold Home back for long if something is slow.
    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Future.delayed(const Duration(seconds: 8), () {
        if (mounted) setState(() => _waited = true);
      });
    }
    // After the first frame, so Home draws straight away with the static
    // picture.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _loadVillage();
      // Family-word coins won while someone else held the phone.
      await claimFamilyCoins(ref, context);
      await _tellToday();
    });
  }

  bool get _onTop => ModalRoute.of(context)?.isCurrent ?? true;

  // spec-19: the village slides to its family harbor if it isn't there, and a
  // card says "Neighbours now!" once.
  Future<void> _joinFamilyPlanet() async {
    final moved = await ref.read(familyPlanetProvider).moveIn();
    if (!mounted) return;
    if (moved) {
      await _loadVillage();
      if (!mounted) return;
    }
    if (_telling) {
      _tellAgain = true;
      return;
    }
    _telling = true;
    try {
      do {
        _tellAgain = false;
        await _tellNeighbours();
        await _tellRoads();
        await _tellClouds();
        await _tellLantern();
        await _tellGoal();
        // A Town Square building finished (spec-13): We built it! and coins.
        if (mounted && _onTop) await celebrateSquare(ref, context);
      } while (_tellAgain && mounted && _onTop);
    } finally {
      _telling = false;
    }
    await _playTug();
  }

  // Someone took their turn in a game with you: it plays on the planet, once,
  // and you pull now or later (tug_scene.dart). Never over anything else, and
  // only on Play; until then it waits.
  ({TurnNews news, PlanetData data, int theirs, double sky})? _tug;
  bool _tugLooking = false, _barsAway = false, _covered = false;
  int _badgePop = 0;
  final _skyKey = GlobalKey(), _badgeKey = GlobalKey();

  bool get _calm {
    if (!mounted || !_onTop || _telling || _tug != null || _page != HomePage.play.index) return false;
    final s = ref.read(settingsProvider);
    return _village != null &&
        _planet.value != null &&
        s.loaded &&
        s.homeIntroSeen &&
        (s.storySeen || !ref.read(openingStoryOnProvider));
  }

  Future<void> _playTug() async {
    if (_tugLooking || !_calm) return;
    _tugLooking = true;
    try {
      await ref.read(fairPhoneTugProvider.notifier).ready;
      if (!mounted) return;
      await ref.read(fairProvider.notifier).ready;
      if (!_calm || turnNews(ref).isEmpty) return;
      final sky = (_skyKey.currentContext?.findRenderObject() as RenderBox?)?.size.height;
      if (sky == null) return;
      final news = await takeTurnNews(ref);
      if (news == null || !_calm) return;
      final data = _planet.value!;
      setState(() {
        _tug = (
          news: news,
          data: data,
          theirs: turnHarbor(data, news.partner, ref.read(familyOnlineProvider).slots),
          sky: sky,
        );
        _barsAway = true;
      });
    } finally {
      _tugLooking = false;
    }
  }

  void _endTug({bool pop = false}) {
    if (!mounted) return;
    setState(() {
      _tug = null;
      _barsAway = _covered = false;
      if (pop) _badgePop++;
    });
  }

  Future<void> _pullNow(TurnNews news) async {
    final route = MaterialPageRoute<void>(builder: (_) => FairOpen(child: news.screen()));
    final done = Navigator.of(context).push(route);
    // Home is as it was again once the round covers it.
    route.animation?.addStatusListener((s) {
      if (s == AnimationStatus.completed && _tug != null) _endTug();
    });
    await done;
    if (!mounted) return;
    if (_tug != null) _endTug();
    _loadVillage();
    await claimFamilyCoins(ref, context);
  }

  // The family's cards play one at a time; news that arrives meanwhile is told
  // after.
  bool _telling = false;
  bool _tellAgain = false;

  // spec-19: roads made since you last played: paid, then the moment.
  Future<void> _tellRoads() async {
    if (!mounted || !_onTop) return;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    if (!mounted || !_onTop) return;
    final roads = await ref.read(familyPlanetProvider).claimRoads();
    if (roads.isEmpty) return;
    portfolio.addCurrency(kRoadCoins * roads.length);
    var see = false;
    for (final road in roads) {
      if (!mounted) return;
      await showRoadMoment(context, ref.read(familyOnlineProvider), road, onSee: () => see = true);
    }
    if (see && mounted) await _openPlanet();
  }

  // This week's goal (or last week's) was done.
  Future<void> _tellGoal() async {
    if (!mounted || !_onTop) return;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    if (!mounted || !_onTop) return;
    final coins = await ref.read(familyOnlineProvider.notifier).claimGoalCoins();
    if (coins == 0) return;
    portfolio.addCurrency(coins);
    if (mounted) await showGoalMoment(context, coins);
  }

  // The Lantern started to shine while you were away.
  Future<void> _tellLantern() async {
    if (!mounted || !_onTop) return;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    if (!mounted || !_onTop || !await ref.read(familyPlanetProvider).claimLantern()) return;
    portfolio.addCurrency(kLanternCoins);
    // The badge on Me shows from now.
    await _loadVillage();
    if (mounted) await showLanternMoment(context);
  }

  // The clouds opened while you were away.
  Future<void> _tellClouds() async {
    if (!mounted || !_onTop) return;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    if (!mounted || !_onTop || !await ref.read(familyPlanetProvider).claimClouds()) return;
    portfolio.addCurrency(kCloudCoins);
    if (!mounted) return;
    var climb = false;
    await showCloudsMoment(context, ref.read(familyOnlineProvider), onClimb: () => climb = true);
    if (climb && mounted) await _open(InfiniteEstateScreen(startOnPlanet: true, focusCell: kLanternCell, planet: _planet));
  }

  Future<void> _tellNeighbours() async {
    if (!mounted || !_onTop) return;
    // Not before your village has made the move (offline, it can wait).
    final village = _village;
    final slot = ref.read(familyOnlineProvider).mySlot;
    if (village == null || (village.hasSave && village.slot != slot)) return;
    final news = await ref.read(familyOnlineProvider.notifier).takeNeighbours();
    if (news == null || !mounted) return;
    final next = news.neighbour;
    final where = next == null ? 'in your family' : 'next to $next';
    var build = false;
    await showWordlerDialog<void>(
      context,
      title: 'Neighbours now!',
      bodyText: [
        news.moved
            ? 'Your family shares one planet. Your village sailed to the harbor $where. '
                'Every letter, building and villager came with it.'
            : 'Your family shares one planet. Your village is on the harbor $where.',
        'Fog anyone clears is cleared for everyone.',
      ].join('\n\n'),
      actions: [
        WordlerDialogAction('Later', () {}, kind: ChunkyKind.secondary),
        WordlerDialogAction("Let's build", () => build = true),
      ],
    );
    if (build && mounted) await _open(InfiniteEstateScreen(planet: _planet));
  }

  // The family sees your village as it is on your harbor now (spec-19).
  void _shareLand(VillageSaveData saved, List<WordRun> runs, List<BoardStructure> structures) {
    final slot = saved.planetSlot;
    if (slot == null) return;
    ref.read(familyOnlineProvider.notifier).shareLand((uid) => FamilyLand(
          uid: uid,
          slot: slot,
          letters: {
            for (final run in runs)
              for (var i = 0; i < run.positions.length; i++)
                if (saved.boardCells[run.positions[i]] case final letter?) run.positions[i]: letter,
          },
          fog: saved.cleared,
          buildings: [for (final s in structures) (word: s.def.word, cells: s.ordered)],
          // Your villagers, so the family sees them walking in your village
          // (only ever there: each group walks its owner's letters).
          villagers: [for (final v in saved.villagers.villagers) (id: v.id, name: v.name)],
          looks: saved.villagers.looks,
          farm: structures.any((s) => s.def.word == 'FARM'),
          well: structures.any((s) => s.def.word == 'WELL'),
          tile: switch (ref.read(shopProvider).tile) { kClassicTile => null, final id => id },
        ));
  }

  @override
  void dispose() {
    _clock.dispose();
    _pages.dispose();
    _planet.dispose();
    _familyScrolled.dispose();
    super.dispose();
  }

  /// The village as it was last read, for Me's climb.
  VillageSaveData? _saved;

  Future<void> _loadVillage() async {
    final generation = ++_loadGeneration;
    final raw = await VillageSaveController().load();
    if (!mounted || generation != _loadGeneration) return;
    // Shown as it will be once the village opens on Letterra (spec-18); the
    // stored save is only rewritten by the village screen.
    final saved = raw == null
        ? null
        : migrateVillageSave(raw, rackSize: InfiniteEstateScreen.rackSize, planetSlot: raw.planetSlot ?? 0);
    ownVillagerHarbor = saved?.planetSlot ?? 0;
    setVillagerLooks(saved?.villagers.looks ?? const {});
    // Who may write a reminder, and the week's notes with today's news.
    ref.read(newsFromProvider.notifier).state = [
      for (final v in saved?.villagers.grownUps ?? const <Villager>[]) (name: v.name, wish: v.wish?.describe()),
    ];
    unawaited(ref.read(reminderProvider.notifier).plan());
    unawaited(_openTappedNote());
    _find = _findIn(saved);
    _saved = saved;
    if (saved == null || saved.boardCells.every((c) => c == null)) {
      setState(() => _village = (
            hasSave: saved != null,
            journal: saved?.builtNow.length ?? 0,
            buildings: 0,
            rack: saved?.rackCells ?? const [],
            discovered: saved?.builtNow ?? const {},
            fog: null,
            slot: saved?.planetSlot ?? 0,
            words: const [],
            reach: 0,
            letters: const {},
            runs: const [],
            regionsDone: saved?.regionsDone ?? const {},
            wallSeen: saved?.wallSeen ?? false,
            lanternSeen: saved?.lanternSeen ?? false,
          ));
      _showPlanet();
      if (saved != null) _shareLand(saved, const [], const []);
      unawaited(_joinFamilyPlanet());
      return;
    }
    // The planet straight away; its buildings follow once the words are checked.
    final letters = {
      for (var i = 0; i < saved.boardCells.length; i++)
        if (saved.boardCells[i] != null) i: saved.boardCells[i]!,
    };
    if (_mine == null) {
      _planet.value = PlanetData.of(PlanetVillage(
        player: myPlanetPlayer(ref.read(playersProvider).current, ref.read(familyOnlineProvider)),
        slot: saved.planetSlot ?? 0,
        letters: letters,
        fog: saved.cleared == null ? null : FogMap.fromBase64(saved.cleared!),
        footbridges: ref.read(fairProvider).bridgesBuilt,
      ), const [], _find);
    }
    const size = InfiniteEstateScreen.boardSize;
    // Nothing counts until the first word covers the gold star. Family letters
    // count as they would in the village (spec-19); nothing new is claimed here.
    final online = ref.read(familyOnlineProvider);
    final read = saved.starActive
        ? null
        : await readVillageWords(saved.boardCells, size, size, ref.read(wordCheckProvider),
            kept: saved.keptRuns,
            // Only once this village stands on its own harbor (see the village).
            family: online.mySlot == saved.planetSlot
                ? {for (final e in familyLettersOf(online).entries) e.key: e.value.letter}
                : const {},
            held: saved.held,
            inFamily: online.stage == OnlineStage.member,
            joinExempt: saved.keptBuildings,
            home: harborCell(saved.planetSlot ?? 0),
            turn: harborTurn(saved.planetSlot ?? 0));
    if (!mounted || generation != _loadGeneration) return;
    final runs = read?.board.settledRuns ?? const <WordRun>[];
    final structures = computeStructures(read?.mine ?? const [],
        kept: saved.keptBuildings, houseCells: houseCellsOnBoard(saved.boardCells, read?.board.looseCells));
    // An online family sees which buildings you have (spec-09).
    final counts = <String, int>{};
    for (final s in structures) {
      counts[s.def.word] = (counts[s.def.word] ?? 0) + 1;
    }
    ref.read(familyOnlineProvider.notifier).syncBuildings(counts);
    unawaited(ref.read(familyOnlineProvider.notifier).syncLook(ref.read(playersProvider).current.person.code));
    // The same fog and outlines as the village (spec-16): an old save gets its
    // fog worked out the way the village does when it opens.
    final migrated = saved;
    var fog = migrated.cleared == null ? null : FogMap.fromBase64(migrated.cleared!);
    if (migrated.familyCleared case final theirs?) {
      fog = fog?.union(FogMap.fromBase64(theirs)) ?? FogMap.fromBase64(theirs);
    }
    setState(() => _village = (
          hasSave: true,
          journal: {for (final s in structures) s.def.word}.length,
          buildings: structures.length,
          rack: saved.rackCells,
          discovered: {for (final s in structures) s.def.word},
          fog: fog,
          slot: migrated.planetSlot ?? 0,
          words: [for (final s in structures) s.def.word],
          reach: fog == null ? 1 : reachFromFog(fog, migrated.planetSlot ?? 0),
          letters: letters,
          runs: [for (final st in structures) (word: st.def.word, cells: st.ordered)],
          regionsDone: saved.regionsDone,
          wallSeen: saved.wallSeen,
          lanternSeen: saved.lanternSeen,
        ));
    _showPlanet();
    if (structures.isNotEmpty) {
      unawaited(ref.read(wordAsksProvider.notifier).handOutToday(
          [for (final v in saved.villagers.grownUps) v.id], [for (final st in structures) st.def.word], DateTime.now()));
    }
    _shareLand(saved, runs, structures);
    unawaited(_joinFamilyPlanet());
  }

  // What glows in planet mode: the nearest special not found yet (three with
  // the Shrine of Sight).
  List<SomethingToFind> _find = const [];

  List<SomethingToFind> _findIn(VillageSaveData? saved) {
    final map = IslandMap.letterra(
        seed: saved?.mapSeed ?? VillageSaveData.kDefaultMapSeed, slot: saved?.planetSlot ?? 0);
    return thingsToFind(
      map: map,
      count: (saved?.shrines.contains(ShrineKind.sight) ?? false) ? 3 : 1,
      unfound: [
        for (final sp in map.specials)
          if (saved == null ||
              (sp.kind == SpecialKind.villager
                  ? !saved.villagers.isMet(sp.id)
                  : !saved.foundSpecials.contains(sp.id)))
            sp.cell,
      ],
      letters: [
        if (saved != null)
          for (var i = 0; i < saved.boardCells.length; i++)
            if (saved.boardCells[i] != null) i,
      ],
      level: ref.read(settingsProvider).wordLevel,
    );
  }

  void _showPlanet() {
    final v = _village!;
    _mine = PlanetVillage(
      player: myPlanetPlayer(ref.read(playersProvider).current, ref.read(familyOnlineProvider)),
      slot: v.slot,
      letters: v.letters,
      runs: v.runs,
      fog: v.fog,
      footbridges: ref.read(fairProvider).bridgesBuilt,
      shrines: _saved == null ? const [] : shrineSpots(IslandMap.letterra(seed: _saved!.mapSeed, slot: v.slot), _saved!.shrines),
    );
    _planet.value = PlanetData.of(_mine!, _shownOthers(), _find, _roadSlots());
    if (!_othersRead) {
      _othersRead = true;
      _readOthers();
    }
  }

  List<(int, int)> _roadSlots() => roadSlotsOf(ref.read(familyOnlineProvider));

  // In an online family the planet shows the family; else the players on this
  // phone.
  List<PlanetVillage> _shownOthers() {
    final online = ref.read(familyOnlineProvider);
    return online.stage == OnlineStage.member ? familyVillagesOf(online) : _others;
  }

  Future<void> _readOthers() async {
    final players = ref.read(playersProvider);
    if (!players.isFamily) return;
    final found = <PlanetVillage>[];
    for (final p in players.players) {
      if (p.id == players.currentId) continue;
      final raw = await VillageSaveController(prefix: p.prefix).load();
      if (!mounted) return;
      if (raw == null) continue;
      final saved =
          migrateVillageSave(raw, rackSize: InfiniteEstateScreen.rackSize, planetSlot: raw.planetSlot ?? 0);
      final letters = {
        for (var i = 0; i < saved.boardCells.length; i++)
          if (saved.boardCells[i] != null) i: saved.boardCells[i]!,
      };
      if (letters.isEmpty) continue;
      found.add(PlanetVillage(
        player: phonePlanetPlayer(p),
        slot: saved.planetSlot ?? 0,
        letters: letters,
        runs: magicRunsOn(letters, kept: saved.keptBuildings, turn: harborTurn(saved.planetSlot ?? 0)),
        fog: saved.cleared == null ? null : FogMap.fromBase64(saved.cleared!),
        footbridges: await footbridgesOf(p),
        shrines: shrineSpots(IslandMap.letterra(seed: saved.mapSeed, slot: saved.planetSlot ?? 0), saved.shrines),
        tile: await tileOf(p),
      ));
    }
    if (found.isEmpty) return;
    _others = found;
    _planet.value = PlanetData.of(_mine!, _shownOthers(), _find, _roadSlots());
  }

  Future<void> _openPlanet() =>
      _open(InfiniteEstateScreen(startOnPlanet: true, planet: _planet));

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    // Turns seen in the Fair need no scene.
    if (screen is FairScreen) {
      await takeTurnNews(ref);
      if (mounted && _onTop && ref.read(reminderQuestionProvider)) await askAboutGames(context, ref);
    }
    if (!mounted) return;
    // The village (buildings, Journal) may have changed.
    _loadVillage();
    await claimFamilyCoins(ref, context);
    await _tellToday();
  }

  // Today's list (2026-12-24): the present once both things are done, and the
  // extra game's coins. Paid before the moment opens. Off screen it waits: the
  // bar says so.
  Future<void> _tellToday() async {
    if (!mounted) return;
    final list = ref.read(todayListProvider.notifier);
    await list.settle(ref.read(dailyChallengeProvider).lastPlayedDateKey);
    if (!mounted || !_onTop) return;
    final settings = ref.read(settingsProvider);
    if (!settings.loaded || !settings.homeIntroSeen) return;
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    if (!mounted || !_onTop) return;
    if (ref.read(todayListProvider).waiting && await list.openPresent()) {
      portfolio.addCurrency(kTodayCoins);
      if (!mounted) return;
      await showRewardMoment(context,
          title: 'Today is done!',
          message: 'A present for you: $kTodayCoins coins.',
          picture: Image.asset(kPresentAsset, width: 130, height: 130),
          coins: kTodayCoins,
          buttonLabel: 'Open it');
    }
    final now = DateTime.now();
    // Any fair game played today wins it.
    final today = dailyDateKey(now);
    final played = (await loadFairHomes()).played;
    final game = FairGame.values.where((g) => played[g.name] == today).firstOrNull;
    if (game == null) return;
    if (!mounted || !_onTop || !await list.claimExtra(now)) return;
    portfolio.addCurrency(kTodayExtraCoins);
    if (!mounted) return;
    await showRewardMoment(context,
        title: 'Extra prize!', message: 'You played ${game.title} today.', coins: kTodayExtraCoins);
  }

  Future<void> _openToday(TodayFacts facts, WordOfDay? word) async {
    if (facts.present) return _tellToday();
    final choice = await showVillageSheet<TodayChoice>(context, TodaySheet(facts: facts));
    if (choice == null || !mounted) return;
    switch (choice) {
      case TodayChoice.daily:
        await _openDaily(facts.dailyDone);
      case TodayChoice.village:
        await _open(InfiniteEstateScreen(planet: _planet));
      case TodayChoice.bonus:
        if (word != null) _openWordOfDay(word, facts.bonusDone);
      case TodayChoice.extra:
        await _open(FairScreen(open: facts.game));
    }
  }

  // The opening story is over: the word level comes next, then the welcome
  // (how to play), which is already waiting underneath.
  Future<void> _storyDone() async {
    await ref.read(settingsProvider.notifier).markStorySeen();
    await _pickFirstLevel();
  }

  Future<void> _introDone() async {
    await ref.read(settingsProvider.notifier).markHomeIntroSeen();
    await _pickFirstLevel();
    await _playTug();
  }

  // A player who has never picked a word level picks one now (they can keep
  // Wordsmith by going back). Asked once, not after both story and welcome.
  bool _levelAsked = false;

  Future<void> _pickFirstLevel() async {
    if (!mounted || _levelAsked || ref.read(settingsProvider).chosenWordLevel != null) return;
    _levelAsked = true;
    await Navigator.of(context)
        .push(MaterialPageRoute<bool>(builder: (_) => const WordLevelScreen(firstTime: true)));
  }

  // A brand-new player picks a word level before their first Daily.
  // Anyone who has played before stays on Wordsmith (the puzzle as it
  // was) until they change it in Settings.
  Future<void> _openDaily(bool playedToday) async {
    final isNewPlayer = ref.read(settingsProvider).chosenWordLevel == null &&
        ref.read(dailyChallengeProvider).lastPlayedDateKey == null &&
        ref.read(portfolioProvider).totalXp == 0;
    if (isNewPlayer && !playedToday) {
      final picked = await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => const WordLevelScreen()));
      if (picked != true || !mounted) return;
    }
    // A first-time card here, not over the Daily: its clock may be running.
    if (!playedToday) {
      await showFirstTip(context, ref, FirstTip.daily, text: dailyTipFor(ref.read(settingsProvider).wordLevel));
    }
    if (!mounted) return;
    await _open(const DailyChallengeScreen());
    if (!mounted || !_onTop || !ref.read(reminderQuestionProvider)) return;
    if (!ref.read(dailyChallengeProvider.notifier).hasPlayedToday(DateTime.now())) return;
    await askAboutReminders(context, ref);
  }

  // A tapped reminder opens what it is about, from Home. Anywhere else the
  // player is already busy, so it only brings the app back.
  bool _openingNote = false;

  Future<void> _openTappedNote() async {
    final kind = ref.read(tappedReminderProvider);
    if (kind == null || _openingNote || !mounted) return;
    final settings = ref.read(settingsProvider);
    if (!_onTop || !settings.loaded || !settings.storySeen || !settings.homeIntroSeen) return;
    _openingNote = true;
    ref.read(tappedReminderProvider.notifier).state = null;
    switch (kind) {
      case ReminderKind.daily || ReminderKind.streak:
        await _openDaily(ref.read(dailyChallengeProvider.notifier).hasPlayedToday(DateTime.now()));
      case ReminderKind.word:
        await _open(InfiniteEstateScreen(planet: _planet));
      case ReminderKind.friends:
        await _openVillagers();
    }
    _openingNote = false;
  }

  // The measured heights of the floating top bar and bottom bars.
  double? _chromeTop;
  double? _chromeBottom;

  void _setChrome({double? top, double? bottom}) {
    if (!mounted) return;
    final t = top ?? _chromeTop, b = bottom ?? _chromeBottom;
    if (t == _chromeTop && b == _chromeBottom) return;
    setState(() {
      _chromeTop = t;
      _chromeBottom = b;
    });
  }

  final _familyScrolled = ValueNotifier<double>(0);

  bool _noteScroll(Notification n) {
    final at = switch (n) {
      ScrollUpdateNotification(:final metrics) => metrics,
      ScrollMetricsNotification(:final metrics) => metrics,
      _ => null,
    };
    if (at != null && at.axis == Axis.vertical && _page == HomePage.family.index) _familyScrolled.value = at.pixels;
    return false;
  }

  void _goTo(int page) {
    final reduceMotion = ref.read(settingsProvider).reduceMotion;
    if (reduceMotion) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
    }
  }

  // The Villager Album, straight from the saved village (no village first).
  Future<void> _openVillagers() async {
    final raw = await VillageSaveController().load();
    if (!mounted) return;
    if (raw == null) {
      await _open(InfiniteEstateScreen(openVillagers: true, planet: _planet));
      return;
    }
    final host = SavedVillagersHost(
      save: raw,
      level: ref.read(settingsProvider).wordLevel,
      context: context,
      onFind: (cell) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        _open(InfiniteEstateScreen(focusCell: cell, planet: _planet));
      },
    );
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => VillagerAlbumPage(host: host)));
  }

  // Your name, shown to the family too: a short name, then the family's copy
  // is brought up to date.
  // Tap yourself on Me: the character maker, which can change your name too.
  Future<void> _dressMe() async {
    final me = ref.read(playersProvider).current;
    final look = await Navigator.of(context).push(
      MaterialPageRoute<PersonLook>(builder: (_) => PersonMaker(player: me, onRename: _renameMe)),
    );
    if (look == null || look.code == me.person.code || !mounted) return;
    await ref.read(playersProvider.notifier).update(me.id, look: look.code);
    if (mounted) unawaited(ref.read(familyOnlineProvider.notifier).syncLook(look.code));
  }

  Future<String?> _renameMe() async {
    final players = ref.read(playersProvider.notifier);
    final me = ref.read(playersProvider).current;
    final controller = TextEditingController(text: me.name == 'Me' ? '' : me.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          key: const ValueKey('me-name-field'),
          controller: controller,
          autofocus: true,
          maxLength: 12,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'First name'),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(
            key: const ValueKey('me-name-save'),
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final clean = name?.trim() ?? '';
    if (clean.isEmpty || clean == me.name || !mounted) return null;
    await players.update(me.id, name: clean);
    if (!mounted) return clean;
    if (ref.read(familyOnlineProvider).family != null) {
      await ref.read(familyOnlineProvider.notifier).syncMe(currentMemberInfo(ref));
    }
    return clean;
  }

  // From an island's list: the village, at your letters in that region (or
  // where it always opens, when there are none).
  void _buildIn(Band band) {
    final saved = _saved;
    int? cell;
    if (saved != null) {
      final map = IslandMap.letterra(seed: saved.mapSeed, slot: saved.planetSlot ?? 0);
      final mine = [
        for (var i = 0; i < saved.boardCells.length; i++)
          if (saved.boardCells[i] != null && map.bandAtIndex(i) == band) i,
      ];
      if (mine.isNotEmpty) cell = mine[mine.length ~/ 2];
    }
    _open(InfiniteEstateScreen(focusCell: cell, planet: _planet));
  }

  void _openWordOfDay(WordOfDay word, bool claimed) {
    showVillageSheet<void>(
      context,
      Builder(
        builder: (sheetContext) => WordOfDayCard(
          word: word.word,
          meaning: word.meaning,
          claimed: claimed,
          coins: kWordOfDayCoins,
          onVisit: () {
            Navigator.of(sheetContext).pop();
            _open(InfiniteEstateScreen(planet: _planet));
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Loads the shop's tile colour for whoever is playing.
    ref.watch(shopProvider);
    // Someone pulled while you look at Home.
    ref.listen(fairPhoneTugProvider, (_, __) => _playTug());
    ref.listen(familyOnlineProvider.select((s) => (s.tugs, s.bridges, s.posts)), (_, __) => _playTug());
    ref.listen(fairPhoneProvider, (_, __) => _playTug());
    ref.listen(fairPhonePostProvider, (_, __) => _playTug());
    // A new day: the Daily, today's list and the word of the day start again.
    ref.watch(todayKeyProvider);
    ref.listen(todayKeyProvider, (_, __) => _loadVillage());
    // The family's villages changing (spec-19).
    ref.listen(familyOnlineProvider.select((s) => s.lands), (_, __) => _loadVillage());
    ref.listen(familyOnlineProvider.select((s) => s.roads), (_, __) {
      if (_village != null) _showPlanet();
      _joinFamilyPlanet();
    });
    ref.listen(familyOnlineProvider.select((s) => (s.planet?.wallOpen, s.lanternShinesForMe)),
        (_, __) => _joinFamilyPlanet());
    // The family loading, or someone new on the planet (spec-19).
    ref.listen(
        familyOnlineProvider.select((s) => '${s.stage.name} ${s.family?.members.length} ${s.slots?.length}'),
        (_, __) => _loadVillage());
    // A new footbridge (or the fair's save loading late) redraws the planet.
    ref.listen(fairProvider.select((f) => f.bridgesBuilt), (_, __) {
      if (_village != null) _showPlanet();
    });
    final portfolio = ref.watch(portfolioProvider);
    final settings = ref.watch(settingsProvider);
    final level = levelInfoForXp(portfolio.totalXp);
    final daily = ref.watch(dailyChallengeProvider);
    final now = DateTime.now();
    final playedToday = ref.read(dailyChallengeProvider.notifier).hasPlayedToday(now);
    // The streak counts only while it is alive: played today or yesterday.
    final liveStreak = (playedToday || isConsecutiveDay(daily.lastPlayedDateKey, now)) ? daily.streak : 0;
    final words = ref.watch(wordsOfTheDayProvider).valueOrNull;
    final wordOfDay = (words == null || words.isEmpty) ? null : wordOfDayFor(now, words);
    ref.watch(wordOfDayProvider);
    final wordClaimed = ref.read(wordOfDayProvider.notifier).claimedToday(now);
    final todayList = ref.watch(todayListProvider);
    final todayNow = todayList.on(dailyDateKey(now));
    final today = TodayFacts(
      dailyDone: playedToday,
      words: todayNow.words.length,
      present: todayList.waiting,
      extraDone: todayNow.extraDone,
      game: todayGame(now, slideReady: ref.watch(slideReadyProvider)),
      streak: liveStreak,
      bonusWord: wordOfDay?.word,
      bonusDone: wordClaimed,
    );
    final players = ref.watch(playersProvider);
    ref.listen(tappedReminderProvider, (_, __) => _openTappedNote());
    // This week's goal done (spec-19): coins and a card.
    ref.listen(familyOnlineProvider.select((s) => s.week?.done), (_, done) {
      if (done == true) _joinFamilyPlanet();
    });
    // A Town Square building finished: it waits until Home is back on top.
    ref.listen(familyOnlineProvider.select((s) => s.square?.built.length), (_, n) {
      if (n != null) _joinFamilyPlanet();
    });
    final online = ref.watch(familyOnlineProvider);
    final onlineFamily = online.stage == OnlineStage.member ? online.family : null;
    final hasFamily = players.isFamily || onlineFamily != null;

    // Gifts, cheers and requests (spec-10); the tab counts the new ones.
    final helpItems = onlineFamily == null ? const <HelpItem>[] : myHelpItems(online);
    final newNotes = {
      for (final item in helpItems)
        if (item.note case final note? when !online.seenNotes.contains(note.id)) note.id,
    };
    final requests = helpItems.where((i) => i.note == null).length;
    if (_page == HomePage.family.index) {
      _tabSeen.addAll(newNotes);
      _requestsSeen = requests;
    }
    if (requests < _requestsSeen) _requestsSeen = requests;
    final unseen = newNotes.difference(_tabSeen).length + requests - _requestsSeen;
    final facts = TipFacts(
      buildings: _village?.buildings,
      waitingFromFamily: unseen,
    );
    final hidden = ref.watch(hiddenTipsProvider);
    final tip = settings.showTips ? homeTipFor(HomePage.values[_page], facts) : null;
    final shownTip = tip == null || hidden.contains(tip.id) ? null : tip;

    final ambient = ref.watch(ambientMotionProvider) && !settings.reduceMotion;
    final wantClock = ambient && _page != HomePage.play.index;
    if (wantClock && !_clock.isAnimating) {
      _clock.repeat();
    } else if (!wantClock && _clock.isAnimating) {
      _clock.stop();
    }
    final toGreet = newNotes.difference(_hearted);
    if (toGreet.isNotEmpty) {
      _hearted.addAll(toGreet);
      if (ambient) _heartTick++;
    }

    final pages = <Widget>[
      MeClimb(
        save: _saved,
        clock: _clock,
        playerName: players.current.name,
        lanternLighter: _village?.lanternSeen ?? false,
        waiting: _saved == null
            ? 0
            : ref.watch(openAsksProvider).keys.where((id) => _saved!.villagers.byId(id) != null).length,
        look: players.current.person,
        letter: players.current.initial,
        onRename: _dressMe,
        onVillagers: _openVillagers,
        onBuild: _buildIn,
      ),
      _PlayPage(
        planet: _planet,
        skyKey: _skyKey,
        badgeKey: _badgeKey,
        badgePop: _badgePop,
        today: today,
        onToday: () => _openToday(today, wordOfDay),
        onPlanet: _openPlanet,
        onVisit: () => _open(InfiniteEstateScreen(planet: _planet)),
        onGames: () => _open(const FairScreen()),
      ),
      if (!hasFamily)
        Wallpaper(
          kind: WallpaperKind.pattern,
          clock: _clock,
          child: _NoFamilyPage(
          onThisPhone: () => _open(const FamilyScreen()),
          onDifferentPhones: () => _open(const FamilyOnlineScreen()),
        ),
        )
      else
        // The letter pattern behind the family's page too (Ryan, 2026-12-10;
        // spec-24 had it plain).
        Wallpaper(
          kind: WallpaperKind.pattern,
          clock: _clock,
          child: FamilyPageView(
            onOpen: _open,
            onPlay: () => _openDaily(playedToday),
            onGoToPane: (cell) => _open(InfiniteEstateScreen(focusCell: cell, planet: _planet)),
          ),
        ),
    ];

    // Until the floating bars have been measured, a close guess.
    final mq = MediaQuery.of(context);
    final scale = mq.textScaler.scale(1.0);
    final chromeTop = _chromeTop ?? mq.padding.top + 16 + 54 * scale;
    final chromeBottom = _chromeBottom ?? mq.padding.bottom + 86 + (shownTip != null ? 56 * scale : 0);

    // Wait for the planet's data, so Home never shows a bare sky and zeroes.
    if (_planet.value == null && !_waited && !Platform.environment.containsKey('FLUTTER_TEST')) return const LoadingScreen();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayOnSoil,
      child: Scaffold(
        backgroundColor: WColors.paper,
        // The pages fill the screen and the top bar, tip, dots and tabs
        // float over them (spec-12), so Play's village runs edge to edge.
        // Each page keeps clear of them through MediaQuery's padding.
        body: Stack(
          children: [
            Positioned.fill(
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(padding: EdgeInsets.only(top: chromeTop, bottom: chromeBottom)),
                // (Not drawn, nor turning, under a scene that covers it.)
                child: TickerMode(
                  enabled: !_covered,
                  child: Opacity(
                  opacity: _covered ? 0 : 1,
                child: NotificationListener<Notification>(
                  onNotification: _noteScroll,
                  child: PageView(
                  controller: _pages,
                  onPageChanged: (i) {
                    ref.read(soundProvider).play(Sfx.whoosh);
                    setState(() => _page = i);
                    if (i == HomePage.family.index && hasFamily) showFirstTip(context, ref, FirstTip.family);
                    if (i == HomePage.play.index) _playTug();
                  },
                  children: pages,
                )))),
              ),
            ),
            if (_tug case final tug?)
              Positioned.fill(
                child: TurnScene(
                  key: ValueKey(tug.news.key),
                  news: tug.news,
                  data: tug.data,
                  theirSlot: tug.theirs,
                  me: myPlanetPlayer(players.current, online),
                  skyHeight: tug.sky,
                  turning: ref.watch(homePlanetTurnsProvider),
                  reduceMotion: settings.reduceMotion,
                  alive: ref.watch(ambientMotionProvider),
                  badge: () {
                    final box = _badgeKey.currentContext?.findRenderObject() as RenderBox?;
                    return box == null || !box.attached ? null : box.localToGlobal(Offset(box.size.width / 2, 30));
                  },
                  onCover: (c) => setState(() => _covered = c),
                  onPull: () => _pullNow(tug.news),
                  onHome: () => setState(() => _barsAway = false),
                  onDone: () => _endTug(pop: true),
                ),
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _Bar(
                away: _barsAway,
                still: settings.reduceMotion,
                up: true,
                child: _ChromeBackdrop(
                pages: _pages,
                clock: _clock,
                page: _page,
                top: true,
                scrolled: _familyScrolled,
                child: _ReportSize(
                  onSize: (s) => _setChrome(top: s.height),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(WSize.screenPadding, kHomeBarTop, WSize.screenPadding, 4),
                      child: _TopBar(
                        level: level,
                        coins: portfolio.currency,
                        reduceMotion: settings.reduceMotion,
                        xp: portfolio.totalXp,
                        onLevel: () => _goTo(HomePage.me.index),
                        onCoins: () => _open(const ShopScreen()),
                        player: players.isFamily ? players.current : null,
                        me: players.current,
                        onSwitch: () => ref.read(playerPickedProvider.notifier).state = false,
                        onSettings: () => _open(const SettingsScreen()),
                      ),
                    ),
                  ),
                ),
              )),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _Bar(
                away: _barsAway,
                still: settings.reduceMotion,
                up: false,
                child: _ReportSize(
                onSize: (s) => _setChrome(bottom: s.height),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _ChromeBackdrop(
                      pages: _pages,
                      clock: _clock,
                      page: _page,
                      top: false,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (shownTip != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, 6),
                            child: TipBar(
                              key: ValueKey(shownTip.id),
                              text: shownTip.text,
                              onHide: () => ref.read(hiddenTipsProvider.notifier).hide(shownTip.id),
                            ),
                          ),
                      ]),
                    ),
                    HomeTabBar(
                      index: _page,
                      onTap: _goTo,
                      tabs: [
                        const HomeTabInfo('Me', Icons.person),
                        const HomeTabInfo('Play', Icons.home),
                        HomeTabInfo('Family', Icons.groups, badge: _page == HomePage.family.index ? 0 : unseen),
                      ],
                    ),
                  ],
                ),
              )),
            ),
            if (_heartTick > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: mq.padding.bottom + 56,
                child: IgnorePointer(
                  child: Align(alignment: const Alignment(0.66, 0), child: _FloatingHeart(key: ValueKey(_heartTick))),
                ),
              ),
            if (settings.loaded && !settings.homeIntroSeen)
              Positioned.fill(
                child: HomeIntroCard(onDone: _introDone),
              ),
            if (settings.loaded && !settings.storySeen && ref.watch(openingStoryOnProvider))
              Positioned.fill(child: OpeningStory(onDone: _storyDone)),
          ],
        ),
      ),
    );
  }
}

/// A page's boxes fill the screen; with very large text the page scrolls
/// instead of squashing them.
class _PageBody extends StatelessWidget {
  const _PageBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    // Clear of the floating top bar and bottom bars.
    final pad = MediaQuery.paddingOf(context);
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(WSize.screenPadding, pad.top + 8, WSize.screenPadding, pad.bottom + 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ),
      ],
    );
  }
}

/// The page's wallpaper behind the floating bars on Family (the
/// same picture, lined up with the screen), so a page that scrolls at big
/// text never shows through; clear over Me's islands and Play's planet. Fades with the
/// swipe.
class _ChromeBackdrop extends StatelessWidget {
  const _ChromeBackdrop(
      {this.scrolled,
      required this.pages,
      required this.clock,
      required this.page,
      required this.top,
      required this.child});

  /// How far the Family page is scrolled. At its top the evening sky runs up
  /// behind the bar; the paper comes in as the page slides under it.
  final ValueNotifier<double>? scrolled;
  final PageController pages;
  final Animation<double> clock;
  final int page;
  // At the top of the screen (else the bottom).
  final bool top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([pages, scrolled]),
      builder: (context, child) {
        final at = pages.hasClients && pages.positions.length == 1 ? (pages.page ?? page.toDouble()) : page.toDouble();
        final down = scrolled == null ? 1.0 : (scrolled!.value / 40).clamp(0.0, 1.0);
        final cover = (at - HomePage.play.index).clamp(0.0, 1.0) * down;
        const kind = WallpaperKind.pattern;
        return Stack(children: [
          if (cover > 0)
            Positioned.fill(
              child: Opacity(
                opacity: cover,
                child: WallpaperSlice(kind: kind, top: top, clock: clock, child: const SizedBox.expand()),
              ),
            ),
          child!,
        ]);
      },
      child: child,
    );
  }
}

/// Tells [onSize] its child's size after each layout that changes it.
class _ReportSize extends SingleChildRenderObjectWidget {
  const _ReportSize({required this.onSize, required Widget child}) : super(child: child);

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderReportSize(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderReportSize renderObject) => renderObject.onSize = onSize;
}

class _RenderReportSize extends RenderProxyBox {
  _RenderReportSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final s = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(s));
  }
}

// ---- Play ---------------------------------------------------------------------

/// Play (spec-18b): the planet slowly turning by itself. Tap it for planet
/// mode; the gold button goes straight into your village, and the slim
/// bar above it opens Today's list. Swipes always change pages.
class _PlayPage extends ConsumerStatefulWidget {
  const _PlayPage({
    required this.planet,
    required this.skyKey,
    required this.badgeKey,
    required this.badgePop,
    required this.today,
    required this.onToday,
    required this.onPlanet,
    required this.onVisit,
    required this.onGames,
  });

  final ValueNotifier<PlanetData?> planet;

  /// Where the planet's picture and the Games button are, for the tug scene;
  /// [badgePop] goes up when a turn was just saved for later.
  final GlobalKey skyKey, badgeKey;
  final int badgePop;

  /// The slim bar: what is done today, and what is next.
  final TodayFacts today;
  final VoidCallback onToday;
  final VoidCallback onPlanet;
  final VoidCallback onVisit;

  /// The Letter Fair (spec-21).
  final VoidCallback onGames;

  @override
  ConsumerState<_PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends ConsumerState<_PlayPage> {
  // A ! over the buildings where a villager waits: only to be seen here.
  List<TownNeed> _needsOn(PlanetData data, Map<String, String> asks) => [
        for (final v in data.villages)
          if (v.slot == data.mySlot)
            for (final e in asks.entries)
              if (v.buildingRuns.indexWhere((r) => r.word == e.value) case final run when run >= 0)
                (run: run, label: '', who: null, onTap: null),
      ];

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final reduce = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final turns = ref.watch(homePlanetTurnsProvider);
    final asks = ref.watch(openAsksProvider);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(builder: (context, constraints) {
      // The planet's picture runs to the edges; its middle sits between the
      // top bar and the button (a little low, for the Lantern on top).
      final banner = todayBarHeight(scale) + WSize.gap2;
      final controlsTop = constraints.maxHeight - pad.bottom - 78 - 12 * scale - banner;
      final skyHeight = math.max(300.0, pad.top + controlsTop + 76);
      return Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: kGlobeSkyLow),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: skyHeight,
            child: ValueListenableBuilder<PlanetData?>(
              key: widget.skyKey,
              valueListenable: widget.planet,
              builder: (context, data, _) => data == null
                  ? const ColoredBox(color: kGlobeSky)
                  : GlobeView(
                      key: const ValueKey('home-globe'),
                      villages: data.villages,
                      takenSlots: data.takenSlots,
                      focusSlot: data.mySlot,
                      isHushed: data.isHushed,
                      reduceMotion: reduce,
                      turning: turns,
                      needs: _needsOn(data, asks),
                      onTap: () {
                        playSfx(context, Sfx.tap);
                        widget.onPlanet();
                      },
                    ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: pad.bottom + 10,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.bottomRight,
                    child: _GamesBadge(
                      key: widget.badgeKey,
                      waiting: ref.watch(fairWaitingProvider),
                      pop: reduce ? 0 : widget.badgePop,
                      onTap: widget.onGames,
                    ),
                  ),
                  const SizedBox(height: WSize.gap2),
                  TodayBar(key: const ValueKey('today-bar'), facts: widget.today, onTap: widget.onToday),
                  const SizedBox(height: WSize.gap2),
                  ChunkyButton(
                    key: const ValueKey('home-my-village'),
                    label: 'My village',
                    kind: ChunkyKind.mode,
                    modeColor: WColors.sun,
                    size: ChunkySize.big,
                    expand: true,
                    onPressed: widget.onVisit,
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    });
  }
}

/// The round green Games badge (spec-21 K331): the Letter Fair, with a red
/// number for bridges waiting for you.
class _GamesBadge extends StatelessWidget {
  const _GamesBadge({super.key, required this.waiting, this.pop = 0, required this.onTap});

  /// The red number pops each time this goes up.
  final int pop;

  final int waiting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: waiting == 0 ? 'Games' : 'Games, $waiting waiting for you',
      child: GestureDetector(
        key: const ValueKey('home-games'),
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: ExcludeSemantics(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: WColors.grass,
                  shape: BoxShape.circle,
                  border: Border.all(color: WColors.ink, width: WSize.outline),
                  boxShadow: wLip(4),
                ),
                child: const Icon(Icons.festival_rounded, color: WColors.white, size: 32),
              ),
              if (waiting > 0)
                Positioned(
                  right: -4,
                  top: -4,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(pop),
                    tween: Tween(begin: pop > 0 ? 2.0 : 1.0, end: 1.0),
                    duration: Duration(milliseconds: pop > 0 ? 700 : 0),
                    curve: Curves.elasticOut,
                    builder: (_, k, child) => Transform.scale(scale: k, child: child),
                    child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: WColors.brick,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: WColors.white, width: 2),
                    ),
                    child: Text('$waiting',
                        textScaler: TextScaler.noScaling,
                        style: WText.buttonSmall.copyWith(fontSize: 14, color: WColors.white)),
                  )),
                ),
            ]),
            Text('Games',
                textScaler: TextScaler.noScaling, style: WText.buttonSmall.copyWith(fontSize: 15, color: WColors.ink)),
          ]),
        ),
      ),
    );
  }
}

/// Whether Home's planet turns by itself (off in tests, where a planet that
/// never stops would never settle).
final homePlanetTurnsProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Whether the slow background motion on Me and Family runs (off in tests, and
/// always off with Reduce motion).
final ambientMotionProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// Moves [child] up and down a few pixels, forever and slowly; still with
/// Reduce motion.
class _Bob extends ConsumerStatefulWidget {
  const _Bob({required this.child, this.phase = 0});

  final Widget child;
  final double phase;

  @override
  ConsumerState<_Bob> createState() => _BobState();
}

class _BobState extends ConsumerState<_Bob> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on && _c.isAnimating) {
      _c.stop();
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, -5 * math.sin(2 * math.pi * (_c.value + widget.phase))),
        child: child,
      ),
    );
  }
}

/// A soft light that sweeps across [child] every few seconds (the unplayed
/// Daily); none with Reduce motion.
class _Shine extends ConsumerStatefulWidget {
  const _Shine({required this.child});

  final Widget child;

  @override
  ConsumerState<_Shine> createState() => _ShineState();
}

class _ShineState extends ConsumerState<_Shine> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 7));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !_c.isAnimating) {
      _c.repeat();
    } else if (!on && _c.isAnimating) {
      _c.stop();
    }
    if (!on) return widget.child;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) {
                // Rests for most of the loop, then crosses in the last third.
                final p = ((_c.value - 0.7) / 0.3).clamp(0.0, 1.0);
                return LayoutBuilder(builder: (_, box) {
                  final x = -60 + p * (box.maxWidth + 120);
                  return CustomPaint(painter: _ShinePainter(x, p > 0 && p < 1));
                });
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class _ShinePainter extends CustomPainter {
  _ShinePainter(this.x, this.on);

  final double x;
  final bool on;

  @override
  void paint(Canvas canvas, Size size) {
    if (!on) return;
    final path = Path()
      ..moveTo(x + 14, 0)
      ..lineTo(x + 44, 0)
      ..lineTo(x + 30, size.height)
      ..lineTo(x, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x55FFFFFF));
  }

  @override
  bool shouldRepaint(_ShinePainter old) => old.x != x || old.on != on;
}

/// A little heart that rises and fades once, from the Family tab, when
/// something new arrives for you. Not shown with Reduce motion.
class _FloatingHeart extends StatelessWidget {
  const _FloatingHeart({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1800),
      curve: Curves.easeOut,
      builder: (_, t, __) => Opacity(
        opacity: (1 - t * t).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(math.sin(t * 6) * 6, -110 * t),
          child: Transform.scale(scale: 0.8 + 0.5 * t, child: const Icon(Icons.favorite, color: WColors.brick, size: 34)),
        ),
      ),
    );
  }
}

// ---- Family -------------------------------------------------------------------

class _NoFamilyPage extends StatelessWidget {
  const _NoFamilyPage({required this.onThisPhone, required this.onDifferentPhones});

  final VoidCallback onThisPhone;
  final VoidCallback onDifferentPhones;

  @override
  Widget build(BuildContext context) {
    Widget mystery(double size, double phase) =>
        _Bob(phase: phase, child: PlayerAvatar(player: const Player(id: '?', name: '?', colorIndex: 5), size: size));
    return _PageBody(children: [
      const Spacer(),
      Container(
          margin: const EdgeInsets.only(bottom: WSize.lipHero),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFE59A), WColors.card],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: Border.all(color: WColors.ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusHero),
            boxShadow: wLip(WSize.lipHero),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              mystery(52, 0),
              const SizedBox(width: 6),
              const Icon(Icons.groups, size: 64, color: WColors.ink),
              const SizedBox(width: 6),
              mystery(52, 0.5),
            ]),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text('Play with your family', textAlign: TextAlign.center, style: WText.title.copyWith(fontSize: 30)),
            ),
            const SizedBox(height: 8),
            const Text(
              "Find a family word together, see each other's villages, send letters and cheers.",
              textAlign: TextAlign.center,
              style: WText.body,
            ),
          ]),
        ),
      const Spacer(),
      const SizedBox(height: 8),
      ChunkyButton(label: 'On this phone', icon: Icons.smartphone, size: ChunkySize.big, expand: true, onPressed: onThisPhone),
      const SizedBox(height: 10),
      ChunkyButton(
        label: 'On different phones',
        icon: Icons.devices,
        size: ChunkySize.big,
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: onDifferentPhones,
      ),
      const SizedBox(height: 8),
      const Text('Nothing is shared until you say so.', textAlign: TextAlign.center, style: WText.label),
    ]);
  }
}

// ---- Shared pieces --------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.level,
    required this.coins,
    required this.reduceMotion,
    required this.xp,
    required this.onLevel,
    required this.onCoins,
    required this.onSettings,
    required this.me,
    this.player,
    this.onSwitch,
  });

  /// Who is playing: their initial is the pill's picture (the words already
  /// say the level, Ryan 2026-12-10).
  final Player me;

  // With a family on this phone the level pill becomes "who is playing",
  // and tapping it goes back to "Who's playing?".
  final Player? player;
  final VoidCallback? onSwitch;

  final LevelInfo level;
  final int coins;
  final bool reduceMotion;
  final int xp;
  final VoidCallback onLevel;
  final VoidCallback onCoins;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: XpGainPop(
            xp: xp,
            reduceMotion: reduceMotion,
            child: Semantics(
            button: true,
            label: player != null
                ? '${player!.name} is playing. Switch player'
                : 'Level ${level.level}, ${level.xpIntoLevel} of ${level.xpForNextLevel} XP. Open Me',
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: player != null ? onSwitch : onLevel,
              child: Container(
                height: 50,
                margin: const EdgeInsets.only(bottom: WSize.lipSmall),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: WColors.card,
                  border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                  borderRadius: BorderRadius.circular(25),
                  boxShadow: wLip(WSize.lipSmall),
                ),
                child: player != null
                    ? Row(
                        children: [
                          PlayerAvatar(player: player!, size: 34),
                          const SizedBox(width: WSize.gap2),
                          Expanded(
                            child: Text(player!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: WText.button.copyWith(fontSize: 18, color: WColors.ink)),
                          ),
                          const Text('Switch', style: WText.label),
                          const SizedBox(width: 4),
                        ],
                      )
                    : Row(
                        children: [
                          PlayerAvatar(player: me, size: 34),
                          const SizedBox(width: WSize.gap2),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Level ${level.level}',
                                    style: WText.button.copyWith(fontSize: 17, color: WColors.ink)),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: level.progress,
                                    minHeight: 8,
                                    color: WColors.grass,
                                    backgroundColor: WColors.boardCell,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          ),
        ),
        const SizedBox(width: WSize.gap2),
        Semantics(
          button: true,
          label: '$coins coins. Open the shop',
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('home-coins'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              playSfx(context, Sfx.tap);
              onCoins();
            },
            // Out of sight while a reward counts its coins up on this spot.
            child: ValueListenableBuilder<int>(
              valueListenable: coinPillCovered,
              builder: (_, covered, child) => Opacity(opacity: covered > 0 ? 0 : 1, child: child),
              child: CoinPill(
                number: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: coins.toDouble()),
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 700),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => Text('${v.round()}', style: WText.button),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: WSize.gap2),
        ChunkyIconButton(icon: Icons.settings, tooltip: 'Settings', onPressed: onSettings),
      ],
    );
  }
}

/// Home's floating bars, sliding off while a scene plays on the planet.
class _Bar extends StatelessWidget {
  const _Bar({required this.away, required this.still, required this.up, required this.child});
  final bool away, still, up;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSlide(
        offset: Offset(0, away ? (up ? -1.1 : 1.1) : 0),
        duration: still ? Duration.zero : const Duration(milliseconds: 380),
        curve: Curves.easeInOutCubic,
        child: child,
      );
}
