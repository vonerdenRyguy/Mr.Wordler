import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../portfolio/portfolio_controller.dart';
import '../settings/settings_controller.dart';
import '../sound/sound_service.dart';
import '../ui/chunky_button.dart';
import '../ui/pill_chip.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart';
import 'person_maker.dart' show StagePainter;
import 'villager_figure.dart';
import 'villagers_screens.dart' show VillagerHost;

/// Coins for a villager's new look, however much of it changes.
const kNewLookCoins = 15;

/// Dress one of your villagers (Ryan, 2026-12-26). Trying things on is free;
/// one price for keeping the new look.
class VillagerMaker extends ConsumerStatefulWidget {
  const VillagerMaker({super.key, required this.host, required this.villager});

  final VillagerHost host;
  final Villager villager;

  @override
  ConsumerState<VillagerMaker> createState() => _VillagerMakerState();
}

class _VillagerMakerState extends ConsumerState<VillagerMaker> with SingleTickerProviderStateMixin {
  late final VillagerLook _was = VillagerLook.of(widget.villager.id);
  late VillagerLook _look = _was;
  late final _clock = AnimationController(vsync: this, duration: Duration(seconds: kFigureClock.round()));

  bool get _changed => _look.key != _was.key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = ref.read(settingsProvider).reduceMotion || Platform.environment.containsKey('FLUTTER_TEST');
    if (!still && !_clock.isAnimating) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _wear(VillagerLook look) {
    playSfx(context, Sfx.tap);
    HapticFeedback.selectionClick();
    setState(() => _look = look);
  }

  void _surprise() {
    final r = math.Random();
    T one<T>(List<T> of) => of[r.nextInt(of.length)];
    _wear(_look.copyWith(
      hair: one(VillagerHair.values),
      hairColor: one(kVillagerHairColors),
      outfit: one(kVillagerOutfits),
      pants: one(kVillagerPants),
    ));
  }

  void _keep() {
    if (!ref.read(portfolioProvider.notifier).spendCurrency(kNewLookCoins)) return;
    playSfx(context, Sfx.reward);
    widget.host.dressVillager(widget.villager.id, _look.key);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.villager, coins = ref.watch(portfolioProvider.select((p) => p.currency));
    final short = kNewLookCoins - coins;
    return WordlerScaffold(
      title: '${v.name}\'s look',
      actions: [PillChip(icon: Icons.monetization_on, value: '$coins', tooltip: 'Your coins')],
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(flex: 7, child: _stage()),
        Expanded(
          flex: 11,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 4, WSize.screenPadding, 12),
            children: [
              _hairs(),
              if (_look.hair != VillagerHair.bald && _look.hair != VillagerHair.strawHat)
                _colors('Hair', kVillagerHairColors, _look.hairColor, (c) => _look.copyWith(hairColor: c)),
              _colors('Clothes', kVillagerOutfits, _look.outfit, (c) => _look.copyWith(outfit: c)),
              _colors('Trousers', kVillagerPants, _look.pants, (c) => _look.copyWith(pants: c)),
              _colors('Skin', kVillagerSkins, _look.skin, (c) => _look.copyWith(skin: c)),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 8, WSize.screenPadding, 12),
            child: ChunkyButton(
              key: const ValueKey('villager-look-keep'),
              label: !_changed
                  ? 'Pick something new'
                  : short > 0
                      ? '$short more ${short == 1 ? 'coin' : 'coins'} needed'
                      : 'Keep it for $kNewLookCoins coins',
              size: ChunkySize.big,
              expand: true,
              onPressed: _changed && short <= 0 ? _keep : null,
            ),
          ),
        ),
      ]),
    );
  }

  Widget _stage() => Padding(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 0, WSize.screenPadding, 10),
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: WColors.ink, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusHero),
            boxShadow: wLip(WSize.lip),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(WSize.radiusHero - WSize.outline),
            child: LayoutBuilder(builder: (context, box) {
              final h = box.maxHeight, tall = math.min(h * .68, 190.0);
              return Stack(children: [
                const Positioned.fill(child: CustomPaint(painter: StagePainter())),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: h * .125 - tall * .06,
                  child: Center(
                    child: Semantics(
                      label: '${widget.villager.name}, ${kVillagerHairNames[_look.hair]}',
                      image: true,
                      child: VillagerFigure(
                          id: widget.villager.id,
                          best: widget.villager.bestFriend,
                          height: tall,
                          clock: _clock,
                          look: _look),
                    ),
                  ),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: ChunkyIconButton(
                      key: const ValueKey('villager-look-surprise'),
                      icon: Icons.casino,
                      tooltip: 'Surprise me',
                      onPressed: _surprise),
                ),
              ]);
            }),
          ),
        ),
      );

  BoxDecoration _tile(bool on) => BoxDecoration(
        color: on ? WColors.sun : WColors.card,
        border: Border.all(color: WColors.ink, width: on ? WSize.outline : WSize.outlineSmall),
        borderRadius: BorderRadius.circular(16),
        boxShadow: wLip(WSize.lipSmall),
      );

  Widget _hairs() => LayoutBuilder(builder: (context, box) {
        const gap = 10.0;
        final side = (box.maxWidth - gap * 3) / 4;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final MapEntry(key: hair, value: name) in kVillagerHairNames.entries)
            Semantics(
              button: true,
              selected: hair == _look.hair,
              label: name,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('villager-hair-${hair.name}'),
                onTap: hair == _look.hair ? null : () => _wear(_look.copyWith(hair: hair)),
                child: Container(
                  width: side,
                  height: side,
                  decoration: _tile(hair == _look.hair),
                  // Head and shoulders.
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      maxHeight: side * 2,
                      maxWidth: side * 2,
                      child: VillagerFigure(id: 'v0', height: side * 1.5, look: _look.copyWith(hair: hair)),
                    ),
                  ),
                ),
              ),
            ),
        ]);
      });

  Widget _colors(String title, List<Color> of, Color now, VillagerLook Function(Color) wear) {
    // A child's own shade may be in between.
    final all = of.contains(now) ? of : [now, ...of];
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: WText.label),
        const SizedBox(height: 2),
        LayoutBuilder(builder: (context, box) {
          final across = math.max(5, math.min(all.length, (box.maxWidth / 52).floor())), wide = box.maxWidth / across;
          return Wrap(children: [
            for (final (i, c) in all.indexed)
              Semantics(
                button: true,
                selected: c == now,
                label: '$title color ${i + 1}',
                excludeSemantics: true,
                child: GestureDetector(
                  key: ValueKey('villager-$title-$i'),
                  behavior: HitTestBehavior.opaque,
                  onTap: c == now ? null : () => _wear(wear(c)),
                  child: SizedBox(
                    width: wide,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 42,
                        height: 42,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: c == now ? WColors.ink : Colors.transparent, width: WSize.outline),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c,
                            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]);
        }),
      ]),
    );
  }
}
