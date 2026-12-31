import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../people/person_look.dart';
import '../people/person_view.dart';
import '../players/players.dart';
import '../settings/settings_controller.dart';
import 'shop_screen.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_items.dart' show WearSpot;
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';

// The character maker (2026-12-26): dress the person who stands for you on Me,
// on the family's mountain and in every round picture. Everything shows on you
// straight away, and leaving keeps it. Pops with the finished PersonLook.
//
// These parts are free. What you bought in Mr. W's Shop comes first.

enum _Tab {
  people('People', Icons.people_alt),
  face('Face', Icons.sentiment_satisfied_alt),
  hair('Hair', Icons.content_cut),
  clothes('Clothes', Icons.checkroom),
  hat('Hats', Icons.celebration),
  glasses('Glasses', Icons.remove_red_eye);

  const _Tab(this.label, this.icon);
  final String label;
  final IconData icon;
}

class PersonMaker extends ConsumerStatefulWidget {
  const PersonMaker({super.key, required this.player, this.onRename, this.firstTime = false, this.random});

  final Player player;

  /// Asks for a new name and answers with it ([must]: there has to be one);
  /// null: the name is only shown.
  final Future<String?> Function({bool must})? onRename;

  /// A brand-new player making themselves for the first time.
  final bool firstTime;
  final math.Random? random;

  @override
  ConsumerState<PersonMaker> createState() => _PersonMakerState();
}

class _PersonMakerState extends ConsumerState<PersonMaker> with TickerProviderStateMixin {
  late PersonLook _look = widget.player.person;
  late String _name = widget.player.name;
  late final _random = widget.random ?? math.Random();
  late _Tab _tab = _made ? _Tab.hair : _Tab.people;

  /// Whether this is somebody's own look yet, or still the plain starter.
  late bool _made = widget.player.look != null;

  /// What Undo goes back to, the latest last.
  final _before = <PersonLook>[];

  late final _clock = AnimationController(vsync: this, duration: Duration(seconds: kPersonClock.round()));

  /// They show off what they put on, and do something at every tap.
  late final _moves = MoveCues(_clock);

