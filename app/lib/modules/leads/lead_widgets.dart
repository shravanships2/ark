import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

// The Leads module's own pieces, in the style of core/ui, for the classes of design/css/arka-ui.css the
// design system does not have yet: the pay way mark, the history line (.hl, .dayh), the requirement row
// (.rq), a choice cell (.c with .ck), the date field (.dtf), the footer (.ft), the form section (.fsec),
// the option chips in a form (.opts), the field pair (.fld2) and the day strip of the booking pages.

// ----------------------------------------------------------------------------- words and marks

/// How they pay, with the rupee mark, in its colour: green once known, amber while not decided, grey
/// before it is asked (the inline span the boards draw under a name).
class PayWayMark extends StatelessWidget {
  const PayWayMark(this.payWay, {super.key, this.bank, this.size = 13});

  final String payWay;

  /// The bank after a loan ("Bank loan · SBI").
  final String? bank;
  final double size;

  static Color colorOf(String payWay) => switch (payWay) {
        'own_funds' || 'bank_loan' => ArkaColors.tintDark,
        'not_decided' => ArkaColors.cust,
        _ => ArkaColors.ink3,
      };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(payWay);
    final b = bank?.trim() ?? '';
    final text = LeadWords.of(LeadWords.payWays, payWay) + (payWay == 'bank_loan' && b.isNotEmpty ? ' · $b' : '');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(ArkaIcons.rupee, size: size - 1, color: color),
      const SizedBox(width: 2),
      Text(text, style: ArkaType.sub.copyWith(fontSize: size, fontWeight: FontWeight.w600, color: color), softWrap: false),
    ]);
  }
}

/// The .s line under a lead's name: the dots, the pay way and the rest, wrapping as text does.
class LeadLine extends StatelessWidget {
  const LeadLine({super.key, this.dots, this.payWay, this.bank, this.parts = const [], this.style, this.maxLines});

  final int? dots;
  final String? payWay;
  final String? bank;
  final List<String> parts;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final spans = <InlineSpan>[];
    void sep() {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
    }

    if (dots != null) {
      spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: ArkaDots(dots!)));
    }
    if (payWay != null) {
      sep();
      spans.add(WidgetSpan(alignment: PlaceholderAlignment.middle, child: PayWayMark(payWay!, bank: bank, size: (style ?? ArkaType.sub).fontSize ?? 13)));
    }
    for (final p in parts) {
      if (p.isEmpty) continue;
      sep();
      spans.add(TextSpan(text: p));
    }
    return Text.rich(TextSpan(children: spans), style: style ?? ArkaType.sub, maxLines: maxLines, overflow: maxLines == null ? null : TextOverflow.ellipsis);
  }
}

/// What a lead row says on the right under its stage: how late (red), Call now, Help asked (blue), Assign
/// by (amber), or when the next step is due.
({String text, Color color, bool strong}) leadWhen(LeadRow l, {DateTime? now}) {
  switch (l.status) {
    case 'later':
      return (text: l.reviveOn == null ? 'Later' : 'Later, ${OfficeTime.date(l.reviveOn!, now: now)}', color: ArkaColors.wait, strong: true);
    case 'lost':
      return (text: 'Lost', color: ArkaColors.late, strong: true);
    case 'not_a_fit':
      return (text: 'Not a fit', color: ArkaColors.wait, strong: true);
    case 'won':
      return (text: 'Won', color: ArkaColors.ok, strong: true);
  }
  if (l.helpOpen) return (text: 'Help asked', color: ArkaColors.out, strong: true);
  final at = l.nextStepAt;
  if (at == null) return (text: 'No next step', color: ArkaColors.cust, strong: true);
  final late = OfficeTime.late(at, now: now);
  final n = (now ?? DateTime.now()).toUtc();
  final step = l.nextStep ?? '';
  final minutes = at.toUtc().difference(n).inMinutes;
  if (late != null && minutes > -60 && step.startsWith('First call')) return (text: 'Call now', color: ArkaColors.cust, strong: true);
  if (late != null) return (text: late, color: ArkaColors.late, strong: true);
  if (step.startsWith('Assign')) return (text: 'Assign by ${OfficeTime.clockShort(OfficeTime.wall(at))}', color: ArkaColors.cust, strong: true);
  final sameDay = OfficeTime.daysBetween(OfficeTime.wall(n), OfficeTime.wall(at)) == 0;
  if (sameDay && step.startsWith('Make the quote')) return (text: 'Quote today', color: ArkaColors.ink2, strong: false);
  if (sameDay && (step.startsWith('Call ') || step.startsWith('Quote follow-up'))) {
    return (text: 'Call ${OfficeTime.clockShort(OfficeTime.wall(at))}', color: ArkaColors.ink2, strong: false);
  }
  return (text: OfficeTime.whenShort(at, now: now), color: ArkaColors.ink2, strong: false);
}

