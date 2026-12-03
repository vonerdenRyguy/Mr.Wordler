// spec-30 commit 1: Picture Post's pictures and clue list, made by
// tool/fair/pick_pictures.py from tool/fair/post_words.txt.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/dictionary/word_list.dart';

void main() {
  final words = (jsonDecode(File('assets/fair/post_words.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final pictures = (jsonDecode(File('assets/fair/pictures.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final ids = {for (final p in pictures) p['id'] as String};
  final all = parseWordList(File('assets/words/words.txt').readAsStringSync());

  test('about 200 clue words, each upper case, 3-7 letters, real, with a meaning', () {
    expect(words.length, greaterThanOrEqualTo(180));
    expect({for (final w in words) w['word']}.length, words.length, reason: 'no repeats');
    for (final w in words) {
      final word = w['word'] as String;
      expect(word, matches(RegExp(r'^[A-Z]{3,7}$')), reason: word);
      expect(all.contains(word.toLowerCase()), isTrue, reason: '$word is not in words.txt');
      expect((w['meaning'] as String).length, greaterThan(8), reason: '$word has no meaning');
    }
  });

  test('every word has 2-4 good pictures that exist, none repeated', () {
    for (final w in words) {
      final good = (w['good'] as List).cast<String>();
      expect(good.length, inInclusiveRange(2, 4), reason: w['word'] as String);
      expect(good.toSet().length, good.length, reason: '${w['word']} repeats a picture');
      for (final g in good) {
        expect(ids.contains(g), isTrue, reason: '${w['word']}: unknown picture $g');
      }
    }
  });

  test('a word with its own picture is a Sprout word (3-5 letters) and the picture exists and is not also a good one', () {
    var sprout = 0;
    for (final w in words) {
      final own = w['own'] as String?;
      if (own == null) continue;
      sprout++;
      expect((w['word'] as String).length, inInclusiveRange(3, 5), reason: w['word'] as String);
      expect(ids.contains(own), isTrue, reason: '${w['word']}: unknown own picture $own');
      expect((w['good'] as List).contains(own), isFalse, reason: w['word'] as String);
    }
    expect(sprout, greaterThanOrEqualTo(50), reason: 'enough words for a Sprout');
  });

  test('every picture file exists, is a PNG, has a plain name and is used by some word', () {
    final used = <String>{
      for (final w in words) ...(w['good'] as List).cast<String>(),
      for (final w in words)
        if (w['own'] != null) w['own'] as String,
    };
    for (final p in pictures) {
      final id = p['id'] as String;
      final f = File('assets/fair/pictures/$id.png');
      expect(f.existsSync(), isTrue, reason: id);
      expect(f.readAsBytesSync().take(4).toList(), [0x89, 0x50, 0x4E, 0x47], reason: '$id is a PNG');
      expect((p['name'] as String).trim(), isNotEmpty, reason: id);
      expect(used.contains(id), isTrue, reason: '$id is used by no word');
    }
    final files = Directory('assets/fair/pictures').listSync().whereType<File>().where((f) => f.path.endsWith('.png')).length;
    expect(files, pictures.length, reason: 'no stray files');
  });

  test('a picture name never gives away a word it is a clue for (except a Sprout own picture)', () {
    final nameOf = {for (final p in pictures) p['id'] as String: p['name'] as String};
    for (final w in words) {
      final word = (w['word'] as String).toLowerCase();
      for (final g in (w['good'] as List).cast<String>()) {
        expect(nameOf[g]!.toLowerCase().split(' ').contains(word), isFalse, reason: '${w['word']} <- $g');
      }
    }
  });

  test('the Fluent Emoji MIT licence is shipped beside the pictures', () {
    final text = File('assets/fair/pictures/LICENSE.txt').readAsStringSync();
    expect(text, contains('MIT License'));
    expect(text, contains('Microsoft'));
  });

  test('family safe: nothing from the rude-word lists', () {
    final bad = <String>{};
    for (final f in ['tool/dictionary/sources/ldnoobw.txt', 'tool/dictionary/hand_bad_words.txt']) {
      final file = File(f);
      if (file.existsSync()) {
        bad.addAll(file.readAsLinesSync().map((l) => l.split('#').first.trim().toUpperCase()).where((l) => l.isNotEmpty));
      }
    }
    for (final w in words) {
      expect(bad.contains(w['word']), isFalse, reason: w['word'] as String);
    }
  });
}
