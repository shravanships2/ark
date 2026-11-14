import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/marks.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// A rounded pick, filled green when chosen, as on the design canvas.
class ArkaChip extends StatelessWidget {
  const ArkaChip({super.key, required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onTap == null ? null : (_) => onTap!(),
      showCheckmark: false,
      selectedColor: ArkaColors.tint,
      backgroundColor: ArkaColors.card,
      disabledColor: ArkaColors.waitBg,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: selected ? Colors.white : ArkaColors.ink),
    );
  }
}

/// Picks in one line that scrolls sideways (filters at the top of a list).
class ChipLine extends StatelessWidget {
  const ChipLine({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        for (var i = 0; i < children.length; i++) Padding(padding: EdgeInsets.only(right: i < children.length - 1 ? 8 : 0), child: children[i]),
      ]),
    );
  }
}

/// Picks that wrap onto more lines (in forms).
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

/// One pick out of a few, as chips.
class OneOf<T> extends StatelessWidget {
  const OneOf({super.key, required this.options, required this.value, required this.onChanged, this.canClear = false});

  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  /// A second tap on the chosen one clears it.
  final bool canClear;

  @override
  Widget build(BuildContext context) {
    return ChipWrap(children: [
      for (final e in options.entries)
        ArkaChip(
          label: e.value,
          selected: e.key == value,
          onTap: () => onChanged(e.key == value && canClear ? null : e.key),
        ),
    ]);
  }
}

/// Any number of picks, as chips.
class SomeOf extends StatelessWidget {
  const SomeOf({super.key, required this.options, required this.values, required this.onChanged});

  final Map<String, String> options;
  final Set<String> values;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    return ChipWrap(children: [
      for (final e in options.entries)
        ArkaChip(
          label: e.value,
          selected: values.contains(e.key),
          onTap: () {
            final next = {...values};
            if (!next.remove(e.key)) next.add(e.key);
            onChanged(next);
          },
        ),
    ]);
  }
}

/// A white rounded card with room inside (interest, stage, notes).
class LeadCard extends StatelessWidget {
  const LeadCard({super.key, required this.child, this.top = 12, this.color = ArkaColors.card});

  final Widget child;
  final double top;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(16, top, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      child: child,
    );
  }
}

/// The small grey words under a group.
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

/// Forms stay a readable width on a wide Windows window.
class FormWidth extends StatelessWidget {
  const FormWidth({super.key, required this.child, this.maxWidth = 760});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    // heightFactor 1: only as tall as the form, also in a Scaffold's bottom bar, whose height is loose.
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
    );
  }
}

/// The main button at the foot of a form, with a spinner while it works.
class ActionBar extends StatelessWidget {
  const ActionBar({super.key, required this.label, required this.onPressed, this.busy = false, this.secondary, this.note});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  /// A second, quieter button on the left (Keep it tentative, Save without quoting).
  final Widget? secondary;

  /// A line above the buttons.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final main = FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label, textAlign: TextAlign.center),
    );
    return SafeArea(
      top: false,
      child: FormWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (note != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(note!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
            if (secondary == null) main else Row(children: [Expanded(child: secondary!), const SizedBox(width: 10), Expanded(child: main)]),
          ]),
        ),
      ),
    );
  }
}

/// A quiet grey button that sits beside the main one.
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      style: FilledButton.styleFrom(backgroundColor: ArkaColors.waitBg, foregroundColor: ArkaColors.ink),
      onPressed: onPressed,
      child: Text(label, textAlign: TextAlign.center),
    );
  }
}

/// How they will pay, in its colour: green once known, amber while undecided, grey before it is asked.
class PayWayText extends StatelessWidget {
  const PayWayText(this.payWay, {super.key, this.bank, this.size = 13});

