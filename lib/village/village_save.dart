import 'decorations.dart';
import '../explore/island_map.dart';
import '../game/board_letters.dart';
import '../game/word_runs.dart' show HeldRun, WordRun;
import '../players/players.dart';
import '../util/saved_state.dart';
import '../villagers/village_book.dart';

// Everything needed to resume a village exactly where it was left: the
// board/rack/pool (so structures can be re-derived and play continues
// seamlessly), lastCashedOutScore -- the score value already paid out as
// currency/XP, so ending a session again without having grown the
// village in between awards nothing extra -- and reachedLandmarks (kept for
// backwards compat; superseded by foundSpecials in v3).
//
// spec-15 (saveVersion 3) adds fog, island map identity, and explore state:
//   mapSeed / mapVersion — which island map this save belongs to.
//   cleared             — base64 FogMap bit set.
//   everUsed            — board cells that have ever held a letter.
//   foundSpecials       — special tile IDs already activated.
//   shrines             — shrine kinds unlocked.
//   levelTreats         — XP levels at which treats have been claimed.
//
// spec-16 (saveVersion 4) adds villagers:
//   villagers           — the villagers who have moved in (name, hearts, wish).
//
// spec-17 (saveVersion 5) real words only:
//   tidiedLoose         — loose letters (not in a real word) have been sent
//                         back to the rack once for this old village.
//   looseNote           — how many letters Mr. W put back; shown once on the
//                         next visit, then 0.
//   bag                 — the letter bag: letters that don't fit the 10-letter
//                         rack wait here (optional; absent = empty).
//   keptRuns            — words already standing when the real-words rule
//                         arrived; their buildings stay until a letter moves
//                         (optional; absent = none).
//
// spec-18 (saveVersion 6) Letterra:
//   planet              — {slot, migratedFrom}: the harbor spot this village
//                         sits on and, for a moved village, the old version.
//
// spec-19 (saveVersion 10) Letterra together:
//   claimedRoads        — ids of the family roads whose coins were paid and
//                         whose moment was shown (optional).
//   wallSeen            — the clouds have opened for this player (optional).
//   lanternSeen         — the Lantern has shone for this player (optional).
//   landSlots           — harbors shared with family: their bays count as land
//                         for this village, for good (optional).
//   familyCleared       — base64 FogMap of the fog family members cleared. Kept
//                         apart from `cleared`, which is only your own.
//   held                — your words as they last counted, so a family member's
//                         letters can't break them (optional).
//
// spec-22 E (saveVersion 8) buildings by region:
//   keptBuildings       — building words standing when the region rule
//                         arrived; they stay buildings wherever they are until
//                         a letter moves (optional; absent = none).
//   regionsDone         — regions whose every building has been built (the
//                         +50 coins were paid; optional).
//   standing            — building words standing on the board when it was
//                         last saved (Ryan, 2026-12-21: "built" means standing;
//                         optional, absent = not worked out yet).
class VillageSaveData {
  final List<String?> boardCells;
  final List<String?> rackCells;
  final List<String> pool;
  final List<String> dealtLetters;
  final int lastCashedOutScore;
  final Set<int> reachedLandmarks; // kept; no longer shown as landmark stars (spec-15 commit 8)
  final Set<String> discoveredWords;
  // Format version. 1 = original 21-letter rack; 2 = 10-letter rack;
  // 3 = explore (fog + island map + XP tracking); 4 = villagers;
  // 5 = real words only (tidiedLoose, looseNote); 6 = Letterra (planet);
  // 7 = the bigger planet (spec-22 D: villages slid out with their harbor);
  // 8 = buildings by region (spec-22 E: keptBuildings);
  // 9 = smaller word list (spec-23: standing words this village spelled
  //     before are added to keptRuns).
  // See village_save_migration.dart.
  final int saveVersion;

  // ── spec-15 explore fields ───────────────────────────────────────────────

  /// Seed that identifies the island map (same for all players; spec-17 may
  /// change this to a family map).
  final int mapSeed;

  /// Incremented when the map layout changes (spec-17 family island).
  final int mapVersion;

  /// base64-encoded [FogMap]. Null for a brand-new village (fog computed on
  /// first load from [boardCells]).
  final String? cleared;

