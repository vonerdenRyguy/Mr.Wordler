import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../letterra/light_words.dart';
import '../letterra/planet.dart';
import '../players/player_summary.dart';
import '../portfolio/portfolio_controller.dart';
import '../sound/sound_service.dart' show Sfx;
import '../ui/min_height_box.dart';
import '../ui/reward_moment.dart';
import '../online/family_online_controller.dart';
import '../online/family_online_models.dart';
import '../online/family_villages.dart';
import '../settings/settings_controller.dart' show settingsProvider;
import '../ui/chunky_button.dart';
import '../ui/chunky_card.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import 'family_word_online_screens.dart' show PlotScreen;
import 'helping_screens.dart' show CheerScreen, GiveLetterScreen;
import 'square_art.dart';

// spec-19: the family's side of one planet: the Family page with the way to
// the Great Lantern (Z194), the week's goal and its vote (Z195), and the
// Lantern itself (Y263 and Y265): who has lit their pane, how to light yours,
// and lighting one for someone away. "Go to my pane" and "Light it for ..."
// close the Lantern with the pane's square, for the village to show.

class LanternScreen extends ConsumerWidget {
  const LanternScreen({super.key, required this.mySlot, this.soloShone = false});

  /// Your harbor: where your pane faces.
  final int mySlot;

  /// On your own: whether your one pane has been lit.
  final bool soloShone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final level = ref.watch(settingsProvider.select((s) => s.wordLevel));
    final family = online.sharesPlanet ? online.family : null;
    final me = online.account?.uid;
    final planet = online.planet ?? const PlanetState();
    final now = DateTime.now();

    final panes = family == null
        ? [(uid: 'me', slot: mySlot, name: 'You', color: WColors.sun, word: null as String?, lit: soloShone)]
        : [
            for (final m in family.members)
              if (online.slots?[m.uid] case final slot?)
                (
                  uid: m.uid,
                  slot: slot,
                  name: m.uid == me ? 'You' : m.name,
                  color: familyPlayer(online, m.uid).color,
                  word: planet.panes[m.uid]?.word,
                  lit: planet.panes.containsKey(m.uid),
                ),
          ]..sort((a, b) => a.slot.compareTo(b.slot));
    final lit = panes.where((p) => p.lit).length;
    final shines = family == null ? soloShone : planet.lanternLit;
    final mine = panes.where((p) => p.uid == (family == null ? 'me' : me)).firstOrNull;
    final away = [
      if (family != null)
        for (final m in family.members)
          if (m.uid != me &&
              !planet.panes.containsKey(m.uid) &&
              online.slots?[m.uid] != null &&
              awayEnoughToLightFor(m.seenOn, m.playedDay, now))
            m,
    ];

    return WordlerScaffold(
      title: 'The Great Lantern',
      body: ListView(
        padding: const EdgeInsets.all(WSize.screenPadding),
        children: [
          Semantics(
            label: 'Panes lit: $lit of ${panes.length}',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 190,
                child: CustomPaint(
                  painter: LanternPainter([for (final p in panes) p.lit ? p.color : null], shines: shines),
                ),
              ),
            ),
          ),
          const SizedBox(height: WSize.gap2),
          Text('Panes lit: $lit of ${panes.length}', textAlign: TextAlign.center, style: WText.heading),
          const SizedBox(height: WSize.gap3),
          ChunkyCard(
            color: WColors.sunTint,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                shines
                    ? (mine?.lit ?? true ? 'The Lantern shines!' : 'The Lantern shines! Your pane is still dark.')
                    : (panes.length == 1 ? 'Your pane' : 'One pane for each of you'),
                style: WText.heading.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 4),
              Text(
                shines && (mine?.lit ?? true)
                    ? 'More of Letterra is coming.'
                    : 'Spell a word about light that touches your pane, from your side of the peak. '
                        '${panes.length == 1 ? 'Then the Lantern shines.' : 'When every pane glows, the Lantern shines.'}',
                style: WText.body,
              ),
              if (!(mine?.lit ?? true)) ...[
                const SizedBox(height: 4),
                Text('Light words: ${lightIdeas(level).join(', ')}...', style: WText.label.copyWith(color: WColors.ink)),
              ],
            ]),
          ),
          const SizedBox(height: WSize.gap3),
          for (final p in panes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: p.lit ? p.color : const Color(0xFF4A5568),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                  ),
                  child: p.lit ? const Icon(Icons.wb_sunny, size: 18, color: WColors.ink) : null,
                ),
                const SizedBox(width: WSize.gap3),
                Expanded(
                  child: Text(
                    p.lit
                        ? (p.word == null ? '${p.name}: lit' : '${p.name}: lit with ${p.word}')
                        : '${p.name}: still dark',
                    style: WText.bodyBold,
                  ),
                ),
              ]),
            ),
          for (final m in away) ...[
            const SizedBox(height: WSize.gap3),
            _LightFor(member: m, now: now, onGo: () => Navigator.of(context).pop(paneCell(online.slots![m.uid]!))),
          ],
          const SizedBox(height: WSize.gap4),
          if (mine != null && !mine.lit)
            ChunkyButton(
              label: 'Go to my pane',
              size: ChunkySize.big,
              expand: true,
              onPressed: () => Navigator.of(context).pop(paneCell(mine.slot)),
            )
          else
            ChunkyButton(label: 'Done', expand: true, onPressed: () => Navigator.of(context).pop()),
        ],
      ),
    );
  }
}

