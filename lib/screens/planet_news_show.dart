import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../letterra/globe_view.dart';
import '../letterra/planet.dart' show Band, kPlanetBoard;
import '../letterra/planet_data.dart';
import '../letterra/street.dart';
import '../letterra/town_life.dart';
import '../players/player_summary.dart';
import '../players/players.dart';
import '../ui/tokens.dart';
import '../villagers/planet_news.dart';
import 'news_painter.dart';
import 'planet_news_painter.dart';
import 'village_news.dart';

// Planet News as a movie (village_news.dart plays it): the pictures of
// planet_news_painter.dart, the flight over the real planet, and the vote.

/// [family]: whose planet it is, you first. [vote] keeps your vote and gives
/// the week with it in. [folk]: who walks about in each village.
MovieShow planetNewsShow({
  required PlanetNews news,
  required PlanetData planet,
  required List<Player> family,
  required Map<int, List<TownFolk>> folk,
  required NewsWeek Function(String end) vote,
}) {
  MovieFrame frame(PlanetPage page, {List<NewsStay> stays = const [], String? word, bool ask = false, Widget? under}) {
    final x = PlanetNewsPainter.speakerX(page.shot);
    return MovieFrame(
      page.by.who,
      page.text,
      NewsCast(band: Band.meadow, actors: [NewsActor(page.by.who, .5, NewsAct.talk)], speakerX: x),
      word: word,
      ask: ask,
      under: under,
      picture: (clock, low, still) {
        final painted = RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: PlanetNewsPainter(news, page, clock, low: low, family: family, stays: stays, still: still),
          ),
        );
        final visit = page.visit;
        return visit == null
            ? KeyedSubtree(key: const ValueKey('news-studio'), child: painted)
            : Stack(key: const ValueKey('news-flight'), fit: StackFit.expand, children: [
                PlanetFlight(planet: planet, visit: visit, folk: folk, still: still),
                painted,
              ]);
      },
    );
  }

  MovieChoice choice(String id) => MovieChoice(
        id,
        news.story.end(id).label,
        CustomPaint(size: Size.infinite, painter: NewsStayPainter(NewsStay(story: news.week.story, end: id, word: news.word))),
        () {
          final now = vote(id);
          return [
            frame(news.bye(now, id), stays: now.stays, under: family.length < 2 ? null : NewsTally(news: news, week: now, family: family)),
          ];
        },
      );

  return MovieShow(
    frames: [
      for (final p in news.pages)
        frame(p, word: p.shot == PlanetShot.head && news.word.isNotEmpty && news.word.length <= 8 ? news.word : null, ask: p.shot == PlanetShot.vote),
    ],
    two: (choice('a'), choice('b')),
    bye: 'Good night, ${news.staff.first.who.name}!',
  );
}

/// The camera over the real planet: out from one village and down to what is
/// new in the next.
class PlanetFlight extends StatefulWidget {
  const PlanetFlight({super.key, required this.planet, required this.visit, required this.folk, this.still = false, this.onThere});

  final PlanetData planet;
  final ({int slot, String word, List<int> cells}) visit;
  final Map<int, List<TownFolk>> folk;
  final bool still;

  /// The camera has come down.
  final VoidCallback? onThere;

  @override
  State<PlanetFlight> createState() => _PlanetFlightState();
}

class _PlanetFlightState extends State<PlanetFlight> {
  final _globe = GlobalKey<GlobeViewState>();
  int _flight = 0;

  int get _cell => widget.visit.cells[widget.visit.cells.length ~/ 2];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fly(first: true));
  }

  @override
  void didUpdateWidget(PlanetFlight old) {
    super.didUpdateWidget(old);
    // (Not the whole visit: its list of cells is a new one at every build.)
    final was = old.visit, now = widget.visit;
    if (was.slot != now.slot || was.word != now.word || !listEquals(was.cells, now.cells)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fly());
    }
  }

  Future<void> _fly({bool first = false}) async {
    final mine = ++_flight, visit = widget.visit, cell = _cell;
    if (!mounted) return;
    if (!first) await _globe.currentState?.diveTo(visit.slot, cell: cell, zoom: 2.2, milliseconds: 1000);
    if (!mounted || mine != _flight) return;
    await _globe.currentState?.diveTo(visit.slot, cell: cell, zoom: kHouseZoom, milliseconds: 1700);
    if (mounted && mine == _flight) widget.onThere?.call();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.planet;
    return IgnorePointer(
      child: ColoredBox(
        color: kGlobeSky,
        child: GlobeView(
          key: _globe,
          villages: p.villages,
          takenSlots: p.takenSlots,
          focusSlot: widget.visit.slot,
          isHushed: p.isHushed,
          reduceMotion: widget.still,
          alwaysPan: true,
          closeUp: true,
          initialCell: _cell % (kPlanetBoard * kPlanetBoard),
          initialZoom: 1.3,
          showZoomButtons: false,
          showTags: true,
          folk: widget.folk,
        ),
      ),
    );
  }
}

/// Who voted for what, by their faces.
class NewsTally extends StatelessWidget {
  const NewsTally({super.key, required this.news, required this.week, required this.family});

  final PlanetNews news;
  final NewsWeek week;
  final List<Player> family;

  @override
  Widget build(BuildContext context) {
    Widget row(String id) {
      final label = news.story.end(id).label;
      final who = [for (final p in family) if (week.votes[p.id] == id) p];
      return Semantics(
        label: '$label: ${who.isEmpty ? 'nobody yet' : who.map((p) => p.name).join(', ')}',
        excludeSemantics: true,
        child: Row(children: [
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.button.copyWith(color: WColors.ink))),
          const SizedBox(width: 8),
          for (final p in who.take(5)) Padding(padding: const EdgeInsets.only(left: 3), child: PlayerAvatar(player: p, size: 34)),
          if (who.isEmpty) SizedBox(height: 34, child: Center(child: Text('0', style: WText.button.copyWith(color: WColors.muted)))),
        ]),
      );
    }

    return Container(
      key: const ValueKey('news-tally'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: WColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [row('a'), const SizedBox(height: 4), row('b')]),
    );
  }
}
