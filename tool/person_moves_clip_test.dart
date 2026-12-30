import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/people/person_look.dart';
import 'package:namer_app/people/person_moves.dart';
import 'package:namer_app/people/person_view.dart';

// Every move, frame by frame, to build/shots/clip/*.png (15 a second):
//   flutter test tool/person_moves_clip_test.dart

void main() => testWidgets('clip', (tester) async {
      await tester.runAsync(() async {
        const look = PersonLook(hair: 'short', hairColor: 2, skin: 1, clothes: 'hoodie', clothesColor: 5);
        PeopleArt.enabled = true;
        await PeopleArt.instance.load({look});
        final cell = PersonFigure.sizeFor(220);
        for (var f = 0; f < 66; f++) {
          final rec = ui.PictureRecorder(), canvas = Canvas(rec);
          final size = Size(cell.width * 3, cell.height * 3);
          canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFBFE3F0));
          for (final (i, m) in PersonMove.values.indexed) {
            paintPosed(canvas, look, poseOf(m, (f / 15) % m.seconds), Offset(i % 3 * cell.width, i ~/ 3 * cell.height), cell);
          }
          final image = await rec.endRecording().toImage(size.width.round(), size.height.round());
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/shots/clip/${'$f'.padLeft(3, '0')}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(data!.buffer.asUint8List());
          image.dispose();
        }
      });
    });
