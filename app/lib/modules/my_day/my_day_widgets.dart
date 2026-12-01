import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/ui/tap.dart';
import '../../core/widgets/marks.dart';
import 'my_day_models.dart';
import 'my_day_time.dart';

/// The widest the content goes on a wide Windows window; the list stays scrollable edge to edge.
const double myDayMaxWidth = 720;

/// A scrolling list whose content stays [myDayMaxWidth] wide in the middle of the space it has (next to
/// the sidebar on Windows), while the whole area still scrolls and pulls to refresh.
class WideList extends StatelessWidget {
  const WideList({super.key, required this.children, this.bottom = 32});

  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final side = box.maxWidth > myDayMaxWidth ? (box.maxWidth - myDayMaxWidth) / 2 : 0.0;
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, 0, side, bottom),
        children: children,
      );
    });
  }
}

/// The icon and colour of a task's kind, the same soft tiles as Home's cells.
(IconData, Color, Color) kindLook(String kind, String group, {bool late = false, bool done = false}) {
  final icon = switch (kind) {
    'first_call' || 'understand_call' || 'follow_up' || 'call_back' => Icons.call_outlined,
    'call_before_visit' => Icons.phone_forwarded_outlined,
    'visit' => Icons.home_work_outlined,
    'assign_visit' => Icons.assignment_ind_outlined,
    'quote' => Icons.request_quote_outlined,
    'help_request' => Icons.support_agent,
    'site_check' => Icons.roofing,
    'collection' => Icons.currency_rupee,
    'cheque_bounced' => Icons.money_off,
    'job_step' => Icons.checklist_rounded,
    'document' => Icons.description_outlined,
    'fix' => Icons.build_outlined,
    'cancel_paperwork' => Icons.cancel_outlined,
    'stock_return' => Icons.inventory_2_outlined,
    'refund' => Icons.undo,
    'service' => Icons.handyman_outlined,
    _ => Icons.task_alt,
  };
  if (done) return (icon, ArkaColors.waitBg, ArkaColors.ink3);
  if (late) return (icon, ArkaColors.lateBg, ArkaColors.late);
  if (kind == 'help_request') return (icon, ArkaColors.outBg, ArkaColors.out);
  return switch (group) {
    'calls' => (icon, ArkaColors.mint, ArkaColors.tintDark),
    'visits' => (icon, ArkaColors.outBg, ArkaColors.out),
    'quotes' => (icon, ArkaColors.custBg, ArkaColors.cust),
    'money' => (icon, ArkaColors.goldSoft, ArkaColors.goldInk),
    _ => (icon, ArkaColors.waitBg, ArkaColors.wait),
  };
}

class KindTile extends StatelessWidget {
  const KindTile({super.key, required this.kind, required this.group, this.late = false, this.done = false});

  final String kind;
  final String group;
  final bool late;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = kindLook(kind, group, late: late, done: done);
    return Semantics(
      label: kindWord(kind),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 17, color: fg),
      ),
    );
  }
}

/// The time on the left of a row: "10:30" over "am", or the day over the time.
class TimeColumn extends StatelessWidget {
  const TimeColumn({super.key, required this.at, required this.now, this.late = false});

  final DateTime at;
  final DateTime now;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final (top, bottom) = OfficeTime.column(at, now);
    return SizedBox(
      width: 54,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(top,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: late ? ArkaColors.late : ArkaColors.ink)),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(bottom, style: TextStyle(fontSize: 12, color: late ? ArkaColors.late : ArkaColors.ink2)),
        ),
      ]),
    );
  }
}

/// The label above a group, with its count on the right, in a colour when it matters.
class DayLabel extends StatelessWidget {
  const DayLabel(this.text, {super.key, this.count, this.color = ArkaColors.ink2});

  final String text;
  final int? count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: color, letterSpacing: 0.5);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
      child: Row(children: [
        Expanded(child: Text(text.toUpperCase(), style: style)),
        if (count != null) Text('$count', style: style),
      ]),
    );
  }
}

/// A white rounded card with room inside, as on the designs.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: padding,
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      child: child,
    );
  }
}

/// A segmented control: one choice of a few, each with an optional count.
class Seg<T> extends StatelessWidget {
  const Seg({super.key, required this.items, required this.selected, required this.onSelect});

  final List<(T, String, int?)> items;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: const Color(0xFFE5E5EA), borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        for (final (value, label, count) in items)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == selected,
              child: ArkaTap(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(value),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: value == selected
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1))],
                        )
                      : null,
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(
                      TextSpan(children: [
                        TextSpan(text: label),
                        if (count != null && count > 0)
                          TextSpan(text: '  $count', style: const TextStyle(color: ArkaColors.ink2, fontWeight: FontWeight.w500)),
                      ]),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A round choice chip: white, or mint with a green ring when picked.
class PickChip extends StatelessWidget {
  const PickChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? ArkaColors.mint : ArkaColors.card,
      shape: StadiumBorder(side: selected ? const BorderSide(color: ArkaColors.tint, width: 1.5) : BorderSide.none),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          child: Text(label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? ArkaColors.tintDark : ArkaColors.ink,
              )),
        ),
      ),
    );
  }
}

