// Shared by the Tug of Words tests (spec-25b).

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/settings/word_level.dart';

/// The letters every test match is dealt.
const tugLetters = 'TRAINES';

/// A small dictionary, so tests know what the letters can make.
final tugRules = TugRules(
  TugWords([
    'AT', 'IN', 'IT', 'AN', 'ART', 'RAT', 'TAN', 'ANT', 'SEA', 'TEA', 'EAT', 'RAIN', 'TRAIN', 'STAIN', //
    'TRAINS', 'RETAINS', 'CAT', 'SUN',
  ]),
  everyday: const {'TRAIN', 'RAIN', 'TEA'},
  meanings: const {'train': 'It runs on rails.', 'rain': 'Water falling from clouds.', 'at': 'In a place.'},
);

final tugMeanings = DefinitionService(
  localMeanings: () async => const {'train': 'It runs on rails.', 'rain': 'Water falling from clouds.'},
);

/// A match. [seats] are (id, name, level); [one] and [two] are the words
/// each side played (and finished when [done0] / [done1]).
TugGame tugGame(
  String id, {
  required List<(String id, String name, WordLevel level)> seats,
  String letters = tugLetters,
  List<TugPlay> one = const [],
  List<TugPlay> two = const [],
  bool done0 = false,
  bool done1 = false,
  int first = 0,
}) =>
    TugGame(
      id: id,
      seats: [
        for (var i = 0; i < seats.length; i++)
          TugSeat(id: seats[i].$1, name: seats[i].$2, colorIndex: i, level: seats[i].$3),
      ],
      letters: letters.split(''),
      plays: [one, two],
      finished: [done0, done1],
      first: first,
    );

/// A Random that always says the same.
class FixedRandom implements Random {
  FixedRandom(this.value);
  final int value;
  @override
  int nextInt(int max) => value % max;
  @override
  bool nextBool() => false;
  @override
  double nextDouble() => 0;
}

/// A phone of [size] at the Samsung's text size.
void tugPhone(WidgetTester tester, [Size size = const Size(411, 891), double text = 1.15]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The tiles of [word] among the dealt letters, tapped in order.
Future<void> tapWord(WidgetTester tester, String word, {String letters = tugLetters}) async {
  final used = <int>{};
  for (final letter in word.split('')) {
    var i = 0;
    while (used.contains(i) || letters[i] != letter) {
      i++;
    }
    used.add(i);
    await tester.tap(find.byKey(ValueKey('tug-hand-$i')));
    await tester.pump();
  }
}

/// Spells [word], pulls, and lets a moment pass.
Future<void> pullWord(WidgetTester tester, String word) async {
  await tapWord(tester, word);
  await tester.tap(find.byKey(const ValueKey('tug-pull')));
  await tester.pump(const Duration(milliseconds: 200));
}

/// Nothing on the match screen needs scrolling.
void fitsOneScreen(WidgetTester tester, String why) {
  expect(tester.takeException(), isNull, reason: why);
  final scroll = tester.state<ScrollableState>(
      find.descendant(of: find.byKey(const ValueKey('tug-scroll')), matching: find.byType(Scrollable)).first);
  expect(scroll.position.maxScrollExtent, 0, reason: why);
}