  final String payWay;
  final String? bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = switch (payWay) {
      'own_funds' || 'bank_loan' => ArkaColors.tintDark,
      'not_decided' => ArkaColors.cust,
      _ => ArkaColors.ink3,
    };
    final b = bank?.trim() ?? '';
    final text = LeadWords.of(LeadWords.payWays, payWay) + (payWay == 'bank_loan' && b.isNotEmpty ? ', $b' : '');
    return Text(text, style: TextStyle(fontSize: size, fontWeight: FontWeight.w600, color: color));
  }
}

const hotPill = Pill('Hot', fg: ArkaColors.goldInk, bg: ArkaColors.goldSoft);

/// What a lead row says on the right: how late, Help asked, Nurture until, or how it closed.
({String text, Color color}) leadWhen(LeadRow l, {DateTime? now}) {
  switch (l.status) {
    case 'later':
      return (text: l.reviveOn == null ? 'Nurture' : 'Nurture, ${OfficeTime.date(l.reviveOn!, now: now)}', color: ArkaColors.wait);
    case 'lost':
      return (text: 'Lost', color: ArkaColors.late);
    case 'not_a_fit':
      return (text: 'Disqualified', color: ArkaColors.wait);
    case 'won':
      return (text: 'Won', color: ArkaColors.ok);
  }
  if (l.helpOpen) return (text: 'Help asked', color: ArkaColors.out);
  final at = l.nextStepAt;
  if (at == null) return (text: 'No next action', color: ArkaColors.cust);
  final late = OfficeTime.late(at, now: now);
  if (late != null) return (text: late, color: ArkaColors.late);
  return (text: OfficeTime.when(at, now: now), color: ArkaColors.ink2);
}

/// The status pill on the wide list and the lead page.
Pill statusPill(LeadRow l, {DateTime? now}) {
  switch (l.status) {
    case 'won':
      return const Pill('Won', fg: ArkaColors.ok, bg: ArkaColors.okBg);
    case 'lost':
      return const Pill('Lost', fg: ArkaColors.late, bg: ArkaColors.lateBg);
    case 'not_a_fit':
      return const Pill('Disqualified', fg: ArkaColors.wait, bg: ArkaColors.waitBg);
    case 'later':
      return const Pill('Nurture', fg: ArkaColors.wait, bg: ArkaColors.waitBg);
  }
  if (l.helpOpen) return const Pill('Help asked', fg: ArkaColors.out, bg: ArkaColors.outBg);
  final at = l.nextStepAt;
  if (at == null) return const Pill('No next action', fg: ArkaColors.cust, bg: ArkaColors.custBg);
  final late = OfficeTime.late(at, now: now);
  if (late != null) {
    // whose late work it is and how late (note 28), not "Our delay"
    final who = (l.nextOwnerName ?? '').trim();
    final words = late == 'Due now' ? 'due now' : late;
    return Pill(who.isEmpty ? '${words[0].toUpperCase()}${words.substring(1)}' : '$who, $words', fg: ArkaColors.late, bg: ArkaColors.lateBg);
  }
  return const Pill('On track', fg: ArkaColors.ok, bg: ArkaColors.okBg);
}

/// A day picked on the calendar, as a plain day.
Future<DateTime?> pickDay(BuildContext context, {DateTime? initial, DateTime? first, DateTime? last}) {
  final today = OfficeTime.today();
  final from = first ?? today;
  final to = last ?? DateTime(today.year + 2, today.month, today.day);
  var start = initial ?? from;
  if (start.isBefore(from)) start = from;
  if (start.isAfter(to)) start = to;
  return showDatePicker(context: context, initialDate: start, firstDate: from, lastDate: to);
}

/// A day and a time on the office clock, picked on the calendar and the clock.
Future<DateTime?> pickDayAndTime(BuildContext context, {DateTime? initial}) async {
  final base = initial ?? OfficeTime.now().add(const Duration(hours: 1));
  final day = await pickDay(context, initial: OfficeTime.dayOf(base));
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: base.hour, minute: base.minute));
  if (time == null) return null;
  return DateTime(day.year, day.month, day.day, time.hour, time.minute);
}

