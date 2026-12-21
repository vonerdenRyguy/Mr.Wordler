import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';
import '../players/players.dart';
import '../settings/word_level.dart';

// More buildings with a word job (spec-43), once a day each, like the Garden's:
// the MILL joins two words into one (SUN + FLOWER), the DOCK ties up the boats
// whose words rhyme. Pick the three that fit; a wrong pick costs nothing.

// spec-44 a gives eight more buildings a job: spelling at the HUT, first
// sounds at the BOAT, sound-alike twins at the SHELL, sorting at the BARN, one
// and many at the HOUSE, same meanings at the LODGE, opposites at the TOWER and
// backwards words at the CAVE.

enum WordJobKind {
  mill('MILL'),
  dock('DOCK'),
  hut('HUT'),
  boat('BOAT'),
  shell('SHELL'),
  barn('BARN'),
  house('HOUSE'),
  lodge('LODGE'),
  tower('TOWER'),
  cave('CAVE');

  const WordJobKind(this.building);

  /// The building word that gives this job.
  final String building;

  /// Picks are two words ("SEA SEE"), shown as a pair.
  bool get pairs => this == shell || this == house || this == tower;
}

/// The job a building word gives, if any.
WordJobKind? jobFor(String building) {
  for (final k in WordJobKind.values) {
    if (k.building == building) return k;
  }
  return null;
}

/// "SEA SEE" -> "SEA / SEE"; other picks as they are.
String jobShown(WordJobKind kind, String pick) => kind.pairs ? pick.replaceAll(' ', ' / ') : pick;

const kWordJobCoins = 5;

/// How many right picks finish a job.
const kJobPicks = 3;

@immutable
class JobPuzzle {
  const JobPuzzle(this.base, this.right, this.wrong);
  final String base;

  /// For the Mill, pieces that join on the end of [base]; for the Dock, words
  /// that rhyme with it.
  final List<String> right, wrong;
}

/// What a right pick makes: the joined word, the word and its backwards
/// twin, or the pick itself.
String jobWord(WordJobKind kind, JobPuzzle p, String pick) => switch (kind) {
      WordJobKind.mill => p.base + pick,
      WordJobKind.cave => '$pick / ${backwards(pick)}',
      _ => jobShown(kind, pick),
    };

String backwards(String w) => w.split('').reversed.join();

/// Today's puzzle for [kind] at [level]: the same for everyone on a day.
/// [round] is how many times the job was already done today (rounds through
/// the day): each round has its own puzzle.
JobPuzzle jobPuzzleFor(WordJobKind kind, DateTime now, WordLevel level, {int round = 0}) {
  final easy = level == WordLevel.sprout;
  final list = switch (kind) {
    WordJobKind.mill => easy ? kMillEasy : kMillHard,
    WordJobKind.dock => easy ? kDockEasy : kDockHard,
    WordJobKind.hut => easy ? kHutEasy : kHutHard,
    WordJobKind.boat => easy ? kBoatEasy : kBoatHard,
    WordJobKind.shell => easy ? kShellEasy : kShellHard,
    WordJobKind.barn => easy ? kBarnEasy : kBarnHard,
    WordJobKind.house => easy ? kHouseEasy : kHouseHard,
    WordJobKind.lodge => easy ? kLodgeEasy : kLodgeHard,
    WordJobKind.tower => easy ? kTowerEasy : kTowerHard,
    WordJobKind.cave => easy ? kCaveEasy : kCaveHard,
  };
  return list[(dayNumber(now) + 3 * round) % list.length];
}

/// The picks shown: three that fit and three that don't, mixed by the day.
List<String> jobChoices(JobPuzzle p, DateTime now, {int round = 0}) {
  final day = dayNumber(now) + 5 * round;
  final right = [for (var i = 0; i < kJobPicks; i++) p.right[(day + i) % p.right.length]];
  final wrong = [for (var i = 0; i < 3 && i < p.wrong.length; i++) p.wrong[(day + i) % p.wrong.length]];
  final all = [...right, ...wrong];
  // A fixed shuffle for the day.
  for (var i = all.length - 1; i > 0; i--) {
    final j = (day * 7 + i * 13) % (i + 1);
    final t = all[i];
    all[i] = all[j];
    all[j] = t;
  }
  return all;
}

/// When each job was last finished, by kind, how many times that day, and
/// the right picks so far in its current round.
@immutable
class WordJobsData {
  const WordJobsData(
      {this.doneOn = const {}, this.day, this.picked = const {}, this.rounds = const {}, this.pickedRound = const {}});
  final Map<String, String> doneOn;

  /// The day [picked] belongs to.
  final String? day;
  final Map<String, List<String>> picked;

  /// How many times each job was done on its [doneOn] day (missing: once, as
  /// saved before rounds).
  final Map<String, int> rounds;

  /// The round [picked] belongs to, by kind (missing: 0).
  final Map<String, int> pickedRound;

  /// How many times [k] was done today.
  int roundsToday(WordJobKind k, DateTime now) => doneOn[k.name] == dailyDateKey(now) ? rounds[k.name] ?? 1 : 0;

  bool doneToday(WordJobKind k, DateTime now) => roundsToday(k, now) > 0;

