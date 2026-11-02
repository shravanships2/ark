import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_icons.dart';
import 'leads_models.dart';
import 'leads_time.dart';

// The pieces the lead page's sheets share, in the design's look: opening a sheet (one that cannot be
// swiped away when it must be answered), the left-aligned title of the Log, Next action and outcome
// sheets, the grid of type tiles, the date field, small pickers, and the number or text to copy when a PC
// cannot call or open WhatsApp.

/// The design sheet sets -0.006em on all text (body) and its .s, .cap and .tiny lines keep it; ArkaType's
/// sub, caption and tiny leave it out, so a long line breaks a word early. The lead page's own lines
/// carry it, so they break where the boards do.
final TextStyle leadSub = ArkaType.sub.copyWith(letterSpacing: -0.006 * 13);
final TextStyle leadCaption = ArkaType.caption.copyWith(letterSpacing: -0.006 * 13);
final TextStyle leadTiny = ArkaType.tiny.copyWith(letterSpacing: -0.006 * 12);

/// Opens a sheet on the gray ground, as showArkaSheet does. With [dismissible] false it cannot be swiped
/// down or closed by tapping outside: it closes only by its own Save.
Future<T?> showLeadSheet<T>(BuildContext context, {required WidgetBuilder builder, bool dismissible = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    isDismissible: dismissible,
    enableDrag: dismissible,
    backgroundColor: ArkaColors.bg,
    barrierColor: ArkaColors.scrim,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(ArkaRadius.sheet))),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: builder,
  );
}

/// The sheet's own words: a 20 px title on the left with a line under it, as the CallDone, LogSheet and
/// NextAction boards draw them.
class LeadSheetTitle extends StatelessWidget {
  const LeadSheetTitle({super.key, required this.title, this.line, this.trailing});

  final String title;
  final String? line;

  /// After the line, on the same line (Verified, In the call log).
  final Widget? trailing;

  static final TextStyle titleStyle = ArkaType.sectionTitle.copyWith(fontSize: 20, height: 26 / 20, letterSpacing: -0.02 * 20);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: titleStyle),
        if (line != null || trailing != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text.rich(
              TextSpan(children: [
                if (line != null) TextSpan(text: line),
                if (line != null && trailing != null) const TextSpan(text: ' · '),
                if (trailing != null) WidgetSpan(alignment: PlaceholderAlignment.middle, child: trailing!),
              ]),
              style: ArkaType.sub,
            ),
          ),
      ]),
    );
  }
}

/// The body of a sheet: the grab handle, then the pieces, then the room the home indicator needs. Like
/// ArkaSheet, without its centred title.
class LeadSheetBody extends StatelessWidget {
  const LeadSheetBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(top: 8, bottom: keyboard),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 36,
              height: 5,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: ArkaColors.grab, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          ...children,
          // the sheet's 30 at the foot, which the home indicator sits in (as the boards draw it)
          SizedBox(height: math.max(30.0, bottom)),
        ]),
      ),
    );
  }
}

/// One type in the grid of the Log and Next action sheets: a 30 px tile over a word, mint with a green
/// ring when picked.
class TypeChoice {
  const TypeChoice(this.key, this.label, this.tile);
  final String key;
  final String label;
  final LeadTile tile;
}

/// The grid of types, three a row, 8 px apart, 78 high.
class TypeGrid extends StatelessWidget {
  const TypeGrid({super.key, required this.choices, required this.selected, required this.onPick});

  final List<TypeChoice> choices;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < choices.length; i += 3) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(Row(children: [
        for (var c = 0; c < 3; c++) ...[
          if (c > 0) const SizedBox(width: 8),
          Expanded(child: i + c < choices.length ? _TypeTile(choice: choices[i + c], on: choices[i + c].key == selected, onTap: () => onPick(choices[i + c].key)) : const SizedBox.shrink()),
        ],
      ]));
    }
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Column(children: rows));
  }
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.choice, required this.on, required this.onTap});

  final TypeChoice choice;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ArkaRadius.panel),
      side: on ? const BorderSide(color: ArkaColors.tint, width: 1.5) : BorderSide.none,
    );
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? ArkaColors.mint : ArkaColors.card,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 78,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              SizedBox(
                width: 30,
                height: 30,
                child: FittedBox(child: choice.tile.build()),
              ),
              const SizedBox(height: 7),
              Text(choice.label, style: ArkaType.tag.copyWith(fontSize: 13, height: 16 / 13), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The date field (.dtf): a soft calendar tile, the day and time in bold, and Change.
class DueField extends StatelessWidget {
  const DueField({super.key, required this.text, required this.onTap, this.action = 'Change', this.icon = ArkaIcons.visits});

  final String text;
  final VoidCallback? onTap;
  final String action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Material(
        color: ArkaColors.card,
        borderRadius: BorderRadius.circular(ArkaRadius.panel),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(children: [
                SizedBox(width: 30, height: 30, child: FittedBox(child: ArkaTile(icon: icon))),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: ArkaType.valueStrong.copyWith(fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (onTap != null) Text(action, style: ArkaType.labelAction),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A chip that is picked (mint with the ring) or not.
ArkaChip pickChip(String label, {required bool on, required VoidCallback? onTap}) =>
    ArkaChip(label, state: on ? ArkaChipState.selected : ArkaChipState.plain, onTap: onTap);

/// A filter chip on a white card (the Windows activity): gray when not picked, green when picked.
class CardChip extends StatelessWidget {
  const CardChip(this.label, {super.key, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? ArkaColors.tint : ArkaColors.bg,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // as wide as its word (a Container with an alignment would take the whole row)
            child: Center(
              widthFactor: 1,
              child: Text(label, style: ArkaType.chip.copyWith(color: on ? Colors.white : ArkaColors.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain green words to tap, at the size the board gives them (.bt.pl with a font size): Change in a
/// cell.
class LeadLink extends StatelessWidget {
  const LeadLink(this.label, {super.key, required this.onTap, this.size = 15});

  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Text(label, style: ArkaType.button.copyWith(fontSize: size, letterSpacing: -0.01 * size, color: ArkaColors.tint)),
        ),
      ),
    );
  }
}

/// A short message at the foot of the screen.
void leadToast(BuildContext context, String words) {
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(words)));
}

/// When a PC cannot place a call: the number to dial from a phone, with Copy.
Future<void> showNumberToDial(BuildContext context, {required String phone, required String name}) {
  return showLeadSheet<void>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'Call $name', line: 'This device cannot place calls. Dial from your phone.'),
      const ArkaGap(14),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.green),
          title: spacedPhone(phone),
          titleStyle: ArkaType.titleBold.copyWith(fontSize: 18, letterSpacing: 0.3),
          subtitle: name,
          trailing: ArkaButton('Copy', icon: LeadIcons.copy, kind: ArkaButtonKind.tint, small: true, onPressed: () async {
            await Clipboard.setData(ClipboardData(text: tenDigits(phone) ?? phone));
            if (sheet.mounted) {
              Navigator.pop(sheet);
              leadToast(context, '${spacedPhone(phone)} copied.');
            }
          }),
        ),
      ]),
      const ArkaCaption('The call is logged from the phone it is made on, where Arka reads the call log.'),
    ]),
  );
}

