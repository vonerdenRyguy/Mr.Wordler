// spec-28: the Helter Skelter word file made by tool/dictionary/make_skelter_words.py.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';

void main() {
  final json = jsonDecode(File('assets/words/skelter_words.json').readAsStringSync()) as Map<String, dynamic>;
  final all = parseWordList(File('assets/words/words.txt').readAsStringSync());
  final meanings = jsonDecode(File('assets/words/meanings.json').readAsStringSync()) as Map<String, dynamic>;

  Map<String, int> distances(String from, Set<String> graph) {
    final d = {from: 0};
    final queue = [from];
    for (var i = 0; i < queue.length; i++) {
      final w = queue[i];
      for (var k = 0; k < w.length; k++) {
        for (var c = 65; c <= 90; c++) {
          final v = w.substring(0, k) + String.fromCharCode(c) + w.substring(k + 1);
          if (v != w && graph.contains(v) && !d.containsKey(v)) {
            d[v] = d[w]! + 1;
            queue.add(v);
          }
        }
      }
    }
    return d;
  }

  for (final n in [3, 4]) {
    final entry = json['$n'] as Map<String, dynamic>;
    final everyday = (entry['everyday'] as List).cast<String>().toSet();
    final ends = (entry['ends'] as List).cast<String>();

    test('$n letters: real words with meanings, ends are everyday, nothing dropped', () {
      expect(everyday.length, greaterThan(n == 3 ? 300 : 1000));
      expect(ends.length, greaterThan(n == 3 ? 200 : 600));
      for (final w in everyday) {
        expect(w.length, n);
        expect(w, matches(RegExp(r'^[A-Z]+$')));
        expect(all.contains(w.toLowerCase()), isTrue, reason: w);
        expect(meanings.containsKey(w.toLowerCase()), isTrue, reason: w);
      }
      for (final w in ends) {
        expect(everyday.contains(w), isTrue, reason: w);
      }
      final dropped = File('tool/dictionary/skelter_drop.txt')
          .readAsLinesSync()
          .map((l) => l.split('#').first.trim())
          .expand((l) => l.split(RegExp(r'\s+')))
          .where((w) => w.isNotEmpty)
          .map((w) => w.toUpperCase())
          .toSet();
      expect(dropped.intersection(everyday), isEmpty);
    });

    test('$n letters: plenty of pairs with every letter different at the par sizes', () {
      final pars = n == 3 ? [3] : [4, 5];
      final graph = {for (final w in all) if (w.length == n) w.toUpperCase()};
      final counts = {for (final p in pars) p: 0};
      for (final a in ends.take(60)) {
        final d = distances(a, everyday);
        for (final b in ends) {
          final dist = d[b];
          if (dist == null || !pars.contains(dist)) continue;
          if (List.generate(n, (i) => a[i] != b[i]).every((x) => x)) counts[dist] = counts[dist]! + 1;
        }
      }
      for (final p in pars) {
        expect(counts[p]!, greaterThan(100), reason: 'par $p');
      }
      expect(graph.length, greaterThan(everyday.length));
    });
  }
}
