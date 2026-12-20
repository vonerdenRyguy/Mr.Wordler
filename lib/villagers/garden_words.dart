import '../settings/word_level.dart';

// The Garden's plants (spec-42): a word, and the pieces that grow it into new
// ones. Every grown word is in the app's word list with a meaning, and every
// piece that doesn't fit makes something that is no word at all (both checked
// in garden_job_test.dart).

/// A piece to add to a plant: before it or after it.
class GardenPiece {
  const GardenPiece(this.text, {this.before = false});
  final String text;
  final bool before;

  @override
  bool operator ==(Object other) => other is GardenPiece && other.text == text && other.before == before;
  @override
  int get hashCode => Object.hash(text, before);
}

class GardenPlant {
  const GardenPlant(this.word, this.grows, this.duds, {this.stem, this.root});

  /// What was planted: PLAY.
  final String word;

  /// What the pieces are added to, when that isn't all of [word] (the AT of
  /// CAT).
  final String? stem;

  /// What an old root means ("carry" for PORT).
  final String? root;

  /// The pieces that fit, and what each grows.
  final Map<GardenPiece, String> grows;

  /// The pieces that don't.
  final List<GardenPiece> duds;

  String get base => stem ?? word;

  /// Every piece, mixed up, the same way each time.
  List<GardenPiece> get pieces => [...grows.keys, ...duds]
    ..sort((a, b) => _mix(a).compareTo(_mix(b)));

  int _mix(GardenPiece p) => '$word${p.text}'.codeUnits.fold(7, (a, b) => (a * 131 + b * 17) % 1009);

  /// What adding [p] spells, word or not.
  String joined(GardenPiece p) => grows[p] ?? (p.before ? '${p.text}$base' : '$base${p.text}');

  GardenPiece? pieceFor(String grown) {
    for (final e in grows.entries) {
      if (e.value == grown) return e.key;
    }
    return null;
  }
}

GardenPiece _p(String s) => s.endsWith('-')
    ? GardenPiece(s.substring(0, s.length - 1), before: true)
    : GardenPiece(s.substring(1));

/// `-ER` goes after the word and `RE-` before it; `-LY=HAPPILY` when the
/// spelling changes.
GardenPlant _plant(String word, String grows, String duds, {String? stem, String? root}) {
  final base = stem ?? word, map = <GardenPiece, String>{};
  for (final g in grows.split(' ')) {
    final [piece, ...into] = g.split('=');
    final p = _p(piece);
    map[p] = into.isNotEmpty ? into.first : (p.before ? '${p.text}$base' : '$base${p.text}');
  }
  return GardenPlant(word, map, [for (final d in duds.split(' ')) _p(d)], stem: stem, root: root);
}

