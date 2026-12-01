import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import '../people/people_repository.dart' show myRightsProvider;
import 'lead_actions.dart';
import 'lead_after_visit.dart' show coverName, openCoverAsk;
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

// Build 19 (solution, section 24): Arka plans, people report. The next action's own button does the step; when
// it cannot be done today, Can't today offers only the honest levers: the customer asked for another day (after a
// talk), my day is full (once), waiting on our side (only with our work open), and, since Build 20 (section 25),
// Ask for a cover call in place of Hand back. The CEO (leads.all) may still change the step, counted.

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
  final to = coverName(lead, meId: meId);
  final covered = task.coveredAt(now);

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
            subtitle: usedMine ? 'Used once already. Call, or ask for a cover call.' : '${OfficeTime.dayAndTime(mineAt, now: now)}, once.$lateFrom',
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
        if (task.canCover)
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.handOver, color: covered ? ArkaTileColor.softGray : ArkaTileColor.softBlue),
            title: covered ? 'Cover call asked' : 'Ask for a cover call',
            titleStyle: ArkaType.titleSmall,
            subtitle: covered ? '$to calls by ${OfficeTime.dayAndTime(task.coverUntil ?? task.dueAt, now: now)}' : '$to calls once. The lead stays yours.',
            trailing: covered ? null : const ArkaChevron(),
            onTap: covered ? null : () => Navigator.pop(sheet, 'cover'),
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
  // the repository is read only for a move (Call, the cover call and Change open their own flows)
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
      case 'cover':
        await openCoverAsk(context, page, task);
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