  /// The right picks in today's [round] of [k] (by default the current one).
  List<String> pickedToday(WordJobKind k, DateTime now, {int? round}) {
    if (day != dailyDateKey(now)) return const [];
    if ((pickedRound[k.name] ?? 0) != (round ?? roundsToday(k, now))) return const [];
    return picked[k.name] ?? const [];
  }

  Map<String, Object> toJson() => {
        'doneOn': doneOn,
        if (day != null) 'day': day!,
        'picked': picked,
        if (rounds.isNotEmpty) 'rounds': rounds,
        if (pickedRound.isNotEmpty) 'pickedRound': pickedRound,
      };

  factory WordJobsData.fromJson(Map<String, dynamic> j) => WordJobsData(
        doneOn: {
          if (j['doneOn'] case final Map m)
            for (final e in m.entries)
              if (e.value is String) '${e.key}': e.value as String,
        },
        day: j['day'] is String ? j['day'] as String : null,
        picked: {
          if (j['picked'] case final Map m)
            for (final e in m.entries)
              if (e.value is List)
                '${e.key}': [
                  for (final w in e.value as List)
                    if (w is String) w
                ],
        },
        rounds: _ints(j['rounds']),
        pickedRound: _ints(j['pickedRound']),
      );
}

Map<String, int> _ints(Object? m) => {
      if (m is Map)
        for (final e in m.entries)
          if (e.value is int) '${e.key}': e.value as int,
    };

/// Saved per player as `wordJobsData`; null until it is read.
class WordJobsController extends StateNotifier<WordJobsData?> {
  WordJobsController() : super(null) {
    ready = _load();
  }

  final String _key = PlayerKeys.of('wordJobsData');
  late final Future<void> ready;

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (!mounted) return;
    try {
      state = raw == null ? const WordJobsData() : WordJobsData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      state = const WordJobsData();
    }
  }

  void _set(WordJobsData d) {
    state = d;
    SharedPreferences.getInstance().then((p) => p.setString(_key, jsonEncode(d.toJson())));
  }

  /// [pick] was right for today's [round] of [kind] (by default the current
  /// one).
  void pick(WordJobKind kind, String pick, DateTime now, {int? round}) {
    final d = state;
    if (d == null) return;
    final r = round ?? d.roundsToday(kind, now);
    final today = dailyDateKey(now), so = d.pickedToday(kind, now, round: r);
    if (so.contains(pick)) return;
    final sameDay = d.day == today;
    _set(WordJobsData(
      doneOn: d.doneOn,
      day: today,
      picked: {
        if (sameDay) ...d.picked,
        kind.name: [...so, pick]
      },
      rounds: d.rounds,
      pickedRound: {
        if (sameDay) ...d.pickedRound,
        kind.name: r
      },
    ));
  }

  /// Marks today's [round] of [kind] done (by default the current one). True
  /// only once a round, once all its picks are in: the caller then pays.
  bool finish(WordJobKind kind, DateTime now, {int? round}) {
    final d = state;
    if (d == null) return false;
    final r = round ?? d.roundsToday(kind, now);
    if (d.roundsToday(kind, now) != r || d.pickedToday(kind, now, round: r).length < kJobPicks) return false;
    _set(WordJobsData(
      doneOn: {...d.doneOn, kind.name: dailyDateKey(now)},
      day: d.day,
      picked: d.picked,
      rounds: {...d.rounds, kind.name: r + 1},
      pickedRound: d.pickedRound,
    ));
    return true;
  }
}

final wordJobsProvider = StateNotifierProvider<WordJobsController, WordJobsData?>((ref) {
  ref.watch(currentPlayerIdProvider);
  return WordJobsController();
});

