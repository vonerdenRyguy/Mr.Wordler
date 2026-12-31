# The journey of Mr. Wordler

How a solo Bananagrams-style puzzle turned into a family game on a tiny planet. The pictures are real phone screenshots from each stage, unless a caption says otherwise.

- **First commit:** August 2024
- **Specs built so far:** about 40, nearly all of them between October and December 2026
- **Commits:** over 400
- **Tests:** 958

[Back to the README](../README.md)

---

## 1. Where it started (2024 to 2025)

A single board of tiles. You got a pile of letters, dragged them onto a grid, and won when every letter was used in one connected set of real words. Later came a menu with modes: Daily, Time Attack, Theme Rush, Free Play, and the one that mattered most in the end, **Infinite Estate**. That was a board that never ends, where certain "magic words" (FARM, WELL, BARN...) became buildings.

<p>
<img src="journey/00-first-grid.jpg" width="200" alt="The first board: a green grid and a rack of brown tiles">
<img src="journey/01-menu-2026-10.jpg" width="200" alt="The old orange menu with a photo of tiles">
<img src="journey/02-village-words-2026-10.jpg" width="200" alt="Infinite Estate: words on a green grid">
</p>

*An early board, the old menu, and Infinite Estate (the last two from October 2026, before the redesign).*

## 2. One look for the whole app (October to November 2026)

The first design specs gave every screen the same chunky style: cream wooden letter tiles, warm colours, big buttons, and two bundled fonts chosen to be easy to read. The village got an **angled view** where buildings stood on raised letter blocks. Coins, a Word of the day, and a themed Daily puzzle with a secret word arrived too.

<p>
<img src="journey/03-home-spec03.jpg" width="200" alt="The new Home in the chunky style">
<img src="journey/04-angled-village.jpg" width="200" alt="The angled village view with stone path slabs">
<img src="journey/05-swipe-pages.jpg" width="200" alt="Home as Me / Play / Family swipe pages">
</p>

*The new Home, the angled village, and Home as swipe pages (Me, Play, Family), modelled on the tabs of games like Clash Royale.*

## 3. A game for families (November 2026)

The big change of direction: Mr. Wordler became a **cooperative word game for families**, aimed especially at kids and older players. We built it in steps:

1. **Word levels**, from Sprout to Wordsmith, so a seven-year-old and a grandparent can play the same Daily.
2. **A whole family on one phone**, with each person keeping their own village.
3. **Accounts and a family code** (Firebase). Anyone under 13 signs in without an email, and a grown-up in the family has to say yes to every new member.
4. **A family word online.**
5. **Helping each other:** letter gifts and ready-made cheers, never open chat.
6. **A Town Square** the family built brick by brick. It was later replaced by the Lantern.

## 4. Explore: the hook (November 2026)

After playing it, the honest verdict was "good but not engaging". So the hook became **exploring** rather than collecting. Words now clear a soft fog, and the rings further out need longer words. Special squares wait in the fog: chests, golden squares, boulders, shrines, landmarks. **Villagers** move in when you reach them, get a name from you, and make small wishes ("a word about water").

<p>
<img src="journey/06-explore-fog.jpg" width="200" alt="The village with fog and ring colours">
<img src="journey/07-island-map.jpg" width="200" alt="The first island map overview">
<img src="journey/08-villager-moves-in.jpg" width="200" alt="Naming a villager who just moved in">
</p>

*Fog in the village, the first island map, and naming a new villager.*

## 5. Letterra, the family planet (late November 2026)

The flat island became a **tiny round planet**. Each family member gets a harbor on the Sunny Shore and climbs inward through bands (Meadow, Whisper Woods, Ribbon River, Ruin Hills, Echo Mountains, Cloud Cap) toward the Great Lantern at the North Peak. Neighbours' villages sit side by side. Fog anyone clears is cleared for everyone. A word that touches a family member's word builds a **road** between your villages, and the clouds over the top only open once the whole family is joined.

<p>
<img src="journey/09-first-globe.jpg" width="200" alt="The first globe on Home">
<img src="journey/10-planet-closeup.jpg" width="200" alt="Planet close-up with letter blocks and houses">
<img src="journey/30-design-canvas-boards.jpg" width="620" alt="Design canvas boards for the One planet spec">
</p>

*The first globe and the planet close-up. On the right are mock-up boards from the design canvas for the "One planet" spec: every feature was drawn like this and approved before any code was written.*

## 6. Real words only, a better dictionary, buildings by region

- **Real words only.** Every run of two or more letters, across and down, must be a real word. Letters that aren't part of one look unsure, with a dashed edge and a slight tilt.
- **A new word list** of 57,000 words, built from SCOWL with rude words removed. Every word has a one-sentence, kid-safe meaning.
- **Buildings by region.** Any word counts anywhere, but HUT builds on the Shore, MILL by the River, IGLOO in the Mountains.

## 7. The Letter Fair (late November to December 2026)

Things to play *together*. **Word Bridge** (build a secret word turn by turn), **Tug of Words** (a timed race), **Bottle Words** (a daily word guess), **Duck Pond**, **Helter Skelter** (a word ladder), **Big Balloon** (a family word chain that lasts a week) and **Picture Post** (spell a word from picture clues). Each works with Mr. W, passing one phone around, or across phones online.

