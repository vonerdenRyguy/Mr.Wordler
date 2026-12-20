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

enum WordJobKind { mill, dock }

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

/// What a right pick makes: the joined word, or the rhyme itself.
String jobWord(WordJobKind kind, JobPuzzle p, String pick) => kind == WordJobKind.mill ? p.base + pick : pick;

/// Today's puzzle for [kind] at [level]: the same for everyone on a day.
JobPuzzle jobPuzzleFor(WordJobKind kind, DateTime now, WordLevel level) {
  final easy = level == WordLevel.sprout;
  final list = switch (kind) {
    WordJobKind.mill => easy ? kMillEasy : kMillHard,
    WordJobKind.dock => easy ? kDockEasy : kDockHard,
  };
  return list[dayNumber(now) % list.length];
}

/// The picks shown: three that fit and three that don't, mixed by the day.
List<String> jobChoices(JobPuzzle p, DateTime now) {
  final day = dayNumber(now);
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

/// When each job was last finished, by kind, and today's right picks so far.
@immutable
class WordJobsData {
  const WordJobsData({this.doneOn = const {}, this.day, this.picked = const {}});
  final Map<String, String> doneOn;

  /// The day [picked] belongs to.
  final String? day;
  final Map<String, List<String>> picked;

  bool doneToday(WordJobKind k, DateTime now) => doneOn[k.name] == dailyDateKey(now);
  List<String> pickedToday(WordJobKind k, DateTime now) =>
      day == dailyDateKey(now) ? picked[k.name] ?? const [] : const [];

  Map<String, Object> toJson() => {'doneOn': doneOn, if (day != null) 'day': day!, 'picked': picked};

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
      );
}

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

  /// [pick] was right for today's [kind].
  void pick(WordJobKind kind, String pick, DateTime now) {
    final d = state;
    if (d == null) return;
    final today = dailyDateKey(now), so = d.pickedToday(kind, now);
    if (so.contains(pick)) return;
    _set(WordJobsData(
      doneOn: d.doneOn,
      day: today,
      picked: {
        if (d.day == today) ...d.picked,
        kind.name: [...so, pick]
      },
    ));
  }

  /// Marks today's [kind] done. True only the first time, once all picks are
  /// in: the caller then pays.
  bool finish(WordJobKind kind, DateTime now) {
    final d = state;
    if (d == null || d.doneToday(kind, now) || d.pickedToday(kind, now).length < kJobPicks) return false;
    _set(WordJobsData(doneOn: {...d.doneOn, kind.name: dailyDateKey(now)}, day: d.day, picked: d.picked));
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
