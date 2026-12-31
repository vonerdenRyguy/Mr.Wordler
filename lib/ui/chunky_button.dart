import 'package:flutter/material.dart';

import '../sound/sound_service.dart';
import 'tokens.dart';

/// Every chunky button gives a soft tap sound (spec-12) before it acts.
void _tapThen(BuildContext context, VoidCallback action) {
  playSfx(context, Sfx.tap);
  action();
}

enum ChunkyKind { primary, secondary, danger, mode }

enum ChunkySize { big, normal, small }

/// The app's one button: ink outline, rounded, with a solid bottom lip
/// that squashes when pressed so it looks pushed in.
class ChunkyButton extends StatelessWidget {
  const ChunkyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = ChunkyKind.primary,
    this.modeColor,
    this.icon,
    this.leading,
    this.size = ChunkySize.normal,
    this.trailing,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final ChunkyKind kind;
  // Fill for ChunkyKind.mode.
  final Color? modeColor;
  final IconData? icon;
  // A small picture in the icon's place (a gold coin).
  final Widget? leading;
  final ChunkySize size;
  // Optional extra widget after the label (e.g. a cost chip).
  final Widget? trailing;
  // Fill the available width.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final Color fill;
    final Color text;
    Color lipColor = WColors.ink;
    switch (kind) {
      case ChunkyKind.primary:
        fill = WColors.grass;
        text = WColors.white;
        lipColor = WColors.grassLip;
      case ChunkyKind.secondary:
        fill = WColors.card;
        text = WColors.ink;
      case ChunkyKind.danger:
        fill = WColors.brick;
        text = WColors.white;
      case ChunkyKind.mode:
        fill = modeColor ?? WColors.tile;
        text = WColors.ink;
    }
    final style = switch (size) {
      ChunkySize.big => WText.buttonBig,
      ChunkySize.normal => WText.button,
      ChunkySize.small => WText.buttonSmall,
    };
    final minHeight = switch (size) {
      ChunkySize.big => 56.0,
      ChunkySize.normal => WSize.tapTarget,
      ChunkySize.small => WSize.chipHeight,
    };
    final textColor = enabled ? text : WColors.muted;

    return _Press(
      label: label,
      onPressed: onPressed,
      builder: (pressed) => Padding(
        // Reserve the lip's space so pressing doesn't shift the layout.
        padding: const EdgeInsets.only(bottom: WSize.lip),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          transform: Matrix4.translationValues(0, pressed ? 3 : 0, 0),
          constraints: BoxConstraints(minHeight: minHeight - WSize.lip),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: enabled ? fill : WColors.boardCell,
            border: Border.all(color: enabled ? WColors.ink : WColors.muted, width: WSize.outline),
            borderRadius: BorderRadius.circular(WSize.radiusButton),
            boxShadow: enabled ? wLip(pressed ? 1 : WSize.lip, color: lipColor) : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null || icon != null) ...[
                leading ?? Icon(icon, color: textColor, size: style.fontSize! + 4),
                const SizedBox(width: WSize.gap2),
              ],
              Flexible(
                child: Text(
                  label,
                  style: style.copyWith(color: textColor),
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: WSize.gap2),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What every chunky button shares: it can be pressed, says its [label] to a
/// screen reader, taps softly and bounces. [builder] draws it, up or pressed
/// down. A null [onPressed] switches it off.
class _Press extends StatefulWidget {
  const _Press({required this.label, required this.onPressed, required this.builder});

  final String label;
  final VoidCallback? onPressed;
  final Widget Function(bool pressed) builder;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null, pressed = enabled && _down;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _set(true) : null,
        onTapUp: enabled ? (_) => _set(false) : null,
        onTapCancel: enabled ? () => _set(false) : null,
        onTap: enabled ? () => _tapThen(context, widget.onPressed!) : null,
        child: _Bounce(pressed: pressed, child: widget.builder(pressed)),
      ),
    );
  }
}

/// A quick squash while pressed and a little springy bounce back on
/// release (spec-12). Reduce motion: no squash, the lip still moves.
class _Bounce extends StatelessWidget {
  const _Bounce({required this.pressed, required this.child});

  final bool pressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduce) return child;
    return AnimatedScale(
      scale: pressed ? 0.95 : 1.0,
      duration: Duration(milliseconds: pressed ? 70 : 260),
      curve: pressed ? Curves.easeOut : Curves.elasticOut,
      child: child,
    );
  }
}

/// A 48x48 secondary-style icon button. The tooltip doubles as its
/// screen-reader label.
class ChunkyIconButton extends StatelessWidget {
  const ChunkyIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.fill = WColors.card,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color fill;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: _Press(
        label: tooltip,
        onPressed: onPressed,
        builder: (pressed) => SizedBox(
          width: WSize.tapTarget,
          height: WSize.tapTarget,
          child: Align(
            alignment: Alignment.topCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              transform: Matrix4.translationValues(0, pressed ? 2 : 0, 0),
              width: WSize.tapTarget,
              height: WSize.tapTarget - WSize.lipSmall,
              decoration: BoxDecoration(
                color: fill,
                border: Border.all(color: WColors.ink, width: WSize.outline),
                borderRadius: BorderRadius.circular(14),
                boxShadow: wLip(pressed ? 1 : WSize.lipSmall),
              ),
              child: Icon(icon, color: WColors.ink, size: 24),
            ),
          ),
        ),
      ),
    );
  }
}
