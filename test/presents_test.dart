import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/present_widgets.dart';
import 'package:namer_app/villagers/presents.dart';

void main() {
  final now = DateTime.utc(2026, 12, 21, 10);

  group('presents', () {
    test('a helped villager promises one present, ready a little later', () {
      final d = const PresentsData().promise('v0', 'HUT', now);
      expect(d.waiting, hasLength(1));
      final p = d.waiting.single;
      expect(p.from, 'v0');
      expect(p.word, 'HUT');
      expect(d.readyBy(now), isEmpty);
      expect(d.readyBy(now.add(kPresentDelay)), [p]);
      expect(d.nextReadyAfter(now), now.add(kPresentDelay));
    });

    test('one present at a time from each villager', () {
      final d = const PresentsData().promise('v0', 'HUT', now).promise('v0', 'MILL', now);
      expect(d.waiting, hasLength(1));
      expect(d.promise('v1', 'MILL', now).waiting, hasLength(2));
    });

    test('opening takes it away and keeps a keepsake by its building', () {
      var d = const PresentsData();
      // Promise until a keepsake turns up (the pick is fixed by id and giver).
      Present? keep;
      for (var i = 0; i < 40 && keep == null; i++) {
        d = d.promise('v$i', 'HUT', now);
        keep = d.waiting.where((p) => p.kind == PresentKind.keepsake).firstOrNull;
      }
      expect(keep, isNotNull);
      final r = d.open(keep!.id);
      expect(r.present!.id, keep.id);
      expect(r.data.waiting.any((p) => p.id == keep!.id), isFalse);
      expect(r.data.kept.single.what, keep.keepsake);
      expect(r.data.kept.single.word, 'HUT');
      expect(r.data.opened, 1);
      expect(r.data.open(keep.id).present, isNull);
    });

    test('no more keepsakes than fit by a building', () {
      var d = const PresentsData();
      for (var i = 0; i < 200; i++) {
        d = d.promise('v$i', 'HUT', now);
        final p = d.waiting.last;
        d = d.open(p.id).data;
      }
      expect(d.kept.where((k) => k.word == 'HUT').length, kKeepsakesPerBuilding);
    });

    test('every kind turns up, and the same present is picked every time', () {
      final kinds = <PresentKind>{};
      for (var i = 1; i < 300; i++) {
        final p = pickPresent(i, 'v$i', 'HUT', now, keepsakeRoom: true);
        kinds.add(p.kind);
        final again = pickPresent(i, 'v$i', 'HUT', now, keepsakeRoom: true);
        expect(again.toJson(), p.toJson());
        switch (p.kind) {
          case PresentKind.letter:
            expect(p.letter, matches(RegExp(r'^[A-Z]$')));
          case PresentKind.coins || PresentKind.xp:
            expect(p.amount, greaterThan(0));
          case PresentKind.keepsake:
            expect(p.keepsake, isNotNull);
        }
      }
      expect(kinds, PresentKind.values.toSet());
      for (var i = 1; i < 100; i++) {
        expect(pickPresent(i, 'v$i', 'HUT', now, keepsakeRoom: false).kind, isNot(PresentKind.keepsake));
      }
    });

    test('saved and read back; unknown kinds are skipped', () {
      var d = const PresentsData();
      for (var i = 0; i < 6; i++) {
        d = d.promise('v$i', 'HUT', now);
      }
      d = d.open(d.waiting.first.id).data;
      final back = PresentsData.fromJson(jsonDecode(jsonEncode(d.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), d.toJson());
      final odd = d.toJson()
        ..['waiting'] = [
          ...(d.toJson()['waiting'] as List),
          {'id': 99, 'from': 'v9', 'word': 'HUT', 'readyAt': 0, 'kind': 'rainbow'}
        ];
      expect(PresentsData.fromJson(odd).waiting.length, d.waiting.length);
    });

    test('a present by a building that is gone moves to one that stands', () {
      final d = const PresentsData().promise('v0', 'MILL', now);
      final t = d.standingOnly({'HUT'});
      expect(t.waiting.single.word, 'HUT');
      expect(identical(t.standingOnly({'HUT'}), t), isTrue);
    });
  });

  testWidgets('a present pops open and shows what was inside', (tester) async {
    final p = pickPresent(3, 'v3', 'HUT', now, keepsakeRoom: false);
    var popped = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(height: 170, child: PresentPop(item: const Text('inside'), onPop: () => popped++)),
      ),
    ));
    expect(find.text('inside'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('inside'), findsOneWidget);
    expect(popped, 1);
    final words = presentWords(p, 'Pip', first: true);
    expect(words.message, contains('Villagers you help leave presents'));
  });

  testWidgets('with Reduce motion the present is open at once', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SizedBox(height: 170, child: PresentPop(item: Text('inside'), reduceMotion: true))),
    ));
    expect(find.text('inside'), findsOneWidget);
  });
}
