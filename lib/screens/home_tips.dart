import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../daily/daily_seed.dart';

// Mr. W's tips on Home (spec-11): at most one short tip on a page, and
// only when it would help. The Family page has none (spec-24): its own lines
// already say what to do.

/// The three Home pages, left to right.
enum HomePage { me, play, family }

class HomeTip {
  const HomeTip(this.id, this.text);

  /// Stable for the day, so the X can hide it.
  final String id;
  final String text;
}

/// What the tips look at.
class TipFacts {
  const TipFacts({
    required this.playedToday,
    required this.buildings,
    required this.waitingFromFamily,
    required this.wordOfDayClaimed,
  });

  final bool playedToday;

  /// Buildings in your village; null while it loads.
  final int? buildings;

  /// Gifts, cheers and requests from the online family.
  final int waitingFromFamily;
  final bool wordOfDayClaimed;
}

/// The tip for [page], or null when there's nothing worth saying.
HomeTip? homeTipFor(HomePage page, TipFacts f) {
  switch (page) {
    case HomePage.play:
      if (f.waitingFromFamily > 0) {
        return const HomeTip('family-waiting', 'Your family sent you something. Swipe to see it \u{1F449}');
      }
      if (f.buildings == 0) {
        return const HomeTip('first-building', 'Visit your village and spell HUT or BOAT on the Sunny Shore to raise your first building.');
      }
      return null;
    case HomePage.family:
      return null;
    case HomePage.me:
      // The Daily's own card asks first.
      if (!f.playedToday) return null;
      if (!f.wordOfDayClaimed) return const HomeTip('word-of-day', "Spell the word of the day in your village for +10 coins.");
      return null;
  }
}

/// Tips hidden with the X today. Per phone; forgotten tomorrow.
class HiddenTipsController extends StateNotifier<Set<String>> {
  HiddenTipsController({DateTime Function()? now})
      : _now = now ?? DateTime.now,
        super(const {}) {
    _load();
  }

  static const prefsKey = 'hiddenTips';
  final DateTime Function() _now;

  String get _today => dailyDateKey(_now());

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(prefsKey);
    if (raw == null || !mounted) return;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['day'] == _today) {
        state = {...state, for (final id in (json['ids'] as List? ?? const [])) id as String};
      }
    } catch (_) {
      // A bad value just means nothing is hidden.
    }
  }

  Future<void> hide(String id) async {
    state = {...state, id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, jsonEncode({'day': _today, 'ids': state.toList()}));
  }

  /// Settings > Show tips again: nothing hidden any more.
  Future<void> showAll() async {
    state = const {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(prefsKey);
  }
}

final hiddenTipsProvider = StateNotifierProvider<HiddenTipsController, Set<String>>((ref) => HiddenTipsController());
