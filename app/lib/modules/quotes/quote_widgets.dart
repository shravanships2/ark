import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/ui/arka_ui.dart';
import '../leads/leads_time.dart' show OfficeTime;

/// The quote maker's small pieces, built from the design system (app/lib/core/ui), as the boards of
/// design/new-look/quotemaker draw them.

/// A part's picture (assets/quote/part-*.png): the panel, the inverter, the structure and the rest.
class PartPicture extends StatelessWidget {
  const PartPicture(this.name, {super.key, this.size = 40});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Image.asset('assets/quote/part-$name.png', width: size, height: size, fit: BoxFit.contain);
}

/// A small word beside a part's name: Auto, Changed, Not in our list.
class QuoteMark extends StatelessWidget {
  const QuoteMark(this.text, {super.key, this.kind = QuoteMarkKind.quiet});

  final String text;
  final QuoteMarkKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (kind) {
      QuoteMarkKind.quiet => (ArkaColors.waitBg, ArkaColors.wait),
      QuoteMarkKind.green => (ArkaColors.okBg, ArkaColors.ok),
      QuoteMarkKind.gold => (ArkaColors.custBg, ArkaColors.cust),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(text, style: ArkaType.tiny.copyWith(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

enum QuoteMarkKind { quiet, green, gold }

/// One row of the system: the picture, the part's name in green with its marks, the bold line and its detail.
class QuotePartRow extends StatelessWidget {
  const QuotePartRow({super.key, required this.picture, required this.part, required this.line, required this.detail, this.marks = const [], this.onTap, this.faded = false});

  final String picture;
  final String part;
  final String line;
  final String detail;
  final List<Widget> marks;
  final VoidCallback? onTap;
  final bool faded;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: Row(children: [
            Opacity(opacity: faded ? 0.45 : 1, child: PartPicture(picture, size: 44)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(part, style: ArkaType.caption.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
                  ...marks,
                ]),
                const SizedBox(height: 1),
                Text(line, style: ArkaType.title.copyWith(fontWeight: FontWeight.w600, color: faded ? ArkaColors.ink3 : ArkaColors.ink)),
                if (detail.isNotEmpty) Text(detail, style: ArkaType.sub),
              ]),
            ),
            if (onTap != null) ...[const SizedBox(width: 8), const ArkaChevron()],
          ]),
        ),
      ),
    );
  }
}

/// A row of choice tiles, two lines each ("24 hours" over "Fri 4:31 pm"), one picked: the due times of a quote.
class DueTiles extends StatelessWidget {
  const DueTiles({super.key, required this.items, required this.selected, required this.onSelect});

  final List<({String key, String top, String bottom})> items;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: _tile(items[i])),
      ],
    ]);
  }

  Widget _tile(({String key, String top, String bottom}) it) {
    final on = it.key == selected;
    return Material(
      color: on ? ArkaColors.okBg : ArkaColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: on ? ArkaColors.tint : ArkaColors.sep, width: on ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(it.key),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          // each line stays on one line, a little smaller where the tile is narrow ("day and hour")
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(it.top, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: on ? ArkaColors.tint : ArkaColors.ink), maxLines: 1, softWrap: false),
            ),
            FittedBox(fit: BoxFit.scaleDown, child: Text(it.bottom, style: ArkaType.caption, maxLines: 1, softWrap: false)),
          ]),
        ),
      ),
    );
  }
}

/// The due time of a choice as a tile says it: "Today 6:31 pm", "Fri 4:31 pm".
String dueWords(DateTime at, DateTime now) {
  final w = OfficeTime.wall(at), n = OfficeTime.wall(now);
  final days = OfficeTime.daysBetween(n, w);
  if (days == 0) return 'Today ${OfficeTime.clockShort(w)}';
  // the weekday, short enough for a tile ("Fri 4:31 pm", "Fri 12 pm"), within the week; a date further on
  if (days > 0 && days < 7) return '${DateFormat('EEE').format(w)} ${OfficeTime.clockShort(w)}';
  return OfficeTime.when(at, now: now);
}

/// A round letter for an option: A, B, C.
class OptionLetter extends StatelessWidget {
  const OptionLetter(this.letter, {super.key, this.size = 30});

  final String letter;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: ArkaColors.ink, borderRadius: BorderRadius.circular(8)),
        child: Text(letter, style: ArkaType.title.copyWith(color: Colors.white, fontWeight: FontWeight.w700)),
      );
}

/// A minus, the number and a plus: how many panels, pits or batteries.
class CountStepper extends StatelessWidget {
  const CountStepper({super.key, required this.value, required this.onChanged, this.min = 1, this.max = 99});

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData icon, VoidCallback? tap) => Material(
          color: ArkaColors.grayButton,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: tap,
            child: SizedBox(width: 34, height: 34, child: Icon(icon, size: 18, color: tap == null ? ArkaColors.disabledText : ArkaColors.ink)),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove, value > min ? () => onChanged(value - 1) : null),
      SizedBox(width: 44, child: Text('$value', textAlign: TextAlign.center, style: ArkaType.title.copyWith(fontWeight: FontWeight.w700))),
      btn(Icons.add, value < max ? () => onChanged(value + 1) : null),
    ]);
  }
}

/// The bar at the bottom of the quote screen: the check line, then the two buttons.
class QuoteBottomBar extends StatelessWidget {
  const QuoteBottomBar({super.key, required this.ready, required this.check, required this.saved, required this.left, required this.right, this.onCheck});

  final bool ready;
  final String check;
  final String saved;
  final Widget left;
  final Widget right;
  final VoidCallback? onCheck;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: ArkaColors.card, border: Border(top: BorderSide(color: ArkaColors.sep))),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: onCheck,
              child: Row(children: [
                Icon(ready ? ArkaIcons.check : Icons.circle, size: ready ? 16 : 8, color: ready ? ArkaColors.ok : ArkaColors.cust),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(check,
                      style: ArkaType.caption.copyWith(color: ready ? ArkaColors.ok : ArkaColors.cust, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ]),
            ),
          ),
          Text(saved, style: ArkaType.tiny),
        ]),
        const SizedBox(height: 8),
        Row(children: [Expanded(flex: 2, child: left), const SizedBox(width: 10), Expanded(flex: 3, child: right)]),
      ]),
    );
  }
}

/// A kit as a card: its makes, and what is in it.
class KitCard extends StatelessWidget {
  const KitCard({super.key, required this.title, required this.line, required this.on, required this.onTap});

  final String title;
  final String line;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? ArkaColors.okBg : ArkaColors.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? ArkaColors.tint : ArkaColors.sep, width: on ? 1.5 : 1)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: on ? ArkaColors.tint : ArkaColors.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
            Text(line, style: ArkaType.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ),
    );
  }
}

/// A line in the price card: the words on the left, the amount on the right, a mark and a chevron when it opens.
class PriceRow extends StatelessWidget {
  const PriceRow({super.key, required this.label, required this.value, this.strong = false, this.mark, this.onTap});

  final String label;
  final String value;
  final bool strong;
  final Widget? mark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep))),
        child: Row(children: [
          Expanded(child: Text(label, style: ArkaType.body)),
          Text(value, style: strong ? ArkaType.title.copyWith(fontWeight: FontWeight.w700) : ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
          if (mark != null) ...[const SizedBox(width: 6), mark!],
          if (onTap != null) ...[const SizedBox(width: 6), const ArkaChevron()],
        ]),
      ),
    );
  }
}
