import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../util/saved_state.dart';
import 'planet_news.dart';

// Planet News (spec-46) for several players on one phone: the story and the
// votes of the week, shared by all of them. (A family online shares them on the
// server: FamilyOnlineController.claimNews.)

class PhoneNewsController extends SavedController<NewsWeek?> {
  PhoneNewsController() : super(null, saveKey: prefsKey);

  static const prefsKey = 'planetNewsData';

  @override
  NewsWeek? fromSaved(Object? json) => switch (json) {
        {'on': final String on} => NewsWeek.fromJson(on, json),
        _ => null,
      };

  @override
  Object toSaved(NewsWeek? state) => state == null ? const <String, dynamic>{} : {'on': state.on, ...state.toJson()};

  /// This week's story: [mine] when no player has picked one yet.
  Future<NewsWeek> claim(NewsWeek mine) async {
    await ready;
    if (state case final now? when now.on == mine.on) return now;
    await change(mine.blank);
    return mine.blank;
  }

  Future<void> vote(NewsWeek week, String player, String end) async {
    final now = await claim(week);
    if (now.sameStory(week) && !now.votes.containsKey(player)) await change(now.voting(player, end));
  }
}

final phoneNewsProvider = StateNotifierProvider<PhoneNewsController, NewsWeek?>((ref) => PhoneNewsController());
