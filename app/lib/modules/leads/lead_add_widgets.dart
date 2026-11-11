import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui/arka_ui.dart';
import 'leads_queue_models.dart';
import 'leads_queue_widgets.dart';
import 'leads_queue_words.dart';

/// Keeps the number field to the ten digits of a mobile number, spaced as people read it ("98370 10015"):
/// other characters, a leading 0 and a +91 in front are dropped as they are typed or pasted.
class PhoneDigitsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = phoneDigits(newValue.text);
    final text = spacedDigits(digits);
    final raw = newValue.text.replaceAll(RegExp(r'\D'), '');
    var end = newValue.selection.end;
    if (end < 0 || end > newValue.text.length) end = newValue.text.length;
    int offset;
    if (raw.length != digits.length) {
      offset = text.length; // a prefix was dropped, or more than ten digits: the caret goes to the end
    } else {
      final before = newValue.text.substring(0, end).replaceAll(RegExp(r'\D'), '').length;
      offset = before <= 5 ? before : before + 1;
      if (offset > text.length) offset = text.length;
    }
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: offset));
  }
}

/// The mobile number box (.inp with the green ring while it has the focus): the digits in 18 bold, with
/// an action on the right ("Change the number").
class NumberField extends StatelessWidget {
  const NumberField({super.key, required this.controller, required this.focusNode, this.onChanged, this.trailing, this.autofocus = true});

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final style = ArkaType.input.copyWith(fontSize: 18, height: 22 / 18, fontWeight: FontWeight.w700, letterSpacing: 0.36, fontFeatures: ArkaType.tabular);
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: ArkaColors.card,
        borderRadius: BorderRadius.circular(ArkaRadius.input),
        border: Border.all(color: focusNode.hasFocus ? ArkaColors.tint : Colors.transparent, width: 1.5),
      ),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            autofocus: autofocus,
            keyboardType: TextInputType.phone,
            inputFormatters: [PhoneDigitsFormatter()],
            onChanged: onChanged,
            style: style,
            cursorColor: ArkaColors.tint,
            decoration: InputDecoration(
              isCollapsed: true,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              hintText: 'Ten digits',
              hintStyle: style.copyWith(color: ArkaColors.ink3, fontWeight: FontWeight.w400, letterSpacing: 0),
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// The words of a button on the duplicate card.
String duplicateChoiceWords(DuplicateChoice c) => switch (c) {
      DuplicateChoice.openLead => 'Open the lead',
      DuplicateChoice.addEnquiry => 'Add this enquiry',
      DuplicateChoice.reopen => 'Reopen',
    };

/// The card at the top of Add a lead when the typed number already has a lead (AddLead board): the lead
/// with its stage, whose it is and the last contact, and what can be done with this enquiry.
class DuplicateCard extends StatelessWidget {
  const DuplicateCard({
    super.key,
    required this.matches,
    required this.choices,
    required this.now,
    required this.onChoice,
    this.onOpenOther,
    this.busy = false,
    this.telecaller = 'the telecaller',
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
  });

  final List<PhoneMatch> matches;

  /// Who a new lead goes to first, for the words under a closed lead.
  final String telecaller;

  /// The choices for the first (newest) match.
  final DuplicateChoices choices;
  final DateTime now;
  final ValueChanged<DuplicateChoice> onChoice;

  /// Opens another lead with the same number, one the person may open.
  final ValueChanged<PhoneMatch>? onOpenOther;
  final bool busy;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    final m = matches.first;
    final others = matches.skip(1).toList();
    // the main button last, so it sits on the right or across the bottom
    final buttons = [
      for (final c in choices.buttons)
        if (c != choices.primary) c,
      if (choices.primary != null && choices.buttons.contains(choices.primary)) choices.primary!,
    ];
    Widget button(DuplicateChoice c) => ArkaButton(
          duplicateChoiceWords(c),
          kind: c == choices.primary ? ArkaButtonKind.filled : ArkaButtonKind.white,
          block: true,
          onPressed: busy ? null : () => onChoice(c),
        );
    return ArkaCard(
      color: ArkaColors.goldSoft,
      margin: margin,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const ArkaTile(icon: ArkaIcons.warning, color: ArkaTileColor.yellow),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(matches.length == 1 ? 'This number already has a lead' : 'This number has ${matches.length} leads', style: ArkaType.titleBold),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('Found as the tenth digit was typed', style: ArkaType.sub.copyWith(color: ArkaColors.onGoldSoft)),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.panel)),
          child: Row(children: [
            ArkaAvatar(m.name, color: ArkaAvatarColor.yellow),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(m.name, style: ArkaType.titleBold),
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(matchLine(m), style: ArkaType.sub)),
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(lastContactWords(m.lastActivityAt, now), style: ArkaType.sub)),
              ]),
            ),
          ]),
        ),
        for (final o in others)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: o.canOpen && onOpenOther != null ? () => onOpenOther!(o) : null,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Also ${o.name}: ${matchLine(o)}'),
                  if (o.canOpen && onOpenOther != null) TextSpan(text: '  Open', style: ArkaType.sub.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
                ]),
                style: ArkaType.sub.copyWith(color: ArkaColors.onGoldSoft),
              ),
            ),
          ),
        if (buttons.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              m.status == 'won'
                  ? 'Already a customer. A new enquiry from them, for another roof, is saved as a new lead.'
                  : 'The old lead stays closed. Saved as a new lead, this one goes to $telecaller first.',
              style: ArkaType.sub.copyWith(color: ArkaColors.onGoldSoft),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          if (buttons.length == 1) button(buttons.first) else _pair(buttons[0], buttons[1], button),
          if (buttons.length > 2) ...[const SizedBox(height: 10), button(buttons[2])],
        ],
      ]),
    );
  }
}