  /// A little hop when something changes.
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);

  String get _letter => widget.player.copyWith(name: _name).initial;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = ref.read(settingsProvider).reduceMotion || Platform.environment.containsKey('FLUTTER_TEST');
    if (!still && !_clock.isAnimating) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    _hop.dispose();
    super.dispose();
  }

  void _wear(PersonLook look, {Sfx sound = Sfx.tap, bool byHand = true}) {
    playSfx(context, sound);
    HapticFeedback.selectionClick();
    setState(() {
      _before.add(_look);
      if (_before.length > 40) _before.removeAt(0);
      _look = look;
      if (byHand) _made = true;
      _moves.dressed();
    });
    if (!ref.read(settingsProvider).reduceMotion) _hop.forward(from: 0);
  }

  void _undo() {
    playSfx(context, Sfx.tap);
    setState(() => _look = _before.removeLast());
  }

  void _surprise() {
    var next = PersonLook.surprise(_random, kind: _look.kind);
    if (next == _look) next = PersonLook.surprise(_random, kind: _look.kind);
    _wear(next, sound: Sfx.whoosh);
  }

  Future<void> _rename({bool must = false}) async {
    final name = await widget.onRename!(must: must);
    if (name != null && mounted) setState(() => _name = name);
  }

  Future<void> _done() async {
    // Someone new: what should we call you?
    if (widget.firstTime && widget.onRename != null && isDefaultPlayerName(_name)) await _rename(must: true);
    if (mounted) Navigator.of(context).pop(_look);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _done();
      },
      child: WordlerScaffold(
        title: widget.firstTime ? 'Who are you?' : 'Your character',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 9, child: _stage()),
            _tabs(),
            Expanded(flex: 10, child: _choices()),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 12),
                child: ChunkyButton(
                  key: const ValueKey('person-done'),
                  label: widget.firstTime ? "That's me!" : 'Done',
                  size: ChunkySize.big,
                  expand: true,
                  onPressed: _done,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // You, on a round stage under the sky.
  Widget _stage() {
    return MakerStage(builder: (box) {
      final h = box.maxHeight, tall = math.min(h * .68, box.maxWidth * .6);
      final foot = PersonFigure.footFor(tall), size = PersonFigure.sizeFor(tall), ground = h * .87;
      return Stack(clipBehavior: Clip.none, children: [
        const Positioned.fill(child: CustomPaint(painter: StagePainter())),
        Positioned(
          left: box.maxWidth / 2 - foot.dx,
          top: ground - foot.dy,
          width: size.width,
          height: size.height,
          child: AnimatedBuilder(
            animation: _hop,
            builder: (_, child) {
              final t = _hop.value, up = math.sin(t * math.pi) * tall * .07;
              final squash = 1 + math.sin(t * math.pi * 2) * .035;
              return Transform(
                alignment: Alignment(0, foot.dy / size.height * 2 - 1),
                transform: Matrix4.translationValues(0, -up, 0)..scale(2 - squash, squash),
                child: child,
              );
            },
            child: Semantics(
              label: _saidLook(),
              image: true,
              child: GestureDetector(
                key: const ValueKey('person-you'),
                onTap: () {
                  playSfx(context, Sfx.tap);
                  setState(_moves.tapped);
                },
                child: PersonFigure(look: _look, letter: _letter, height: tall, clock: _clock, cue: _moves.now),
              ),
            ),
          ),
        ),
        if (_name.isNotEmpty) Positioned(left: 10, top: 10, child: _nameTag(box.maxWidth * .22)),
        Positioned(
          right: 10,
          bottom: 12,
          child: _action('Surprise me', Icons.casino, const ValueKey('person-surprise'), _surprise, WColors.sun),
        ),
        if (_before.isNotEmpty)
          Positioned(
            right: 10,
            top: 10,
            child: _action('Undo', Icons.undo_rounded, const ValueKey('person-undo'), _undo, WColors.card),
          ),
      ]);
    });
  }

  Widget _action(String label, IconData icon, Key key, VoidCallback onTap, Color color) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          key: key,
          onTap: onTap,
          child: _pill([
            Icon(icon, size: 24, color: WColors.ink),
            const SizedBox(width: 6),
            Text(label,
                textScaler: TextScaler.noScaling, style: WText.buttonSmall.copyWith(fontSize: 16, color: WColors.ink)),
          ], color: color),
        ),
      );

  Widget _pill(List<Widget> children, {Color color = WColors.card}) => Container(
        height: WSize.chipHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(WSize.radiusChip),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: WColors.ink),
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        ),
      );

  Widget _nameTag(double most) {
    final can = widget.onRename != null;
    final tag = _pill([
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(40, most)),
        child: Text(isDefaultPlayerName(_name) && can ? 'Name' : _name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: TextScaler.noScaling,
            style: WText.buttonSmall.copyWith(color: WColors.ink)),
      ),
      if (can) ...const [SizedBox(width: 6), Icon(Icons.edit, size: 18, color: WColors.ink)],
    ]);
    if (!can) return tag;
    return Semantics(
      button: true,
      label: '$_name. Change your name',
      excludeSemantics: true,
      child: GestureDetector(key: const ValueKey('person-rename'), onTap: _rename, child: tag),
    );
  }

  Widget _tabs() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(children: [
        for (final t in _Tab.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: t == _tab,
              label: t.label,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('person-tab-${t.name}'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  playSfx(context, Sfx.tap);
                  setState(() => _tab = t);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  height: 58,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: t == _tab ? WColors.sun : WColors.card,
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: wLip(WSize.lipSmall),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(t.icon, size: 24, color: WColors.ink),
                    const SizedBox(height: 2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: FittedBox(
                        child: Text(t.label,
                            textScaler: TextScaler.noScaling, style: WText.label.copyWith(color: WColors.ink)),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  bool get _mine => widget.player.id == ref.watch(playersProvider).current.id;

  // Everything else there is to wear: your look is kept first, so the shop
  // shows you as you are now.
  Future<void> _toShop(WearSpot spot) async {
    playSfx(context, Sfx.tap);
    final id = widget.player.id;
    await ref.read(playersProvider.notifier).update(id, look: _look.code);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ShopScreen(open: spot)));
    if (!mounted) return;
    final now = ref.read(playersProvider).current.person;
    if (now != _look) {
      setState(() {
        _before.add(_look);
        _look = now;
      });
    }
  }

  Widget _more(WearSpot spot) => ChunkyButton(
        key: const ValueKey('person-shop'),
        label: "More in Mr. W's Shop",
        icon: Icons.storefront_rounded,
        kind: ChunkyKind.secondary,
        expand: true,
        onPressed: () => _toShop(spot),
      );

  // What you own from the shop: all of it on your own character, and on
  // another player's what they have on.
  Map<String, String> _bought(WearSpot spot, Map<String, String> of, String now) {
    final mine = _mine ? ref.watch(shopProvider).worn(spot) : const <String>{};
    return {
      for (final MapEntry(:key, :value) in of.entries)
        if (mine.contains(key) || key == now) key: value,
    };
  }

  // What is picked most comes first; everything is there for everyone.
  bool get _girl => _look.kind == PersonKind.girl;

  Widget _choices() {
    final l = _look;
    final parts = switch (_tab) {
      _Tab.people => [
          _kinds(),
          const _Heading('Pick someone to start from'),
          _people(),
        ],
      _Tab.face => [
          const _Heading('Skin'),
          _colors(kSkinShades, l.skin, (i) => l.copyWith(skin: i)),
          const _Heading('Eyes'),
          _colors(kEyeShades, l.eyes, (i) => l.copyWith(eyes: i), name: 'eyes'),
          const _Heading('Smile'),
          _grid(kFaces, l.face, (v) => l.copyWith(face: v), show: (p) => p.copyWith(glasses: 'none')),
          const _Heading('Beard'),
          _grid(kBeards, l.beard, (v) => l.copyWith(beard: v)),
        ],
      _Tab.hair => [
          if (l.hair != 'bald') ...[
            const _Heading('Color'),
            _colors(kHairShades, l.hairColor, (i) => l.copyWith(hairColor: i)),
          ],
          for (final (name, of) in _girl
              ? const [('Long', kLongHair), ('Up', kUpHair), ('Short', kShortHair)]
              : const [('Short', kShortHair), ('Long', kLongHair), ('Up', kUpHair)]) ...[
            _Heading(name),
            // A hat would hide what is being picked.
            _grid(of, l.hair, (v) => l.copyWith(hair: v), show: (p) => p.copyWith(hat: 'none')),
          ],
        ],
      _Tab.clothes => [
          const _Heading('Color'),
          _colors(kClothShades, l.clothesColor, (i) => l.copyWith(clothesColor: i)),
          const _Heading('Clothes'),
          _grid({
            ..._bought(WearSpot.clothes, kShopClothes, l.clothes),
            if (_girl)
              for (final k in const ['dress', 'skirt']) k: kClothes[k]!,
            ...kClothes,
          }, l.clothes,
              (v) => l.copyWith(clothes: v),
              crop: PersonCrop.body),
        ],
      _Tab.hat => [
          if (l.hat != 'none') ...[
            const _Heading('Color'),
            _colors(kClothShades, l.hatColor, (i) => l.copyWith(hatColor: i)),
          ],
          const _Heading('Hats'),
          _grid({'none': kHats['none']!, ..._bought(WearSpot.hat, kShopHats, l.hat), ...kHats}, l.hat,
              (v) => l.copyWith(hat: v)),
        ],
      _Tab.glasses => [
          const _Heading('Glasses'),
          _grid({'none': kGlasses['none']!, ..._bought(WearSpot.glasses, kShopGlasses, l.glasses), ...kGlasses}, l.glasses,
              (v) => l.copyWith(glasses: v)),
        ],
    };
    final spot = switch (_tab) {
      _Tab.clothes => WearSpot.clothes,
      _Tab.hat => WearSpot.hat,
      _Tab.glasses => WearSpot.glasses,
      _ => null,
    };
    if (spot != null && _mine && !widget.firstTime) parts.add(_more(spot));
    return ListView(
      key: ValueKey(_tab),
      padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 12, WSize.screenPadding, 12),
      children: [
        for (final (i, p) in parts.indexed) ...[
          if (i > 0) SizedBox(height: p is _Heading ? 16 : 8),
          p,
        ],
      ],
    );
  }

  /// Boys & men | Girls & women.
  Widget _kinds() => Row(children: [
        for (final k in PersonKind.values) ...[
          if (k != PersonKind.values.first) const SizedBox(width: 10),
          Expanded(
            child: Semantics(
              button: true,
              selected: k == _look.kind,
              label: k.label,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('person-kind-${k.name}'),
                onTap: k == _look.kind
                    ? null
                    // Until you have picked something, it is the first of them.
                    : () => _wear(_made ? _look.copyWith(kind: k) : k.people.first, byHand: _made),
                child: Container(
                  height: 52,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    color: k == _look.kind ? WColors.sun : WColors.card,
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: wLip(WSize.lipSmall),
                  ),
                  child: FittedBox(child: Text(k.label, style: WText.bodyBold.copyWith(fontSize: 18, color: WColors.ink))),
                ),
              ),
            ),
          ),
        ],
      ]);

  /// Ready-made people, head to toe.
  Widget _people() => LayoutBuilder(builder: (context, box) {
        const gap = 10.0;
        final across = math.max(4, (box.maxWidth / 110).floor());
        final side = (box.maxWidth - gap * (across - 1)) / across, tall = side * 1.35;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final (i, who) in _look.kind.people.indexed)
            Semantics(
              button: true,
              selected: who == _look,
              label: 'Person ${i + 1}: ${kHairStyles[who.hair]}, ${kClothes[who.clothes]}',
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('person-ready-$i'),
                onTap: who == _look ? null : () => _wear(who),
                child: Container(
                  width: side,
                  height: tall,
                  decoration: BoxDecoration(
                    color: who == _look ? WColors.sun : WColors.card,
                    border: Border.all(color: WColors.ink, width: who == _look ? WSize.outline : WSize.outlineSmall),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: wLip(WSize.lipSmall),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: OverflowBox(
                      maxWidth: double.infinity,
                      maxHeight: double.infinity,
                      // (The picture has room on top for tall hats.)
                      child: Transform.translate(
                        offset: Offset(0, -tall * .06),
                        child: PersonFigure(look: who, letter: _letter, height: tall * .76, small: true),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]);
      });

  /// Little pictures of you wearing each choice.
  Widget _grid(Map<String, String> of, String now, PersonLook Function(String) wear,
      {PersonCrop crop = PersonCrop.face, PersonLook Function(PersonLook)? show}) {
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final across = math.max(4, (box.maxWidth / 104).floor());
      final side = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final MapEntry(:key, :value) in of.entries)
          Semantics(
            button: true,
            selected: key == now,
            label: value,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('person-$key-$value'),
              onTap: key == now ? null : () => _wear(wear(key)),
              child: Container(
                width: side,
                height: side,
                decoration: BoxDecoration(
                  color: key == now ? WColors.sun : WColors.card,
                  border: Border.all(color: WColors.ink, width: key == now ? WSize.outline : WSize.outlineSmall),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: wLip(WSize.lipSmall),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: FittedBox(
                    child: PersonFace(
                      look: show == null ? wear(key) : show(wear(key)),
                      letter: _letter,
                      size: 72,
                      crop: crop,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  Widget _colors(List<Shade> of, int now, PersonLook Function(int) wear, {String name = 'color'}) {
    return LayoutBuilder(builder: (context, box) {
      // Two even rows, each easy to hit.
      final across = math.min(of.length, box.maxWidth >= of.length * 46 ? of.length : (of.length / 2).ceil());
      final wide = box.maxWidth / across, dot = math.min(44.0, wide - 6);
      return Wrap(runSpacing: 4, children: [
        for (final (i, s) in of.indexed)
          Semantics(
            button: true,
            selected: i == now,
            label: s.name,
            excludeSemantics: true,
            child: GestureDetector(
              key: ValueKey('person-$name-$i'),
              behavior: HitTestBehavior.opaque,
              onTap: i == now ? null : () => _wear(wear(i)),
              child: SizedBox(
                width: wide,
                height: 48,
                child: Center(
                  child: Container(
                    width: dot,
                    height: dot,
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: i == now ? WColors.ink : Colors.transparent, width: WSize.outline),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color.lerp(s.dark, s.light, .72),
                        border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]);
    });
  }

  String _saidLook() => [
        'Your character',
        kHairStyles[_look.hair],
        kClothes[_look.clothes] ?? kShopClothes[_look.clothes],
        if (_look.hat != 'none') kHats[_look.hat] ?? kShopHats[_look.hat],
        if (_look.glasses != 'none') '${kGlasses[_look.glasses] ?? kShopGlasses[_look.glasses]} glasses',
      ].join(', ');
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: WText.heading.copyWith(fontSize: 20)));
}

/// The framed stage someone stands on while you change how they look. [builder]
/// puts them on it, given the room there is.
class MakerStage extends StatelessWidget {
  const MakerStage({super.key, required this.builder});

  final Widget Function(BoxConstraints box) builder;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, 10),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: WColors.ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusHero),
            boxShadow: wLip(WSize.lip),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(WSize.radiusHero - WSize.outline),
            child: LayoutBuilder(builder: (_, box) => builder(box)),
          ),
        ),
      );
}

/// Sky, a soft sunburst, two hills and a round wooden stage.
class StagePainter extends CustomPainter {
  const StagePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, mid = Offset(w / 2, h * .5);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9ED8F5), Color(0xFFE3F4FB)])
              .createShader(Offset.zero & size));
    final ray = Paint()..color = WColors.white.withOpacity(.22);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + .1, r = w + h;
      canvas.drawPath(
          Path()
            ..moveTo(mid.dx, mid.dy)
            ..lineTo(mid.dx + math.cos(a) * r, mid.dy + math.sin(a) * r)
            ..lineTo(mid.dx + math.cos(a + .26) * r, mid.dy + math.sin(a + .26) * r)
            ..close(),
          ray);
    }
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .14, h * 1.1), width: w * .95, height: h * .78),
        Paint()..color = WColors.hillFar);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .88, h * 1.12), width: w * 1.0, height: h * .7),
        Paint()..color = WColors.hillMid);
    final stage = Rect.fromCenter(center: Offset(w / 2, h * .88), width: math.min(w * .56, h * .74), height: h * .13);
    canvas
      ..drawOval(stage.shift(Offset(0, h * .045)), Paint()..color = WColors.wood)
      ..drawRect(Rect.fromLTRB(stage.left, stage.center.dy, stage.right, stage.center.dy + h * .045),
          Paint()..color = WColors.wood)
      ..drawOval(stage, Paint()..color = WColors.tile)
      ..drawOval(
          stage.deflate(h * .014),
          Paint()
            ..color = WColors.boardBed
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2)
      ..drawOval(Rect.fromCenter(center: Offset(w / 2, h * .872), width: stage.width * .5, height: stage.height * .42),
          Paint()
            ..color = WColors.ink.withOpacity(.28)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
  }

  @override
  bool shouldRepaint(StagePainter oldDelegate) => false;
}
