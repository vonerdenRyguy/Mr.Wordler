// What the two of them say on their dates and at home (story_movies.dart).
// {b} is the other one, {he} {him} {his} about them. Short, silly and kind.

const kAskFirst = ['Psst! I like {b}. A lot.', 'Can you keep a secret? I like {b}!', 'When {b} smiles, my hat falls off.'];
const kAskThen = ['Should I ask {him} on a date?', 'Should I ask {b} out? My knees are jelly!'];
const kSaysYes = ['A date? With you? Yes, yes, YES!', 'I thought you would never ask!', 'Yes! Wait, let me brush my hair.'];
const kDateRule = 'Help one of us, and we go on a date that day!';
const kNotYet = ['You are right. First I practise my jokes.', 'Good idea. I will comb my hair first.'];

const kDateAsk = ['It is our date! Where should we go?', 'Date day! I put on clean socks. Where to?', 'I am so excited! Where should we go?'];

/// What is said on each date, wherever it is.
const kSceneLines = <String, List<String>>{
  'picnic': ['I made nine sandwiches. One is for you.', 'Best picnic ever! Hello, ant.'],
  'dance': ['You step on my feet so nicely!', 'Spin me! Wheeee!'],
  'stars': ['That star is ours. I called it Steve.', 'I counted twelve stars. Then I got sleepy.'],
  'umbrella': ['One umbrella, two noses. Perfect!', 'I like rain when you are here.'],
  'carve': ['Now everyone knows that we like us!', 'Your letter and my letter. Best word ever.'],
  // Getting the house ready.
  'sweep': ['So much dust! I found my other shoe.', 'I sneezed eleven times. All clean!'],
  'paint': ['Yellow walls! And a yellow nose. Oops.', 'I painted the wall. And the cat. Sorry, cat.'],
  'bed': ['A very small bed for very small feet!', 'I tried the bed. My legs stick out.'],
  'swing': ['I tested the swing. For an hour.', 'Higher! I mean, it works fine.'],
  'curtains': ['Curtains with crabs on them. Of course!', 'The crabs wave when the wind blows!'],
  'plant': ['Grow, little flowers! Please hurry.', 'I sang to the flowers. They like jazz.'],
  'song': ['La la la! I made myself sleepy.', 'I know one song. It is about soup.'],
  'bake': ['I baked forty biscuits. Now there are six.', 'Too many biscuits? No such thing!'],
};

/// What is said on a date at each building.
const kPlaceLines = <String, String>{
  'HUT': 'So cosy! Your elbow is in my ear.',
  'DOCK': 'Our feet in the water. A fish said hi!',
  'BOAT': 'Row, row! We go in circles. I love it!',
  'SHELL': 'Listen! The shell says you are nice.',
  'WELL': 'I made a wish. It already came true.',
  'FARM': 'The hen likes you. I like you more.',
  'BARN': 'We jumped in the hay. Now I am itchy!',
  'HOUSE': 'I baked you a cake. It is a bit flat.',
  'GARDEN': 'This flower is for you. The bee is free.',
  'DEN': 'Shh! The fox is asleep. So cute!',
  'CABIN': 'Warm soup and you. I need no more.',
  'SWING': 'Push me higher! I can see your house!',
  'LODGE': 'Two hot cocoas, please. With a big hat of cream!',
  'DAM': 'The beaver gave us a stick. How sweet!',
  'MILL': 'The wheel goes round, and so does my head.',
  'CANOE': 'We tipped over. Twice! Best date ever.',
  'BRIDGE': 'We dropped two sticks. Yours won!',
  'FORT': 'I will guard you! From that butterfly.',
  'TOWER': 'So high up! May I hold your hand?',
  'CASTLE': 'I bowed to you. Then my crown fell off!',
  'STATUE': 'I stood very still too. Did you laugh?',
  'CAVE': 'I said "I like you". So did the cave!',
  'MINE': 'I found a gem! But you sparkle more.',
  'IGLOO': 'Brrr! Lucky that you are so warm.',
  'TUNNEL': 'So dark! Is that your hand? Good.',
  'BELL': 'Ding dong! My heart does that too.',
  'KITE': 'Our kite flew the highest of all!',
  'BALLOON': 'We are flying! Do not look down. I looked.',
  'WINDMILL': 'It waves at us! Wave back!',
};

const kMoveInAsk = ['Five dates! {b}, shall we live together?', 'I miss you when I sleep. Live with me, {b}?'];
const kWhichHouse = ['Yes! But where? In your house or mine?', 'YES! Which house should we take?'];
const kOneHouse = ['Yes! I will bring my pillow. And my frog.', 'YES! I packed my bag last week!'];
const kMovedIn = ['Home sweet home! I lost a sock already.', 'Our own home! I will never leave the sofa.', 'We live here now! Come and visit us!'];

const kNoHouse = ['We want to live together. But where?', 'We love each other! We just have no house.'];
const kTooSmall = ['We dream of a little one!', 'A little one would be so nice!'];
const kTooSmallThen = ['But look: our house is too small.', 'But where would the bed go? No room!'];
const kBuildAsk = 'Can you build a bigger house? Fill the yellow squares!';
const kBuildAskAnywhere = 'Can you build a bigger house? It looks like this!';
const kBuildAskSmall = 'Can you build us a house? Fill the yellow squares!';
const kBuildAskSmallAnywhere = 'Can you build us a house? It looks like this!';
const kBuildLater = ['No hurry! We will wait here.', 'Take your time. We play cards.'];

const kGotHouse = ['You built it! It is SO big! Thank you!', 'Our new house! I ran through every room!'];

const kNestAsk = ['There is room for a little one! Shall we?', 'One bed is still free. For a little one?'];
const kNestYes = ['Hooray! We have so much to do!', 'Really? I am so happy I could hop!'];
const kNestRule = 'Help one of us each day, and we get the house ready.';
const kNestNotYet = ['Good idea. We will nap a little more first.', 'No hurry. We are very good at waiting.'];
const kNestDay = ['Thank you! What should we do today?', 'So much to do! What is first today?', 'You choose! What should we do?'];

const kLittleFirst = ['Listen! Someone is laughing in the fog!', 'Do you hear small feet? I do!'];
const kLittleThen = ['A little girl! She has your nose!', 'A little boy! He has your nose!'];
