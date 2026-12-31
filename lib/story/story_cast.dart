import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'story_sheet.dart';

export 'story_sheet.dart' show kStoryUnit;

/// The people of the chapter movies: Mr. W, Miss M, the Keepers and a few
/// things they need, drawn by tool/story_art/ in the villagers' own light.
class StoryCast {
  StoryCast._();

  static final _pics = <String, ui.Image>{};
  static final _coming = <String, Future<void>>{};

  /// Everybody a movie needs, ready before it opens. (A picture that won't
  /// load is only left out.)
  static Future<void> load(Iterable<String> names) => Future.wait([for (final n in names) _coming[n] ??= _read(n)]);

  static Future<void> _read(String name) async {
    try {
      final data = await rootBundle.load('assets/story/$name.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      _pics[name] = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {
      unawaited(_coming.remove(name));
    }
  }

  /// After a movie, the memory goes back.
  static void clear() {
    for (final p in _pics.values) {
      p.dispose();
    }
    _pics.clear();
    _coming.clear();
  }
}

/// Draws [name] standing at [foot], [unit] pixels to one unit (a tile person
/// is 3 units tall). [face] is one of its layers; [arm] turns the waving arm
/// round the shoulder (null: no arm).
void paintStoryPic(ui.Canvas c, String name, ui.Offset foot, double unit,
    {String? face, double? arm, double alpha = 1, bool grey = false, bool mirror = false, double tall = 1}) {
  final image = StoryCast._pics[name], who = kStorySheet[name];
  if (image == null || who == null) return;
  final p = ui.Paint()
    ..filterQuality = ui.FilterQuality.medium
    ..color = ui.Color.fromRGBO(255, 255, 255, alpha);
  if (grey) p.colorFilter = _asleep;
  void layer(String key) {
    final l = who.layers[key];
    if (l != null) c.drawImageRect(image, l.$1, l.$2 & l.$1.size, p);
  }

  final k = unit / kStoryUnit;
  c
    ..save()
    ..translate(foot.dx, foot.dy)
    ..scale(mirror ? -k : k, k * tall);
  layer('body');
  if (face != null) layer(face);
  if (arm != null && who.at != null) {
    c
      ..translate(who.at!.dx, who.at!.dy)
      ..rotate(arm)
      ..translate(-who.at!.dx, -who.at!.dy);
    layer('arm');
  }
  c.restore();
}

/// Where the light of [name] (or its shoulder) is, standing at [foot].
ui.Offset storyPoint(String name, ui.Offset foot, double unit) => foot + (kStorySheet[name]?.at ?? ui.Offset.zero) * (unit / kStoryUnit);

// Out of words: hardly any colour left.
const _asleep = ui.ColorFilter.matrix([
  .34, .52, .10, 0, 14, //
  .28, .58, .10, 0, 12, //
  .28, .52, .20, 0, 20, //
  0, 0, 0, 1, 0,
]);

/// A blink now and then, not everybody at once.
bool storyBlink(double t, [double off = 0]) => (t + off) % 3.4 > 3.24;

/// The mouth of someone who has been speaking for [t] of [lasts] seconds.
bool storyTalks(double t, double lasts) => t > .25 && t < lasts && math.sin(t * 17) + .5 * math.sin(t * 7.3) > -.1;
