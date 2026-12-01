import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import 'lead_actions.dart' show callLead, refreshAfterAction;
import 'lead_icons.dart';
import 'lead_rules.dart' show capital, nextActionShort;
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

// Build 20 (docs/leads-visits-quotes.md, section 25; approved 1 Dec 2026, request R87): after the visit.
// The feedback call (Visit feedback), the brief, Talked today, the cover call (asked by the executive) and Give up
// the lead. His rule for the screens: one-line rows with fixed short labels, the results as tiles, the reasons as
// picks, no helper text.

/// The open feedback call of [task], if the task is one.
VisitFeedback? feedbackOf(LeadPage page, LeadTask? task) =>
    task == null || task.kind != 'visit_feedback' ? null : firstOr(page.feedback, (f) => f.taskId == task.id && f.isOpen);

/// The open feedback task this person makes (theirs, or covered by them), if any.
LeadTask? myFeedbackTask(LeadPage page, {required String? meId}) =>
    meId == null ? null : firstOr(page.tasks, (t) => t.kind == 'visit_feedback' && (t.ownerId == meId || t.coverId == meId));

/// The brief (section 25, Part 2): two lines Arka puts together from what the calls collect, so anyone can pick
/// the lead up cold. Line one: where the customer stands, and the concern (or the worry). Line two: the next step,
/// whose and when. Empty when there is nothing to say yet.
List<String> leadBrief(LeadPage page, {required DateTime now, required String Function(String? id) nameOf}) {
  String? said;
  for (final t in page.timeline) {
    final s = t.detail['said'];
    if (s is String && LeadWords.said.containsKey(s)) {
      said = s;
      break;
    }
  }
  final concern = page.openConcern;
  final worry = (page.lead.worry ?? '').trim();
  final first = [
    if (said != null) LeadWords.said[said]!,
    if (concern != null)
      'Concern: ${(concernWords[concern.concern] ?? concern.concern ?? '').toLowerCase()}'
    else if (worry.isNotEmpty)
      'Worry: $worry',
  ];
  if (first.isEmpty) return const [];
  final next = page.nextTask;
  final out = ['${first.join('. ')}.'];
  if (next != null && page.lead.isOpen) {
    final who = nameOf(next.ownerId).split(' ').first;
    out.add('Next: ${nextActionShort(next, page.lead)}, $who, ${OfficeTime.dayAndTime(next.dueAt, now: now)}');
  }
  return out;
}

/// Talked today (section 25, Part 2): someone else reached the customer today. Null when nobody did, or when it
/// was this person.
({String name, DateTime at, String? said})? talkedTodayBy(LeadPage page,
    {required String? meId, required DateTime now, required String Function(String? id) nameOf}) {
  final today = OfficeTime.todayOf(now);
  for (final t in page.timeline) {
    if (OfficeTime.todayOf(t.at) != today) continue;
    final talk = (t.kind == 'call' && t.result == 'talked') || (t.kind == 'feedback' && (t.result == 'went_well' || t.result == 'concern'));
    if (!talk || t.byStaff == null || t.byStaff == meId) continue;
    final s = t.detail['said'];
    return (name: nameOf(t.byStaff).split(' ').first, at: t.at, said: s is String ? LeadWords.said[s] : null);
  }
  return null;
}

/// Before a call: when someone else spoke to the customer today, say so, with Call anyway. True to call.
Future<bool> confirmTalkedToday(BuildContext context, LeadPage page) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final now = container.read(clockProvider)();
  final meId = container.read(meProvider).valueOrNull?.id;
  final staff = container.read(leadStaffProvider).valueOrNull;
  final t = talkedTodayBy(page, meId: meId, now: now, nameOf: (id) => staff?.nameOf(id) ?? 'Someone');
  if (t == null) return true;
  final go = await showLeadSheet<bool>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(
        title: '${t.name} spoke to ${page.lead.firstName} at ${OfficeTime.clock(OfficeTime.wall(t.at))}',
        line: t.said ?? 'Today',
      ),
      const ArkaGap(16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaActions(columns: 2, children: [
          ArkaButton('Not now', kind: ArkaButtonKind.tint, onPressed: () => Navigator.pop(sheet, false)),
          ArkaButton('Call anyway', icon: ArkaIcons.call, onPressed: () => Navigator.pop(sheet, true)),
        ]),
      ),
    ]),
  );
  return go == true;
}

