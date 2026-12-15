import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../sound/sound_service.dart';
import 'story_art.dart';

// The opening story (Sprint 1): five scenes, each a few layers back to front.
// A layer is a picture from assets/intro/ when there is one, else a
// placeholder drawn in code, so painted art can arrive one layer at a time.

const kIntroFolder = 'assets/intro/';

/// How a layer is placed at a moment of its scene, on top of the scene's own
/// slow pan and zoom. Offsets are fractions of the screen's width / height.
class LayerPose {
  const LayerPose({this.offset = Offset.zero, this.opacity = 1, this.angle = 0});

  final Offset offset;
  final double opacity;
  final double angle;
}

class StoryLayer {
  const StoryLayer(this.name, this.art, {this.depth = 0.5, this.pose, this.pivot = Alignment.center});

  /// The picture's file name in assets/intro/, without .webp or .png.
  final String name;
  final StoryPaint art;

  /// How much it moves as the scene pans: 0 the far sky, 1 the near waves.
  final double depth;

  /// Its own movement, by seconds into the scene. Null stays put.
  final LayerPose Function(double t)? pose;

  /// What [LayerPose.angle] turns round.
  final Alignment pivot;
}

/// One of the game's own letter tiles floating in a scene.
class StoryLetter {
  const StoryLetter(this.letter, this.at, {this.size = 0.1, this.tilt = 0, this.phase = 0});

  final String letter;

  /// Its middle, as a fraction of the screen.
  final Offset at;

  /// Its side, as a fraction of the screen's width.
  final double size;
  final double tilt;

  /// Seconds out of step with the others.
  final double phase;
}

class LetterPose {
  const LetterPose({this.offset = Offset.zero, this.angle = 0, this.opacity = 1, this.glow = 0});

  final Offset offset;
  final double angle;
  final double opacity;

  /// 0 no glow, 1 the full gold one.
  final double glow;
}

class StoryScene {
  const StoryScene({
    required this.line,
    required this.layers,
    this.letters = const [],
    this.letterPose,
    this.lettersAfter = 0,
    this.lantern,
    this.sound,
    this.pan = 1,
  });

  final String line;
  final List<StoryLayer> layers;
  final List<StoryLetter> letters;
  final LetterPose Function(StoryLetter letter, double t)? letterPose;

  /// The letters are drawn over this many of [layers].
  final int lettersAfter;

  /// How bright the Great Lantern is (0..1), drawn over North Peak, which is
  /// the second layer. Null: it isn't in this scene.
  final double Function(double t)? lantern;

  final Sfx? sound;

  /// Which way the scene pans: 1 or -1.
  final double pan;
}

/// Seconds a scene stays before the next one comes by itself. The last one
/// waits for a tap.
const kSceneSeconds = 5.5;

double _ramp(double t, double from, double to, [Curve curve = Curves.easeInOut]) =>
    curve.transform(((t - from) / (to - from)).clamp(0.0, 1.0));

double _wave(double t, double period, [double phase = 0]) => math.sin((t + phase) * 2 * math.pi / period);

LayerPose _nearWaves(double t) => LayerPose(offset: Offset(0.022 * _wave(t, 5), 0.004 * _wave(t, 3.4)));
LayerPose _farSea(double t) => LayerPose(offset: Offset(0.008 * _wave(t, 7), 0));

double _lit(double t) => 0.9 + 0.1 * _wave(t, 2.4);

/// It flickers three times and goes dark.
double _goesDark(double t) {
  if (t < 0.5) return 1;
  final fade = 1 - _ramp(t, 0.5, 2.1);
  return (fade * (0.65 + 0.35 * math.cos((t - 0.5) * 2 * math.pi / 0.42))).clamp(0.0, 1.0);
}

/// Blown off the land on the wind, up and away to the right.
LetterPose _blownAway(StoryLetter l, double t) {
  final go = _ramp(t, 0.9 + l.phase * 0.5, 4.2 + l.phase * 0.5, Curves.easeIn);
  return LetterPose(
    offset: Offset(go * 0.75, -go * 0.16 + 0.02 * _wave(t, 1.7, l.phase)),
    angle: go * 3.2 * (l.tilt < 0 ? -1 : 1),
    opacity: 1 - _ramp(go, 0.75, 1, Curves.linear),
    glow: 0.5 * (1 - go),
  );
}

/// Bobbing on the water, drifting in to the boat and brightening as they
/// reach it.
LetterPose _bobbing(StoryLetter l, double t) {
  final near = _ramp(t, 0.6, 4.2);
  return LetterPose(
    offset: Offset((0.5 - l.at.dx) * 0.16 * near, 0.008 * _wave(t, 2.5, l.phase)),
    angle: 0.05 * _wave(t, 3.1, l.phase),
    glow: (0.3 + 0.6 * near) * (0.85 + 0.15 * _wave(t, 2.2, l.phase)),
  );
}

LetterPose _following(StoryLetter l, double t) => LetterPose(
      offset: Offset(-0.3 * (1 - _ramp(t, 0.2, 4, Curves.easeOutCubic)), 0.006 * _wave(t, 2.5, l.phase)),
      angle: 0.05 * _wave(t, 3.1, l.phase),
      glow: 0.6 + 0.15 * _wave(t, 2.2, l.phase),
    );

const _stormLetters = [
  StoryLetter('W', Offset(0.28, 0.47), size: 0.1, tilt: -0.2, phase: 0.1),
  StoryLetter('O', Offset(0.43, 0.52), size: 0.085, tilt: 0.15, phase: 0.6),
  StoryLetter('R', Offset(0.6, 0.48), size: 0.095, tilt: -0.1, phase: 0.3),
  StoryLetter('D', Offset(0.74, 0.53), size: 0.085, tilt: 0.25, phase: 0.9),
  StoryLetter('S', Offset(0.17, 0.55), size: 0.075, tilt: 0.1, phase: 1.1),
];

