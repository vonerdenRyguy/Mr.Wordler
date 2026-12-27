import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';

/// Whether slow background motion runs at all (off in tests, which would wait
/// for it for ever). Reduce motion turns it off too.
final ambientMotionProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// For a widget with one motion that repeats for ever: [loop] goes from 0 to 1
/// every [loopTime]. Call [watchMotion] in build to start or stop it.
mixin AmbientLoop<T extends ConsumerStatefulWidget> on ConsumerState<T>, SingleTickerProviderStateMixin<T> {
  Duration get loopTime;

  /// Runs there and back again, instead of starting over.
  bool get loopBack => false;

  late final AnimationController loop = AnimationController(vsync: this, duration: loopTime);

  /// Runs the motion while it is allowed, and says whether it is.
  bool watchMotion() {
    final on = ref.watch(ambientMotionProvider) && !ref.watch(settingsProvider.select((s) => s.reduceMotion));
    if (on && !loop.isAnimating) {
      loop.repeat(reverse: loopBack);
    } else if (!on && loop.isAnimating) {
      loop.stop();
    }
    return on;
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}
