// A villager's new look: trying on is free, keeping it costs coins once, and
// it is saved, shared and handed on to nobody.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/online/land_sync.dart';
import 'package:namer_app/portfolio/portfolio_controller.dart';
import 'package:namer_app/screens/villager_maker.dart';
import 'package:namer_app/screens/villagers_screens.dart';
import 'package:namer_app/ui/tokens.dart';
import 'package:namer_app/villagers/village_book.dart';
import 'package:namer_app/villagers/villager_look.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Host implements VillagerHost {
  String? wearing;
  @override
  void dressVillager(String id, String look) => wearing = '$id $look';
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  tearDown(() => setVillagerLooks(const {}));

  test('a given look is kept, saved and shared', () {
    final look = VillagerLook.of('v1').copyWith(hair: VillagerHair.bun, outfit: const Color(0xFF123456));
    expect(VillagerLook.parse(look.key)!.key, look.key);
    expect(VillagerLook.parse('nonsense'), isNull);
    var book = const VillagerBook([Villager(id: 'v1', name: 'Pip', cell: 5, girl: false), Villager(id: 'v2', name: 'Bo', cell: 9, girl: true)]);
    book = book.dress('v1', look.key);
    book = VillagerBook.fromJson(jsonDecode(jsonEncode(book.toJson())) as List);
    expect(book.looks, {'v1': look.key});
    setVillagerLooks(book.looks);
    expect(VillagerLook.of('v1').key, look.key);
    expect(VillagerLook.of('v2').key, VillagerLook.born('v2').key);
    // The same id in a neighbour's village is somebody else.
    expect(VillagerLook.of('v1', harbor: 3).key, isNot(look.key));
    // A child takes after how their parents came, whatever they wear now.
    expect(VillagerLook.of('k0-v1-v2').key, VillagerLook.born('k0-v1-v2').key);

    final land = FamilyLand(
        uid: 'a', slot: 3, villagers: const [(id: 'v1', name: 'Pip'), (id: 'v2', name: 'Bo')], looks: book.looks);
    final back = FamilyLand.fromData('a', land.toData());
    expect(back!.looks, book.looks);
    expect(back.sameLand(land), isTrue);
  });

  for (final coins in const [40, 4]) {
    testWidgets('trying on is free, keeping it is paid for once ($coins coins)', (tester) async {
      SharedPreferences.setMockInitialValues({});
      for (final (family, file) in const [('Lilita One', 'LilitaOne-Regular'), ('Atkinson Hyperlegible', 'AtkinsonHyperlegible-Regular')]) {
        final f = File('assets/fonts/$file.ttf');
        if (f.existsSync()) {
          await tester.runAsync(() => ui.loadFontFromList(f.readAsBytesSync(), fontFamily: family));
        }
      }
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final host = _Host(), container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(portfolioProvider.notifier).addCurrency(coins);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: const ValueKey('all'),
          child: MaterialApp(
            theme: buildWordlerTheme(),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => VillagerMaker(
                        host: host, villager: const Villager(id: 'v1', name: 'Pip', cell: 5)))),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
      expect(find.text('Pick something new'), findsOneWidget);
      final to = VillagerLook.of('v1').hair == VillagerHair.bun ? VillagerHair.cap : VillagerHair.bun;
      await tester.tap(find.byKey(ValueKey('villager-hair-${to.name}')));
      await tester.pumpAndSettle();
      expect(container.read(portfolioProvider).currency, coins);
      if (Platform.environment['SHOTS'] == '1') {
        final box = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('all')));
        await tester.runAsync(() async {
          final image = await box.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/maker-$coins.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        });
      }
      if (coins >= kNewLookCoins) {
        await tester.tap(find.text('Keep it for $kNewLookCoins coins'));
        await tester.pumpAndSettle();
        expect(container.read(portfolioProvider).currency, coins - kNewLookCoins);
        expect(host.wearing, startsWith('v1 ${to.name}-'));
        expect(find.byType(VillagerMaker), findsNothing);
      } else {
        expect(find.text('${kNewLookCoins - coins} more coins needed'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('villager-look-keep')));
        await tester.pumpAndSettle();
        expect(container.read(portfolioProvider).currency, coins);
        expect(host.wearing, isNull);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
