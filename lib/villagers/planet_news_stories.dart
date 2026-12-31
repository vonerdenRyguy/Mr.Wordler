// The stories of Planet News (planet_news.dart): what the villagers make of one
// small thing somebody in the family did.
//
// Every line is short, for a six-year-old to read. The holes are filled from
// the real planet:
//   {who} {whose}       whoever did it: "Max", "Max's"; "you", "your" for you
//   {word} {WORD}       the word, small and big      {a word}  "an egg", "soup"
//   {n}                 how many letters it has
//   {desk} {live}       the villager at the desk, and the one who is there
//   {saw}               the one who saw it happen
// {Who} and {Whose} begin with a capital, {WHO} is all capitals.

/// What everybody does when it gets out of hand.
enum NewsStunt {
  /// Runs after it.
  chase,

  /// Stands in line to say hello to it.
  line,

  /// Looks for it. It is right behind them.
  search,

  /// Looks at it. Nothing happens.
  stare,

  /// Goes on tiptoe through the night.
  tiptoe,

  /// Has an umbrella, in the sun.
  umbrellas,

  /// Runs a race. The hen wins.
  race,

  /// Dances.
  party,
}

/// What it wears, or stands in, after your choice.
enum NewsProp { none, crown, gradCap, topHat, glass, medal, nightcap, umbrella }

/// What stands in the village until the next show: the word's own picture, or
/// something else.
enum NewsSitter { word, hen, moon, balloons, song, gnome, chair }

/// One of the two endings to choose from.
class NewsEnd {
  const NewsEnd(this.id, this.label, this.text, this.strip, {required this.later, this.sitter = NewsSitter.word, this.prop = NewsProp.none, this.hen = false});

  /// `a` or `b`: what is kept of a vote.
  final String id;

  /// On its button.
  final String label;

  /// What came of it, and the strip under it.
  final String text, strip;

  /// Next week: "The egg is still mayor."
  final String later;

  final NewsSitter sitter;
  final NewsProp prop;

  /// The hen sits with it.
  final bool hen;
}

class NewsStory {
  const NewsStory(
    this.id, {
    this.topic,
    required this.stunt,
    required this.head,
    required this.live,
    required this.saw,
    required this.silly,
    required this.ask,
    required this.two,
    this.night = false,
    this.umbrella = false,
    this.gone = false,
  });

  final String id;

  /// The topic of its word (topic_words.dart), if any word of one will do.
  final String? topic;
  final NewsStunt stunt;

  /// What is said, and the strip that goes with it: at the desk, by whoever is
  /// there, by whoever saw it, and when it gets out of hand.
  final (String, String) head, live, saw, silly;
  final String ask;
  final (NewsEnd, NewsEnd) two;

  /// It is dark; whoever is there has an umbrella; the thing itself is gone.
  final bool night, umbrella, gone;

  NewsEnd end(String id) => id == two.$2.id ? two.$2 : two.$1;
}