/// A field that shows a picked day or time and opens the picker when tapped.
class PickedField extends StatelessWidget {
  const PickedField({super.key, required this.icon, required this.text, required this.onTap, this.action = 'Change'});

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final String action;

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
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(children: [
              Icon(icon, size: 18, color: ArkaColors.tint),
              const SizedBox(width: 10),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
              Text(action, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ArkaColors.tint)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A text box in a form, with the side padding every form uses.
class FormBox extends StatelessWidget {
  const FormBox({
    super.key,
    required this.controller,
    this.label,
    this.hint,
    this.lines = 1,
    this.keyboard,
    this.validator,
    this.suffix,
    this.onChanged,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? label;
  final String? hint;
  final int lines;
  final TextInputType? keyboard;
  final FormFieldValidator<String>? validator;
  final String? suffix;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: TextFormField(
        controller: controller,
        autofocus: autofocus,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 4,
        keyboardType: lines > 1 ? TextInputType.multiline : keyboard,
        validator: validator,
        onChanged: onChanged,
        decoration: InputDecoration(labelText: label, hintText: hint, suffixText: suffix),
      ),
    );
  }
}

/// Loading and error states in plain words, inside a list so pull to refresh still works.
class LoadingList extends StatelessWidget {
  const LoadingList({super.key, this.text = 'Loading'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
      const SizedBox(height: 80),
      const Center(child: CircularProgressIndicator()),
      const SizedBox(height: 12),
      Center(child: Text(text, style: const TextStyle(color: ArkaColors.ink2))),
    ]);
  }
}

/// A row like the shared Cell, with any number of lines under the title (late times in red, tags).
class LeadCell extends StatelessWidget {
  const LeadCell({
    super.key,
    required this.icon,
    required this.title,
    this.lines = const [],
    this.trailing,
    this.tile = ArkaColors.mint,
    this.iconColor = ArkaColors.tintDark,
    this.titleColor = ArkaColors.ink,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final List<Widget> lines;
  final Widget? trailing;
  final Color tile;
  final Color iconColor;
  final Color titleColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: tile, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15, color: titleColor, fontWeight: titleColor == ArkaColors.ink ? FontWeight.w400 : FontWeight.w600)),
              for (final l in lines) Padding(padding: const EdgeInsets.only(top: 3), child: l),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
  }
}

/// The small grey line under a title.
class SubLine extends StatelessWidget {
  const SubLine(this.text, {super.key, this.color = ArkaColors.ink2, this.italic = false, this.bold = false});

  final String text;
  final Color color;
  final bool italic;
  final bool bold;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          fontSize: 13,
          height: 1.35,
          color: color,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
          fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
        ),
      );
}

/// A small action on the right of a row.
class RowAction extends StatelessWidget {
  const RowAction(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
        style: TextButton.styleFrom(
          visualDensity: VisualDensity.compact,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: onPressed,
        child: Text(label),
      );
}

/// The uppercase label above a group, with an action or a note on the right.
class LabelRow extends StatelessWidget {
  const LabelRow(this.text, {super.key, this.action, this.onTap, this.note});

  final String text;
  final String? action;
  final VoidCallback? onTap;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 10, 4),
      child: Row(children: [
        Expanded(
          child: Text(text.toUpperCase(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ArkaColors.ink2, letterSpacing: 0.5)),
        ),
        if (note != null) Padding(padding: const EdgeInsets.only(right: 10), child: Text(note!, style: const TextStyle(fontSize: 13, color: ArkaColors.ink3))),
        if (action != null) RowAction(action!, onPressed: onTap),
      ]),
    );
  }
}

const chevron = Icon(Icons.chevron_right, color: Color(0xFFC7C7CC));

/// A read number from a box: "3,400" or "3.5" is a number, anything else is nothing.
num? numberFrom(String typed) {
  final t = typed.replaceAll(',', '').replaceAll('₹', '').trim();
  if (t.isEmpty) return null;
  return num.tryParse(t);
}
