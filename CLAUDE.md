# Mr. Wordler

A Bananagrams-style word tile game (Flutter/Dart). Draw letter tiles from a
pool into a rack, drag them onto a board to form connected, dictionary-valid
words. The main mode is a village builder: magic words become buildings.
Repo: `vonerdenRyguy/Mr.Wordler`.

**Ignore `build/` and `.dart_tool/`** when exploring this codebase — both are
Flutter-generated output (already gitignored), not source.

## How we work

- The user designs features in the Claude app's design tool, which writes
  a numbered spec (`Desktop\MrWordlerScreenshots\specs\spec-NN-*.md`).
  A fresh Claude Code session builds one spec at a time on its own branch,
  in the spec's commit order, running `flutter analyze` + the tests that
  touch the change before every commit (see Testing); puts it on the phone; walks the user through the
  spec's manual check list; and merges to master only on the user's OK.
  Before installing a build that touches saves, back up the phone's
  `shared_prefs/FlutterSharedPreferences.xml` (`adb exec-out run-as
  com.example.namer_app cat ...`).
- After a merge, fresh screenshots go into a new dated folder under
  `Desktop\MrWordlerScreenshots\` for the next design session.
- Phone: Samsung SM S926U (`flutter run -d R5CX213D2EJ`). If `flutter
  devices` says "not authorized", the user must tap "Allow USB debugging".
- **Building for the phone from Claude Code's shell** (found 2026-11-14):
  `adb` isn't on PATH; it's at
  `%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`. Gradle fails with
  `Unable to establish loopback connection` unless
  `JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=<a folder outside Temp>`
  is set (`%USERPROFILE%\.gradle\sock` works). If Gradle then hits
  `AccessDeniedException` under `build\app\intermediates\merged_native_libs`
  (OneDrive again), delete that folder and rebuild (if it names other
  folders under `build\`, delete all of `build\`). Building in the main
  folder needs Windows Developer Mode (plugin symlinks); it's on since
  2026-11-17. `flutter build apk
  --debug` then `adb install -r build\app\outputs\flutter-apk\app-debug.apk`
  updates the app and keeps its save.
- The phone's text size is 1.15, so `fits one screen` has to hold there,
  not just in the 390x844 test.
- OneDrive sometimes locks `build/unit_test_assets`; `rm -rf` it and
  re-run `flutter test`.

## Model choice

Before starting a task, say in one line whether it needs Opus (new feature
design, architecture, tricky bugs) or Sonnet (building from a spec, tests,
installs, small fixes). If I'm on the wrong one, tell me to switch with
`/model`.

## Current state (as of 2026-12-25)

Built from specs 01-39, spec-41 and the planet fixes at the end of this list, **all merged to master** (except spec-40, see Known open items). Specs 04 and 05 were
merged together on 2026-11-14 after Ryan checked them on the phone
(spec-05's branch sat on top of spec-04's):
- **spec-01:** Infinite Estate's 10-tile rack with balanced refill
  (`lib/game/balanced_draw.dart`), Swap, and village save
  `saveVersion` 2 (v1 21-letter racks migrate once on load).
- **spec-02:** `LetterTile` (cream wooden tiles, Lilita One) and
  word-landing feedback (`tileLandingProvider`, banner, haptic).
- **spec-03:** one look for the whole app (see Design system), Home,
  start pages, the shared 10x10 game layout with a Leave confirm.
- **spec-04** (branch `spec-04-see-your-village`, merged):
  - **Angled Village view** (`lib/village/iso_village_view.dart`): every
    word on its own squares; magic words are raised letter blocks with
    their building sprite on top, other letters are stone path slabs.
    Tap a building or word for a card with what it means
    (`village_cards.dart`, `DefinitionService`). Switching views keeps
    the same center cell and zoom (`iso_math.dart`). A "Build your first
    building" helper shows until there's one.
  - Word scanning keeps repeats (`currentWordRuns`), so two WELLs are two
    buildings.
  - **Coins:** +10 the first time each building is built; 1 free Swap per
    visit (2 with a Farm) (`lib/village/village_rewards.dart`).
  - **Free Play and Theme Rush are removed.** Their stored data
    (`leaderboardEntries`, `themeRushBestSeconds`) is left in storage.
  - Home fits one screen with a live picture of your village; "Daily
    Estate Challenge" is now **"Daily puzzle"** everywhere it's shown.
  - **Settings:** Text size (Normal/Large/Extra large) and Reduce motion
    (`lib/settings/settings_controller.dart`), How to play.
- **spec-05** (branch `spec-05-word-of-the-day`, cut from spec-04's
  branch, merged). The spec was drafted by Claude Code
  from spec-04's outline, not from the design canvas; its `Decisions I
  guessed` table lists the ten choices Ryan approved as written.
  - **Themed Daily** (`lib/daily/daily_puzzle.dart`, `daily_themes.dart`):
    each UTC day has a theme (8 themes x 16 words, in order) and a secret
    word from it. The 21 letters are the secret word plus a balanced fill,
    dealt through `GridConfig.initialRack` with **no draw pool and no
    Swap**. The Daily no longer reads the dictionary to start
    (`bonus_word_picker.dart` is gone).
  - **Clue** button in Swap's place (`ClueButton` in `game_layout.dart`):
    3 free clues a day (first letter; the meaning, or the last letter when
    offline; the whole word), saved per day in `dailyChallengeData` so
    leaving doesn't hand them back. `SecretWordStrip` above the board
    shows the theme and one slot per letter.
  - **Secret word bonus:** prize step up one (as before) plus 20/15/10/5
    coins for 0-3 clues (`secretWordCoins`), only if the word is on the
    board at the winning Check. Player-facing text says `secret word`;
    saved JSON keeps the old `bonusWordFound` / `bonusWordsFound` names.
  - **Word of the day** (`lib/daily/word_of_the_day.dart`, 120 bundled
    words with meanings in `assets/words/word_of_the_day.json`): a card
    on Home (the village picture is now 150px to make room), and +10
    coins once a day for having the word spelled in your village
    (`word_of_the_day_controller.dart`, key `wordOfDayData`). The reward
    shows as a SnackBar, not the word-landing banner, so it also works for
    a word that was already on the board.
- **spec-06 word levels** (branch `spec-06-word-levels`, merged to
  master 2026-11-15 after Ryan's phone check; it also carries the
  Portfolio text fix from `tidy-portfolio-text`). Step 1 of the
  family game (see "Product direction").
  - `lib/settings/word_level.dart`: `WordLevel` sprout / explorer /
    builder / wordsmith, each with a `WordLevelInfo` (letters 8/12/16/21,
    board 6/8/10/10, clue ladder, leftover letters allowed, clock or not).
    Saved as `wordLevel` by `SettingsController`; unset = Wordsmith.
  - `dailyPuzzleFor(date, level)`: same theme for everyone; Wordsmith is
    byte-for-byte the old puzzle; Sprout words (3-4 letters, with
    meanings) are in `lib/daily/daily_easy_words.dart`.
  - The Daily round reads everything from the level: Sprout has no
    Check/Give up and ends when the hidden word is spelled
    (`finishOnSecretWord`), Explorer wins with 2 letters left
    (`dailyCheckOutcome`), neither shows a clock.
  - `WordLevelScreen` (Settings > Word level; also shown before a brand
    new player's first Daily, from `HomeScreen._openDaily`).
  - "Hear the word" on the Sprout result uses `flutter_tts` through
    `wordSpeakerProvider` (`lib/dictionary/word_speaker.dart`). Pinned to
    4.0.2: newer versions need Kotlin 2 / compileSdk 36, which this
    project's Gradle setup (AGP 7.3, Kotlin 1.9.24) can't build.
  - Home's village picture is `Expanded` around a `MinHeightBox`
    (`lib/ui/min_height_box.dart`), so Home fills exactly one screen
    whenever its content fits and only scrolls at very large text.

- **spec-07 a family on one phone** (branch `spec-07-family-one-phone`,
  merged to master 2026-11-15 after Ryan's phone check). Step 2
  of the family game.
  - `lib/players/players.dart`: up to 6 `Player`s (id, name, color),
    `playersProvider`, and `PlayerKeys.prefix`. **Every per-player save
    key is `PlayerKeys.of('key')`**: portfolioData, modeStatsData,
    dailyChallengeData, wordOfDayData, infiniteEstateVillageSave,
    wordLevel. The first player's prefix is empty, so the pre-spec-07
    save *is* player one (no migration); others are `p2_`, `p3_`...
    Each controller reads the prefix once when created, and its provider
    watches `currentPlayerIdProvider` so it is rebuilt on a switch. A
    new per-player save must do both. Text size, Reduce motion, dark
    mode and the definition cache stay shared.
  - `lib/players/family_word.dart`: the family word (key
    `familyWordData`, shared by the phone). `recordPlayed` (called from
    the Daily's `_finish`) uncovers a player's share; `guess` finds it
    early (20 coins each, else 10); coins are `owed` per player and paid
    by `claimFamilyCoins` (`family_widgets.dart`) when they next hold
    the phone, after `PortfolioController.ready`.
  - `main.dart` `AppRoot`: `WhoIsPlayingScreen` when there are 2+
    players and `playerPickedProvider` is false, else `HomeScreen`
    keyed by player id.
  - Screens: `lib/screens/players_screens.dart` (Who's playing, Add /
    change player, Pass the phone) and `family_screens.dart` (Family
    word, The family, Visit a village: look only).
  - One player alone sees nothing new except Settings > "Players on this
    phone".

- **spec-08 accounts and a family code** (branch `spec-08-family-online`,
  merged to master 2026-11-16 after Ryan's phone check). Step 3 of the
  family game; the first step with a server.
  - **Firebase** project `mr-wordler` (Ryan's Google account, free Spark
    plan): Authentication (Google, email link, anonymous) and Firestore
    (nam5). `firebase/firestore.rules` is what's published;
    `firebase/SETUP.md` lists every console step. Packages: firebase_core
    3.10.0, firebase_auth 5.4.0, cloud_firestore 5.6.0, google_sign_in
    6.2.1, app_links 6.3.0. minSdk is 23.
  - `android/app/google-services.json` is **gitignored**; download it
    from Project settings > Your apps (the browser pane can't save
    downloads). Without it the app builds and Family online says it isn't
    switched on (`firebaseReady`).
  - **Hosting** serves `firebase/hosting/`: `.well-known/assetlinks.json`
    (debug key's SHA-256) is what makes emailed sign-in links open the
    app; `finishSignIn/` is a fallback page. Deploy is Ryan's to run
    (`npx firebase-tools login`, then `deploy --only hosting` in
    `firebase/`); Claude Code's shell isn't allowed to.
    `pm get-app-links com.example.namer_app` shows "verified" when right.
  - `lib/online/`: `FamilyBackend` (interface + codes, in
    `family_online_models.dart`), `FirebaseFamilyBackend` (each player has
    a named FirebaseApp, the first uses the default one),
    `FakeFamilyBackend` for tests, and `FamilyOnlineController`
    (`familyOnlineProvider`, saved per player as `familyOnlineData`).
    Signing in reads the account's saved family (`savedFamilyId`).
  - Rules of the game: birth month and year first (only the year is
    kept); under 13 signs in anonymously and never gives an email; only a
    grown-up starts a family; **every** new member asks and a grown-up in
    the family says yes; a code preview shows only the grown-ups' names.
    Codes are a word + 4 digits from 2-9 (BEAR 4821).
  - Screens: `lib/screens/family_online_screens.dart`, reached from
    Settings > Family online and the family page. A finished Daily marks
    the player as played (`markPlayed`).
  - Before going public: privacy policy, a lawyer's look at the under-13
    consent step, a release key (its SHA-1/256 into Firebase and
    assetlinks.json), a real package name.

- **spec-09 family word and family map online** (branch
  `spec-09-family-word-online`, merged to master 2026-11-16 after the
  Pixel check; Child 1 finishing the word on the Samsung waits for a
  later day). Step 4 of the family game.
  - In an online family everyone plays the online family's word (the
    spec-07 word for the UTC day). Finishing the Daily uncovers your
    share of the hidden letters; the last to play uncovers the rest, so
    order never matters. A guess can find it early (+20 coins each, else
    +10), collected on each person's own phone. Family streak.
  - Server: `families/{fid}/days/{dayKey}` (`found`, `solved`,
    `solvedEarly`, `solvedBy`, `streak`), changed only in the
    `changeDay` transaction (`uncoverShare`, `solveByGuess`). Member docs
    gain `buildings`, `newBuildings`, `newOn`.
  - The family map shares **buildings only**: one plot per member around
    a Town Square marked "coming later"; tap a plot for its buildings and
    "new today". Buildings are sent when Home loads your village
    (`syncBuildings`; a brand-new village sends once even when empty).
  - Screens: `lib/screens/family_word_online_screens.dart`.
- **spec-10 helping each other** (branch `spec-10-helping`, cut from
  spec-09's, merged 2026-11-16 after a check on the Pixel and the
  Samsung). Step 5 of the family game.
  - **Letter gifts:** 3 a day per giver (`kGiftsPerDay`), free. They land
    in the receiver's village rack as bonus tiles past the 10
    (`addGiftLetter`), at most 5 a visit, with a gold stripe that follows
    the letter (`GridRackView.stripes`). A box says who sent them, with
    "Say thank you" (the `thanks` sticker).
  - **Asking:** one letter a day on your own plot (member `wants` /
    `wantsOn`); anyone can answer, and a gift of that letter that day
    answers it.
  - **Cheers:** 12 big stickers with a word each (`kStickers`), no typed
    text anywhere. The "From your family" card on Home and its page
    list gifts, cheers and open requests.
  - Server: `families/{fid}/notes/{id}` (kind gift/cheer, from, to, day,
    letter or sticker, about); create-only, deleted by sender or
    receiver; the controller watches today and yesterday and cleans up
    older ones. Claimed gift ids are kept per player in
    `familyOnlineData.claimedGifts`. Rules in `firebase/firestore.rules`
    (published 2026-11-16).
  - Code: `lib/online/helping.dart`, `lib/screens/helping_screens.dart`.
- **spec-11 Home as swipe pages** (branch `spec-11-home-pages`, merged
  2026-11-16 after a check on both phones). Ryan asked for a less
  cluttered Home, like Clash Royale's swipeable tabs.
  - `HomeScreen` is a `PageView` of **Me | Play | Family**, opening on
    Play, with `PageDots` and a slim `HomeTabBar` (`lib/ui/home_nav.dart`;
    swiping is the main way around). Play: village picture, Daily card
    (calendar tile, theme, level chip), Time Attack card. Me: level ring,
    word of the day, four squares (Word journal, My properties, My stats,
    Word level). Family: banner, family word, "From your family", two
    squares (online: Family map + Cheer someone; one phone: The family +
    Pass the phone); no family yet: "On this phone" / "On different
    phones". The Family tab's red number counts new help items.
  - Boxes fill the page with `_grow(flex, min)`: an `Expanded` around a
    `MinHeightBox` whose min grows with text size, so big text scrolls
    (never a scroll bar) instead of squeezing. Must fit one screen on the
    Samsung at 1.15 (tested at 411x891).
  - **Mr. W's tips** (`lib/screens/home_tips.dart`, `homeTipFor`): at most
    one per page, only when useful; the X hides it for the day
    (`hiddenTips`); Settings > Show tips (`showTips`). First-time "Swipe
    to look around" card (`homeIntroSeen`). All three keys are per phone.
    Tests that pump `MyApp` call `skipHomeIntro()` /
    `goToHomePage()` from `test/home_test_helpers.dart`.

- **spec-12 game feel** (branch `spec-12-game-feel`, merged 2026-11-16
  after Ryan's phone check). Came out of the research note
  `Desktop\MrWordlerScreenshots\research\2026-11-16-what-games-do.md`.
  - **Sound** (`lib/sound/sound_service.dart`): audioplayers 6.1.0 (builds
    with AGP 7.3). Sounds and three music loops are generated by
    `dart run tool/make_sounds.dart` into `assets/sounds/`. `soundProvider`
    (`play(Sfx)`, a music stack `enterMusic`/`leaveMusic`), `MusicScope`
    per screen (village from the root, Daily, Time Attack),
    `SoundLifecycle` pauses in the background, `playSfx(context, ...)`
    for plain widgets. Silent under `FLUTTER_TEST`; tests override
    `soundBackendProvider` with `FakeSoundBackend` (`test/sound_test.dart`).
    Mixes with other audio and doesn't follow the silent switch.
  - Settings: Music / Sounds switches + volumes (per phone; keys
    `musicOn`, `musicVolume`, `soundsOn`, `soundsVolume`).
  - **Reward moments** (`lib/ui/reward_moment.dart`, `showRewardMoment`):
    word of the day, family word coins, and the new-building moment
    (ribbon, drop-in, Hooray!). Coins are paid *before* it opens; Collect
    only animates them into its own counter.
  - **Play page:** pages fill the screen and the top bar / tip / dots /
    tabs float over them (measured; pages read `MediaQuery.padding`).
    Village backdrop, gold PLAY (Daily until played, then the village),
    round Daily (red !) and Time Attack badges.
  - `ChunkyButton` bounces; `ChunkyCard` without `onTap` has no outline
    or lip (soft shadow) so tappable things stand out.
  - Low-latency sounds must `stop()` before each `play()`: Android's
    SoundPool player otherwise resumes the finished stream at its old
    volume (fixed in spec-12b).
- **spec-12b calmer Me** (merged 2026-11-16). Ryan found Me and Family
  crowded. Me is a profile: avatar in a big level ring, name, points to
  next level; word of the day as one strip (+10 / Done); one row of
  `_RoundButton`s: Journal, Homes, Stats, Word level. Family's clean-up
  comes with spec-13 (Town Square board D121).
- **spec-13 Town Square** (branch `spec-13-town-square`, merged with
  spec-14 on 2026-11-17 after Ryan's Pixel check). Step 6 of the family
  game; online families only (Ryan: shared devices are for kids, not
  grown-ups).
  - `lib/online/town_square.dart`: six buildings (`kSquareBuildings`),
    bricks (Daily +3, family word +5, new village building +2, gift or
    cheer +1; at most 5 at once), goal `squareGoal` = 15 x members (min
    30; `--dart-define=SQUARE_TEST_GOAL=n` for a test build), a weekly
    vote (`SquareVote`, closes when all voted or Monday UTC). Pure change
    functions `settleSquare` / `addSquareBricks` / `pickSquareBuilding`.
  - Server: `families/{fid}/square/state`, changed only in
    `changeSquare` transactions; `bricks` only goes up (finished buildings
    move bricks to `spent`) so the rules can check it. Rules published
    2026-11-16.
  - The online Family page is `TownSquarePage`
    (`lib/screens/town_square_screens.dart`, art in `square_art.dart`);
    "We built it!" (`celebrateSquare`, +15 coins) shows once per phone,
    counted in `familyOnlineData.squareSeen`.
- **spec-14 building art and wallpaper** (branch `spec-14-building-art`,
  merged 2026-11-17 after Ryan's Pixel check; Samsung not checked).
  Canvas boards H141-H144.
  - Raised letter blocks are back (spec-13's ground lots were undone).
  - Buildings are drawn in code (`lib/village/building_art.dart`,
    `paintBuilding`), covering their word's whole run of blocks: a window
    per letter, door on the middle one. Crossing building words: the later
    one covers the longest stretch not already used
    (`VillageScene.buildingCells`); `buildingDepth` orders buildings so
    one in front always draws after. Taps use `buildingOutline`. The
    sprites in `assets/village/buildings/` are only used for tap cards now.
  - Wallpapers (`lib/ui/wallpaper.dart`): `pattern` behind every
    `WordlerScaffold` page and the offline Family page; `hills` behind Me
    and `ModeStartView`. Home's floating bars show the same picture
    (`WallpaperSlice`).
- **spec-15 Explore** (branch `spec-15-explore`, merged 2026-11-19 after
  Ryan's phone check). Fog, island rings, special tiles, XP.
  - `lib/explore/island_map.dart`: `IslandMap` (deterministic from seed),
    `Ring` (meadow/forest/river/hills/mountains/coast), `SpecialTile`,
    `SpecialKind`, `ShrineKind`, `LandmarkKind`. Ring boundaries: Meadow
    ≤12, Forest 13–28, River 29–31, Hills 32–50, Mountains 51–75.
    `reachableCellCount` for explored-fraction. 4 shrines, 4 landmarks,
    plus chests, golden squares, boulders in every ring.
  - `lib/explore/fog.dart`: `FogMap` (Uint8List bit-set), `clearAround`,
    `canSee`, `isCleared`, `exploredFraction`.
  - `lib/explore/explore_controller.dart`: `minLength(Ring, WordLevel)`,
    `_processExploreRewards` in `InfiniteEstateScreen` clears fog, finds
    specials, awards XP (3/cell, +5 first, +2 rare letter, ×2 golden,
    boulder +10 XP, landmark +50 coins).
  - **XP replaces score chip** (`lib/portfolio/level_info.dart`,
    `levelInfoForXp`): `_VillageActionBar` shows Lv N + XP bar; level-up
    triggers `showRewardMoment` (once per level, persisted in `_levelTreats`).
  - **Fog overlay** on both Words view (`cellOverlay` / `canDropAt` on
    `GridBoardView`) and Village view (`IsoVillagePainter` fog diamonds +
    ring tints). Save v3 adds `fogBits`, `foundSpecials`, `totalXp`,
    `levelTreats`; migrates v2 saves.
  - **Hint button** (1/visit, 3 with Shrine of Sight): shows minimum word
    length for nearest fog-edge ring. `_HintButton` widget in
    `infinite_estate_screen.dart`.
  - **Island map page** (`lib/screens/island_map_screen.dart`): full-screen
    overview with ring colors, fog overlay, special dots; tap to jump.
    Map icon in the village top bar.
  - **Discovery Journal** shows found landmarks (`_LandmarkEntry` in
    `discovery_journal_view.dart`, `foundLandmarks` parameter).
  - Old pre-spec-15 landmark stars (golden-angle formula from
    `lib/village/landmark.dart`) removed from `GridTileWidget`,
    `GridBoardView`, `VillageScene`, and `IsoVillagePainter`; `_landmarkOrder`
    is kept only for the Bridge jump menu.

- **spec-16 Villagers** (branch `claude/spec-16-villagers-83d9b3`, merged
  2026-11-20 after Claude Code walked it on the Pixel; Samsung not checked).
  Spec: `Desktop\MrWordlerScreenshots\specs\spec-16-villagers.md`.
  - 12 villagers are a special tile on the island map (`SpecialKind.villager`,
    ids `v0`..`v11`, placed last from `seed ^ 0x16F` so older specials don't
    move; the first is 4-8 squares from home). A letter of any valid word on
    their square brings them home (`_processVillagers`), also for a word
    already on the board: reward moment, then a naming sheet (4 ready names
    or any typed name, max 12 letters).
  - `lib/villagers/`: `Villager`/`VillagerBook` (`village_book.dart`, saved in
    the village save, **saveVersion 4**), `Wish` kinds topic/length/letter/
    place by word level (`wish.dart`), 8 bundled topic lists
    (`topic_words.dart`, checked against the word list in a test),
    names, `VillagerWalkers` (slab-only strolling; ticker runs only when
    villagers exist and Reduce motion is off).
  - A wish met = +1 heart, +5 coins, +10 XP; next wish the next Daily day;
    5 hearts = best friend + one-time 25 coins. Card (Rename, Another idea,
    Different wish) and Your villagers page: `lib/screens/villagers_screens.dart`
    (`VillagerHost` is implemented by the village screen).
  - Faint outlines of unfound specials now show through fog in Words view
    (`GridBoardView.cellMarker`) and Village view (`SpecialMarker`), and on
    Home's picture. Bridge menu lists found landmarks and shrines.
  - Not done: homes and jobs (later spec). Move-in needs a word of 3+
    letters (changed after the spec-16 merge); it can still fire on CAT
    while CATS is being built.

- **spec-17 real words only** (merged to master 2026-11-22 on Ryan's OK,
  **without the phone manual check**). Spec:
  `Desktop\MrWordlerScreenshots\specs\spec-17-real-words-only.md`. Rule:
  every run of 2+ letters, across and down, must be a real word.
  - `settle()` in `lib/game/word_runs.dart` returns `BoardWords`
    (`settledRuns`, `badRuns`, `looseCells`). A letter is settled when every
    run through it is a real word; only runs whose letters are all settled
    count (buildings, fog, XP, specials, villagers, wishes, word of the day,
    banner and haptic). `currentWordRuns()` returns settled runs;
    `looseCells()` and `returnLooseToRack()` are new on the controller.
  - Loose letters look unsure (dashed coral outline, slight tilt); tapping
    one opens the Not-a-word card naming the bad run.
  - Leaving the village sends loose letters back, with a note on the next
    visit. Old saves tidy once: **saveVersion 5**, `tidiedLoose` (and
    `looseNote`).
  - **Fixes after the first build** (merged 2026-11-23 after Ryan's Samsung
    check; the first build had made a BARN building vanish):
    - The tidy-up only takes **stray** letters (`BoardWords.strayCells`:
      loose and in no real word at all). A letter shared by two real words
      never moves, and neither do found-special, villager or kept-word
      squares.
    - **Kept words** (`keptRuns` in the save): on an old village's first
      load every real word already standing is recorded; `settle(..., kept:)`
      still counts it (so its building stays) until a letter of it moves
      (`pruneKept`). Kept words shift with the board in `shiftVillage`.
    - **Letter bag** (`GridGameState.bag`, saved as `bag`, widget
      `lib/ui/letter_bag.dart`): the rack never grows past 10. Returned
      letters, gifts (no gold stripe any more) and chest letters wait in the
      bag ("+23" chip under the rack, tap to swap one in). A used rack
      letter pulls from the bag before anything is dealt from the pool. Old
      oversized racks restore into the bag.
    - Samsung repair done by hand (2026-11-23): BARN's letters were put
      back from the pre-spec17 backup by editing the prefs XML; the Pixel
      was never connected to compare.
- **spec-18 Letterra planet** (merged 2026-11-23; **commits 7 and 8 of the
  spec are NOT built**: the whole-planet screen / story / Regions page, and
  the online slots + `reach` sync + rules). Spec:
  `Desktop\MrWordlerScreenshots\specs\spec-18-letterra-planet.md`.
  - `lib/letterra/planet.dart`: bands by round distance from the Lantern
    (250,250) (**spec-22 D made these bigger; see there**): North Peak 0-6,
    Cloud Cap 7-20, Echo Mountains 21-44, Ruin Hills 45-64, Ribbon River
    65-68, Whisper Woods 69-94, Meadow 95-116, Sunny Shore 117-124, the Deep
    125+. 8 harbor slots at distance 120,
    `slotAngle(s)=s*pi/4`, join order `kSlotOrder=[0,4,2,6,1,5,3,7]`; open
    bays around empty slots are sea (`isBay`). `IslandMap.letterra(...)`.
  - **Save v6**: `planetSlot`, `migratedFrom`. `moveToLetterra` shifts an old
    village (board, fog, everUsed, villager homes, kept words) onto harbor 0,
    and `landOnShore` (`village_save_migration.dart`) then slides it inland
    until **no letter is on the sea**; it also runs on every load of a v6
    save, which is how the Samsung's piers over the Deep were rescued.
    Sea and bays refuse new tiles. Band chip in the village.
  - **Home is a globe** (`lib/letterra/globe_view.dart`, `globe_painter.dart`):
    a true sphere with a perspective camera that tilts as you zoom (zoom 1 =
    whole planet, max 7). Board cell <-> sphere: lat = 90 * (1 - d/120)
    (`boardToSphere` / `sphereToBoard`). Drag spins (only when there are
    several villages or you are zoomed in, so a lone globe lets swipes reach
    Home's pages), pinch or +/- zoom, tap a village to go in. Zoomed in it
    draws the village's own letters as tiles on the curved ground
    (`GlobeVillage.letters`, `magicRunsOn` colours building runs). Land is a
    quadtree of lat/lon tiles drawn as ONE `drawVertices` call with cached
    cell kinds; `GlobeDetail.coarse` while moving. Ryan said zooming still
    felt slow and not great (2026-11-23): Home layout options H301-H304 are
    on the canvas (dive / three stops / postcards), waiting for his pick.
    `tool/globe_shots_test.dart` renders PNGs, `tool/globe_perf_test.dart`
    times the painter (neither is in the normal suite).
  - Time Attack is gone from Home (its start page is still reachable in
    tests); Me gained a Villagers button.

- **spec-18b planet mode and port** (branch `claude/fervent-margulis-dd1ea6`,
  merged to master 2026-11-23 after Ryan's Pixel check; Samsung not
  checked). Spec:
  `Desktop\MrWordlerScreenshots\specs\spec-18b-planet-mode-and-port.md`.
  - Painted planet (map texture + sprite sheet, `globe_art.dart`). Home's
    planet turns by itself (`HomeTurn`, off under tests through
    `homePlanetTurnsProvider`); no drag or zoom there. A tap opens
    `PlanetScreen` (spin, zoom, tap a village to dive). `PlanetData` gives
    the other players on the phone their own harbors, in the picture only.
  - **Port** (`lib/letterra/port.dart`, `port_view.dart`): pier, boat and
    flag on sea squares only, facing the letters. In no save; moves nothing.
  - **Gold star** (`gold_star.dart`; save `starStart` / `starDone`): only
    villages born after this. Until a word covers it no word counts (the
    letters stay, shown unsure); after that it is a plain mark forever.
    `startCellProvider` is set only by the village.
  - **Something to find** (`something_to_find.dart`): planet mode's glow and
    card for the nearest unfound special, never saying what it is. "Show me"
    opens the village centered there (`InfiniteEstateScreen.focusCell`).
  - **New region** (`lib/explore/regions.dart`; save `bandsReached`): +15
    coins and a reward moment once per region. Shore and Meadow never; an
    older save fills in quietly on its first visit.
  - `tool/port_star_shots_test.dart` and `tool/planet_mode_shots_test.dart`
    render PNGs to `build/shots`.

- **spec-22 One planet** (Ryan's playtest, 2026-11-23; plan in
  `specs/spec-22-one-planet.md`). **Part A merged** to
  master 2026-11-24 after Ryan's Pixel check (Samsung not checked): the Daily is a bright
  card on Me until played (red ! on the Me tab), then one quiet line; Play is
  only the planet and My village; the village's Hint button is gone; the Shrine
  of Sight makes three things glow in planet mode (`thingsToFind`,
  `PlanetData.finds`, `GlobeView.glowCells`). Parts B-E (empty harbors, Words +
  Planet only, bigger regions, buildings by region: any word anywhere, only
  some become buildings) wait for boards. The Letter Fair (spec-21) is
  merged (see below).
- **spec-22 B and C: Words to build, Planet to see it** (branch
  `spec-22bc-words-and-planet`, cut from `spec-22c-closeup-test`; **merged**
  to master 2026-11-27 on Ryan's OK after the Pixel install; Samsung and
  Paul's profile not checked). Spec:
  `specs\spec-22bc-words-and-planet.md`, boards L341-L349.
  - **The angled Village view is gone.** The village screen has two modes,
    Words and planet (`_ViewMode`); `PlanetScreen` is gone too. "My village"
    opens Words; Home's planet tap opens the village screen on the planet
    (`startOnPlanet`). Words' **Planet** button and the planet's **Build**
    button (zoom 3 up, `kBuildZoom`) keep the same square both ways.
  - **Close-up** (`GlobeView.closeUp`, max zoom 12): clay blocks for ordinary
    words, bright blocks for building words, loose letters pale with a dashed
    coral edge. Houses stand beside their word (`homesOf`, drawn before the
    blocks so no letter is ever hidden; half size in crowded spots).
    `lib/letterra/street.dart`: `kStreetZoom` 7, `streetHit` (villager, block,
    building, nearest letter within 28 px), `StreetVillagers` (walk only while
    in view, still with Reduce motion).
  - New building: the planet swoops in, it drops into place, coins paid before,
    back to Words (`_newBuildingMoment`). Building and word cards say **Build
    here**.
  - New sprites (farm, tower, bridge, garden, house, blank flag) in a 384 px
    sheet (`tool/globe_art/`).
  - **Visiting** another player (`VisitVillageScreen`) is their planet
    close-up, look only: cards without Build here.
  - **Waiting shores:** the planet draws all eight harbors as land
    (`kAllHarbors`); each empty one has a small dock and a blank flag, and a
    tap gives "Room for family" with Invite family (`RoomForFamilyCard`).
    Drawing only: `isBay` / `isSeaIndex` still refuse tiles there.
  - What the old view still lent the rest: `lib/village/village_layout.dart`
    (`walkableCells`, `lettersCenter`, `VillagerSprite`, `SpecialMarker`,
    `paintVillagerFigure`) and `words_camera.dart`. `VillageArt` now only
    loads `buildings.json` for the tap cards' pictures; the sprites in
    `assets/village/buildings/` are no longer drawn.
  - `tool/one_planet_shots_test.dart` renders PNGs to `build/shots/op-*.png`.

- **spec-21 Letter Fair and Word Bridge** (branch `spec-21-letter-fair`,
  merged 2026-11-28 after Ryan's Pixel check; Samsung not checked). Spec:
  `specs\spec-21-letter-fair.md`; hand-over notes
  `specs\spec-21-build-notes.md`. The first "play together" game.
  - **Word Bridge** (`lib/fair/word_bridge.dart`): two players share a
    secret 4-7 letter word (length from the lower word level,
    `bridgeLengthFor`), each with 5 hidden letters; turns lay 1-3 letters
    as planks; no set answer, any real word that fits finishes it. Hint
    (meaning, then a letter from your own hand), Try another way (once).
    Mr. W plays a seat himself (`mrWMove`). Words: `words.txt` 4-7 letters
    plus `assets/words/bridge_words.json` (meanings; still thin, about
    100 per length is the goal).
  - Coins 10 (5 with Mr. W) for the first 3 bridges a UTC day, never
    twice (`FairController.claim`, key `PlayerKeys.of('fairData')`, which
    also counts `bridgesBuilt`).
  - **One phone:** `fairPhoneProvider` (key `fairPhoneData`, per phone),
    "Pass to Leo" through `PassPhoneScreen`; the other collects on their
    next fair visit.
  - **Online:** `families/{fid}/bridges/{uidA_uidB_n}`
    (`lib/online/bridges_online.dart`, `watchBridges` / `startBridge` /
    `changeBridge` / `deleteBridge`). After 20 h, or if the partner left,
    "Ask Mr. W to help" plays their turn. Done bridges are deleted after 7
    days. Rules **published 2026-11-28**.
  - **Fair page** (`lib/fair/fair_screen.dart`, picture
    `assets/fair/fair.jpg`) opens from the Games badge above My village on
    Play; its red number is `fairWaitingProvider`.
  - **Footbridges** (`lib/letterra/footbridge.dart`): up to 3 wooden
    footbridges over the Ribbon River in front of a harbor, one per bridge
    built with a person. Picture only.
  - Not done: the river picture re-render (no planks/letters), more word
    meanings, the Rules Playground checks in the build notes.

- **spec-22 D a bigger planet** (branch `spec-22d-bigger-planet`, merged
  2026-11-28 after Ryan's Pixel check; Samsung and Paul's profile not
  checked). After the check, in Words: the bag chip sits beside the level
  (`LetterBagChip(compact: true)`), the sea is always blue, and below
  `farScale` 0.45 `GridBoardView` paints the board in one go (`_FarBoard`,
  one drop target; board letters can't be dragged or tapped out there).
  Spec:
  `specs\spec-22d-bigger-planet.md` (drafted by Claude Code from spec-22's
  outline; Ryan approved its 10 guessed decisions as written).
  - **Bands** (`planet.dart`): North Peak 0-11, Cloud Cap 12-36, Echo
    Mountains 37-79, Ruin Hills 80-115, Ribbon River 116-119 (still 4 deep),
    Whisper Woods 120-166, Meadow 167-206, Sunny Shore 207-220
    (`kShoreEdge`), the Deep 221+. Harbors at `kHarborDistance` 213.
    `kPlanetGrow` (213/120) multiplies `kBuildZoom`, `kStreetZoom`,
    `kCloseUpMaxZoom` and `kGlobeMaxZoom`, so letters up close are as big as
    before; trees and hills on the globe grow with it too.
  - **Save v7** (`moveOutward` in `village_save_migration.dart`): a v6
    village slides straight out by as much as its harbor moved (93 squares
    for harbor 0), as one piece, then `landOnShore`. v5 saves go straight to
    the new harbor. Every screen migrates saves as it reads them, so other
    players' villages in the picture move too. `test/bigger_planet_test.dart`
    checks Ryan's and Paul's real Pixel villages
    (`test/fixtures/pixel_villages_2026_11_28.json`, letters only).
  - **More to find:** about 3x chests and golden squares, 20 villagers
    (`v12`..`v19` in the Hills and Mountains), and four of your own along the
    Meadow in front of your harbor (`m0`..`m3`, chest/golden). Old ids keep
    their kinds. About 12 squares to the nearest find on average up each
    climb (gaps up to ~31).
  - **Painted map** re-rendered by `tool/globe_art/make_map.py` (3072 px,
    covers board 5-495 = `kMapFrom`/`kMapSpan`), which squeezes each new
    band back onto its old one so the painting matches.
  - **Misty empty harbors:** soft puffs round the dock and flag, drifting as
    the planet turns; they lift once (1.4 s) when someone joins
    (`GlobePainter.liftingMist`), at once with Reduce motion.

- **spec-22 E buildings by region** (branch `spec-22e-buildings-by-region`;
  merged 2026-11-29 after Ryan's Pixel check; Samsung and Paul's profile not
  checked). Spec: `specs\spec-22e-buildings-by-region.md`.
  - **Rule:** any real word counts anywhere, but a building word builds only
    in its own region: the band most of its letters stand on (tie: the one
    nearer the shore, never the Deep). `regionOfRun` / `buildingAt` in
    `lib/village/magic_word.dart`.
  - **25 building words** (`kMagicWords`, each with `band` and a Journal
    `clue`): Shore HUT DOCK BOAT SHELL; Meadow WELL FARM BARN HOUSE GARDEN;
    Woods DEN CABIN SWING LODGE; River DAM MILL CANOE BRIDGE; Hills FORT TOWER
    CASTLE STATUE; Mountains CAVE MINE IGLOO TUNNEL. Cloud Cap gets its own
    with spec-19. The Daily and word-of-the-day lists still contain some of
    the new words; their tests now only keep out the original 8
    (`kOriginalBuildings`).
  - **Save v8:** `keptBuildings` (every building standing at the migration,
    found by `buildingWordRuns` without the dictionary) stays a building
    wherever it is until a letter of it moves (`pruneKept`, shifted by
    `shiftVillage`); `regionsDone`. `computeStructures(runs, kept:)` and
    `magicRunsOn(letters, kept:)` take the kept list.
  - Cards say where a building builds ("Builds by the River"); a building
    word in the wrong region says "MILL is a River building. Spell it by
    the River to build it." The Journal lists buildings by region with a
    clue and empty boxes for each unbuilt one, "Reach the River to see 4
    new buildings" for regions not reached yet. Every building of a region:
    +50 coins and "Region complete!" (`regionDoneCoins`). The Well chip
    reads Free / Used.
  - 17 new sprites (cells 37-53 of `assets/globe/sprites.png`, now
    3072x2688; `GlobeSprite.hut`..`tunnel`), drawn by
    `tool/globe_art/sprites.html` (`python tool/globe_art/make_sprites.py`). Building
    cards without a card picture show the sprite, and Journal clues show it
    as a grey shape (`lib/letterra/sprite_picture.dart`; the icon until the
    art is loaded). `tool/region_buildings_shots_test.dart` renders
    `build/shots/e-*.png`.
  - Not done from the spec: the new-region moment shows a line of text, not
    grey shapes and a tap through to the Journal.

- **spec-23 a better dictionary** (branch `spec-23-better-dictionary`; merged
  2026-11-30 after Ryan's Pixel check; Samsung and Paul's profile not checked). Spec: `specs\spec-23-better-dictionary.md` (Ryan approved
  its 10 guessed decisions as written).
  - **Word list** `assets/words/words.txt` (57,343 words; the old
    `lib_assests/words.txt` and the `spell_check_on_client` package are
    gone), made by `tool/dictionary/make_words.py` from SCOWL size 50
    (american + british + english, a-z only; sources in
    `tool/dictionary/sources/`): drops words wordfreq never sees (Zipf < 1),
    two-letter words not in an everyday list, and rude words (LDNOOBW +
    `hand_bad_words.txt`, minus `not_bad_words.txt`, plus their -s/-ed/-ing...
    forms, `is_rude`). Every word the game names is always kept. One plain
    lookup: `lib/dictionary/word_list.dart` (`loadWordList`, `isWord`).
  - **Save v9:** words already standing are kept (`keptRuns`) when the
    save's own history (`everWords`, `discoveredWords`, kept words) knew
    them, so nothing on a board goes loose; `settle()` counts a kept run as
    real even if the new list lacks it (Paul's MAIS and SLEE).
  - **Meanings** `assets/words/meanings.json`: one kid-safe sentence per
    word, written by Claude Haiku 5.5 through
    `tool/dictionary/make_meanings.py` (`sample` / `submit` / `collect`,
    Message Batches, run by Ryan with his own key on 2026-11-30; 14 written
    by hand). `DefinitionService` looks up hand-written meanings (word of the
    day, Word Bridge, Sprout words), then meanings.json
    (`lib/dictionary/local_meanings.dart`), then the cached website, then
    dictionaryapi.dev.

- **spec-19 Letterra together** (branch
  `claude/spec-19-letterra-together-98ba23`; merged 2026-11-30 on Ryan's OK
  after looks at both phones. The first road, the clouds opening, the Lantern
  and the weekly goal were checked by tests only). Spec:
  `specs\spec-19-letterra-together.md`. Online families only; a one-phone
  family stays as before.
  - **Harbors:** family members are neighbours (`kSlotOrder` is now
    [0,1,7,2,6,3,5,4], replacing spec-18's), taken by join order in a
    transaction (`families/{fid}/planet/slots`,
    `lib/online/planet_slots.dart`); at most 8 people (`FamilyFull`).
  - **Save v10** (`claimedRoads`, `wallSeen`, `lanternSeen`, `landSlots`,
    `familyCleared`, `held`): a village slides to its own harbor as one piece,
    never turned (`moveToHarbor`, `lib/letterra/slide.dart`;
    `FamilyPlanet.moveIn`, `lib/online/family_planet.dart`), with a copy kept
    in `infiniteEstateVillageSave_beforeSlide`. Changes to the saved village
    made outside the village screen take turns (`_inTurn`). A village that was
    never built in (old empty save) starts like a new one: clear patch and
    gold star.
  - **Shared land:** each member writes only `land/{uid}` (settled letters,
    fog, buildings, villager names, Farm and Well), at most once a minute
    (`lib/online/land_sync.dart`). Family letters show in Words and on the
    planet, can't be moved, and can be spelled through; cleared fog is shared;
    nothing a family member does can break your word (`held`,
    `lib/village/village_words.dart`, `settle(fixed:, held:)`). Family letters
    count only once your village stands on your own harbor.
  - **Roads** (`roads.dart`): a word that touches a member's letter joins the
    two villages once: +30 coins each, a visiting villager, and their Farm or
    Well works for you.
  - **Cloud Cap:** in a shared family it refuses tiles until everyone who
    played in the last 7 days is joined by roads (+50). On your own, your
    first word to reach it opens it. BELL, KITE, BALLOON and WINDMILL build
    there (they borrow older pictures until an art pass).
  - **Great Lantern** (`lantern.dart`): a pane for each person; a light word
    on your pane lights it (others may light one for someone away 3+ days);
    all lit gives +100 coins and a badge.
  - A **weekly goal** vote (fog, buildings or words; +20 coins). The Town
    Square is retired (`square/state`; its screens are removed). This spec's
    Family page was replaced by spec-24's.
  - `--dart-define=CLOUDS_TEST=open`: clouds and panes are open on that phone
    only; letters and buildings placed there are real.
  - **Found by testing after the build, all fixed:** the server refused writes
    made at the same instant (every transaction now retries, `_inOneStep`); a
    shared phone could send the first player's village before "Who's
    playing?" (`loadPlayers` in `main`); the rules allowed 20 building kinds
    for 29.
  - **Rules** published 2026-11-30 (by Claude Code, when Ryan asked).
  - `tool/family_server/` (see its README) plays eight members through the
    real server code and rules on local test servers; run it after changing
    the rules or the Firebase backend. `test/family_playthrough_test.dart`
    plays whole families on the fake server.

- **spec-24 a plain Family page** (branch `spec-24-plain-family-page`;
  merged 2026-11-30 on Ryan's OK after the Pixel check; Samsung not checked
  or installed). Spec: `specs\spec-24-plain-family-page.md` (boards
  FS1-FS5; Ryan approved its 10 guessed decisions as written). No pictures
  or wallpaper on the tab, no Mr. W tip.
  - **One page for both kinds of family** (`lib/screens/family_page.dart`,
    `FamilyPageView`); every line of text is worked out in
    `lib/online/family_page_lines.dart` (pure, tested). It replaces
    `FamilyPlanetPage` and Home's old Family boxes.
  - **Online, top to bottom:** join card (grown-ups only), name and streak,
    today's family word (Play / Guess), a line per person (region, played
    today; Open for a new gift or cheer, Send for a request), This week (from
    day one), and **Toward the Lantern**, which appears once anyone reaches
    the Ruin Hills (or a road, open clouds or a lit pane).
  - **One phone:** word (Play / Pass) and a line per player; no week or
    Lantern.
  - **Two names a line** from 5 people, or when one a line doesn't fit (the
    page measures after layout); a red dot marks someone waiting.
  - A person's **region** is the furthest one with fog they cleared or a
    letter of theirs (`regionOf`; `landRegion` once per land).
  - Seen gifts and cheers: `seenNotes` in `familyOnlineData`, set by opening
    From your family. Once seen, the tab has no way back to that page until
    something new arrives (Ryan knows).
  - Members are listed in the order they joined (the Firebase backend sorts
    them by `joinedAt`).
  - The Town Square buildings can now only be seen in the Journal.
  - **For the family minigames:** their one full-width button goes directly
    under Today's family word.

- **spec-25 / 25b Tug of Words** (branch `spec-25-tug-of-words`; merged
  2026-12-01 on Ryan's OK, **without a phone check** (installed on both
  Pixel profiles only; Samsung not installed)). Specs:
  `specs\spec-25-tug-of-words.md` (first, turn-based, replaced) and
  `specs\spec-25b-tug-race.md` (what is built). A Letter Fair game.
  - **Countdown race, not turns:** both seats get the same 7 letters and play
    one timed round each (Sprout/Explorer 90 s, Builder/Wordsmith 60 s). Each
    word pulls the rope 1-3 (`stepsFor`, by word level and length). The
    second player sees the first's pulls replayed at the same seconds
    (names, no words). Most pulls wins; tie is "Dead even!". Hint is free,
    Shuffle, Pause; leaving asks first. Rope: 9 squares (`ropeSquares`).
  - `lib/fair/tug_of_words.dart` (pure rules: `TugGame`, `TugRules`,
    `TugWords`), `tug_screen.dart` (ready/round/over/end),
    `fair_controller.dart` (`mrWTugs` in `fairData`, `fairPhoneTugs` key,
    `kMaxOpenFairGames` 6, `playTogetherLine`). Coins 10 (5 with Mr. W) share
    Word Bridge's cap of 3 finished fair games a UTC day (`'tug:<id>'`).
    Mr. W's round is made at deal time and also plays an away partner's round
    online after 20 h or if they left. Old turn-based saves are skipped, not
    errors.
  - **Online:** `families/{fid}/tugs/{id}` (`lib/online/tugs_online.dart`);
    each side is written once by its owner. Rules **published 2026-12-01**;
    `tool/family_server` checks it (91 pass).
  - **Family page:** a "Play a game together" button directly under the
    family word opens the Fair; further games go in the Fair, not on the
    page.
  - Known: Word Bridge's online / Mr. W bridges on the partner's turn have no
    way to be opened from the Fair (older bug).

- **spec-26 Bottle Words** (branch `spec-26-bottle-words`; merged 2026-12-02
  on Ryan's OK, **without a manual phone check** (installed on both Pixel
  profiles only; Samsung not installed)). Spec:
  `specs\spec-26-bottle-words.md`. The daily word guess, a Letter Fair game.
  - **Rules** (`lib/fair/bottle_words.dart`, pure): `bottleLevelFor`
    (Sprout 4 letters / 7 tries / first letter shown; Explorer 5 / 7;
    Builder and Wordsmith 5 / 6), `bottleWordFor(day, letters, list)` (day 0
    is 2026-12-01 UTC, same word for everyone), `markGuess`, `BottleGame`
    (a refused guess costs no try), `BottleResult`, `bottleChoices`.
    Guesses are any 4-5 letter word of `words.txt`; answers are
    `assets/words/bottle_words.json` (511 four, 461 five letters, hand-picked
    from `tool/dictionary/make_bottle_words.py` candidates; the hand list is
    `bottle_keep.txt`, so re-running never changes the words).
  - **Save:** `fairData` gains `bottle` (`BottleSave`, `lib/fair/bottle_save.dart`),
    `bottlesOpened`, `bottleSentDay`, `fromFamily` (`FamilyBottle`). Coins:
    +10, +5 if it opened itself, outside the fair's 3 a day
    (`claimBottle`); a bottle from family pays like a fair game
    (`claimFamilyBottle`, counts in the 3).
  - **Screen** `lib/fair/bottle_screen.dart` (`BottleScreen`, `familyId`
    for a received bottle): tap-letter keyboard, A-Z best marks, opened page
    with meaning, Hear the word (4-letter), "Your family" lines, Send a bottle.
    The Games badge counts `bottleWaitingProvider` too; the Family page's
    "games waiting" line still uses games only (`fairWaitingGamesProvider`).
  - **Family:** one phone reads each player's `fairData` (`bottleResultOf`,
    `sendPhoneBottle`); online a member's `bottle` field and `bottle` notes
    (`watchBottles`, `deleteNote`, `FamilyOnlineController.sendBottle` /
    `shareBottle`; unopened bottles are skipped by the two-day clean-up; at
    most 3 waiting). Rules **published 2026-12-01**; `tool/family_server`
    checks it (107 pass).
  - Not done: a splashing Gulp (the picture only bobs), a share card.

- **spec-27 Duck Pond** (merged 2026-12-02 after Ryan's phone check on the
  Pixel; Samsung not installed). Spec: `specs\spec-27-duck-pond.md`. A Letter
  Fair game: 8 ducks carry letters, keep exactly 3 words (3+ letters), "I'm
  done" sends them; a word only one player picked is gold (doubles stars). No
  winner, the family's stars are added up.
  - `lib/fair/duck_pond.dart` (pure rules: `pondFor`, `starsFor`, `revealOf`,
    `PondSave`), `duck_pond_screen.dart`; 400 ponds in
    `assets/words/duck_ponds.json` made by `tool/dictionary/make_ponds.py`
    (day 0 = 2026-12-01 UTC, day n uses pond n mod 400).
  - Coins: +10 once a day for today's pond (`claimPond`, outside the fair's
    cap); "Another pond with Mr. W" +5 inside the 3-a-day cap
    (`claimExtraPond`). Mr. W plays when you are alone.
  - One phone: `fairPhonePonds` key (`FairPhonePondController`). Online:
    `families/{fid}/ponds/{day}` with `picks` per member, written once each;
    rules **published 2026-12-02**; `tool/family_server` checks it (122 pass).
    Cleaned up after 7 days. The Games badge counts `pondWaitingProvider`.
  - Not done: the ducks don't swim or splash yet (picture only).

- **spec-28 Helter Skelter** (merged 2026-12-02 on Ryan's OK after the Pixel
  check of both profiles; Samsung not installed). Spec:
  `specs\spec-28-helter-skelter.md` (Ryan approved its 12 guesses). A Letter
  Fair game: a word slide from a top word to a bottom word, one letter changed
  per step, every step a real word not already on the slide; the family builds
  it together, 3 or 4 letters.
  - **Rules** (`lib/fair/helter_skelter.dart`, pure): `SkelterGraph`
    (neighbours, `stepsTo`, `everydayStepsTo`), `Slide`/`SlideStep`,
    `addStep` (refusals: not a word, not one letter, already on slide, two in
    a row until 12 h, finished), `starsFor` (par: 3, par+2: 2, more: 1),
    `hint` (the letter, then a closer word), `mrWStep` (closer 4 in 5),
    `newSlide`, recent pairs kept to 100. Sizes by the phone's lowest levels:
    any Sprout 3 letters par 3, Explorers 4/par 4, Builders and Wordsmiths
    4/par 5. Words: `assets/words/skelter_words.json` from
    `tool/dictionary/make_skelter_words.py` (+ `skelter_drop.txt`).
  - **Coins** +10 (+5 with Mr. W) inside the fair's 3-a-day cap (`slide:<id>`);
    `FairData` gained `mrWSlide`, `slidesSeen`, `mrWSlidePairs`.
  - **Modes** (`SkelterMode`): Mr. W (alone), phone (`fairPhoneSlide` key,
    Pass to X), online (`families/{fid}/slides/{id}`, ids `s1`, `s2`...,
    steps array of word/by/at; the client writes `at`; recent pairs are
    derived from the family's slides). Rules **published 2026-12-02**;
    `tool/family_server` checks it (144 pass). Finished slides cleared after
    7 days. The Games badge counts `slideWaitingProvider`.
  - Screen `lib/fair/skelter_screen.dart`, picture `assets/fair/skelter.jpg`.
  - Found by the server check: the rules' slice of an empty steps list was
    refused (`steps[0:0]`), so the first step was denied until it was guarded.
  - Not done: no sliding animation (picture only).

- **spec-29 Big Balloon** (merged 2026-12-02 on Ryan's OK after a Pixel check
  of the alone flow; the two-person online lift-off was covered by tests and
  `tool/family_server` only; Samsung not installed). Spec:
  `specs\spec-29-big-balloon.md` (Ryan approved its 12 guesses). A Letter Fair
  game: the family's week-long word chain (Mon-Sun UTC, `weekKeyOf`).
  - **Rules** (`lib/fair/big_balloon.dart`, pure): each link is 3-8 letters
    starting with the last letter of the one before; one link a day per person
    (`addedToday` also looks at the `prev` balloon); the week's theme (the
    villagers' 8 topics in turn, animals from 2026-11-30) weighs 2 sandbags,
    other words 1; goal `goalFor(people)` = max(8, 4 x people)
    (`--dart-define=BALLOON_TEST_GOAL=n` for a test build). An unfinished
    balloon carries into the next week (`rollWeek`, `carried`). Hands of 8
    letters seeded with a theme word (`dealFor`), Hint (meaning, then the next
    letter glows), New letters free. Words: `assets/words/balloon_words.json`
    from `tool/dictionary/make_balloon_words.py`.
  - **Coins:** +15 to everyone who added a link to the balloon when it lifts
    off (`liftOffPayees`, `claimBalloon`, key `balloon:<id>`), outside the
    fair's 3-a-day cap. A finished balloon stays as `prev` of the next so
    everyone still sees their lift-off moment; family modes start the next
    balloon next Monday, alone it starts right after Hooray.
  - **Modes** (`BalloonMode`): alone with Mr. W (adds one after yours, only
    when alone; `fairData.mrWBalloon`), one phone (`fairPhoneBalloon`, Pass to
    X), online (`families/{fid}/balloon/current`, `watchBalloon` /
    `changeBalloon` transaction; the doc also holds derived `bags` and `days`
    because rules can't add up a list). Rules **published 2026-12-02**;
    `tool/family_server` checks it (171 pass).
  - **Screen** `lib/fair/balloon_screen.dart`, picture `assets/fair/balloon.jpg`
    with painted sandbags. Payoff after a link: letters pop in, "+N sandbags!",
    balloon and bar rise (`_payoff`; instant with Reduce motion). The fair card
    shows what someone else just added (`balloonFeedLine`). Games badge counts
    `balloonWaitingProvider`.
  - Not done: no real rising animation beyond a small lift, no share card.

- **UI cut list** (merged to master 2026-12-07 on Ryan's OK, after the A53
  check by screenshot; 806 tests). From a visual audit against Clash Royale /
  Wordscapes (notes and before/after in
  `Desktop\MrWordlerScreenshots6-12-07-audit\`). The red **End** button
  and its dialog are gone: the back arrow leaves and pays the growth coins
  (`_leaveVillage`, 1 per 20 points) with a SnackBar; Android's own back does
  not pay. The village's house-count chip is gone and only one first hint
  shows (gold-star card before the "Build X" chip). Page dots on Home are gone.
  Me has Journal / Villagers / Homes only; **Stats moved to Settings** as
  "My stats" (Word level was already there). The empty Family card is snug.
  The Daily stays on Me (moves with a planned "Today" card). Still wanted:
  streak flame, "Today" card, "My village" naming the next goal, Shuffle.

- **spec-30 Picture Post** (merged to master 2026-12-07 on Ryan's OK; Pixel
  installs only, no Samsung check). Spec: `specs\spec-30-picture-post.md`.
  A Letter Fair game: one player gets a word, sends 1-2 pictures as the clue
  (6 offered), the other taps letters to spell it. `lib/fair/picture_post.dart`
  (pure rules), `post_screen.dart`; 183 Fluent-emoji pictures in
  `assets/fair/pictures/` (MIT; keep the license in About before going
  public). Modes: Mr. W, one phone (Pass to X), online
  (`families/{fid}/posts/{id}`). The online rules are **published** (checked 2026-12-07: the live rules' SHA-256 equals `firebase/firestore.rules`, so every game's rules are live). `tool/family_server` checks them.
- **spec-32 coins, XP and Mr. W's Shop** (merged 2026-12-07; spec
  `specs\spec-32-coins-xp-shop.md`). The "day" is now the phone's **local**
  calendar day (Daily, word of the day, family word, Fair daily limits; server
  day keys are each phone's own date). Length bonus on new squares' XP (5
  letters +4, 6 +8, 7 +14, 8+ +20); every Fair game pays 2 XP per coin.
  **Shop** (`lib/shop/`, `lib/screens/shop_screen.dart`, key
  `PlayerKeys.of('shopData')`, Shop button on Me): streak freeze 40 coins
  (hold 2), tile colours Mint/Sky/Rose 60, Lilac 90, Swap pack 20. Empty
  harbors keep a free strip inland until someone takes them ("Saved for a
  friend"). Vacant lots were removed.
- **spec-33 friends test build** (merged 2026-12-07; spec
  `specs\spec-33-friends-test-build.md`, v0.1.0+1, `kAppVersion`).
  - **Release builds work**: AGP 7.3's aapt2 can't read Android 35's
    resource table, so `android/build.gradle` disables the libraries'
    `verify*Resources` tasks (the "corrupted SDK jar" was never corrupt).
    Friends' build: `flutter build apk --release --split-per-abi` (arm64
    about 36 MB), signed with the debug key; `rm -rf build` fixes OneDrive
    stale-intermediates errors.
  - Five-page welcome (`HomeIntroCard`, gated by `homeIntroSeen`; Settings >
    Replay the welcome), Today strip on Play (streak flame, Daily and word
    ticks), rack Shuffle, Swap packs, Settings > Send feedback (copies a note,
    sends nothing), new launcher icon (`tool/icon/make_icon.py`).
  - **Package name is now `com.wordler.mrwordler`** (2026-12-07; was `com.example.namer_app`). A second Android app with that package is registered in Firebase (debug SHA-1 and SHA-256 added); its `google-services.json` was built by hand from the old one (new App ID `1:800049719977:android:e195b7d06a55e26d4b57b8`, no Android OAuth client entry). `assetlinks.json` and `kAndroidPackage` use the new name; **the hosting deploy is still Ryan's** for emailed sign-in links. The old app is a separate install with its own save.
  - **Daily countdown** (2026-12-08, Ryan's pick): Builder gets 3:00 and Wordsmith 5:00 (`WordLevelInfo.dailyLimit`; Sprout and Explorer untimed). The pill reads "Time left" and turns red at 30 s; at zero `_timeUp` ends the round like Give up (no retry that day) with a "Time's up!" note. Prize tiers still read elapsed time. Once the Daily is played, the Today strip shows "Next in 3h 12m" to local midnight (`lib/ui/next_daily.dart`, `timeUntilNextDaily`). Leaving mid-round and restarting still resets the clock.
  - **XP pop, coins to Shop, steadier planet** (2026-12-08): `XpGainPop` (`lib/ui/xp_pop.dart`) floats "+N XP" over the level chip in the village's top row and Home's level pill when XP goes up. Tapping Home's coin pill opens the Shop (`home-coins`); Me's Shop button is gone. Home's planet turn now follows one app-wide clock (`_homeTurnClock` in `globe_view.dart`), because the Play page is rebuilt when you swipe back and used to restart from its resting pose (the pause).
  - **Sending a build to friends:** `powershell -File tool\make_friends_build.ps1` builds (clean, split per ABI) and writes `MrWordler-<version>-arm64.apk`, the arm32 one and a README with install steps into `Desktop\MrWordlerScreenshotsuildsriends-<version>\`. The arm64 APK is 36 MB (installed about 37 MB; the engine is 19 MB, Fair pictures 6 MB, globe art 3.5 MB, sounds 3 MB).
  - Still needed before it goes beyond a few friends: a release signing key, a short privacy page and the
    lawyer look at the under-13 step. Keep test dart-defines
    (`BALLOON_TEST_GOAL`, `CLOUDS_TEST`, `SQUARE_TEST_GOAL`) out of friends'
    builds; build on the computer that has `google-services.json`.

- **spec-34 Journey and villagers** (branch `spec-34-journey-villagers`, 2026-12-08, not merged; spec `specs\spec-34-planet-progress-and-villagers.md`).
  - **Villagers** are little people drawn in code (`paintVillager`, `VillagerLook.of(id)` in `lib/villagers/villager_look.dart`: 8 hair/hat styles, skin, hair, outfit, pants from the id; best friends wear a gold scarf). `VillagerFace` is the portrait widget. Walkers (`walkers.dart`) now keep facing, leg-swing phase (`walkPhaseOf`), go mostly straight, never share a square, and notify every frame (idle bob). `MoveInPicture` plays the move-in moment (pop, wave, house). `tool/villager_shots_test.dart` renders `build/shots/villagers.png`.
  - **The Journey** (`lib/journey/journey.dart` pure model: `journeyStops`, `RegionStop`, `StopState`, `nextGoal`; `lib/screens/journey_screen.dart`): a path from the Shore to the Peak; open regions list buildings (grey shape + boxes + clue until built), villagers and treasures as counts, one progress bar; the next region shows dark silhouettes and its reward, further ones a count. Opened from Me's **Journey** button and a card in the Journal. Nothing is saved. `tool/journey_shots_test.dart`.
  - Not done: a Journey banner on Play, tick-off sounds, per-item pop animation (only the bar fills), a Journey entry inside the village.

- **spec-34 banner + spec-35 One Journey and Villager Album** (branch `journey-banner`, 2026-12-08, spec `specs\spec-35-one-journey-and-villager-album.md`).
  - **Play banner:** a gold strip above the Today row shows the Journey's next goal (`goalFromSave`, `_JourneyBanner`), one tap to The Journey.
  - **The Journal is gone** (`discovery_journal_view.dart` deleted; `lettersTowardWord` moved to `village_cards.dart`). The village's chip and Me's **Journey** button both open `JourneyScreen`; a built building is tappable for "What it means"; found landmarks and shrines are listed by name (`RegionStop.foundNames`). The village saves first so the page matches it.
  - **Me's buttons are now Journey + Villagers.** **Homes was removed from Me**: `PortfolioScreen` and its saves stay but nothing opens it.
  - **Villager Album** (`lib/screens/villager_album.dart`) replaces the Your villagers page (`VillagersPage` is now unused): a painted green where met villagers stroll (still with Reduce motion and under tests), Wishes today, and a 3-column album of every villager; unmet ones are silhouettes with "Somewhere in the Hills". Tap a villager for the existing card. `tool/album_shots_test.dart`.

- **spec-36 Venture further** (merged 2026-12-08; Pixel/A53 install only; spec `specs\spec-36-venture-further.md`). Lore for the planet.
  - `lib/lore/lore_data.dart`: 8 Keepers (one line per region), `kStoryIntro`, 14 riddle stones (`kLoreTablets`, ids `t0`..`t13`, 2 per region Shore..Cloud Cap, answer word + lore page), Mr. W postcards. Edit the words there.
  - **Arrival chapter card** (`ChapterBanner`, `lib/lore/chapter_card.dart`) replaces the old text in `_celebrateRegion`: "Chapter N of 8", region colour, Keeper line; still +15 coins; its message adds a beacon line.
  - **Riddle stones** are `SpecialKind.lore` (own seed `^ 0x36A`, so nothing else moved; river ones sit on water cells). Spelling the answer word over one (any run covering it) reads the page: +10 coins, +20 XP (`kLoreCoins`/`kLoreXp`), saved in the existing `foundSpecials` (no save bump). **Lore Book** (`lore_book_screen.dart`) is a card at the top of The Journey (a page, not a tab).
  - **Beacon:** the next region's landmark glows on the planet (`_glowCellsFor`) once the region before is reached. **Postcards** (`lib/lore/postcards.dart`, key `postcardsSeen`, per player) replace the Play goal banner until tapped. **Ambient particles** (`region_particles.dart`) over the close-up, off with Reduce motion. The Lantern moment says the Hush lifts.
  - Not done: the Fair island on the planet, a Lore Book tab, grey shapes on the arrival card (removed: overflow).
- **spec-37 The Fair island** (merged 2026-12-08; spec `specs\spec-37-fair-island.md`). The Fair screen is the picture: a flag per game over `fair.jpg` (`lib/fair/fair_island.dart`, `kFlagPlaces`, `islandRect`), red number for waiting, gold star for the two dailies, three prize tickets by the dock (`fair.coinsCount` of `kPaidBridgesPerDay`), open games in a strip at the bottom over the sea. A flag opens one `FairGameSheet` (how to play, status, prize line, the game's own buttons).
  - The four game JPGs are gone: `lib/fair/fair_scenes.dart` draws the pond, balloon, slide and bottle in code (duck spots and sandbag positions unchanged).
  - **Quick play with Mr. W:** `bridge-quick` (4-letter bridge) and `skelter-quick` (3-letter slide). **First visit tour** card (key `fairTourSeen`, per phone; skipped under tests unless `FairScreen(forceTour: true)`).
  - Tests open a game's sheet with `openTent` / `lookAt` (`test/fair_test_helpers.dart`). `tool/fair_island_shots_test.dart` renders PNGs.
  - Not done: Picture Post WebP (no converter on this computer; needs Pillow), the Fair island on the planet.

- **Own land and drawing order** (2026-12-10). Merged to master: the planet close-up draws every village's blocks in one far-to-near pass (one person's block used to cover a nearer block of someone else's), and looks more straight down when zoomed in. Then (branch `own-ground-rules`, merged 2026-12-10, see below): everyone builds only on their own land, the side of the planet nearer their own harbor (`landOwner` / `onOthersLand` in `planet.dart`; Cloud Cap and Peak are everyone's), so roads now meet on the line halfway between neighbours (`family_playthrough_test` builds its roads there). The planet's Build button hides over someone else's land, and opening the village says how many of your letters already stand on someone else's land (they are not moved). Trees, ports, flags and mist take turns with the letter blocks by depth (`_paintStreet`), so a pier lamp behind a word never stands on it.
  - Found on the phones: Brocc (A53) is at harbor 0, Ryan (S24) at harbor 1. Ryan had built letters among Brocc's at harbor 0 through the shared fog; they stay in Ryan's save until he picks them up.

- **Own land, merged 2026-12-10:** letters you built on someone else's land go back to your bag with a note (`_bringHomeFromOthersLand`). Ryan's I, N, E left Brocc's village that way.
- **Every word must join the village** (Ryan's pick, merged 2026-12-10): `joinedOnly` in `word_runs.dart`. The biggest group of touching letters (family letters join too; a tie goes to the group nearer the gold star or harbor) is the village; a real word in any other group is unsure (dashed, earns nothing, stays on the board) and its card says "MAIM needs to join your village". Buildings standing apart when an older village first loads are kept (`joinRule` in the save, `keptBuildings`). Roads must now grow out of your own village to the line.

- **Straight letters in the planet close-up** (merged 2026-12-10 after Ryan checked both phones). The board lies on the planet stereographically (`latOfDistance` / `distanceOfLat` in `planet.dart`), so squares stay square; zooms grew by `kZoomGrow` so letters keep their size. Close up, the camera turns to the harbor nearest the view (`GlobeView._roll`, `_settleRoll`): it holds still while dragging and eases round once the planet stops, so every village reads straight and both phones show it the same. At the diagonal harbors the beach then runs at 45 degrees; Ryan accepted that ("not perfect but it works good for now"). Squared-off capes and a bent coast were tried and rejected (he wants the coast round); their branches `harbor-capes` and the reverted commits on `flat-beach` are kept only for reference. Build 2028 is on the S24 and the A53.
- **Fresh screenshots** (2026-12-10): `Desktop\MrWordlerScreenshots\2026-12-10\` (both phones: Play, Me, Family, Fair, Words, planet close-up, zoomed out, whole planet) and the same on the design canvas as the top row "Real screens, as the app looks now (both phones, 2026-12-10)".
- **No road line on the planet** (merged 2026-12-10, Ryan's ask): `GlobePainter._paintRoads` is gone; joined villages show only through their words. `roadsTo` is still filled but no longer drawn.
- **Me and Family tidied** (merged 2026-12-10; Ryan: they "looked scattered"). Shared pieces in `lib/ui/home_rows.dart`: `SectionHeading` (small caps outside a card), `GroupCard` (one cream card, rows split by a thin rule), `HomeRow` (round `RowIcon`, title, short line, right side), `RowChip` / `RowDone`. **Me:** a profile card (ring, name, level, points, pencil = rename, key `me-rename`), TODAY (Daily puzzle with a calendar tile and a Play chip or Done, `daily-card` / `daily-done`; Word of the day; Word to learn, `me-learn`; "Next in ..." beside the heading once played) and EXPLORE (Journey and Villagers as two equal tiles). The unplayed Daily is no longer a big gold card. **Family:** name and a streak chip; one card with the family word (`family-word-card`) and Play a game together (`play-together`); OUR FAMILY (one person a line); GOALS (the week's vote, Vote as a chip with the whole line tappable, and the Lantern row `toward-the-lantern`). The old test that kept 56 px free under Family for "the family game's button" is gone (that button is Play a game together).
- **XP as a gold sticker** (merged 2026-12-10): the purple "+N XP" SnackBar is gone. The village calls `showLandingXp(ref, xp)` (`landingXpProvider` in `word_landing_banner.dart`) and a gold "+N XP" pill with a star pops in under the word banner and fades with it; on its own if the word has already gone. `tool/xp_sticker_shots_test.dart` renders it.
- **Villagers stay in their own village** (2026-12-10, Ryan: every village looked like it had two villagers). The spec-19 road visitor (one of a joined neighbour's villagers strolling your streets each day) is removed and the road moment no longer says villagers visit. **Everyone sees everyone's villagers, each only in their owner's village** (Ryan's follow-up): Home sends villagers in `land/{uid}` again; `familyWalks` (`lib/villagers/family_walkers.dart`) makes one walking group per family member, on that person's own letters minus building blocks, so nobody's villagers can step into another village even where words touch. Drawn in the village's planet close-up (`_familyWalkers`) and the look-only visit (`VisitVillageScreen`, which also shows a one-phone player's saved villagers). Not tappable. `test/family_walkers_test.dart`.
- **Villager looks by harbor** (2026-12-10, Ryan thought his villager had moved to Brocc's: every island's first villager is `v0`, and a look came from the id alone, so all of them looked alike). `VillagerLook.of(id, harbor:)` steps hair style (+h) and outfit (+3h) round by the owner's harbor, so one id never repeats a style or outfit across the 8 harbors; harbor 0 keeps the old looks. Your own villagers use `ownVillagerHarbor` (set where your save is read: Home, the village, `SavedVillagersHost`); family ones pass `VillagerSprite.harbor`. Also: a visited village no longer wears your Shop tile colour (`PlanetVillage.yours: false`). Merged 2026-12-10. Known: the very first visit right after both phones start once opened on empty grass; a second try was fine.
- **spec-41 Own way up** (merged 2026-12-10 after Ryan's look at build 2039 on the S24 and A53; spec `specs\spec-41-own-way-up.md`, canvas boards S41A-D). Each harbor has a quarter turn (`harborTurn`, `kHarborTurns` in `planet.dart`: harbors 0-7 -> 0,0,1,2,2,2,3,0) so its "up" points at the Peak. Words are read in the player's own turn (`settle(..., turn:)`, `readingOf` in `word_runs.dart`; family letters stay fixed/held), the Words board is drawn turned with tiles upright (`grid_board_widget.dart`, `words_camera.dart`), and the planet close-up camera turns by the harbor's turn. Visits show the owner's turn. `moveToHarbor` turns a village joining a turned harbor round its letters' middle (save **v11**, `turn`, written only when not 0). **Harbors 0, 1, 7 are byte-for-byte as before** (checked against a frozen copy of the old reading, `test/reference/word_runs_fd86181.dart`, and the real fixtures); nobody lives on a turned harbor yet (a family's 4th member or later), so harbors 2-6 are checked by tests and `tool/own_way_up_shots_test.dart` only. Supersedes spec-40's turned-board branch.
- **Tile colour for the family** (2026-12-10, Ryan): your Shop tile colour travels with your land (`FamilyLand.tile`, a Shop item id, written only when not classic), so the family sees your plain words in it on their planet and when visiting you; one-phone players' colours come from their own `shopData` (`tileOf`). The close-up block sheet has one row per Shop colour (`tintRowFor` / `tintRowForTile` in `close_up.dart`, from `kTintRow`). Rules **published 2026-12-10** (land allows `tile`, a string of at most 24; live SHA-256 checked). Checked: Brocc's A53 shows Ryan's village in Sky. `tool/family_server/check.dart` has the new checks but was not run.
- **Family tab wallpaper** (2026-12-10, Ryan): the Family tab now has the letter pattern behind it like every other page (`Wallpaper(kind: pattern)` round `FamilyPageView` in Home, and the floating bars no longer switch to plain paper there). Replaces spec-24's plain paper.
- **Latest real screens** (2026-12-10 evening, build 2041): the top row of the design canvas ("Real screens this evening", boards `RS1210E*`), 7 screens each from the S24 and A53; full size in `Desktop\MrWordlerScreenshots\2026-12-10\checks\c1211-*.png`.
- **iPhone build, free** (2026-12-11): `.github/workflows/iphone-build.yml` builds an unsigned `.ipa` on GitHub's `macos-latest` (Flutter 3.24.1; `macos-14` is retired) on Run workflow (Actions tab, merged to master 2026-12-11) or a push to `ios-build`; the file is the run's artifact. First green run: #2. iOS project: bundle ID `com.wordler.mrwordler`, iOS 13, `ios/Podfile`, icons from `tool/icon/make_icon.py`. Install with Sideloadly + a free Apple ID (7 days, then reinstall): `docs/IPHONE.md`. **Never run on a real iPhone yet.** **Firebase on iOS** (2026-12-11): iOS app `com.wordler.mrwordler` registered in Firebase (nickname "Mr. Wordler iPhone"); its `GoogleService-Info.plist` is gitignored in `ios/Runner/`, backed up in `Desktop\MrWordlerScreenshots\keys\`, and given to the build as the repo secret `IOS_GOOGLE_SERVICE_INFO` (base64; Ryan added it). The workflow copies it into `Runner.app` after the build and adds the Google sign-in URL scheme (`REVERSED_CLIENT_ID`); the run shows a notice when it did. First build with it: run #5. Family online on an iPhone is still untested. Emailed sign-in links can't work without a paid Apple account. TestFlight needs the $99 a year program.
- **iPhone build for TestFlight** (2026-12-29, branch `iphone-testflight`): the same workflow, now on `macos-26` (Apple takes only Xcode 26+ builds), archives unsigned and, when run with "Send to TestFlight" ticked, signs with an App Store Connect key (Admin, Apple's cloud signing) and uploads. A push only checks that it builds. Secrets and steps: `docs/IPHONE.md`. iPhone only (`TARGETED_DEVICE_FAMILY = 1`), `PrivacyInfo.xcprivacy` lists what the server keeps (update it with the rules). On iOS the emailed link and the Family games switch are hidden. **Signing and upload never tried** (no Apple account yet). **Continue with Apple** (guideline 4.8, `signInWithApple`, iPhones only) goes through firebase_auth's own sheet; deleting such an account signs in once more (not `reauthenticateWithProvider`: firebase_auth 5.4 checks the wrong player and sticks after Cancel) and revokes Apple's side. The Apple provider is not switched on in Firebase yet. Before friends: the privacy page online.
- **README and the journey page** (2026-12-10, pushed): `README.md` is the public front page; `docs/JOURNEY.md` tells the app's story in nine stages with 21 screenshots in `docs/journey/` (added and removed, what was hard, how we work). The repo is public: keep family members' names (other than Ryan) and the family's name out of it. Add new stages there when a big spec lands.
- **Red ! on the Daily puzzle** (2026-12-10): the Me tab's red "!" (`AlertBadge` in `home_nav.dart`) is also pinned to the Daily row's calendar until it's played (`daily-alert`), so it's clear what the tab's ! means.
- **Family heart only for new gifts** (2026-12-10, Ryan: it popped on every start). The heart over the Family tab used to compare the list's length, and the family's notes load just after Home, so every start looked like a new arrival. Now `HomeScreen` greets each gift or cheer id once (`_hearted`), only if it isn't in the saved `seenNotes` (set by opening From your family). The tab's red number counts the same unseen notes (minus ones looked at on the Family page this run, `_tabSeen`) plus new letter requests. `test/family_heart_test.dart`.
- **Your initial in the level pill; tile colour everywhere** (2026-12-10, Ryan). Home's top pill shows the player's `PlayerAvatar` (their initial in their colour) instead of the level number, since it already says "Level N". The Shop's tile colour now also paints Words zoomed out (`_FarBoardPainter`) and your own village's plain words on the planet: `myTileTint` / `kTintRow` in `close_up.dart` (a block-sheet row drawn in that colour, redrawn when it changes), `GlobeVillage.mine` set by `PlanetData.of` for your village only; other villages keep the clay. `ShopController._applyTile` sets both. `test/tile_colour_test.dart`.
- **Fresh screenshots after the tidy-up** (2026-12-10): `Desktop\MrWordlerScreenshots\2026-12-10-tidy\` (both phones, 7 screens each, plus the rendered XP sticker) and on the design canvas as the row above the morning's, titled "Real screens after the Me / Family tidy-up and the gold XP sticker".

- **Sprint 1 fixes** (branch `claude/dazzling-clarke-0z10h7`, 2026-12-15, merged to master 2026-12-20 with spec-42; build 2045 is on the A53, where only the grid, region glow, harbor names and the opening story were looked at (then 2047 on the A53 and 4047 on the S24; next build number 2048); the sprint plan itself is not in the repo).
- **Small fixes after Sprint 1** (2026-12-15): a building word that lands outside its region says where it builds (`wrongRegionNote`, `structures.dart`); before, only tapping the word told you. A visit (`VisitVillageScreen`) follows the family member's shared village while open and always looks at a square with a letter (`visitFocus`); it used to keep the first copy the phone had, which is the likely cause of the empty grass on 2026-12-10. `tool/family_server` run 2026-12-15: 198 pass, 0 fail, tile colour included.
- **Build numbers on the S24:** it has the friends' kind of build (split per ABI, Flutter adds 2000), so a plain APK is refused as a downgrade. Build for it with `--split-per-abi --target-platform android-arm64` and the same `--build-number`.
  - **First goal on the Shore:** a village with no building yet is told "Spell HUT, DOCK, BOAT or SHELL on the Sunny Shore..." (`nextGoal` in `journey.dart`); after that the Shore comes before the Meadow. "Build your first building" picks only Shore words, the one fewest letters away (`closestBuilding`). The Home tip, welcome page and How to play name HUT and BOAT instead of FARM / WELL.
  - **Board grid** (`lib/game/board_grid.dart`): Off / Soft (default) / Bold / Dots, saved per phone as `boardGrid`; Settings > Board grid and a grid button beside the map in Words cycle it. The lines are `estateTheme.boardBorderColor` (brown; they were the grass's own green at first, so no style showed on open ground). Painted in one go under the letters (`BoardGridPainter`; squares stop drawing their own border when `gridStyle` is set). A faint gold glow runs along every border between two regions, grid on or off, also zoomed far out (`RegionGlowPainter`, `regionEdges`, `GridBoardView.regionOf`; none along the sea).
  - **Harbor shake, two likely causes fixed (not reproduced here):** the camera's turn is taken the short way round (`lonDelta(0, rollBase)` in `GlobeProjection`; harbor 7's turn wrapped to ~5.5 rad spun the camera most of a circle while zooming), and close up (`kStreetZoom` and in) the land stays at fine detail while moving, so the painted ground stops being re-cut every time you start or stop (`_steadyCloseUp` in `globe_view.dart`).
  - **Why a letter went back:** a letter let go on a square that won't take it (fog, sea, saved-for-a-friend strip, a family letter, someone else's land, closed clouds) still bounces back, but the square shows a coral edge while you hold it there and a one-line note says why (`refusedDropReason` in `lib/village/drop_reasons.dart`, `GridBoardView.onRefusedDrop`). The tidy note now reads "Mr. W tidied N letters into your bag: they weren't part of any real word."
  - **Harbor tags show names, never "Me":** `harborName` (`players.dart`): your own name, else the name your online family knows you by, else "You"; family members who never named themselves read "Family"; on one phone the unnamed first player is "Player 1" (`myPlanetPlayer` / `phonePlanetPlayer` in `family_villages.dart`). The phone no longer sends the default "Me" over a real family name (`currentMemberInfo`).
  - **Letter-dumping trick (Max):** no write-up of it was found. Checked the likely one (dropping unwanted letters on empty squares to draw fresh ones): dumped letters earn nothing, are tidied into the bag on leaving, and the bag deals before the pool, so they come straight back (`test/letter_dump_test.dart`). Still open: letters spelled as a real word standing apart from the village stay on the board for good (earning nothing), so that keeps them off the rack.
  - Tests: `test/sprint1_test.dart`, `test/letter_dump_test.dart`.
  - **Word level right after the welcome:** when the five-page welcome ends (Got it or Skip) and the player has never picked a level, `WordLevelScreen(firstTime: true)` opens ("Pick your word level"; going back keeps Wordsmith). Each level card leads with a one-line `WordLevelInfo.howItPlays` (Sprout "Short words, with the meaning shown." ... Wordsmith "The full puzzle, no hand-holding."), and the screen says the level sets the Daily and the words villagers wish for, and that everyone on the phone has their own. Add player shows the same line under each level.
  - **First-time tips** (`lib/tips/first_tips.dart`): `FirstTip` village, firstBuilding, journey, villager, newRegion, riddleStone, daily, loreBook, fair, shop, family. `showFirstTip` shows one card (Mr. W, a picture, at most two sentences, Got it; Hear for Sprout players) the first time, then never again for that player (`PlayerKeys.of('firstTipsSeen')`). Never two back to back: while a card is open or for `firstTipGap` (20 s) after one closes, another simply doesn't show and stays unseen for its next moment. Respects Show tips; Settings > **Show tips again** (`settings-tips-again`) resets this player's first tips and today's hidden Home tips. The village checks after every word scan (`_nextFirstTip`, queued behind reward moments, first that applies: village, building, villager, region past the Meadow, a riddle stone out of the fog); Journey, Lore Book and Shop use `FirstTipOnOpen`; the Daily's card shows on Home before the round (its clock may run); Family on swiping to that tab. The Fair's spec-37 tour is now its first tip (`fairTourSeen` is no longer read, `FairScreen.forceTour` is gone). Off under tests (`firstTipsOnProvider`; tip tests override it). Home's `TipBar` and the gold star note (`MrWNote`) share `mrWBoxDecoration()`. An existing player gets the tips that apply too, one per quiet moment. Tests: `test/first_tips_test.dart`.
  - **Opening story** (2026-12-15; `lib/story/`): five moving scenes of the boat arriving (`kStoryScenes` in `story_scenes.dart`: layers back to front, letter tiles, the Lantern's light), one line each, tap to move on, Skip, Hear (holds the scene until a tap). 5.5 s a scene; the last waits for "Let's go!". Plays once on a new phone (`openingStorySeen`, per phone; a phone with `homeIntroSeen` saved counts as having seen it), then the word level, then the old five-page welcome. Again from the Lore Book's "Watch the story". Reduce motion: still pictures, fades only. Off under tests (`openingStoryOnProvider`).
  - **The pictures are placeholders** drawn in `story_art.dart`. Ryan's painted layers go in `assets/intro/` by the file names in its `README.md`; each one found there replaces that layer, no code change. `flutter test tool/story_shots_test.dart` renders every scene to `build/shots/story-*.png`. Tests: `test/opening_story_test.dart`.
  - The sprint plan is the Claude Doc "Mr Wordler: 4-month sprint plan" (https://claude.ai/artifact/AdXPExY9PixHgnFJzt8Ef4).

- **The Daily checks itself** (branch `daily-layout`, 2026-12-23, Ryan's notes). No Check button and no letters-left count. Clue sits in the top bar at the left; the 16 letters are three rows of bigger tiles (8 across on a short phone). The round wins by itself 0.7 s after the last letter is placed in real words that all join up (`_checkBoard`; the clock can't take back a win during that pause, and a move during it keeps the round going). A full board that isn't right yet says why in one red line under the rack (`dailyProblem`). Explorer gets a small "Finish now" with 2 or fewer letters left. `GameLayout` is the Daily's only. Pictures: `flutter test tool/daily_shots_test.dart`.

- **Today's list** (branch `today-bar`, on top of `daily-layout`; canvas TB1-TB4).
  A slim bar on Play above My village (`TodayBar`, `lib/screens/today_view.dart`)
  opens a sheet: the Daily (win or lose), 3 new village words, a bonus word
  (the word of the day) and one extra Letter Fair game a day.
  - `lib/daily/today_list.dart`: saved per player as `todayListData`. Both
    things done = a present, +25 coins (`kTodayCoins`), once a day; it waits if
    not opened. `daysDone` counts finished days for Your road (not built).
    Missing a day costs nothing.
  - A village word counts when it covers a new square, or was never spelled
    before and a letter of it was just laid (`_processExploreRewards`).
  - Extra game (`kTodayGames`: Duck Pond, Tug, Bottle Words, Word Bridge, one
    a day in turn): +10 once, read from `fairHomesData.played`. Tug and Word
    Bridge now count as played after your own turn.
  - Me lost the Daily, the word of the day and the red "!"; it keeps Word to
    learn. `HomeScreen._tellToday` pays and shows the moments.
  - `tool/today_shots_test.dart` renders `build/shots/today-*.png`.
- **Daily steps** (branch `daily-layout`, 2026-12-23; not merged): each word
  level has its own staircase, Easy / Medium / Hard / Expert.
  - **Every number is in `lib/daily/daily_steps.dart`** (`kDailySteps`:
    letters, board, clues, left over, seconds; `kStepCoins`;
    `kWinsToOpen` 3). They are starting guesses until Ryan has test-played.
    Medium is the old puzzle with the same letters. `WordLevelInfo` no
    longer holds any round numbers.
  - Saved in `dailyChallengeData.steps` per word level (`StepProgress`: the
    step stood on, wins on each; wins never go down). Easy and Medium are
    always open.
  - `lib/screens/daily_steps_view.dart`: `DailyStartView` (before the round,
    so no clock runs yet) and `StepAskView` (after it, only when a step just
    opened or a round was lost above Easy). Tests skip the start page with
    `DailyChallengeScreen(step: ...)`.
  - **Test page** (`daily_test_screen.dart`): `--dart-define=DAILY_TEST=true`
    puts "Test letters and time" on the Daily. Any letters / clock / left over,
    as often as you like; saves nothing but its own list (`dailyTestTries`).
    Never pass it for the friends' build.
- **Villager homes and Reminders** (branch `block-houses-and-reminders`, cut from Sprint 1's, 2026-12-15, merged to master 2026-12-20 with spec-42; build 2052 on the A53, S24 not installed). Ryan and Max's idea; Ryan left the design to Claude Code and will look later.
  - **Villager homes:** a block of your letters with every square filled by real words grows a home on it. `lib/village/block_homes.dart` (pure): Cottage 2x2, Longhouse 2x3, Manor 3x3, Great Hall 3x4, Word Palace 4x4 (either way round); best first, no letter in two homes, unsure letters never count. Room 2/3/5/7/10, coins 10/15/30/50/100, wishes from someone living there pay +1..+5.
  - Coins are paid once per home of "this kind or better" (`homesPaid` in the village save, optional, no version bump), so taking a block apart and refilling it pays nothing. An old village's blocks are all paid on its first visit, in one moment.
  - **A town made of letters** (Ryan, 2026-12-15: homes as a letter roof looked "scuffed", flat drawings were rejected; he picked the 3D **Timber cottage** and wanted every building word the same, "on the letters instead of separate"). `lib/letterra/home_house.dart`: `TownThing` stands upright on its own squares, each letter exactly where its block would be, so crossing words run straight in; `WordHouse` is a building word (29 pictures, each across `_a` and down `_d`, letters painted in), `HomeHouse` a villager cottage put together from parts in 7 region styles (gable for 2x2, repeated middle columns and floors, dormers, hall, turrets; its letters are drawn in code on `plasterSheet()`, in their Shop or building colour). The foot (door, plinth) hangs about half a square below; a roof is pressed low when letters stand right behind it. The door moves to a column with no letter before it. Both join the far-to-near painting with the blocks. A tap anywhere on one is that building or home (`streetHit`; a letter block standing in front wins). Houses beside words (`homeOf`, `houseRect`) are gone.
  - **Art:** `python tool/globe_art/make_town.py` renders `tool/globe_art/town_part.js` (three.js in headless Edge) into `assets/globe/town.webp` and `lib/letterra/town_sheet.dart` (never edit that by hand). With words as arguments it only makes a look picture. `sprites.png` buildings are still used for a village seen from afar and the Journal's small pictures; building cards use `BuildingPicture`. **Never draw houses with many small `drawVertices` batches:** that crashed Flutter's raster thread on the A53 (Mali, native SIGTRAP) within seconds of zooming out; `_Batch` uses `drawImageRect` under a transform instead. Look with `flutter test tool/town_shots_test.dart` (`build/shots/town-*.png`, street to whole planet).
  - **The planet from afar:** fewer, bigger trees, mountains and clouds (`globeDecorFor`); things grow in over the rim instead of hanging off it; a village is a tidy cluster of at most 5 little houses, and melts into the real streets between 5 and 6.2 pixels a square (`town` in `_paintArt`); the port keeps a sensible size; the close-up camera tilts less, so land fills the screen instead of sky.
  - **How homes behave:** villagers with a home walk to it, go in for a while (smoke from the chimney) and come out (`VillagerWalkers.sync(doors:)`), and pass homes and buildings on the grass before the door (`villagerSpot`). Tap a home: `HomeCard` (`lib/screens/homes_screens.dart`); Villagers page > Villager homes: `HomesPage`. Words draws a gold edge round the block (`HomeEdge`). Visits and family villages show them too, worked out from the letters (nothing new on the server).
  - Lore: the Hush took the homes apart, but letters remember (`kHomesLore`, also in the Lore Book). First tip `villagerHome`.
  - `tool/block_homes_shots_test.dart` renders `build/shots/bh-*.png`.
  - **Reminders** (`lib/reminders/`): notes the phone schedules itself (flutter_local_notifications 17.2.4 + timezone; no server). `reminders.dart` is the pure plan for the next 7 days: Daily puzzle, Word of the day, streak lamp (7:45 pm, streak of 2+, only the day it would end), villagers' news. Two a day at most, one a day from the fifth day away, silent after a week. Planned again when Home loads and when the app is put away, so nothing done today is asked for again. Per phone; with several players they are for whoever held it last.
  - Off until Mr. W asks, once, after a Daily (`askAboutReminders`); Settings > Reminders has the switch, time of day, who may write, and Show me one now. A tap opens the Daily, the village or the villagers when Home is on top.
  - Android: pictures `drawable-nodpi/notif_*.png` from `tool/reminder_pictures_test.dart`; `res/raw/keep.xml` and `proguard-rules.pro` keep them and the saved notes in release builds. `--dart-define=REMINDER_TEST_MINUTES=2` makes a test build whose notes come every 2 minutes. Times are inexact (Android may be up to an hour late).
  - Not done: the family's news (gifts, games waiting) as notes, which needs a server to send them.

- **Tiny town** (same branch as the letter town; pictures shown to Ryan
  2026-12-15, on the A53 since build 2053: 25 rounds of zooming, no crash). How a village looks from far off.
  - `lib/letterra/tiny_town.dart` (`TinyTown.of(village)`, worked out once per
    village): its words are dirt streets on their true squares, up to 8
    buildings and cottages spread round them, a path to every door and a road
    to the pier. DOCK, BOAT and CANOE become piers and boats on the water.
    Everyone without letters yet gets one cottage.
  - Coming closer, gaps and houses shrink together (`TinyThing.scale`), then
    the town fades into the real letters at 8-8.6 pixels a square (between two stops of the zoom buttons).
    `TinyTown.hit` is the tap area.
  - Cottage and field sprites are cells 54-61 of `sprites.png`; render with
    `python tool/globe_art/make_sprites.py` (replaced `render.sh`).
  - `tool/town_shots_test.dart` renders `build/shots/town-*.png`.

- **The one Build view** (same branch as the tiny town; 2026-12-15, on the A53
  as build 2054). Ryan wanted one look instead of three: the tiny town on the
  planet is for looking, Build (Words) is for playing.
  - Build now draws the planet's own painted land, soft white fog, softer tiles,
    and villagers standing on the grass by their word.
    `lib/letterra/build_scene.dart` (`BuildScene`, `fogPicture`) behind the small
    `BoardScene` interface (`lib/game/board_scene.dart`). Without `GlobeArt`
    loaded (most tests) the board falls back to the old plain look.
  - **No houses in Build** (Ryan, 2026-12-15: the planet has the 3D look, Build
    wants something simple): every letter is an ordinary tile. A building word
    lies on a mat in its colour and a home on a wooden one (`BoardScene.mats`),
    each with a small round picture badge (`badges`). A tap on such a letter
    opens the building's or home's card, else its word's. A new one pops up in
    place.
  - **Fixed on the way:** `board_turn.dart` drew turns 1 and 3 (harbors 2 and 6)
    upside down to how their words read. Nobody lives there yet;
    `test/board_turn_test.dart` now checks drawing against reading.
  - Not done: family members' houses in Build (only their letters show),
    chimney smoke. `SHOTS=1 flutter test test/build_view_test.dart` renders
    `build/shots/build-*.png`.

- **The living town** (same branch; 2026-12-15, on the A53 as build 2064).
  Coming close on the planet now shows the town itself, never letters: houses,
  paths, petals, and villagers with a day of their own.
  - **The town is the board, exactly** (Ryan, 2026-12-15: "only houses where
    there are actually houses or manors, and the roads based off the words").
    `lib/letterra/tiny_town.dart`: every word is a road on its own squares, a
    building stands on its word, a house only on a `BlockHome` block (3 or more
    wide gets wings; nothing is ever added to fill the place). Up close it is
    square for square; from afar the same shape is drawn bigger (`spread` /
    `place`, growing inland from its edge by the sea).
  - `town_life.dart`: each villager walks the words' squares, does something
    (flowers at the GARDEN, listens to the SHELL, a holiday in the HUT, drinks
    at the WELL, cheers at the SWING, waves at doors, looks about at the end of
    a road); whoever has a home goes in for a while. Only to look at; nothing
    is saved.
  - **Houses are no dead end** (Ryan, 2026-12-15): a road that runs under a
    house is walked through it, in at one door and out at another
    (`TownLife._travel`, `TownDoor`, `TinyThing.ground` / `passing`). Whoever
    comes from behind uses a side door, since the back can't be seen. Gardens,
    wells, farms and the like are walked round. `test/town_life_test.dart`
    checks nobody walks through a wall and every road end is reached.
  - **As close as the preview film:** `kTownZoom` is 22 (a cottage is half the
    screen); a new house still drops in at `kHouseZoom` 11. A HUT with room gets
    a deck chair (`TinyThing.seat`): suitcase down, sunglasses on. Butterflies
    over gardens, swaying trees, thick grass and worn road edges only up close.
    The art sheet is drawn at 240 px a unit (4096 px wide; about 30 MB more
    memory than before).
  - `town_layer.dart` (`TownLayer`) draws houses and people in one
    `drawVertices` from `assets/globe/life.webp` (made by
    `tool/globe_art/make_town_life.py`) and finds taps (`townHit`). Everyone
    stands still with Reduce motion, and there are no petals.
  - Planet zooms are now `kBuildZoom` / `kStreetZoom` / `kTownZoom`
    (`street.dart`). `VillagerWalkers`, `StreetVillagers` and the planet's
    letter drawing are gone. Visiting family uses the same town, look only.
  - The ground's corners and flowers are worked out once and kept (`_MapSpot`,
    `_bits` in `globe_painter.dart`): dragging close up went from about 60 ms
    hitches to about 60 frames a second on the A53.
  - `tool/town_life_shots_test.dart` renders `build/shots/life-*.png`;
    `tool/town_perf_test.dart` times the drawing.
  - **Every building is its own place** (2026-12-16): all building words have
    their own model in the cottages' hand (`tool/globe_art/town_buildings_part.js`,
    the Cloud Cap's four included, so `picFor` borrows nothing) and an act in
    `TownLife._plan`: wave from the top of the TOWER / FORT / CASTLE, fish off the
    BRIDGE (and walk over it, `Passing.over`), ride the SWING and the BALLOON,
    meet the fox at the DEN and the beaver at the DAM, an egg from the BARN, a
    gem from the MINE, marshmallows at the LODGE's fire. Moving parts (sails,
    wheel, bell, seat, kite, hens, bats) are drawn by `_moving` in
    `town_layer.dart`; a villager up on something has a `TownPerch`. Their ground
    is in `kTownGround` (`tiny_town.dart`). What they picked up they carry to the
    next place. `test/town_life_test.dart` visits every building both ways round;
    `ONLY=acts` / `ONLY=sea` on the shots test renders just those.
    Cards, the Journal and family plots show the same pictures
    (`BuildingPicture` in `town_layer.dart`); the buildings made of letters are
    gone from `town.webp`.
  - **The sea up close** (`lib/letterra/waves.dart`): foam rolls in and washes up
    the beach, and the water glints. The port up close is a pier that starts on
    the sand, a flag and bobbing boats, drawn by the town layer (`_port`).
  - **More room to spell** (Ryan, 2026-12-15): fog clears 6 squares round a word
    (7 for Sprout, was 3 and 4), so an eight-letter word fits outward. Standing
    words widen it when the village loads, with no XP or coins for it
    (`_widenFog`). The weekly fog goal went from 100 to 180 a person.
  - **Next:** explanations the first time you come to each view (Ryan will say
    what they must tell); wishes that ask for a building; buildings as doors
    (never locks) to Letter Fair games; cut the Island map.

- **spec-42 far view and villager word jobs** (branch
  `spec-42-villager-word-jobs`, cut from `block-houses-and-reminders`; merged
  to master 2026-12-20 on Ryan's OK, build 2065 on the A53, S24 not updated). Canvas boards FV1-FV5 and GT1-GT7; spec
  `specs\spec-42-villager-word-jobs.md`.
  - **Far view:** from far off a village is its buildings, 2.5x size, on one
    soft clearing, with no roads, lamps or people; roads fade in between about
    4 and 7.5 px a square (`TinyTown.far`, `farSpots`, `standing`;
    `GlobePainter._paintClearing`). Words but no buildings: a small camp.
    `tool/far_view_shots_test.dart` renders it.
  - **Garden job, once a day:** with a GARDEN and a villager, a ! shows over the
    garden (planet, and look-only on Home). A villager has planted a word; three
    of five pieces grow it. `lib/villagers/garden_words.dart` (plants per word
    level: Sprout changes the first letter, Explorer adds pieces, Builder
    changes spelling, Wordsmith old roots), `garden_job.dart` (rules, per-player
    key `gardenData`), `lib/screens/garden_job_screen.dart` (lies over the live
    planet; `GlobeView.helper` / `need` / `walkToSpot`). +5 coins, +1 heart
    (`VillagerBook.thank`). Words that needed a hint come back after 3 days,
    then 7; with no hint the last word grown comes back once.
    `test/garden_play_test.dart` plays it (SHOTS=1 for pictures).
  - **Heads:** long hair and caps no longer cover faces
    (`town_life_part.js`); `make_town_life.py --heads` redraws only the heads.

- **Three word levels** (branch `three-word-levels`, 2026-12-20, Ryan's pick; merged and pushed 2026-12-20): Sprout (about 5 to 7),
  Explorer (about 8 to 12), Wordsmith (about 13 and up). Builder is gone: a saved `builder` (player or online member) reads
  as Wordsmith (`wordLevelFromName`), and old pond picks saved as index 2 or 3 read as Wordsmith. Wordsmith now has
  Builder's 16-letter, 3-minute Daily; everything else keeps Wordsmith's old settings. Still picked by the player, never
  worked out from an age. The Firestore rules still accept `builder` (older apps). 1049 tests.
- **spec-43 jobs and family** (branch `spec-43-jobs-and-family`, 2026-12-20, built on Ryan's "cook" without
  canvas boards; merged and pushed 2026-12-20):
  - Time Attack's screens are gone (`time_attack_screen.dart`, `mode_start_pages.dart`); Settings no longer
    mentions it, and the stray line under Text size is gone. Ocean Ave's perk is a free Swap.
  - The village chips read "N built" (Journey) and "N friends" (villagers); the welcome pages explain building
    words, building jobs, villagers, exploring and coming back every day.
  - **Houses keep off building words:** `blockHomesOn(..., buildings:)` leaves a building word's letters out of
    home blocks everywhere homes are worked out (planet, Build view, coins for new homes, family visits), so a
    DOCK in a block no longer turns into a house. A DOCK now also stands on its own word as a jetty (pier,
    canoe, sacks; `TinyThing` pic `pier`), and its pier at the harbor goes out in front of the word
    (`TinyTown.dockSides`). Compared in `tool/dock_shots_test.dart` (houses first / houses off / jetty on the
    word / pier lined up): the last two together looked best.
  - **Word jobs for MILL and DOCK** (`lib/villagers/word_jobs.dart`, `lib/screens/word_job_card.dart`, key
    `PlayerKeys.of('wordJobsData')`): once a day each, from the building's card ("Help at the mill") or the
    planet's need bubble when the Garden has nothing. Mill: pick the 3 pieces that join onto a word (SUN +
    FLOWER); Dock: pick the 3 words that rhyme (the wrong ones often look alike: SNOW, COW). +5 coins and a
    heart from a villager. Lists are checked against words.txt in `test/word_jobs_test.dart`. GARDEN, MILL and
    DOCK now count as buildings with an ability.
  - **Goals:** the Journey's next goal names a building with a job first (with what it does), and a "Buildings
    that do things" card lists each one, built or where it builds.
  - **Family page** brightened: a banner with everyone's faces (`Face`, colours by order, green tick when they
    played today, `PersonLine.played`) and "N of M played today", the family word in letter tiles, and seven
    game badges on "Play a game together" ("7 games at the Letter Fair").

- **spec-44a more jobs and a first art pass** (branch `spec-44a-more-jobs`, 2026-12-20, merged and pushed on
  Ryan's OK after a look at the A53 build 2071; the new jobs were not played on a phone, tests only). Spec:
  `specs\spec-44-every-building-a-job.md` (parts B Fair homes, C rest of the art, D the other jobs still to come).
  - **8 more word jobs** (`WordJobKind`): HUT spelled right, BOAT same first sound, SHELL sound-alike pairs, BARN
    sort into a group, HOUSE plurals, LODGE same meaning, TOWER opposites, CAVE words that spell a word
    backwards. Easy lists for Sprout, hard for the rest; pairs show as "SEA / SEE" (`jobShown`). The card's
    words come from `jobTitle` / `jobAsk` / `jobRightNote` / `jobWrongNote` / `jobDoneLine`; it shows the
    building's picture, and the note box holds the space of the longest note so the choices never move. Every
    word is checked in `test/word_jobs_test.dart`; each job is played in `test/word_job_card_test.dart`.
  - **Journey:** the goal card is the task ("Spell a Shore building"), then the riddle, letter boxes, and
    "Gives you". "Buildings that do things" shows built ones as small circles, the next three, then "...and N
    more further up". Unbuilt buildings in a region are their real picture greyed (`kGreyMatrix`).
  - **Art:** soft light/dark patches on the Build view's ground (`_patches`, one pixel per 4 squares, not on
    sea) and more ground bits; a building word's badge shows its building (`paintBuildingPicture`, in
    `town_layer.dart`) tucked into its first tile's top-left corner; Journey and Villagers on Me show a tower
    and a villager.
  - Known: `family_page_test` "this week: vote, then the goal" fails on master too (date-dependent).

- **spec-44b Fair homes** (branch `spec-44b-fair-homes`, 2026-12-20; A53 build 2073 checked: Dock sheet, the
  bottle with a letter shown, Tug sheet, Dock card). Each Letter Fair game has a home building
  (`lib/fair/fair_homes.dart`, `FairGame`): Bottle DOCK, Bridge BRIDGE, Tug FORT, Duck Pond WELL (until POND is a
  building word), Helter Skelter TOWER, Big Balloon BALLOON, Picture Post HOUSE. "Built" = in the save's
  `discoveredWords` (`fairHomesProvider`, refreshed when the Fair opens).
  - **Helpers, all on your own phone only** (nothing in shared online games or the rules changed): Bottle shows
    one more letter at the start; Bridge, Tug, Pond, Slide and Balloon hints jump to their second step at once;
    Picture Post's hint also says the meaning. The spec's "Try another way twice", "a second Post hint", "gold
    triple" and "theme words weigh 3" were left out because they live in shared game state.
  - **Hearts:** playing a game records the day (`recordFairPlay`, key `PlayerKeys.of('fairHomesData')`); the
    village pays one heart a game a day when it opens, if the home stands (`_takeFairHearts`, a SnackBar).
  - Sheets show `FairHomeLine` (the building's picture; "Your Dock helps: ..." or "Spell FORT in the Hills and it
    helps here: ..."); building cards say "Helps at the Letter Fair: ...". Not done: a sign by the building on the
    planet, the "Words I've met" list.
  - **A house comes first** (Ryan, 2026-12-21; reverses spec-43): homes are found on every settled letter
    (`blockHomesOn` has no `buildings:` any more); a building word with a letter in a home is a plain word, kept
    buildings too (`computeStructures(houseCells:)`, `magicRunsOn(loose:)`, `homeCellsOf`,
    `houseCellsOnBoard`). Its card and landing note: "This DOCK is part of a house. Spell DOCK on its own to
    build it." Brocc's A53 DOCK became a cottage.
  - **"Built" means standing:** the save keeps `standing` (building words on the board; `builtNow` falls back to
    `discoveredWords` for an older save until the village opens). The built chip, Journey, Me and Fair helpers
    read it; first-building coins and region-complete still go by `discoveredWords`, so nothing pays twice.
  - **Roads keep their size** (2026-12-21, merged; S24 build 4079): a town road's width comes from how big a square looks where it is (`squareLookAt`, `globe_painter.dart`), like the houses, not one width for the zoom.

- **Me tab climb** (merged 2026-12-24; boards MJ1-MJ5). Me is
  your climb: one floating island per region up to the Lantern
  (`lib/screens/me_climb.dart`, `MeClimb`), opening on the one you stand on
  (`climbHere`), letter-tile steps between them, clouds over what is ahead.
  - Pictures `assets/islands/` and `lib/screens/island_spots.dart` (where each
    building goes) are made by `python tool/me_climb_art/make_islands.py`:
    bare islands plus each building by itself, so unbuilt ones show as ghosts.
  - Tap an island: `island_sheet.dart` (buildings with clues and Build,
    villager and treasure counts, Lore Book). The bar (`climbNextLine`) never
    names a hidden word. Two fingers together show the whole climb. Tap your
    gold piece to change your name (the name card is gone).
  - The village's Journey (`JourneyScreen`) is the same `MeClimb`.
  - Villagers page (`villager_album.dart`) is wooden shelves;
    `villager_figure.dart` draws one villager with the planet's 3D parts.
  - **Word to learn is put away** (Ryan: "for now"): `LearnScreen` and
    `WordBookScreen` and their saves are kept, but nothing opens them.
  - `flutter test tool/me_climb_shots_test.dart` renders `build/shots/me-*.png`.
- **Polish round 1** (branch `polish`, 2026-12-24; from four review agents,
  Ryan picked "the blockers and the first 10 minutes").
  - **Village saves:** `_snapshot` now saves `turn` (without it harbors 2-6
    were scrambled on every visit), and a save before the first word scan
    keeps the buildings the save already had (`_scanned`).
  - **Village Words screen:** letters fill the bottom edge to edge
    (`_RackTray`), Swap is in the top row (`_SwapButton`, key
    `swap-letters`), no Shuffle and no grid button (the grid style is in
    Settings only). `tool/village_words_shots_test.dart` renders it.
  - **Words:** two lists. `hand_bad_words.txt` = not words at all;
    `assets/words/not_for_kids.txt` (from `tool/dictionary/sources/`) = count
    if a player spells them, but no game offers or plays them. After changing
    either, run `tool/dictionary/clean_game_words.py`; `test/kid_words_test.dart`
    guards it. Bottle Words and Duck Pond pick by position: replace an entry in
    place, never delete one.
  - **First ten minutes:** a brand-new village is dealt HUT's letters
    (`kFirstWord`, `dealFirst`); welcome is 3 cards; the Daily's tip follows
    the word level and its boxes say SECRET WORD; a new player's word level
    starts with nothing picked; the Family tip needs a family.

- **Polish round 2** (branch `polish-2`, merged to master 2026-12-24 on Ryan's
  OK). Start-up is the W tile on paper from the first moment
  (`tool/icon/make_icon.py` makes the adaptive icon and splash; no dark
  start-up), `WordlerLoading` replaces every spinner. The game draws behind
  the phone's bars (`wordlerOverlayStyle`; `wordlerOverlayOnSoil` over brown;
  `SheetBars` round every bottom sheet). Upright only. `FriendlyError` for a
  broken page. `GlobeArt` keeps at most two maps (`prepareMapFor`), and only
  loads by itself outside tests (`whenLoaded`). Unreadable saves are set aside
  as `<key>_unreadable`. Online game numbers start from the day
  (`nextGameNumber`) so a game is never one already paid. `DayWatch` /
  `todayKeyProvider` notice a new day: watch it wherever "today" matters.

- **Tap to place** (branch `tap-to-place`, merged to master 2026-12-24 on Ryan's
  OK). Tap a letter, then a square, on every board (`lib/game/held_tile.dart`,
  `heldTileProvider`; dragging still works). `GridBoardView._placeHeld` follows
  the same rules as a drop; a refused square keeps the letter in hand. In the
  village a tap on a placed letter still opens its card (a loose letter's card
  has "Move this letter"), and zoomed far out the first tap comes closer. Swap
  asks before it spends coins (`_onSwap`), not for free Swaps or Shop packs.

- **Village fixes** (branch `villager-bag-fixes`, merged to master 2026-12-25 on
  Ryan's OK after an A53 look; the hour wait, the Farm's Swap and the Well were
  checked by tests only). Ryan's rules, which replace older notes above:
  - Build view's top bar is one row: Back, Planet, Swap, Bag. The Island map
    page and the built / friends / Well / Jump chips are gone.
  - **Bag** (`TileZone.bag`, `LetterBagTray` in `lib/ui/letter_bag.dart`): its
    letters go straight onto the board; the rack refills from the pool, never
    from the bag (unless the pool is empty). At most `kBagSize` (20); extras go
    back to the pool, and a gift pushes out the oldest letter.
  - **Free Swaps** come back an hour after use (`swapsResting`, save
    `swapUses`), 1 for everyone, +1 Farm, +1 Shrine of Wind. A Swap that costs
    coins never asks first; it only says when you are short.
  - **Well:** only your own, one letter every 4 hours (`wellWait`, save
    `wellAt`), a drop beside it on the planet. Roads share only the Farm.
  - Villager card: no Another idea / Different wish; See the others.
- **Me and roads, music and turn** (merged to master 2026-12-25 on Ryan's OK).
  Me's islands rest one at a time with a small card (`IslandSheet`). Roads on
  the planet are plain letter tiles in the region's colour; houses have a tidy
  lawn, no fences, no letters beside them. Music is silent while the app is
  away; Home's planet turns at one steady speed.
- **Walkthrough fixes, notifications, shrines** (branch `walkthrough-fixes`,
  merged to master 2026-12-25 on Ryan's OK after an A53 look).
  - **Family game notifications:** a note when someone challenges you or plays
    (Android, about 15 minutes when the app is closed, 8am-9pm). Not checked
    between two real phones. Instant ones need Firebase's paid plan.
  - The planet's goal card opens `IslandSheet` (the Journey page is gone); the
    village opens where you last built (`lastBuilt`); fair game cards are short
    with a "?" for the full rules.
  - **Shrines** stand on the planet beside the square they were found on
    (`GlobeVillage.shrines`, `TinyTown`), each with its own art
    (`tool/globe_art/shrines_part.js`, rebuilt with `make_town_life.py
    --shrines`). A tap opens `ShrineCard`; the power works once a day (save
    `shrineDays`, `lib/explore/shrine_powers.dart`): Sight shows the nearest
    hidden thing, Wind clears fog off one in a reached region, Songs gives one
    villager a heart, Plenty gives any letter. The always-on gifts stay.
    Claude Code picked the powers; Ryan may change them.
  - A building is drawn smaller when that uncovers a plain word behind it.
    Villager homes don't shrink, and packed spots can still hide a letter.
  - The region label in Words fades after 3 s. Hint buttons share one look.
    Settings is grouped into short cards.
- **Two fair games** (branch `two-fair-games`, merged to master 2026-12-25 on
  Ryan's OK). Ryan's direction from now on: **add nothing new; simplify, look
  better, feel smoother.** The Letter Fair offers only Tug of Words and Helter
  Skelter, as two `FairCard`s (the flags are gone). `kOpenFairGames`
  (`lib/fair/fair_homes.dart`) is the switch; the other five are kept to unlock
  later. A hidden game can't be started, but one already going shows until it is
  finished (`fairLeftoversProvider`). Today's extra alternates between the two;
  any fair game played wins it. Hidden games' tests call `openAllFairGames()`.

- **spec-45 villagers tell you, steps 1-2** (branch `villager-news`, merged to master 2026-12-30, not pushed; spec
  `specs\spec-45-villagers-tell-you.md`).
  - **Girl or boy:** every villager is one (`Villager.girl`; `withBoysAndGirls` fills it in for old saves and
    keeps the couples that already are). Only a boy and a girl go on dates (`nextCouple`). Naming says
    "It's a girl! What's her name?"; the card's pencil can change it until they date (`canTurn`). New hair:
    pigtails and a bow.
  - **The news movie:** `villageNews()` in `lib/villagers/catch_up.dart` (pure; lines in `catch_up_lines.dart`)
    decides once, on arrival, whether there is enough to tell: at most one a day, never two about the same
    thing. A villager tells about a new building or home, a neighbour or a word, then one choice (what to
    bring, or what to play), which makes the two pals (`TownNotes.pals`). Closing early costs nothing.
    Screen `lib/screens/village_news.dart`, painter `news_painter.dart`, hook-up `village/news.dart`.
    Whoever has news waits at the newest building with a bubble (`GlobeView.teller`); a "has news!" button
    shows in Words, and on the planet only while the bubble is out of sight.
  - **The tidy card** (`VillagerCard`): face (and partner), hearts, one line (`villagerLine`) and one big
    button. Hosts that can go there implement `VillagerHelp`. The list of everyone is Me > Villagers.
  - Pictures: `tool/news_shots_test.dart`, `tool/album_shots_test.dart`,
    `SHOTS=1 flutter test test/garden_play_test.dart`.
- **spec-45 steps 3-4 and character moves** (branch `avatar-moves`, merged to master 2026-12-30, not pushed).
  - **Moves:** `lib/people/person_moves.dart` (9 moves; wave from the elbow, bent arms in `person_view.dart`).
  - **Stories as movies you steer:** the old pop-ups for dates, moving in, getting ready and a little one are gone.
    `lib/villagers/story_movies.dart` (pure): `storyTale(...)` says which one waits (`TaleKind`), `movie()` its
    pages and two choices, `seen()` what the choice does; `stepMovie` is one date or day of getting ready ("Where
    to?": a scene or one of your buildings). Words in `story_lines.dart` (a line for every building in
    `kPlaceLines`; keep each under 12 words). `MovieScreen` (`screens/village_news.dart`) plays news and stories
    alike; wiring in `screens/village/stories.dart`. Leaving early or "Not yet" never costs anything.
    The move-in and the little one come the day after the last step.
  - **"We need a bigger house!"** (`HouseWant` in `town_story.dart`, saved in the village's notes): a couple with no
    house for two, or a family with no room for a child, asks once. `housePlot` (`lib/village/house_plot.dart`) marks
    yellow squares next to your letters where real words are sure to fit; any other new house that is big enough
    counts. The couple gets it before anyone without a home (`whoLivesWhere(waiting:)`). `Villager.house` is the house
    someone chose; older families without one live where they did.
  - Pictures: `tool/story_shots_test.dart`; `tool/house_plot_try_test.dart` tries the spot finder on two real villages.

## Product direction (set by Ryan, 2026-11-14)

Mr. Wordler is becoming a **cooperative word game for families**, aimed
especially at kids and older players; a friends-group mode comes later.
Each person keeps their own plot; a shared world grows from things the
family does together. Approved build order (each a spec, drawn on the
design canvas first and approved there before any code):

1. Word levels (spec-06, merged).
2. A whole family on one phone (spec-07, merged): several players, each
   with a plot and a level; a daily family word solved by passing the
   phone. No server.
3. Accounts and a family code (spec-08, merged; Firebase).
   Child-privacy decisions are Ryan's.
4. Family word and family map online (spec-09, merged).
5. Helping: letter gifts, requests, ready-made cheers, no open chat
   (spec-10, merged).
6. Town Square, weekly family vote (spec-13, merged); family level and fog
   still to come.
7. Playing together: Word bridge (turn-based first), Word buddies.

### Next direction: Explore (Ryan, 2026-11-18/19)

Ryan doesn't enjoy playing yet ("good but not engaging"). The hook will be
**exploring**, not collecting resources. The harvest / building-upgrade
boards (canvas row "spec-15 ideas", K151-K156) are **tabled**. Ryan
approved all of the ideas below. Before any code: rethink the family
game for this, then mock everything up on the canvas.
- **Fog and regions:** the village starts in a clear meadow; words clear
  fog. Rings outward need longer words (Meadow 3+, Forest 4+, River 5+,
  Hills 6+, Mountains 7+), scaled down by word level (Sprout's mountains
  ask for 4). Same map every time: generated from a fixed seed and saved.
- **Special tiles to reach (these are what you collect):** treasure
  chests (coins, golden letters), villagers, shrines that unlock features
  (Swap, bigger rack, music...), ruins rebuilt with a themed word, rivers
  crossed only by a word long enough to span them, boulders with a fixed
  letter to spell through, golden double-XP squares, big landmarks
  (waterfall, castle, lighthouse).
- **XP for every new word** (more for long words, rare letters, first
  discoveries); levels give small treats, the map gives the big goals.
- **Little people:** connect a word to one and they move in, wander your
  word paths (later with purpose: home, job), can be named, and have
  wishes ("a word about cats"); this replaces "village orders".
- **Later:** day/night and seasons, Mr. W story quests, a discovery
  journal of everything found, a family fog map.
- **Shared island (family, approved 2026-11-19):** the whole family lives
  on one map. Each person's village starts at its own spot on the coast,
  with fog between. Fog anyone clears is cleared for everyone. A word that
  touches a family member's word joins the two villages with a road (a big
  shared moment). A family landmark in the center fog (e.g. a ruined
  lighthouse) is restored by reaching it from all sides; it replaces the
  Town Square bricks (the vote can stay). Villagers visit along roads.
  Nobody changes anyone else's tiles; each side's region rules follow
  that person's word level. Extras: keys found on one side that open a
  gate on another's, and a shared family discovery book.
  Open: what's in the middle; one-phone families; where new members start.
- **Play together (approved 2026-11-19):** live co-op mini-games when two
  family members are on at once, like Clash Royale's friendly battle but
  family vs the puzzle. Ryan's seed: given a meaning and some letters,
  spell the word together. Co-op ideas: Split Letters (letters split
  across phones), Picture and Letters (kid sees a picture, grown-up the
  letters), Word Bridge, Word Chain, Hot and Cold. **Picking a game:** a
  wheel spins, lands on 4, everyone votes (2026-11-19). Ryan also wants
  friendly versus modes for 1v1, 1v2, 1v3 and 2v2 (ideas: Tug of Words,
  Letter Snatch, Territory, Bridge Race, Word Dragon boss; handicaps by
  word level).
- **Chapters, so the game never ends (2026-11-19):** 1 Explore (ends at a
  wall around the center that opens only when the whole family is joined
  by roads); 2 Rebuild the town (a set number of buildings, vote picks
  the order); 3 Protect the town (gentle: fog creeps back, a weekly fog
  creature the family drives off together; nothing is ever destroyed);
  4 Sail to a new island (new biome, harder words), which repeats.
  Joining villages should also give real bonuses, not only the moment.
  Watch out: one family member who stops playing must not block the wall.
- **Build order (updated 2026-11-22):** spec-15 Explore, spec-16
  Villagers, spec-17 Real words only, spec-18 Letterra planet, spec-19
  Letterra together (shared fog, roads, Lantern), spec-20 Sea friends, then
  Play together, then day/night, seasons, quests. The flat "Shared island"
  below became Letterra.

- Keep it gentle: no region locked forever; a hint when stuck.
- **Canvas row "Chapter 1 ... and the game wheel"** (boards M161-M168,
  2026-11-19): Ryan likes the concept; the art is placeholder.
- **spec-15 decisions (Ryan, 2026-11-19):** faint outlines of special
  tiles show through the fog; the existing village becomes the starting
  meadow (nothing lost); region lengths Meadow 3+, Forest 4+, River 5+ to
  cross, Hills 6+, Mountains 7+ (Sprout capped at 4); XP levels give small
  treats (bigger rack, free Swap, decorations), shrines unlock features;
  the middle landmark is a lighthouse for now.
- **Art, later (Ryan, 2026-11-19: mock-ups look "AI slop"; functionality
  first, looks after).** Plan: Ryan picks one of ~4 style directions on
  the canvas (soft 3D toy, low-poly diorama, hand-painted storybook,
  chunky isometric 3D) and a written style guide follows. 3D avatars,
  villagers that walk and buildings made with the Meshy skill (models,
  rigging, walk cycles), then pre-rendered to sprite sheets (8
  directions) so Flutter stays 2D and fast. The island map becomes one
  painted illustration with fog layers, like Royal Match / Hay Day maps.
  Consider a human artist for a few key pieces to anchor the style.

### Letterra, the family planet (approved 2026-11-22)

Source: `Desktop\MrWordlerScreenshots\research\2026-11-22-letterra-planet.md`;
spec: `specs\spec-18-letterra-planet.md`. "Letterra" is a working name.
- A tiny planet replaces the flat shared island. 8 harbor spots on the Sunny
  Shore (equator); each person climbs bands inward toward the Great Lantern
  at the North Peak: Meadow, Whisper Woods, Ribbon River, Ruin Hills, Echo
  Mountains, Cloud Cap. Word lengths 3/4/5/6/7 as spec-15. Empty spots are
  open bays of sea; friendly sea monsters (Inky, Gulp, Nessa, bottle crabs)
  live in the Deep. A soft grey fog, the Hush, covers the unexplored land.
- Home becomes a globe zoomed on your harbor (tap your village to go in,
  swipe to turn to family); a whole-planet view replaces the Island map page.
- Parts: spec-18 planet layout + globe Home; spec-19 shared fog, roads
  joining villages, the Cloud Cap wall, the Lantern (replaces Town Square
  bricks; the vote stays); spec-20 sea friends.
- **Sea friends' jobs (Ryan, 2026-11-28):** the sea stays pretty and blue
  everywhere, in Words too (never greyed out). Later, sea animals bring you
  the letters your family gives you, and bring the Wordler challenge game.
- Home decisions T201-T206: Time Attack is removed (stats stay in storage),
  gifts show only in the village, Journal / Villagers / XP live on Me.
- Spec-17's rule holds everywhere: any word shown or required must be real
  both ways.

The design canvas is the claude.ai artifact "Mr. Wordler - App Flow"
(https://claude.ai/artifact/C4fYPKs7owUmfUDfM1VK7L): rows for the family
concept, each spec's proposal, and dated real-phone screenshots.

## Key architectural decisions

- **Riverpod** (`flutter_riverpod`) for all real game state via
  `StateNotifierProvider`; legacy `provider` package is kept *only* for
  `ThemeNotifier` (dark mode), imported with `hide ChangeNotifierProvider`
  (and `hide Consumer` in `main.dart`).
- **One shared grid engine** (`lib/game/`) backs every mode. Each mode
  screen wraps its content in its own `ProviderScope(overrides:
  [gridConfigProvider.overrideWithValue(...)])` so modes never share
  state. `gridGameControllerProvider` intentionally throws if
  `gridConfigProvider` isn't overridden.
- **Lazy rendering for the 500x500 board.** Words view (`GridBoardView`
  with `cellSize`) builds only visible cells inside
  `InteractiveViewer.builder`; the planet (`GlobePainter`) draws ground,
  grass and blocks as one draw call each and paints nothing while still.
- **The planet is a pure rendering of the board**, not a separate data
  model: `computeStructures(runs)` (`lib/village/structures.dart`) derives
  buildings fresh each time, and `homesOf` / `streetHit` give the geometry
  both painting and tapping use. Only board/rack/pool plus
  `reachedLandmarks`, `discoveredWords` and `lastCashedOutScore` are saved
  (`village_save.dart`).
- **Word checks are injectable:** `wordCheckProvider` (defaults to the
  dictionary) is used by word-landing feedback and the village word scan,
  so tests can fake it (tests don't load the real word list through the app).
- **Accessibility-first for Village Builder** (explicit user directive):
  no timers, no punishing fail states, gentle positive feedback only.
  Tile letters never grow with text size (`TextScaler.noScaling`); the
  whole rack must always fit.
- **The word-landing banner can carry a note** (`landingNoteProvider`,
  default none): the Daily overrides it so the secret word lands as
  `HORSE · Secret word!`.
- **Verification policy:** risky changes go on a feature branch with
  analyze + related tests before every commit and an on-device check before merge.

## Design system (spec-03)

- **Every color, text style, size and radius comes from
  `lib/ui/tokens.dart`** (`WColors`, `WModeColors`, `WText`, `WSize`,
  `wLip()`); `buildWordlerTheme()` is the app's one ThemeData.
  `test/tokens_test.dart` checks WCAG contrast and fails if
  `Colors.deepPurple/orangeAccent/greenAccent` come back. Nothing is
  smaller than 14px text.
- Fonts are bundled: **Lilita One** (titles, buttons, numbers, tiles) and
  **Atkinson Hyperlegible** (everything else), in `assets/fonts/`.
- Shared widgets in `lib/ui/`: `ChunkyButton`/`ChunkyIconButton`,
  `ChunkyCard`, `PillChip`, `WordlerScaffold`, `WordlerDialog`/
  `showWordlerDialog` (each action closes the dialog first),
  `ModeStartView`, `GameLayout` + `confirmLeaveRound`,
  `check_result_dialog.dart`.
- Light theme only: `darkTheme` points at the same theme and the switch is
  hidden; `ThemeNotifier` and its saved value are untouched.

## Code organization

```
assets/
  fonts/             Lilita One, Atkinson Hyperlegible (+ OFL licenses)
  images/            village_preview.png (Home picture with no village yet)
  words/             word_of_the_day.json (120 words + plain meanings)
  village/           buildings/*.png (sprites), cards/*.png (tap-card art),
                     buildings.json (sprite anchors: the pixel that sits on
                     the ground at the word's middle cell)
lib/
  game/              Shared grid engine
    grid_config.dart, grid_game_state.dart, grid_providers.dart, tile_location.dart
    grid_game_controller.dart  Move/draw/trade/swap; currentWordRuns()
    balanced_draw.dart        Infinite Estate's balanced refill rules
    letter_tile.dart          LetterTile (+ TileFx animation, stripe, faceColor)
    word_runs.dart            WordRun; across/down runs through a cell
    word_landing.dart         tileLandingProvider, wordCheckProvider, fxFor
    word_landing_banner.dart  The "CAT" banner over the board
    grid_board_widget.dart    GridBoardView/GridRackView/GridTileWidget + GridTheme
  ui/                Design tokens + shared chunky widgets
  screens/
    home_screen.dart          Swipe pages Me | Play | Family (spec-11)
    home_tips.dart            Mr. W's tips + hidden-for-today (none on Family)
    family_page.dart          The Family tab, plain (spec-24); its words are
                              in online/family_page_lines.dart
    mode_start_pages.dart     Time Attack's start page
    time_attack_screen.dart, daily_challenge_screen.dart
    infinite_estate_screen.dart  The village (Words + planet)
    portfolio_screen.dart, stats_screen.dart, settings_screen.dart
    Navigation: Home -> Time Attack start page -> round (Start replaces the
    start page, so leaving returns Home); Home -> "Visit your village" and
    the Daily card go straight in.
  village/
    magic_word.dart           The 8 magic words + their building defs
    structures.dart           BoardStructure, computeStructures(runs), stripes
    words_camera.dart         Words view's middle square and zoom
    village_layout.dart       Walkable squares, letters' middle, villager figure
    village_art.dart          Loads buildings.json (tap-card pictures)
    village_cards.dart        Building/word/meaning cards, first-building helper
    village_rewards.dart      First-building coins, free Swaps
    landmark.dart, bridge_transform.dart
    discovery_journal_view.dart  Journal sheet (+ "What it means")
    village_save.dart, village_save_migration.dart
  settings/          settings_controller.dart (textSizeStep, reduceMotion)
  portfolio/         Neighborhoods/property tiers/currency/XP
  daily/             Daily puzzle: daily_themes, daily_puzzle (theme, secret
                     word, 21 letters), clues + streak (daily_challenge_*),
                     daily_tier (prize step, secretWordCoins), share_card;
                     word_of_the_day + its once-a-day claim controller
  stats/             Mode stats (Infinite high score; old Theme Rush times kept)
  dictionary/        Tap-for-definition (dictionaryapi.dev, cached locally)
  components/        Timer, word validator (findValidRuns), letter generator
  util/              ThemeNotifier (dark mode, legacy `provider` package)
```

SharedPreferences keys: `infiniteEstateVillageSave`, `portfolioData`,
`dailyChallengeData`, `modeStatsData`, `leaderboardEntries` (unused since
spec-04, kept), `isDarkMode`, `textSizeStep`, `reduceMotion`, `wordOfDayData` (spec-05),
`familyWordData` (spec-07), `familyOnlineData` (spec-08, per player;
spec-10 adds `claimedGifts` inside it, spec-24 `seenNotes`), `homeIntroSeen`, `showTips`,
`hiddenTips` (spec-11, per phone), `musicOn`, `musicVolume`, `soundsOn`, `soundsVolume` (spec-12, per phone),
`definitionCache_*` (website meanings; since spec-23 only used for a word
with no meaning shipped in the app),
`infiniteEstateVillageSave_beforeSlide` (per player, spec-19: the village
as it was before it moved harbor).

## Testing

- `flutter analyze` — clean except the pre-existing `bananagramsTiles.dart`
  filename-casing lint.
- **Don't run the whole suite for each change** (Ryan, 2026-12-24: it takes
  too much of his computer). Run only the test files that touch what changed
  (`grep -l` the changed file or widget name in `test/`). Run everything only
  before a version goes to friends or a store, or after a change to something
  every page uses (saves, the board engine); ask Ryan first, and use one
  copy with `-j 2`, never several copies at once.
- `flutter test` — 1048 tests as of spec-42, 1037 tests as of the living town (the old street walkers' tests went), 1041 as of the one Build view (2026-12-15), 1028 as of the letter town (2026-12-15), 1022 as of villager homes and reminders (2026-12-15), 993 as of the visit fix (2026-12-15), 990 as of the opening story, 982 as of the Sprint 1 grid fix, 958 tests as of 2026-12-10 (spec-41 and the family tile colour), 940 as of villager looks, 936 as of family villagers, 931 as of the straight letters, 899 tests as of spec-36/37, 889+ as of spec-34/35 (889 before the Journal removal), 873 as of the XP pop, 869 as of the Daily countdown, 864 as of spec-33, 806 as of the UI cut list, 806 as of spec-29, 774 as of spec-28, 740 as of spec-27, 703 as of spec-26, 665 as of spec-25, 623 as of spec-24, 566 as of spec-19, 514 as of spec-23, 500 as of spec-22 E, 486 as of spec-22 D, 474 as of spec-21, 447 as of spec-22bc (the old Village view's tests went with it), 443 as of spec-22a (442 as of spec-18b, 413 as of spec-18, 336 as of spec-16, 300 as of spec-15). 1208 as of tap to place.
  `test/family_word_online_test.dart` and `test/helping_test.dart` play
  out the family word, map and helping on the fake server.
  `test/family_online_test.dart` plays out families on the fake server. `widget_test.dart` loads the
  real fonts (`loadAppFonts`) so layout-fit checks match the phone.
- Prefer the real phone for visual checks; `adb exec-out screencap -p`
  grabs a screenshot.

## Known open items / next steps

1. **spec-24 on the Samsung:** install it and check the Family tab fits one
   screen at 1.15 and scrolls cleanly at Extra large.
1. **spec-19, still to see on a phone:** the first road (neighbouring harbors
   are about 160 squares apart), the clouds opening, the Lantern, the weekly
   goal, and how roads, visiting villagers and pane marks look.
1. **One account on two phones** shows the family whichever village was sent
   last (the Samsung's "Me" is Ryan's own account with an older village).
   Needs Ryan's decision.
1. **Still to see on a phone:** spec-09 steps 2-4 (Child 1 finishes the
   family word on the Samsung; +10 coins each; Child 1's +20 for an
   early guess) and step 8 (the shared list when someone asks to join);
   the spec-10 gift box for several letters on the Samsung (it was
   interrupted by another app on 2026-11-16; a widget test covers it).
1. **iPhone, never installed yet** (2026-12-11): the first Sideloadly install of a GitHub build (run #5 or later, with Firebase) is the first real check of the app on iOS: layout, sounds, the planet, Google sign-in and joining the family online. Steps: `docs/IPHONE.md`.
1. **spec-41 far side, still to see on a phone:** harbors 2-6 (a family's 4th member or later) are checked only by tests and `tool/own_way_up_shots_test.dart`. Look at one when a 4th person joins.
1. **spec-40** (`specs\spec-40-level-shores.md`, branch `spec-40-words-turn`, NOT merged): square rings / a turned Words board. Superseded by the straight-letters camera turn and spec-41 (own way up); Ryan rejected reshaping the coast, so don't merge it.
1. **Test phones now (2026-12-10):** the S24 (`R5CX213D2EJ`, Ryan, harbor 1) and a Galaxy A53 (`R5CT40DE3QF`, Brocc, harbor 0), both in the online family "Test With Max", app `com.wordler.mrwordler`. Both have build **2041** (master `9882a05`); the next build number is 2042. Install with `flutter build apk --release --build-number=N` then `adb -s <serial> install -r ...`; force-stop the app before screenshots.
1. **Retired 2026-12-10 (Ryan: not used for testing any more):** a Pixel 7 (`2B141FDH2006VR`) on a secondary
   user profile: install with `adb -s 2B141FDH2006VR install -r --user
   10 ...` and read prefs with `run-as com.example.namer_app --user 10`.
1. **Left out of spec-07:** removing a player, and tapping a word for its
   meaning while visiting a village.
1. **Explorer and Builder on the phone:** only Sprout could be played on
   the day spec-06 was checked (one Daily a day); look at the other two
   levels on a later day.
1. **Daily with no Swap:** keep watching for a Daily that leaves one
   letter fitting nowhere; the planned fix is letting a round finish with
   a letter or two left over for a lower prize.
2. **spec-06:** building upgrades, village level, building plans,
   districts. Later: a Word book page, hints/assist mode, power-ups.
3. **Dark palette** (the app is light-only; switch hidden).
4. **Ocean Ave's "+15s starting time" perk** isn't applied by Time Attack
   yet (fixed 3:00).
5. **Well's once-per-visit limit** and the free Swaps reset when the
   village screen reopens (session-only, not saved), by design.
6. Rack pins are intentionally not saved across sessions.
7. The Village view chip row (score, buildings, Journal) wraps to two
   lines on the S24+; worth a design look.

- **Two-phone automated test** (2026-12-08, A53 + Samsung, family "Test With Max", driven over adb with `uiautomator dump` labels; helper `build/auto/ph.sh` is untracked). All fair games passed across phones (family word, Duck Pond, Bottle, Bridge, Tug, Skelter, Balloon). Fixes: Fair header pinned to top, Bottle badge no longer double counts, Balloon deals a hand when the balloon arrives after the screen opens. Me has a Change name button (synced to the family). **Family map buttons removed** (screen code left, unreachable); weekly goal stays. Picture Post, letter gifts, cheers, thank-you and Ask for a letter were checked between the S24 and A53 on 2026-12-10 (all synced live both ways). Open: ~~planet harbor tags read "Me" on both phones~~ (Sprint 1); Tug end screen keeps a stale "LIVE" line; Skelter stars look brown. 900 tests.

- **spec-38 Family Hangman** (2026-12-08; spec `specs\spec-38-family-word-game.md`, Ryan approved as written). The family word is its own game: the Daily no longer uncovers its letters. Each person has **2 guesses a day** (`kWordGuessesPerDay`): a letter (right fills every slot for everyone, wrong is listed as missed, a letter already tried is free) or the whole word. Same coins as before (guess it early +20 each, all letters out +10 each, once a day). Pure rules `guessLetterOn` / `guessWordOn` in `lib/online/family_online_models.dart`; `FamilyDay` gained `missed` and `guesses`; one phone has the same in `FamilyWordController.guessLetter/guess` (guesses are per player id). Shared screen part `lib/screens/family_word_play.dart` (`WordGuessPanel`). Family page lines say "guessed today / no guess yet"; the card says "N guesses left. X of Y letters found." with Guess, or Pass on one phone. Rules **published 2026-12-08** (live hash checked); `tool/family_server` checks it (195 pass). Played between the A53 and Samsung by adb (letters, a miss, solve by word, sync both ways). Not built: Mr. W's free noon letter, word length by word level (the day's word is still the Word-of-the-day list's 7-letter-ish pick). Old `recordPlayed` / `uncoverShare` code remains but nothing calls it.
- **Loading screen** (2026-12-08): `LoadingScreen` (`lib/ui/loading_screen.dart`) shows while the planet's art loads (`AppRoot`) and until Home's planet data is ready (`_planet`, 8 s fallback), so Home never shows a bare sky with Level 1 / 0 coins. Skipped under tests.
- Two-phone adb testing: stale `build/` after OneDrive can fail Gradle with "Changes are not tracked"; `rm -rf build` fixes it (keep `build/auto/ph.sh`). Deleting a family's `days/<day>` doc in the Firebase console resets that day's family word for retesting. 907 tests.

- **Cleanup + audit fixes** (merged 2026-12-08): Play has no goal banner or Today strip (streak, Next daily and word tick live on Me); Words' top bar is one row (bag, Journey, villagers; no level chip, no Build chip); Settings > Privacy (`privacy_screen.dart`, page in `firebase/hosting/privacy/`, deployed by Ryan with contact email) and Licenses; Tug end screen drops a stale note; Skelter stars are icons. Debug key backed up in `Desktop\MrWordlerScreenshots\keys\`. 917 tests.
- **spec-39 Word to Learn** (merged 2026-12-08, installed on A53 + Samsung, lesson played on the Samsung; spec `specs\spec-39-word-to-learn.md`, Ryan approved). Four cards (meet, guess the meaning, full meaning, use it) then an optional own sentence; pays +10 coins / 20 XP once a local day (`kLearnCoins`, `addPlayReward`), own streak. `lib/learn/learn_word.dart` (pure: `learnWordFor`, quiz choices), `learn_controller.dart` (key `PlayerKeys.of('learnData')`, `BookEntry` stamps bronze/silver/gold, reviews due after 3 and 10 days), `lib/screens/learn_screen.dart`, `word_book_screen.dart`, `_LearnStrip` on Me. **390 words** (35 hand-written + the rest from Haiku via `tool/learn/make_learn_words_ai.py`, run by Ryan with his key; candidates in `tool/learn/candidates.txt`, wordfreq Zipf <= 3.3; levels 33/87/115/155) in `assets/words/learn_words.json` (made by `tool/learn/make_learn_words.py`; the spec wanted 365 via Haiku, needs Ryan's key); levels 1-4 by word level. Not built: family "Teach the family", themed weeks beyond the 5, word of the day link.
