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
import '../daily/daily_seed.dart' show isConsecutiveDay;
import '../daily/word_of_the_day.dart';
import '../daily/word_of_the_day_controller.dart';
import '../game/word_landing.dart' show wordCheckProvider;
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
import '../settings/word_level.dart';
import '../sound/sound_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lore/lore_data.dart';
import '../lore/postcards.dart';
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/home_nav.dart';
import '../ui/tokens.dart';
import '../ui/wallpaper.dart';
import '../ui/wordler_dialog.dart';
import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../village/structures.dart';
import '../village/village_cards.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../letterra/globe_painter.dart';
import '../letterra/globe_view.dart';
import '../letterra/planet.dart' show kLanternCell;
import '../letterra/planet_data.dart';
import '../letterra/something_to_find.dart';
import 'daily_challenge_screen.dart';
import 'family_online_screens.dart';
import 'family_page.dart';
import '../fair/fair_controller.dart';
import '../fair/fair_screen.dart';
import 'family_screens.dart';
import 'helping_screens.dart';
import 'lantern_screens.dart';
import 'home_tips.dart';
import 'infinite_estate_screen.dart';
import 'planet_moments.dart';
import 'portfolio_screen.dart';
import 'settings_screen.dart';
import 'shop_screen.dart';
import '../shop/shop_controller.dart';
import 'word_level_screen.dart';
import '../ui/next_daily.dart';
import 'journey_screen.dart';
import 'saved_villagers_host.dart';
import 'villager_album.dart';
import '../ui/xp_pop.dart';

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

  /// spec-34: the Journey's next goal, for the banner on Play.
  String? _journeyGoal;

  // spec-36: a note from Mr. W replaces the goal banner until it is tapped.
  Postcard? _postcard;

  Future<void> _dismissPostcard() async {
    final card = _postcard;
    if (card == null) return;
    final prefs = await SharedPreferences.getInstance();
    final key = PlayerKeys.of('postcardsSeen');
    await prefs.setStringList(key, [...?prefs.getStringList(key), card.id]);
    if (!mounted) return;
    setState(() => _postcard = null);
    _loadVillage();
  }

  /// The slow loop behind Me and Family (clouds, drifting pattern). It only
  /// runs while one of those pages is showing and Reduce motion is off.
  late final AnimationController _clock = AnimationController(vsync: this, duration: const Duration(seconds: 90));

  /// A heart floats up from the Family tab when something new arrives.
  int _lastHelp = -1;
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

  /// How many family items were on screen when the Family page was last
  /// open; the tab's red number counts the ones since.
  int _familySeen = 0;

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadVillage();
      // Family-word coins won while someone else held the phone.
      claimFamilyCoins(ref, context);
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
          villagers: [for (final v in saved.villagers.villagers) (id: v.id, name: v.name)],
          farm: structures.any((s) => s.def.word == 'FARM'),
          well: structures.any((s) => s.def.word == 'WELL'),
        ));
  }

  @override
  void dispose() {
    _clock.dispose();
    _pages.dispose();
    _planet.dispose();
    super.dispose();
  }

  Future<void> _loadVillage() async {
    final generation = ++_loadGeneration;
    final raw = await VillageSaveController().load();
    if (!mounted || generation != _loadGeneration) return;
    // Shown as it will be once the village opens on Letterra (spec-18); the
    // stored save is only rewritten by the village screen.
    final saved = raw == null
        ? null
        : migrateVillageSave(raw, rackSize: InfiniteEstateScreen.rackSize, planetSlot: raw.planetSlot ?? 0);
    _find = _findIn(saved);
    final prefs = await SharedPreferences.getInstance();
    _postcard = postcardFor(saved, {...?prefs.getStringList(PlayerKeys.of('postcardsSeen'))});
    _journeyGoal = goalFromSave(
      saved,
      cloudsOpen: (saved?.wallSeen ?? false) || kCloudsTestOpen || (ref.read(familyOnlineProvider).planet?.wallOpen ?? false),
      level: ref.read(settingsProvider).wordLevel,
    )?.text;
    if (saved == null || saved.boardCells.every((c) => c == null)) {
      setState(() => _village = (
            hasSave: saved != null,
            journal: saved?.discoveredWords.length ?? 0,
            buildings: 0,
            rack: saved?.rackCells ?? const [],
            discovered: saved?.discoveredWords ?? const {},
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
        player: ref.read(playersProvider).current,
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
            inFamily: online.stage == OnlineStage.member);
    if (!mounted || generation != _loadGeneration) return;
    final runs = read?.board.settledRuns ?? const <WordRun>[];
    final structures = computeStructures(read?.mine ?? const [], kept: saved.keptBuildings);
    // An online family sees which buildings you have (spec-09).
    final counts = <String, int>{};
    for (final s in structures) {
      counts[s.def.word] = (counts[s.def.word] ?? 0) + 1;
    }
    ref.read(familyOnlineProvider.notifier).syncBuildings(counts);
    // The same fog and outlines as the village (spec-16): an old save gets its
    // fog worked out the way the village does when it opens.
    final migrated = saved;
    var fog = migrated.cleared == null ? null : FogMap.fromBase64(migrated.cleared!);
    if (migrated.familyCleared case final theirs?) {
      fog = fog?.union(FogMap.fromBase64(theirs)) ?? FogMap.fromBase64(theirs);
    }
    setState(() => _village = (
          hasSave: true,
          journal: saved.discoveredWords.length,
          buildings: structures.length,
          rack: saved.rackCells,
          discovered: saved.discoveredWords,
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
      player: ref.read(playersProvider).current,
      slot: v.slot,
      letters: v.letters,
      runs: v.runs,
      fog: v.fog,
      footbridges: ref.read(fairProvider).bridgesBuilt,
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
        player: p,
        slot: saved.planetSlot ?? 0,
        letters: letters,
        runs: magicRunsOn(letters, kept: saved.keptBuildings),
        fog: saved.cleared == null ? null : FogMap.fromBase64(saved.cleared!),
        footbridges: await footbridgesOf(p),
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
    // The village (buildings, Journal) may have changed.
    _loadVillage();
    await claimFamilyCoins(ref, context);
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
    await _open(const DailyChallengeScreen());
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
  Future<void> _renameMe() async {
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
    if (clean.isEmpty || clean == me.name || !mounted) return;
    await players.update(me.id, name: clean);
    if (!mounted) return;
    if (ref.read(familyOnlineProvider).family != null) {
      await ref.read(familyOnlineProvider.notifier).syncMe(currentMemberInfo(ref));
    }
  }

  void _openJourney() {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const JourneyScreen()));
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
    final wordLevel = settings.wordLevel;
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
    final players = ref.watch(playersProvider);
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
    if (_page == HomePage.family.index) _familySeen = helpItems.length;
    if (helpItems.length < _familySeen) _familySeen = helpItems.length;
    final unseen = helpItems.length - _familySeen;
    final facts = TipFacts(
      playedToday: playedToday,
      buildings: _village?.buildings,
      waitingFromFamily: unseen,
      wordOfDayClaimed: wordClaimed || wordOfDay == null,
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
    if (_lastHelp >= 0 && helpItems.length > _lastHelp && ambient) _heartTick++;
    _lastHelp = helpItems.length;

    final pages = <Widget>[
      Wallpaper(
        kind: WallpaperKind.hills,
        clock: _clock,
        child: _MePage(
        reduceMotion: settings.reduceMotion,
        level: level,
        player: players.current,
        lanternLighter: _village?.lanternSeen ?? false,
        wordOfDay: wordOfDay,
        wordClaimed: wordClaimed,
        wordLevel: wordLevel,
        playedToday: playedToday,
        streak: liveStreak,
        now: now,
        onDaily: () => _openDaily(playedToday),
        onLevel: () => _open(const PortfolioScreen()),
        onRename: _renameMe,
        onWordOfDay: wordOfDay == null ? null : () => _openWordOfDay(wordOfDay, wordClaimed),
        onJourney: _openJourney,
        onVillagers: _openVillagers,
      ),
      ),
      _PlayPage(
        planet: _planet,
        playedToday: playedToday,
        wordDone: wordClaimed || wordOfDay == null,
        streak: liveStreak,
        onDaily: () => _openDaily(playedToday),
        onPlanet: _openPlanet,
        onVisit: () => _open(InfiniteEstateScreen(planet: _planet)),
        onGames: () => _open(const FairScreen()),
        journeyGoal: _postcard?.text ?? _journeyGoal,
        onJourney: _postcard != null ? _dismissPostcard : _openJourney,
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
        FamilyPageView(
          onOpen: _open,
          onPlay: () => _openDaily(playedToday),
          onGoToPane: (cell) => _open(InfiniteEstateScreen(focusCell: cell, planet: _planet)),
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
      value: wordlerOverlayStyle,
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
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) {
                    ref.read(soundProvider).play(Sfx.whoosh);
                    setState(() => _page = i);
                  },
                  children: pages,
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _ChromeBackdrop(
                pages: _pages,
                clock: _clock,
                page: _page,
                top: true,
                plainFamily: hasFamily,
                child: _ReportSize(
                  onSize: (s) => _setChrome(top: s.height),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 12, WSize.screenPadding, 4),
                      child: _TopBar(
                        level: level,
                        coins: portfolio.currency,
                        reduceMotion: settings.reduceMotion,
                        xp: portfolio.totalXp,
                        onLevel: () => _goTo(HomePage.me.index),
                        onCoins: () => _open(const ShopScreen()),
                        player: players.isFamily ? players.current : null,
                        onSwitch: () => ref.read(playerPickedProvider.notifier).state = false,
                        onSettings: () => _open(const SettingsScreen()),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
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
                      plainFamily: hasFamily,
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
                        HomeTabInfo('Me', Icons.person, alert: !playedToday && _page != HomePage.me.index),
                        const HomeTabInfo('Play', Icons.home),
                        HomeTabInfo('Family', Icons.groups, badge: _page == HomePage.family.index ? 0 : unseen),
                      ],
                    ),
                  ],
                ),
              ),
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
                child: HomeIntroCard(onDone: () => ref.read(settingsProvider.notifier).markHomeIntroSeen()),
              ),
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

/// The page's wallpaper behind the floating bars on Me and Family (the
/// same picture, lined up with the screen), so a page that scrolls at big
/// text never shows through; clear over Play's village. Fades with the
/// swipe.
class _ChromeBackdrop extends StatelessWidget {
  const _ChromeBackdrop(
      {required this.pages,
      required this.clock,
      required this.page,
      required this.top,
      required this.plainFamily,
      required this.child});

  final PageController pages;
  final Animation<double> clock;
  final int page;
  // At the top of the screen (else the bottom).
  final bool top;
  // A family's page is plain paper (spec-24).
  final bool plainFamily;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pages,
      builder: (context, child) {
        final at = pages.hasClients && pages.positions.length == 1 ? (pages.page ?? page.toDouble()) : page.toDouble();
        final cover = (at - HomePage.play.index).abs().clamp(0.0, 1.0);
        final kind = at < HomePage.play.index ? WallpaperKind.hills : WallpaperKind.pattern;
        return Stack(children: [
          if (cover > 0)
            Positioned.fill(
              child: Opacity(
                opacity: cover,
                child: plainFamily && kind == WallpaperKind.pattern
                    ? const ColoredBox(color: WColors.paper)
                    : WallpaperSlice(kind: kind, top: top, clock: clock, child: const SizedBox.expand()),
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
/// mode; the gold button goes straight into your village. The Daily is on Me
/// (spec-22). Swipes always change pages.
class _PlayPage extends ConsumerStatefulWidget {
  const _PlayPage({
    required this.planet,
    required this.playedToday,
    required this.wordDone,
    required this.streak,
    required this.onDaily,
    required this.onPlanet,
    required this.onVisit,
    required this.onGames,
    this.journeyGoal,
    required this.onJourney,
  });

  /// spec-34: the next goal, shown as a banner above the Today strip.
  final String? journeyGoal;
  final VoidCallback onJourney;

  final ValueNotifier<PlanetData?> planet;

  /// For the Today strip: what is done today and the Daily streak.
  final bool playedToday;
  final bool wordDone;
  final int streak;
  final VoidCallback onDaily;
  final VoidCallback onPlanet;
  final VoidCallback onVisit;

  /// The Letter Fair (spec-21).
  final VoidCallback onGames;

  @override
  ConsumerState<_PlayPage> createState() => _PlayPageState();
}

/// spec-34: the next goal of the climb, one tap from the whole Journey.
class _JourneyBanner extends StatelessWidget {
  const _JourneyBanner({required this.goal, required this.onTap});

  final String goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Next goal. $goal. Open the Journey.',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('home-journey-banner'),
        onTap: () {
          playSfx(context, Sfx.tap);
          onTap();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: WColors.sun,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(WSize.radiusChip),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Row(
            children: [
              const Icon(Icons.flag_rounded, size: 22, color: WColors.ink),
              const SizedBox(width: 8),
              Expanded(
                child: Text(goal, maxLines: 2, overflow: TextOverflow.ellipsis, style: WText.label.copyWith(color: WColors.ink, fontSize: 14)),
              ),
              const Icon(Icons.chevron_right, size: 22, color: WColors.ink),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayPageState extends ConsumerState<_PlayPage> {
  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final reduce = ref.watch(settingsProvider.select((s) => s.reduceMotion));
    final turns = ref.watch(homePlanetTurnsProvider);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(builder: (context, constraints) {
      // The planet's picture runs to the edges; its middle sits between the
      // top bar and the button (a little low, for the Lantern on top).
      final banner = widget.journeyGoal == null ? 0.0 : 58.0;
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
                  if (widget.journeyGoal case final goal?) ...[
                    _JourneyBanner(goal: goal, onTap: widget.onJourney),
                    const SizedBox(height: WSize.gap2),
                  ],
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: _TodayStrip(
                            playedToday: widget.playedToday,
                            wordDone: widget.wordDone,
                            streak: widget.streak,
                            onDaily: widget.onDaily,
                          ),
                        ),
                      ),
                      const SizedBox(width: WSize.gap2),
                      _GamesBadge(waiting: ref.watch(fairWaitingProvider), onTap: widget.onGames),
                    ],
                  ),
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

/// What today holds, at a glance: the streak flame, then a tick or a dot for
/// the Daily and the word of the day. Tapping it opens the Daily.
class _TodayStrip extends StatelessWidget {
  const _TodayStrip({
    required this.playedToday,
    required this.wordDone,
    required this.streak,
    required this.onDaily,
  });

  final bool playedToday;
  final bool wordDone;
  final int streak;
  final VoidCallback onDaily;

  @override
  Widget build(BuildContext context) {
    Widget mark(bool done, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(done ? Icons.check_circle : Icons.circle_outlined,
              size: 20, color: done ? WColors.grass : WColors.muted),
          const SizedBox(width: 3),
          Text(label, textScaler: TextScaler.noScaling, style: WText.label.copyWith(color: WColors.ink)),
        ]);
    final label = 'Today. ${streak > 0 ? '$streak-day streak. ' : ''}'
        'Daily puzzle ${playedToday ? 'done, next one at midnight' : 'not played yet'}. '
        'Word of the day ${wordDone ? 'done' : 'waiting'}.';
    return Semantics(
      button: !playedToday,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('home-today'),
        onTap: playedToday
            ? null
            : () {
                playSfx(context, Sfx.tap);
                onDaily();
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: WColors.card,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(WSize.radiusChip),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.local_fire_department, size: 24, color: streak > 0 ? WColors.flame : WColors.boardBed),
                Text('$streak', textScaler: TextScaler.noScaling, style: WText.button.copyWith(fontSize: 17)),
              ]),
              mark(playedToday, 'Daily'),
              mark(wordDone, 'Word'),
              if (playedToday) const NextDailyText(),
            ],
          ),
        ),
      ),
    );
  }
}

/// The round green Games badge (spec-21 K331): the Letter Fair, with a red
/// number for bridges waiting for you.
class _GamesBadge extends StatelessWidget {
  const _GamesBadge({required this.waiting, required this.onTap});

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
                  ),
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

class _CalendarTile extends StatelessWidget {
  const _CalendarTile({required this.month, required this.day});

  final String month;
  final int day;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 52,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: WColors.white,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(children: [
        Container(
          width: double.infinity,
          color: WColors.brick,
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Text(month,
              textAlign: TextAlign.center,
              textScaler: TextScaler.noScaling,
              style: WText.buttonSmall.copyWith(fontSize: 11, color: WColors.white)),
        ),
        Expanded(
          child: Center(
            child: Text('$day',
                textScaler: TextScaler.noScaling, style: WText.number.copyWith(fontSize: 24, color: WColors.ink)),
          ),
        ),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.color = WColors.sun});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
        borderRadius: BorderRadius.circular(WSize.radiusChip),
      ),
      child: Text(text, maxLines: 1, style: WText.label.copyWith(color: WColors.ink)),
    );
  }
}

// ---- Me -----------------------------------------------------------------------

/// spec-19: the Lantern lighter badge on your picture.
class _LanternBadge extends StatelessWidget {
  const _LanternBadge();

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Lantern lighter',
        child: Container(
          key: const ValueKey('lantern-badge'),
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: WColors.sun,
            shape: BoxShape.circle,
            border: Border.all(color: WColors.ink, width: WSize.outline),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: const Icon(Icons.wb_incandescent, color: WColors.ink, size: 26),
        ),
      );
}

class _MePage extends StatelessWidget {
  const _MePage({
    required this.reduceMotion,
    required this.level,
    required this.player,
    required this.wordOfDay,
    required this.wordClaimed,
    required this.wordLevel,
    required this.playedToday,
    required this.streak,
    required this.now,
    required this.onDaily,
    required this.onLevel,
    required this.onRename,
    required this.onWordOfDay,
    required this.onJourney,
    required this.onVillagers,
    this.lanternLighter = false,
  });

  final bool reduceMotion;

  /// spec-19: you have lit the Great Lantern.
  final bool lanternLighter;
  final LevelInfo level;
  final Player player;
  final WordOfDay? wordOfDay;
  final bool wordClaimed;
  final WordLevel wordLevel;
  final bool playedToday;
  final int streak;
  final DateTime now;
  final VoidCallback onDaily;
  final VoidCallback onLevel;
  final VoidCallback onRename;
  final VoidCallback? onWordOfDay;
  final VoidCallback onJourney;
  final VoidCallback onVillagers;

  @override
  Widget build(BuildContext context) {
    final toNext = (level.xpForNextLevel - level.xpIntoLevel).clamp(0, 1 << 30);
    final word = wordOfDay;
    // A profile, like a game's (spec-12b): you in the middle, one strip,
    // one row of round buttons.
    return _PageBody(children: [
      if (!playedToday) _DailyCard(now: now, streak: streak, onTap: onDaily),
      Spacer(flex: playedToday ? 2 : 1),
      Semantics(
        button: true,
        label: '${player.name}. Level ${level.level}. $toNext points to Level ${level.level + 1}. '
            '${lanternLighter ? 'Lantern lighter. ' : ''}Open My properties',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onLevel,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 150,
              height: 150,
              child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
                SizedBox.expand(
                  // The ring fills to where you are each time Me opens.
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0, end: level.progress),
                    duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, __) => CircularProgressIndicator(
                      value: v,
                      strokeWidth: 12,
                      color: WColors.grass,
                      backgroundColor: WColors.boardCell,
                    ),
                  ),
                ),
                PlayerAvatar(player: player, size: 112),
                if (lanternLighter)
                  const Positioned(right: -2, top: -2, child: _LanternBadge()),
                Positioned(
                  bottom: -14,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    decoration: BoxDecoration(
                      color: WColors.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: WColors.ink, width: WSize.outline),
                      boxShadow: wLip(WSize.lipSmall),
                    ),
                    child: Text('Level ${level.level}', style: WText.button.copyWith(color: WColors.ink)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Text(player.name,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.heading.copyWith(fontSize: 30)),
            Text('$toNext points to Level ${level.level + 1}', style: WText.label),
          ]),
        ),
      ),
      // spec-37b: your name, in your own words (the family sees it too).
      Semantics(
        button: true,
        label: 'Change your name',
        excludeSemantics: true,
        child: TextButton.icon(
          key: const ValueKey('me-rename'),
          onPressed: onRename,
          icon: const Icon(Icons.edit, size: 18, color: WColors.ink),
          label: Text('Change name', style: WText.label.copyWith(color: WColors.ink)),
        ),
      ),
      const Spacer(),
      Semantics(
        button: word != null,
        label: word == null
            ? 'Word of the day'
            : 'Word of the day: ${word.word}. ${wordClaimed ? 'Done' : 'Spell it in your village for $kWordOfDayCoins coins'}. Open.',
        excludeSemantics: true,
        child: ChunkyCard(
          color: WColors.card,
          onTap: onWordOfDay,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: WColors.leafTint,
                shape: BoxShape.circle,
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
              ),
              child: const Icon(Icons.eco, color: WColors.grass, size: 26),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Word of the day', maxLines: 1, style: WText.label),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(word?.word ?? '',
                      maxLines: 1, style: WText.heading.copyWith(fontSize: 26, letterSpacing: 2)),
                ),
              ]),
            ),
            if (word != null)
              _Chip(
                text: wordClaimed ? 'Done' : '+$kWordOfDayCoins',
                color: wordClaimed ? WColors.card : WColors.sun,
              ),
          ]),
        ),
      ),
      if (playedToday) ...[
        const SizedBox(height: WSize.gap2),
        _DailyDone(streak: streak, onTap: onDaily),
      ],
      const Spacer(),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RoundButton(icon: Icons.landscape_rounded, color: WColors.sunTint, label: 'Journey', onTap: onJourney),
          _RoundButton(icon: Icons.people, color: WColors.sunTint, label: 'Villagers', onTap: onVillagers),
        ],
      ),
      const Spacer(),
    ]);
  }
}

