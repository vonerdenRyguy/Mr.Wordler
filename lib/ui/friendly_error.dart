import 'package:flutter/material.dart';

import 'tokens.dart';

/// What shows where a part of a page broke, instead of Flutter's grey box.
/// It leans on nothing around it, as that may be what broke.
class FriendlyError extends StatelessWidget {
  const FriendlyError({super.key});

  @override
  Widget build(BuildContext context) => const Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: WColors.paper,
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(WSize.gap3),
              child: Text(
                'Oops, something slipped here.\nGo back and try again.',
                textAlign: TextAlign.center,
                style: WText.body,
              ),
            ),
          ),
        ),
      );
}