/// Two buttons side by side, as .acts with two columns, except that the second (the main one) may take
/// more than half when its words need it ("Add this enquiry"), as a button's words never wrap.
Widget _pair(DuplicateChoice first, DuplicateChoice second, Widget Function(DuplicateChoice c) button) {
  return LayoutBuilder(builder: (context, box) {
    final half = (box.maxWidth - 10) / 2;
    final words = duplicateChoiceWords(second);
    final painter = TextPainter(text: TextSpan(text: words, style: ArkaType.button), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final need = painter.width + 40;
    painter.dispose();
    final width = need > half ? (need < box.maxWidth * 0.6 ? need : box.maxWidth * 0.6) : half;
    return Row(children: [
      Expanded(child: button(first)),
      const SizedBox(width: 10),
      SizedBox(width: width, child: button(second)),
    ]);
  });
}

/// The fixed bar at the foot of the page (.ft) with its button, on the light ground with a hairline on top.
class AddFooter extends StatelessWidget {
  const AddFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(color: ArkaColors.tabBar, border: Border(top: BorderSide(color: ArkaColors.tabBorder))),
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottom > 16 ? bottom - 4 : 12),
      child: child,
    );
  }
}

// ------------------------------------------------------------------ sheets

/// Where a lead came from: the Came from picker. Returns the source key.
Future<String?> showSourcePicker(BuildContext context, {String? current}) {
  return showArkaSheet<String>(
    context,
    builder: (sheet) => ArkaSheet(
      title: 'Where it came from',
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final e in queueSourceWords.entries)
            if (e.key != 'old_crm')
              ArkaCell(
                title: e.value,
                dense: true,
                trailing: e.key == current ? const Icon(ArkaIcons.check, size: 18, color: ArkaColors.tint) : null,
                onTap: () => Navigator.pop(sheet, e.key),
              ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
        ),
      ],
    ),
  );
}

/// What a repeat enquiry says: where it came from, who referred them, a note.
class EnquiryChoice {
  const EnquiryChoice({required this.source, this.referrer, this.note});

  final String source;
  final String? referrer;
  final String? note;

  Map<String, dynamic> get details => {if (source == 'referral' && referrer != null) 'referrer_name': referrer};
}