// Checked against words.txt by test/word_jobs_test.dart. Rhymes are by sound,
// and the Dock's wrong ones often look alike (SNOW, COW) on purpose.
const kMillEasy = [
  JobPuzzle('SUN', ['FLOWER', 'SET', 'SHINE'], ['WEB', 'NET', 'RUG']),
  JobPuzzle('RAIN', ['BOW', 'COAT', 'DROP'], ['RED', 'PIG', 'MUD']),
  JobPuzzle('BED', ['ROOM', 'TIME', 'BUG'], ['FOX', 'JAM', 'VAN']),
  JobPuzzle('SNOW', ['MAN', 'BALL', 'FLAKE'], ['TOY', 'LEG', 'ICE']),
  JobPuzzle('FOOT', ['BALL', 'PRINT', 'STEP'], ['WEB', 'ZOO', 'JAM']),
  JobPuzzle('BACK', ['PACK', 'YARD', 'BONE'], ['GUM', 'TUB', 'HAT']),
  JobPuzzle('CAT', ['FISH', 'WALK', 'NAP'], ['NET', 'CAR', 'EGG']),
  JobPuzzle('DOOR', ['BELL', 'MAT', 'STEP'], ['MUD', 'FOX', 'TOY']),
  JobPuzzle('TEA', ['POT', 'CUP', 'SPOON'], ['MOP', 'MUD', 'PEN']),
  JobPuzzle('SEA', ['SHELL', 'WEED', 'SIDE'], ['TOP', 'CAT', 'VAN']),
  JobPuzzle('FIRE', ['FLY', 'MAN', 'WOOD'], ['MUD', 'TUB', 'WEB']),
  JobPuzzle('EAR', ['RING', 'PHONE', 'ACHE'], ['JAM', 'OWL', 'NUT']),
];
const kMillHard = [
  JobPuzzle('HORSE', ['SHOE', 'BACK', 'POWER', 'FLY'], ['TOP', 'PEN', 'TOY']),
  JobPuzzle('BUTTER', ['FLY', 'MILK', 'CUP'], ['TUB', 'LEG', 'LIP']),
  JobPuzzle('WATER', ['FALL', 'MELON', 'PROOF'], ['OAK', 'TOP', 'WEB']),
  JobPuzzle('BOOK', ['SHELF', 'WORM', 'CASE', 'MARK'], ['GUM', 'LEG', 'PIG']),
  JobPuzzle('TOOTH', ['BRUSH', 'PASTE', 'PICK'], ['LIP', 'TOY', 'GUM']),
  JobPuzzle('SAND', ['CASTLE', 'BOX', 'PAPER'], ['CAR', 'FOX', 'JAM']),
  JobPuzzle('SKY', ['LINE', 'SCRAPER', 'LIGHT'], ['JAM', 'OAK', 'ICE']),
  JobPuzzle('HOME', ['WORK', 'MADE', 'SICK'], ['CAT', 'RUG', 'PIG']),
  JobPuzzle('HAND', ['BAG', 'SHAKE', 'WRITING'], ['NET', 'ANT', 'TOY']),
  JobPuzzle('BLUE', ['BERRY', 'BIRD', 'PRINT'], ['FOX', 'RUG', 'MUD']),
  JobPuzzle('HONEY', ['BEE', 'COMB', 'MOON'], ['NET', 'PIG', 'CAR']),
  JobPuzzle('NIGHT', ['GOWN', 'MARE', 'TIME', 'FALL'], ['MOP', 'GUM', 'RUG']),
  JobPuzzle('PLAY', ['GROUND', 'MATE', 'HOUSE'], ['NUT', 'ANT', 'OWL']),
  JobPuzzle('FIRE', ['WORK', 'PLACE', 'FLY', 'WOOD'], ['PEN', 'ZOO', 'TOP']),
  JobPuzzle('RAIN', ['BOW', 'COAT', 'DROP', 'FALL'], ['TUB', 'HAT', 'MOP']),
  JobPuzzle('SNOW', ['BALL', 'FLAKE', 'STORM', 'MAN'], ['ICE', 'GUM', 'TOP']),
];
const kDockEasy = [
  JobPuzzle('CAT', ['HAT', 'BAT', 'MAT', 'RAT'], ['CAR', 'CUT', 'COT', 'DOG']),
  JobPuzzle('PIG', ['BIG', 'DIG', 'WIG', 'FIG'], ['PIN', 'PEG', 'PAN', 'BUG']),
  JobPuzzle('SUN', ['RUN', 'FUN', 'BUN'], ['SIT', 'SON', 'MAN']),
  JobPuzzle('HEN', ['TEN', 'PEN', 'DEN', 'MEN'], ['HAT', 'HUM', 'PIN']),
  JobPuzzle('BUG', ['RUG', 'HUG', 'MUG', 'JUG'], ['BAG', 'BIG', 'DOG']),
  JobPuzzle('TOP', ['HOP', 'MOP', 'POP', 'STOP'], ['TIP', 'TAP', 'CUP']),
  JobPuzzle('CAKE', ['LAKE', 'BAKE', 'MAKE', 'RAKE'], ['CAPE', 'CUBE', 'BIKE']),
  JobPuzzle('BED', ['RED', 'FED', 'SLED'], ['BAD', 'BEE', 'BUD']),
  JobPuzzle('KING', ['RING', 'SING', 'WING', 'SWING'], ['KIND', 'KITE', 'SUN']),
  JobPuzzle('BOAT', ['COAT', 'GOAT', 'FLOAT'], ['BOOT', 'BEAT', 'BOLT']),
];
const kDockHard = [
  JobPuzzle('BLUE', ['SHOE', 'TWO', 'ZOO', 'FLEW', 'GLUE'], ['BLUR', 'BLOW', 'SHOW', 'TOE']),
  JobPuzzle('BEAR', ['HAIR', 'CHAIR', 'PEAR', 'WHERE', 'STARE'], ['BEER', 'FEAR', 'NEAR', 'FOUR']),
  JobPuzzle('NIGHT', ['KITE', 'WHITE', 'BITE', 'LIGHT'], ['EIGHT', 'WEIGHT', 'KNIT', 'NEAT']),
  JobPuzzle('SNOW', ['GO', 'TOE', 'THROW', 'SLOW'], ['COW', 'NOW', 'HOW']),
  JobPuzzle('DOOR', ['FLOOR', 'FOUR', 'MORE', 'ROAR', 'SHORE'], ['HOUR', 'FOOD', 'DOVE', 'DEER']),
  JobPuzzle('PLANE', ['RAIN', 'TRAIN', 'CHAIN', 'LANE'], ['PLAN', 'PLANT', 'PLANET', 'PLAY']),
  JobPuzzle('TREE', ['BEE', 'SEA', 'KEY', 'FREE'], ['TRAY', 'TRUE', 'TOY', 'TRIP']),
  JobPuzzle('CAKE', ['STEAK', 'BREAK', 'SNAKE', 'LAKE'], ['BACK', 'COOK', 'CAP', 'KICK']),
  JobPuzzle('FLY', ['SKY', 'PIE', 'EYE', 'TIE', 'HIGH'], ['FLEE', 'FLOW', 'FILL']),
  JobPuzzle('CHEESE', ['PEAS', 'KEYS', 'BEES', 'PLEASE'], ['CHEST', 'CHASE', 'CHOOSE']),
  JobPuzzle('GOAT', ['BOAT', 'COAT', 'NOTE', 'WROTE'], ['GOAL', 'GATE', 'GOT', 'GOOD']),
];

