import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/game/letter_tile.dart';
import 'package:namer_app/ui/chunky_button.dart';

/// What is wrong with the page as it stands: words cut short, words and
/// buttons lying over each other, and anything past the sides of the screen.
/// Only what can be seen counts (a list's own scrolled-away part doesn't).
List<String> overlaps(WidgetTester tester) {
  final screen = Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
  final things = <({String name, Rect at, Element e})>[];
  final out = <String>[];

  bool shown(Element e) {
    var ok = true;
    e.visitAncestorElements((a) {
      final w = a.widget;
      if (w is Offstage && w.offstage || w is Opacity && w.opacity == 0) ok = false;
      return ok;
    });
    final route = ModalRoute.of(e);
    return ok && (route?.isCurrent ?? true);
  }

  Rect? seen(Element e) {
    final box = e.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize || box.size.isEmpty) return null;
    var r = MatrixUtils.transformRect(box.getTransformTo(null), Offset.zero & box.size);
    e.visitAncestorElements((a) {
      final ro = a.renderObject;
      if (a.widget is Scrollable && ro is RenderBox && ro.attached) {
        r = r.intersect(MatrixUtils.transformRect(ro.getTransformTo(null), Offset.zero & ro.size));
      }
      return true;
    });
    return r.width < 1 || r.height < 1 ? null : r;
  }

  void add(Finder f, String Function(Widget) name) {
    for (final e in f.evaluate()) {
      if (!shown(e)) continue;
      final r = seen(e);
      if (r != null) things.add((name: name(e.widget), at: r, e: e));
    }
  }

  add(find.byType(Text), (w) => '"${(w as Text).data ?? ''}"');
  add(find.byType(ChunkyButton), (w) => 'button ${(w as ChunkyButton).label}');
  add(find.byType(ChunkyIconButton), (w) => 'button ${(w as ChunkyIconButton).tooltip}');
  add(find.byType(LetterTile), (w) => 'tile ${(w as LetterTile).letter}');

  for (final t in things) {
    if (t.at.left < screen.left - 0.5 || t.at.right > screen.right + 0.5) out.add('${t.name} runs off the side');
    final ro = t.e.renderObject;
    void check(RenderObject? o) {
      if (o is RenderParagraph) {
        if (o.didExceedMaxLines) out.add('${t.name} is cut short');
      } else {
        o?.visitChildren(check);
      }
    }

    if (t.e.widget is Text) check(ro);
  }

  bool inside(Element a, Element b) {
    var found = false;
    a.visitAncestorElements((x) {
      if (x == b) found = true;
      return !found;
    });
    return found;
  }

  for (var i = 0; i < things.length; i++) {
    for (var j = i + 1; j < things.length; j++) {
      final a = things[i], b = things[j];
      final both = a.at.deflate(1.5).intersect(b.at.deflate(1.5));
      if (both.width <= 0 || both.height <= 0) continue;
      if (inside(a.e, b.e) || inside(b.e, a.e)) continue;
      out.add('${a.name} lies over ${b.name}');
    }
  }
  for (final e in find.byType(Scrollable).evaluate()) {
    if (!shown(e)) continue;
    final more = ((e as StatefulElement).state as ScrollableState).position;
    if (more.hasContentDimensions && more.maxScrollExtent > 0.5) out.add('needs scrolling (${more.maxScrollExtent.round()} more)');
  }
  return out.toSet().toList();
}
