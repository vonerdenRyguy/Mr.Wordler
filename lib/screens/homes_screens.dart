import 'package:flutter/material.dart';

import 'villager_figure.dart';
import '../game/letter_tile.dart';
import '../letterra/home_house.dart';
import '../letterra/planet.dart';
import '../lore/lore_data.dart' show kHomesLore;
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../ui/wordler_scaffold.dart';
import '../village/block_homes.dart';
import '../village/magic_word.dart' show whereToBuild;

// Villager homes: the card of one home, and the page with every kind.

/// Someone who lives in a home.
typedef Resident = ({String id, String name, bool best, int? harbor});

/// "Pip", "Pip and Moss", "Pip, Moss and Fern".
String nameList(List<String> names) => names.length < 2
    ? names.join()
    : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

/// The letters in each kind's sample picture (real words, across and down).
const kSampleHomes = {
  HomeKind.cottage: ['TO', 'ON'],
  HomeKind.longhouse: ['TAB', 'ONE'],
  HomeKind.manor: ['VAN', 'ARE', 'NET'],
  HomeKind.greatHall: ['HATS', 'AREA', 'TENT'],
  HomeKind.palace: ['CARE', 'AREA', 'REAR', 'EARS'],
};

/// A home's picture in [band]'s style, its walls made of [rows] (a sample block
/// without them). [shadow]: not grown yet, a grey shape.
class HomePicture extends StatelessWidget {
  const HomePicture({super.key, required this.kind, required this.band, this.rows, this.tile, this.shadow = false});

  final HomeKind kind;
  final Band band;
  final List<String>? rows;

  /// The Shop colour of the tiles (null: the usual clay).
  final Color? tile;
  final bool shadow;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.infinite,
        painter: HomeHousePainter(
          rows: rows ?? kSampleHomes[kind]!,
          band: band,
          tile: tile,
          silhouette: shadow ? const Color(0xFFB9AE96) : null,
        ),
      );
}

/// A block of letters as small tiles.
class BlockTiles extends StatelessWidget {
  const BlockTiles({super.key, required this.rows, this.tile = 34});

  final List<String> rows;
  final double tile;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'A block of letters: ${rows.join(', ')}',
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final row in rows)
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final l in row.split(''))
                    Padding(
                      padding: const EdgeInsets.all(1.5),
                      child: SizedBox(width: tile, height: tile, child: LetterTile(letter: l)),
                    ),
                ]),
            ],
          ),
        ),
      );
}

/// What a tap on a home shows: the house with its own letters in its walls, its
/// name, who lives there and how it can grow.
class HomeCard extends StatelessWidget {
  const HomeCard({
    super.key,
    required this.home,
    required this.name,
    required this.rows,
    required this.residents,
    this.tile,
    this.onBuild,
    this.onAllHomes,
    this.onResident,
  });

  final BlockHome home;
  final String name;
  final List<String> rows;
  final List<Resident> residents;

  /// The Shop colour its letters wear (null: the usual clay).
  final Color? tile;

  /// Null when only looking (another player's village).
  final VoidCallback? onBuild;
  final VoidCallback? onAllHomes;
  final ValueChanged<String>? onResident;

  @override
  Widget build(BuildContext context) {
    final kind = home.kind;
    final room = kind.room - residents.length;
    final grow = nextHomeLine(kind);
    return Column(
      key: const ValueKey('home-card'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 148,
              height: 148,
              decoration: BoxDecoration(
                color: WColors.skyTint,
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Semantics(
                label: 'A timber house made of letters: ${rows.join(', ')}',
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: HomePicture(kind: kind, band: home.band, rows: rows, tile: tile),
                ),
              ),
            ),
            const SizedBox(width: WSize.gap3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(name, style: WText.heading)),
                  const SizedBox(height: 4),
                  Text('Grown ${whereToBuild(home.band)} from a ${kind.size} block', style: WText.label),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Close',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, color: WColors.ink),
            ),
          ],
        ),
        const SizedBox(height: WSize.gap3),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: WColors.paper,
            border: Border.all(color: WColors.ink, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                residents.isEmpty
                    ? 'The lamps are lit. Nobody lives here yet.'
                    : '${nameList([for (final r in residents) r.name])} '
                        '${residents.length == 1 ? 'lives' : 'live'} here.',
                style: WText.bodyBold,
              ),
              if (residents.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final r in residents)
                    GestureDetector(
                      onTap: onResident == null ? null : () => onResident!(r.id),
                      child: VillagerFace(id: r.id, name: r.name, size: 60, happy: r.best, harbor: r.harbor),
                    ),
                ]),
              ],
              const SizedBox(height: 6),
              Text(
                [
                  if (room > 0) 'Room for $room more.' else 'Every bed is taken.',
                  '+${kind.wishBonus} ${kind.wishBonus == 1 ? 'coin' : 'coins'} when a wish comes true here.',
                ].join(' '),
                style: WText.label,
              ),
            ],
          ),
        ),
        if (grow != null && onBuild != null) ...[
          const SizedBox(height: WSize.gap2),
          Text(grow, style: WText.body.copyWith(fontSize: 16)),
        ],
        if (onBuild != null || onAllHomes != null) ...[
          const SizedBox(height: WSize.gap3),
          Row(children: [
            if (onAllHomes != null)
              Expanded(
                child: ChunkyButton(
                    label: 'All homes', kind: ChunkyKind.secondary, expand: true, onPressed: onAllHomes),
              ),
            if (onAllHomes != null && onBuild != null) const SizedBox(width: WSize.gap3),
            if (onBuild != null)
              Expanded(child: ChunkyButton(label: 'Build here', expand: true, onPressed: onBuild)),
          ]),
        ],
      ],
    );
  }
}