// ── spec-44 a ────────────────────────────────────────────────────────────
// Every list is checked against words.txt by test/word_jobs_test.dart.

/// HUT: which are spelled right? Wrong ones are never real words.
const kHutEasy = [
  JobPuzzle('', ['FRIEND', 'SAID', 'HOUSE', 'COME'], ['FREND', 'SED', 'HOWSE']),
  JobPuzzle('', ['WHAT', 'WHEN', 'THEY', 'HAVE'], ['WUT', 'THAY', 'HAV']),
  JobPuzzle('', ['SCHOOL', 'PEOPLE', 'WATER'], ['SKOOL', 'PEEPLE', 'WOTER']),
  JobPuzzle('', ['GIRL', 'BIRD', 'SHIRT'], ['GURL', 'BURD', 'SHURT']),
  JobPuzzle('', ['NIGHT', 'LIGHT', 'RIGHT'], ['NYTE', 'LIGTH', 'RIGTH']),
  JobPuzzle('', ['YELLOW', 'PURPLE', 'ORANGE'], ['YELOW', 'PURPEL', 'ORINGE']),
  JobPuzzle('', ['BECAUSE', 'AGAIN', 'LITTLE'], ['BECOS', 'AGEN', 'LITTEL']),
  JobPuzzle('', ['DOES', 'GOES', 'SHOES'], ['DUZ', 'GOZE', 'SHOOZ']),
  JobPuzzle('', ['MOTHER', 'BROTHER', 'OTHER'], ['MUTHER', 'BRUTHER', 'UTHER']),
  JobPuzzle('', ['WHERE', 'THERE', 'WERE'], ['WAIR', 'THAIR', 'WURE']),
];
const kHutHard = [
  JobPuzzle('', ['NECESSARY', 'SEPARATE', 'DEFINITELY'], ['NECESARY', 'SEPERATE', 'DEFINATELY']),
  JobPuzzle('', ['RHYTHM', 'WEIRD', 'RECEIVE'], ['RYTHM', 'WIERD', 'RECIEVE']),
  JobPuzzle('', ['GRAMMAR', 'LIBRARY', 'COLUMN'], ['GRAMMER', 'LIBARY', 'COLUM']),
  JobPuzzle('', ['BELIEVE', 'ACHIEVE', 'THIEF'], ['BELEIVE', 'ACHEIVE', 'THEIF']),
  JobPuzzle('', ['TOMORROW', 'BEGINNING', 'DISAPPEAR'], ['TOMMOROW', 'BEGINING', 'DISSAPEAR']),
  JobPuzzle('', ['ACCOMMODATE', 'EMBARRASS', 'OCCURRED'], ['ACCOMODATE', 'EMBARASS', 'OCCURED']),
  JobPuzzle('', ['FOREIGN', 'NEIGHBOR', 'HEIGHT'], ['FORIEGN', 'NIEGHBOR', 'HIEGHT']),
  JobPuzzle('', ['CEMETERY', 'BUSINESS', 'BICYCLE'], ['CEMETARY', 'BUISNESS', 'BICYCEL']),
  JobPuzzle('', ['ENVIRONMENT', 'GOVERNMENT', 'ARGUMENT'], ['ENVIROMENT', 'GOVERMENT', 'ARGUEMENT']),
  JobPuzzle('', ['SURPRISE', 'INTERESTING', 'PROBABLY'], ['SUPRISE', 'INTRESTING', 'PROBLY']),
  JobPuzzle('', ['GUARD', 'BUILD', 'GUESS'], ['GAURD', 'BIULD', 'GESS']),
  JobPuzzle('', ['ACROSS', 'ALREADY', 'UNTIL'], ['ACCROSS', 'ALLREADY', 'UNTILL']),
];

