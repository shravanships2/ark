import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'lead_icons.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The next action types of the Next action sheet, as the board draws them.
const List<TypeChoice> nextTypeChoices = [
  TypeChoice('call', 'Call', LeadTile(ArkaIcons.call, ArkaTileColor.green)),
  TypeChoice('whatsapp', 'WhatsApp', LeadTile(ArkaIcons.whatsapp, ArkaTileColor.teal)),
  TypeChoice('site_visit', 'Site visit', LeadTile(LeadIcons.house, ArkaTileColor.blue)),
  TypeChoice('office_meeting', 'Office meeting', LeadTile(LeadIcons.office, ArkaTileColor.blue)),
  TypeChoice('quote', 'Quote', LeadTile(ArkaIcons.quotes, ArkaTileColor.indigo)),
  TypeChoice('nurture', 'Nurture', LeadTile(ArkaIcons.clock, ArkaTileColor.soft)),
];

/// "call on Fri 6 Nov, 11:00 am · follow-up 2 of 4 after the quote": a next action in one line.
String nextLine({required String type, DateTime? at, DateTime? until, String? label, required DateTime now}) {
  final verb = LeadWords.of(LeadWords.actionVerbs, type).toLowerCase();
  final when = switch (type) {
    'nurture' => until == null ? 'nurture' : 'nurture until ${OfficeTime.date(until, now: now)}',
    'site_visit' => 'the site visit, to book',
    _ => at == null ? verb : '$verb on ${OfficeTime.dayAndTime(at, now: now)}',
  };
  return [when, if (label != null && label.isNotEmpty) label].join(' · ');
}

/// Opens the Next action sheet: type, when, who and why it moves (a reason is needed when the choice is
/// not what is set now, or not what the plan proposed). Returns the choice; the caller saves it, with
/// task_move or lead_log. [allowClose] offers Lost and Disqualified as well (after a call).
Future<NextChoice?> openNextActionSheet(
  BuildContext context, {
  required LeadPage page,
  NextChoice? initial,
  LeadTask? current,
  NextProposal? proposal,
  required String nowLine,
  bool allowClose = false,
}) {
  return showLeadSheet<NextChoice>(
    context,
    builder: (_) => NextActionSheet(page: page, initial: initial, current: current, proposal: proposal, nowLine: nowLine, allowClose: allowClose),
  );
}

class NextActionSheet extends ConsumerStatefulWidget {
  const NextActionSheet({super.key, required this.page, this.initial, this.current, this.proposal, required this.nowLine, this.allowClose = false});

  final LeadPage page;
  final NextChoice? initial;
  final LeadTask? current;
  final NextProposal? proposal;
  final String nowLine;
  final bool allowClose;

  @override
  ConsumerState<NextActionSheet> createState() => _NextActionSheetState();
}