/// Today's Daily, big and bright until it's played (spec-22).
class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.now, required this.streak, required this.onTap});

  final DateTime now;
  final int streak;
  final VoidCallback onTap;

  static const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Daily puzzle. Not played yet${streak >= 2 ? '. $streak-day streak' : ''}',
      excludeSemantics: true,
      child: ChunkyCard(
        key: const ValueKey('daily-card'),
        color: WColors.sun,
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: _Shine(
          child: Row(children: [
            _CalendarTile(month: _months[now.month - 1], day: now.day),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Daily puzzle', maxLines: 1, style: WText.heading.copyWith(fontSize: 26)),
                ),
                Text(streak >= 2 ? '$streak-day streak. Keep it going!' : 'A new one is ready!',
                    style: WText.bodyBold.copyWith(fontSize: 16, color: WColors.ink)),
              ]),
            ),
            const Icon(Icons.play_arrow_rounded, color: WColors.ink, size: 40),
          ]),
        ),
      ),
    );
  }
}

/// The same once it's played: one quiet line.
class _DailyDone extends StatelessWidget {
  const _DailyDone({required this.streak, required this.onTap});

  final int streak;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Daily puzzle. Done for today${streak >= 2 ? '. $streak-day streak' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('daily-done'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: WSize.tapTarget,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.check_circle, color: WColors.grass, size: 20),
            const SizedBox(width: 6),
            const Text('Daily puzzle', style: WText.label),
            Text(streak >= 2 ? ' done, $streak-day streak' : ' done', style: WText.label),
          ]),
        ),
      ),
    );
  }
}

