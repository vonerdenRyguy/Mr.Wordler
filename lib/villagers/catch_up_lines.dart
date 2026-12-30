// What villagers say in the little movies (spec-45, catch_up.dart). Short, for
// a six-year-old to read: about twelve words at most, one joke each.
//
// {b} is whoever it is about, {he} {him} {his} go with them ("she", "her",
// "her" for a girl), {place} is a building or a home ("castle").

/// The very first one: how this works.
const kHelloLines = [
  'When I have a bubble, tap me. I tell you the news!',
];

/// A new building, by its word.
const kThingLines = <String, List<String>>{
  'HUT': ['A hut on the beach! I am on holiday now.', 'Look, a hut! There is sand in my shoes already.'],
  'DOCK': ['We have a dock! I waved at a boat. It waved back.', 'A dock! Now the boats know where to stop.'],
  'BOAT': ['A boat! I am the captain. I said it first.', 'You made a boat! Does anyone know how to steer?'],
  'SHELL': ['A giant shell! I can hear the sea snoring.', 'Look, a huge shell! Who lived in THAT?'],
  'WELL': ['A well! I made a wish. It was about cake.', 'We have a well! I said hello. It said hello back.'],
  'FARM': ['A farm! The carrots grow while we sleep.', 'We have a farm! I got a hug from a cow.'],
  'BARN': ['A barn! The hens moved in before I could say hi.', 'Look at our barn! It smells like hay and secrets.'],
  'HOUSE': ['A house! With a door and everything.', 'A new house! I rang the bell four times.'],
  'GARDEN': ['A garden! I smelled every flower. Twice.', 'We have a garden! I named the big flower Doris.'],
  'DEN': ['A den! Shh. A fox is asleep in there.', 'We have a den! The fox winked at me.'],
  'CABIN': ['A cabin in the woods! I brought marshmallows.', 'Look, a cabin! It smells like pancakes and pine.'],
  'SWING': ['A swing! I went so high I saw my own house.', 'We have a swing! Push me! Push me!'],
  'LODGE': ['A lodge! Everyone fits. Even my hat.', 'We have a lodge! I got the comfy chair.'],
  'DAM': ['The beavers made a dam! They want a medal.', 'A dam! One beaver is the boss. He told me.'],
  'MILL': ['A mill! Round and round. I got dizzy.', 'We have a mill! Bread for everyone!'],
  'CANOE': ['A canoe! I only fell in once.', 'We have a canoe! I paddled in a circle. Again.'],
  'BRIDGE': ['A bridge! Now my feet stay dry.', 'We have a bridge! I crossed it nine times.'],
  'FORT': ['A fort! The secret password is "banana".', 'We have a fort! Nobody can tickle us in there.'],
  'TOWER': ['A tower! I can see my socks on the line.', 'We have a tower! So many stairs. SO many.'],
  'CASTLE': ['We have a CASTLE! I bow to everyone now.', 'A castle! Do I need a crown? I need a crown.'],
  'STATUE': ['A statue! I stood next to it. It won.', 'Look, a statue! I told it a joke. Nothing.'],
  'CAVE': ['A cave! I shouted my name. It shouted back!', 'We have a cave! The bats are very polite.'],
  'MINE': ['A mine! I found a gem. It was a potato.', 'We have a mine! Dig, dig, dig, snack, dig.'],
  'IGLOO': ['An igloo! It is warm inside. How?!', 'We have an igloo! I licked the wall. Oops.'],
  'TUNNEL': ['A tunnel! I went in here and came out THERE.', 'We have a tunnel! Choo choo! Sorry, I had to.'],
  'BELL': ['A bell! Ding! I can not stop. Ding!', 'We have a bell! Now I am never late for lunch.'],
  'KITE': ['A kite! It pulled ME for a walk.', 'We have a kite! It said hi to a cloud.'],
  'BALLOON': ['A balloon! You all look like ants from up there.', 'We have a balloon! I waved at a bird. It blinked.'],
  'WINDMILL': ['A windmill! It waves at me all day long.', 'We have a windmill! It is one big fan. Ahh.'],
};

/// A new building or home, when its own lines were said not long ago.
const kAnyThingLines = [
  'Guess what! We have a {place} now!',
  'Look what you spelled! A real {place}!',
  'I woke up and there it was. A {place}!',
  'You wrote it, and POP! A {place}!',
  'I told everyone about our new {place}. Twice.',
  'Best {place} on the whole planet. I checked.',
];

/// Home sweet home.
const kHomeLines = [
  'A new {place}! I peeked in every window.',
  'Look, a {place}! Who gets the big bed?',
  'We have a new {place}! It still smells like letters.',
  'A {place}! I knocked on the door. Nobody home yet.',
  'You built a {place}! I drew it a welcome mat.',
  'A {place}! I already know where the sofa goes.',
];

/// Someone moved in.
const kPersonLines = [
  '{b} lives here now! I like {his} hair.',
  'We have a new neighbour! {b} has a very good laugh.',
  '{b} moved in! {He} brought eleven socks.',
  'Did you meet {b}? {He} knows a song about soup.',
  '{b} is here! {He} said hello to every tree.',
  'A new friend! {b} walks backwards when {he} is happy.',
  '{b} moved in! I helped {him} carry one spoon.',
  '{b} lives here now! {He} hums while {he} walks.',
  'Say hi to {b}! {He} waved with both hands.',
  '{b} came to stay! {He} loves it here already.',
];

/// Going to see the new neighbour: what to bring?
const kWelcomeAsks = [
  'I will go and say hello! What should I bring?',
  'Time to say welcome! What would {b} like?',
  'I am going over to meet {b}. What should I take?',
];

/// Going to see a friend: what to bring?
const kVisitAsks = [
  'I am off to see {b}. What should I bring?',
  'I want to make {b} smile. Which one?',
  '{b} looked a bit lonely. What should I give {him}?',
  'I am having tea with {b}. What should I bring?',
  'Surprise for {b}! Which one is better?',
  'I made {b} laugh yesterday. What should I bring today?',
  '{b} said hi to me! What should I bring {him}?',
  'I am going to knock on the door of {b}. With what?',
];

/// Something to do at the new building, with a friend or alone.
const kPlayAsks = [
  '{b} and I want to have fun there. What should we do?',
  'I asked {b} to come and see it! What shall we do?',
  'Party at the {place} with {b}! What first?',
];
const kPlayAloneAsks = [
  'I want to have fun at the {place}. What should I do?',
  'Me and the {place}, all day! What first?',
];

/// Words you spelled since the last time, by topic (topic_words.dart).
const kWordLines = <String, List<String>>{
  'food': [
    'You spelled {word}! Now my tummy is talking.',
    '{word}! I smelled it from my bed.',
    'Who wrote {word}? I ate it. Just joking!',
  ],
  'animals': [
    'You spelled {word}! I looked behind me. Twice.',
    '{word}! I made the noise. Everyone ran.',
    'Who wrote {word}? I want one as a pet!',
  ],
  'plants': [
    'You spelled {word}! I watered it. Now it is wet.',
    '{word}! I gave it a name. It is Gary.',
  ],
  'move': [
    'You spelled {word}! Vroom! Can I have a go?',
    '{word}! I want to sit in front!',
  ],
  'long': [
    '{word}! That is a LONG one. How did you do that?',
    'You spelled {word}! I had to sit down.',
    '{word}! I counted the letters. I ran out of fingers.',
  ],
};