final Map<WordLevel, List<GardenPlant>> kGardenPlants = {
  WordLevel.sprout: [
    _plant('CAT', 'H- B- M-', 'Z- K-', stem: 'AT'),
    _plant('DOG', 'L- F- J-', 'Z- K-', stem: 'OG'),
    _plant('PIG', 'B- W- D-', 'K- S-', stem: 'IG'),
    _plant('BUG', 'H- M- R-', 'Z- S-', stem: 'UG'),
    _plant('HEN', 'P- T- D-', 'Z- S-', stem: 'EN'),
    _plant('BALL', 'T- W- F-', 'Z- K-', stem: 'ALL'),
    _plant('CAN', 'F- V- P-', 'Z- H-', stem: 'AN'),
    _plant('NET', 'P- J- W-', 'K- Z-', stem: 'ET'),
    _plant('CAKE', 'L- R- W-', 'Z- P-', stem: 'AKE'),
    _plant('MAP', 'C- N- T-', 'B- W-', stem: 'AP'),
    _plant('HOP', 'T- M- P-', 'Z- N-', stem: 'OP'),
    _plant('PIN', 'W- F- B-', 'Z- M-', stem: 'IN'),
    _plant('BELL', 'W- Y- T-', 'Z- M-', stem: 'ELL'),
    _plant('DAY', 'H- S- M-', 'K- Z-', stem: 'AY'),
  ],
  WordLevel.explorer: [
    _plant('PLAY', 'RE- -ER -FUL', '-NESS UN-'),
    _plant('HELP', '-ER -FUL -LESS', '-NESS RE-'),
    _plant('KIND', 'UN- -NESS -LY', '-FUL RE-'),
    _plant('PAINT', 'RE- -ER -ING', '-FUL -NESS'),
    _plant('SLEEP', '-ER -LESS -Y', '-FUL UN-'),
    _plant('COLOR', '-FUL -LESS -ING', '-NESS UN-'),
    _plant('SOFT', '-ER -NESS -LY', '-FUL UN-'),
    _plant('BUILD', 'RE- -ER -ING', '-FUL -NESS'),
    _plant('LOCK', 'UN- -ER -ING', '-FUL -NESS'),
    _plant('READ', '-ER -ABLE RE-', '-NESS -FUL'),
    _plant('FEAR', '-FUL -LESS -ING', '-NESS UN-'),
    _plant('LOAD', 'RE- UN- -ER', '-FUL -NESS'),
    _plant('DARK', '-ER -NESS -EN', '-FUL UN-'),
    _plant('TEACH', '-ER -ING -ABLE', '-FUL -NESS'),
    _plant('REST', '-FUL -LESS -ING', '-NESS -LY'),
    _plant('CLEAN', '-ER -ING -LY', '-FUL -LESS'),
  ],
  // Spelling changes and old roots, in turn.
  WordLevel.wordsmith: [
    _plant('HAPPY', 'UN- -LY=HAPPILY -NESS=HAPPINESS', '-FUL RE-'),
    _plant('PORT', 'EX- TRANS- -ABLE', 'UN- -NESS', root: 'carry'),
    _plant('MAKE', 'RE- -ER=MAKER -ING=MAKING', '-FUL -NESS'),
    _plant('SPECT', 'IN- RE- PRO-', 'UN- TRANS-', root: 'look'),
    _plant('RUN', 'RE- -ER=RUNNER -ING=RUNNING', '-FUL -NESS'),
    _plant('RUPT', 'INTER- DIS- BANK-', 'UN- TELE-', root: 'break'),
    _plant('LAZY', '-ER=LAZIER -NESS=LAZINESS -LY=LAZILY', '-FUL RE-'),
    _plant('STRUCT', 'IN- CON- -URE', 'UN- TELE-', root: 'build'),
    _plant('CARE', '-FUL -LESS -ING=CARING', '-NESS -LY'),
    _plant('GRAPH', 'AUTO- PARA- TELE-', 'UN- DIS-', root: 'write'),
    _plant('LUCKY', 'UN- -ER=LUCKIER -LY=LUCKILY', '-FUL RE-'),
    _plant('TRACT', 'EX- SUB- DIS-', 'UN- TELE-', root: 'pull'),
    _plant('WRITE', 'RE- -ER=WRITER -ING=WRITING', '-FUL -NESS'),
    _plant('SCRIPT', 'MANU- SUB- -URE', 'UN- TELE-', root: 'write'),
    _plant('TIDY', 'UN- -ER=TIDIER -NESS=TIDINESS', '-FUL -MENT'),
    _plant('CYCLE', 'BI- RE- -IST=CYCLIST', 'UN- TELE-', root: 'wheel'),
    _plant('STOP', '-ER=STOPPER -ING=STOPPING -ED=STOPPED', '-FUL -NESS'),
    _plant('PRESS', 'IM- DE- -URE', 'UN- TELE-', root: 'push'),
    _plant('EASY', 'UN- -ER=EASIER -LY=EASILY', '-FUL -MENT'),
    _plant('DICT', 'PRE- -ION -ATE', 'UN- TELE-', root: 'say'),
    _plant('MOVE', 'RE- -MENT -ING=MOVING', '-FUL -NESS'),
    _plant('SCOPE', 'TELE- MICRO- PERI-', 'UN- DIS-', root: 'look at'),
    _plant('HEAVY', '-ER=HEAVIER -NESS=HEAVINESS -LY=HEAVILY', '-FUL RE-'),
    _plant('JECT', 'RE- IN- PRO-', 'UN- TELE-', root: 'throw'),
    _plant('AGREE', 'DIS- -MENT -ABLE', '-NESS -FUL'),
    _plant('FORM', 'TRANS- UNI- RE-', 'TELE- -NESS', root: 'shape'),
    _plant('FUNNY', 'UN- -ER=FUNNIER -LY=FUNNILY', '-FUL RE-'),
    _plant('PHONE', 'TELE- MICRO- HEAD-', 'UN- DIS-', root: 'sound'),
    _plant('USE', 'MIS- -FUL -ABLE=USABLE', '-NESS -LY'),
    _plant('COZY', '-ER=COZIER -NESS=COZINESS -LY=COZILY', '-FUL -MENT'),
  ],
};

GardenPlant? gardenPlantOf(String word) {
  for (final list in kGardenPlants.values) {
    for (final p in list) {
      if (p.word == word) return p;
    }
  }
  return null;
}

/// What a piece means and a word that has it, for when it didn't fit.
const kPieceMeans = <String, (String, String)>{
  'RE-': ('again', 'REPLAY'),
  'UN-': ('not', 'UNHAPPY'),
  'DIS-': ('not, or apart', 'DISAGREE'),
  'TRANS-': ('across', 'TRANSPORT'),
  'TELE-': ('far away', 'TELEPHONE'),
  '-FUL': ('full of', 'HOPEFUL'),
  '-LESS': ('without', 'HOPELESS'),
  '-NESS': ('being something', 'KINDNESS'),
  '-LY': ('in that way', 'KINDLY'),
  '-MENT': ('the doing of it', 'MOVEMENT'),
};
