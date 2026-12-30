import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_moves.dart';
import 'package:namer_app/people/person_view.dart';

import '../test/widget_test.dart' show loadAppFonts;

// The characters' moves as rows of small pictures, to build/shots/moves*.png:
//   flutter test tool/person_moves_shots_test.dart

const _tall = 150.0;

Future<void> _sheet(WidgetTester tester, String name, List<(PersonLook, List<PersonPose>)> rows) async {
  await tester.runAsync(() async {
    PeopleArt.enabled = true;
    await PeopleArt.instance.load({for (final (look, _) in rows) look});
    final cell = PersonFigure.sizeFor(_tall), n = rows.first.$2.length;
    final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
    final size = Size(cell.width * n, cell.height * rows.length);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFE3F0));
    for (final (y, (look, poses)) in rows.indexed) {
      for (final (x, pose) in poses.indexed) {
        paintPosed(canvas, look, pose, Offset(x * cell.width, y * cell.height), cell, letter: 'R');
      }
    }
    final image = await recorder.endRecording().toImage(size.width.round(), size.height.round());
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/shots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(loadAppFonts);

  const boy = PersonLook(hair: 'short', hairColor: 2, skin: 1, clothes: 'hoodie', clothesColor: 5);
  final girl = PersonLook.parse('3,long,1,smile,none,dress,7,none,0,none')!;

  testWidgets('moves', (tester) async {
    for (final (name, look) in [('moves-boy', boy), ('moves-girl', girl)]) {
      await _sheet(tester, name, [
        for (final m in PersonMove.values)
          (look, [for (final s in [.06, .14, .24, .5, .7, .9, 1.2, 1.5]) poseOf(m, s), poseOf(m, m.seconds - .2)]),
      ]);
    }
  });

  testWidgets('every outfit', (tester) async {
    final all = {...kClothes, ...kShopClothes}.keys.toList();
    for (var i = 0; i < all.length; i += 9) {
      await _sheet(tester, 'moves-clothes-${i ~/ 9}', [
        for (final c in all.skip(i).take(9))
          (
            PersonLook(hair: 'curly', skin: 2, clothes: c, clothesColor: 0),
            [
              PersonPose.still,
              for (final m in PersonMove.values) poseOf(m, 1.05),
            ]
          ),
      ]);
    }
  });
}