/// BOAT: which start with the same sound as the base word? Hard ones go by
/// sound, not letter (PHONE and FISH; not KNIFE for KITE).
const kBoatEasy = [
  JobPuzzle('BOAT', ['BALL', 'BIRD', 'BUS', 'BED'], ['DOG', 'CAT', 'SUN']),
  JobPuzzle('SUN', ['SOCK', 'SEAL', 'SIX'], ['MOON', 'FISH', 'TOP']),
  JobPuzzle('MOON', ['MILK', 'MAP', 'MUD'], ['NUT', 'SUN', 'HAT']),
  JobPuzzle('FISH', ['FAN', 'FOX', 'FOUR'], ['VAN', 'PIG', 'WEB']),
  JobPuzzle('DOG', ['DUCK', 'DOLL', 'DIG'], ['PIG', 'BAT', 'TOP']),
  JobPuzzle('CAT', ['CUP', 'CAR', 'COW'], ['HAT', 'SIT', 'BAT']),
  JobPuzzle('PIG', ['PEN', 'PIE', 'PAN'], ['BIG', 'DIG', 'WIG']),
  JobPuzzle('TOP', ['TEN', 'TOY', 'TUB'], ['POT', 'HOP', 'DOT']),
  JobPuzzle('LEG', ['LAMP', 'LOG', 'LID'], ['RED', 'EGG', 'BEG']),
  JobPuzzle('HAT', ['HEN', 'HOP', 'HUG'], ['CAT', 'BAT', 'MAT']),
];
const kBoatHard = [
  JobPuzzle('PHONE', ['FISH', 'FAN', 'PHOTO', 'FOX'], ['POT', 'PEN', 'PIE']),
  JobPuzzle('KITE', ['CAT', 'CUP', 'COAT', 'KEY'], ['KNIFE', 'KNEE', 'CHEESE']),
  JobPuzzle('CITY', ['SUN', 'SEA', 'SOCK', 'SAND'], ['CAT', 'COW', 'CAKE']),
  JobPuzzle('GEM', ['JAM', 'JET', 'JUICE', 'GIANT'], ['GOAT', 'GUM', 'GIRL']),
  JobPuzzle('SHIP', ['SHOE', 'SHELL', 'SHOP', 'SUGAR'], ['SUN', 'SNAKE', 'CHIP']),
  JobPuzzle('CHAIR', ['CHEESE', 'CHIN', 'CHOP'], ['CHEF', 'SCHOOL', 'CAKE']),
  JobPuzzle('WRITE', ['RED', 'RING', 'RAIN'], ['WATER', 'WIND', 'WOLF']),
  JobPuzzle('KNEE', ['NUT', 'NEST', 'NOSE'], ['KITE', 'KING', 'KEY']),
  JobPuzzle('WHALE', ['WATER', 'WIND', 'WEB'], ['WHO', 'WHOLE', 'HAT']),
  JobPuzzle('GHOST', ['GOAT', 'GAME', 'GIFT'], ['GIANT', 'GEM', 'HOST']),
  JobPuzzle('CEREAL', ['SOUP', 'SALT', 'SEED'], ['CORN', 'CAKE', 'CHEESE']),
];

/// SHELL: which pairs sound the same?
const kShellEasy = [
  JobPuzzle('', ['SEA SEE', 'TWO TOO', 'BEE BE'], ['SEA SAY', 'TOO TOE', 'BEE BED']),
  JobPuzzle('', ['NIGHT KNIGHT', 'SUN SON', 'FLOUR FLOWER'], ['NIGHT NEAT', 'SUN SAD', 'FLOOR FLOWER']),
  JobPuzzle('', ['BLUE BLEW', 'NO KNOW', 'RIGHT WRITE'], ['BLUE BLUR', 'NO NOW', 'RIGHT RATE']),
  JobPuzzle('', ['HEAR HERE', 'DEAR DEER', 'PAIR PEAR'], ['HEAR HAIR', 'DEAR DOOR', 'PAIR POUR']),
  JobPuzzle('', ['MEET MEAT', 'ONE WON', 'ATE EIGHT'], ['MEET MAT', 'ONE OWN', 'ATE ART']),
  JobPuzzle('', ['TAIL TALE', 'ROAD RODE', 'MAIL MALE'], ['TAIL TOOL', 'ROAD READ', 'MAIL MILL']),
  JobPuzzle('', ['WEEK WEAK', 'HOLE WHOLE', 'KNOT NOT'], ['WEEK WOKE', 'HOLE HALL', 'KNOT NUT']),
  JobPuzzle('', ['BEAR BARE', 'FOR FOUR', 'SAIL SALE'], ['BEAR BEER', 'FOR FUR', 'SAIL SOIL']),
];
const kShellHard = [
  JobPuzzle('', ['THEIR THERE', 'PEAK PEEK', 'FLOUR FLOWER'], ['THEIR THREE', 'PEAK PECK', 'FLOWER FLOW']),
  JobPuzzle('', ['PRINCIPAL PRINCIPLE', 'STATIONARY STATIONERY', 'COMPLEMENT COMPLIMENT'],
      ['PRINCIPAL PRINCESS', 'STATIONARY STATION', 'COMPLEMENT COMPLETE']),
  JobPuzzle('', ['CEREAL SERIAL', 'KNEAD NEED', 'WAIST WASTE'], ['CEREAL CELLAR', 'KNEAD KNEEL', 'WAIST WRIST']),
  JobPuzzle('', ['BREAK BRAKE', 'STEAL STEEL', 'PIECE PEACE'], ['BREAK BREAD', 'STEAL STALE', 'PIECE PRICE']),
  JobPuzzle(
      '', ['WEATHER WHETHER', 'ALOUD ALLOWED', 'MISSED MIST'], ['WEATHER WETTER', 'ALOUD ALONE', 'MISSED MISTER']),
  JobPuzzle('', ['HORSE HOARSE', 'BOARD BORED', 'CHEWS CHOOSE'], ['HORSE HOUSE', 'BOARD BEARD', 'CHEWS CHEESE']),
  JobPuzzle('', ['ISLE AISLE', 'ROLE ROLL', 'SOLE SOUL'], ['ISLE ISLAND', 'ROLE RULE', 'SOLE SOIL']),
  JobPuzzle('', ['GROWN GROAN', 'SIGHT SITE', 'RAIN REIGN'], ['GROWN GREEN', 'SIGHT SIGN', 'RAIN RUIN']),
];

