import 'dart:math' as math;

import 'families.dart';
import 'topic_words.dart';
import 'villager_talk.dart' show Trait, traitOf;

// What villagers say to each other, and what they remember (Ryan, 2026-12-27:
// "like Tomodachi Life", and tied to the days before the Hush).
//
// Everything here is a line with holes in it. The holes are filled from your own
// town: words YOU have spelled, the buildings that stand there, who lives there
// and your name. So a villager's favourite food is one you really wrote, and no
// two villages talk alike. Only words of the topic lists (topic_words.dart) are
// ever put in a hole, so nothing silly-but-rude can come out.
//
// The holes:
//   {a} {b}        whoever speaks first, and whoever answers
//   {friend}       somebody else in town      {me}     the player
//   {animal} {food} {plant} {color} {thing}   {ride}   words you have spelled
//   {animal2} {food2} {ride2}                 a second, different one
//   {foods}        more than one of it ("pies", but "soup")
//   {an animal}    the same with "a" or "an" before it ({a ride}...)
//   {place}        a building in town ("the mill")
//   {dream} {idea} {gossip} {song}            made up from the ones above
//   {oh}           what the one speaking says to that, by their nature
// A line with a hole that can't be filled is never said.

/// Of the things that move (topic_words.dart), those you can ride in.
const kRideWords = {
  'car', 'bus', 'van', 'jet', 'cab', 'sub', 'bike', 'boat', 'ship', 'sled', 'cart', 'tram', 'taxi', 'raft', //
  'train', 'truck', 'plane', 'wagon', 'canoe', 'ferry', 'kayak', 'scooter', 'rocket', 'tractor', 'helicopter',
};

/// What a town has to talk about.
class TownNews {
  TownNews({Iterable<String> spelled = const [], this.me}) {
    final words = {for (final w in spelled) w.toUpperCase()};
    List<String> of(String topic, [Set<String> not = const {}]) => [
          for (final w in topicById(topic).words)
            if (words.contains(w) && !not.contains(w)) w.toLowerCase(),
        ];
    _pools = {
      'animal': of('animals'),
      'food': of('food', const {'FISH', 'MEAT', 'HAM'}),
      'plant': of('plants', const {
        'WEED',
        'BARK',
        'STEM',
        'ROOT',
        'MEADOW',
        'FOREST',
        'BRANCH',
        'GRASS',
        'BLOOM',
        'SEED',
        'MOSS',
        'BAMBOO',
        'IVY'
      }),
      'color': of('colors'),
      'thing': of('home', const {
        'BATH',
        'STAIRS',
        'BASEMENT',
        'ATTIC',
        'KITCHEN',
        'BEDROOM',
        'PORCH',
        'WALL',
        'FLOOR',
        'ROOF',
        'GARDEN'
      }),
      'ride': [
        for (final w in of('move'))
          if (kRideWords.contains(w)) w
      ],
    };
  }

  /// The player's name, if they have given one.
  final String? me;
  late final Map<String, List<String>> _pools;
}

/// Who is talking, and to whom.
class Speaker {
  const Speaker({required this.id, required this.name});
  final String id, name;
}

/// Said by one, then the other, in turn.
typedef Scene = List<String>;

// ── Grown-ups together ──────────────────────────────────────────────────────