/// Someone away whose pane is still dark.
class _LightFor extends ConsumerWidget {
  const _LightFor({required this.member, required this.now, required this.onGo});

  final OnlineMember member;
  final DateTime now;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = [daysSince(member.seenOn, now), daysSince(member.playedDay, now)].whereType<int>();
    final away = days.isEmpty ? null : days.reduce(math.min);
    final name = member.name;
    return ChunkyCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text("$name's pane is still dark", style: WText.heading.copyWith(fontSize: 21)),
        const SizedBox(height: 4),
        Text(
          '${away == null ? "$name hasn't played in a while." : "$name hasn't played for $away days."} '
          'You can cheer them on, or light their pane for them with one more word about light.',
          style: WText.body,
        ),
        const SizedBox(height: WSize.gap2),
        Row(children: [
          Expanded(
            child: ChunkyButton(
              label: 'Cheer $name',
              kind: ChunkyKind.secondary,
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CheerScreen(uid: member.uid))),
            ),
          ),
          const SizedBox(width: WSize.gap2),
          Expanded(
            child: ChunkyButton(
              label: 'Give $name',
              kind: ChunkyKind.secondary,
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => GiveLetterScreen(uid: member.uid))),
            ),
          ),
        ]),
        const SizedBox(height: WSize.gap2),
        ChunkyButton(label: 'Light it for $name', expand: true, onPressed: onGo),
        const SizedBox(height: 4),
        Text('$name still shares the moment and the coins when the Lantern shines.', style: WText.label),
      ]),
    );
  }
}

/// The Lantern drawn with a pane for each person: [panes] are their colours,
/// null for a dark one.
class LanternPainter extends CustomPainter {
  LanternPainter(this.panes, {this.shines = false});

  final List<Color?> panes;
  final bool shines;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height, mid = size.width / 2;
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = WColors.ink;
    Paint fill(Color c) => Paint()..color = c;
    final lampWidth = math.min(size.width * 0.7, h * 0.95);
    final lamp = Rect.fromCenter(center: Offset(mid, h * 0.46), width: lampWidth, height: h * 0.46);
    if (shines || panes.any((p) => p != null)) {
      canvas.drawCircle(
        lamp.center,
        lampWidth * (shines ? 0.95 : 0.7),
        Paint()
          ..shader = RadialGradient(colors: [Color(shines ? 0xEEFFE08A : 0x88FFE08A), const Color(0x00FFE08A)])
              .createShader(Rect.fromCircle(center: lamp.center, radius: lampWidth * (shines ? 0.95 : 0.7))),
      );
    }
    final tower = Path()
      ..moveTo(mid - lampWidth * 0.22, lamp.bottom)
      ..lineTo(mid - lampWidth * 0.34, h - 2)
      ..lineTo(mid + lampWidth * 0.34, h - 2)
      ..lineTo(mid + lampWidth * 0.22, lamp.bottom)
      ..close();
    canvas.drawPath(tower, fill(WColors.card));
    canvas.drawPath(tower, ink);
    final n = math.max(1, panes.length);
    for (var i = 0; i < n; i++) {
      final pane = Rect.fromLTWH(lamp.left + i * lamp.width / n, lamp.top, lamp.width / n, lamp.height);
      canvas.drawRect(pane, fill((i < panes.length ? panes[i] : null) ?? const Color(0xFF4A5568)));
      canvas.drawRect(pane, ink);
    }
    final roof = Path()
      ..moveTo(lamp.left - 10, lamp.top)
      ..lineTo(mid, 4)
      ..lineTo(lamp.right + 10, lamp.top)
      ..close();
    canvas.drawPath(roof, fill(WColors.brick));
    canvas.drawPath(roof, ink);
  }

  @override
  bool shouldRepaint(LanternPainter oldDelegate) =>
      oldDelegate.shines != shines || oldDelegate.panes.join() != panes.join();
}

