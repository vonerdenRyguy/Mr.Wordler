import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../explore/fog.dart';
import '../explore/island_map.dart';
import '../journey/journey.dart';
import '../letterra/globe_painter.dart' show reachFromFog;
import '../settings/settings_controller.dart';
import '../settings/word_level.dart';
import '../ui/wordler_scaffold.dart';
import '../village/village_save.dart';
import '../village/village_save_migration.dart';
import '../tips/first_tips.dart';
import 'home_screen.dart' show ambientMotionProvider;
import 'me_climb.dart';
import 'villager_figure.dart' show kFigureClock;
import '../ui/loading_screen.dart';

// spec-34: The Journey, from inside the village: the same climb as on Me
// (me_climb.dart). Home works out its stops and goals here too.

/// Works out the stops from a saved village (the village screen and Home both
/// have one).
List<RegionStop> stopsFromSave(VillageSaveData save, {required bool cloudsOpen, required WordLevel level}) {
  var fog = save.cleared == null ? null : FogMap.fromBase64(save.cleared!);
  if (save.familyCleared case final String theirs) {
    fog = fog?.union(FogMap.fromBase64(theirs)) ?? FogMap.fromBase64(theirs);
  }
  final slot = save.planetSlot ?? 0;
  return journeyStops(
    map: IslandMap.letterra(seed: save.mapSeed, slot: slot),
    discoveredWords: save.builtNow,
    foundSpecials: save.foundSpecials,
    metVillagers: {for (final v in save.villagers.villagers) v.id},
    reach: fog == null ? 1 : reachFromFog(fog, slot),
    cloudsOpen: cloudsOpen,
    level: level,
  );
}

/// The next goal for a village (null save: a brand-new one).
JourneyGoal? goalFromSave(VillageSaveData? save, {required bool cloudsOpen, required WordLevel level}) {
  final stops = save == null
      ? journeyStops(
          map: IslandMap.letterra(seed: VillageSaveData.kDefaultMapSeed),
          discoveredWords: const {},
          foundSpecials: const {},
          metVillagers: const {},
          reach: 1,
          cloudsOpen: false,
          level: level,
        )
      : stopsFromSave(save, cloudsOpen: cloudsOpen, level: level);
  return nextGoal(stops);
}

class JourneyScreen extends ConsumerStatefulWidget {
  const JourneyScreen({super.key, this.save});

  /// A save to show (tests); otherwise the stored village is loaded.
  final VillageSaveData? save;

  @override
  ConsumerState<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends ConsumerState<JourneyScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _clock =
      AnimationController(vsync: this, duration: Duration(seconds: kFigureClock.round()));
  VillageSaveData? _save;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    if (widget.save != null) {
      _save = widget.save;
      _loaded = true;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final raw = await VillageSaveController().load();
    if (!mounted) return;
    setState(() {
      _save = raw == null ? null : migrateVillageSave(raw, rackSize: 10, planetSlot: raw.planetSlot ?? 0);
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final move = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (move != _clock.isAnimating) move ? _clock.repeat() : _clock.stop();
    return FirstTipOnOpen(
      tip: FirstTip.journey,
      child: WordlerScaffold(
        title: 'The Journey',
        body: !_loaded
            ? const WordlerLoading()
            // Back to the village it was opened from, to build.
            : MeClimb(save: _save, clock: _clock, onBuild: (_) => Navigator.of(context).pop()),
      ),
    );
  }
}