const _friends = <Scene>[
  ['I had the strangest dream.', 'Tell me!', '{dream}', 'That was not a dream. I was there.'],
  ['{dream}', 'You had {foods} before bed again.', '...Maybe.'],
  ['{idea}', 'Will it work?', 'No.', 'Can I help?'],
  ['{idea}', '{oh}'],
  ['Psst. {gossip}', 'No!', 'Yes!', '...Do they have a spare?'],
  ['{gossip}', 'That was me.', 'Oh.'],
  ['Would you rather ride {an animal} or eat {foods}?', 'Can I ride it TO the {foods}?'],
  ['Best word ever. Go!', '"{food}".', 'Mine is "{animal}".', 'We can still be friends.'],
  ['Knock knock.', 'Who is there?', '{Animal}.', '{Animal} who?', 'I did not think you would answer.'],
  ['Race you to the {place}!', 'Go!', '...You are meant to run.', 'You first.'],
  ['I wrote a song. {song}', 'Is there more?', 'That is all the words I have.', 'Ask {me} for more.'],
  ['Do you think {an animal} can learn to dance?', 'Only if it leads.'],
  ['I am thinking of a number.', 'Is it a word?', 'Yes.', 'Is it "{thing}"?', 'How do you DO that?'],
  ['I lost my {thing}.', 'Is it behind you?', 'It is now.'],
  ['You have {food} on your nose.', 'I am saving it.'],
  ['Are you hiding from {friend}?', 'We are playing hide and seek.', 'Since when?', 'Tuesday.'],
  ['If you had a boat, where would you go?', 'Round the island and back.', 'Why back?', 'You are here.'],
  ['I painted my door {color}.', 'And your hands.', 'And {friend}.'],
  ['I asked the {place} a question.', 'What did it say?', 'It is a building.', 'Right.'],
  ['{an animal} followed me home.', 'Can you keep it?', 'I think it is keeping me.'],
  ['I have stopped talking about {food}.', 'Since when?', 'Since breakfast.', 'It is still breakfast.'],
  ['Is this your {thing}?', 'No.', 'Good. I sat on it.'],
  ['I can talk to {an animal}.', 'What did it say?', '"Go away".', 'Rude!', 'It was my fault.'],
  ['Do you like my new hat?', 'That is {a plant}.', 'Do you like my new {plant}?'],
  ['Guess how many {foods} I can eat.', 'Six?', 'You were WATCHING?'],
  ['I am going to be famous.', 'For what?', 'I have not picked yet.'],
  ['{friend} says you owe a {thing}.', '{friend} owes ME a {thing}.', 'So nobody has a {thing}.'],
  ['I made up a word.', 'Let us hear it.', '"Flumpf".', 'What does it mean?', 'It means this.'],
  ['What are you looking at?', 'That cloud. It looks like {an animal}.', 'It looks like {friend}.', '...It does!'],
  ['I washed my {thing} today.', 'And?', 'It was not a {thing}. It was {an animal}.', 'How did it take it?'],
  ['Swap jobs for a day?', 'What do you do?', 'Mostly this.', 'I do that too!'],
  ['I have a joke about {foods}.', 'Go on.', 'It is too cheesy.', '...Get out.'],
  ['You are very quiet today.', 'I am being mysterious.', 'How is it going?', 'Well, now you ruined it.'],
  ['Teach me to whistle!', 'Put your lips like this.', 'Pffft.', 'That was mostly spit.', 'I am a natural!'],
  ['Did you hear a noise?', 'That was my tummy.', 'It said "{food}".', 'It always does.'],
  ['The new {place} is so tall!', 'I bumped my head on it.', 'On the roof?', 'On the door. I was hopping.'],
  ['If {an animal} and {an animal2} had a race, who wins?', 'Whoever read the map.'],
];