// ------------------------------------------------------------------ Part 1: the feedback call

/// The feedback sheet for [task] (a visit_feedback task). [callId]: the call that just ended, logged with it.
Future<void> openVisitFeedback(BuildContext context, LeadPage page, LeadTask task, {String? callId, bool afterCall = false}) async {
  final f = feedbackOf(page, task);
  if (f == null) {
    leadToast(context, 'This visit feedback is done already.');
    return;
  }
  final words = await showLeadSheet<String>(
    context,
    dismissible: !afterCall,
    builder: (_) => VisitFeedbackSheet(page: page, feedback: f, task: task, callId: callId, afterCall: afterCall),
  );
  if (words == null || !context.mounted) return;
  // the sheet's Call closes it first; the call runs from here, where the context lives on
  if (words == VisitFeedbackSheet.callNow) {
    await callLead(context, page, task: task);
    return;
  }
  leadToast(context, words);
}

class VisitFeedbackSheet extends ConsumerStatefulWidget {
  const VisitFeedbackSheet({super.key, required this.page, required this.feedback, required this.task, this.callId, this.afterCall = false});

  final LeadPage page;
  final VisitFeedback feedback;
  final LeadTask task;
  final String? callId;
  final bool afterCall;

  /// What the sheet returns when Call is tapped: the caller places the call once the sheet is closed.
  static const callNow = '\u0000call';

  @override
  ConsumerState<VisitFeedbackSheet> createState() => _VisitFeedbackSheetState();
}

class _VisitFeedbackSheetState extends ConsumerState<VisitFeedbackSheet> {
  String? _result;
  String? _concern;
  bool _ask = false;
  bool _busy = false;
  String? _error;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final result = _result;
    if (result == null) return;
    final note = _note.text.trim();
    if (result == 'concern' && _concern == null) {
      setState(() => _error = 'Pick the concern.');
      return;
    }
    if (result == 'concern' && _concern == 'other' && note.isEmpty) {
      setState(() => _error = 'Her words, in one line.');
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final first = widget.page.lead.firstName;
    final exec = ref.read(leadStaffProvider).valueOrNull?.nameOf(widget.feedback.executiveId, nobody: 'The executive').split(' ').first ?? 'The executive';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leadsRepositoryProvider).feedbackRecord(widget.feedback.id, result,
          concern: result == 'concern' ? _concern : null, note: result == 'concern' && note.isNotEmpty ? note : null, callId: widget.callId);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(switch (result) {
        'went_well' => 'Saved: went well.',
        'concern' => 'Saved. $exec sees the concern on $first\'s lead.',
        'did_not_happen' => 'Sent to the CEO.',
        _ => widget.feedback.tries + 1 >= 3 ? 'Not reached after 3 tries.' : 'A try. It comes back in 2 hours.',
      });
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final exec = staff?.nameOf(widget.feedback.executiveId, nobody: 'the office').split(' ').first ?? 'the office';
    final ready = _result != null && (_result != 'concern' || _concern != null);
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Visit feedback', line: '${lead.name} · visit by $exec, ${OfficeTime.shortDay(widget.feedback.madeAt)}'),
      const ArkaGap(12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          if (!widget.afterCall && lead.mainPhone != null) ...[
            ArkaButton('Call', icon: ArkaIcons.call, small: true, onPressed: () => Navigator.pop(context, VisitFeedbackSheet.callNow)),
            const SizedBox(width: 8),
          ],
          ArkaButton(_ask ? 'Hide' : 'What to ask', kind: ArkaButtonKind.plain, small: true, onPressed: () => setState(() => _ask = !_ask)),
        ]),
      ),
      if (_ask)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final l in feedbackAsk) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l, style: ArkaType.body)),
            Text('No price, discount or date: "$exec will call you about that."', style: ArkaType.sub),
          ]),
        ),
      const ArkaLabel('Result'),
      TypeGrid(
        selected: _result,
        onPick: (k) => setState(() {
          _result = k;
          _error = null;
        }),
        choices: const [
          TypeChoice('went_well', 'Went well', LeadTile(ArkaIcons.check, ArkaTileColor.green)),
          TypeChoice('concern', 'Has a concern', LeadTile(ArkaIcons.warning, ArkaTileColor.yellow)),
          TypeChoice('did_not_happen', 'Did not happen', LeadTile(ArkaIcons.close, ArkaTileColor.red)),
          TypeChoice('no_answer', 'No answer', LeadTile(LeadIcons.callMissed, ArkaTileColor.gray)),
        ],
      ),
      if (_result == 'concern') ...[
        const ArkaLabel('Concern'),
        ArkaChips(children: [
          for (final e in concernWords.entries)
            ArkaChip(e.value, state: _concern == e.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() {
              _concern = e.key;
              _error = null;
            })),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaTextArea(hint: 'Her words, one line', controller: _note, lines: 1),
        ),
      ],
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaButton('Save', block: true, onPressed: !ready || _busy ? null : _save),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ Part 3: Ask for a cover call