/// The status tag of a lead on the Windows table.
ArkaTag statusTag(LeadRow l, {DateTime? now}) {
  switch (l.status) {
    case 'won':
      return const ArkaTag('Won', status: ArkaStatus.ok, small: true);
    case 'lost':
      return const ArkaTag('Lost', status: ArkaStatus.late, small: true);
    case 'not_a_fit':
      return const ArkaTag('Not a fit', status: ArkaStatus.wait, small: true);
    case 'later':
      return const ArkaTag('Later, paused', status: ArkaStatus.wait, small: true);
  }
  if (l.helpOpen) return const ArkaTag('Help asked', status: ArkaStatus.out, small: true);
  final at = l.nextStepAt;
  if (at == null) return const ArkaTag('No next step', status: ArkaStatus.cust, small: true);
  final late = OfficeTime.late(at, now: now);
  if (late != null) return ArkaTag('Our delay: $late', status: ArkaStatus.late, small: true);
  if ((l.nextStep ?? '').startsWith('Assign')) return const ArkaTag('No executive yet', status: ArkaStatus.cust, small: true);
  if (l.decidesBy != null && l.stage == 'quote_sent') return ArkaTag('Decides by ${OfficeTime.date(l.decidesBy!, now: now)}', status: ArkaStatus.cust, small: true);
  if ((l.nextStep ?? '').startsWith('Call back')) return const ArkaTag('Waiting, in time', status: ArkaStatus.wait, small: true);
  return const ArkaTag('On track', status: ArkaStatus.ok, small: true);
}

/// A few words on the lead's standing for a Windows row: who has it, since when.
String ownerWords(LeadRow l, String? meId) {
  if (l.ownerId == null) return 'nobody yet';
  if (l.ownerId == meId) return 'yours';
  return 'with ${l.ownerName ?? 'someone'}';
}

// ----------------------------------------------------------------------------- groups and cells

/// A white rounded group whose rows draw their own lines (history lines, requirement rows).
class PlainGroup extends StatelessWidget {
  const PlainGroup({super.key, required this.children, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final List<Widget> children;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

/// One choice in a group: the round check on the left (.ck), the words, soft green when picked.
class ChoiceCell extends StatelessWidget {
  const ChoiceCell({
    super.key,
    required this.on,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.leading,
    this.onTap,
    this.danger = false,
    this.strongTitle = false,
    this.child,
  });

  final bool on;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;

  /// After the check: an avatar or a tile.
  final Widget? leading;
  final VoidCallback? onTap;

  /// The title in red (Lost).
  final bool danger;

  /// The title always bold.
  final bool strongTitle;

  /// Shown under the cell once picked (the picks of that step).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final style = ArkaType.title.copyWith(
      fontWeight: on || strongTitle ? FontWeight.w600 : FontWeight.w500,
      color: danger ? ArkaColors.late : ArkaColors.ink,
    );
    final cell = ArkaCell(
      leading: Row(mainAxisSize: MainAxisSize.min, children: [
        ArkaCheck(state: on ? ArkaCheckState.done : ArkaCheckState.open),
        if (leading != null) ...[const SizedBox(width: 14), leading!],
      ]),
      title: title,
      titleStyle: style,
      subtitle: subtitle,
      subtitleWidget: subtitleWidget,
      color: on ? ArkaColors.mint2 : ArkaColors.card,
      onTap: onTap,
    );
    if (child == null || !on) return cell;
    return ColoredBox(
      color: ArkaColors.mint2,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cell,
        Padding(padding: const EdgeInsets.fromLTRB(0, 0, 0, 12), child: child),
      ]),
    );
  }
}

