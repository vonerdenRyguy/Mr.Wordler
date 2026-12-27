import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

// How the game keeps things on the phone. Each part (coins, the Daily, the
// carnival...) is one object, written as text (JSON) under its own key.

/// Reads what is saved under [key], or null when nothing is, or when it can't
/// be read (it is then set aside, see [_setAside]).
Future<T?> readSaved<T>(String key, T Function(Object? json) read) async {
  final prefs = await SharedPreferences.getInstance();
  final text = prefs.getString(key);
  if (text == null) return null;
  try {
    return read(jsonDecode(text));
  } catch (_) {
    await _setAside(prefs, key, text);
    return null;
  }
}

/// Saves [json] under [key].
Future<void> writeSaved(String key, Object json) async {
  await (await SharedPreferences.getInstance()).setString(key, jsonEncode(json));
}

/// Something the game can't read is kept under another key before a fresh one
/// is written over it, so a village or its coins can still be rescued. The
/// first copy stays: it is the one with the real progress in it.
Future<void> _setAside(SharedPreferences prefs, String key, String text) async {
  final aside = '${key}_unreadable';
  if (prefs.getString(aside) == null) await prefs.setString(aside, text);
}

/// A part of the game that remembers itself. It reads its save once, when it is
/// made, and saves with every [change].
///
/// A part that must tell "not read yet" from "empty" starts as null and gives
/// its empty value in [whenNothingSaved].
abstract class SavedController<T> extends StateNotifier<T> {
  SavedController(super.start, {required this.saveKey}) {
    ready = _load();
  }

  final String saveKey;

  /// Completes once the save has been read. Anything changed before then would
  /// be overwritten by it, so wait for this first.
  late final Future<void> ready;

  /// Turns what was saved back into the state.
  T fromSaved(Object? json);

  /// What to save for [state].
  Object toSaved(T state);

  /// The state when there is no save: null leaves the starting one.
  T? get whenNothingSaved => null;

  /// Called once, right after the save has been read.
  void onReady() {}

  Future<void> _load() async {
    final saved = await readSaved(saveKey, fromSaved) ?? whenNothingSaved;
    if (!mounted) return;
    if (saved != null) state = saved;
    onReady();
  }

  /// Changes the state and saves it.
  Future<void> change(T next) {
    state = next;
    return writeSaved(saveKey, toSaved(next));
  }
}