/// Ask for a cover call on [task]: why, and by when. The office calls once; the lead stays yours.
Future<void> openCoverAsk(BuildContext context, LeadPage page, LeadTask task) async {
  final saved = await showLeadSheet<String>(context, builder: (_) => CoverAskSheet(page: page, task: task));
  if (saved != null && context.mounted) leadToast(context, saved);
}

class CoverAskSheet extends ConsumerStatefulWidget {
  const CoverAskSheet({super.key, required this.page, required this.task});

  final LeadPage page;
  final LeadTask task;

  @override
  ConsumerState<CoverAskSheet> createState() => _CoverAskSheetState();
}

class _CoverAskSheetState extends ConsumerState<CoverAskSheet> {
  String? _why;
  int? _by;
  bool _busy = false;
  String? _error;

  /// By when: today at 6 pm (before 5 pm), tomorrow at 1 pm, tomorrow at 6 pm.
  List<(String, DateTime)> _byWhen(DateTime now) {
    final today = OfficeTime.todayOf(now);
    final next = OfficeTime.nextWorkingDay(today);
    return [
      if (OfficeTime.wall(now).hour < 17) ('Today, 6 pm', OfficeTime.at(today, 18, 0)),
      ('${capital(OfficeTime.dayWord(next, now: now))}, 1 pm', OfficeTime.at(next, 13, 0)),
      ('${capital(OfficeTime.dayWord(next, now: now))}, 6 pm', OfficeTime.at(next, 18, 0)),
    ];
  }

  Future<void> _save(List<(String, DateTime)> options) async {
    if (_why == null || _by == null) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final to = coverName(widget.page.lead, meId: ref.read(meProvider).valueOrNull?.id);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leadsRepositoryProvider).coverAsk(widget.task.id, _why!, options[_by!].$2);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop('$to calls ${widget.page.lead.firstName} by ${options[_by!].$1.toLowerCase()}. The lead stays yours.');
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final options = _byWhen(now);
    final lead = widget.page.lead;
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Ask for a cover call', line: lead.name),
      const ArkaLabel('Why'),
      ArkaGroup(children: [
        for (final e in coverWhy.entries)
          ArkaCell(
            leading: ArkaCheck(state: _why == e.key ? ArkaCheckState.done : ArkaCheckState.open),
            title: e.value,
            titleStyle: ArkaType.titleSmall,
            dense: true,
            onTap: () => setState(() => _why = e.key),
          ),
      ]),
      const ArkaLabel('By when'),
      ArkaChips(children: [
        for (var i = 0; i < options.length; i++)
          ArkaChip(options[i].$1, state: _by == i ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _by = i)),
      ]),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaButton('Ask', block: true, onPressed: _why == null || _by == null || _busy ? null : () => _save(options)),
      ),
    ]);
  }
}

