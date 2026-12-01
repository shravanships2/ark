import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'icons.dart';
import 'inputs.dart';
import 'picture.dart';
import 'tap.dart';
import 'type.dart';

/// The state of a chip (.chip): plain white, on (green, for a filter that is active), or sel (mint with
/// a green ring, for a choice that is picked on a form).
enum ArkaChipState { plain, on, selected }

/// .chip: a round white chip, 36 high, with optional icons before and after the words (a chevron
/// after a filter that opens a list: give [trailing] ArkaIcons.chevronDown).
class ArkaChip extends StatelessWidget {
  const ArkaChip(this.label, {super.key, this.state = ArkaChipState.plain, this.icon, this.trailing, this.onTap});

  final String label;
  final ArkaChipState state;
  final IconData? icon;
  final IconData? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, FontWeight weight) = switch (state) {
      ArkaChipState.plain => (ArkaColors.card, ArkaColors.ink, FontWeight.w500),
      ArkaChipState.on => (ArkaColors.tint, Colors.white, FontWeight.w600),
      ArkaChipState.selected => (ArkaColors.mint, ArkaColors.tintDark, FontWeight.w600),
    };
    final shape = StadiumBorder(side: state == ArkaChipState.selected ? const BorderSide(color: ArkaColors.tint, width: 1.5) : BorderSide.none);
    return Semantics(
      button: true,
      selected: state != ArkaChipState.plain,
      child: Material(
        color: bg,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // one line of text with the icons inside it: with less room than the words need (a small phone, a big
            // font) it ends in an ellipsis rather than spilling over the chip
            child: Align(
              widthFactor: 1,
              child: Text.rich(
                TextSpan(children: [
                  if (icon != null)
                    WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(right: 6), child: Icon(icon, size: 16, color: fg))),
                  TextSpan(text: label, style: ArkaType.chip.copyWith(color: fg, fontWeight: weight)),
                  if (trailing != null)
                    WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.only(left: 6), child: Icon(trailing, size: 14, color: fg))),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// .chips: chips in rows that wrap, 8 px apart, 16 px from the page's edge (0 on Windows).
class ArkaChips extends StatelessWidget {
  const ArkaChips({super.key, required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 16), this.scroll = false});

  final List<Widget> children;
  final EdgeInsets padding;

  /// One row that scrolls sideways (the views of a list), in place of wrapping onto more rows.
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    if (scroll) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        child: Row(children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: 8), c],
        ]),
      );
    }
    return Padding(padding: padding, child: Wrap(spacing: 8, runSpacing: 8, children: children));
  }
}

/// One choice of a segmented control, with an optional count after the word and an icon before it.
class ArkaSegment<T> {
  const ArkaSegment(this.value, this.label, {this.count, this.icon});

  final T value;
  final String label;
  final int? count;
  final IconData? icon;
}

/// .seg: the gray segmented control with a white sliding choice. On a phone it stretches across the
/// page, 16 px from the edge, 32 high; [compact] is the Windows one in a page header (30 high, as wide
/// as its words, no margin).
class ArkaSegmented<T> extends StatelessWidget {
  const ArkaSegmented({super.key, required this.items, required this.selected, required this.onSelect, this.compact = false, this.margin});

  final List<ArkaSegment<T>> items;
  final T selected;
  final ValueChanged<T> onSelect;
  final bool compact;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final on = item.value == selected;
      final before = i > 0 && items[i - 1].value == selected;
      final button = Semantics(
        button: true,
        selected: on,
        child: ArkaTap(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(item.value),
          child: Container(
            height: compact ? 30 : 32,
            padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 0),
            decoration: on
                ? BoxDecoration(
                    color: ArkaColors.card,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1)),
                      BoxShadow(color: Color(0x0A000000), blurRadius: 0, spreadRadius: 0.5),
                    ],
                  )
                : null,
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (item.icon != null) ...[Icon(item.icon, size: 15, color: ArkaColors.ink), const SizedBox(width: 6)],
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: item.label),
                    if (item.count != null) TextSpan(text: '  ${item.count}', style: ArkaType.segmentCount),
                  ]),
                  style: ArkaType.segment,
                  maxLines: 1,
                ),
              ]),
            ),
          ),
        ),
      );
      // the thin line between two choices that are not the white one, as iOS draws it
      final withLine = i > 0 && !on && !before
          ? Stack(children: [
              button,
              const Positioned(left: 0, top: 8, bottom: 8, width: 1, child: ColoredBox(color: Color(0x383C3C43))),
            ])
          : button;
      children.add(compact ? withLine : Expanded(child: withLine));
    }
    return Container(
      margin: margin ?? (compact ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16)),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: ArkaColors.control, borderRadius: BorderRadius.circular(ArkaRadius.segmented)),
      child: Row(mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max, children: children),
    );
  }
}

/// .sf: the phone's search field, 38 high on the gray control colour, 16 px from the edge.
class ArkaSearchField extends StatelessWidget {
  const ArkaSearchField({super.key, required this.hint, this.controller, this.onChanged, this.onSubmitted, this.autofocus = false, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: ArkaColors.control, borderRadius: BorderRadius.circular(ArkaRadius.search)),
      child: Row(children: [
        const ArkaGlyph(ArkaIcons.search, size: 17, color: ArkaColors.muted, pictureSize: 22),
        const SizedBox(width: 7),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            autofocus: autofocus,
            style: ArkaType.search,
            cursorColor: ArkaColors.tint,
            decoration: arkaBareDecoration(hint: hint, hintStyle: ArkaType.search.copyWith(color: ArkaColors.muted)),
          ),
        ),
      ]),
    );
  }
}

/// .search: the Windows search in a page header: 320 wide, 36 high.
class ArkaWinSearch extends StatelessWidget {
  const ArkaWinSearch({super.key, required this.hint, this.controller, this.onChanged, this.onSubmitted, this.width = 320});

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: ArkaColors.control, borderRadius: BorderRadius.circular(ArkaRadius.winSearch)),
      child: Row(children: [
        const ArkaGlyph(ArkaIcons.search, size: 16, color: ArkaColors.muted, pictureSize: 20),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            style: ArkaType.winSearch,
            cursorColor: ArkaColors.tint,
            decoration: arkaBareDecoration(hint: hint, hintStyle: ArkaType.winSearch.copyWith(color: ArkaColors.muted)),
          ),
        ),
      ]),
    );
  }
}
