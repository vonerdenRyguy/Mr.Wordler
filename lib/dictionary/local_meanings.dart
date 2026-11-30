import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../daily/daily_easy_words.dart';

/// spec-23: the meanings shipped inside the app, so tapping a word shows a
/// plain meaning even offline. Hand-written ones (word of the day, Word
/// Bridge, the Sprout Daily words) win over the written-for-the-game list in
/// `assets/words/meanings.json` (made by `tool/dictionary/make_meanings.py`).
const kMeaningsAsset = 'assets/words/meanings.json';
const kHandMeaningAssets = [
  'assets/words/word_of_the_day.json',
  'assets/words/bridge_words.json',
];

Future<Map<String, String>>? _meanings;

/// Every shipped meaning, keyed by lowercase word. Loaded once.
Future<Map<String, String>> loadLocalMeanings() => _meanings ??= () async {
      final out = <String, String>{};
      try {
        out.addAll(await compute(parseMeaningsJson, await rootBundle.loadString(kMeaningsAsset)));
      } catch (_) {
        // No list yet (or a broken one): the hand-written ones still work.
      }
      for (final asset in kHandMeaningAssets) {
        try {
          out.addAll(parseHandMeanings(await rootBundle.loadString(asset)));
        } catch (_) {}
      }
      for (final list in kEasyWords.values) {
        for (final e in list) {
          out[e.word.toLowerCase()] = e.meaning;
        }
      }
      return out;
    }();

/// `{"cat": "A small furry pet."}` -> lowercase keys.
Map<String, String> parseMeaningsJson(String text) {
  final decoded = jsonDecode(text);
  if (decoded is! Map) return {};
  return {
    for (final e in decoded.entries)
      if (e.value is String && (e.value as String).isNotEmpty)
        e.key.toString().toLowerCase(): e.value as String,
  };
}

/// `[{"word": "CAT", "meaning": "..."}]` -> lowercase keys.
Map<String, String> parseHandMeanings(String text) {
  final decoded = jsonDecode(text);
  if (decoded is! List) return {};
  return {
    for (final e in decoded)
      if (e is Map && e['word'] is String && e['meaning'] is String)
        (e['word'] as String).toLowerCase(): e['meaning'] as String,
  };
}
