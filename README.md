# Mr. Wordler

**A cosy word-tile game for families.** Draw letters into your rack, drag them onto the board, and every real word you spell grows your village on a tiny shared planet called Letterra. Clear the fog, find villagers and treasure, build a Farm by spelling FARM, and climb with your family from the Sunny Shore to the Great Lantern at the North Peak.

Flutter / Dart, Android first. Still being tested with friends and family.

<p>
<img src="docs/journey/20-now-play.jpg" width="190" alt="Play: the planet, turning on its own">
<img src="docs/journey/23-now-words.jpg" width="190" alt="Words: building on the board">
<img src="docs/journey/24-now-closeup.jpg" width="190" alt="The same words up close on the planet">
<img src="docs/journey/22-now-fair.jpg" width="190" alt="The Letter Fair island">
</p>

**How it got here:** [the journey of Mr. Wordler](docs/JOURNEY.md), with pictures from every stage: what we added, what we took out, and what was hard.

## Why I made it

I've always loved **Bananagrams**, word puzzles, and anything that challenges language skills. Mr. Wordler started as a **solo version** I could play anytime, because word games genuinely help with spelling, learning new meanings and growing your vocabulary. It has since grown into something the whole family can play together.

## What's in it

- **Your village (Words).** A 500 x 500 board with a 10-letter rack, a letter bag, Swap and Shuffle. Every row and column of two or more letters must be a real word. Words clear the fog, and the further you get from the shore, the longer the words need to be.
- **The planet.** The same board drawn as a round world. Zoom in and your words stand as clay blocks. 29 building words (HUT, FARM, MILL, CASTLE, IGLOO...) each build only in their own region.
- **Explore.** Chests, golden squares, riddle stones, landmarks, shrines, and 20 villagers who move in, get a name and make wishes. The Journey page shows what's next in each region.
- **Every day.** A Daily puzzle with a secret word and clues, a Word of the day, and a Word to learn: a four-card lesson that goes into your own word book.
- **Family.** Several players can share one phone, or each person can use their own phone and join with a family code. Your family's harbors sit side by side on the planet. You share a family word (guess letters, two tries a day), send letter gifts and cheers (there's no open chat), build roads that join villages, and light the Lantern together.
- **The Letter Fair.** Seven small games to play with family or with Mr. W: Word Bridge, Tug of Words, Bottle Words, Duck Pond, Helter Skelter, Big Balloon and Picture Post.
- **Coins, XP and Mr. W's Shop.** Streak freezes, tile colours your family can see, and Swap packs.
- **Made to be gentle.** Big readable fonts (Lilita One and Atkinson Hyperlegible), text size and Reduce motion settings, no failure screens in the village, and word levels from Sprout (young readers) to Wordsmith.

## Building it

```
flutter pub get
flutter run
```

- `flutter analyze` and `flutter test` (958 tests, about 5 minutes) run before every commit.
- Playing as a family online needs a Firebase project. Without `android/app/google-services.json` the app still builds, and Family online just says it isn't switched on.
  - Setup steps: [firebase/SETUP.md](firebase/SETUP.md).
  - The Firestore rules: [firebase/firestore.rules](firebase/firestore.rules).
  - `tool/family_server/` plays eight family members against those rules on local test servers.
- [CLAUDE.md](CLAUDE.md) is the detailed set of working notes: every spec, what each file does, and the known open items.

## How it's made

Each feature starts as a numbered spec. It's drawn as mock-up boards on a design canvas and approved there. Then it's built one spec at a time, each on its own branch, with [Claude Code](https://claude.com/claude-code). Every build goes onto real phones and is checked before it's merged. More in [the journey](docs/JOURNEY.md#how-we-work).

## Credits

- Fonts: Lilita One and Atkinson Hyperlegible (SIL Open Font License).
- Fair pictures: Microsoft Fluent Emoji (MIT).
- Word list: built from SCOWL.
- Sounds and music: made in code by `tool/make_sounds.dart`.
