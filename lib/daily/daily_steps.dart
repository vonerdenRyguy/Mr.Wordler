import '../settings/word_level.dart';

// The Daily's steps: each word level has its own staircase, Easy to
// Expert. More letters is harder and pays a little more.
//
// THE NUMBERS TO TUNE ARE ALL IN kDailySteps BELOW. Try them without
// changing anything with the test page (--dart-define=DAILY_TEST=true).

enum DailyStep { easy, medium, hard, expert }

/// How one clue helps.
enum ClueKind { firstLetter, lastLetter, secondLetter, meaning, wholeWord }

/// What one round is made of.
class DailyRules {
  const DailyRules({
    required this.letters,
    required this.boardSize,
    this.clues = _threeClues,
    this.leftoverAllowed = 0,
    this.seconds = 0,
  });

  /// Letters dealt, all at once (no pool, no Swap).
  final int letters;

  /// The board is boardSize x boardSize.
  final int boardSize;

  /// The clue ladder, in order. Empty = no limit, each clue shows the next
  /// letter of the hidden word, and spelling that word ends the round.
  final List<ClueKind> clues;

  /// A round may finish with this many letters still in the rack.
  final int leftoverAllowed;

  /// The countdown. 0 = no clock.
  final int seconds;

  Duration? get limit => seconds == 0 ? null : Duration(seconds: seconds);
  bool get unlimitedClues => clues.isEmpty;
  bool get finishOnSecretWord => unlimitedClues;

  /// "16 letters, 3 minutes".
  String get line => '$letters letters, ${clockText(seconds)}';
}

/// "no clock", "3 minutes", "2:30".
String clockText(int seconds) {
  if (seconds == 0) return 'no clock';
  if (seconds % 60 != 0) return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  return seconds == 60 ? '1 minute' : '${seconds ~/ 60} minutes';
}

const _threeClues = [ClueKind.firstLetter, ClueKind.meaning, ClueKind.wholeWord];
const _fiveClues = [
  ClueKind.firstLetter,
  ClueKind.lastLetter,
  ClueKind.meaning,
  ClueKind.secondLetter,
  ClueKind.wholeWord,
];

/// Easy, Medium, Hard, Expert for each word level. Medium is the puzzle each
/// level had before there were steps, and where everyone starts.
const Map<WordLevel, List<DailyRules>> kDailySteps = {
  // Find the hidden word: more letters hide it better. Never a clock.
  WordLevel.sprout: [
    DailyRules(letters: 6, boardSize: 6, clues: [], leftoverAllowed: 6),
    DailyRules(letters: 8, boardSize: 6, clues: [], leftoverAllowed: 8),
    DailyRules(letters: 10, boardSize: 6, clues: [], leftoverAllowed: 10),
    DailyRules(letters: 12, boardSize: 6, clues: [], leftoverAllowed: 12),
  ],
  // More letters, then fewer left over. Never a clock.
  WordLevel.explorer: [
    DailyRules(letters: 10, boardSize: 8, clues: _fiveClues, leftoverAllowed: 2),
    DailyRules(letters: 12, boardSize: 8, clues: _fiveClues, leftoverAllowed: 2),
    DailyRules(letters: 14, boardSize: 10, clues: _fiveClues, leftoverAllowed: 1),
    DailyRules(letters: 16, boardSize: 10, clues: _fiveClues),
  ],
  // Every letter, against the clock from Medium up.
  WordLevel.wordsmith: [
    DailyRules(letters: 12, boardSize: 10),
    DailyRules(letters: 16, boardSize: 10, seconds: 180),
    DailyRules(letters: 20, boardSize: 10, seconds: 240),
    DailyRules(letters: 24, boardSize: 10, seconds: 300),
  ],
};

/// Extra coins for finishing on each step, on top of the secret word's.
const kStepCoins = [0, 5, 10, 15];

/// Wins on a step that open the next one. They need not be in a row.
const kWinsToOpen = 3;

DailyRules dailyRulesFor(WordLevel level, DailyStep step) => kDailySteps[level]![step.index];

extension DailyStepDetails on DailyStep {
  String get label => const ['Easy', 'Medium', 'Hard', 'Expert'][index];
  int get coins => kStepCoins[index];
  DailyStep? get next => this == DailyStep.expert ? null : DailyStep.values[index + 1];
  DailyStep? get lower => this == DailyStep.easy ? null : DailyStep.values[index - 1];
}

/// One word level's staircase for one player: the step they stand on and
/// their wins on each. Nothing here ever goes down.
class StepProgress {
  const StepProgress({this.at = DailyStep.medium, this.wins = const [0, 0, 0, 0]});

  final DailyStep at;
  final List<int> wins;

  /// Easy and Medium are open from the start; each later step opens with
  /// [kWinsToOpen] wins on the one before.
  bool isOpen(DailyStep step) => step.index <= DailyStep.medium.index || wins[step.index - 1] >= kWinsToOpen;

  /// The locked step that wins on [step] are opening, or null.
  DailyStep? opening(DailyStep step) {
    final next = step.next;
    return next == null || isOpen(next) ? null : next;
  }

  StepProgress moveTo(DailyStep step) => isOpen(step) ? StepProgress(at: step, wins: wins) : this;

  StepProgress addWin(DailyStep step) =>
      StepProgress(at: at, wins: [for (int i = 0; i < 4; i++) wins[i] + (i == step.index ? 1 : 0)]);

  Map<String, dynamic> toJson() => {'at': at.name, 'wins': wins};

  factory StepProgress.fromJson(Map<String, dynamic> json) {
    final saved = [for (final w in json['wins'] as List? ?? const []) w is int && w > 0 ? w : 0];
    final progress = StepProgress(wins: [for (int i = 0; i < 4; i++) i < saved.length ? saved[i] : 0]);
    final at = DailyStep.values.where((s) => s.name == json['at']).firstOrNull;
    return at == null ? progress : progress.moveTo(at);
  }
}
