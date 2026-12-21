import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/scheduler.dart';

import '../explore/island_map.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../letterra/planet.dart' show Band;
import '../village/block_homes.dart' show HomeKind;
import '../village/magic_word.dart' show whereToBuild;
import '../villagers/word_asks.dart';
import '../villagers/village_book.dart';
import '../villagers/villager_look.dart';
import 'homes_screens.dart';
import 'villagers_screens.dart' show VillagerHomes, VillagerHost;

// spec-35: the Villager Album. A little green where the villagers you have
// met wander about, today's wishes, and a sticker album of everybody on the
// planet: met ones are portraits, the rest are silhouettes that say where
// they are hiding.

class VillagerAlbumPage extends ConsumerWidget {
  const VillagerAlbumPage({super.key, required this.host});

  final VillagerHost host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = ref.watch(openAsksProvider);
    return ValueListenableBuilder<VillagerBook>(
      valueListenable: host.villagerBook,
      builder: (context, book, _) {
        final slots = host.islandMap.villagers;
        final met = [...book.villagers]..sort((a, b) => a.id.compareTo(b.id));
        final wishes = [for (final v in met) if (v.wish != null || asks.containsKey(v.id)) v];
        return WordlerScaffold(
          title: 'Villagers',
          actions: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE8A3),
                border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('${book.count} of ${slots.length}', style: WText.buttonSmall),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(WSize.screenPadding, 4, WSize.screenPadding, WSize.screenPadding),
            children: [
              VillagerGreen(key: const ValueKey('album-green'), villagers: met, onOpen: host.openVillagerCard),
              if (host case final VillagerHomes homes) ...[
                const SizedBox(height: WSize.gap3),
                ChunkyCard(
                  key: const ValueKey('album-homes'),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => HomesPage(reached: homes.homesSoFar))),
                  child: Row(children: [
                    const SizedBox(
                        width: 52, height: 52, child: HomePicture(kind: HomeKind.cottage, band: Band.sunnyShore)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Villager homes', style: WText.button),
                        Text('${homes.homesSoFar.where((n) => n > 0).length} of ${HomeKind.values.length} kinds grown',
                            style: WText.label),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: WColors.ink),
                  ]),
                ),
              ],
              if (wishes.isNotEmpty) ...[
                const SizedBox(height: WSize.gap3),
                Text(asks.isEmpty ? 'WISHES TODAY' : 'TODAY', style: WText.label.copyWith(letterSpacing: 1.1)),
                const SizedBox(height: WSize.gap2),
                for (final v in wishes) _WishLine(villager: v, ask: asks[v.id], onTap: () => host.openVillagerCard(v.id)),
              ],
              const SizedBox(height: WSize.gap3),
              Text('ALBUM', style: WText.label.copyWith(letterSpacing: 1.1)),
              const SizedBox(height: WSize.gap2),
              LayoutBuilder(builder: (context, c) {
                const gap = 8.0;
                final w = (c.maxWidth - gap * 2) / 3;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final s in slots)
                      SizedBox(
                        width: w,
                        child: _slot(book, s),
                      ),
                  ],
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _slot(VillagerBook book, SpecialTile s) {
    final v = book.byId(s.id);
    if (v != null) return _MetCard(villager: v, onTap: () => host.openVillagerCard(v.id));
    return _HiddenCard(slot: s, hint: _hint(host.islandMap, s));
  }

  static String _hint(IslandMap map, SpecialTile s) => 'Somewhere ${whereToBuild(map.bandAtIndex(s.cell))}';
}

String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _WishLine extends StatelessWidget {
  const _WishLine({required this.villager, this.ask, required this.onTap});

  /// The building where they wait for a hand, instead of their wish.
  final String? ask;
  final Villager villager;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = villager;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ChunkyCard(
        key: ValueKey('wish-${v.id}'),
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            VillagerFace(id: v.id, name: v.name, size: 38, happy: v.bestFriend),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.name, style: WText.button),
                  Text(ask != null ? 'Waiting at the $ask' : '"${_capitalize(v.wish!.describe())}."', style: WText.body.copyWith(fontSize: 15)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: WColors.ink),
          ],
        ),
      ),
    );
  }
}