/// Said when both remember the time before the Hush.
const _friendsOnce = <Scene>[
  [
    'Where were you when the Hush came?',
    'Halfway through a joke.',
    'How did it end?',
    'I have been trying to remember for years.'
  ],
  ['Hear that?', 'I hear nothing.', 'Yes. But it is a NICE nothing.', 'Not like the Hush. No.'],
  ['Before the Hush, this path had a name.', 'What was it?', 'It blew away.', 'Then {me} can give it a new one.'],
  ['Which word did you miss most?', '"{food}". You?', '"Hello".', '...Hello.'],
  ['The Lantern used to hum at night.', 'I remember. In the key of {food}.', 'That was your tummy.'],
  ['Smell that? {Foods}!', 'It smelled like that every day, before.', 'It will again.'],
  ['I forgot the word for {animal}, you know.', 'Me too. I just pointed.', 'Then {me} spelled it.', 'I cried a bit.'],
  ['Remember the otters?', 'Best post in the world. A bit wet.', 'All my letters said "Dear splash".'],
  ['Granny said the Hush would last forever.', 'Granny also said {a food} is a hat.'],
  ['What did you do, all that quiet time?', 'I counted my toes.', 'And?', 'Still ten.'],
  ['Do you still have your first word?', 'In a jar. Under the bed.', 'What is it?', '"Mine".'],
  ['Before the Hush, I had a shop.', 'What did you sell?', 'Commas.', 'Any left?', 'One, here, look, there.'],
  [
    'How did you talk, in the quiet years?',
    'I waved a lot.',
    'I once waved for an hour.',
    'Was it a good chat?',
    'The best.'
  ],
  [
    'There used to be a stone with "laugh" on it.',
    'What did you do there?',
    'Fell over it.',
    'Ha!',
    'It worked every time.'
  ],
  [
    'The crabs kept the first word safe, they say.',
    'Did they tell you?',
    'I do not speak crab.',
    'Who does?',
    '{friend}, a bit.'
  ],
];

const _partners = <Scene>[
  ['You snore.', 'I do not!', '{friend} heard it from the {place}.', 'That was the wind.'],
  ['What is for dinner?', '{Foods}.', 'Again?', '{Foods} with a hat on.'],
  ['Remember our first day here?', 'You walked into a tree.', 'I was looking at you.'],
  ['Shall we paint the house {color}?', 'It is made of letters!', '{Color} letters.', '...I love it.'],
  ['If I were {an animal}, would you still like me?', 'Would you still do the dishes?', 'Yes.', 'Then yes.'],
  ['Before the Hush I wrote you a letter.', 'What did it say?', '"Dear". Then the words ran out.', 'That is plenty.'],
  ['You took the whole blanket.', 'I was keeping it warm for you.'],
  ['I made you {foods}.', 'What is the big day?', 'It is Tuesday somewhere.', '{oh}'],
  ['We should get {an animal}.', 'We have {friend}.', 'True.'],
  ['In the quiet years I practised your name.', 'All of them?', 'So I would not lose it.', '...Come here.'],
  ['Do these pants look silly?', 'Yes.', 'Good. I like them silly.', 'So do I.'],
  ['Did you lock the door?', 'We do not have a lock.', 'Did you close it?', '...I waved at it.'],
  ['You are humming again.', 'It is our song.', 'We have a song?', '{song}'],
  ['I cleaned the whole house!', 'Where is my {thing}?', 'I cleaned the whole house.'],
  ['Tell me something nice.', 'You have {food} in your hair.', 'Something NICE.', 'It suits you.'],
  ['I love you more than {foods}.', 'More than {foods}?!', 'Do not make me choose twice.'],
  ['Shall we go out tonight?', 'Where?', 'Out the front door.', 'And then?', 'Back in. For soup.'],
];

const _noKids = <Scene>[
  ['The house is very quiet.', 'Too quiet?', 'A little one would fix that.'],
  ['We have a whole empty house over there.', 'What would we even put in it?', 'Someone small?'],
];

// ── A parent and a child ────────────────────────────────────────────────────

/// The parent speaks first.
const _parent = <Scene>[
  ['Did you brush your teeth?', 'Which ones?'],
  ['Eat your {food}, please.', 'I am full.', 'It is shaped like {an animal}.', '...One bite.'],
  ['Where are your shoes?', 'On my feet.', 'Those are my shoes.', 'Clip. Clop.'],
  ['What did you do today?', 'Nothing.', 'All day?', 'It was a BIG nothing.'],
  ['Why is there {food} in your bed?', 'It was sleepy.'],
  ['Say thank you to {me}.', 'THANK YOU, {ME}!', 'Now a bit quieter.', 'thank you, {me}'],
  ['You have grown!', 'I was standing on {an animal}.'],
  ['Time to tidy up.', 'I can not. I am {an animal}.', 'Then tidy up like {an animal}.', '...Tricky.'],
  ['Who drew on the wall?', '{An animal}.', 'It is signed "{b}".', 'It can spell!'],
  ['What is that behind your back?', 'My other hand.', 'And in it?', '...{Food}.'],
  ['Bedtime!', 'I am not tired.', 'You are lying down.', 'I am tall sideways.'],
  ['Did you eat all your {food}?', 'My tummy says yes.', 'And what do YOU say?', '...{Animal}.'],
  ['How was the {place}?', 'Big.', 'And?', 'I made it a bit less clean.'],
  ['Hold my hand, please.', 'Are you scared?', 'A little.', 'It is okay. I have got you.'],
  ['What is the magic word?', 'Abracadabra?', 'The other one.', '...{Food}?'],
];

