import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/villagers/villager_look.dart';

void main() {
  testWidgets('villager sheet', (tester) async {
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      home: RepaintBoundary(
        key: key,
        child: Container(
          color: const Color(0xFFCFE8B0),
          padding: const EdgeInsets.all(12),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (var i = 0; i < 20; i++) VillagerFace(id: 'v$i', name: 'N', size: 110, happy: i % 7 == 0, wave: i == 3 ? .5 : 0),
          ]),
        ),
      ),
    ));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      Directory('build/shots').createSync(recursive: true);
      File('build/shots/villagers.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
