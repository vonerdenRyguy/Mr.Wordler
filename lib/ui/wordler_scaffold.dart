import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'chunky_button.dart';
import 'tokens.dart';
import 'wallpaper.dart';

/// A paper-background screen with the app's top bar (64px: a back button
/// and a Lilita One title) instead of a Material AppBar. No color band, so
/// the paper runs all the way to the top.
class WordlerScaffold extends StatelessWidget {
  const WordlerScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.showBack = true,
    this.plain = false,
    this.behind,
  });

  final String title;
  final Widget body;
  final List<Widget> actions;
  final bool showBack;

  /// Plain paper, no wallpaper (the Tug of Words screens, spec-25).
  final bool plain;

  /// A picture behind the page, in place of the wallpaper.
  final Widget? behind;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: wordlerOverlayStyle,
      child: Scaffold(
        backgroundColor: WColors.paper,
        // The quiet pattern wallpaper on every list page (spec-14).
        body: _paper(
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 64,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: WSize.screenPadding),
                    child: Row(
                      children: [
                        if (showBack) ...[
                          ChunkyIconButton(
                            icon: Icons.arrow_back,
                            tooltip: 'Back',
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                          const SizedBox(width: WSize.gap3),
                        ],
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(title, maxLines: 1, style: WText.heading.copyWith(fontSize: 28)),
                            ),
                          ),
                        ),
                        ...actions,
                      ],
                    ),
                  ),
                ),
                Expanded(child: body),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _paper(Widget child) {
    if (behind case final picture?) return Stack(fit: StackFit.expand, children: [picture, child]);
    return plain ? child : Wallpaper(kind: WallpaperKind.pattern, child: child);
  }
}