class _MetCard extends StatelessWidget {
  const _MetCard({required this.villager, required this.onTap});
  final Villager villager;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = villager;
    return Semantics(
      button: true,
      label: '${v.name}, ${v.hearts} of 5 hearts${v.bestFriend ? ', best friend' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        key: ValueKey('album-${v.id}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
          decoration: BoxDecoration(
            color: v.bestFriend ? const Color(0xFFFFE0EA) : WColors.card,
            border: Border.all(color: v.bestFriend ? const Color(0xFFF2B01E) : WColors.ink, width: v.bestFriend ? WSize.outline + 1 : WSize.outlineSmall),
            borderRadius: BorderRadius.circular(WSize.radiusCard),
            boxShadow: wLip(WSize.lipSmall),
          ),
          child: Column(
            children: [
              VillagerFace(id: v.id, name: v.name, size: 64, happy: v.bestFriend),
              const SizedBox(height: 4),
              Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: WText.button.copyWith(fontSize: 16)),
              const SizedBox(height: 2),
              Hearts(filled: v.hearts, size: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _HiddenCard extends StatelessWidget {
  const _HiddenCard({required this.slot, required this.hint});
  final SpecialTile slot;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Not met yet. $hint.',
      excludeSemantics: true,
      child: Container(
        key: ValueKey('hidden-${slot.id}'),
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        decoration: BoxDecoration(
          color: const Color(0xFFEFE6D2),
          border: Border.all(color: WColors.muted, width: WSize.outlineSmall),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
        ),
        child: Column(
          children: [
            ColorFiltered(
              colorFilter: const ColorFilter.mode(Color(0xFFB9AE96), BlendMode.srcIn),
              child: VillagerFace(id: slot.id, name: '?', size: 64),
            ),
            const SizedBox(height: 4),
            Text('?', style: WText.button.copyWith(color: WColors.muted)),
            const SizedBox(height: 2),
            Text(hint, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: WText.label.copyWith(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

// ── The Green ────────────────────────────────────────────────────────────────

class _Stroller {
  _Stroller(this.villager, this.rng, this.x, this.lane) : target = x;
  final Villager villager;
  final math.Random rng;
  double x; // 0..1 across the lawn
  double target;
  final int lane; // 0 back .. 2 front
  double wait = 0;
  double phase = 0;
  double facing = 1;
  bool get walking => (target - x).abs() > 0.004;
}

/// The little lawn: villagers you have met stroll about. Tap one for their
/// card. Still with Reduce motion.
class VillagerGreen extends StatefulWidget {
  const VillagerGreen({super.key, required this.villagers, required this.onOpen});

  final List<Villager> villagers;
  final void Function(String id) onOpen;

  @override
  State<VillagerGreen> createState() => _VillagerGreenState();
}

class _VillagerGreenState extends State<VillagerGreen> with SingleTickerProviderStateMixin {
  static const _maxOnGreen = 8;
  static const _height = 180.0;
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  List<_Stroller> _walkers = [];
  final _repaint = ValueNotifier<int>(0);

  List<Villager> _chosen() {
    final all = [...widget.villagers]..sort((a, b) {
        if (a.bestFriend != b.bestFriend) return a.bestFriend ? -1 : 1;
        return a.id.compareTo(b.id);
      });
    return all.take(_maxOnGreen).toList();
  }

  void _rebuild() {
    final chosen = _chosen();
    final old = {for (final w in _walkers) w.villager.id: w};
    _walkers = [
      for (var i = 0; i < chosen.length; i++)
        (old[chosen[i].id] ?? _Stroller(chosen[i], math.Random(chosen[i].id.hashCode), (i + 0.5) / chosen.length, i % 3))
    ];
    _repaint.value++;
  }

  @override
  void initState() {
    super.initState();
    _rebuild();
  }

  @override
  void didUpdateWidget(VillagerGreen old) {
    super.didUpdateWidget(old);
    _rebuild();
    _syncTicker();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final run = _walkers.isNotEmpty && !(MediaQuery.maybeOf(context)?.disableAnimations ?? false) && !_testing;
    if (run == _ticker.isActive) return;
    _last = null;
    run ? _ticker.start() : _ticker.stop();
  }

  // Tests pump with pumpAndSettle, which a forever-running ticker would block.
  bool get _testing => Platform.environment.containsKey('FLUTTER_TEST');

  void _tick(Duration now) {
    final dt = _last == null ? 0.0 : ((now - _last!).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    for (final w in _walkers) {
      if (w.walking) {
        final dir = w.target > w.x ? 1.0 : -1.0;
        w.facing = dir;
        w.x += dir * 0.07 * dt;
        w.phase += dt * 1.7;
        if ((w.target - w.x).abs() <= 0.004) {
          w.x = w.target;
          w.phase = 0;
          w.wait = 0.8 + w.rng.nextDouble() * 2.5;
        }
      } else {
        w.wait -= dt;
        if (w.wait <= 0) w.target = 0.06 + w.rng.nextDouble() * 0.88;
      }
    }
    _repaint.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _onTap(Offset at, Size size) {
    _Stroller? best;
    var bestD = 34.0;
    for (final w in _walkers) {
      final spot = Offset(w.x * size.width, _footY(w.lane, size.height));
      final d = (at - (spot - const Offset(0, 24))).distance;
      if (d < bestD) {
        bestD = d;
        best = w;
      }
    }
    if (best != null) widget.onOpen(best.villager.id);
  }

  static double _footY(int lane, double h) => h * (0.62 + 0.14 * lane);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(WSize.radiusCard),
      child: Container(
        height: _height,
        decoration: BoxDecoration(
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
        ),
        child: LayoutBuilder(builder: (context, c) {
          final size = Size(c.maxWidth, c.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _onTap(d.localPosition, size),
            child: Stack(
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(painter: _GreenPainter(_walkers, _repaint)),
                ),
                if (_walkers.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Nobody lives here yet. Spell a word over a faint outline to bring someone home.',
                        textAlign: TextAlign.center,
                        style: WText.bodyBold,
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _GreenPainter extends CustomPainter {
  _GreenPainter(this.walkers, Listenable repaint) : super(repaint: repaint);
  final List<_Stroller> walkers;

  @override
  void paint(Canvas canvas, Size size) {
    // Sky, far hills, the lawn, a path.
    final sky = Rect.fromLTWH(0, 0, size.width, size.height);
    canvas.drawRect(
      sky,
      Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFBFE6F5), Color(0xFFE9F6E0)]).createShader(sky),
    );
    final hills = Path()
      ..moveTo(0, size.height * 0.5)
      ..quadraticBezierTo(size.width * 0.25, size.height * 0.28, size.width * 0.5, size.height * 0.48)
      ..quadraticBezierTo(size.width * 0.78, size.height * 0.64, size.width, size.height * 0.4)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF9FD27A));
    final lawn = Path()
      ..moveTo(0, size.height * 0.58)
      ..quadraticBezierTo(size.width * 0.5, size.height * 0.5, size.width, size.height * 0.58)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(lawn, Paint()..color = const Color(0xFFB8E08A));
    final path = Path()
      ..moveTo(size.width * 0.38, size.height)
      ..quadraticBezierTo(size.width * 0.5, size.height * 0.78, size.width * 0.62, size.height * 0.6)
      ..lineTo(size.width * 0.68, size.height * 0.6)
      ..quadraticBezierTo(size.width * 0.62, size.height * 0.8, size.width * 0.7, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFF2D9A0));
    // Flowers, always in the same places.
    final rng = math.Random(7);
    for (var i = 0; i < 16; i++) {
      final p = Offset(rng.nextDouble() * size.width, size.height * (0.62 + rng.nextDouble() * 0.36));
      canvas.drawCircle(p, 2.6, Paint()..color = [const Color(0xFFFFFFFF), const Color(0xFFFFD36B), const Color(0xFFF59BB6)][i % 3]);
    }
    // A tree on the left, drawn behind everyone.
    final tx = size.width * 0.08;
    final ty = size.height * 0.6;
    canvas.drawRect(Rect.fromLTWH(tx - 4, ty - 24, 8, 26), Paint()..color = const Color(0xFF8A5A3A));
    canvas.drawCircle(Offset(tx, ty - 34), 18, Paint()..color = const Color(0xFF6DB65B));
    canvas.drawCircle(Offset(tx, ty - 34), 18, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = WColors.ink);

    final ordered = [...walkers]..sort((a, b) => a.lane.compareTo(b.lane));
    for (final w in ordered) {
      paintVillager(
        canvas,
        Offset(w.x * size.width, _VillagerGreenState._footY(w.lane, size.height)),
        VillagerLook.of(w.villager.id),
        walk: w.walking ? w.phase : 0,
        facing: w.facing,
        best: w.villager.bestFriend,
      );
    }
  }

  @override
  bool shouldRepaint(_GreenPainter old) => old.walkers != walkers;
}