/// The child speaks first.
const _child = <Scene>[
  ['Carry me!', 'You are nearly as big as me!', 'Nearly.'],
  ['When I grow up I will drive a {color} {ride}.', 'Where to?', 'To the Lantern. And home for dinner.'],
  ['Guess what I am!', '{An animal}?', 'No! {An animal2}!', 'Of course. Silly me.'],
  ['Can I stay up late?', 'No.', 'Can I stay up early?', '...That one is harder.'],
  ['Are we there yet?', 'We live here.', 'Oh.', 'So yes.'],
  ['Can we have {an animal}?', 'Who will feed it?', 'You.', 'Who will walk it?', 'Also you.'],
  ['Watch this!', 'I am watching.', 'You blinked!', 'Do it again?', 'It only works once.'],
  ['{friend} says I am short.', 'You are not short. You are far away.', 'I KNEW it!'],
  ['Is {an animal} a vegetable?', 'No.', 'Is it a vegetable if I ask {me}?'],
  ['Why?', 'Why what?', 'I had not got that far.'],
  ['I wrote you a poem. {song}', 'It is perfect.', 'I KNOW.'],
  ['I had a dream. {dream}', 'Was I there?', 'You were {an animal}.', 'A good one?', 'The best one.'],
  ['My tooth is loose!', 'Which one?', 'This one. No, this. ALL of them.'],
  ['Tell me a story!', 'Once there was {an animal}...', 'Was it me?', 'It was you.', 'I KNEW IT!'],
  ['I can read this word!', 'Which one?', 'That one. It says "{food}".', 'It says "exit".', 'Exit to {food}.'],
  ['I am running away.', 'Oh no! Where to?', 'The {place}.', 'Will you be back for dinner?', 'Obviously.'],
  ['Look, I am as tall as the {place}!', 'So you are.', 'You did not look.', 'I was too busy being proud.'],
  ['I saved you some {food}.', 'It has a bite in it.', 'I saved you MOST of some {food}.'],
  ['How old are you?', 'Very.', 'Older than {an animal}?', 'Older than soup.', 'WOW.'],
];

/// A child asks about the time before (they only know the quiet).
const _childOnce = <Scene>[
  ['What was it like before the Hush?', 'Loud! Everybody sang at breakfast.', 'Even you?', 'ESPECIALLY me.'],
  [
    'What IS the Hush?',
    'A fog that eats words.',
    'Could it eat "{food}"?',
    'Not while we keep saying it.',
    '{Food}! {Food}! {FOOD}!'
  ],
  [
    'Were you scared in the quiet?',
    'A little. So I hummed.',
    'Hum it now!',
    'Hm hm hmmm...',
    'I know that one! You hum it at bedtime.'
  ],
  [
    'Why did the Lantern go out?',
    'Its words blew away, like seeds.',
    'And {me} is planting them?',
    'Every single day.'
  ],
  [
    'Did you have {an animal}, before?',
    'Yes! I called it {Food}.',
    'What was its real name?',
    'I forgot. {Food} was close.'
  ],
  ['Where do words go when nobody says them?', 'Up to the clouds, to wait.', 'HELLO UP THERE!', 'I think one waved.'],
  [
    'What is a library?',
    'A house where every stone knew a word.',
    'Did they talk all at once?',
    'Only at closing time.'
  ],
  ['I only remember quiet.', 'And now?', 'Now you snore.'],
  ['Who brought the letters, before?', 'Otters.', 'OTTERS?', 'Very polite. Very wet.'],
  [
    'Did our house really fall to bits?',
    'Letter by letter. I kept one in my pocket.',
    'Which one?',
    'Yours. The first of your name.'
  ],
  ['Can the Hush come back?', 'It can try.', 'I will shout at it.', 'That is exactly how it works.'],
  [
    'How did you find me?',
    'We laughed, and you came running out of the fog.',
    'What was so funny?',
    '{Food}. You had to be there.'
  ],
  [
    'Did you go to school, before?',
    'Yes! We learned one word a day.',
    'What was the first?',
    '"Lunch".',
    'Best school EVER.'
  ],
  [
    'Who lit the Lantern the first time?',
    'Someone small, with a big match.',
    'As small as me?',
    'About as small as you.'
  ],
];

