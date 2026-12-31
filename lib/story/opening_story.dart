import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/word_speaker.dart';
import '../game/letter_tile.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/home_nav.dart' show PageDots;
import '../ui/tokens.dart';
import 'story_art.dart';
import 'story_scenes.dart';

/// Whether a new phone plays the opening story. Off under tests, like the
/// first-time tips; the story's own tests turn it on.
final openingStoryOnProvider = Provider<bool>((ref) => !Platform.environment.containsKey('FLUTTER_TEST'));

/// The painted layers found in assets/intro/, by layer name ("boat" ->
/// "assets/intro/boat.webp"). Empty until the art arrives.
Future<Map<String, String>> findIntroArt([AssetBundle? bundle]) async {
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(bundle ?? rootBundle);
    return introArtByName(manifest.listAssets());
  } catch (_) {
    return const {};
  }
}

@visibleForTesting
Map<String, String> introArtByName(Iterable<String> assets) => {
      for (final path in assets)
        if (path.startsWith(kIntroFolder) && (path.endsWith('.webp') || path.endsWith('.png')))
          path.substring(kIntroFolder.length, path.lastIndexOf('.')): path,
    };

const _fadeSeconds = 0.5;

/// The opening story: five moving scenes of the boat arriving, each with one
/// line. Tap to move on, Skip on every scene, Hear reads the line out loud.
class OpeningStory extends ConsumerStatefulWidget {
  const OpeningStory({super.key, required this.onDone, this.onSkip});

  /// The last scene was tapped, or Skip without an [onSkip].
  final VoidCallback onDone;
  final VoidCallback? onSkip;

  /// Plays it as a page of its own (the replay in Settings and the Lore Book).
  static Future<void> open(BuildContext context) => Navigator.of(context).push(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, _, __) => OpeningStory(onDone: () => Navigator.of(context).pop()),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(opacity: animation, child: child),
      ));

  @override
  ConsumerState<OpeningStory> createState() => _OpeningStoryState();
}