  /// Board cell indices that have ever held a letter. Prevents XP farming.
  final Set<int> everUsed;

  /// Every valid word the player has ever placed on the board. Used by the
  /// XP formula to decide the word-discovery bonus (+5 for a new word).
  final Set<String> everWords;

  /// Special tile IDs (e.g. 's3') that the player has activated.
  final Set<String> foundSpecials;

  /// Shrine kinds the player has unlocked.
  final Set<ShrineKind> shrines;

  /// The day each shrine's power was last used (`dailyDateKey`).
  final Map<String, String> shrineDays;

  /// XP levels at which the level-up treat has already been claimed.
  final Set<int> levelTreats;

  /// spec-16: the villagers who have moved in.
  final VillagerBook villagers;

  /// spec-17: the one-time tidy of an old village has happened.
  final bool tidiedLoose;

  /// spec-17: letters put back in the rack that the player hasn't been told
  /// about yet.
  final int looseNote;

  /// spec-17 letter bag.
  final List<String> bag;

  /// spec-17: words that stood on the board when the rule arrived (see
  /// `settle`'s `kept`).
  final List<WordRun> keptRuns;


  /// spec-18: the harbor spot (0..7) this village sits on. Null on a save
  /// that hasn't been moved onto Letterra yet.
  final int? planetSlot;

  /// spec-18: the save version this village was moved from, or null when it
  /// was born on Letterra.
  final int? migratedFrom;

  /// spec-18b: this village began on an empty shore with a gold star, and
  /// whether its first word has covered it. Absent on every older save.
  final bool starStart;
  final bool starDone;

  /// No word counts yet except one that covers the star.
  bool get starActive => starStart && !starDone;

  /// spec-18b: regions already celebrated; null = fill quietly from the fog.
  final Set<int>? bandsReached;

  /// spec-22 E: buildings that stood before the region rule (see
  /// `computeStructures`' `kept`).
  final List<WordRun> keptBuildings;

  /// spec-22 E: regions (Band index) whose every building has been built.
  final Set<int> regionsDone;

  /// The building words standing when last saved; null in a save from before
  /// it was kept. Coins for a first building still go by [discoveredWords].
  final Set<String>? standing;

  /// What counts as built: what stands, or for an older save everything ever
  /// built.
  Set<String> get builtNow => standing ?? discoveredWords;

  /// spec-19: family roads already paid for and celebrated.
  final Set<String> claimedRoads;

  /// spec-19: the Cloud Cap has opened for this player.
  final bool wallSeen;

  /// spec-19: the Great Lantern has shone for this player.
  final bool lanternSeen;

  /// spec-19: harbors this village has shared the planet with. Their bays are
  /// land for it, even after someone leaves, so no letter ends up at sea.
  final Set<int> landSlots;

  /// spec-19: fog family members have cleared (cleared for you too, for good).
  final String? familyCleared;

  /// spec-19: see [HeldRun].
  final List<HeldRun> held;

  /// Every word must join the village (2026-12-10). False on older saves: on
  /// their first load, building words standing apart are kept as buildings.
  final bool joinRule;

  /// When the Well last gave its free letter (see `wellWait`).
  final DateTime? wellAt;

  /// When the free Swaps that aren't back yet were used (see `swapsResting`).
  final List<DateTime> swapUses;

  /// spec-41: quarter turns this village was turned by to stand its harbor's
  /// way up (0 on harbors 0, 1 and 7: nothing is written for them; a turned
  /// harbor's save is version 11 and records it).
  final int turn;

  /// How many villager homes of each kind (or better) have been paid for, by
  /// `HomeKind.index` (see `homesReached`). Null before homes existed: the
  /// first visit pays for every home the village already had.
  final List<int>? homesPaid;

  /// Gold chests opened for things built (`kBuiltPerChest`).
  final int builtChests;

  static const int currentVersion = 10;

  /// The fixed seed for the spec-15 island map.
  static const int kDefaultMapSeed = 15001;
  static const int kDefaultMapVersion = 1;