class _NextActionSheetState extends ConsumerState<NextActionSheet> {
  late String _type;
  DateTime? _at;
  DateTime? _until;
  String? _owner;
  String? _reason;
  bool _typing = false;
  final _typed = TextEditingController();
  final _note = TextEditingController();
  bool _closing = false;
  String _close = 'lost';
  String? _error;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _type = i?.type == 'lost' || i?.type == 'disqualified' || i?.type == 'won' ? 'call' : (i?.type ?? 'call');
    _at = i?.at;
    _until = i?.until;
    _owner = i?.ownerId ?? widget.current?.ownerId ?? widget.page.lead.ownerId;
  }

  @override
  void dispose() {
    _typed.dispose();
    _note.dispose();
    super.dispose();
  }

  NextChoice get _choice => NextChoice(
        type: _closing ? _close : _type,
        at: _type == 'site_visit' || _type == 'nurture' ? null : _at,
        until: _type == 'nurture' ? _until : null,
        ownerId: _owner,
        reason: _typing ? _typed.text.trim() : _reason,
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      );

  bool get _changed {
    final c = NextChoice(type: _type, at: _type == 'site_visit' || _type == 'nurture' ? null : _at, until: _type == 'nurture' ? _until : null, ownerId: _owner);
    if (widget.proposal != null) return !sameAsProposal(c, widget.proposal);
    final current = widget.current;
    if (current != null) return !sameAsTask(c, current);
    final initial = widget.initial;
    if (initial == null) return false;
    return c.type != initial.type || c.at != initial.at || c.until != initial.until || c.ownerId != initial.ownerId;
  }

  void _save() {
    final now = ref.read(clockProvider)();
    final c = _choice;
    String? problem;
    if (_closing) {
      if ((c.reason ?? '').isEmpty) problem = 'Give the reason.';
    } else {
      problem = nextProblem(c, now: now, proposal: widget.proposal, current: widget.current);
      if (problem == null && _changed && (c.reason ?? '').isEmpty) problem = 'Pick why it moves.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, c);
  }

  Future<void> _pickTime() async {
    final now = ref.read(clockProvider)();
    final at = await pickMoment(context, now: now, initial: _at);
    if (at != null && mounted) setState(() => _at = at);
  }

  Future<void> _pickUntil() async {
    final now = ref.read(clockProvider)();
    final today = OfficeTime.todayOf(now);
    final d = await pickDate(context, now: now, initial: _until, first: DateTime(today.year, today.month, today.day + 1));
    if (d != null && mounted) setState(() => _until = d);
  }

  Future<void> _pickOwner(StaffDirectory staff) async {
    final p = await pickPerson(context, title: 'Who does it', people: staff.leadWorkers, selected: _owner);
    if (p != null && mounted) setState(() => _owner = p.id);
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final quick = quickTimes(now: now, time: settings.followUp);
    final today = OfficeTime.todayOf(now);
    final months = [
      (label: 'In a month', day: DateTime(today.year, today.month + 1, today.day)),
      (label: 'In 2 months', day: DateTime(today.year, today.month + 2, today.day)),
      (label: 'In 3 months', day: DateTime(today.year, today.month + 3, today.day)),
    ];
    final changed = _changed;
    final ownerName = staff.nameOf(_owner, nobody: 'The office queue');
    final reasons = _closing ? (_close == 'lost' ? LeadWords.lostReasons : LeadWords.notAFitReasons) : LeadWords.moveReasons;

    return LeadSheetBody(children: [
      LeadSheetTitle(title: _closing ? 'Close the lead' : 'Next action', line: widget.nowLine),
      if (_closing) ...[
        const ArkaLabel('How it ends'),
        ArkaChips(children: [
          for (final c in const ['lost', 'disqualified'])
            pickChip(c == 'lost' ? 'Lost' : 'Disqualified', on: _close == c, onTap: () => setState(() {
                  _close = c;
                  _reason = null;
                })),
        ]),
        ArkaLabel('Why', action: _typing ? null : 'Type it', onAction: () => setState(() => _typing = true)),
        if (!_typing)
          ArkaChips(children: [for (final r in reasons) pickChip(r, on: _reason == r, onTap: () => setState(() => _reason = r))])
        else
          Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'The reason', controller: _typed, lines: 2, onChanged: (_) => setState(() {}))),
        if (_close == 'lost')
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaTextArea(hint: 'Anything else, in your words', controller: _note, lines: 2)),
      ] else ...[
        const ArkaLabel('Type'),
        TypeGrid(
          choices: nextTypeChoices,
          selected: _type,
          onPick: (t) => setState(() {
            _type = t;
            _error = null;
            if (t == 'nurture') _until ??= months.first.day;
            if (timedTypes.contains(t)) _at ??= quick.first.at;
          }),
        ),
        if (_type == 'nurture') ...[
          const ArkaLabel('Until'),
          ArkaChips(children: [
            for (final m in months) pickChip(m.label, on: _until == m.day, onTap: () => setState(() => _until = m.day)),
            pickChip('Pick a date', on: _until != null && !months.any((m) => m.day == _until), onTap: _pickUntil),
          ]),
          DueField(text: _until == null ? 'Pick the day' : OfficeTime.date(_until!, now: now), onTap: _pickUntil),
          const ArkaCaption('No calls until then. One call is due that day for whoever has the lead.'),
        ] else if (_type == 'site_visit') ...[
          const ArkaLabel('When'),
          const ArkaCaption('The booking page opens when you save: the day, the slot and who goes.'),
        ] else ...[
          const ArkaLabel('When'),
          ArkaChips(children: [
            for (final q in quick) pickChip(q.label, on: _at != null && q.at.difference(_at!).inMinutes.abs() < 1, onTap: () => setState(() => _at = q.at)),
            pickChip('Pick a time', on: false, onTap: _pickTime),
          ]),
          DueField(text: _at == null ? 'Pick the time' : OfficeTime.dayAndTime(_at!, now: now), onTap: _pickTime),
          const ArkaLabel('Who'),
          ArkaForm(children: [
            ArkaField(
              label: 'Does it',
              value: ownerName,
              trailing: rights.canAssign ? const ArkaChevron() : null,
              onTap: rights.canAssign ? () => _pickOwner(staff) : null,
            ),
          ]),
        ],
        if (changed) ...[
          ArkaLabel('Why it moves', action: _typing ? null : 'Type it', onAction: () => setState(() => _typing = true)),
          if (!_typing)
            ArkaChips(children: [for (final r in reasons) pickChip(r, on: _reason == r, onTap: () => setState(() => _reason = r))])
          else
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: ArkaTextArea(hint: 'Why it moves', controller: _typed, lines: 2, onChanged: (_) => setState(() {}))),
          // Build 18 (solution, section 21): what each way to move allows
          if (!_typing && LeadWords.moveLines[LeadWords.moveKinds[_reason]] != null)
            ArkaCaption(LeadWords.moveLines[LeadWords.moveKinds[_reason]]!)
          else if (!_typing)
            const ArkaCaption('Not reachable is a try, not a move: call from Arka on the phone and the plan sets the next try.'),
        ],
      ],
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: ArkaButton('Save', block: true, onPressed: _save)),
      ArkaCaption(
        _closing ? 'A Lost or Disqualified lead keeps its history and can open again.' : 'Every lead has exactly one next action. Moving it asks why, so every delay shows.',
        center: true,
      ),
      if (widget.allowClose)
        Center(
          child: ArkaButton(
            _closing ? 'Back to the next action' : 'Close it instead: Lost or Disqualified',
            kind: _closing ? ArkaButtonKind.plain : ArkaButtonKind.red,
            onPressed: () => setState(() {
              _closing = !_closing;
              _reason = null;
              _typing = false;
              _error = null;
            }),
          ),
        ),
    ]);
  }
}
