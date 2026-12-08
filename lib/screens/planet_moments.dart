import 'package:flutter/material.dart';

import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../sound/sound_service.dart' show Sfx;
import '../ui/reward_moment.dart';

// spec-19: the moments the family planet plays for each person the next time
// they play. The coins are always paid before a moment opens.

/// Coins each when the clouds open.
const int kCloudCoins = 50;

/// "The clouds opened!". In a family it says whose word joined the last road;
/// on your own, that your word reached them.
Future<void> showCloudsMoment(
  BuildContext context,
  FamilyOnlineState state, {
  String? ownWord,
  VoidCallback? onClimb,
}) {
  final String message;
  if (ownWord != null) {
    message = 'Your word $ownWord reached the clouds, and they opened. The path to the Great Lantern is yours.';
  } else {
    final planet = state.planet;
    final by = planet?.openedBy;
    final word = planet?.openedWord;
    final name = by == null ? null : state.family?.member(by)?.name;
    final who = by != null && by == state.account?.uid ? 'Your' : (name == null ? null : "$name's");
    message = [
      'Everyone is joined.',
      if (who != null && word != null) '$who word $word made the last road.',
      'The path to the Great Lantern is open for everyone.',
    ].join(' ');
  }
  return showRewardMoment(
    context,
    title: 'The clouds opened!',
    message: message,
    coins: kCloudCoins,
    sound: Sfx.building,
    secondLabel: onClimb == null ? null : 'Climb to the Lantern',
    onSecond: onClimb,
  );
}

/// A pane has just been lit by your word: yours, or someone's for them.
Future<void> showPaneMoment(
  BuildContext context,
  FamilyOnlineState state, {
  required String owner,
  required String word,
}) {
  final mine = owner == state.account?.uid;
  final name = state.family?.member(owner)?.name ?? 'their';
  final members = state.family?.members ?? const [];
  final lit = members.where((m) => state.planet?.panes.containsKey(m.uid) ?? false).length;
  return showRewardMoment(
    context,
    title: mine ? '$word lit your pane!' : "$word lit $name's pane!",
    message: 'Panes lit: $lit of ${members.length}',
    buttonLabel: 'Hooray!',
    sound: Sfx.building,
  );
}

/// "The Lantern shines!". On your own, [word] is what lit your one pane.
Future<void> showLanternMoment(BuildContext context, {String? word}) => showRewardMoment(
      context,
      ribbon: 'Lantern lighter',
      title: 'The Lantern shines!',
      message: [
        if (word != null) '$word lit your pane.' else 'Every pane glows.',
        'The Hush lifts from Letterra. "You carried the light all this way," says the Lantern.',
        'You wear the Lantern lighter badge now. More of Letterra is coming.',
      ].join(' '),
      coins: kLanternCoins,
      sound: Sfx.building,
    );

/// The family finished a week's goal.
Future<void> showGoalMoment(BuildContext context, int coins) => showRewardMoment(
      context,
      ribbon: "This week's goal",
      title: 'The family did it!',
      message: 'Everyone played their part. +$kGoalCoins coins each.',
      coins: coins,
      sound: Sfx.building,
    );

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
