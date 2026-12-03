// spec-29: the Big Balloon word file made by tool/dictionary/make_balloon_words.py.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';

void main() {
  final json = jsonDecode(File('assets/words/balloon_words.json').readAsStringSync()) as Map<String, dynamic>;
  final all = parseWordList(File('assets/words/words.txt').readAsStringSync());
  final meanings = jsonDecode(File('assets/words/meanings.json').readAsStringSync()) as Map<String, dynamic>;

  test('every length 3 to 8 is there, upper case, in the word list, with a meaning', () {
    expect(json.keys.toSet(), {'3', '4', '5', '6', '7', '8'});
    for (final e in json.entries) {
      final n = int.parse(e.key);
      final words = (e.value as List).cast<String>();
      expect(words.length, greaterThan(300), reason: '$n letters');
      expect(words.toSet().length, words.length, reason: 'no repeats');
      for (final w in words) {
        expect(w.length, n);
        expect(w, matches(RegExp(r'^[A-Z]+$')));
        expect(all.contains(w.toLowerCase()) || all.contains(w), isTrue, reason: '$w is not in words.txt');
        expect(meanings.containsKey(w.toLowerCase()), isTrue, reason: '$w has no meaning');
      }
    }
  });

  test('no start letter is left without words, so every deal can be fair', () {
    final words = [for (final v in json.values) ...(v as List).cast<String>()];
    for (var c = 65; c <= 90; c++) {
      final letter = String.fromCharCode(c);
      expect(words.where((w) => w.startsWith(letter)).length, greaterThanOrEqualTo(letter == 'X' ? 2 : 20), reason: letter);
    }
  });

  test('the drop list is honoured: no name or odd word is offered', () {
    final dropped = <String>{};
    for (final line in File('tool/dictionary/skelter_drop.txt').readAsLinesSync()) {
      dropped.addAll(line.split('#').first.trim().toUpperCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty));
    }
    final words = {for (final v in json.values) ...(v as List).cast<String>()};
    expect(words.intersection(dropped), isEmpty);
  });
}