// ---- The Family page ------------------------------------------------------

/// The members reachable from [uid] along [roads], [uid] included.
Set<String> joinedWith(String uid, Iterable<Road> roads) {
  final out = {uid};
  var grew = true;
  while (grew) {
    grew = false;
    for (final road in roads) {
      if (out.contains(road.a) == out.contains(road.b)) continue;
      out
        ..add(road.a)
        ..add(road.b);
      grew = true;
    }
  }
  return out;
}

/// About how many squares lie between the nearest letters of two villages; null
/// when either has none.
int? squaresApart(Iterable<int> a, Iterable<int> b) {
  var best = double.infinity;
  for (final i in a) {
    for (final j in b) {
      final dr = i ~/ kPlanetBoard - j ~/ kPlanetBoard, dc = i % kPlanetBoard - j % kPlanetBoard;
      best = math.min(best, (dr * dr + dc * dc).toDouble());
    }
  }
  return best.isFinite ? math.sqrt(best).round() : null;
}

/// The Family page for an online family: everyone round the Great Lantern, the
/// roads between them, the clouds and this week's goal.
class FamilyPlanetPage extends ConsumerWidget {
  const FamilyPlanetPage({
    super.key,
    required this.streak,
    required this.familyWordAlert,
    required this.helpCount,
    required this.onFamilyWord,
    required this.onFromFamily,
    required this.onGoToPane,
  });

  final int streak;

  /// A red ! on the family word: you haven't played today and it isn't found.
  final bool familyWordAlert;

  /// New gifts, cheers and requests (the gift button's red number).
  final int helpCount;
  final VoidCallback onFamilyWord;
  final VoidCallback onFromFamily;

  /// The Lantern asked for a pane's square to be shown in the village.
  final ValueChanged<int> onGoToPane;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final family = online.family;
    final me = online.account?.uid;
    if (family == null || me == null) return const SizedBox.shrink();
    final pad = MediaQuery.paddingOf(context);
    final members = family.members;
    final together = [for (final m in members) joinedWith(m.uid, online.roads).length].reduce(math.max);
    final joinedCount = together < 2 ? 0 : math.min(together, members.length);
    Future<void> lantern() async {
      final cell = await Navigator.of(context)
          .push<int>(MaterialPageRoute<int>(builder: (_) => LanternScreen(mySlot: online.mySlot ?? 0)));
      if (cell != null) onGoToPane(cell);
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFBFE5F8), Color(0xFFA5D877), Color(0xFF8ACD52)],
          stops: [0, 0.3, 1],
        ),
      ),
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(WSize.screenPadding, pad.top + 4, WSize.screenPadding, pad.bottom + 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FamilyHeader(
                    name: family.name,
                    joined: 'Joined: $joinedCount of ${members.length} of us',
                    streak: streak,
                    alert: familyWordAlert,
                    helpCount: helpCount,
                    onFamilyWord: onFamilyWord,
                    onFromFamily: onFromFamily,
                  ),
                  Expanded(
                    child: Builder(
                      builder: (context) => MinHeightBox(
                        height: 180,
                        child: _FamilyRing(online: online, onLantern: lantern),
                      ),
                    ),
                  ),
                  _CloudsCard(online: online, onLantern: lantern),
                  const SizedBox(height: WSize.gap2),
                  _GoalCard(online: online),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A box floating on the page.
class _Float extends StatelessWidget {
  const _Float({required this.child, this.color = WColors.card, this.padding = const EdgeInsets.all(10)});

  final Widget child;
  final Color color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: WSize.lipSmall),
        padding: padding,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(WSize.radiusCard),
          boxShadow: wLip(WSize.lipSmall),
        ),
        child: child,
      );
}

