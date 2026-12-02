// spec-27: the ponds file made by tool/dictionary/make_ponds.py.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';

void main() {
  final json = jsonDecode(File('assets/words/duck_ponds.json').readAsStringSync()) as List;
  final words = parseWordList(File('assets/words/words.txt').readAsStringSync());

  bool spells(String w, String letters) {
    final left = letters.split('');
    for (final c in w.split('')) {
      if (!left.remove(c)) return false;
    }
    return true;
  }

  test('400 ponds of 8 letters, no J Q X Z, 2-4 vowels, all different', () {
    expect(json.length, 400);
    final seen = <String>{};
    for (final p in json) {
      final letters = p['letters'] as String;
      expect(letters.length, 8);
      expect(letters, matches(RegExp(r'^[A-Y]+$')));
      expect(letters.contains(RegExp('[JQXZ]')), isFalse);
      final vowels = letters.split('').where('AEIOU'.contains).length;
      expect(vowels, inInclusiveRange(2, 4), reason: letters);
      expect(seen.add((letters.split('')..sort()).join()), isTrue);
    }
  });

  test('every pond has 15+ everyday words, 8+ of 3-4 letters, one of 7-8', () {
    for (final p in json) {
      final letters = p['letters'] as String;
      final every = (p['everyday'] as List).cast<String>();
      expect(every.length, greaterThanOrEqualTo(15), reason: letters);
      expect(every.where((w) => w.length <= 4).length, greaterThanOrEqualTo(8), reason: letters);
      expect(every.any((w) => w.length >= 7), isTrue, reason: letters);
    }
  });

  test('every everyday word is real, 3-8 letters, spellable, listed once', () {
    for (final p in json) {
      final letters = p['letters'] as String;
      final every = (p['everyday'] as List).cast<String>();
      expect(every.toSet().length, every.length, reason: letters);
      for (final w in every) {
        expect(w, w.toUpperCase());
        expect(w.length, inInclusiveRange(3, 8));
        expect(words.contains(w.toLowerCase()), isTrue, reason: w);
        expect(spells(w, letters), isTrue, reason: '$w from $letters');
      }
    }
  });
}