/// The parent tells it.
const _parentOnce = <Scene>[
  [
    'Before the Hush I knew the longest word in the world.',
    'What was it?',
    '...I forgot.',
    'Was it "{animal}"?',
    'It was longer. But not better.'
  ],
  ['When I was little the Lantern was so bright we slept in hats.', 'Pulled down?', 'All the way to the chin.'],
  [
    'Once there was a parade here, with {an animal} at the front.',
    'Was it a good one?',
    'It went the wrong way. We all followed.'
  ],
  ['Your granny could spell "{food}" with her eyes shut.', 'I can too!', 'With your MOUTH shut?', 'Mmmf.'],
  ['See the top of the hill? A bell used to ring there.', 'What did it say?', 'Dinner.', 'I like the olden days.'],
];

const _kids = <Scene>[
  ['Let us play Hush!', 'How?', 'First one to talk loses.', 'Okay.', 'You lose!'],
  ['I am the Lantern. You be the fog.', 'Whoosh!', 'SHINE! You are gone!', 'Again! Again!'],
  ['My {parent} can lift {an animal}.', 'Mine can lift the {place}.', '...Can yours lift mine?'],
  ['Swap? I have a good stone.', 'I have a better stone.', 'Deal.'],
  ['Do you know a secret?', 'Yes.', 'Tell me!', 'I forgot it. That is how secret it is.'],
  ['When we are big, let us marry {a food}.', 'Both of us?', 'There is enough for two.'],
  ['I can count to a hundred.', 'Do it.', 'One. A hundred.', 'Wow.'],
  ['Want to see my {animal} face?', 'Yes!', 'This is it.', 'Same as before.', 'I know. I am GOOD.'],
  ['I bet I can stand on one leg.', 'For how long?', 'Until now.'],
  ['Let us build a {ride}!', 'Out of what?', 'This stick.', 'And this OTHER stick!'],
  ['You be {an animal}. I will be {an animal2}.', 'What do we do?', 'We open a shop.'],
  ['I am the fastest!', 'No, I am the fastest!', 'Then let us be the fastest TOGETHER.', 'Deal!'],
  ['What if the moon is {a food}?', 'Then who keeps biting it?', '...{friend}.'],
  ['My loose tooth came out!', 'What did you get for it?', 'A gap!'],
];

// ── One alone ───────────────────────────────────────────────────────────────

const _solo = <String>[
  '{dream}',
  '{idea}',
  '{song}',
  '{gossip}',
  'I would trade my hat for {foods}.',
  'I named my {thing} "{Food}".',
  'If I were {an animal}, I would nap more.',
  'Today is a {color} sort of day.',
  '{me} spelled "{food}". Now I am hungry.',
  'I waved at {an animal}. It waved first.',
  'Someone should build a {ride} out of {foods}.',
  'Not to boast, but I own a {thing}.',
  'I am teaching a {plant} to sit.',
  '{Me} knows a lot of words. Even "{animal}"!',
  'I told a joke to {a plant}. Tough crowd.',
  'I have two left feet. The right one is missing.',
  'Has anyone seen my {thing}? It answers to "Bob".',
  'I walked into the {place}. Not on purpose.',
  'I am saving up for {a color} {ride}.',
  'My tummy and I had a talk. It wants {foods}.',
  'I am very busy. I am waiting for {friend}.',
  'Note to self: {animal}s do not like hats.',
  'I bet {friend} can not spell "{animal}" backwards.',
  'I won a race today. Nobody else knew it was on.',
  'I smelled {foods}. I followed my nose. I am lost.',
  'If you find a {color} sock, it is mine. Both of it.',
];