/// The family's name and how many are joined, with the family word and gifts.
class _FamilyHeader extends StatelessWidget {
  const _FamilyHeader({
    required this.name,
    required this.joined,
    required this.streak,
    required this.alert,
    required this.helpCount,
    required this.onFamilyWord,
    required this.onFromFamily,
  });

  final String name;
  final String joined;
  final int streak;
  final bool alert;
  final int helpCount;
  final VoidCallback onFamilyWord;
  final VoidCallback onFromFamily;

  @override
  Widget build(BuildContext context) => _Float(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(name, maxLines: 1, style: WText.heading.copyWith(fontSize: 22)),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(joined, maxLines: 1, style: WText.label.copyWith(color: WColors.ink)),
              ),
              if (streak >= 2)
                Row(children: [
                  const Icon(Icons.local_fire_department, color: WColors.brick, size: 18),
                  Flexible(
                    child: Text('$streak days in a row', maxLines: 1, style: WText.label.copyWith(color: WColors.ink)),
                  ),
                ]),
            ]),
          ),
          const SizedBox(width: WSize.gap2),
          _Badged(
            badge: alert ? '!' : null,
            child: ChunkyIconButton(
                icon: Icons.key,
                tooltip: 'Family word${alert ? '. Not played yet today' : ''}',
                onPressed: onFamilyWord),
          ),
          const SizedBox(width: WSize.gap2),
          _Badged(
            badge: helpCount == 0 ? null : (helpCount > 9 ? '9+' : '$helpCount'),
            child: ChunkyIconButton(
                icon: Icons.card_giftcard,
                tooltip: 'From your family${helpCount > 0 ? ', $helpCount new' : ''}',
                onPressed: onFromFamily),
          ),
        ]),
      );
}

/// A button with a small red mark on its corner.
class _Badged extends StatelessWidget {
  const _Badged({required this.child, this.badge});

  final Widget child;
  final String? badge;

  @override
  Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
        child,
        if (badge != null)
          Positioned(
            right: -6,
            top: -8,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: WColors.brick,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: WColors.white, width: 2),
                  ),
                  child: Text(badge!,
                      textScaler: TextScaler.noScaling,
                      style: WText.buttonSmall.copyWith(color: WColors.white, fontSize: 14)),
                ),
              ),
            ),
          ),
      ]);
}

/// Everyone round the Lantern at their harbor, with the roads between them.
class _FamilyRing extends StatelessWidget {
  const _FamilyRing({required this.online, required this.onLantern});

  final FamilyOnlineState online;
  final VoidCallback onLantern;

  static bool _nextDoor(int a, int b) => (a - b) % kHarborSlots == 1 || (b - a) % kHarborSlots == 1;