/// When WhatsApp cannot open on this device: the message to copy and send by hand.
Future<void> showTextToCopy(BuildContext context, {required String title, required String text, String? phone}) {
  return showLeadSheet<void>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: title, line: phone == null ? 'WhatsApp did not open here. Copy the message.' : 'WhatsApp did not open here. Copy it and send it to ${spacedPhone(phone)}.'),
      const ArkaGap(14),
      ArkaCard(child: Text(text, style: ArkaType.body)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ArkaButton('Copy the message', icon: LeadIcons.copy, block: true, onPressed: () async {
          await Clipboard.setData(ClipboardData(text: text));
          if (sheet.mounted) {
            Navigator.pop(sheet);
            leadToast(context, 'Message copied.');
          }
        }),
      ),
    ]),
  );
}

/// Picks one person from a list: a sheet of names with a tick.
Future<StaffMember?> pickPerson(BuildContext context, {required String title, required List<StaffMember> people, String? selected}) {
  return showLeadSheet<StaffMember>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: title),
      const ArkaGap(14),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        for (final p in people)
          ArkaCell(
            leading: ArkaAvatar(p.name, size: ArkaAvatarSize.sm),
            title: p.name,
            trailing: p.id == selected ? const Icon(ArkaIcons.check, size: 20, color: ArkaColors.tint) : null,
            onTap: () => Navigator.pop(sheet, p),
          ),
      ]),
    ]),
  );
}

/// Picks words: a few ready answers as chips, or typed in.
Future<String?> pickWords(BuildContext context, {required String title, List<String> options = const [], String? initial, String hint = 'Type it'}) {
  final typed = TextEditingController(text: initial ?? '');
  return showLeadSheet<String>(
    context,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, setState) => LeadSheetBody(children: [
        LeadSheetTitle(title: title),
        if (options.isNotEmpty) ...[
          const ArkaGap(14),
          ArkaChips(children: [
            for (final o in options) pickChip(o, on: typed.text.trim() == o, onTap: () => setState(() => typed.text = o)),
          ]),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: ArkaTextArea(hint: hint, controller: typed, lines: 2, onChanged: (_) => setState(() {})),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton('Done', block: true, onPressed: typed.text.trim().isEmpty ? null : () => Navigator.pop(sheet, typed.text.trim())),
        ),
      ]),
    ),
  );
}

/// Asks the day and time with the platform's pickers, on the office clock; null when the person backs out.
Future<DateTime?> pickMoment(BuildContext context, {required DateTime now, DateTime? initial}) async {
  final start = OfficeTime.wall(initial ?? now.add(const Duration(hours: 1)));
  final today = OfficeTime.todayOf(now);
  final day = await showDatePicker(
    context: context,
    initialDate: DateTime(start.year, start.month, start.day).isBefore(today) ? today : DateTime(start.year, start.month, start.day),
    firstDate: today,
    lastDate: DateTime(today.year + 1, today.month, today.day),
  );
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: start.hour, minute: start.minute));
  if (time == null) return null;
  return OfficeTime.at(day, time.hour, time.minute);
}

/// Asks a day with the platform's picker; null when the person backs out.
Future<DateTime?> pickDate(BuildContext context, {required DateTime now, DateTime? initial, DateTime? first}) async {
  final today = OfficeTime.todayOf(now);
  final from = first ?? today;
  var start = initial ?? from;
  if (start.isBefore(from)) start = from;
  return showDatePicker(context: context, initialDate: start, firstDate: from, lastDate: DateTime(today.year + 2, today.month, today.day));
}
