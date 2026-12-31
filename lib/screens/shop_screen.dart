import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/letter_tile.dart';
import '../letterra/globe_art.dart';
import '../letterra/town_layer.dart' show DecorPicture;
import '../online/family_online_controller.dart';
import '../people/person_look.dart';
import '../people/person_moves.dart';
import '../people/person_view.dart';
import '../players/players.dart';
import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../shop/gold_store.dart';
import '../shop/shop_controller.dart';
import '../shop/shop_items.dart';
import '../sound/sound_service.dart';
import '../tips/first_tips.dart';
import '../ui/chunky_button.dart';
import '../ui/coin_pill.dart';
import '../ui/gold_coin.dart';
import '../ui/scene_page.dart' show Confetti;
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../village/decorations.dart';
import '../village/village_save.dart';
import 'gold_screen.dart';
import 'infinite_estate_screen.dart';
import 'person_maker.dart' show MakerStage, StagePainter;

// Mr. W's Shop (2026-12-28): shelves of pictures under a little stage. Tap
// something and you see it: clothes on your own character, a bench on the
// grass, your letters in a new colour. The bottom says one thing at a time: a
// button when there is something to do, plain words when there isn't.

enum _Shelf {
  clothes('Clothes', Icons.checkroom),
  hats('Hats', Icons.celebration),
  village('Village', Icons.yard_rounded),
  more('More', Icons.widgets_rounded);

  const _Shelf(this.label, this.icon);
  final String label;
  final IconData icon;

  Iterable<ShopItem> get items => kShopItems.where((i) => switch (this) {
        clothes => i.spot == WearSpot.clothes,
        hats => i.spot == WearSpot.hat || i.spot == WearSpot.glasses,
        village => i.kind == ShopKind.decor,
        more => i.kind == ShopKind.unlock || i.kind == ShopKind.stock,
      });
}

/// The classic tiles stand on the shelf too: always yours.
const _classic = ShopItem(id: kClassicTile, name: 'Classic tiles', cost: 0, kind: ShopKind.unlock, color: WColors.tile);

class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key, this.open = WearSpot.clothes});

  /// The shelf to start at.
  final WearSpot open;

  @override
  Widget build(BuildContext context, WidgetRef ref) => FirstTipOnOpen(tip: FirstTip.shop, child: _Shop(open));
}

class _Shop extends ConsumerStatefulWidget {
  const _Shop(this.open);
  final WearSpot open;

  @override
  ConsumerState<_Shop> createState() => _ShopState();
}

class _ShopState extends ConsumerState<_Shop> with TickerProviderStateMixin {
  late _Shelf _shelf = widget.open == WearSpot.clothes ? _Shelf.clothes : _Shelf.hats;

  /// What is on the stage now (null: just you).
  ShopItem? _picked;

  /// What stands in the village already, to know what is still in the box.
  List<Placed> _standing = const [];

