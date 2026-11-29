import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import '../people/people_repository.dart' show myRightsProvider;
import 'lead_actions.dart';
import 'lead_icons.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

// Build 19 (solution, section 24): Arka plans, people report. The next action's own button does the step; when
// it cannot be done today, Can't today offers only the honest levers: the customer asked for another day (after a
// talk), my day is full (once), waiting on our side (only with our work open), and Hand back. The CEO (leads.all)
// may still change the step, counted.

/// A talk with the customer in the last 24 hours, as the lead page shows it: a Connected or call-back call, the
/// visit met, an office visit while checked in at the office, or the customer's WhatsApp. The database decides.
bool talkedLately(LeadPage page, {required DateTime now}) {
  final since = now.subtract(const Duration(hours: 24));
  for (final t in page.timeline) {
    if (t.at.isBefore(since)) continue;
    final talk = switch (t.kind) {
      'call' => t.result == 'talked' || t.result == 'call_back',
      'visit' || 'survey' => t.result == 'met',
      'office_visit' => t.detail['checked_in'] == true,
      'whatsapp' => t.detail['from'] == 'customer' || t.tags.contains('replied_whatsapp'),
      _ => false,
    };
    if (talk) return true;
  }
  return false;
}

/// Whom a lead goes back to: its telecaller (Anjali), else the office.
String handBackName(LeadRow lead, {String? meId}) {
  final name = (lead.telecallerName ?? '').trim();
  if (name.isEmpty || lead.telecallerId == meId) return 'the office';
  return name.split(' ').first;
}

/// The reasons to hand a lead back, in their order on the sheet.
const handBackReasons = <String, String>{
  'cant_reach': "Can't reach them",
  'wants_other': 'The customer wants someone else',
  'language': 'Language',
  'too_far': 'Too far',
  'too_busy': 'Too busy',
  'other': 'Something else',
};

/// Can't today, from the next action card.
Future<void> openCantToday(BuildContext context, LeadPage page, LeadTask task) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final now = container.read(clockProvider)();
  final rights = LeadRights(container.read(myRightsProvider).valueOrNull ?? const <String>{});
  final meId = container.read(meProvider).valueOrNull?.id;
  final lead = page.lead;
  final talked = talkedLately(page, now: now);
  final usedMine = task.movedByUs > 0;
  // my day is full speaks of today: a follow-up due on a later day has nothing to move yet
  final dueToday = !OfficeTime.todayOf(task.dueAt).isAfter(OfficeTime.todayOf(now));
  final work = firstOr(page.tasks, (t) => t.id != task.id && (t.kind == 'quote' || t.kind == 'site_check'));
  final tomorrow = OfficeTime.nextWorkingDay(OfficeTime.todayOf(now));
  final due = OfficeTime.wall(task.dueAt);
  final mineAt = OfficeTime.at(tomorrow, due.hour < 10 || due.hour > 18 ? 11 : due.hour, due.hour < 10 || due.hour > 18 ? 0 : due.minute);
  final lateFrom = task.dueDay.isBefore(now) ? ' It stays late from ${OfficeTime.shortDay(task.dueDay)}.' : '';
  final to = handBackName(lead, meId: meId);

  final picked = await showLeadSheet<String>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: "Can't today?", line: '${task.isCall ? 'Call ${lead.firstName}' : shortStep(task.title, lead.name)} · ${OfficeTime.dayAndTime(task.dueAt, now: now)}'),
      const ArkaGap(14),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.calendarCheck, color: ArkaTileColor.green),
          title: 'The customer asked for another day',
          titleStyle: ArkaType.titleSmall,
          subtitle: talked ? 'The day ${lead.firstName} gave, up to 30 days' : 'Call first: a talk in the last 24 hours lets the customer set the day',
          trailing: talked ? const ArkaChevron() : ArkaButton('Call', icon: ArkaIcons.call, small: true, kind: ArkaButtonKind.tint, onPressed: () => Navigator.pop(sheet, 'call')),
          onTap: () => Navigator.pop(sheet, talked ? 'customer' : 'call'),
        ),
        if (dueToday)
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.clock, color: usedMine ? ArkaTileColor.softGray : ArkaTileColor.yellow),
            title: 'My day is full',
            titleStyle: ArkaType.titleSmall,
            subtitle: usedMine ? 'Used once already. Call, or hand it back.' : '${OfficeTime.dayAndTime(mineAt, now: now)}, once.$lateFrom',
            trailing: usedMine ? null : const ArkaChevron(),
            onTap: usedMine ? null : () => Navigator.pop(sheet, 'mine'),
          ),
        if (work != null)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.indigo),
            title: 'Waiting on our side',
            titleStyle: ArkaType.titleSmall,
            subtitle: work.kind == 'quote' ? 'It comes back when the quote is ready' : 'It comes back when the technical check is done',
            trailing: const ArkaChevron(),
            onTap: () => Navigator.pop(sheet, 'waiting'),
          ),
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.handOver, color: ArkaTileColor.softBlue),
          title: 'Hand back to $to',
          titleStyle: ArkaType.titleSmall,
          subtitle: 'Take it, or try once',
          trailing: const ArkaChevron(),
          onTap: () => Navigator.pop(sheet, 'hand_back'),
        ),
        if (rights.seesAll)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.edit, color: ArkaTileColor.softGray),
            title: 'Change the step',
            titleStyle: ArkaType.titleSmall,
            subtitle: 'Another type or time. Counted as a move.',
            trailing: const ArkaChevron(),
            onTap: () => Navigator.pop(sheet, 'change'),
          ),
      ]),
    ]),
  );
  if (picked == null || !context.mounted) return;
  // the repository is read only for a move (Call, Hand back and Change open their own flows)
  LeadsRepository repo() => container.read(leadsRepositoryProvider);
  try {
    switch (picked) {
      case 'call':
        await callLead(context, page, task: task.isCall ? task : null);
        return;
      case 'customer':
        final at = await pickMoment(context, now: now, initial: task.dueAt.isAfter(now) ? task.dueAt : null);
        if (at == null || !context.mounted) return;
        await repo().moveTask(task.id, at, 'Customer asked', kind: 'customer');
        if (context.mounted) leadToast(context, 'Moved to ${OfficeTime.dayAndTime(at, now: now)}, the day ${lead.firstName} gave.');
      case 'mine':
        await repo().moveTask(task.id, mineAt, 'My day is full', kind: 'mine');
        if (context.mounted) leadToast(context, 'Moved to ${OfficeTime.dayAndTime(mineAt, now: now)}.$lateFrom');
      case 'waiting':
        await repo().moveTask(task.id, now.add(const Duration(hours: 1)), 'Waiting on our side', kind: 'waiting');
        if (context.mounted) leadToast(context, 'Waiting on our side. It comes back when the work is done.');
      case 'hand_back':
        await openHandBack(context, page);
        return;
      case 'change':
        await changeNextAction(context, page);
        return;
    }
    refreshAfterAction(container, lead.id);
  } catch (e) {
    if (context.mounted) leadToast(context, LeadsRepository.explain(e));
  }
}