/// Who makes the office's calls on a lead: its telecaller (Anjali), else the office.
String coverName(LeadRow lead, {String? meId}) {
  final name = (lead.telecallerName ?? '').trim();
  if (name.isEmpty || lead.telecallerId == meId) return 'The office';
  return name.split(' ').first;
}

// ------------------------------------------------------------------ Part 4: Give up the lead

/// Give up the lead: rare and on purpose, with the reason. It goes to the office, who gives it on or keeps it.
Future<void> openGiveUp(BuildContext context, LeadPage page) async {
  final saved = await showLeadSheet<String>(context, builder: (_) => GiveUpSheet(page: page));
  if (saved != null && context.mounted) leadToast(context, saved);
}

class GiveUpSheet extends ConsumerStatefulWidget {
  const GiveUpSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<GiveUpSheet> createState() => _GiveUpSheetState();
}

class _GiveUpSheetState extends ConsumerState<GiveUpSheet> {
  String? _why;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final note = _note.text.trim();
    if (_why == null) return;
    if (_why == 'other' && note.isEmpty) {
      setState(() => _error = 'Why, in a few words.');
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final to = coverName(widget.page.lead, meId: ref.read(meProvider).valueOrNull?.id);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leadsRepositoryProvider).giveUp(widget.page.lead.id, _why!, note: note.isEmpty ? null : note);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop('Given up. ${widget.page.lead.firstName} is with ${to == 'The office' ? 'the office' : to} now.');
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Give up the lead', line: lead.name),
      const ArkaLabel('Why'),
      ArkaGroup(children: [
        for (final e in giveUpWhy.entries)
          ArkaCell(
            leading: ArkaCheck(state: _why == e.key ? ArkaCheckState.done : ArkaCheckState.open),
            title: e.value,
            titleStyle: ArkaType.titleSmall,
            dense: true,
            onTap: () => setState(() {
              _why = e.key;
              _error = null;
            }),
          ),
      ]),
      if (_why == 'other')
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaTextArea(hint: 'Why, in a few words', controller: _note, lines: 2),
        ),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      const ArkaGap(14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaButton('Give up', kind: ArkaButtonKind.red, block: true, onPressed: _why == null || _busy ? null : _save),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ on the lead page

/// The brief, two lines, under the lead's name (section 25, Part 2). Nothing when there is nothing to say.
class LeadBrief extends ConsumerWidget {
  const LeadBrief(this.page, {super.key, this.wide = false});

  final LeadPage page;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final lines = leadBrief(page, now: now, nameOf: (id) => staff?.nameOf(id) ?? 'Someone');
    if (lines.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final l in lines) Text(l, style: (wide ? ArkaType.winSub : ArkaType.sub).copyWith(color: ArkaColors.ink2), maxLines: 1, overflow: TextOverflow.ellipsis),
      ]),
    );
  }
}

/// The feedback call this person makes on the lead: one row with Open (section 25, Part 1).
class FeedbackDueRow extends ConsumerWidget {
  const FeedbackDueRow(this.page, {super.key, this.wide = false});

  final LeadPage page;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final task = myFeedbackTask(page, meId: meId);
    if (task == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final late = task.dueAt.isBefore(now);
    final card = ArkaCell(
      leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.green),
      title: 'Visit feedback',
      titleStyle: ArkaType.titleSmall,
      subtitle: '${late ? 'Late since' : 'Due'} ${OfficeTime.dayAndTime(task.dueAt, now: now)}',
      trailing: ArkaButton('Open', small: true, onPressed: () => openVisitFeedback(context, page, task)),
      onTap: () => openVisitFeedback(context, page, task),
    );
    return Padding(
      padding: EdgeInsets.only(top: wide ? 0 : 12),
      child: ArkaGroup(children: [card]),
    );
  }
}
