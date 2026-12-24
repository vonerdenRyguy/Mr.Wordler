import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// spec-23: the game's list of real words (about 57 thousand everyday words,
// made by tool/dictionary/make_words.py), one lowercase word per line.
const kWordListAsset = 'assets/words/words.txt';

Future<Set<String>>? _words;

/// The whole list, loaded once (off the main thread) and shared.
Future<Set<String>> loadWordList() => _words ??= () async {
      final text = await rootBundle.loadString(kWordListAsset);
      return compute(parseWordList, text);
    }();

Set<String> parseWordList(String text) => {
      for (final line in const LineSplitter().convert(text))
        if (line.trim().isNotEmpty) line.trim().toLowerCase(),
    };

/// Whether [word] (any case) is a real word in the game.
Future<bool> isWord(String word) async => (await loadWordList()).contains(word.toLowerCase());

/// Real words the game never offers a player (hints, Mr. W's words), uppercase;
/// spelling them yourself still counts. From tool/dictionary/sources.
Future<Set<String>> loadNotForKids() => _notForKids ??= () async {
      final text = await rootBundle.loadString('assets/words/not_for_kids.txt');
      return {for (final w in parseWordList(text)) w.toUpperCase()};
    }();

Future<Set<String>>? _notForKids;