/// Memories of the days before the Hush.
const _once = <String>[
  'Before the Hush, we sang to the Lantern at bedtime.',
  'Before the Hush I had a {color} {ride}. Zoom!',
  'Before the Hush, my granny sold {foods} right here.',
  'I forgot the word "{animal}" for years. Then {me} spelled it.',
  'The day the Hush came, even the cows stopped.',
  'Otters used to bring the post. Soggy, but on time.',
  'The Hush took the long words first. Then the jokes.',
  'One whole winter, all I could say was "um".',
  'My old house fell down letter by letter. I kept the H.',
  'I can hear the Lantern hum again. Just a bit.',
  'There was a stone for every word, up in the Ruins.',
  'Say "{food}" again. I missed that one.',
  'In the quiet I talked to {an animal}. It never told.',
  'I left a note for after the Hush. It says "Lunch?"',
  'We used to shout good night all round the island.',
  'I was stuck so long I made friends with the mud.',
  'My first word after the Hush was "{thing}". No idea why.',
  'Old Pebble says the crabs still know the first word.',
  'The Lantern was so bright, the hens never slept.',
  'Every word {me} spells, I remember one more thing.',
];

const _kidSolo = <String>[
  'When I am big I will be {an animal}.',
  '{parent} sings funny.',
  'I am not small. I am far away.',
  'Whoosh! I am the Hush! Just kidding.',
  'Look at me! Look! You are not looking!',
  'I counted all the letters. There are nine.',
  '{parent} says I can not marry {a food}.',
  'My tooth is wobbly. LOOK.',
  'Why is the sky up?',
  'I know a word. It is "{food}".',
  'I gave my {food} to {an animal}. It said thanks.',
  'This is my stick. It is a {ride}.',
  'My house has nobody to say "bedtime"!',
  '{parent} was little once. I do not believe it.',
  'I ran out of the fog SO fast.',
  '{ME}! {ME}! HELLO!',
  '{song}',
  'I had a dream. {dream}',
  'I am a grown-up now. Can I have a {ride}?',
  'I hid. Nobody looked. I WIN.',
  'I made a potion. It is mud.',
  'This rock is my best friend. Say hi to Rock.',
  'I can jump over the {place}! Not today, though.',
  'Beep beep! I am a {ride}!',
  'I ate {foods} AND I ate {foods}.',
  'Shh. I am {an animal}. You can not see me.',
];

// ── The parts that make themselves up ───────────────────────────────────────

const _dream = <String>[
  'I dreamed {friend} rode {an animal} to the Lantern.',
  'I dreamed the {place} was made of {foods}.',
  'I dreamed I was {an animal} with a {thing}.',
  'I dreamed {an animal} drove a {ride}. Badly.',
  'I dreamed it rained {foods}. I had a big spoon.',
  'I dreamed {me} was a giant {color} {plant}.',
  'I dreamed {friend} was king of the {place}. Very bossy.',
  'I dreamed my {thing} could talk. It only said "{food}".',
  'I dreamed the sea was {food}. The fish were thrilled.',
  'I dreamed I could fly. I landed on {friend}.',
];
const _idea = <String>[
  'I am building a {ride} that runs on {foods}.',
  'I am inventing a {thing} for {an animal}.',
  'New plan: a {color} {ride}. For {friend}.',
  'I will open a shop. Only {foods}. And one {thing}.',
  'I am going to teach {an animal} to read.',
  'I will knit a hat for the {place}. A big one.',
  'I will race {an animal}. In a {ride}. Fair is fair.',
  'I am writing a book. Page one: "{Foods}".',
  'I am going to paint the {place} {color}. At night.',
];
const _gossip = <String>[
  '{friend} talks to the {place} at night.',
  '{friend} keeps {an animal} in the {thing}.',
  '{friend} ate {foods} with a {thing}.',
  '{friend} is scared of {foods}.',
  '{friend} thinks {an animal} is a kind of {food}.',
  '{friend} sleeps with a {thing}. And a light on.',
  '{friend} has a {color} hat for every day but Tuesday.',
  '{friend} laughed so hard, {food} came out.',
  '{friend} lost a staring contest with {an animal}.',
];
const _song = <String>[
  'La la la, {food} and {animal}...',
  'Oh {animal}, my {animal}, come sit on my {thing}...',
  '{Color}, {color}, {color} {ride}, la la la...',
  'Tra la, a {plant}, tra la, {food}...',
  'Hey ho, {foods} to go, hey ho, {an animal}...',
  'Twinkle, twinkle, little {thing}...',
];

