// XP gains float up from the level chip, and coins open the Shop.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:namer_app/ui/xp_pop.dart';

void main() {
  Widget host(int xp, {bool reduce = false}) => MaterialApp(
        home: Scaffold(
          body: Center(child: XpGainPop(xp: xp, reduceMotion: reduce, child: const SizedBox(width: 100, height: 40))),
        ),
      );

  testWidgets('no bubble on first show, a +N XP bubble when XP goes up, then it fades away', (tester) async {
    await tester.pumpWidget(host(40));
    expect(find.byKey(const ValueKey('xp-pop')), findsNothing);

    await tester.pumpWidget(host(52));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('+12 XP'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2000));
    expect(find.byKey(const ValueKey('xp-pop')), findsNothing);
  });

  testWidgets('gains close together add up in one bubble; a drop shows nothing', (tester) async {
    await tester.pumpWidget(host(10));
    await tester.pumpWidget(host(13));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(host(20));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('+10 XP'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pumpWidget(host(5));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('xp-pop')), findsNothing);
  });

  testWidgets('with Reduce motion the bubble does not rise', (tester) async {
    await tester.pumpWidget(host(0, reduce: true));
    await tester.pumpWidget(host(7, reduce: true));
    await tester.pump(const Duration(milliseconds: 100));
    final early = tester.getTopLeft(find.byKey(const ValueKey('xp-pop'))).dy;
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getTopLeft(find.byKey(const ValueKey('xp-pop'))).dy, early);
    await tester.pump(const Duration(milliseconds: 2000));
  });
}