  const VillageSaveData({
    required this.boardCells,
    required this.rackCells,
    required this.pool,
    required this.dealtLetters,
    required this.lastCashedOutScore,
    this.reachedLandmarks = const {},
    this.discoveredWords = const {},
    this.saveVersion = currentVersion,
    this.mapSeed = kDefaultMapSeed,
    this.mapVersion = kDefaultMapVersion,
    this.cleared,
    this.everUsed = const {},
    this.everWords = const {},
    this.foundSpecials = const {},
    this.shrines = const {},
    this.shrineDays = const {},
    this.levelTreats = const {},
    this.villagers = const VillagerBook(),
    this.tidiedLoose = false,
    this.looseNote = 0,
    this.bag = const [],
    this.keptRuns = const [],
    this.planetSlot,
    this.migratedFrom,
    this.starStart = false,
    this.starDone = false,
    this.bandsReached,
    this.keptBuildings = const [],
    this.regionsDone = const {},
    this.standing,
    this.claimedRoads = const {},
    this.wallSeen = false,
    this.lanternSeen = false,
    this.landSlots = const {},
    this.familyCleared,
    this.held = const [],
    this.joinRule = false,
    this.wellAt,
    this.swapUses = const [],
    this.turn = 0,
    this.homesPaid,
    this.builtChests = 0,
    this.decor = const [],
  });

  /// What you put on the grass from Mr. W's Shop (decorations.dart).
  final List<Placed> decor;

  VillageSaveData copyWith({
    int? saveVersion,
    VillagerBook? villagers,
    List<String?>? boardCells,
    List<String>? pool,
    List<String>? dealtLetters,
    String? cleared,
    Set<int>? everUsed,
    int? planetSlot,
    int? migratedFrom,
    List<WordRun>? keptRuns,
    List<WordRun>? keptBuildings,
    Set<String>? claimedRoads,
    bool? wallSeen,
    bool? lanternSeen,
    Set<int>? landSlots,
    String? familyCleared,
    List<HeldRun>? held,
    bool? starStart,
    int? turn,
    List<Placed>? decor,
  }) =>
      VillageSaveData(
        boardCells: boardCells ?? this.boardCells,
        rackCells: rackCells,
        pool: pool ?? this.pool,
        dealtLetters: dealtLetters ?? this.dealtLetters,
        lastCashedOutScore: lastCashedOutScore,
        reachedLandmarks: reachedLandmarks,
        discoveredWords: discoveredWords,
        saveVersion: saveVersion ?? this.saveVersion,
        mapSeed: mapSeed,
        mapVersion: mapVersion,
        cleared: cleared ?? this.cleared,
        everUsed: everUsed ?? this.everUsed,
        everWords: everWords,
        foundSpecials: foundSpecials,
        shrines: shrines,
        shrineDays: shrineDays,
        levelTreats: levelTreats,
        villagers: villagers ?? this.villagers,
        tidiedLoose: tidiedLoose,
        looseNote: looseNote,
        bag: bag,
        keptRuns: keptRuns ?? this.keptRuns,
        planetSlot: planetSlot ?? this.planetSlot,
        migratedFrom: migratedFrom ?? this.migratedFrom,
        starStart: starStart ?? this.starStart,
        starDone: starDone,
        bandsReached: bandsReached,
        keptBuildings: keptBuildings ?? this.keptBuildings,
        regionsDone: regionsDone,
        standing: standing,
        claimedRoads: claimedRoads ?? this.claimedRoads,
        wallSeen: wallSeen ?? this.wallSeen,
        lanternSeen: lanternSeen ?? this.lanternSeen,
        landSlots: landSlots ?? this.landSlots,
        familyCleared: familyCleared ?? this.familyCleared,
        held: held ?? this.held,
        joinRule: joinRule,
        wellAt: wellAt,
        swapUses: swapUses,
        turn: turn ?? this.turn,
        homesPaid: homesPaid,
        builtChests: builtChests,
        decor: decor ?? this.decor,
      );