<p>
<img src="journey/13-fair-first.jpg" width="200" alt="The first Letter Fair: a list of game cards">
<img src="journey/22-now-fair.jpg" width="200" alt="The Fair today: an island with a flag per game">
</p>

*The Fair as a list of cards, then as an island with a flag for each game.*

## 8. Tidying up (December 2026)

A design audit against polished mobile games cut a lot of clutter: the red End button, extra chips, page dots, and duplicate buttons. Then came coins and XP with **Mr. W's Shop**, a five-page welcome, the **Journey** page (what's next in each region), the **Villager Album**, story pages for each region (riddle stones and a Lore Book), **Word to learn** lessons, and the family word as a hangman-style guessing game.

<p>
<img src="journey/11-before-audit.jpg" width="200" alt="Play before the audit">
<img src="journey/12-after-audit.jpg" width="200" alt="Play after the audit">
</p>

*Play before and after the audit.*

## 9. Where it is now (10 December 2026)

<p>
<img src="journey/20-now-play.jpg" width="160" alt="Play">
<img src="journey/21-now-me.jpg" width="160" alt="Me: profile, Today, Explore">
<img src="journey/23-now-words.jpg" width="160" alt="Words">
<img src="journey/24-now-closeup.jpg" width="160" alt="Planet close-up">
<img src="journey/25-now-planet.jpg" width="160" alt="Planet zoomed out">
</p>

*Play, Me, Words, the planet close-up, and the planet zoomed out.*

---

## Added and taken out

Plenty of things were built and later removed. That's normal here: each one taught us something.

| Taken out | Why | What replaced it |
|---|---|---|
| Free Play, Theme Rush, Time Attack on Home | Too many modes, none of them the heart of the game | The village, the Daily and the Fair |
| The angled Village view | The planet became the one picture of your village | Words to build, Planet to see it |
| The Island map page | The flat island became a planet | The planet itself |
| Town Square bricks | The shared planet gave the family a bigger goal | Roads, the clouds opening, and the Lantern |
| The Discovery Journal | Progress was listed in two places | One Journey page |
| Homes / Portfolio, the old score chip | Left over from the property-game days | XP levels and coins you can spend in the Shop |
| The red End button | Leaving shouldn't feel like losing | The back arrow pays your coins |
| Family map buttons, page dots, extra chips | Clutter | A plain, readable Family page |
| Separate pictures for each Fair game | The Fair became one island picture | Scenes drawn in code |
| A turned Words board and square island rings (spec-40) | Words on turned harbors read backwards, and the coast looked wrong | Each harbor reads its own way up (spec-41) |

## What was hard

- **Not engaging at first.** The early village was pleasant but had no pull. Exploring (fog, regions, villagers, things to find) was the answer, not more resources to collect.
- **Never breaking someone's village.** Every rule change had to keep old saves working. There are now 11 save versions, each with a migration. One early build of "Real words only" made a player's BARN building vanish, which had to be repaired by hand from a backup. Since then, words already standing are *kept* when a rule changes, and phones are backed up before any build that touches saves.
- **Moving villages onto a planet.** Old villages had to slide onto a harbor, then outward when the planet grew, without a single letter ending up in the sea. One village had piers hanging over the Deep until `landOnShore` learned to rescue it.
- **The far side of the planet was upside down.** People whose harbor is on the other side of the globe saw their village (and their words) upside down. First we tried turning the whole board and reshaping the coast (spec-40). That made words read backwards, so it was rejected. Spec-41 gave each harbor its own "way up" instead, changing nothing for the harbors already in use.
- **Speed.** The board is 500 x 500, so only the squares in view are built. The planet draws ground, grass and letter blocks as one draw call each. Even so, zooming the globe felt slow for a while, and it was reworked more than once.
- **Families online, safely.** Children sign in without an email, a grown-up approves every member, and children only type once a grown-up allows it. The server rules are checked by a script that plays eight family members against local test servers. That script found real bugs: writes made at the same instant were refused, and an empty-list check blocked the very first step of a game.
- **The build machine.** An older Android Gradle setup (AGP 7.3, Kotlin 1.9) meant pinning some packages. Release builds failed until the resource checks were switched off (the "corrupted SDK" was never corrupt). OneDrive kept locking build folders, and Gradle needed a special temp folder to start at all.
- **Looks.** Early mock-ups were called "AI slop" (fairly). The rule became: get it working first, then make it look good. Several art passes followed (painted planet, building sprites, villagers drawn in code), and a proper art direction is still to come.

## How we work

1. **Design.** Every feature is drawn as mock-up boards on a design canvas, next to real screenshots of the app as it is today. Choices that weren't spelled out are listed as "guesses", and each one is approved or changed.
2. **Spec.** The approved design becomes a numbered spec (`spec-NN-*.md`) with a commit order and a manual check list.
3. **Build.** A fresh [Claude Code](https://claude.com/claude-code) session builds one spec on its own branch. `flutter analyze` and the full test suite run before every commit.
4. **Check on real phones.** The build goes onto two Samsung phones in a test family, and the check list is walked through with screenshots.
5. **Merge.** Only after an OK from a person who has seen it working. Fresh screenshots then go back onto the canvas for the next design round.

## Still to come

- Sea friends: friendly sea creatures that bring the letters your family sends you.
- Day and night, seasons, and story quests from Mr. W.
- A real art direction, possibly with a human artist for a few key pieces.
- Before a public release: a release signing key, a privacy review, and a lawyer's look at the under-13 sign-up step.