/// BARN: which three are a kind of [base]?
const kBarnEasy = [
  JobPuzzle('ANIMAL', ['COW', 'PIG', 'HEN', 'GOAT'], ['CAR', 'BOX', 'CUP']),
  JobPuzzle('FRUIT', ['APPLE', 'PEAR', 'PLUM', 'GRAPE'], ['BREAD', 'CHAIR', 'SOCK']),
  JobPuzzle('COLOR', ['RED', 'BLUE', 'GREEN', 'PINK'], ['DOG', 'SIX', 'HAT']),
  JobPuzzle('TOY', ['BALL', 'DOLL', 'KITE'], ['SOUP', 'ROCK', 'NOSE']),
  JobPuzzle('FOOD', ['BREAD', 'SOUP', 'CAKE', 'EGG'], ['SHOE', 'BED', 'VAN']),
  JobPuzzle('BIRD', ['OWL', 'DUCK', 'HEN', 'CROW'], ['FROG', 'CAT', 'BEE']),
  JobPuzzle('NUMBER', ['ONE', 'SIX', 'TEN', 'TWO'], ['RED', 'CAT', 'BIG']),
  JobPuzzle('DRINK', ['MILK', 'JUICE', 'WATER', 'TEA'], ['BREAD', 'SPOON', 'SAND']),
];
const kBarnHard = [
  JobPuzzle('TOOL', ['SAW', 'RAKE', 'HAMMER', 'DRILL'], ['ONION', 'VIOLIN', 'CARPET']),
  JobPuzzle('INSECT', ['ANT', 'BEETLE', 'MOTH', 'WASP'], ['SPIDER', 'WORM', 'SNAIL']),
  JobPuzzle('MAMMAL', ['WHALE', 'BAT', 'DOLPHIN', 'HORSE'], ['SHARK', 'PENGUIN', 'FROG']),
  JobPuzzle('VEGETABLE', ['CARROT', 'ONION', 'PEA', 'CABBAGE'], ['APPLE', 'CHERRY', 'BANANA']),
  JobPuzzle('TREE', ['OAK', 'PINE', 'MAPLE', 'BIRCH'], ['TULIP', 'DAISY', 'CACTUS']),
  JobPuzzle('METAL', ['IRON', 'GOLD', 'COPPER', 'SILVER'], ['WOOD', 'GLASS', 'STONE']),
  JobPuzzle('INSTRUMENT', ['VIOLIN', 'DRUM', 'FLUTE', 'PIANO'], ['HAMMER', 'LADDER', 'BASKET']),
  JobPuzzle('SHAPE', ['CIRCLE', 'SQUARE', 'TRIANGLE', 'OVAL'], ['ORANGE', 'PILLOW', 'CANDLE']),
  JobPuzzle('REPTILE', ['SNAKE', 'LIZARD', 'TURTLE', 'CROCODILE'], ['FROG', 'SALMON', 'EAGLE']),
  JobPuzzle('WEATHER', ['RAIN', 'SNOW', 'FOG', 'WIND'], ['ROCK', 'SAND', 'TREE']),
];

/// HOUSE: one and many, "MOUSE MICE". The wrong "many" is never a real word.
const kHouseEasy = [
  JobPuzzle('', ['DOG DOGS', 'BOX BOXES', 'DISH DISHES', 'CAT CATS'], ['BOX BOXS', 'DISH DISHS', 'FOX FOXS']),
  JobPuzzle('', ['FOX FOXES', 'BUS BUSES', 'HAT HATS', 'CUP CUPS'], ['CUP CUPES', 'BED BEDES', 'FOX FOXS']),
  JobPuzzle('', ['MOUSE MICE', 'FOOT FEET', 'MAN MEN'], ['MOUSE MEECE', 'FOOT FEETS', 'MAN MENS']),
  JobPuzzle('', ['TOOTH TEETH', 'CHILD CHILDREN', 'WOMAN WOMEN'], ['TOOTH TOOTHS', 'CHILD CHILDS', 'WOMAN WOMANS']),
  JobPuzzle('', ['BABY BABIES', 'LADY LADIES', 'PONY PONIES'], ['BABY BABYS', 'LADY LADYS', 'PONY PONYS']),
  JobPuzzle('', ['SHEEP SHEEP', 'FISH FISH', 'DEER DEER'], ['SHEEP SHEEPS', 'DEER DEERS', 'MOOSE MEESE']),
  JobPuzzle('', ['WATCH WATCHES', 'BRUSH BRUSHES', 'PEN PENS'], ['WATCH WATCHS', 'BRUSH BRUSHS', 'PEN PENES']),
];
const kHouseHard = [
  JobPuzzle('', ['GOOSE GEESE', 'OX OXEN', 'LOUSE LICE'], ['GOOSE GEESES', 'OX OXES', 'MOOSE MEESE']),
  JobPuzzle('', ['LEAF LEAVES', 'WOLF WOLVES', 'KNIFE KNIVES'], ['THIEF THIEFS', 'SHELF SHELFS', 'HALF HALFS']),
  JobPuzzle('', ['CACTUS CACTI', 'FUNGUS FUNGI', 'NUCLEUS NUCLEI'], ['FUNGUS FUNGUSS', 'CIRCUS CIRCI', 'BONUS BONI']),
  JobPuzzle('', ['CRISIS CRISES', 'ANALYSIS ANALYSES', 'THESIS THESES'],
      ['CRISIS CRISISES', 'OASIS OASISES', 'BASIS BASISES']),
  JobPuzzle(
      '', ['POTATO POTATOES', 'HERO HEROES', 'TOMATO TOMATOES'], ['POTATO POTATOS', 'ECHO ECHOS', 'TOMATO TOMATOS']),
  JobPuzzle('', ['PHENOMENON PHENOMENA', 'CRITERION CRITERIA', 'CHILD CHILDREN'],
      ['PHENOMENON PHENOMENAS', 'CRITERION CRITERIONS', 'CHILD CHILDS']),
  JobPuzzle('', ['MOUSE MICE', 'PERSON PEOPLE', 'DIE DICE'], ['PERSON PERSONES', 'MOUSE MOUSEN', 'DIE DIEZ']),
  JobPuzzle('', ['SALMON SALMON', 'AIRCRAFT AIRCRAFT', 'SERIES SERIES'],
      ['AIRCRAFT AIRCRAFTS', 'SERIES SERIESES', 'SPECIES SPECIESES']),
];

