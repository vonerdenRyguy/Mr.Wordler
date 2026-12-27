import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/villager_figure.dart';
import 'package:namer_app/villagers/villager_look.dart';

void main() {
  moveInTests();
  test('a villager always looks the same', () {
    expect(VillagerLook.of('v3').key, VillagerLook.of('v3').key);
  });

  test('the twenty villagers are mostly different', () {
    final looks = {for (var i = 0; i < 20; i++) VillagerLook.of('v$i').key};
    expect(looks.length, greaterThanOrEqualTo(18));
  });

  testWidgets('VillagerFace and a walking figure paint without errors', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Row(children: [
        VillagerFace(id: 'v1', name: 'Pip', size: 80),
        VillagerFace(id: 'v2', name: 'Bo', size: 50, happy: true, wave: 0.5),
      ]),
    ));
    expect(tester.takeException(), isNull);
    final rec = PictureRecorder();
    final canvas = Canvas(rec);
    for (final h in VillagerHair.values) {
      paintVillager(canvas, Offset.zero, VillagerLook(hair: h, hairColor: Colors.brown, skin: Colors.orange, outfit: Colors.blue, pants: Colors.grey),
          walk: 0.3, facing: -1, wave: 0.2, best: true, faded: h == VillagerHair.bald);
    }
    rec.endRecording();
  });
}

void moveInTests() {
  testWidgets('the move-in picture plays once and settles', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Center(child: MoveInPicture(id: 'v2', name: 'Bo'))));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.cottage_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