  Map<String, dynamic> toJson() => {
        // Only the squares with a letter: the whole board is a megabyte of
        // empty ones, and this is written after every letter you place.
        'boardSize': boardCells.length,
        'letters': {for (final e in boardCells.letters.entries) '${e.key}': e.value},
        'rackCells': rackCells,
        'pool': pool,
        'dealtLetters': dealtLetters,
        'lastCashedOutScore': lastCashedOutScore,
        'reachedLandmarks': reachedLandmarks.toList(),
        'discoveredWords': discoveredWords.toList(),
        'saveVersion': saveVersion,
        // spec-15 fields
        'mapSeed': mapSeed,
        'mapVersion': mapVersion,
        if (cleared != null) 'cleared': cleared,
        'everUsed': everUsed.toList(),
        'everWords': everWords.toList(),
        'foundSpecials': foundSpecials.toList(),
        'shrines': shrines.map((s) => s.name).toList(),
        if (shrineDays.isNotEmpty) 'shrineDays': shrineDays,
        'levelTreats': levelTreats.toList(),
        // spec-16
        'villagers': villagers.toJson(),
        // spec-17
        'tidiedLoose': tidiedLoose,
        'looseNote': looseNote,
        if (bag.isNotEmpty) 'bag': bag,
        if (keptRuns.isNotEmpty)
          'keptRuns': [
            for (final r in keptRuns) {'w': r.word, 'p': r.positions, 'a': r.across},
          ],
        // spec-18
        if (planetSlot != null)
          'planet': {
            'slot': planetSlot,
            if (migratedFrom != null) 'migratedFrom': migratedFrom,
          },
        // spec-18b
        if (starStart) 'starStart': true,
        if (starDone) 'starDone': true,
        if (bandsReached != null) 'bandsReached': bandsReached!.toList(),
        if (decor.isNotEmpty) 'decor': decorToJson(decor),
        // spec-22 E
        if (keptBuildings.isNotEmpty)
          'keptBuildings': [
            for (final r in keptBuildings) {'w': r.word, 'p': r.positions, 'a': r.across},
          ],
        if (regionsDone.isNotEmpty) 'regionsDone': regionsDone.toList(),
        if (standing case final s?) 'standing': s.toList(),
        // spec-19
        if (claimedRoads.isNotEmpty) 'claimedRoads': claimedRoads.toList(),
        if (wallSeen) 'wallSeen': true,
        if (lanternSeen) 'lanternSeen': true,
        if (landSlots.isNotEmpty) 'landSlots': landSlots.toList(),
        if (familyCleared != null) 'familyCleared': familyCleared,
        if (held.isNotEmpty) 'held': [for (final h in held) h.toJson()],
        if (joinRule) 'joinRule': true,
        if (wellAt case final at?) 'wellAt': at.millisecondsSinceEpoch,
        if (swapUses.isNotEmpty) 'swapUses': [for (final at in swapUses) at.millisecondsSinceEpoch],
        // spec-41
        if (turn != 0) 'turn': turn,
        if (homesPaid != null) 'homesPaid': homesPaid,
        if (builtChests > 0) 'builtChests': builtChests,
      };