/// LODGE: which mean about the same as [base]?
const kLodgeEasy = [
  JobPuzzle('BIG', ['HUGE', 'LARGE', 'GIANT'], ['TINY', 'SMALL', 'RED']),
  JobPuzzle('HAPPY', ['GLAD', 'JOLLY', 'CHEERFUL'], ['SAD', 'CROSS', 'COLD']),
  JobPuzzle('SMALL', ['TINY', 'LITTLE', 'MINI'], ['HUGE', 'TALL', 'LONG']),
  JobPuzzle('FAST', ['QUICK', 'SPEEDY', 'RAPID'], ['SLOW', 'LATE', 'SOFT']),
  JobPuzzle('SAD', ['UNHAPPY', 'GLUM', 'BLUE'], ['GLAD', 'SUNNY', 'LOUD']),
  JobPuzzle('COLD', ['CHILLY', 'ICY', 'FROSTY'], ['HOT', 'WARM', 'SUNNY']),
  JobPuzzle('SHOUT', ['YELL', 'SCREAM', 'CALL'], ['WHISPER', 'SIT', 'NAP']),
  JobPuzzle('LOOK', ['SEE', 'WATCH', 'STARE'], ['HEAR', 'SMELL', 'JUMP']),
  JobPuzzle('JUMP', ['HOP', 'LEAP', 'BOUNCE'], ['SIT', 'CRAWL', 'SLEEP']),
  JobPuzzle('PRETTY', ['LOVELY', 'BEAUTIFUL', 'CUTE'], ['UGLY', 'MESSY', 'DULL']),
];
const kLodgeHard = [
  JobPuzzle('BIG', ['ENORMOUS', 'VAST', 'IMMENSE', 'MASSIVE'], ['PETITE', 'MINUTE', 'NARROW']),
  JobPuzzle('BRAVE', ['BOLD', 'FEARLESS', 'DARING', 'HEROIC'], ['TIMID', 'COWARDLY', 'NERVOUS']),
  JobPuzzle('ANGRY', ['FURIOUS', 'CROSS', 'IRATE', 'LIVID'], ['CALM', 'CONTENT', 'SERENE']),
  JobPuzzle('SMART', ['CLEVER', 'BRIGHT', 'BRILLIANT', 'WISE'], ['FOOLISH', 'DIM', 'CLUMSY']),
  JobPuzzle('TIRED', ['WEARY', 'SLEEPY', 'EXHAUSTED', 'DROWSY'], ['ALERT', 'LIVELY', 'AWAKE']),
  JobPuzzle('OLD', ['ANCIENT', 'AGED', 'ELDERLY'], ['MODERN', 'YOUTHFUL', 'RECENT']),
  JobPuzzle('FUNNY', ['HILARIOUS', 'COMICAL', 'AMUSING'], ['SERIOUS', 'SOLEMN', 'GLOOMY']),
  JobPuzzle('WALK', ['STROLL', 'WANDER', 'AMBLE', 'STRIDE'], ['SPRINT', 'DASH', 'GALLOP']),
  JobPuzzle('STRANGE', ['ODD', 'PECULIAR', 'WEIRD', 'CURIOUS'], ['NORMAL', 'USUAL', 'ORDINARY']),
  JobPuzzle('KIND', ['GENTLE', 'CARING', 'FRIENDLY', 'GENEROUS'], ['CRUEL', 'RUDE', 'MEAN']),
];

