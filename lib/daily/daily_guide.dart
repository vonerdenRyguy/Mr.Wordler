import '../game/grid_game_state.dart';
import '../game/spell_along.dart';
import '../game/tile_location.dart';
import '../tour/home_tour.dart';
import 'daily_puzzle.dart';

import 'package:flutter/widgets.dart' show Rect;

// The first Daily, walked through (2026-12-27), like the first word in the
// village: three real things light up one by one, then a first word letter by
// letter, then a second one across it. The clock waits meanwhile.

/// First words Mr. W may suggest: short, kind and known to everyone.
const kStarterWords = [
  'CAT', 'DOG', 'SUN', 'HAT', 'BED', 'CUP', 'BUS', 'PIG', 'HEN', 'BEE', 'COW', 'FOX', 'NET', 'PEN', 'MAP', 'BAG', //
  'BOX', 'TOY', 'JAM', 'EGG', 'PIE', 'TEA', 'ICE', 'SEA', 'SKY', 'TREE', 'STAR', 'MOON', 'BIRD', 'FISH', 'CAKE', 'BOAT', //
  'RAIN', 'SAND', 'NEST', 'ANT', 'BAT', 'OWL', 'RED', 'TEN', 'ONE', 'TWO', 'SIX', 'TOP', 'POT', 'PAN', 'CAN', 'CAR', //
  'VAN', 'JET', 'LOG', 'LEG', 'ARM', 'EAR', 'EYE', 'TOE', 'LIP', 'HOP', 'RUN', 'SIT', 'EAT', 'NAP', 'HUG', 'FUN', //
  'BIG', 'HOT', 'WET', 'NEW', 'OLD', 'DAY', 'YES', 'YOU', 'HER', 'HIS', 'OUR', 'ALL', 'TIE', 'LID', 'MUD', 'MUG', //
  'RUG', 'TUB', 'WEB', 'ZOO', 'KEY', 'OAR', 'OAK', 'OIL', 'ROW', 'SAW', 'TOW', 'RIDE', 'ROSE', 'NOSE', 'ROAD', 'SOUP', //
  'LAMP', 'LEAF', 'GOAT', 'DUCK', 'FROG', 'LION', 'DEER', 'BEAR', 'HOME', 'TEAM', 'TIME', 'NINE', 'FOUR', 'FIVE', 'LINE', 'NOTE', //
  'TONE', 'TUNE', 'HERO', 'IDEA', 'AREA', 'AIR', 'AGE', 'AIM', 'DUE', 'USE', 'ATE', 'AND', 'THE', 'FOR', 'GET', 'LET', //
  'SET', 'MET', 'MEN', 'TIN', 'WIN', 'FIN', 'FAN', 'FAR', 'FIT', 'HIT', 'HID', 'DID', 'DIG', 'BUG', 'BUN', 'CUT', //
  'NUT', 'BUT', 'OUT', 'SHE', 'HOW', 'NOW', 'WHO', 'WAY', 'SAY', 'LAY', 'PAY', 'MAY', 'TRY', 'FLY', 'DRY', 'ADD', //
  'OAT', 'SAT', 'MAT', 'RAN', 'ROD', 'NOD', 'LOT', 'NOT', 'GOT', 'WON', 'SON', 'TON', 'LOW', 'TOO', 'ERA', 'EEL', //
  'FEE', 'SEE', 'TAP', 'TIP', 'GAP', 'LAP', 'CAP', 'RIP', 'ZIP', 'DIP', 'HIP', 'SIP', 'PIN', 'BIN', 'TAN', 'BAN', //
  'HAD', 'DAD', 'MOM', 'POP', 'COT', 'DOT', 'ROT', 'PET', 'VET', 'JOB', 'HUM', 'GUM', 'SUM', 'GYM', 'ICY', 'SHY', //
  'SPY', 'CRY', 'FRY', 'WHY', 'BOY', 'JOY', 'OWN', 'AWE', 'ACE', 'ART', 'ASK', 'AWAY', 'BAR', 'JAR', 'TAR', 'WAR', //
  'FEW', 'DEW', 'HAY', 'RAY', 'BAY', 'LAW', 'PAW', 'JAW', 'RAW', 'FUR', 'FIR', 'SIR', 'STIR', 'LIT', 'KIT', 'BIT', //
  'PIT', 'PUT', 'NUN', 'TUG', 'JUG', 'DUG', 'MIX', 'FIX', 'WAX', 'TAX', 'LOOK', 'BOOK', 'FOOD', 'MOOD', 'ROOM', 'ROOF', //
  'ROOT', 'COOL', 'POOL', 'WOOD', 'WOOL', 'DOOR', 'FOOT', 'NICE', 'RICE', 'DICE', 'MICE', 'LIFE', 'WIFE', 'FIRE', 'WIRE', 'TIRE', //
  'HIRE', 'CARE', 'HARE', 'RARE', 'WIDE', 'HIDE', 'SIDE', 'TIDE', 'KITE', 'BITE', 'SITE', 'LATE', 'GATE', 'DATE', 'RATE', 'ROLE', //
  'HOLE', 'POLE', 'TELL', 'WELL', 'BELL', 'TALL', 'BALL', 'FALL', 'CALL', 'HILL', 'PILL', 'FILL', 'WILL', 'DOLL', 'ROLL', 'FULL', //
  'PULL', 'LESS', 'MESS', 'BOSS', 'TOSS', 'MISS', 'KISS', 'ARE', 'WAS', 'HAS', 'ITS', 'ANY', //
];

