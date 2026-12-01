import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'icons.dart';
import 'picture.dart';
import 'type.dart';

/// The colours of an icon tile (.it.gn .bl .or .rd .yl .gr .tl .pu .pk .ind, and .soft): one colour
/// per kind of thing, so a list reads at a glance. Green for calls, blue for visits, orange for a
/// hand-over, teal for WhatsApp, yellow for money, red for a problem, gray for later, purple for a
/// document; soft (mint) for a place or anything calm.
enum ArkaTileColor {
  green(ArkaColors.tileGreen, Colors.white),
  blue(ArkaColors.tileBlue, Colors.white),
  orange(ArkaColors.tileOrange, Colors.white),
  red(ArkaColors.tileRed, Colors.white),
  yellow(ArkaColors.tileYellow, Colors.white),
  gray(ArkaColors.tileGray, Colors.white),
  teal(ArkaColors.tileTeal, Colors.white),
  purple(ArkaColors.tilePurple, Colors.white),
  pink(ArkaColors.tilePink, Colors.white),
  indigo(ArkaColors.tileIndigo, Colors.white),
  soft(ArkaColors.mint, ArkaColors.tintDark),
  // the soft status tiles the app uses on Home and My Day (a late task, a waiting one)
  softGold(ArkaColors.goldSoft, ArkaColors.goldInk),
  softRed(ArkaColors.lateBg, ArkaColors.late),
  softBlue(ArkaColors.outBg, ArkaColors.out),
  softOrange(ArkaColors.custBg, ArkaColors.cust),
  softGray(ArkaColors.waitBg, ArkaColors.wait),
  softGreen(ArkaColors.okBg, ArkaColors.ok);

  const ArkaTileColor(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// .it: a 32 px rounded tile with a white icon on one of the design's colours. [large] is .it.lg (38).
/// [child] draws something other than an Icon (the stage 5 panel, for example).
class ArkaTile extends StatelessWidget {
  const ArkaTile({super.key, this.icon, this.child, this.color = ArkaTileColor.soft, this.large = false, this.background, this.foreground})
      : assert(icon != null || child != null, 'an icon or a child');

  final IconData? icon;
  final Widget? child;
  final ArkaTileColor color;
  final bool large;

  /// Override the enum's colours when a screen has a reason (rare).
  final Color? background;
  final Color? foreground;

  @override
  Widget build(BuildContext context) {
    final size = large ? 38.0 : 32.0;
    final fg = foreground ?? color.foreground;
    // since 25 Nov (R34) an icon that has a 3D picture is drawn as the picture alone, with no coloured square
    final picture = child == null && !ArkaLineIcons.of(context) ? arkaPictureFor(icon) : null;
    if (picture != null) return SizedBox(width: size, height: size, child: Center(child: ArkaPicture(picture, size: size)));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: background ?? color.background,
        borderRadius: BorderRadius.circular(large ? ArkaRadius.tileLarge : ArkaRadius.tile),
      ),
      alignment: Alignment.center,
      child: IconTheme(
        data: IconThemeData(color: fg, size: large ? 20 : 17),
        child: child ?? Icon(icon, size: large ? 20 : 17, color: fg),
      ),
    );
  }
}

/// Where the separator between cells starts: .g (16), .g.ii after an icon tile (62), .g.ia after an
/// avatar (70).
enum ArkaInset {
  none(16),
  icon(62),
  avatar(70);

  const ArkaInset(this.left);

  final double left;
}

/// .g: a white rounded group of cells with a thin line between them, 16 px from the page's edge.
class ArkaGroup extends StatelessWidget {
  const ArkaGroup({super.key, required this.children, this.inset = ArkaInset.icon, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final List<Widget> children;
  final ArkaInset inset;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card), border: Border.all(color: ArkaColors.sep)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++)
          if (i == 0)
            children[i]
          else
            Stack(children: [
              children[i],
              Positioned(top: 0, left: inset.left, right: 0, height: 1, child: const ColoredBox(color: ArkaColors.sep)),
            ]),
      ]),
    );
  }
}

/// .chv: the gray chevron on the right of a cell that opens something.
class ArkaChevron extends StatelessWidget {
  const ArkaChevron({super.key, this.color = ArkaColors.chevron});

  final Color color;

  @override
  Widget build(BuildContext context) => Icon(ArkaIcons.chevron, size: 18, color: color);
}

/// .c: one row of a group: a tile or avatar on the left, a title with a line under it, and on the
/// right a value, a tag, a button or the chevron. Padding 12 16, at least 60 high (54 when [dense],
/// which also makes the title 15 px as on Home).
class ArkaCell extends StatelessWidget {
  const ArkaCell({
    super.key,
    this.leading,
    required this.title,
    this.titleStyle,
    this.subtitle,
    this.subtitleStyle,
    this.subtitleWidget,
    this.value,
    this.strongValue = false,
    this.trailing,
    this.chevron = false,
    this.onTap,
    this.dense = false,
    this.minHeight,
    this.color = ArkaColors.card,
  });

  final Widget? leading;
  final String title;
  final TextStyle? titleStyle;
  final String? subtitle;

  /// ArkaType.subRed and friends for a line in a status colour.
  final TextStyle? subtitleStyle;

  /// Instead of [subtitle]: dots, tags, anything.
  final Widget? subtitleWidget;

  /// .v: words on the right, ink2 (or ink 600 with [strongValue]).
  final String? value;
  final bool strongValue;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;
  final bool dense;
  final double? minHeight;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final title0 = titleStyle ?? (dense ? ArkaType.titleSmall : ArkaType.title);
    return Material(
      color: color,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight ?? (dense ? 54 : 60)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              if (leading != null) ...[leading!, const SizedBox(width: 14)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: title0),
                  if (subtitleWidget != null) Padding(padding: const EdgeInsets.only(top: 2), child: subtitleWidget),
                  if (subtitleWidget == null && subtitle != null)
                    Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: subtitleStyle ?? ArkaType.sub)),
                ]),
              ),
              if (value != null) ...[
                const SizedBox(width: 14),
                // at most about half the row: a long value wraps there rather than pushing the row over the edge
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45),
                  child: Text(value!, style: strongValue ? ArkaType.valueStrong : ArkaType.value, textAlign: TextAlign.right),
                ),
              ],
              if (trailing != null) ...[const SizedBox(width: 14), trailing!],
              if (chevron) ...[const SizedBox(width: 14), const ArkaChevron()],
            ]),
          ),
        ),
      ),
    );
  }
}

/// .kv: a key and a value side by side inside a group (the Money block on a job).
class ArkaKeyValue extends StatelessWidget {
  const ArkaKeyValue({super.key, required this.label, required this.value, this.trailing});

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ArkaColors.card,
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        SizedBox(width: 104, child: Text(label, style: ArkaType.value)),
        const SizedBox(width: 12),
        Expanded(child: Text(value, style: ArkaType.valueStrong, textAlign: TextAlign.right)),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ]),
    );
  }
}
