// Shared by the Tug of Words screen tests (spec-25).

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/definition_service.dart';
import 'package:namer_app/fair/tug_of_words.dart';
import 'package:namer_app/settings/word_level.dart';

/// A small dictionary, so tests know what every hand can do.
final tugRules = TugRules(
  TugWords(['AT', 'CAT', 'OX', 'SUN', 'TRAIN', 'PLANET', 'GARDEN', 'RAT', 'TAN', 'ART', 'AN', 'IN', 'IT', 'ANT']),
  everyday: const {'CAT', 'SUN', 'TRAIN'},
  meanings: const {'cat': 'A furry pet that purrs.', 'train': 'It runs on rails.', 'at': 'In a place.'},
);

final tugMeanings = DefinitionService(
  localMeanings: () async => const {'cat': 'A furry pet that purrs.', 'train': 'It runs on rails.'},
);

TugGame tugGame(
  String id, {
  required List<(String id, String name, WordLevel level)> seats,
  List<String> a = const ['T', 'R', 'A', 'I', 'N', 'E', 'S'],
  List<String> b = const ['C', 'A', 'T', 'O', 'X', 'S', 'U'],
  int marker = 0,
  int turn = 0,
  List<TugMove> moves = const [],
}) =>
    TugGame(
      id: id,
      seats: [
        for (var i = 0; i < seats.length; i++)
          TugSeat(id: seats[i].$1, name: seats[i].$2, colorIndex: i, level: seats[i].$3),
      ],
      hands: [a, b],
      marker: marker,
      turn: turn,
      moves: moves,
    );

/// A Random that always says the same, so Mr. W's choice is known.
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

/// The tiles of [word] in your hand, tapped in order.
Future<void> tapWord(WidgetTester tester, List<String> hand, String word) async {
  final used = <int>{};
  for (final letter in word.split('')) {
    var i = 0;
    while (used.contains(i) || hand[i] != letter) {
      i++;
    }
    used.add(i);
    await tester.tap(find.byKey(ValueKey('tug-hand-$i')));
    await tester.pump();
  }
}

/// Nothing on the match screen needs scrolling.
void fitsOneScreen(WidgetTester tester, String why) {
  expect(tester.takeException(), isNull, reason: why);
  final scroll = tester.state<ScrollableState>(
      find.descendant(of: find.byKey(const ValueKey('tug-scroll')), matching: find.byType(Scrollable)).first);
  expect(scroll.position.maxScrollExtent, 0, reason: why);
}