/// A first word for [p] out of the letters its secret word doesn't need, so it
/// gives nothing away and the secret word can still be spelled. Null: none.
String? starterWordFor(DailyPuzzle p) {
  final spare = [...p.letters];
  for (final l in p.secretWord.split('')) {
    spare.remove(l);
  }
  for (final word in kStarterWords) {
    if (word == p.secretWord) continue;
    final left = [...spare];
    if (word.split('').every(left.remove)) return word;
  }
  return null;
}

/// Where [word] starts: across, in the middle of the board.
int starterCell(int boardSize, String word) => ((boardSize - 1) ~/ 2) * boardSize + (boardSize - word.length) ~/ 2;

/// The last thing he says, after the second word.
const kMoveNote = "You've got it! To move a letter, tap it, then a new square.";

/// What lights up before the first word.
List<TourStep> dailyTour(DailyPuzzle p,
    {required Rect? Function() strip, required Rect? Function() clue, required Rect? Function() rack}) {
  final rules = p.rules, theme = p.theme.name;
  final left = rules.leftoverAllowed;
  if (rules.finishOnSecretWord) {
    return [
      TourStep('The hidden word', 'It fits the theme: $theme. There is one box for each letter.', target: strip),
      TourStep('Need help?', 'Tap Clue to see the next letter. Use it as much as you like.', target: clue),
      TourStep('Your letters', 'The hidden word is in here. Can you spell it?', target: rack, button: "Let's try!"),
    ];
  }
  return [
    TourStep('The secret word', 'It fits the theme: $theme. Spell it on the board for extra coins.', target: strip),
    TourStep('Need help?', 'Tap Clue for a hint about the secret word.', target: clue),
    TourStep(
        'Your letters',
        '${left == 0 ? 'Use them all in words that join up.' : 'Use them in words that join up. Up to $left can be left over.'}'
            '${rules.limit == null ? '' : ' The clock waits for your first word.'}',
        target: rack,
        button: "Let's try!"),
  ];
}

/// What Mr. W says on the board, and what he points at. [starter]: the first
/// word he suggests; [first]: the first word they spelled, once there is one.
({String text, TileLocation? spot}) dailyGuideStep(GridGameState s, DailyPuzzle p, TileLocation? held,
    {required String? starter, required String? first}) {
  if (p.rules.finishOnSecretWord) {
    final down = s.boardCells.any((c) => c != null);
    return (
      text: down
          ? 'Good! Put the next letter beside it.'
          : held != null
              ? 'Now tap a square on the board.'
              : 'Tap the first letter of the hidden word.',
      spot: null,
    );
  }
  if (first != null) return (text: 'Now cross a new word over $first. Words share letters!', spot: null);
  final next = starter == null ? null : spellAlong(s, starter, starterCell(p.rules.boardSize, starter), held);
  if (next == null) return (text: 'Tap a letter, then a square. Spell any word you like!', spot: null);
  if (next.spot == null) return (text: 'You spelled $starter!', spot: null);
  final letter = starter![next.at];
  final text = next.placing
      ? (next.at == 0 ? 'Now tap the gold square.' : 'Now tap the square after the ${starter[next.at - 1]}.')
      : next.missing == starter.length
          ? "Let's spell $starter! First, tap the $letter."
          : next.missing == 1
              ? 'One more: tap the $letter.'
              : 'Good! Now tap the $letter.';
  return (text: text, spot: next.spot);
}