/// .dtf: the white field that shows a picked day and time, with a green action on the right.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.text, required this.action, required this.onTap, this.icon = ArkaIcons.visits, this.margin = const EdgeInsets.symmetric(horizontal: 16)});

  final String text;
  final String action;
  final VoidCallback? onTap;
  final IconData icon;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: ArkaColors.card,
        borderRadius: BorderRadius.circular(ArkaRadius.panel),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(ArkaRadius.tile)),
                alignment: Alignment.center,
                child: Icon(icon, size: 16, color: ArkaColors.tintDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(text, style: ArkaType.body.copyWith(fontSize: 16, fontWeight: FontWeight.w600, fontFeatures: ArkaType.tabular), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              Text(action, style: ArkaType.sub.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A line inside a card: the time on the left (96 wide), what happened and whether the phone log has it.
class CallRow extends StatelessWidget {
  const CallRow({super.key, required this.when, required this.title, this.verified, this.first = false, this.whenWidth = 96});

  final String when;
  final String title;

  /// True: "In the phone log"; false: "Not verified"; null: nothing.
  final bool? verified;
  final bool first;
  final double whenWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: first ? ArkaColors.sep : ArkaColors.sep))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: whenWidth, child: Text(when, style: ArkaType.sub.copyWith(fontFeatures: ArkaType.tabular), softWrap: false)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: ArkaType.rowName.copyWith(height: 20 / 14)),
            if (verified != null) ArkaVerified(verified: verified!, text: verified! ? 'In the phone log' : 'Not verified'),
          ]),
        ),
      ]),
    );
  }
}

/// .hl: one line of history: a tile, what happened, the words under it, a quote in their own words, and
/// who and when on the right. [hand] is the soft green line of a hand-over.
class HistoryLine extends StatelessWidget {
  const HistoryLine({
    super.key,
    required this.tile,
    required this.title,
    required this.who,
    required this.time,
    this.sub,
    this.subWidget,
    this.quote,
    this.hand = false,
    this.first = false,
  });

  final Widget tile;
  final String title;
  final String? sub;
  final Widget? subWidget;
  final String? quote;
  final String who;
  final String time;
  final bool hand;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: hand ? ArkaColors.mint2 : ArkaColors.card,
      child: Stack(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            tile,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: ArkaType.body.copyWith(fontWeight: FontWeight.w500)),
                if (subWidget != null) Padding(padding: const EdgeInsets.only(top: 1), child: subWidget),
                if (subWidget == null && sub != null) Padding(padding: const EdgeInsets.only(top: 1), child: Text(sub!, style: ArkaType.sub)),
                if (quote != null)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                    decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                    child: Text(quote!, style: ArkaType.sub.copyWith(color: ArkaColors.ink)),
                  ),
              ]),
            ),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              Text(who, style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w600), softWrap: false),
              Text(time, style: ArkaType.tiny.copyWith(color: ArkaColors.ink3), softWrap: false),
            ]),
          ]),
        ),
        if (!first) const Positioned(top: 0, left: 58, right: 0, height: 1, child: ColoredBox(color: ArkaColors.sep2)),
      ]),
    );
  }
}

/// .dayh: the small uppercase day over a run of history lines.
class DayHeading extends StatelessWidget {
  const DayHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ArkaColors.card,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(text.toUpperCase(), style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w600, color: ArkaColors.ink3, letterSpacing: 0.6)),
    );
  }
}

/// .rq: a requirement line in a group: a tile, the name, the lines under it, small tags, and the chevron.
class RequirementRow extends StatelessWidget {
  const RequirementRow({super.key, required this.tile, required this.title, this.lines = const [], this.tags = const [], this.trailing, this.onTap, this.first = false});

  final Widget tile;
  final String title;
  final List<String> lines;
  final List<Widget> tags;

  /// On the right instead of the chevron (a tag).
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              tile,
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
                  for (final l in lines) Padding(padding: const EdgeInsets.only(top: 2), child: Text(l, style: ArkaType.sub)),
                  if (tags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 4, runSpacing: 4, children: tags)),
                ]),
              ),
              const SizedBox(width: 12),
              if (trailing != null) trailing! else if (onTap != null) const ArkaChevron(),
            ]),
          ),
          if (!first) const Positioned(top: 0, left: 60, right: 0, height: 1, child: ColoredBox(color: ArkaColors.sep2)),
        ]),
      ),
    );
  }
}