const _oh = <Trait, String>{
  Trait.cheerful: 'Hooray!',
  Trait.shy: 'Oh... that is nice.',
  Trait.curious: 'How? Why? When?',
  Trait.dreamy: 'Mmm... imagine that.',
  Trait.cheeky: 'I thought of it first.',
  Trait.brave: 'I am in. Let us go!',
};

// Food you can't count.
const _some = {
  'jam', 'corn', 'rice', 'soup', 'kale', 'tofu', 'milk', 'oats', 'bread', 'pasta', 'honey', 'bacon', 'candy',
  'salad', //
  'toast', 'cream', 'cheese', 'butter',
};
String _more(String food) => _some.contains(food)
    ? food
    : food.endsWith('ch')
        ? '${food}es'
        : food == 'potato' || food == 'mango'
            ? '${food}es'
            : '${food}s';

final _hole = RegExp(r'\{(an |An |a )?([A-Za-z]+)(2?)\}');

String _an(String w) => _some.contains(w) ? w : '${'aeiou'.contains(w[0]) && !w.startsWith('u') ? 'an' : 'a'} $w';
String _cap(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1);

/// Fills the holes of a scene's lines. The same hole holds the same word all
/// through it.
class _Filler {
  _Filler(this.news, this.rnd, {required this.a, this.b, this.others = const [], this.places = const []});

  final TownNews news;
  final math.Random rnd;
  final Speaker a;
  final Speaker? b;
  final List<Speaker> others;
  final List<String> places;
  final _is = <String, String>{};

  T? _any<T>(List<T> from) => from.isEmpty ? null : from[rnd.nextInt(from.length)];

  /// [line] as [by] says it; null when a hole of it stays empty.
  String? fill(String line, Speaker by) {
    for (var deep = 0; deep < 3 && line.contains('{'); deep++) {
      var empty = false;
      line = line.replaceAllMapped(_hole, (m) {
        final name = m[2]!, low = name.toLowerCase();
        final value = _value(low, m[3]!, by);
        if (value == null) {
          empty = true;
          return '';
        }
        final word = m[1] == null ? value : _an(value);
        if (name.length > 1 && name == name.toUpperCase()) return word.toUpperCase();
        return name[0] != low[0] || (m[1]?.startsWith('A') ?? false) ? _cap(word) : word;
      });
      if (empty) return null;
    }
    // (A line can begin with a word in a hole.)
    return line.contains('{') ? null : (line.startsWith('thank') ? line : _cap(line));
  }

  String? _value(String hole, String second, Speaker by) {
    if (hole == 'oh') return _oh[traitOf(by.id)];
    if (hole == 'parent') {
      // The parent of whoever is speaking, by name.
      final (x, y) = parentsOf(by.id) ?? ('', '');
      return [
        for (final o in [...others, if (b != null) b!, a])
          if (o.id == x || o.id == y) o.name
      ].firstOrNull;
    }
    if (hole == 'foods') return switch (_value('food', second, by)) { final f? => _more(f), null => null };
    final key = '$hole$second';
    if (_is[key] case final had?) return had;
    final value = switch (hole) {
      'a' => a.name,
      'b' => b?.name,
      'me' => news.me,
      'friend' => _any(others)?.name,
      'place' => _any(places),
      'dream' => _any(_dream),
      'idea' => _any(_idea),
      'gossip' => _any(_gossip),
      'song' => _any(_song),
      _ => _any([
          for (final w in news._pools[hole] ?? const <String>[])
            if (!_is.values.contains(w)) w
        ]),
    };
    if (value != null) _is[key] = value;
    return value;
  }
}

