import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/grid_board_widget.dart';
import 'chunky_button.dart';
import 'tokens.dart';
import 'wordler_dialog.dart';

// The Daily's layout: a top bar (Leave, Clue, the clock or level pill, Give
// up), the theme strip, the wood-framed board, the soil rack with every
// letter in view, and one line of help. The round checks itself, so there is
// no Check button. Must sit inside the round's own grid ProviderScope.

/// The mode-colored pill in the top bar: a label and a big value.
class GamePill extends StatelessWidget {
  const GamePill({super.key, required this.label, required this.value, required this.color, this.alert = false});

  final String label;
  final String value;
  final Color color;
  // Last 30 seconds of a countdown: brick fill, white text.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final text = alert ? WColors.white : WColors.ink;
    return Container(
      height: WSize.tapTarget - WSize.lip,
      margin: const EdgeInsets.only(bottom: WSize.lip),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: alert ? WColors.brick : color,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(WSize.radiusButton),
        boxShadow: wLip(WSize.lip),
      ),
      child: Semantics(
        label: '$label $value',
        liveRegion: false,
        excludeSemantics: true,
        // On a crowded bar (small phone, big text) the label word is
        // dropped and the value shrinks to fit, rather than overflowing.
        child: LayoutBuilder(builder: (context, constraints) {
          final showLabel = label.isNotEmpty && constraints.maxWidth >= 120;
          return Row(
            children: [
              if (showLabel) ...[
                Text(label, style: WText.bodyBold.copyWith(fontSize: 15, color: text)),
                const SizedBox(width: WSize.gap2),
              ],
              Expanded(
                child: Align(
                  alignment: showLabel ? Alignment.centerRight : Alignment.center,
                  child:
                      FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: WText.number.copyWith(color: text))),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class GameLayout extends StatelessWidget {
  const GameLayout({
    super.key,
    required this.onLeave,
    required this.pill,
    required this.clue,
    required this.header,
    required this.footer,
    this.giveUp,
    this.rackColumns = 8,
    int? shortRackColumns,
    this.rackWidthFactor = 1.0,
    this.rackKey,
  }) : shortRackColumns = shortRackColumns ?? rackColumns;

  final VoidCallback onLeave;
  final Widget pill;
  // The Clue button, at the left of the top bar.
  final Widget clue;
  // The theme strip, between the top bar and the board.
  final Widget header;
  // One line under the rack: help, what's wrong, or a Finish button.
  final Widget footer;
  final VoidCallback? giveUp;
  // Rack slots per row, and how much of the screen width the rack takes
  // (smaller word levels have fewer, bigger tiles).
  final int rackColumns;
  // On a short phone: more slots per row, so the board keeps its size.
  final int shortRackColumns;
  final double rackWidthFactor;
  // Where the letters are, for the first Daily's walkthrough.
  final Key? rackKey;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    // What's left between the phone's own bars.
    final short = screen.height - MediaQuery.paddingOf(context).vertical < screen.width * 2;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: WColors.paper,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(WSize.gamePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(builder: (context, constraints) {
                  final barWidth = constraints.maxWidth;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ChunkyIconButton(icon: Icons.close, tooltip: 'Leave round', onPressed: onLeave),
                      const SizedBox(width: WSize.gap2),
                      ConstrainedBox(constraints: BoxConstraints(maxWidth: barWidth * 0.28), child: clue),
                      const SizedBox(width: WSize.gap2),
                      Expanded(child: pill),
                      if (giveUp != null) ...[
                        const SizedBox(width: WSize.gap2),
                        // Shrinks a little on a very small phone with big
                        // text instead of pushing the bar off screen.
                        ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: barWidth * 0.3),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: ChunkyButton(
                                label: 'Give up', kind: ChunkyKind.danger, size: ChunkySize.small, onPressed: giveUp),
                          ),
                        ),
                      ],
                    ],
                  );
                }),
                const SizedBox(height: WSize.gap2),
                header,
                const SizedBox(height: WSize.gap2),
                const Expanded(child: Center(child: _WoodFramedBoard())),
                const SizedBox(height: WSize.gap3),
                Center(
                  child: FractionallySizedBox(
                    widthFactor: rackWidthFactor,
                    child: _SoilRack(key: rackKey, columns: short ? shortRackColumns : rackColumns),
                  ),
                ),
                const SizedBox(height: WSize.gap2),
                footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WoodFramedBoard extends StatelessWidget {
  const _WoodFramedBoard();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        margin: const EdgeInsets.only(bottom: WSize.lipHero),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: WColors.wood,
          border: Border.all(color: WColors.ink, width: WSize.outline),
          borderRadius: BorderRadius.circular(16),
          boxShadow: wLip(WSize.lipHero),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: const ColoredBox(
            color: WColors.boardBed,
            child: GridBoardView(cellGap: 2),
          ),
        ),
      ),
    );
  }
}

class _SoilRack extends StatelessWidget {
  const _SoilRack({super.key, required this.columns});

  final int columns;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: WColors.soil,
        border: Border.all(color: WColors.ink, width: WSize.outline),
        borderRadius: BorderRadius.circular(18),
      ),
      // 3px per side = 6px gaps between slots.
      child: GridRackView(
          crossAxisCount: columns, childAspectRatio: 1.0, bordered: false, cellPadding: 3, centerLastRow: true),
    );
  }
}

/// The Daily's Clue button, in the top bar: a lightbulb, "Clue", and a
/// small line saying how many are left. Null [onPressed] = faded, disabled.
class ClueButton extends StatelessWidget {
  const ClueButton({super.key, required this.status, required this.onPressed});

  final String status;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled ? WColors.ink : WColors.muted;
    return Semantics(
      button: true,
      enabled: enabled,
      label: 'Clue, $status',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onPressed,
        child: Opacity(
          opacity: enabled ? 1 : 0.55,
          child: Container(
            margin: EdgeInsets.only(bottom: enabled ? WSize.lip : 0, top: enabled ? 0 : WSize.lip),
            height: WSize.tapTarget - WSize.lip,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: enabled ? WColors.card : WColors.boardCell,
              border: Border.all(color: color, width: WSize.outline),
              borderRadius: BorderRadius.circular(WSize.radiusButton),
              boxShadow: enabled ? wLip(WSize.lip) : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lightbulb, color: color),
                  const SizedBox(width: 4),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Clue', style: WText.button.copyWith(fontSize: 18, color: color)),
                      Text(status, style: WText.button.copyWith(fontSize: 14, color: color)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Leave confirm for a 10x10 round, used by both the Leave button and
/// the system back gesture. [onLeave] stops the round's timer; the screen
/// is then popped back to Home.
Future<void> confirmLeaveRound(
  BuildContext context, {
  String title = 'Leave this round?',
  required String body,
  required VoidCallback onLeave,
}) {
  return showWordlerDialog<void>(
    context,
    title: title,
    bodyText: body,
    actions: [
      WordlerDialogAction('Keep playing', () {}),
      WordlerDialogAction('Leave', () {
        onLeave();
        Navigator.of(context).pop();
      }, kind: ChunkyKind.danger),
    ],
  );
}