/// A green line in a group that adds something ("Add another line", "Add a 3rd visit").
class AddRow extends StatelessWidget {
  const AddRow(this.text, {super.key, required this.onTap, this.first = false});

  final String text;
  final VoidCallback? onTap;
  final bool first;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Stack(children: [
          Container(
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              const Icon(ArkaIcons.add, size: 20, color: ArkaColors.tint),
              const SizedBox(width: 14),
              Text(text, style: ArkaType.title.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
            ]),
          ),
          if (!first) const Positioned(top: 0, left: 16, right: 0, height: 1, child: ColoredBox(color: ArkaColors.sep)),
        ]),
      ),
    );
  }
}

// ----------------------------------------------------------------------------- pages and forms

/// .ft: the bar fixed at the foot of a form page: a line of words, then the buttons, over the home
/// indicator's room.
class LeadFooter extends StatelessWidget {
  const LeadFooter({super.key, required this.children, this.note, this.columns = 1});

  final List<Widget> children;
  final String? note;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context).bottom;
    final wide = ArkaFrame.isWide(context);
    final body = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(note!, style: ArkaType.sub, textAlign: TextAlign.center)),
      ArkaActions(columns: columns, children: children),
    ]);
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xF7F9F9FB),
        border: Border(top: BorderSide(color: Color(0x1A000000))),
      ),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + math.max(0.0, inset - 16)),
      child: wide ? Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: body)) : body,
    );
  }
}

/// A form page: the nav bar, the scrolling pieces, and a footer fixed at the bottom. On Windows the pieces
/// keep a readable width in the middle of the page.
class LeadFormPage extends StatelessWidget {
  const LeadFormPage({super.key, required this.navBar, required this.children, this.footer, this.onRefresh, this.bottom = 24, this.controller});

  final ArkaNavBar navBar;
  final List<Widget> children;
  final Widget? footer;
  final Future<void> Function()? onRefresh;
  final double bottom;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final wide = ArkaFrame.isWide(context);
    Widget list = ListView(
      controller: controller,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: bottom + (footer == null ? MediaQuery.paddingOf(context).bottom : 0)),
      children: children,
    );
    if (onRefresh != null) list = RefreshIndicator(onRefresh: onRefresh!, color: ArkaColors.tint, child: list);
    if (wide) list = Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 632), child: list));
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: navBar,
      body: list,
      bottomNavigationBar: footer,
    );
  }
}

/// The 24 px name and the line under it at the top of a form page (padding 4 20 12).
class PageHead extends StatelessWidget {
  const PageHead({super.key, required this.title, this.line, this.lineWidget, this.dots, this.large = false, this.bottom = 12});

  final String title;
  final String? line;
  final Widget? lineWidget;
  final int? dots;

  /// The 26 px name of the visit pages.
  final bool large;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    final style = large
        ? ArkaType.largeTitle.copyWith(fontSize: 26, height: 31 / 26, letterSpacing: -0.028 * 26)
        : ArkaType.largeTitle.copyWith(fontSize: 24, height: 30 / 24, letterSpacing: -0.025 * 24);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (dots == null)
          Text(title, style: style)
        else
          Text.rich(TextSpan(children: [
            TextSpan(text: '$title '),
            WidgetSpan(alignment: PlaceholderAlignment.middle, child: ArkaDots(dots!)),
          ]), style: style),
        if (lineWidget != null) Padding(padding: const EdgeInsets.only(top: 2), child: lineWidget),
        if (lineWidget == null && line != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line!, style: ArkaType.sub)),
      ]),
    );
  }
}

/// .fsec: the small bold uppercase title over a section of a form.
class FormSection extends StatelessWidget {
  const FormSection(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Text(text.toUpperCase(), style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w700, color: ArkaColors.ink3, letterSpacing: 0.6)),
    );
  }
}

/// .opts: the small round choices inside a form field, the picked one green; [dim] choices are greyed.
class OptionChips<T> extends StatelessWidget {
  const OptionChips({super.key, required this.options, required this.value, required this.onChanged, this.canClear = true, this.dim = const {}});

  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;
  final bool canClear;
  final Set<T> dim;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Wrap(spacing: 6, runSpacing: 6, children: [
        for (final e in options.entries)
          OptionChip(
            e.value,
            on: e.key == value,
            dim: dim.contains(e.key),
            onTap: () => onChanged(e.key == value && canClear ? null : e.key),
          ),
      ]),
    );
  }
}