/// Hand back to Anjali: why, and how (Take it, or Try once).
Future<void> openHandBack(BuildContext context, LeadPage page) async {
  final saved = await showLeadSheet<String>(context, builder: (_) => HandBackSheet(page: page));
  if (saved != null && context.mounted) leadToast(context, saved);
}

class HandBackSheet extends ConsumerStatefulWidget {
  const HandBackSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<HandBackSheet> createState() => _HandBackSheetState();
}

class _HandBackSheetState extends ConsumerState<HandBackSheet> {
  String? _reason;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(String how, String to) async {
    final note = _note.text.trim();
    if (_reason == null) {
      setState(() => _error = 'Pick why.');
      return;
    }
    if (_reason == 'other' && note.isEmpty) {
      setState(() => _error = 'Say why in a few words.');
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leadsRepositoryProvider).handBack(widget.page.lead.id, _reason!, how: how, note: note.isEmpty ? null : note);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(how == 'take' ? 'Handed back. ${widget.page.lead.firstName} is with $to now.' : '$to will try once. What she gets comes back to you.');
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final to = handBackName(lead, meId: ref.watch(meProvider).valueOrNull?.id);
    return LeadSheetBody(children: [
      LeadSheetTitle(title: 'Hand back to $to', line: lead.name),
      const ArkaLabel('Why'),
      ArkaGroup(children: [
        for (final e in handBackReasons.entries)
          ArkaCell(
            leading: ArkaCheck(state: _reason == e.key ? ArkaCheckState.done : ArkaCheckState.open),
            title: e.value,
            titleStyle: ArkaType.titleSmall,
            dense: true,
            onTap: () => setState(() {
              _reason = e.key;
              _error = null;
            }),
          ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: ArkaTextArea(hint: _reason == 'other' ? 'Why, in a few words' : 'A few words for $to, if you like', controller: _note, lines: 2),
      ),
      const ArkaLabel('How'),
      ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.handOver, color: ArkaTileColor.blue),
          title: 'Take it',
          titleStyle: ArkaType.titleSmall,
          subtitle: 'The lead is $to\'s now. Your follow-ups on it close.',
          trailing: const ArkaChevron(),
          onTap: _busy ? null : () => _save('take', to),
        ),
        ArkaCell(
          leading: const ArkaTile(icon: LeadIcons.history, color: ArkaTileColor.softGreen),
          title: 'Try once',
          titleStyle: ArkaType.titleSmall,
          subtitle: '$to makes one round of calls. The lead stays yours, and what she gets comes back to you.',
          trailing: const ArkaChevron(),
          onTap: _busy ? null : () => _save('try', to),
        ),
      ]),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      const ArkaCaption('Handing back is counted on the scorecard.'),
    ]);
  }
}
