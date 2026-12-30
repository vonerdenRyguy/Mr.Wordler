import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/letterra/planet.dart';
import 'package:namer_app/village/block_homes.dart';
import 'package:namer_app/village/house_plot.dart';

// How often a spot for a house is found in two real villages, and how fast:
//   flutter test tool/house_plot_try_test.dart

void main() => test('spots in real villages', () {
      final words = {for (final l in File('assets/words/words.txt').readAsLinesSync()) l.trim()};
      final real = jsonDecode(File('test/fixtures/pixel_villages_2026_11_28.json').readAsStringSync()) as Map<String, dynamic>;
      for (final who in real.keys) {
        final board = List<String?>.filled(kPlanetBoard * kPlanetBoard, null);
        final cells = [for (final k in (real[who] as Map<String, dynamic>).keys) int.parse(k)];
        for (final i in cells) {
          board[i] = real[who]['$i'] as String;
        }
        for (final kind in HomeKind.values.take(3)) {
          var found = 0, tried = 0, slow = 0;
          final need = <int, int>{};
          for (var n = 0; n < cells.length; n += 3) {
            final watch = Stopwatch()..start();
            final plot = housePlot(board: board, words: words, kind: kind, near: cells[n], open: (_) => true);
            tried++;
            if (watch.elapsedMilliseconds > slow) slow = watch.elapsedMilliseconds;
            if (plot == null) continue;
            found++;
            final left = plot.cells.where((i) => board[i] == null).length;
            need[left] = (need[left] ?? 0) + 1;
          }
          // ignore: avoid_print
          print('$who ${kind.name}: $found of $tried found, new letters $need, slowest $slow ms');
        }
      }
    });
