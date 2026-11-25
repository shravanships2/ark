import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'type.dart';

/// .card: a white rounded card with 16 px inside, 16 px from the page's edge, for anything that is
/// not a list of cells (the next visit on Home, a form).
class ArkaCard extends StatelessWidget {
  const ArkaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.symmetric(horizontal: 16),
    this.color = ArkaColors.card,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets margin;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      width: double.infinity,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(ArkaRadius.card), border: Border.all(color: ArkaColors.sep)),
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? body
          : Material(color: Colors.transparent, child: InkWell(onTap: onTap, child: body)),
    );
  }
}

/// The look of a widget (.w): plain, red (the number in red: late, missing) or gold (soft gold card
/// for what needs attention).
enum ArkaWidgetLook { plain, red, gold }

/// .wg: the row of 3 (or 2 with [two]) widgets, 10 px apart, 16 px from the page's edge.
class ArkaWidgetGrid extends StatelessWidget {
  const ArkaWidgetGrid({super.key, required this.children, this.two = false});

  final List<ArkaWidget> children;
  final bool two;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(child: children[i]),
          ],
        ]),
      ),
    );
  }
}

/// .w: a big number over a few words, as on Profile (26 Days present) and the day's numbers.
class ArkaWidget extends StatelessWidget {
  const ArkaWidget({super.key, required this.number, required this.label, this.look = ArkaWidgetLook.plain, this.onTap});

  final String number;
  final String label;
  final ArkaWidgetLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = look == ArkaWidgetLook.gold ? ArkaColors.goldSoft : ArkaColors.card;
    final numberStyle = switch (look) {
      ArkaWidgetLook.plain => ArkaType.widgetNumber,
      ArkaWidgetLook.red => ArkaType.widgetNumber.copyWith(color: ArkaColors.late),
      ArkaWidgetLook.gold => ArkaType.widgetNumber.copyWith(color: ArkaColors.goldInk),
    };
    final labelStyle = look == ArkaWidgetLook.gold ? ArkaType.widgetLabel.copyWith(color: ArkaColors.onGoldSoft) : ArkaType.widgetLabel;
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 13, 12, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(number, style: numberStyle),
        const SizedBox(height: 3),
        Text(label, style: labelStyle),
      ]),
    );
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(ArkaRadius.widget),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}
