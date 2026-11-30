import 'package:flutter/material.dart';

import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../sound/sound_service.dart' show Sfx;
import '../ui/reward_moment.dart';

// spec-19: the moments the family planet plays for each person the next time
// they play. The coins are always paid before a moment opens.

/// "Your roads meet!" for [road], as [state]'s player sees it. [onSee] runs
/// after the card closes with "See the road".
Future<void> showRoadMoment(
  BuildContext context,
  FamilyOnlineState state,
  Road road, {
  VoidCallback? onSee,
}) {
  final me = state.account?.uid ?? '';
  final other = road.partnerOf(me);
  final name = state.family?.member(other)?.name ?? 'your family';
  final land = state.lands[other];
  final lines = [
    road.by == me ? 'Your word ${road.word} reached $name.' : "$name's word ${road.word} reached you.",
    '+$kRoadCoins coins for you and for $name.',
    'Your villagers can walk over and visit.',
    if (land?.farm ?? false) "$name's Farm gives you a free Swap too.",
    if (land?.well ?? false) "$name's Well is yours to use too.",
  ];
  return showRewardMoment(
    context,
    title: 'Your roads meet!',
    message: lines.join('\n'),
    coins: kRoadCoins,
    sound: Sfx.building,
    secondLabel: onSee == null ? null : 'See the road',
    onSecond: onSee,
  );
}