const _boatLetters = [
  StoryLetter('L', Offset(0.13, 0.665), size: 0.105, tilt: -0.12, phase: 0),
  StoryLetter('E', Offset(0.27, 0.705), size: 0.12, tilt: 0.1, phase: 0.9),
  StoryLetter('T', Offset(0.73, 0.7), size: 0.12, tilt: -0.08, phase: 1.6),
  StoryLetter('E', Offset(0.88, 0.67), size: 0.105, tilt: 0.14, phase: 0.5),
  StoryLetter('R', Offset(0.5, 0.72), size: 0.125, tilt: 0.04, phase: 2.1),
];

const _shoreLetters = [
  StoryLetter('H', Offset(0.2, 0.715), size: 0.08, tilt: -0.1, phase: 0.2),
  StoryLetter('U', Offset(0.33, 0.73), size: 0.085, tilt: 0.1, phase: 1.1),
  StoryLetter('T', Offset(0.46, 0.715), size: 0.08, tilt: -0.05, phase: 1.9),
];

final kStoryScenes = <StoryScene>[
  const StoryScene(
    line: 'Letterra\'s Great Lantern burned on words.',
    layers: [
      StoryLayer('night_sky', paintNightSky, depth: 0.1),
      StoryLayer('north_peak', paintPeak, depth: 0.3),
      StoryLayer('night_sea', paintNightSea, depth: 0.45, pose: _farSea),
      StoryLayer('night_waves', paintNightWaves, depth: 1, pose: _nearWaves),
    ],
    lantern: _lit,
  ),
  StoryScene(
    line: 'When the words scattered, it went dark and the Hush fell over the land.',
    layers: [
      const StoryLayer('night_sky', paintNightSky, depth: 0.1),
      const StoryLayer('north_peak', paintPeak, depth: 0.3),
      const StoryLayer('night_sea', paintNightSea, depth: 0.45, pose: _farSea),
      StoryLayer('hush', paintHush,
          depth: 0.5,
          pose: (t) => LayerPose(offset: Offset(-0.5 * (1 - _ramp(t, 0.8, 5.5)), 0), opacity: _ramp(t, 0.8, 3))),
      const StoryLayer('night_waves', paintNightWaves, depth: 1, pose: _nearWaves),
    ],
    letters: _stormLetters,
    letterPose: _blownAway,
    lettersAfter: 5,
    lantern: _goesDark,
    sound: Sfx.whoosh,
    pan: -1,
  ),
  StoryScene(
    line: 'Far out on the water, the lost letters wash up against your boat.',
    layers: [
      const StoryLayer('night_sky', paintNightSky, depth: 0.1),
      const StoryLayer('night_sea', paintNightSea, depth: 0.4, pose: _farSea),
      StoryLayer('boat', paintBoat,
          depth: 0.6,
          pivot: const Alignment(0, 0.29),
          pose: (t) => LayerPose(offset: Offset(0, 0.006 * _wave(t, 3)), angle: 0.03 * _wave(t, 3.6, 0.4))),
      const StoryLayer('night_waves', paintNightWaves, depth: 1, pose: _nearWaves),
    ],
    letters: _boatLetters,
    letterPose: _bobbing,
    lettersAfter: 3,
  ),
  StoryScene(
    line: 'Your boat follows them to Sunny Shore, where Mr. W is waiting on the dock.',
    layers: [
      const StoryLayer('dawn_sky', paintDawnSky, depth: 0.1),
      StoryLayer('sun', paintSun,
          depth: 0.15, pose: (t) => LayerPose(offset: Offset(0, 0.1 * (1 - _ramp(t, 0, 4.5, Curves.easeOut))))),
      const StoryLayer('shore', paintIsland, depth: 0.4),
      const StoryLayer('dock', paintDock, depth: 0.4),
      StoryLayer('mr_w_dock', paintMrWOnDock,
          depth: 0.4, pose: (t) => LayerPose(offset: Offset(0, -0.006 * _wave(t, 1.1).abs()))),
      StoryLayer('boat', paintBoat,
          depth: 0.6,
          pivot: const Alignment(0, 0.29),
          pose: (t) => LayerPose(
              offset: Offset(-0.95 + 0.6 * _ramp(t, 0, 4.2, Curves.easeOutCubic), 0.05 + 0.005 * _wave(t, 3)),
              angle: 0.025 * _wave(t, 3.6))),
      const StoryLayer('day_waves', paintDayWaves, depth: 1, pose: _nearWaves),
    ],
    letters: _shoreLetters,
    letterPose: _following,
    lettersAfter: 6,
    pan: -1,
  ),
  StoryScene(
    line: 'You can hear the letters. Help me spell the light back, one region at a time.',
    layers: [
      const StoryLayer('morning', paintMorning, depth: 0.1),
      const StoryLayer('morning_hills', paintMorningHills, depth: 0.4),
      StoryLayer('mr_w_arm', paintMrWArm,
          depth: 0.7,
          pivot: Alignment(kMrWShoulder.dx * 2 - 1, kMrWShoulder.dy * 2 - 1),
          pose: (t) => LayerPose(offset: Offset(0, -0.004 * _wave(t, 2.6)), angle: 0.22 * _wave(t, 1.1))),
      StoryLayer('mr_w', paintMrWClose, depth: 0.7, pose: (t) => LayerPose(offset: Offset(0, -0.004 * _wave(t, 2.6)))),
    ],
    sound: Sfx.magic,
  ),
];