  @override
  Widget build(BuildContext context) {
    final family = online.family!;
    final me = online.account!.uid;
    final slots = online.slots ?? const <String, int>{};
    final built = online.square?.built ?? const <BuiltThing>[];
    final planet = online.planet ?? const PlanetState();
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      final face = (math.min(w, h) * 0.17).clamp(30.0, 52.0);
      const labelHeight = 20.0;
      final center = Offset(w / 2, (h - labelHeight) / 2);
      final radius = math.max(20.0, math.min(w / 2 - 44, (h - labelHeight) / 2 - face / 2 - 2));
      final placed = [
        for (final m in family.members)
          if (slots[m.uid] case final slot?) (member: m, slot: slot),
      ];
      final spot = {
        for (final p in placed)
          p.member.uid: center + Offset(math.sin(slotAngle(p.slot)), math.cos(slotAngle(p.slot))) * radius,
      };
      final roads = [
        for (final road in online.roads)
          if (spot[road.a] case final a?)
            if (spot[road.b] case final b?) (a, b),
      ];
      final apart = [
        for (var i = 0; i < placed.length; i++)
          for (var j = i + 1; j < placed.length; j++)
            if (_nextDoor(placed[i].slot, placed[j].slot) &&
                !online.roads.any((r) => r.has(placed[i].member.uid) && r.has(placed[j].member.uid)))
              (spot[placed[i].member.uid]!, spot[placed[j].member.uid]!),
      ];
      final lampSize = radius * 0.9;
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: CustomPaint(painter: _RingPainter(center, radius, roads, apart))),
        // What the family built in the old Town Square, round the Lantern.
        for (var i = 0; i < math.min(6, built.length); i++)
          Positioned(
            left: center.dx + math.cos(math.pi * (1.05 + 0.18 * i)) * radius * 0.72 - face * 0.4,
            top: center.dy + math.sin(math.pi * (1.05 + 0.18 * i)) * radius * 0.72 - face * 0.5,
            child: Semantics(
              label: '${squareBuilding(built[built.length - 1 - i].id)?.name ?? 'A building'}, built by the family',
              child: SquareBuildingArt(id: built[built.length - 1 - i].id, size: face * 0.8),
            ),
          ),
        Positioned(
          left: center.dx - lampSize / 2,
          top: center.dy - lampSize / 2,
          width: lampSize,
          height: lampSize,
          child: Semantics(
            button: true,
            label: 'The Great Lantern',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onLantern,
              child: CustomPaint(
                painter: LanternPainter([
                  for (final p in placed)
                    planet.panes.containsKey(p.member.uid) ? familyPlayer(online, p.member.uid).color : null,
                ], shines: planet.lanternLit),
              ),
            ),
          ),
        ),
        for (final p in placed)
          Positioned(
            left: spot[p.member.uid]!.dx - 42,
            top: spot[p.member.uid]!.dy - face / 2,
            width: 84,
            child: Semantics(
              button: true,
              label: p.member.uid == me ? '${p.member.name} (you)' : p.member.name,
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => PlotScreen(uid: p.member.uid))),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  PlayerAvatar(player: familyPlayer(online, p.member.uid), size: face),
                  Container(
                    height: labelHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: WColors.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
                    ),
                    child: Text(p.member.uid == me ? 'Me' : p.member.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textScaler: TextScaler.noScaling,
                        style: WText.bodyBold.copyWith(fontSize: 14, height: 1.1)),
                  ),
                ]),
              ),
            ),
          ),
      ]);
    });
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.center, this.radius, this.roads, this.apart);

  final Offset center;
  final double radius;
  final List<(Offset, Offset)> roads;
  final List<(Offset, Offset)> apart;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(center, radius, Paint()..color = const Color(0xFFB9DF8F));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = WColors.ink,
    );
    canvas.drawCircle(center, radius * 0.5, Paint()..color = const Color(0xFFE9E4F2));
    // Bent a little outwards, like a path along the shore.
    Path bend((Offset, Offset) ends) {
      final mid = (ends.$1 + ends.$2) / 2;
      final out = mid + (mid - center) * 0.18;
      return Path()
        ..moveTo(ends.$1.dx, ends.$1.dy)
        ..quadraticBezierTo(out.dx, out.dy, ends.$2.dx, ends.$2.dy);
    }

    Paint line(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    for (final ends in apart) {
      for (final part in bend(ends).computeMetrics()) {
        for (var d = 0.0; d < part.length; d += 10) {
          canvas.drawPath(part.extractPath(d, d + 2), line(4, WColors.ink));
        }
      }
    }
    for (final ends in roads) {
      canvas.drawPath(bend(ends), line(11, const Color(0xFF8A6A45)));
      canvas.drawPath(bend(ends), line(7, const Color(0xFFF3DFAE)));
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.center != center ||
      oldDelegate.radius != radius ||
      oldDelegate.roads.length != roads.length ||
      oldDelegate.apart.length != apart.length;
}

/// Where the family stands on the way up: the clouds, then the Lantern.
class _CloudsCard extends StatelessWidget {
  const _CloudsCard({required this.online, required this.onLantern});

  final FamilyOnlineState online;
  final VoidCallback onLantern;

  @override
  Widget build(BuildContext context) {
    final family = online.family!;
    final me = online.account!.uid;
    final planet = online.planet ?? const PlanetState();
    if (planet.wallOpen) {
      final lit = family.members.where((m) => planet.panes.containsKey(m.uid)).length;
      return _Float(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(planet.lanternLit ? 'The Lantern shines!' : 'The clouds are open!',
                  style: WText.heading.copyWith(fontSize: 19)),
              Text(planet.lanternLit ? 'More of Letterra is coming.' : 'Panes lit: $lit of ${family.members.length}',
                  style: WText.body.copyWith(fontSize: 15)),
            ]),
          ),
          const SizedBox(width: WSize.gap2),
          ChunkyButton(label: 'Lantern', size: ChunkySize.small, onPressed: onLantern),
        ]),
      );
    }
    final mine = joinedWith(me, online.roads);
    final myLetters = online.lands[me]?.letters.keys ?? const <int>[];
    String? joined;
    ({int gap, String text})? apart;
    for (final m in family.members) {
      if (m.uid == me) continue;
      if (mine.contains(m.uid)) {
        joined ??= 'Me and ${m.name}: joined.';
        continue;
      }
      // The nearest one still to reach.
      final gap = squaresApart(myLetters, online.lands[m.uid]?.letters.keys ?? const <int>[]);
      final order = gap ?? 1 << 20;
      if (apart == null || order < apart.gap) {
        apart = (
          gap: order,
          text: gap == null ? 'Me and ${m.name}: not joined yet.' : 'Me and ${m.name}: about $gap squares apart.',
        );
      }
    }
    final lines = [if (joined != null) joined, if (apart != null) apart.text];
    return _Float(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('The clouds open when everyone is joined', style: WText.heading.copyWith(fontSize: 18)),
        if (lines.isNotEmpty) Text(lines.join(' '), style: WText.body.copyWith(fontSize: 15)),
        Text("Someone away for a week doesn't keep the clouds shut.",
            style: WText.label.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// This week's goal: the vote while it is open, then how far the family is.
class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.online});

  final FamilyOnlineState online;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFFFF3B0);
    final family = online.family!;
    final me = online.account!.uid;
    final week = online.week;
    if (week == null) {
      return const _Float(color: color, child: Text("This week's goal is on its way.", style: WText.body));
    }
    void vote() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const GoalVoteScreen()));
    final goal = week.goal;
    if (goal == null) {
      final voted = family.members.where((m) => week.picks.containsKey(m.uid)).length;
      return _Float(
        color: color,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text("Vote for this week's goal", style: WText.heading.copyWith(fontSize: 19)),
              Text('$voted of ${family.members.length} voted · +$kGoalCoins each',
                  style: WText.body.copyWith(fontSize: 15)),
            ]),
          ),
          const SizedBox(width: WSize.gap2),
          ChunkyButton(
              label: week.picks.containsKey(me) ? 'Change' : 'Vote', size: ChunkySize.small, onPressed: vote),
        ]),
      );
    }
    final total = math.min(week.total, week.target);
    final shares = [
      for (final m in family.members)
        if (week.progressOf(m.uid) > 0) '${m.uid == me ? 'Me' : m.name} ${week.progressOf(m.uid)}',
    ];
    final title = goalTitle(goal, week.target);
    return _Float(
      color: color,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Text('This week: ${title[0].toLowerCase()}${title.substring(1)}',
                style: WText.heading.copyWith(fontSize: 18)),
          ),
          const SizedBox(width: WSize.gap2),
          Text(week.done ? 'Done!' : '+$kGoalCoins each', style: WText.button.copyWith(color: WColors.ink)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: week.target == 0 ? 0 : total / week.target,
            minHeight: 12,
            color: WColors.grass,
            backgroundColor: WColors.boardCell,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          ['$total of ${week.target}', if (shares.isNotEmpty) shares.join(', ')].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: WText.label.copyWith(color: WColors.ink, fontWeight: FontWeight.w700),
        ),
      ]),
    );
  }
}