/// How two of them know each other.
enum Tie { friends, partners, parentAndKid, kids }

Tie tieOf(String a, String b, {bool partners = false}) => partners
    ? Tie.partners
    : isParentAndKid(a, b)
        ? Tie.parentAndKid
        : isKid(a) && isKid(b)
            ? Tie.kids
            : Tie.friends;

/// The longest any line gets once it is filled in.
const kLongestLine = 84;

/// A little talk between [a] and [b]: who says what, in order. [said] holds the
/// talks of this visit, by their first line, and gets this one. Null when there
/// is nothing left to say.
List<(Speaker, String)>? pickScene(
  Speaker a,
  Speaker b,
  Tie tie,
  Set<String> said,
  math.Random rnd, {
  required TownNews news,
  List<Speaker> others = const [],
  List<String> places = const [],
  bool childless = false,
}) {
  // A child and a grown-up who isn't their parent just say hello as friends do.
  List<Scene> from(List<Scene> now, List<Scene> once) => rnd.nextInt(5) < 2 ? [...once] : [...now];
  var first = a, second = b;
  final List<Scene> scenes;
  switch (tie) {
    case Tie.partners:
      scenes = rnd.nextInt(3) == 0 ? from(_friends, _friendsOnce) : [..._partners, if (childless) ..._noKids];
    case Tie.kids:
      scenes = [..._kids];
    case Tie.friends:
      scenes = isKid(a.id) || isKid(b.id) ? [..._friends] : from(_friends, _friendsOnce);
    case Tie.parentAndKid:
      final kid = isKid(a.id) ? a : b, parent = isKid(a.id) ? b : a;
      if (rnd.nextInt(5) < 3) {
        (first, second) = (kid, parent);
        scenes = from(_child, _childOnce);
      } else {
        (first, second) = (parent, kid);
        scenes = from(_parent, _parentOnce);
      }
  }
  scenes.shuffle(rnd);
  for (final scene in scenes) {
    if (said.contains(scene.first)) continue;
    final fill = _Filler(news, rnd, a: first, b: second, others: others, places: places);
    final out = <(Speaker, String)>[];
    for (final (i, line) in scene.indexed) {
      final by = i.isEven ? first : second, text = fill.fill(line, by);
      if (text == null || text.length > kLongestLine) break;
      out.add((by, text));
    }
    if (out.length < scene.length) continue;
    said.add(scene.first);
    return out;
  }
  return null;
}

/// Something [who] says alone: a dream, an idea, or a memory of the days before
/// the Hush. Null when nothing fits, or all of it has been [said].
String? pickMusing(Speaker who, Set<String> said, math.Random rnd,
    {required TownNews news, List<Speaker> others = const [], List<String> places = const [], bool memories = false}) {
  final lines = isKid(who.id) ? [..._kidSolo] : [if (memories || rnd.nextBool()) ..._once else ..._solo];
  lines.shuffle(rnd);
  for (final line in lines) {
    if (said.contains(line)) continue;
    final text = _Filler(news, rnd, a: who, others: others, places: places).fill(line, who);
    if (text == null || text.length > kLongestLine) continue;
    said.add(line);
    return text;
  }
  return null;
}

/// What is on [who]'s mind on [day], for their card: the same all day.
String? thoughtOf(Speaker who, int day, {required TownNews news, List<Speaker> others = const []}) =>
    pickMusing(who, {}, math.Random(who.id.hashCode ^ day * 7919), news: news, others: others, memories: day.isEven);