class _OpeningStoryState extends ConsumerState<OpeningStory> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  // Moves every frame; the scenes listen to it, the rest of the page doesn't.
  final _frame = ValueNotifier<double>(0);
  int _scene = 0;
  double _t = 0;

  // The scene fading out underneath, frozen where it was left.
  int? _before;
  double _beforeT = 0;

  // Someone is listening to this line: wait for a tap.
  bool _held = false;
  bool _done = false;
  Map<String, String>? _art;
  late final WordSpeaker _speaker = ref.read(wordSpeakerProvider);

  bool get _isLast => _scene == kStoryScenes.length - 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Every picture is ready before scene 1 starts, so nothing pops in.
  Future<void> _load() async {
    final art = await findIntroArt();
    if (!mounted) return;
    await Future.wait([
      for (final path in art.values) precacheImage(AssetImage(path), context, onError: (_, __) => art.remove(path)),
    ]);
    if (!mounted) return;
    setState(() => _art = art);
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    // Capped, so coming back from the background doesn't skip ahead.
    final dt = math.min((elapsed - _last).inMicroseconds / 1e6, 0.1);
    _last = elapsed;
    _t += dt;
    _beforeT += dt;
    _frame.value += dt;
    if (_before != null && _t >= _fadeSeconds) setState(() => _before = null);
    final readAloud = MediaQuery.maybeOf(context)?.accessibleNavigation ?? false;
    if (_t >= kSceneSeconds && !_isLast && !_held && !readAloud) _next();
  }

  void _next() {
    if (_done || _art == null) return;
    if (_held) unawaited(_speaker.stop());
    if (_isLast) return _finish();
    setState(() {
      _before = _scene;
      _beforeT = _t;
      _scene++;
      _t = 0;
      _held = false;
    });
    final sound = kStoryScenes[_scene].sound;
    if (sound != null) playSfx(context, sound);
  }

  void _finish([VoidCallback? then]) {
    if (_done) return;
    _done = true;
    if (_held) unawaited(_speaker.stop());
    (then ?? widget.onDone)();
  }

  void _hear() {
    _held = true;
    unawaited(_speaker.speak(kStoryScenes[_scene].line));
  }

  @override
  void dispose() {
    if (_held) unawaited(_speaker.stop());
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final art = _art;
    final before = _before;
    return Material(
      color: const Color(0xFF0D1838),
      child: art == null
          ? const SizedBox.expand()
          : Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  key: const ValueKey('story-next'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _next,
                  child: ClipRect(
                    child: Stack(fit: StackFit.expand, children: [
                      if (before != null)
                        _SceneView(
                          key: ValueKey('scene-$before'),
                          scene: kStoryScenes[before],
                          frame: _frame,
                          time: () => _beforeT,
                          art: art,
                          still: still,
                        ),
                      _SceneView(
                        key: ValueKey('scene-$_scene'),
                        scene: kStoryScenes[_scene],
                        frame: _frame,
                        time: () => _t,
                        art: art,
                        still: still,
                        fadeIn: _scene > 0,
                      ),
                    ]),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(WSize.gap3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.topRight,
                          child: ChunkyButton(
                            key: const ValueKey('story-skip'),
                            label: 'Skip',
                            kind: ChunkyKind.secondary,
                            size: ChunkySize.small,
                            onPressed: () => _finish(widget.onSkip),
                          ),
                        ),
                        const Spacer(),
                        _LineBand(
                          key: ValueKey('line-$_scene'),
                          scene: _scene,
                          onHear: _hear,
                          onNext: _next,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// The scene's line on a soft paper band, with Hear, the dots and (on the
/// last scene) the way on.
class _LineBand extends StatelessWidget {
  const _LineBand({super.key, required this.scene, required this.onHear, required this.onNext});

  final int scene;
  final VoidCallback onHear;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final last = scene == kStoryScenes.length - 1;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: const Interval(0.35, 1, curve: Curves.easeOut),
      builder: (context, v, child) => Opacity(opacity: v, child: child),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: WColors.paper.withOpacity(0.95),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    last ? '"${kStoryScenes[scene].line}"' : kStoryScenes[scene].line,
                    style: WText.bodyBold.copyWith(fontSize: 21, height: 1.3),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ChunkyIconButton(
                key: const ValueKey('story-hear'),
                icon: Icons.volume_up_rounded,
                tooltip: 'Hear it',
                onPressed: onHear,
              ),
            ]),
            const SizedBox(height: 12),
            if (last)
              ChunkyButton(key: const ValueKey('story-go'), label: 'Let\'s go!', expand: true, onPressed: onNext)
            else
              PageDots(count: kStoryScenes.length, index: scene),
          ],
        ),
      ),
    );
  }
}

/// One scene: its layers, letters and lantern light, at the moment [time]
/// gives. [still] is Reduce motion: the scene's last moment, not moving.
class _SceneView extends StatefulWidget {
  const _SceneView({
    super.key,
    required this.scene,
    required this.frame,
    required this.time,
    required this.art,
    required this.still,
    this.fadeIn = false,
  });

  final StoryScene scene;
  final Listenable frame;
  final double Function() time;
  final Map<String, String> art;
  final bool still;
  final bool fadeIn;

  @override
  State<_SceneView> createState() => _SceneViewState();
}