/// Every kind of home, smallest first: the ones this village has grown, and
/// grey shapes for the rest.
class HomesPage extends StatelessWidget {
  const HomesPage({super.key, required this.reached, this.band = Band.sunnyShore});

  /// For each kind, how many homes at least that good there have been.
  final List<int> reached;

  /// Whose style the pictures wear.
  final Band band;

  @override
  Widget build(BuildContext context) {
    return WordlerScaffold(
      title: 'Villager homes',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(WSize.screenPadding, WSize.gap2, WSize.screenPadding, 32),
        children: [
          const Text(kHomesLore, style: WText.body),
          const SizedBox(height: WSize.gap3),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: WColors.sunTint,
              border: Border.all(color: WColors.ink, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusCard),
            ),
            child: const Row(children: [
              BlockTiles(rows: ['TO', 'ON'], tile: 36),
              SizedBox(width: 14),
              Expanded(
                child: Text('Fill a square of letters with real words, across and down.', style: WText.bodyBold),
              ),
            ]),
          ),
          const SizedBox(height: WSize.gap3),
          for (final k in HomeKind.values) ...[
            _KindRow(kind: k, band: band, grown: k.index < reached.length && reached[k.index] > 0),
            const SizedBox(height: WSize.gap2),
          ],
          Text('Each region builds its homes in its own style.', style: WText.label, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _KindRow extends StatelessWidget {
  const _KindRow({required this.kind, required this.band, required this.grown});

  final HomeKind kind;
  final Band band;
  final bool grown;

  @override
  Widget build(BuildContext context) => Semantics(
        key: ValueKey('home-kind-${kind.name}'),
        label: '${kind.title}, ${kind.size} block, room for ${kind.room} villagers${grown ? '' : ', not grown yet'}',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: grown ? WColors.card : const Color(0xFFEFE6D2),
            border: Border.all(color: grown ? WColors.ink : WColors.muted, width: WSize.outlineSmall),
            borderRadius: BorderRadius.circular(WSize.radiusCard),
          ),
          child: Row(children: [
            SizedBox(width: 104, height: 104, child: HomePicture(kind: kind, band: band, shadow: !grown)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kind.title, style: WText.heading.copyWith(fontSize: 22)),
                  const SizedBox(height: 2),
                  Text('${kind.size} block${kind == HomeKind.palace ? ', or bigger' : ''}', style: WText.bodyBold.copyWith(fontSize: 16)),
                  const SizedBox(height: 2),
                  Text('Room for ${kind.room} · +${kind.coins} coins', style: WText.label),
                ],
              ),
            ),
          ]),
        ),
      );
}

/// A square of the spot marked for a house villagers asked for.
class HousePlotMark extends StatelessWidget {
  const HousePlotMark({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Semantics(
          label: 'Put a letter here for the new house',
          child: Container(
            margin: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: const Color(0xD9FFE27A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE08A1E), width: 3),
            ),
            child: const FittedBox(
              child: Padding(padding: EdgeInsets.all(5), child: Icon(Icons.cottage_rounded, color: Color(0xFFC46F0C))),
            ),
          ),
        ),
      );
}

/// Drawn over a home's letters in Words: a warm edge round the block, and a
/// little house on its corner.
class HomeEdge extends StatelessWidget {
  const HomeEdge({super.key, required this.top, required this.right, required this.bottom, required this.left});

  final bool top, right, bottom, left;

  @override
  Widget build(BuildContext context) {
    BorderSide side(bool on) =>
        on ? const BorderSide(color: Color(0xFFE08A1E), width: 3) : BorderSide.none;
    return IgnorePointer(
      child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: side(top), right: side(right), bottom: side(bottom), left: side(left)),
          ),
        ),
        if (top && right)
          Align(
            alignment: Alignment.topRight,
            child: Container(
              width: 16,
              height: 16,
              decoration: const BoxDecoration(
                color: Color(0xFFE08A1E),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(7)),
              ),
              child: const Icon(Icons.cottage_rounded, size: 13, color: WColors.white),
            ),
          ),
      ]),
    );
  }
}