/// One .opts choice: 32 high on the page's grey, green when on.
class OptionChip extends StatelessWidget {
  const OptionChip(this.label, {super.key, required this.on, this.dim = false, this.onTap});

  final String label;
  final bool on;
  final bool dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = ArkaType.body.copyWith(
      fontSize: 13.5,
      height: 18 / 13.5,
      fontWeight: on ? FontWeight.w600 : FontWeight.w500,
      color: on ? Colors.white : (dim ? ArkaColors.placeholder : ArkaColors.ink),
    );
    return Material(
      color: on ? ArkaColors.tint : ArkaColors.bg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Text(label, style: style),
        ),
      ),
    );
  }
}

/// .fld2: two fields side by side inside an ArkaForm.
class FieldPair extends StatelessWidget {
  const FieldPair({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: left),
      const SizedBox(width: 18),
      Expanded(child: right),
    ]);
  }
}

/// A number field inside an ArkaForm: the figure in the field's style and the unit after it.
class NumberField extends StatelessWidget {
  const NumberField({super.key, required this.label, required this.controller, this.unit, this.hint, this.onChanged, this.decimal = true});

  final String label;
  final TextEditingController controller;
  final String? unit;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    return ArkaField(
      label: label,
      child: Row(children: [
        IntrinsicWidth(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: ArkaFieldText(
              controller: controller,
              hint: hint ?? '0',
              keyboardType: TextInputType.numberWithOptions(decimal: decimal),
              textCapitalization: TextCapitalization.none,
              onChanged: onChanged,
            ),
          ),
        ),
        if (unit != null) ...[const SizedBox(width: 4), Flexible(child: Text(unit!, style: ArkaType.fieldUnit, maxLines: 1, overflow: TextOverflow.ellipsis))],
      ]),
    );
  }
}

/// The small words that a text field is typed into, or a value the design shows read only.
class ReadField extends StatelessWidget {
  const ReadField({super.key, required this.label, required this.value, this.placeholder, this.onTap, this.trailing});

  final String label;
  final String? value;
  final String? placeholder;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ArkaField(label: label, value: value, placeholder: placeholder, onTap: onTap, trailing: trailing ?? (onTap == null ? null : const ArkaChevron()));
}

/// The five days across the top of a booking page: 62 px squares, the picked one green.
class DayStrip extends StatelessWidget {
  const DayStrip({super.key, required this.days, required this.selected, required this.onSelect, this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 0)});

  final List<DateTime> days;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final d in days) _DaySquare(day: d, on: OfficeTime.dayOf(d) == OfficeTime.dayOf(selected), onTap: () => onSelect(d)),
      ]),
    );
  }
}

class _DaySquare extends StatelessWidget {
  const _DaySquare({required this.day, required this.on, required this.onTap});

  final DateTime day;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? ArkaColors.tint : ArkaColors.card,
      borderRadius: BorderRadius.circular(ArkaRadius.panel),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 62,
          height: 62,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(OfficeTime.weekday(day), style: ArkaType.tiny.copyWith(height: 20 / 12, fontWeight: FontWeight.w600, color: on ? const Color(0xFFD7EBD8) : ArkaColors.ink2)),
            Text('${day.day}', style: ArkaType.sectionTitle.copyWith(fontSize: 20, height: 24 / 20, letterSpacing: 0, fontFeatures: ArkaType.tabular, color: on ? Colors.white : ArkaColors.ink)),
          ]),
        ),
      ),
    );
  }
}

/// A key over a value, as the .secs grid on Windows and the .kv rows on a phone show a requirement.
class KeyValueRow extends StatelessWidget {
  const KeyValueRow({super.key, required this.label, required this.value, this.first = false, this.labelWidth = 92});

