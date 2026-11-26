import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'picture.dart';
import 'type.dart';

/// The kinds of button (.bt): f filled green for the main action, tn mint for the second one, gy
/// quiet gray, wh white on the gray ground (Cancel on a sheet), gd gold, pl plain green words, red
/// plain red words (Log out, Lost).
enum ArkaButtonKind { filled, tint, gray, white, gold, plain, red }

/// .bt: 50 high, radius 14, 16 semibold, an icon before the words if you give one. [small] is
/// .bt.sm (34 high, round, 14). [block] fills the width. A null [onPressed] draws it disabled (.dis).
/// The words stay on one line, as the boards draw them (white-space: nowrap), and are never cut: where
/// the room is short they get a little smaller instead.
class ArkaButton extends StatelessWidget {
  const ArkaButton(
    this.label, {
    super.key,
    this.icon,
    this.kind = ArkaButtonKind.filled,
    this.small = false,
    this.block = false,
    this.onPressed,
  });

  final String label;
  final IconData? icon;
  final ArkaButtonKind kind;
  final bool small;
  final bool block;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final plain = kind == ArkaButtonKind.plain || kind == ArkaButtonKind.red;
    final (Color bg, Color fg) = switch (kind) {
      ArkaButtonKind.filled => (ArkaColors.tint, Colors.white),
      ArkaButtonKind.tint => (ArkaColors.mint, ArkaColors.tintDark),
      ArkaButtonKind.gray => (ArkaColors.grayButton, ArkaColors.ink),
      ArkaButtonKind.white => (ArkaColors.card, ArkaColors.tint),
      ArkaButtonKind.gold => (ArkaColors.gold, ArkaColors.ink),
      ArkaButtonKind.plain => (Colors.transparent, ArkaColors.tint),
      ArkaButtonKind.red => (Colors.transparent, ArkaColors.late),
    };
    final background = enabled || plain ? bg : ArkaColors.grayButton;
    final foreground = enabled ? fg : ArkaColors.disabledText;
    final height = plain ? 44.0 : (small ? 34.0 : 50.0);
    final radius = BorderRadius.circular(small ? 17 : ArkaRadius.button);
    final style = (small ? ArkaType.buttonSmall : ArkaType.button).copyWith(color: foreground);
    // laid out at its own width, then made smaller only when the room is short: the words are never cut
    final content = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
        // the glyph on a filled button stays a line; on the other kinds it is the icon's picture. WhatsApp's own
        // icon goes on every WhatsApp button, filled too (25 Nov; the QuoteSend board)
        if (icon != null) ...[
          kind == ArkaButtonKind.filled && arkaPictureFor(icon) != 'whatsapp'
              ? Icon(icon, size: small ? 16 : 18, color: foreground)
              : ArkaGlyph(icon!, size: small ? 16 : 18, color: foreground, pictureSize: small ? 20 : 24, look: enabled ? ArkaPictureLook.normal : ArkaPictureLook.disabled),
          const SizedBox(width: 8),
        ],
        Text(label, style: style, maxLines: 1, softWrap: false),
      ]),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: background,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: Container(
            height: height,
            width: block ? double.infinity : null,
            padding: EdgeInsets.symmetric(horizontal: plain ? 4 : (small ? 14 : 18)),
            child: Center(widthFactor: 1, child: content),
          ),
        ),
      ),
    );
  }
}

/// The look of a round button (.cb): green, soft mint or gray.
enum ArkaRoundKind { filled, soft, gray }

/// .cb: a 40 px round button with one icon (Call on a row).
class ArkaRoundButton extends StatelessWidget {
  const ArkaRoundButton({super.key, required this.icon, required this.onPressed, this.kind = ArkaRoundKind.filled, this.label, this.size = 40});

  final IconData icon;
  final VoidCallback? onPressed;
  final ArkaRoundKind kind;

  /// For screen readers.
  final String? label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (kind) {
      ArkaRoundKind.filled => (ArkaColors.tint, Colors.white),
      ArkaRoundKind.soft => (ArkaColors.mint, ArkaColors.tintDark),
      ArkaRoundKind.gray => (ArkaColors.grayButton, ArkaColors.ink),
    };
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: bg,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: size,
            height: size,
            child: Center(
              child: kind == ArkaRoundKind.filled
                  ? Icon(icon, size: size * 0.45, color: fg)
                  : ArkaGlyph(icon, size: size * 0.45, color: fg, pictureSize: (size * 0.62).roundToDouble()),
            ),
          ),
        ),
      ),
    );
  }
}

/// .acts: buttons stacked 10 px apart, or side by side in [columns].
class ArkaActions extends StatelessWidget {
  const ArkaActions({super.key, required this.children, this.columns = 1, this.padding = EdgeInsets.zero});

  final List<Widget> children;
  final int columns;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) {
      return Padding(
        padding: padding,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[if (i > 0) const SizedBox(height: 10), children[i]],
        ]),
      );
    }
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var c = 0; c < columns; c++) {
        if (c > 0) cells.add(const SizedBox(width: 10));
        cells.add(Expanded(child: i + c < children.length ? children[i + c] : const SizedBox.shrink()));
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 10));
      rows.add(Row(children: cells));
    }
    return Padding(padding: padding, child: Column(children: rows));
  }
}

/// .qa: the row of four white squares with an icon and a word (Call, WhatsApp, Her page, Add a note).
class ArkaQuickActions extends StatelessWidget {
  const ArkaQuickActions({super.key, required this.children, this.columns = 4});

  final List<ArkaQuickAction> children;
  final int columns;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        for (var i = 0; i < columns; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
        ],
      ]),
    );
  }
}

/// One square of ArkaQuickActions: 66 high, an icon over a word, both in the tint. A null [onTap] draws it
/// disabled, as ArkaButton does (.dis): the icon and the word in the disabled gray, nothing to tap.
class ArkaQuickAction extends StatelessWidget {
  const ArkaQuickAction({super.key, required this.icon, required this.label, this.onTap, this.child});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Draws something other than [icon] (a painted mark).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final color = enabled ? ArkaColors.tint : ArkaColors.disabledText;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: ArkaColors.card,
        borderRadius: BorderRadius.circular(ArkaRadius.panel),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 66,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconTheme(
                data: IconThemeData(color: color, size: 21),
                child: child ?? ArkaGlyph(icon, size: 21, color: color, pictureSize: 30, look: enabled ? ArkaPictureLook.normal : ArkaPictureLook.disabled),
              ),
              const SizedBox(height: 6),
              Text(label, style: ArkaType.quickAction.copyWith(color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}