// ---- This week's vote -----------------------------------------------------

class GoalVoteScreen extends ConsumerWidget {
  const GoalVoteScreen({super.key});

  static const _icons = {
    GoalKind.fog: Icons.cloud_off,
    GoalKind.buildings: Icons.cottage,
    GoalKind.words: Icons.abc,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(familyOnlineProvider);
    final family = online.family;
    final me = online.account?.uid;
    final week = online.week;
    if (family == null || me == null || week == null) {
      return const WordlerScaffold(title: "This week's goal", body: Center(child: CircularProgressIndicator()));
    }
    final n = family.members.length;
    final decided = week.goal;
    return WordlerScaffold(
      title: "This week's goal",
      body: ListView(padding: const EdgeInsets.all(WSize.screenPadding), children: [
        Text(
          decided == null
              ? 'The whole family works on it together. Finish it and everyone gets $kGoalCoins coins.'
              : "It's decided: ${goalTitle(decided, week.target)}. Everyone's play counts.",
          style: WText.body.copyWith(fontSize: 17),
        ),
        const SizedBox(height: WSize.gap3),
        for (final kind in FamilyWeek.choices)
          if (decided == null || decided == kind)
            Padding(
              padding: const EdgeInsets.only(bottom: WSize.gap3),
              child: Semantics(
                button: decided == null,
                checked: week.picks[me] == kind,
                child: ChunkyCard(
                  color: week.picks[me] == kind ? WColors.sunTint : WColors.card,
                  onTap: decided != null
                      ? null
                      : () async {
                          HapticFeedback.selectionClick();
                          final ok = await ref.read(familyOnlineProvider.notifier).voteGoal(kind);
                          if (!ok && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                content: Text("Couldn't vote. Check the internet and try again.")));
                          }
                        },
                  child: Row(children: [
                    Icon(_icons[kind], size: 36, color: WColors.ink),
                    const SizedBox(width: WSize.gap3),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(goalTitle(kind, decided == null ? goalTarget(kind, n) : week.target),
                            style: WText.heading.copyWith(fontSize: 21)),
                        Text(goalNote(kind), style: WText.label),
                        if (week.votesFor(kind) > 0) ...[
                          const SizedBox(height: 4),
                          Wrap(spacing: 4, runSpacing: 4, children: [
                            for (final m in family.members)
                              if (week.picks[m.uid] == kind)
                                PlayerAvatar(player: familyPlayer(online, m.uid), size: 28),
                          ]),
                        ],
                      ]),
                    ),
                    if (week.picks[me] == kind) const Icon(Icons.check_circle, color: WColors.grass, size: 30),
                  ]),
                ),
              ),
            ),
        if (decided == null)
          const Text(
            'Voting closes when everyone has voted, or on Tuesday. A tie goes to the first pick.',
            textAlign: TextAlign.center,
            style: WText.label,
          ),
        const SizedBox(height: WSize.gap3),
        ChunkyButton(label: 'Done', expand: true, onPressed: () => Navigator.of(context).pop()),
      ]),
    );
  }
}

