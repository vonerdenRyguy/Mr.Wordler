import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/grid_board_widget.dart';
import '../game/grid_game_state.dart';
import '../game/grid_providers.dart';
import '../game/tile_location.dart';
import 'tokens.dart';

/// The letter bag, open above the rack (Ryan, 2026-12-25). Its letters are
/// used just like rack letters: drag one onto the board, or tap it and then a
/// square. Dropped on a rack letter, the two trade places.
class LetterBagTray extends ConsumerWidget {
  const LetterBagTray({super.key, required this.theme});

  final GridTheme theme;

  static const _columns = 7, _gap = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(gridGameControllerProvider.select((s) => s.bag.length));
    return Container(
      key: const ValueKey('bag-tray'),
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      decoration: const BoxDecoration(
        color: WColors.soilDeep,
        border: Border(top: BorderSide(color: WColors.ink, width: WSize.outline)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            count == 0 ? 'Your bag is empty. Gifts and your Well fill it.' : 'Your bag: use these like any letter',
            style: WText.label.copyWith(color: WColors.white),
            textAlign: TextAlign.center,
          ),
          if (count > 0) ...[
            const SizedBox(height: 4),
            LayoutBuilder(builder: (context, box) {
              final side = math.min(60.0, (box.maxWidth / _columns).floorToDouble());
              return ConstrainedBox(
                // Three rows hold a full bag; an older, fuller one scrolls.
                constraints: BoxConstraints(maxHeight: side * 3),
                child: SingleChildScrollView(
                  physics: count > kBagSize ? null : const NeverScrollableScrollPhysics(),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < count; i++)
                        SizedBox.square(
                          dimension: side,
                          child: Padding(
                            padding: const EdgeInsets.all(_gap),
                            child: GridTileWidget(
                              key: ValueKey('bag-letter-$i'),
                              location: TileLocation(TileZone.bag, i),
                              isBoardStyle: false,
                              theme: theme,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}