  late final _clock = AnimationController(vsync: this, duration: Duration(seconds: kPersonClock.round()));
  late final _moves = MoveCues(_clock);
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 380), value: 1);
  late final _party = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500), value: 1);

  /// Just bought: the button rests a moment, so a second quick tap can't land
  /// on the next one.
  late final _fresh = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200), value: 1)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() {});
    });

  bool get _still => ref.read(settingsProvider).reduceMotion;

  @override
  void initState() {
    super.initState();
    _came = _me.person;
    GlobeArt.whenLoaded(() {
      if (mounted) setState(() {});
    });
    _readVillage();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_still && !Platform.environment.containsKey('FLUTTER_TEST') && !_clock.isAnimating) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    _hop.dispose();
    _party.dispose();
    _fresh.dispose();
    super.dispose();
  }

  Future<void> _readVillage() async {
    final saved = await VillageSaveController().load();
    if (mounted && saved != null) setState(() => _standing = saved.decor);
  }

  Player get _me => ref.read(playersProvider).current;

  /// How you came in: the letter shirt gets this colour back.
  late final PersonLook _came;

  // [look] with [item] on, in its own colour. (What you wear already keeps the
  // colour you gave it.)
  static PersonLook _with(PersonLook look, ShopItem item) => switch (item.spot) {
        _ when _wears(look, item) => look,
        WearSpot.clothes => look.copyWith(clothes: item.part, clothesColor: item.tint),
        WearSpot.hat => look.copyWith(hat: item.part, hatColor: item.tint),
        WearSpot.glasses => look.copyWith(glasses: item.part),
        null => look,
      };

  static bool _wears(PersonLook look, ShopItem item) => switch (item.spot) {
        WearSpot.clothes => look.clothes == item.part,
        WearSpot.hat => look.hat == item.part,
        WearSpot.glasses => look.glasses == item.part,
        null => false,
      };

  // Whether [item] is what you have on (or the colour in use).
  bool _inUse(ShopItem item, PersonLook look, ShopData shop) => switch (item.kind) {
        ShopKind.wear => _wears(look, item),
        ShopKind.unlock => shop.tile == item.id,
        _ => false,
      };

  bool _owned(ShopItem item, ShopData shop) => item.id == kClassicTile || shop.owned.contains(item.id);

  int _inBox(ShopItem item, ShopData shop) => inTheBox(item.part, shop.heldOf(item.id), _standing);

  void _pick(ShopItem item) {
    playSfx(context, Sfx.tap);
    HapticFeedback.selectionClick();
    _fresh.value = 1;
    setState(() {
      _picked = item;
      _moves.dressed();
    });
    if (!_still) _hop.forward(from: 0);
  }

  Future<void> _wear(PersonLook look) async {
    await ref.read(playersProvider.notifier).update(_me.id, look: look.code);
    if (mounted) unawaited(ref.read(familyOnlineProvider.notifier).syncLook(look.code));
  }

  void _buy(ShopItem item) {
    final why = ref.read(shopProvider.notifier).buy(item, ref.read(portfolioProvider.notifier));
    if (why != null) return;
    playSfx(context, Sfx.reward);
    HapticFeedback.mediumImpact();
    _fresh.forward(from: 0);
    if (item.kind == ShopKind.wear) _wear(_with(_me.person, item));
    if (_still) return;
    setState(() => _moves.start(PersonMove.cheer));
    _hop.forward(from: 0);
    _party.forward(from: 0);
  }

  void _getCoins() {
    playSfx(context, Sfx.tap);
    openGoldScreen(context);
  }

  Future<void> _putOut(ShopItem item) async {
    await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => InfiniteEstateScreen(startOnPlanet: true, placeDecor: item.part)));
    if (mounted) await _readVillage();
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(portfolioProvider.select((p) => p.currency));
    final shop = ref.watch(shopProvider), canGet = ref.watch(goldOpenProvider);
    final look = ref.watch(playersProvider.select((p) => p.current.person));
    return WordlerScaffold(
      title: "Mr. W's Shop",
      actions: [
        Semantics(
          label: canGet ? 'You have $coins coins. Get more' : 'You have $coins coins',
          button: canGet,
          excludeSemantics: true,
          child: GestureDetector(
            key: const ValueKey('shop-coins'),
            onTap: canGet ? _getCoins : null,
            child: CoinPill(
              plus: canGet,
              number: TweenAnimationBuilder<double>(
                tween: Tween<double>(end: coins.toDouble()),
                duration: _still ? Duration.zero : const Duration(milliseconds: 700),
                curve: Curves.easeOut,
                builder: (_, v, __) => Text('${v.round()}',
                    textScaler: TextScaler.noScaling, style: WText.button.copyWith(color: WColors.ink)),
              ),
            ),
          ),
        ),
      ],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 8, child: _stage(look, shop)),
        _tabs(),
        Expanded(flex: 11, child: _shelves(look, shop, coins)),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 12),
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: _bottom(look, shop, coins)),
          ),
        ),
      ]),
    );
  }

  // ── The stage ────────────────────────────────────────────────────────────

  Widget _stage(PersonLook look, ShopData shop) => MakerStage(builder: (box) {
        final h = box.maxHeight, w = box.maxWidth, item = _picked;
        final Widget show;
        if (_shelf == _Shelf.village) {
          show = Positioned(
            left: w * .14,
            right: w * .14,
            top: h * .1,
            bottom: h * .1,
            child: _hopping(DecorPicture(item?.part ?? 'carousel', trueSize: true, horizon: .55), lift: h * .05),
          );
        } else if (_shelf == _Shelf.more) {
          show = Center(child: _hopping(_moreOnStage(item, shop, h), lift: h * .05));
        } else {
          final tall = math.min(h * .68, w * .6);
          final foot = PersonFigure.footFor(tall), size = PersonFigure.sizeFor(tall);
          final wearing = item == null ? look : _with(look, item);
          show = Positioned(
            left: w / 2 - foot.dx,
            top: h * .87 - foot.dy,
            width: size.width,
            height: size.height,
            child: _hopping(
              Semantics(
                label: item == null ? 'You' : 'You with ${item.name}',
                image: true,
                child: GestureDetector(
                  key: const ValueKey('shop-you'),
                  onTap: () {
                    playSfx(context, Sfx.tap);
                    setState(_moves.tapped);
                  },
                  child: PersonFigure(look: wearing, letter: _me.initial, height: tall, clock: _clock, cue: _moves.now),
                ),
              ),
              lift: tall * .07,
            ),
          );
        }
        final had = item == null ? null : _stageNote(item, shop);
        return Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(
              child: CustomPaint(painter: _shelf == _Shelf.village ? const _LawnPainter() : const StagePainter())),
          show,
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _party,
              builder: (_, child) => _party.value == 1
                  ? const SizedBox.shrink()
                  : Opacity(opacity: ((1 - _party.value) * 3).clamp(0.0, 1.0), child: child),
              child: Confetti(clock: _party, turns: 1),
            ),
          ),
          if (item != null)
            Positioned(
              left: 10,
              top: 10,
              right: 10,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(child: _tag(item.name)),
                if (had != null) ...[const SizedBox(width: 8), _tag(had, color: WColors.leafTint)],
              ]),
            ),
        ]);
      });

  String? _stageNote(ShopItem item, ShopData shop) => switch (item.kind) {
        ShopKind.decor when shop.heldOf(item.id) > 0 => 'You have ${shop.heldOf(item.id)}',
        ShopKind.stock => 'You have ${shop.heldOf(item.id)} of ${item.maxHeld}',
        _ => null,
      };

  Widget _hopping(Widget child, {required double lift}) => AnimatedBuilder(
        animation: _hop,
        builder: (_, child) {
          final t = _hop.value, squash = 1 + math.sin(t * math.pi * 2) * .035;
          return Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.translationValues(0, -math.sin(t * math.pi) * lift, 0)..scale(2 - squash, squash),
            child: child,
          );
        },
        child: child,
      );

  Widget _moreOnStage(ShopItem? item, ShopData shop, double h) {
    if (item?.kind == ShopKind.stock) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(item!.icon, size: h * .4, color: WColors.sky),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(item.blurb,
              textAlign: TextAlign.center,
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
              style: WText.bodyBold.copyWith(fontSize: 16)),
        ),
      ]);
    }
    final color = item?.color ?? ShopController.tileColorFor(shop.tile) ?? WColors.tile, side = math.min(58.0, h * .3);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (final (i, l) in 'HELLO'.split('').indexed)
        Transform.translate(
          offset: Offset(0, i.isOdd ? -8 : 0),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: SizedBox.square(dimension: side, child: LetterTile(letter: l, faceColor: color)),
          ),
        ),
    ]);
  }

  Widget _tag(String text, {Color color = WColors.card}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(WSize.radiusChip),
        ),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
            style: WText.buttonSmall.copyWith(color: WColors.ink)),
      );

  // ── The shelves ──────────────────────────────────────────────────────────

  Widget _tabs() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(children: [
          for (final s in _Shelf.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: s == _shelf,
                label: s.label,
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('shop-tab-${s.name}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (s == _shelf) return;
                    playSfx(context, Sfx.tap);
                    _fresh.value = 1;
                    setState(() {
                      _shelf = s;
                      _picked = null;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    height: 58,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: s == _shelf ? WColors.sun : WColors.card,
                      border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: wLip(WSize.lipSmall),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(s.icon, size: 24, color: WColors.ink),
                      const SizedBox(height: 2),
                      Text(s.label,
                          maxLines: 1,
                          textScaler: TextScaler.noScaling,
                          style: WText.label.copyWith(color: WColors.ink)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );

  Widget _shelves(PersonLook look, ShopData shop, int coins) {
    final items = [
      if (_shelf == _Shelf.more) _classic,
      ..._shelf.items.where((i) => i.kind != ShopKind.stock),
      ..._shelf.items.where((i) => i.kind == ShopKind.stock),
    ];
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final across = math.max(3, (box.maxWidth / 150).floor());
      final wide = (box.maxWidth - 2 * WSize.screenPadding - gap * (across - 1)) / across;
      return ListView(
        key: ValueKey(_shelf),
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 12, WSize.screenPadding, 12),
        children: [
          Wrap(spacing: gap, runSpacing: 12, children: [
            for (final item in items) SizedBox(width: wide, child: _tile(item, look, shop, coins, wide)),
          ]),
        ],
      );
    });
  }

  Widget _tile(ShopItem item, PersonLook look, ShopData shop, int coins, double wide) {
    final picked = _picked?.id == item.id, owned = _owned(item, shop), using = _inUse(item, look, shop);
    final note = using
        ? (item.kind == ShopKind.wear ? 'Wearing' : 'In use')
        : owned
            ? 'Yours'
            : null;
    return Semantics(
      button: true,
      selected: picked,
      label: '${item.name}, ${note ?? '${item.cost} coins'}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('shop-${item.id}'),
        onTap: () => _pick(item),
        child: Container(
          decoration: BoxDecoration(
            color: picked ? WColors.sun : WColors.card,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(16),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Column(children: [
            SizedBox(height: wide * .82, width: wide, child: _picture(item, look, wide)),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
              child: SizedBox(
                  height: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4).scale(20),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(item.name, maxLines: 1, style: WText.bodyBold.copyWith(fontSize: 15)),
                  )),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 7),
              child: SizedBox(
                  height: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4).scale(22),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      note == null
                          ? const GoldCoin(size: 20)
                          : const Icon(Icons.check_circle, size: 20, color: WColors.grass),
                      const SizedBox(width: 4),
                      Text(note ?? '${item.cost}', style: WText.buttonSmall.copyWith(color: WColors.ink)),
                    ]),
                  )),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _picture(ShopItem item, PersonLook look, double wide) => switch (item.kind) {
        ShopKind.wear => ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
            child: OverflowBox(
              minWidth: 0,
              minHeight: 0,
              maxHeight: wide,
              alignment: Alignment.bottomCenter,
              child: PersonFace(
                // (Glasses under a big hat are hard to see.)
                look: _with(item.spot == WearSpot.glasses ? look.copyWith(hat: 'none') : look, item),
                letter: _me.initial,
                size: item.spot == WearSpot.clothes ? wide * .9 : wide * .92,
                crop: item.spot == WearSpot.clothes ? PersonCrop.body : PersonCrop.face,
              ),
            ),
          ),
        ShopKind.decor =>
          ClipRect(child: Padding(padding: const EdgeInsets.fromLTRB(8, 8, 8, 2), child: DecorPicture(item.part))),
        ShopKind.unlock => Center(
            child: SizedBox.square(
                dimension: wide * .5, child: LetterTile(letter: 'A', faceColor: item.color ?? WColors.tile))),
        ShopKind.stock => Center(child: Icon(item.icon, size: wide * .5, color: WColors.sky)),
      };

  // ── The one big button ───────────────────────────────────────────────────

  // Where the button stands, when there is nothing to press.
  Widget _say(String text, {String? more, IconData? icon}) => Container(
        constraints: const BoxConstraints(minHeight: 56),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 26, color: WColors.grass), const SizedBox(width: 6)],
            Flexible(child: Text(text, textAlign: TextAlign.center, style: WText.heading.copyWith(fontSize: 20))),
          ]),
          if (more != null) Text(more, textAlign: TextAlign.center, style: WText.body.copyWith(fontSize: 16)),
        ]),
      );

  Widget _bottom(PersonLook look, ShopData shop, int coins) {
    final item = _picked;
    if (item == null) {
      return _say(switch (_shelf) {
        _Shelf.clothes || _Shelf.hats => 'Tap one to try it on',
        _ => 'Tap one to see it',
      });
    }
    if (_fresh.value < 1) return _say("It's yours!", icon: Icons.check_circle);
    final shopping = ref.read(shopProvider.notifier);
    Widget button(String label, VoidCallback? onPressed,
            {IconData? icon, Widget? leading, ChunkyKind kind = ChunkyKind.primary, Key? key}) =>
        ChunkyButton(
            key: key,
            label: label,
            icon: icon,
            leading: leading,
            kind: kind,
            size: ChunkySize.big,
            expand: true,
            onPressed: onPressed);

    if (_inUse(item, look, shop)) {
      return switch (item.spot) {
        null => _say('You are using these', icon: Icons.check_circle),
        final spot => button('Take it off', () {
            playSfx(context, Sfx.tap);
            _wear(switch (spot) {
              WearSpot.clothes => look.copyWith(clothes: 'tile', clothesColor: _came.clothesColor),
              WearSpot.hat => look.copyWith(hat: 'none'),
              WearSpot.glasses => look.copyWith(glasses: 'none'),
            });
            setState(() => _picked = null);
          }, kind: ChunkyKind.secondary, key: const ValueKey('shop-off')),
      };
    }
    if (_owned(item, shop)) {
      return item.kind == ShopKind.wear
          ? button('Wear it', () {
              playSfx(context, Sfx.magic);
              _wear(_with(look, item));
            }, icon: Icons.checkroom, key: const ValueKey('shop-use'))
          : button('Use these', () {
              playSfx(context, Sfx.clack);
              shopping.equipTile(item.id);
            }, icon: Icons.check_rounded, key: const ValueKey('shop-use'));
    }
    // One waits in your box: it goes out before you buy the next.
    if (item.kind == ShopKind.decor && _inBox(item, shop) > 0) {
      return button('Put it in your village', () => _putOut(item),
          icon: Icons.yard_rounded, key: const ValueKey('shop-place'));
    }
    final short = item.cost - coins, held = shop.heldOf(item.id);
    if (held + item.grant > item.maxHeld) return _say('You have enough of these', icon: Icons.check_circle);
    if (short > 0) {
      final say = _say('$short more coins to go', more: 'Words, the Daily and games earn coins.');
      if (!ref.watch(goldOpenProvider)) return say;
      return Row(children: [
        Expanded(child: say),
        const SizedBox(width: 10),
        ChunkyButton(
            key: const ValueKey('shop-get-coins'),
            label: 'Get coins',
            kind: ChunkyKind.secondary,
            onPressed: _getCoins),
      ]);
    }
    return button(
      '${held > 0 ? 'Get another' : 'Get it'} for ${item.cost}',
      () => _buy(item),
      leading: const GoldCoin(size: 28),
      key: const ValueKey('shop-buy'),
    );
  }
}

/// A sunny lawn for the village things.
class _LawnPainter extends CustomPainter {
  const _LawnPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF9ED8F5), Color(0xFFE3F4FB)]).createShader(Offset.zero & size));
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .1, h * .86), width: w * 1.1, height: h * .8),
        Paint()..color = WColors.hillFar);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .95, h * .9), width: w * 1.1, height: h * .86),
        Paint()..color = WColors.hillMid);
    canvas.drawOval(
        Rect.fromCenter(center: Offset(w / 2, h * 1.08), width: w * 1.5, height: h * 1.0),
        Paint()
          ..shader = const RadialGradient(colors: [Color(0xFFA5DB6E), WColors.leaf])
              .createShader(Rect.fromCenter(center: Offset(w / 2, h * .8), width: w, height: h)));
  }

  @override
  bool shouldRepaint(_LawnPainter oldDelegate) => false;
}
