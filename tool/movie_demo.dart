import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_moves.dart';
import 'package:namer_app/people/person_view.dart';
import 'package:namer_app/screens/village_news.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/villagers/catch_up.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/story_movies.dart';
import 'package:namer_app/villagers/town_story.dart';
import 'package:namer_app/villagers/village_book.dart';

// Plays the characters' moves and the movies about two villagers on a phone,
// with made-up villagers; it reads and writes no village. Prints how smooth
// each part was. For a test phone only (it takes the app's place until the
// real one is installed again):
//   flutter build apk --release -t tool/movie_demo.dart

const _at = 455 * kPlanetBoard + 250;
const _rows = {
  HomeKind.cottage: ['TO', 'ON'],
  HomeKind.longhouse: ['TAB', 'ONE'],
  HomeKind.manor: ['VAN', 'ARE', 'NET'],
};

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  await GlobeArt.load();
  SchedulerBinding.instance.addTimingsCallback(_times.addAll);
  runApp(ProviderScope(
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildWordlerTheme(), home: const _Demo()),
  ));
}

final _times = <FrameTiming>[];

void _report(String part) {
  if (_times.isEmpty) return;
  final ms = [for (final t in _times) (t.buildDuration + t.rasterDuration).inMicroseconds / 1000]..sort();
  // ignore: avoid_print
  print('DEMO $part: ${ms.length} frames, middle ${ms[ms.length ~/ 2].toStringAsFixed(1)} ms, '
      'slow ${ms[(ms.length * .95).floor()].toStringAsFixed(1)} ms, over 16 ms: ${ms.where((m) => m > 16.7).length}');
  _times.clear();
}

class _Demo extends StatefulWidget {
  const _Demo();

  @override
  State<_Demo> createState() => _DemoState();
}

class _DemoState extends State<_Demo> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 60))..repeat();
  final _now = DateTime(2026, 12, 30);

  static const _looks = [
    PersonLook(hair: 'short', hairColor: 2, skin: 1, clothes: 'hoodie', clothesColor: 5),
    PersonLook(hair: 'curly', skin: 2, clothes: 'hoodie', clothesColor: 0),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_play());
  }

  Future<void> _play() async {
    await Future<void>.delayed(const Duration(seconds: 14));
    _report('moves');
    final otto = Villager(id: 'v1', name: 'Otto', cell: _at, hearts: 3, girl: false);
    final nova = Villager(id: 'v2', name: 'Nova', cell: _at, hearts: 3, girl: true);
    BlockHome home(int row, int rows, int cols) => BlockHome(cell: row * kPlanetBoard + 250, rows: rows, cols: cols);
    final cot = home(455, 2, 2), cot2 = home(460, 2, 2), long = home(462, 2, 3);
    final single = VillagerBook([otto, nova]), couple = single.pair('v1', 'v2', _now);
    TownStory story(int steps, {bool kid = false}) =>
        TownStory(a: 'v1', b: 'v2', kid: kid, need: kid ? 7 : 5, steps: steps, told: steps, on: '2020-01-01');
    StoryMovie tale(VillagerBook book, List<BlockHome> homes) =>
        storyTale(book: book, now: _now, homes: homes, livesIn: book.homesIn(homes))!.movie(plot: true);
    const mill = NewsThing(key: 'MILL', name: 'mill', pic: 'mill', band: Band.ribbonRiver, big: 5);
    for (final (name, movie) in [
      ('ask', tale(single, [cot])),
      ('date', stepMovie(story(1), otto, nova, _now, places: const [mill], band: Band.meadow)),
      ('move in', tale(single.begin(story(5)), [cot, cot2])),
      ('bigger house', tale(couple, [cot])),
      ('house built', tale(couple.wanting(const HouseWant(a: 'v1', b: 'v2', kid: true, kind: HomeKind.longhouse)), [long])),
      ('little one', tale(couple.begin(story(7, kid: true)), [long])),
    ]) {
      if (!mounted) return;
      await showMovie(context, MovieShow.story(movie, (h) => _rows[h.kind]!));
      _report(name);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFBFE3F0),
        body: SafeArea(
          child: GridView.count(
            crossAxisCount: 3,
            childAspectRatio: .72,
            children: [
              for (final (i, m) in PersonMove.values.indexed)
                Column(children: [
                  PersonFigure(look: _looks[i % 2], height: 130, clock: _clock, doing: m),
                  Text(m.name, style: WText.label),
                ]),
            ],
          ),
        ),
      );
}