  final String label;
  final String value;
  final bool first;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(color: ArkaColors.card, border: first ? null : const Border(top: BorderSide(color: ArkaColors.sep))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: labelWidth, child: Text(label, style: ArkaType.value)),
        const SizedBox(width: 12),
        Expanded(child: Text(value, style: ArkaType.body.copyWith(fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

/// A problem in plain words, in a soft gold note.
class ProblemNote extends StatelessWidget {
  const ProblemNote(this.text, {super.key, this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final String text;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: text, margin: margin);
}

/// A page that is still loading, in the design's words.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key, required this.navBar, this.text = 'Opening'});

  final ArkaNavBar navBar;
  final String text;

  @override
  Widget build(BuildContext context) {
    return LeadFormPage(navBar: navBar, children: [
      const ArkaGap(8),
      ArkaGroup(children: [ArkaCell(leading: const ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.soft), title: text, dense: true)]),
    ]);
  }
}

/// A page that could not load, with the reason and a way to try again.
class ErrorPage extends StatelessWidget {
  const ErrorPage({super.key, required this.navBar, required this.title, required this.text, this.onRetry});

  final ArkaNavBar navBar;
  final String title;
  final String text;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return LeadFormPage(navBar: navBar, onRefresh: onRetry, children: [
      const ArkaGap(8),
      ArkaGroup(children: [
        ArkaCell(leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray), title: title, subtitle: text),
      ]),
      if (onRetry != null) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: ArkaButton('Try again', kind: ArkaButtonKind.tint, block: true, onPressed: () => onRetry!())),
    ]);
  }
}

// ----------------------------------------------------------------------------- pickers and small helpers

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

/// A time on the clock, as hours and minutes.
Future<TimeOfDay?> pickTime(BuildContext context, {TimeOfDay? initial}) =>
    showTimePicker(context: context, initialTime: initial ?? const TimeOfDay(hour: 10, minute: 0));

/// A read number from a box: "3,400" or "3.5" is a number, anything else is nothing.
num? numberFrom(String typed) {
  final t = typed.replaceAll(',', '').replaceAll('₹', '').trim();
  if (t.isEmpty) return null;
  return num.tryParse(t);
}

/// Where a page pushed from a lead goes: above the tab bar on a phone (the whole screen, as the boards
/// draw a pushed page), inside the shell on Windows (the sidebar stays).
Future<T?> pushPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context, rootNavigator: !ArkaFrame.isWide(context)).push<T>(MaterialPageRoute(builder: (_) => page));

/// The first word of a name ("Sunita" of Sunita Gupta).
String firstName(String name) {
  final t = name.trim();
  if (t.isEmpty) return t;
  return t.split(RegExp(r'\s+')).first;
}

/// The icon tile of a task or history line by what it is about.
ArkaTile tileFor(String kind, {String? result, bool large = false}) {
  final (IconData icon, ArkaTileColor color) = switch (kind) {
    'call' || 'first_call' || 'understand_call' || 'follow_up' || 'call_back' || 'call_before_visit' =>
      (result == 'no_answer' || result == 'busy' || result == 'switched_off' ? ArkaIcons.call : ArkaIcons.call,
          result == 'no_answer' || result == 'busy' || result == 'switched_off' || result == 'wrong_number' ? ArkaTileColor.gray : ArkaTileColor.green),
    'note' => (ArkaIcons.whatsapp, ArkaTileColor.teal),
    'visit' || 'survey' || 'assign_visit' => (ArkaIcons.visits, ArkaTileColor.blue),
    'site_check' => (ArkaIcons.service, ArkaTileColor.orange),
    'requirement' => (ArkaIcons.netMeter, ArkaTileColor.teal),
    'quote' => (ArkaIcons.quotes, ArkaTileColor.green),
    'stage' => (ArkaIcons.booking, ArkaTileColor.gray),
    'status' => (ArkaIcons.later, ArkaTileColor.gray),
    'assigned' => (ArkaIcons.handOver, ArkaTileColor.orange),
    'help' || 'help_request' => (ArkaIcons.team, ArkaTileColor.blue),
    'won' => (ArkaIcons.money, ArkaTileColor.yellow),
    'created' => (ArkaIcons.addPerson, ArkaTileColor.orange),
    'task' => (ArkaIcons.myDay, ArkaTileColor.gray),
    'details' => (ArkaIcons.edit, ArkaTileColor.gray),
    'collection' => (ArkaIcons.rupee, ArkaTileColor.yellow),
    _ => (ArkaIcons.note, ArkaTileColor.gray),
  };
  return ArkaTile(icon: icon, color: color, large: large);
}
