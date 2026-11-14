import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import '../jobs/job_access.dart';
import '../jobs/job_sections.dart';
import '../jobs/jobs_format.dart';
import 'outside_models.dart';
import 'outside_repository.dart';

// The pieces Outside work, the trip pages and the job pages share: the way to Plan a trip, the "take
// along" hint, a task's icon and tag, and finishing one task from a list.

/// The Plan a trip page, with a place, the person who goes, or a task to start from.
String planTripPath({String? place, String? staff, String? task}) {
  final q = {if (place != null) 'place': place, if (staff != null) 'staff': staff, if (task != null) 'task': task};
  return Uri(path: '/outside/plan', queryParameters: q.isEmpty ? null : q).toString();
}

/// The icon of a place: a DISCOM office, a bank branch, a portal.
IconData placeIcon(String key) => switch (placeBase(key)) {
      'torrent_office' || 'dvvnl_office' || 'dvvnl_subdivision' || 'dvvnl_division' => ArkaIcons.discom,
      'bank' => ArkaIcons.bank,
      _ => ArkaIcons.registration,
    };

/// Who sees and acts on Outside work: everyone's list for the givers, every job and View everything;
/// read only for View everything without a jobs right.
bool outsideReadOnly(Set<String> rights) => rights.contains('view.all') && !rights.contains('tasks.give') && !rights.any((r) => r.startsWith('jobs.'));

/// The tag of an outside task: late, due today, on a trip, or how long it has waited.
ArkaTag outsideTag(OutsideTask t, DateTime now, {bool sending = false}) {
  if (sending) return const ArkaTag('Waiting to send', status: ArkaStatus.cust, small: true);
  if (t.late(now)) return ArkaTag('${dayCount(Ist.daysBetween(Ist.dayOf(t.dueAt!), Ist.dayOf(now)))} late', status: ArkaStatus.late, small: true);
  if (t.dueBy(now)) return const ArkaTag('Due today', status: ArkaStatus.cust, small: true);
  if (t.onTrip) return const ArkaTag('On a trip', status: ArkaStatus.mint, small: true);
  if (t.dueAt != null) return ArkaTag('By ${shortDate(Ist.dayOf(t.dueAt!), now: now)}', status: ArkaStatus.wait, small: true);
  return ArkaTag(t.waitingDays == null ? 'Open' : 'Day ${t.waitingDays}', status: ArkaStatus.wait, small: true);
}

/// The line under an outside task: the customer and job, what to carry, days waiting, whose it is.
String outsideLine(OutsideTask t, {bool owner = false}) => [
      '${t.customer} · ${t.jobNoText}',
      if (t.carry.isNotEmpty) 'carry ${joinAnd(t.carry)}',
      if (t.waitingDays != null && t.waitingDays! > 0) 'waiting ${dayCount(t.waitingDays!)}',
      if (owner && t.ownerName != null) t.ownerName!,
    ].join(' · ');

/// The "take along" hint (note 40): when one of your tasks at a place is open, what else is open there.
/// A task never waits for a trip; this only pulls the others forward.
class TakeAlongHint extends ConsumerWidget {
  const TakeAlongHint({super.key, required this.taskId, this.onPlan, this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final String taskId;
  final VoidCallback? onPlan;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final along = ref.watch(outsideAlongProvider(taskId)).valueOrNull ?? const <OutsideTask>[];
    if (along.isEmpty) return const SizedBox.shrink();
    final place = along.first.placeName;
    final shown = [for (final t in along.take(3)) '${t.stepTitle} for ${firstName(t.customer)}'];
    final more = along.length - shown.length;
    return ArkaCard(
      margin: margin,
      color: ArkaColors.mint,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(placeIcon(along.first.placeKey), size: 18, color: ArkaColors.tintDark),
          const SizedBox(width: 8),
          Expanded(child: Text('${along.length} more open at $place: take ${along.length == 1 ? 'it' : 'them'} along?', style: ArkaType.titleBold.copyWith(color: ArkaColors.tintDark))),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('${joinAnd(shown)}${more > 0 ? ' and $more more' : ''}.', style: ArkaType.sub.copyWith(color: ArkaColors.tintDark)),
        ),
        if (onPlan != null) Padding(padding: const EdgeInsets.only(top: 10), child: ArkaButton('Plan a trip', icon: ArkaIcons.place, kind: ArkaButtonKind.white, small: true, onPressed: onPlan)),
      ]),
    );
  }
}

/// Finishes one outside task from a list: opens its job, then its step's own action (Done with its
/// proof, or Check now), as on the job page. Tells why when it cannot be done from here.
Future<void> finishOutsideTask(BuildContext context, WidgetRef ref, {required String jobId, required String? stepId, required DateTime now}) async {
  final messenger = ScaffoldMessenger.of(context);
  final c = await loadJobContext(ref, jobId, now);
  if (!context.mounted) return;
  if (c == null) {
    messenger.showSnackBar(const SnackBar(content: Text('The job could not open. Check the network and try again.')));
    return;
  }
  final step = c.detail.steps.where((s) => s.id == stepId).firstOrNull;
  if (step == null || !step.isTodo) {
    messenger.showSnackBar(const SnackBar(content: Text('This step is already done.')));
    return;
  }
  if (!c.canDoStep(step)) {
    final hold = c.detail.holdOf(step.id);
    messenger.showSnackBar(SnackBar(
      content: Text(hold != null
          ? 'An open issue holds this step: ${c.name(hold.fixerId)} fixes it first.'
          : (c.sending(step) ? 'Done on this phone already: it goes up when the network returns.' : 'This step is ${c.name(step.ownerId)}\'s to do.')),
    ));
    return;
  }
  doStep(context, c, step);
}