const kNewsStories = <NewsStory>[
  NewsStory(
    'food',
    topic: 'food',
    stunt: NewsStunt.chase,
    head: ('{Who} spelled {WORD}. Stay calm, everyone.', '{WORD} SPELLED. HEN SHOCKED.'),
    live: ('I am here with the {word}, {desk}. It is still {a word}.', '{LIVE} IS WITH THE {WORD}'),
    saw: ('I saw everything. Then I got hungry.', '{SAW} SAW EVERYTHING'),
    silly: ('The {word} is getting away!', 'EVERYONE IS RUNNING'),
    ask: 'You decide! What do we do with the {word}?',
    two: (
      NewsEnd('a', 'Make it mayor', 'The {word} is mayor now. Good night.', 'MAYOR {WORD}: NO COMMENT',
          later: 'The {word} is still mayor.', prop: NewsProp.crown),
      NewsEnd('b', 'Give it to the hen', 'The hen has the {word} now. She looks busy. Good night.', 'HEN: STILL NO COMMENT',
          later: 'The hen still has the {word}.', hen: true),
    ),
  ),
  NewsStory(
    'animal',
    topic: 'animals',
    stunt: NewsStunt.line,
    head: ('{Who} spelled {WORD}. And then one moved in.', '{WORD} IN TOWN. BRING SNACKS.'),
    live: ('The {word} is right here, {desk}. It is looking at me.', '{WORD} LOOKS AT {LIVE}'),
    saw: ('It is my best friend now. We met a minute ago.', '{SAW} HAS A NEW BEST FRIEND'),
    silly: ('Everyone wants to say hello. There is a line!', 'PLEASE WAIT YOUR TURN'),
    ask: 'You decide! What does the {word} get?',
    two: (
      NewsEnd('a', 'A job', 'The {word} is our teacher now. First lesson: naps. Good night.', 'EVERYONE GOT AN A',
          later: 'The {word} still teaches naps.', prop: NewsProp.gradCap),
      NewsEnd('b', 'A fancy hat', 'The {word} has a hat now. It looks very smart. Good night.', 'HAT FITS. MOSTLY.',
          later: 'The {word} still wears the hat.', prop: NewsProp.topHat),
    ),
  ),
  NewsStory(
    'building',
    stunt: NewsStunt.stare,
    head: ('We watched {whose} {word} all week. It did not move.', '{WORD} STANDS STILL. WOW.'),
    live: ('I am at the {word}, {desk}. It is doing it again.', '{WORD}: NOT MOVING'),
    saw: ('I blinked. Did I miss it?', '{SAW} BLINKED'),
    silly: ('Shh. Everyone is watching.', 'STILL NOTHING. STAY WITH US.'),
    ask: 'You decide! What does the {word} get for standing so well?',
    two: (
      NewsEnd('a', 'A party', 'We gave the {word} a party. It stayed until the end. Good night.', 'THE {WORD} DID NOT DANCE',
          later: 'The {word} liked its party.', sitter: NewsSitter.balloons),
      NewsEnd('b', 'A song', 'We sang for the {word}. It did not clap. Good night.', 'TOUGH CROWD',
          later: 'The {word} still has our song in its head.', sitter: NewsSitter.song),
    ),
  ),
  NewsStory(
    'lost',
    topic: 'home',
    stunt: NewsStunt.search,
    gone: true,
    head: ('{Who} spelled {WORD}. Now nobody can find it.', '{WORD} GONE. LOOK UNDER THINGS.'),
    live: ('It was right here, {desk}. Now there is only grass.', 'GRASS: STILL THERE'),
    saw: ('I did not take it. Why is everyone looking at me?', '{SAW} DID NOT TAKE IT'),
    silly: ('We looked everywhere! Except behind us.', 'SO CLOSE. SO VERY CLOSE.'),
    ask: 'We found it! You decide. Who gets the {word}?',
    two: (
      NewsEnd('a', 'A museum', 'The {word} is in a museum now. Do not lick it. Good night.', 'TICKETS: ONE LEAF EACH',
          later: 'The {word} is still in the museum.', prop: NewsProp.glass),
      NewsEnd('b', 'The hen', 'The hen keeps the {word}. Nobody dared to ask her. Good night.', 'HEN WINS AGAIN',
          later: 'The hen still has the {word}.', hen: true),
    ),
  ),
  NewsStory(
    'sports',
    stunt: NewsStunt.race,
    head: ('Sports! {WORD} wins with {n} letters. {Who} spelled it.', '{WORD}: LONGEST ON THE PLANET'),
    live: ('I asked the winner how it feels. It had no words.', '{LIVE} MEETS THE WINNER'),
    saw: ('I ran too! Nobody told me it was about letters.', '{SAW} RAN ANYWAY'),
    silly: ('The hen is in front! Does she know it is a race?', 'GO, HEN, GO!'),
    ask: 'You decide! Who gets the medal?',
    two: (
      NewsEnd('a', 'The word', '{WORD} gets the medal. It did not say thank you. Good night.', '{WORD} IS SHINY NOW',
          later: '{WORD} still wears its medal.', prop: NewsProp.medal),
      NewsEnd('b', 'The hen', 'The hen gets the medal. She tried to eat it. Good night.', 'HEN TAKES GOLD. AND LUNCH.',
          later: 'The hen still wears her medal.', sitter: NewsSitter.hen, prop: NewsProp.medal),
    ),
  ),
  NewsStory(
    'noise',
    stunt: NewsStunt.tiptoe,
    night: true,
    head: ('Last night there was a noise. It went {WORD}.', 'WHO SAID {WORD}?'),
    live: ('I am listening, {desk}. So far I only hear me.', '{LIVE} IS ALL EARS'),
    saw: ('I heard it too! It was very loud. Or very near.', '{SAW} WAS IN PAJAMAS'),
    silly: ('We are on tiptoe. Shh. SHH! Sorry.', 'QUIET, PLEASE!'),
    ask: 'You decide! Who made the noise?',
    two: (
      NewsEnd('a', 'The hen', 'It was the hen. She talks in her sleep. Good night.', 'HEN ASLEEP. DO NOT CLAP.',
          later: 'The hen still talks in her sleep.', sitter: NewsSitter.hen, prop: NewsProp.nightcap),
      NewsEnd('b', 'The moon', 'It was the moon. Please be quiet up there. Good night.', 'MOON WILL WHISPER NOW',
          later: 'The moon has been very quiet.', sitter: NewsSitter.moon),
    ),
  ),
  NewsStory(
    'weather',
    topic: 'weather',
    stunt: NewsStunt.umbrellas,
    umbrella: true,
    head: ('{Who} spelled {WORD}. I brought an umbrella.', '{WORD} SPELLED. HAIR IN DANGER.'),
    live: ('No {word} here, {desk}. I am very dry.', '{LIVE} IS DRY'),
    saw: ('I felt a drop! It was juice. It was my juice.', '{SAW} SPILLED SOMETHING'),
    silly: ('Everyone has an umbrella now. Just in case!', 'SKY: STILL BLUE'),
    ask: 'You decide! What do we do with all the umbrellas?',
    two: (
      NewsEnd('a', 'One for the hen', 'The hen has an umbrella now. She did not ask for it. Good night.', 'HEN STAYS DRY',
          later: 'The hen still has her umbrella.', sitter: NewsSitter.hen, prop: NewsProp.umbrella),
      NewsEnd('b', 'Dance with them', 'We danced with umbrellas. Two of us fell over. Good night.', 'NOBODY GOT WET',
          later: 'We still dance with umbrellas.', sitter: NewsSitter.song, prop: NewsProp.umbrella),
    ),
  ),
  NewsStory(
    'nothing',
    stunt: NewsStunt.party,
    gone: true,
    head: ('Nothing fell over this week. We checked twice.', 'NOTHING HAPPENS. MORE SOON.'),
    live: ('This is where nothing happened, {desk}. Wow.', 'LIVE FROM NOWHERE SPECIAL'),
    saw: ('I was there! I saw nothing! All of it!', '{SAW} SAW ALL OF IT'),
    silly: ('It is the best nothing we ever had!', 'PARTY FOR NO REASON'),
    ask: 'You decide! What do we do next?',
    two: (
      NewsEnd('a', 'Nothing again', 'We will do nothing again next week. Good night.', 'NOTHING PLANNED',
          later: 'We did nothing all week. It was lovely.', sitter: NewsSitter.gnome),
      NewsEnd('b', 'Move a bench', 'We moved a bench. What a week. Good night.', 'BENCH MOVED. PHOTOS SOON.',
          later: 'The bench is still where we put it.', sitter: NewsSitter.chair),
    ),
  ),
];

NewsStory newsStoryById(String id) => kNewsStories.firstWhere((s) => s.id == id, orElse: () => kNewsStories.last);

/// "Good evening. This is Planet News." and then one of these.
const kNewsHellos = [
  'I combed my hair.',
  'Please sit down. I am.',
  'I am wearing new socks.',
  'I practiced this in the bath.',
  'Do not panic yet.',
  'My mom is watching. Hi, Mom!',
  'I have paper. It is empty.',
  'The hen is ready. I am not.',
];

/// Over somebody's village: "Look down there!"
const kNewsVisits = [
  'Look what {who} spelled! A real {place}!',
  '{Whose} village has a {place}. I waved at it.',
  'That is {whose} {place}! Do not spill anything on it.',
];

/// The weather, with land that was cleared and without.
const kNewsSunny = [
  'Now the weather. Gray. Gray. And one sunny bit. {You} did that!',
  'Gray here. Gray there. But look, sun! {You} did that!',
  'Today: gray, then sunny. That is {your} work. Thank you!',
];
const kNewsGray = [
  'Now the weather. Gray. Gray. Also gray. New words would help!',
  'It is gray today. Spell a word out there and it clears up!',
];