// ---- We built it! ---------------------------------------------------------

bool _celebrating = false;

/// When a Town Square building has been finished since this player last looked
/// (the free one as the square retires, spec-19): +15 coins each and the We
/// built it! moment. Safe to call often.
Future<void> celebrateSquare(WidgetRef ref, BuildContext context) async {
  if (_celebrating) return;
  _celebrating = true;
  try {
    final portfolio = ref.read(portfolioProvider.notifier);
    await portfolio.ready;
    final fresh = await ref.read(familyOnlineProvider.notifier).takeFinishedBuildings();
    if (fresh.isEmpty || !context.mounted) return;
    final coins = kSquareCoins * fresh.length;
    portfolio.addCurrency(coins);
    final family = ref.read(familyOnlineProvider).family;
    final name = squareBuilding(fresh.last.id)?.name ?? 'building';
    await showRewardMoment(
      context,
      title: 'We built it!',
      ribbon: 'Town Square',
      message: '${family?.name ?? 'Your family'} built a $name. +$kSquareCoins coins each! '
          'The Town Square buildings now stand around the Great Lantern.',
      coins: coins,
      buttonLabel: 'Hooray!',
      sound: Sfx.building,
      picture: SquareBuildingArt(id: fresh.last.id, size: 150),
    );
  } finally {
    _celebrating = false;
  }
}