/// TOWER: which pairs are opposites? The wrong pairs go together but aren't
/// opposites (HOT and WARM).
const kTowerEasy = [
  JobPuzzle('', ['HOT COLD', 'UP DOWN', 'BIG SMALL'], ['HOT WARM', 'UP TOP', 'BIG HUGE']),
  JobPuzzle('', ['DAY NIGHT', 'FAST SLOW', 'OPEN SHUT'], ['DAY SUN', 'FAST QUICK', 'OPEN DOOR']),
  JobPuzzle('', ['HAPPY SAD', 'WET DRY', 'IN OUT'], ['HAPPY GLAD', 'WET RAIN', 'IN INTO']),
  JobPuzzle('', ['YES NO', 'OLD NEW', 'LOUD QUIET'], ['YES SURE', 'OLD GRAY', 'LOUD NOISY']),
  JobPuzzle('', ['TOP BOTTOM', 'FULL EMPTY', 'LEFT RIGHT'], ['TOP UP', 'FULL FAT', 'LEFT LEG']),
  JobPuzzle('', ['SOFT HARD', 'LIGHT DARK', 'GIVE TAKE'], ['SOFT FLUFFY', 'LIGHT LAMP', 'GIVE GIFT']),
  JobPuzzle('', ['PUSH PULL', 'BEFORE AFTER', 'NEAR FAR'], ['PUSH SHOVE', 'BEFORE FIRST', 'NEAR NEXT']),
  JobPuzzle('', ['TALL SHORT', 'CLEAN DIRTY', 'WIN LOSE'], ['TALL HIGH', 'CLEAN WASH', 'WIN PRIZE']),
];
const kTowerHard = [
  JobPuzzle('', ['ANCIENT MODERN', 'ACCEPT REFUSE', 'ARRIVE DEPART'], ['ANCIENT OLD', 'ACCEPT AGREE', 'ARRIVE REACH']),
  JobPuzzle(
      '', ['VICTORY DEFEAT', 'GENEROUS SELFISH', 'EXPAND SHRINK'], ['VICTORY TRIUMPH', 'GENEROUS KIND', 'EXPAND GROW']),
  JobPuzzle(
      '', ['MAXIMUM MINIMUM', 'ASCEND DESCEND', 'ABSENT PRESENT'], ['MAXIMUM MOST', 'ASCEND CLIMB', 'ABSENT AWAY']),
  JobPuzzle('', ['BRAVE COWARDLY', 'ROUGH SMOOTH', 'ENTRANCE EXIT'], ['BRAVE BOLD', 'ROUGH BUMPY', 'ENTRANCE DOOR']),
  JobPuzzle('', ['FREEZE MELT', 'ARTIFICIAL NATURAL', 'PERMANENT TEMPORARY'],
      ['FREEZE CHILL', 'ARTIFICIAL FAKE', 'PERMANENT LASTING']),
  JobPuzzle('', ['SHALLOW DEEP', 'HUMBLE PROUD', 'SCARCE PLENTIFUL'], ['SHALLOW THIN', 'HUMBLE MODEST', 'SCARCE RARE']),
  JobPuzzle('', ['INCREASE DECREASE', 'FRAGILE STURDY', 'VACANT OCCUPIED'],
      ['INCREASE RISE', 'FRAGILE DELICATE', 'VACANT EMPTY']),
  JobPuzzle('', ['EXPENSIVE CHEAP', 'PATIENT IMPATIENT', 'COMEDY TRAGEDY'],
      ['EXPENSIVE COSTLY', 'PATIENT CALM', 'COMEDY JOKE']),
];

/// CAVE: which make a word backwards (STOP, POTS)? Some read the same both
/// ways (MOM). The wrong ones never do.
const kCaveEasy = [
  JobPuzzle('', ['STOP', 'TEN', 'WAS', 'POT'], ['CAT', 'FOX', 'SUN']),
  JobPuzzle('', ['SAW', 'TOP', 'NOW', 'PAN'], ['HAT', 'JUG', 'FISH']),
  JobPuzzle('', ['MOM', 'DAD', 'POP', 'TOOT'], ['CUP', 'MAP', 'HEN']),
  JobPuzzle('', ['NET', 'TUB', 'PAL', 'BAT'], ['PIG', 'HEN', 'BOX']),
  JobPuzzle('', ['RAT', 'WON', 'TIP', 'NIP'], ['JAM', 'EGG', 'CAKE']),
  JobPuzzle('', ['KEEP', 'TRAP', 'SPOT', 'PART'], ['BIRD', 'FROG', 'TREE']),
  JobPuzzle('', ['STAR', 'DRAW', 'BUD'], ['MOON', 'SOCK', 'BELL']),
  JobPuzzle('', ['PETS', 'TIPS', 'WOLF'], ['BALL', 'COAT', 'DUCK']),
];
const kCaveHard = [
  JobPuzzle('', ['STRESSED', 'REWARD', 'DIAPER'], ['PLANET', 'GARDEN', 'MIRROR']),
  JobPuzzle('', ['LEVEL', 'NOON', 'KAYAK'], ['RIVER', 'CANOE', 'PADDLE']),
  JobPuzzle('', ['SPOOL', 'STRAW', 'KNITS', 'PARTS'], ['CASTLE', 'TOWER', 'BRIDGE']),
  JobPuzzle('', ['DENIM', 'GULP', 'DOOM', 'SMART'], ['PILLOW', 'BLANKET', 'CARPET']),
  JobPuzzle('', ['MADAM', 'REFER', 'CIVIC', 'RADAR'], ['MOTHER', 'FATHER', 'SISTER']),
  JobPuzzle('', ['KEELS', 'SPOTS', 'LIAR', 'SNIPS'], ['ORANGE', 'BANANA', 'LEMON']),
  JobPuzzle('', ['DRAWER', 'DESSERTS', 'REPAID'], ['WINDOW', 'TABLE', 'PENCIL']),
];