/// Chips in rows that wrap, with the page's side margin.
class ChipWrap extends StatelessWidget {
  const ChipWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    );
  }
}

/// The small mint button on a row ("Done").
class SmallButton extends StatelessWidget {
  const SmallButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: ArkaColors.mint,
        foregroundColor: ArkaColors.tintDark,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: const StadiumBorder(),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
      child: Text(label),
    );
  }
}

/// A big white text box, as on the designs.
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.controller, required this.hint, this.lines = 3, this.onChanged});

  final TextEditingController controller;
  final String hint;
  final int lines;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: TextField(
        controller: controller,
        minLines: lines,
        maxLines: lines + 3,
        onChanged: onChanged,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: hint),
      ),
    );
  }
}

/// The interest dots and the pay way, in the line under a name: "●●●○○ · ₹ Own funds".
List<InlineSpan> leadMarks({int? dots, String? payWay}) {
  final spans = <InlineSpan>[];
  if (dots != null) {
    spans.add(WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Semantics(label: 'Lead score $dots of 5', child: Dots(dots, size: 6)),
    ));
  }
  final words = payWay == null ? null : payWayWords[payWay];
  if (words != null) {
    if (spans.isNotEmpty) spans.add(const TextSpan(text: '  ·  '));
    final color = switch (payWay) {
      'own_funds' || 'bank_loan' => ArkaColors.tintDark,
      'not_decided' => ArkaColors.cust,
      _ => ArkaColors.ink3,
    };
    spans.add(WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Icon(Icons.currency_rupee, size: 12, color: color),
    ));
    spans.add(TextSpan(text: words, style: TextStyle(color: color, fontWeight: FontWeight.w600)));
  }
  return spans;
}

/// The customer's own words, in a grey bubble.
class Quote extends StatelessWidget {
  const Quote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
      child: Text('"$text"', style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.ink)),
    );
  }
}

/// A field that shows a date and time and changes it: "Mon 2 Nov, 4:30 pm   Change".
class WhenField extends StatelessWidget {
  const WhenField({super.key, required this.text, required this.onTap, this.icon = Icons.event_outlined});

  final String text;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: ArkaColors.card,
        borderRadius: BorderRadius.circular(ArkaRadius.button),
        child: InkWell(
          borderRadius: BorderRadius.circular(ArkaRadius.button),
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(8)),
                child: Icon(icon, size: 16, color: ArkaColors.tintDark),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              const Text('Change', style: TextStyle(fontSize: 13, color: ArkaColors.tint, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A short grey line under a group.
class Caption extends StatelessWidget {
  const Caption(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Text(text, style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.ink2)),
    );
  }
}

/// A plain loading or problem line in the middle of a list.
class ListMessage extends StatelessWidget {
  const ListMessage({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
      child: Column(children: [
        Icon(icon, size: 28, color: ArkaColors.ink3),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, height: 1.4, color: ArkaColors.ink2)),
      ]),
    );
  }
}

/// Asks for an office date, then a time. Returns the instant, or null when the person stepped back.
Future<DateTime?> pickOfficeDateTime(BuildContext context, {required DateTime initial, String? help}) async {
  final now = DateTime.now();
  final today = OfficeTime.dayOf(now);
  final w = OfficeTime.wall(initial);
  final first = DateTime(today.year, today.month, today.day);
  var start = DateTime(w.year, w.month, w.day);
  if (start.isBefore(first)) start = first;
  final day = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: first,
    lastDate: first.add(const Duration(days: 120)),
    helpText: help ?? 'Pick the day',
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: w.hour, minute: w.minute),
    helpText: 'Pick the time',
  );
  if (time == null) return null;
  return OfficeTime.at(day, time.hour, time.minute);
}

/// Asks for an office date only (Later until a date).
Future<DateTime?> pickOfficeDate(BuildContext context, {required DateTime initial, String? help}) async {
  final today = OfficeTime.dayOf(DateTime.now());
  final first = DateTime(today.year, today.month, today.day);
  var start = DateTime(initial.year, initial.month, initial.day);
  if (start.isBefore(first)) start = first;
  final day = await showDatePicker(
    context: context,
    initialDate: start,
    firstDate: first,
    lastDate: first.add(const Duration(days: 365)),
    helpText: help ?? 'Pick the day',
  );
  return day == null ? null : DateTime.utc(day.year, day.month, day.day);
}