/// A round button with a word under it (Me's row, spec-12b).
class _RoundButton extends StatefulWidget {
  const _RoundButton({required this.icon, required this.color, required this.label, required this.onTap});

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return Semantics(
      button: true,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: () {
          playSfx(context, Sfx.tap);
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _pressed && !reduce ? 0.92 : 1,
          duration: const Duration(milliseconds: 90),
          child: SizedBox(
            width: 70,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 60,
                height: 60,
                margin: const EdgeInsets.only(bottom: WSize.lip),
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  border: Border.all(color: WColors.ink, width: WSize.outline),
                  boxShadow: wLip(WSize.lip),
                ),
                child: Icon(widget.icon, size: 32, color: WColors.ink),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(widget.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: WText.buttonSmall.copyWith(color: WColors.ink, fontSize: 16)),
              ),
            ]),
          ),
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
    this.player,
    this.onSwitch,
  });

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
                          _Badge(size: 32, color: WColors.sun, child: Text('${level.level}', style: WText.button)),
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
            child: Container(
            height: 50,
            margin: const EdgeInsets.only(bottom: WSize.lipSmall),
            padding: const EdgeInsets.only(left: 6, right: 12),
            decoration: BoxDecoration(
              color: WColors.card,
              border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
              borderRadius: BorderRadius.circular(WSize.radiusChip),
              boxShadow: wLip(WSize.lipSmall),
            ),
            child: Row(
              children: [
                const _Badge(
                    size: 28, color: WColors.sun, child: Icon(Icons.monetization_on, size: 18, color: WColors.ink)),
                const SizedBox(width: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: coins.toDouble()),
                  duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 700),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => Text('${v.round()}', style: WText.button),
                ),
              ],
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

class _Badge extends StatelessWidget {
  const _Badge({required this.size, required this.color, required this.child});

  final double size;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: child,
    );
  }
}