class _SceneViewState extends State<_SceneView> {
  // Built once: a frame only moves them.
  late final List<Widget> _layers = [
    for (final layer in widget.scene.layers)
      RepaintBoundary(
        child: widget.art[layer.name] == null
            ? CustomPaint(size: Size.infinite, painter: StoryArtPainter(layer.art))
            : Image.asset(widget.art[layer.name]!, fit: BoxFit.cover, excludeFromSemantics: true, gaplessPlayback: true),
      ),
  ];
  late final List<Widget> _letters = [
    for (final l in widget.scene.letters)
      RepaintBoundary(child: LetterTile(letter: l.letter, faceColor: WColors.tileGlow)),
  ];

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: widget.frame,
          builder: (context, _) => _at(Size(box.maxWidth, box.maxHeight)),
        ),
      ),
    );
  }

  Widget _at(Size screen) {
    final scene = widget.scene;
    final real = widget.time();
    final t = widget.still ? kSceneSeconds : real;
    final along = widget.still ? 0.5 : Curves.easeInOut.transform((real / (kSceneSeconds + _fadeSeconds)).clamp(0.0, 1.0));
    final zoom = widget.still ? 1.0 : 1 + 0.08 * along;

    final children = <Widget>[];
    for (var i = 0; i < scene.layers.length; i++) {
      if (i == scene.lettersAfter && i > 0) children.addAll(_lettersAt(screen, t, along));
      final layer = scene.layers[i];
      final pose = layer.pose?.call(t) ?? const LayerPose();
      final pan = scene.pan * layer.depth * 0.14 * (0.5 - along);
      Widget child = _layers[i];
      if (scene.lantern != null && i == 1) {
        child = Stack(fit: StackFit.expand, children: [
          child,
          CustomPaint(painter: _LanternLight(scene.lantern!(t))),
        ]);
      }
      if (pose.angle != 0) child = Transform.rotate(angle: pose.angle, alignment: layer.pivot, child: child);
      if (pose.opacity < 1) child = Opacity(opacity: pose.opacity, child: child);
      children.add(Positioned(
        left: -screen.width * 0.15,
        top: -screen.height * 0.03,
        width: screen.width * 1.3,
        height: screen.height * 1.06,
        child: Transform.translate(
          offset: Offset((pan + pose.offset.dx) * screen.width, pose.offset.dy * screen.height),
          child: child,
        ),
      ));
    }
    if (scene.lettersAfter >= scene.layers.length) children.addAll(_lettersAt(screen, t, along));

    final view = Transform.scale(scale: zoom, child: Stack(clipBehavior: Clip.none, children: children));
    if (!widget.fadeIn || real >= _fadeSeconds) return view;
    return Opacity(opacity: (real / _fadeSeconds).clamp(0.0, 1.0), child: view);
  }

  Iterable<Widget> _lettersAt(Size screen, double t, double along) sync* {
    final scene = widget.scene;
    for (var i = 0; i < scene.letters.length; i++) {
      final letter = scene.letters[i];
      final pose = scene.letterPose!(letter, t);
      if (pose.opacity <= 0) continue;
      final side = letter.size * screen.width;
      final pan = scene.pan * 0.7 * 0.14 * (0.5 - along);
      Widget tile = Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
        Positioned(
          left: -side * 0.8,
          top: -side * 0.8,
          right: -side * 0.8,
          bottom: -side * 0.8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(colors: [
                WColors.sun.withOpacity(0.85 * pose.glow.clamp(0.0, 1.0)),
                WColors.sun.withOpacity(0),
              ]),
            ),
          ),
        ),
        _letters[i],
      ]);
      if (pose.opacity < 1) tile = Opacity(opacity: pose.opacity, child: tile);
      yield Positioned(
        left: (letter.at.dx + pan + pose.offset.dx) * screen.width - side / 2,
        top: (letter.at.dy + pose.offset.dy) * screen.height - side / 2,
        width: side,
        height: side,
        child: Transform.rotate(angle: letter.tilt + pose.angle, child: tile),
      );
    }
  }
}

/// The Great Lantern's light, over the (unlit) North Peak picture.
class _LanternLight extends CustomPainter {
  const _LanternLight(this.light);

  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    if (light <= 0.01) return;
    final at = Offset(kLanternAt.dx * size.width, kLanternAt.dy * size.height);
    void glow(double radius, Color color) => canvas.drawCircle(
          at,
          radius,
          Paint()
            ..shader = RadialGradient(colors: [color, color.withOpacity(color.opacity * 0.35), color.withOpacity(0)], stops: const [0, 0.45, 1])
                .createShader(Rect.fromCircle(center: at, radius: radius)),
        );
    glow(size.width * 0.42 * (0.9 + 0.1 * light), WColors.sun.withOpacity(0.45 * light));
    glow(size.width * 0.16, WColors.tileGlow.withOpacity(0.9 * light));
    canvas.drawCircle(at, size.width * 0.016, Paint()..color = WColors.white.withOpacity(light));
  }

  @override
  bool shouldRepaint(_LanternLight oldDelegate) => oldDelegate.light != light;
}