/// Add this enquiry: the source (Referral asks who referred) and a note, then lead_add_enquiry.
Future<EnquiryChoice?> showEnquirySheet(BuildContext context, {required PhoneMatch match, String? source, String? referrer}) {
  return showArkaSheet<EnquiryChoice>(context, builder: (sheet) => _EnquirySheet(match: match, source: source, referrer: referrer));
}

class _EnquirySheet extends StatefulWidget {
  const _EnquirySheet({required this.match, this.source, this.referrer});

  final PhoneMatch match;
  final String? source;
  final String? referrer;

  @override
  State<_EnquirySheet> createState() => _EnquirySheetState();
}

class _EnquirySheetState extends State<_EnquirySheet> {
  late String? _source = widget.source;
  late final _referrer = TextEditingController(text: widget.referrer ?? '');
  final _note = TextEditingController();

  @override
  void dispose() {
    _referrer.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final referral = _source == 'referral';
    final ok = _source != null && (!referral || _referrer.text.trim().isNotEmpty);
    final who = widget.match.workerName;
    return PlainFields(child: _sheet(context, referral, ok, who));
  }

  Widget _sheet(BuildContext context, bool referral, bool ok, String? who) {
    return ArkaSheet(
      title: 'Add this enquiry',
      subtitle: who == null ? 'To ${widget.match.name}\'s lead' : 'To ${widget.match.name}\'s lead. $who gets a call back.',
      children: [
        const ArkaLabel('Came from'),
        ArkaChips(children: [
          for (final e in queueSourceWords.entries)
            if (e.key != 'old_crm')
              ArkaChip(e.value, state: e.key == _source ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _source = e.key)),
        ]),
        if (referral) ...[
          const ArkaLabel('Who referred them'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ArkaInput(hint: 'Their name', controller: _referrer, textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {})),
          ),
        ],
        const ArkaLabel('Note, if any'),
        ArkaTextArea(hint: 'What they asked this time', controller: _note, lines: 2, margin: const EdgeInsets.symmetric(horizontal: 16)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton(
            'Add this enquiry',
            block: true,
            onPressed: ok
                ? () => Navigator.pop(
                      context,
                      EnquiryChoice(
                        source: _source!,
                        referrer: referral ? _referrer.text.trim() : null,
                        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
                      ),
                    )
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
        ),
      ],
    );
  }
}

/// Reopen a Nurture, Lost or Disqualified lead: the reason (required). Returns it.
Future<String?> showReopenSheet(BuildContext context, {required PhoneMatch match, required String telecaller}) {
  return showArkaSheet<String>(context, builder: (sheet) => _ReopenSheet(match: match, telecaller: telecaller));
}

class _ReopenSheet extends StatefulWidget {
  const _ReopenSheet({required this.match, required this.telecaller});

  final PhoneMatch match;
  final String telecaller;

  @override
  State<_ReopenSheet> createState() => _ReopenSheetState();
}

class _ReopenSheetState extends State<_ReopenSheet> {
  static const _reasons = ['Enquired again', 'Ready to go ahead now', 'Closed by mistake'];
  String? _pick;
  final _words = TextEditingController();

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String? get _reason {
    final own = _words.text.trim();
    if (_pick == null) return own.isEmpty ? null : own;
    return own.isEmpty ? _pick : '$_pick: $own';
  }

  @override
  Widget build(BuildContext context) {
    final reason = _reason;
    return PlainFields(child: _sheet(context, reason));
  }

  Widget _sheet(BuildContext context, String? reason) {
    return ArkaSheet(
      title: 'Reopen ${widget.match.name}',
      subtitle: 'It opens again with ${widget.telecaller}, with a first call.',
      children: [
        const ArkaLabel('Why'),
        ArkaChips(children: [
          for (final r in _reasons) ArkaChip(r, state: r == _pick ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _pick = _pick == r ? null : r)),
        ]),
        const ArkaGap(10),
        ArkaTextArea(hint: 'Or in your own words', controller: _words, lines: 2, margin: const EdgeInsets.symmetric(horizontal: 16), onChanged: (_) => setState(() {})),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton('Reopen', block: true, onPressed: reason == null ? null : () => Navigator.pop(context, reason)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
        ),
      ],
    );
  }
}
