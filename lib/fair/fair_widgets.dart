import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dictionary/definition_service.dart';
import '../ui/chunky_button.dart';
import '../ui/tokens.dart';
import '../ui/wordler_dialog.dart';

/// The bar at the top of a Letter Fair game: Back, and the game's name.
class FairHeader extends StatelessWidget {
  const FairHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding, vertical: WSize.gap1),
        child: Row(children: [
          ChunkyIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => Navigator.of(context).pop()),
          Expanded(
            child: Text(title, textAlign: TextAlign.center, maxLines: 1, style: WText.heading.copyWith(fontSize: 26)),
          ),
          const SizedBox(width: 48),
        ]),
      );
}

/// [text] in a place always two lines tall, so nothing under it moves. More
/// than fits is drawn smaller, never cut.
class FitLines extends StatelessWidget {
  const FitLines(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(style.fontSize!) * (style.height ?? 1.25);
    // (A FittedBox can't hold nothing.)
    if (text.isEmpty) return SizedBox(height: line * 2 + 8);
    return SizedBox(
      height: line * 2 + 8,
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth),
              child: Text(text, style: style, textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small box saying what [word] means (tap a word in a game).
Future<void> showWordMeaning(BuildContext context, WidgetRef ref, String word) async {
  final meaning = await ref.read(definitionServiceProvider).getDefinition(word);
  if (!context.mounted) return;
  await showWordlerDialog<void>(
    context,
    title: word,
    bodyText: meaning ?? 'No meaning for this one yet.',
    actions: [WordlerDialogAction('Close', () {})],
  );
}
