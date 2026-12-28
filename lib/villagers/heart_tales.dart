import 'village_book.dart';

// What someone tells you when a heart is full: small things at first, then
// what they remember from before the Hush. You only hear these from friends.

const _tales = [
  [
    'I still sleep with my boots on. Just in case.',
    'You are the first person I waved at in years.',
    'I kept one button from my old coat. Want to see?',
    'I was going to hide. Then I smelled your village.',
  ],
  [
    'I used to be the loudest singer on the whole shore.',
    'I had a boat once. It was mostly a bucket.',
    'My granny could spell with her eyes shut.',
    'I once won a prize for the longest nap.',
  ],
  [
    'When the fog came, I held on to one word. It was "home".',
    'I left a lamp on, the day the Hush came. I hope it is still lit.',
    'I forgot my own name for a while. You gave me one back.',
    'We all ran up the hill that night. I ran the wrong way.',
  ],
  [
    'I dream about the Lantern. In my dream, you are holding the match.',
    'I have never told anyone, but I am not scared of the fog now.',
    'I wrote your name on my wall. Very small. Very neat.',
    'If the Hush comes back, I am standing next to you.',
  ],
];

/// What [v] tells you now that they have this many hearts; null for a best
/// friend, who brings a present instead, and for no hearts at all.
String? heartTale(Villager v) => v.hearts < 1 || v.hearts > _tales.length
    ? null
    : _tales[v.hearts - 1][v.id.codeUnits.fold<int>(0, (n, c) => n + c) % _tales[v.hearts - 1].length];