  factory VillageSaveData.fromJson(Map<String, dynamic> json) => VillageSaveData(
        boardCells: _boardFrom(json),
        rackCells: (json['rackCells'] as List).map((e) => e as String?).toList(),
        pool: (json['pool'] as List).cast<String>(),
        dealtLetters: (json['dealtLetters'] as List).cast<String>(),
        lastCashedOutScore: json['lastCashedOutScore'] as int? ?? 0,
        reachedLandmarks:
            (json['reachedLandmarks'] as List?)?.map((e) => e as int).toSet() ?? const {},
        discoveredWords:
            (json['discoveredWords'] as List?)?.map((e) => e as String).toSet() ?? const {},
        saveVersion: json['saveVersion'] as int? ?? 1,
        // spec-15 fields — absent on v1/v2 saves; migration handles them
        mapSeed: json['mapSeed'] as int? ?? kDefaultMapSeed,
        mapVersion: json['mapVersion'] as int? ?? kDefaultMapVersion,
        cleared: json['cleared'] as String?,
        everUsed: (json['everUsed'] as List?)?.map((e) => e as int).toSet() ?? const {},
        everWords: (json['everWords'] as List?)?.map((e) => e as String).toSet() ?? const {},
        foundSpecials:
            (json['foundSpecials'] as List?)?.map((e) => e as String).toSet() ?? const {},
        shrineDays: {
          for (final e in ((json['shrineDays'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}',
        },
        shrines: (json['shrines'] as List?)
                ?.map((e) => ShrineKind.values.byName(e as String))
                .toSet() ??
            const {},
        levelTreats: (json['levelTreats'] as List?)?.map((e) => e as int).toSet() ?? const {},
        villagers: VillagerBook.fromJson(json['villagers'], harbor: (json['planet'] as Map?)?['slot'] as int? ?? 0),
        tidiedLoose: json['tidiedLoose'] as bool? ?? false,
        looseNote: json['looseNote'] as int? ?? 0,
        bag: (json['bag'] as List?)?.cast<String>() ?? const [],
        keptRuns: [
          for (final r in (json['keptRuns'] as List?) ?? const [])
            WordRun(
              (r as Map)['w'] as String,
              (r['p'] as List).cast<int>(),
              r['a'] as bool? ?? true,
            ),
        ],
        planetSlot: (json['planet'] as Map?)?['slot'] as int?,
        migratedFrom: (json['planet'] as Map?)?['migratedFrom'] as int?,
        starStart: json['starStart'] as bool? ?? false,
        starDone: json['starDone'] as bool? ?? false,
        bandsReached: (json['bandsReached'] as List?)?.map((e) => e as int).toSet(),
        keptBuildings: _runs(json['keptBuildings']),
        regionsDone: (json['regionsDone'] as List?)?.map((e) => e as int).toSet() ?? const {},
        standing: (json['standing'] as List?)?.map((e) => e as String).toSet(),
        claimedRoads: (json['claimedRoads'] as List?)?.map((e) => e as String).toSet() ?? const {},
        wallSeen: json['wallSeen'] as bool? ?? false,
        lanternSeen: json['lanternSeen'] as bool? ?? false,
        landSlots: (json['landSlots'] as List?)?.map((e) => e as int).toSet() ?? const {},
        familyCleared: json['familyCleared'] as String?,
        held: [for (final h in (json['held'] as List?) ?? const []) HeldRun.fromJson(h as Map)],
        joinRule: json['joinRule'] as bool? ?? false,
        swapUses: [
          for (final at in json['swapUses'] as List? ?? const []) DateTime.fromMillisecondsSinceEpoch(at as int),
        ],
        wellAt: switch (json['wellAt']) {
          final int at => DateTime.fromMillisecondsSinceEpoch(at),
          _ => null,
        },
        turn: json['turn'] as int? ?? 0,
        homesPaid: (json['homesPaid'] as List?)?.cast<int>(),
        builtChests: json['builtChests'] as int? ?? 0,
        decor: decorFromJson(json['decor']),
      );

  static List<WordRun> _runs(Object? raw) => [
        for (final r in (raw as List?) ?? const [])
          WordRun(
            (r as Map)['w'] as String,
            (r['p'] as List).cast<int>(),
            r['a'] as bool? ?? true,
          ),
      ];
}

/// The village's rack holds this many letters.
const int kVillageRackSize = 10;

/// The board of a save. Saves from before 2026-12-27 hold every square, empty
/// ones too (`boardCells`).
List<String?> _boardFrom(Map<String, dynamic> json) {
  final whole = json['boardCells'] as List?;
  if (whole != null) return whole.cast<String?>().toList();
  final board = List<String?>.filled(json['boardSize'] as int, null);
  (json['letters'] as Map<String, dynamic>).forEach((square, letter) => board[int.parse(square)] = letter as String);
  return board;
}

// Persists the Infinite Estate village as a single JSON blob via
// shared_preferences, matching the app's existing local-storage pattern.
class VillageSaveController {
  /// [prefix] picks whose village: by default the player holding the
  /// phone; pass another player's prefix to look at theirs.
  VillageSaveController({String? prefix}) : _key = '${prefix ?? PlayerKeys.prefix}infiniteEstateVillageSave';

  final String _key;

  Future<VillageSaveData?> load() =>
      readSaved(_key, (json) => VillageSaveData.fromJson(json as Map<String, dynamic>));

  Future<void> save(VillageSaveData data) => writeSaved(_key, data.toJson());

  /// Keeps a copy of [data] aside, before the village moves house (spec-19).
  /// Nothing in the app reads it back.
  Future<void> backUp(VillageSaveData data) => writeSaved('${_key}_beforeSlide', data.toJson());
}
