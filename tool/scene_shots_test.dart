import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/globe_art.dart';
import 'package:namer_app/screens/story_scene.dart';
import 'package:namer_app/villagers/families.dart';
import 'package:namer_app/villagers/village_book.dart';

import '../test/widget_test.dart' show loadAppFonts;

// Every little moving scene of the villagers, at three moments:
// build/shots/scenes-*.png
void main() {
  setUpAll(loadAppFonts);
  testWidgets('scenes', (tester) async {
    await tester.runAsync(() async {
      await GlobeArt.load();
      const size = Size(290, 170), times = [0.4, 1.7, 5.3];
      const a = Villager(id: 'v3', name: 'Zed', cell: 0, hearts: 5), b = Villager(id: 'v6', name: 'Ju', cell: 0, hearts: 4);
      final kid = Villager(id: kidId(0, 'v3', 'v6'), name: 'Pip', cell: 0);
      for (var from = 0; from < StoryPlay.values.length; from += 7) {
        final some = StoryPlay.values.skip(from).take(7).toList();
        final rec = ui.PictureRecorder(), canvas = Canvas(rec)..scale(1.4);
        for (final (row, play) in some.indexed) {
          for (final (col, t) in times.indexed) {
            canvas
              ..save()
              ..translate(col * (size.width + 6), row * (size.height + 6))
              ..clipRect(Offset.zero & size);
            StoryScenePainter(play, AlwaysStoppedAnimation(t / 60), a: a, b: b, kid: kid).paint(canvas, size);
            canvas.restore();
          }
        }
        final image = await rec.endRecording().toImage((3 * 296 * 1.4).round(), (some.length * 176 * 1.4).round());
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/shots/scenes-${from ~/ 7}.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes!.buffer.asUint8List());
      }
    });
  });
}
