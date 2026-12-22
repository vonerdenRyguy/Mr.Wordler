import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/screens/climb_spots.dart';
import 'package:namer_app/screens/climb_view.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The Climb: the mountain at the top of the Family tab (2026-12-21).

ClimbPerson _p(String uid, Band? band, {bool me = false, bool played = false}) =>
    ClimbPerson(uid: uid, name: uid.toUpperCase(), color: WColors.sky, band: band, me: me, played: played);

void main() {
  test('every layer has spots, bottom to top', () {
    for (final key in ['shore', 'meadow', 'woods', 'river', 'hills', 'mtn', 'cloud', 'peak', 'sea', 'lantern']) {
      expect(kClimbSpots[key], isNotEmpty, reason: key);
    }
    // each layer's middle spot stands higher on the picture than the one below
    double mid(String k) => kClimbSpots[k]![(kClimbSpots[k]!.length - 1) ~/ 2].dy;
    final keys = ['shore', 'meadow', 'woods', 'river', 'hills', 'mtn', 'cloud', 'peak'];
    for (var i = 1; i < keys.length; i++) {
      expect(mid(keys[i]), lessThan(mid(keys[i - 1])), reason: keys[i]);
    }
  });

  test('nothing known yet, or the Deep, stands on the shore', () {
    expect(climbStep(null), 0);
    expect(climbStep(Band.deep), 0);
    expect(climbStep(Band.meadow), 1);
    expect(climbStep(Band.northPeak), kClimbLayers.length - 1);
  });

  test('alone on a layer: the middle; nobody shares a spot', () {
    final one = climbPlaces([_p('a', Band.meadow)]);
    expect(one['a'], kClimbSpots['meadow']![3]);
    final eight = climbPlaces([for (var i = 0; i < 8; i++) _p('p$i', Band.meadow)]);
    expect(eight.values.toSet(), hasLength(8));
  });

  test('neighbouring layers spread sideways, so name tags miss heads', () {
    final places = climbPlaces([_p('a', Band.meadow), _p('b', Band.whisperWoods), _p('c', Band.meadow)]);
    expect((places['a']!.dx - places['b']!.dx).abs(), greaterThan(.1));
    expect((places['c']!.dx - places['b']!.dx).abs(), greaterThan(.1));
    expect((places['a']!.dx - places['c']!.dx).abs(), greaterThan(.1));
  });

  test('news: only someone who climbed since last time', () {
    final people = [_p('a', Band.ribbonRiver), _p('b', Band.meadow), _p('c', Band.ruinHills)];
    final news = climbNews({'a': 1, 'b': 1}, people);
    expect(news, hasLength(1));
    expect(news.single.uid, 'a');
    expect(news.single.from, 1);
    expect(news.single.to, 3);
  });

  test('the sky follows the time of day', () {
    expect(climbSkyAt(DateTime(2026, 1, 1, 6)), ClimbSky.morning);
    expect(climbSkyAt(DateTime(2026, 1, 1, 12)), ClimbSky.day);
    expect(climbSkyAt(DateTime(2026, 1, 1, 18)), ClimbSky.evening);
    expect(climbSkyAt(DateTime(2026, 1, 1, 23)), ClimbSky.night);
    expect(climbSkyAt(DateTime(2026, 1, 1, 2)), ClimbSky.night);
  });

  Future<void> pump(WidgetTester tester, Widget hero) async {
    tester.view.physicalSize = const Size(411 * 3, 891 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SingleChildScrollView(child: hero))));
    await tester.pumpAndSettle();
  }

  testWidgets('pawns: names, You for yourself, a tap opens the person', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    String? opened;
    await pump(
      tester,
      ClimbHero(
        title: 'Our family',
        people: [_p('me', Band.meadow, me: true), _p('leo', Band.whisperWoods, played: true)],
        onPerson: (uid) => opened = uid,
        nextLine: 'next',
        now: DateTime(2026, 12, 21, 12),
      ),
    );
    expect(find.text('You'), findsOneWidget);
    expect(find.text('LEO'), findsOneWidget);
    expect(find.text('1 of 2 played today'), findsOneWidget);
    await tester.tap(find.text('LEO'));
    expect(opened, 'leo');
    expect(tester.takeException(), isNull);
    // the first look is remembered, so next time there is no news
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('climbSeen'), contains('"leo":2'));
  });

  testWidgets('someone climbed since last time: the news shows', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({'climbSeen': '{"me":1,"leo":1}'});
    await pump(
      tester,
      ClimbHero(
        title: 'Our family',
        people: [_p('me', Band.meadow, me: true), _p('leo', Band.ribbonRiver)],
        nextLine: 'next',
        now: DateTime(2026, 12, 21, 12),
      ),
    );
    expect(find.byKey(const ValueKey('climb-news')), findsOneWidget);
    expect(find.text('LEO reached Ribbon River!'), findsOneWidget);
    expect(find.byKey(const ValueKey('climb-next')), findsNothing);
  });

  testWidgets('a tap on a layer names it and its words', (tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await pump(
      tester,
      ClimbHero(
        title: 'Our family',
        people: [_p('me', Band.meadow, me: true)],
        layerLine: (band) => '${band.name} words',
        now: DateTime(2026, 12, 21, 12),
      ),
    );
    final hero = tester.getRect(find.byType(ClimbHero));
    final img = hero.width / kClimbAspect;
    final shore = kClimbSpots['shore']![0];
    await tester.tapAt(Offset(hero.left + shore.dx * hero.width, hero.top + 74 + shore.dy * img - 4));
    await tester.pump();
    expect(find.byKey(const ValueKey('climb-layer')), findsOneWidget);
    expect(find.text('Sunny Shore'), findsOneWidget);
  });
}
