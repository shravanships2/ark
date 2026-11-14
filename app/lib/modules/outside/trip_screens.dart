import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../jobs/job_sheets.dart';
import '../jobs/job_waits.dart';
import '../jobs/jobs_format.dart';
import '../jobs/jobs_models.dart';
import '../jobs/jobs_repository.dart';
import '../jobs/jobs_widgets.dart';
import '../people/people_repository.dart';
import 'outside_models.dart';
import 'outside_repository.dart';
import 'outside_widgets.dart';

// Trips (testing note 40): Plan a trip ticks one task or many at one place and shows one carry list for
// all of them; the trip page finishes each task on its own, then Trip done. Pull forward, never hold
// back: a task never waits for a trip.

/// The carry list of a trip, customer by customer: "Kavita Rawat · STG-2026-045" with its things.
List<({String who, List<String> items})> carryByCustomer(List<OutsideTask> tasks) {
  final out = <String, List<String>>{};
  for (final l in carryList(tasks)) {
    out.putIfAbsent('${l.customer} · ${l.jobNo}', () => []).add(l.item);
  }
  return [for (final e in out.entries) (who: e.key, items: e.value)];
}

Widget _carryGroup(List<OutsideTask> tasks) {
  final lines = carryByCustomer(tasks);
  if (lines.isEmpty) {
    return const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.softGray), title: 'Nothing to carry', subtitle: 'None of these tasks names a file or an amount', dense: true)]);
  }
  return ArkaGroup(children: [
    for (final l in lines)
      ArkaCell(leading: const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.purple), title: joinAnd(l.items), titleStyle: ArkaType.titleSmall, subtitle: l.who, dense: true),
  ]);
}

/// Plan a trip: where, who goes (anyone for a giver), which day, the tasks at that place to take (your
/// own; anyone's for a giver, which gives them to the person going for the trip), and one carry list.
class PlanTripScreen extends ConsumerStatefulWidget {
  const PlanTripScreen({super.key, this.place, this.staff, this.task});

  final String? place;
  final String? staff;
  final String? task;

  @override
  ConsumerState<PlanTripScreen> createState() => _PlanTripScreenState();
}

class _PlanTripScreenState extends ConsumerState<PlanTripScreen> {
  String? _place;
  String? _staff;
  DateTime? _day;
  Set<String>? _ticked;
  bool _saving = false;
  String? _problem;

  Future<void> _save(TripPlan plan, {required bool giver, required DateTime now}) async {
    final wrong = plan.problem(mayGive: giver, today: Ist.dayOf(now));
    if (wrong != null) return setState(() => _problem = wrong);
    if (_saving) return;
    setState(() {
      _saving = true;
      _problem = null;
    });
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    try {
      final id = await ref.read(outsideRepositoryProvider).plan(plan);
      reloadOutside(container);
      final given = plan.given.length;
      messenger.showSnackBar(SnackBar(content: Text('Trip planned: ${plan.tasks.length == 1 ? '1 task' : '${plan.tasks.length} tasks'}${given > 0 ? ', $given given for the trip' : ''}.')));
      router.go(id == null ? '/outside' : '/outside/trip/$id');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _problem = JobsRepository.explain(e, const {'not_allowed': 'Other people\'s tasks go on a trip only through "Give tasks and plan trips".'});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final staff = ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{};
    final giver = mayGive(rights) && !outsideReadOnly(rights);
    final wide = ArkaFrame.isWide(context);
    final work = me == null ? const AsyncValue<List<OutsideTask>>.loading() : ref.watch(outsideWorkProvider(giver ? null : me.id));

    Widget frame(List<Widget> children) => wide
        ? WinNarrow(title: 'Plan a trip', crumb: const WinCrumb(first: 'Outside work', firstPath: '/outside', name: 'Plan a trip'), children: children)
        : ArkaPage(
            navBar: ArkaNavBar(back: 'Outside', title: 'Plan a trip', onBack: () => context.canPop() ? context.pop() : context.go('/outside')),
            children: [const ArkaGap(6), ...children],
          );

    return work.when(
      loading: () => frame(const [LoadingCell('Looking at the outside work', icon: ArkaIcons.place)]),
      error: (e, _) => frame([ErrorCell(title: 'Outside work could not load', error: e)]),
      data: (all) {
        final groups = groupByPlace(all);
        final row = all.where((t) => t.taskId == widget.task).firstOrNull;
        final place = _place ?? widget.place ?? row?.placeKey ?? (groups.isEmpty ? null : groups.first.key);
        final goer = _staff ?? widget.staff ?? me?.id;
        final group = groups.where((g) => g.key == place).firstOrNull;
        final offered = [for (final t in group?.tasks ?? const <OutsideTask>[]) if (!t.onTrip && (giver || t.mine(me?.id))) t];
        final ticked = _ticked ??
            (row != null && row.placeKey == place ? {row.taskId} : {for (final t in offered) if (t.ownerId == goer) t.taskId});
        final chosen = [for (final t in offered) if (ticked.contains(t.taskId)) t];
        final day = _day ?? Ist.dayOf(now);
        final plan = TripPlan(staffId: goer ?? '', placeKey: place ?? '', day: day, tasks: chosen);
        final today = Ist.dayOf(now);
        final tomorrow = officeDay(today.add(const Duration(days: 1)));
        final people = [for (final s in staff.values) if (s.active && !s.roleKeys.contains('founder')) s]..sort((a, b) => a.name.compareTo(b.name));
        if (groups.isEmpty) {
          return frame(const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nothing open outside', subtitle: 'A trip needs an open task at a DISCOM office, a bank or a portal')])]);
        }
        return frame([
          const ArkaLabel('Where'),
          ArkaChips(padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: [
            for (final g in groups)
              ArkaChip('${g.name} ${g.free.length}', icon: placeIcon(g.key), state: g.key == place ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() {
                    _place = g.key;
                    _ticked = null;
                  })),
          ]),
          if (giver) ...[
            const ArkaLabel('Who goes'),
            ArkaChips(padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: [
              for (final p in people) ArkaChip(p.id == me?.id ? '${p.name} (you)' : p.name, state: p.id == goer ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _staff = p.id)),
            ]),
          ],
          const ArkaLabel('When'),
          ArkaChips(padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: [
            ArkaChip('Today', state: day == today ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _day = today)),
            ArkaChip('Tomorrow · ${shortDate(tomorrow, now: now)}', state: day == tomorrow ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _day = tomorrow)),
            ArkaChip(
              day != today && day != tomorrow ? dayWords(day, now: now) : 'A date',
              icon: ArkaIcons.visits,
              state: day != today && day != tomorrow ? ArkaChipState.selected : ArkaChipState.plain,
              onTap: () async {
                final d = await pickOfficeDate(context, initial: day, first: today, now: now);
                if (d != null && mounted) setState(() => _day = d);
              },
            ),
          ]),
          ArkaLabel('Tasks at ${group?.name ?? 'this place'}', trailing: Text('${chosen.length} of ${offered.length} ticked', style: ArkaType.label)),
          ArkaGroup(children: [
            if (offered.isEmpty)
              const ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Nothing free here', subtitle: 'Every open task at this place is on a trip already')
            else
              for (final t in offered)
                StepCell(
                  check: ticked.contains(t.taskId) ? ArkaCheckState.done : ArkaCheckState.open,
                  title: t.stepTitle,
                  line: [
                    outsideLine(t, owner: giver),
                    if (t.ownerId != null && t.ownerId != goer && ticked.contains(t.taskId)) 'given to ${staff[goer]?.name ?? 'them'} for the trip',
                  ].join(' · '),
                  trailing: outsideTag(t, now),
                  minHeight: 64,
                  onTap: () => setState(() {
                    final next = {...ticked};
                    if (!next.remove(t.taskId)) next.add(t.taskId);
                    _ticked = next;
                  }),
                ),
          ]),
          const ArkaLabel('One carry list'),
          _carryGroup(chosen),
          ArkaCaption(
              'A task never waits for a trip: what is due is on My Day by itself. Each task is still finished on its own with its proof.${plan.given.isNotEmpty ? ' The tasks of other people are given to ${staff[goer]?.name ?? 'the person going'} for this trip, and their owners are told.' : ''}'),
          ProblemNote(_problem),
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? 0 : 16, 14, wide ? 0 : 16, 0),
            child: ArkaButton(_saving ? 'Saving' : 'Plan the trip', icon: ArkaIcons.place, block: true, onPressed: _saving ? null : () => _save(plan, giver: giver, now: now)),
          ),
          const ArkaGap(24),
        ]);
      },
    );
  }
}

/// One trip: where, when, who; one carry list; each task finished on its own (Do it opens its step's
/// action, as on the job page); then Trip done. Tasks not finished stay on their owners' lists.
class TripScreen extends ConsumerWidget {
  const TripScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final staff = ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{};
    final readOnly = outsideReadOnly(rights);
    final wide = ArkaFrame.isWide(context);
    final detail = ref.watch(tripDetailProvider(id));
    Future<void> refresh() async {
      ref.invalidate(tripDetailProvider(id));
      try {
        await ref.read(tripDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    Widget frame(String title, List<Widget> children) => wide
        ? WinNarrow(title: title, crumb: WinCrumb(first: 'Outside work', firstPath: '/outside', name: title), onRefresh: refresh, actions: [RefreshButton(onPressed: refresh)], children: children)
        : ArkaPage(
            navBar: ArkaNavBar(back: 'Outside', title: 'Trip', onBack: () => context.canPop() ? context.pop() : context.go('/outside')),
            onRefresh: refresh,
            children: [const ArkaGap(6), ...children],
          );

    return detail.when(
      loading: () => frame('Trip', const [LoadingCell('Opening the trip', icon: ArkaIcons.place)]),
      error: (e, _) => frame('Trip', [ErrorCell(title: 'The trip could not load', error: e, onRetry: refresh)]),
      data: (d) {
        if (d == null) {
          return frame('Trip', const [ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list', subtitle: 'This trip is done, or it is someone else\'s')])]);
        }
        final trip = d.trip;
        final who = staff[trip.staffId]?.name ?? 'Someone';
        final mineTrip = me != null && trip.staffId == me.id;
        final canAct = !readOnly && trip.open && (mineTrip || mayGive(rights));
        final open = [for (final t in d.tasks) if (!t.done) t];
        final rows = [for (final t in open) if (t.row != null) t.row!];
        return frame('Trip to ${trip.placeName}', [
          ArkaCard(
            child: Row(children: [
              ArkaTile(icon: placeIcon(trip.placeKey), color: ArkaTileColor.soft, large: true),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Trip to ${trip.placeName}', style: ArkaType.cardName),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text([dayWords(trip.day, now: now), mineTrip ? 'you go' : '$who goes', '${d.doneCount} of ${d.tasks.length} done'].join(' · '), style: ArkaType.sub),
                  ),
                ]),
              ),
              if (!trip.open) const ArkaTag('Done', status: ArkaStatus.ok, small: true),
            ]),
          ),
          if (open.isNotEmpty) ...[
            const ArkaLabel('Carry'),
            _carryGroup(rows),
          ],
          ArkaLabel('Tasks', trailing: Text('${d.doneCount} of ${d.tasks.length} done', style: ArkaType.label)),
          ArkaGroup(children: [
            if (d.tasks.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'No tasks on this trip'),
            for (final t in d.tasks)
              StepCell(
                check: t.done ? ArkaCheckState.done : ArkaCheckState.open,
                title: t.title,
                line: [
                  if (t.customer != null) '${t.customer} · ${jobNoWords(t.jobNo ?? '')}',
                  if (t.done) 'done${t.doneAt == null ? '' : ' ${momentWords(t.doneAt, now: now)}'}' else if (t.row?.carry.isNotEmpty ?? false) 'carry ${joinAnd(t.row!.carry)}',
                  if (!t.done && t.ownerId != null && t.ownerId != trip.staffId) staff[t.ownerId]?.name ?? '',
                ].where((x) => x.isNotEmpty).join(' · '),
                minHeight: 64,
                trailing: !readOnly && t.open && me != null && t.ownerId == me.id && t.jobId != null
                    ? ArkaButton('Do it', kind: ArkaButtonKind.tint, small: true, onPressed: () => finishOutsideTask(context, ref, jobId: t.jobId!, stepId: t.stepId, now: now))
                    : null,
                onTap: t.jobId == null ? null : () => context.push('/jobs/${t.jobId}'),
              ),
          ]),
          ArkaCaption(open.isEmpty
              ? 'Every task is done.'
              : 'Each task is finished on its own, with its proof. A wait that goes on gets Still waiting with its next date; a problem, an issue. What is not finished stays on its owner\'s list with its own date.'),
          if (canAct)
            Padding(
              padding: EdgeInsets.fromLTRB(wide ? 0 : 16, 14, wide ? 0 : 16, 0),
              child: ArkaButton('Trip done', icon: ArkaIcons.check, block: true, onPressed: () => _done(context, ref, trip, open.length)),
            ),
          const ArkaGap(24),
        ]);
      },
    );
  }

  Future<void> _done(BuildContext context, WidgetRef ref, Trip trip, int left) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final ok = await showArkaSheet<bool>(
      context,
      builder: (_) => ConfirmSheet(
        title: 'Trip done',
        subtitle: trip.placeName,
        words: left == 0
            ? 'Every task of this trip is done.'
            : '${left == 1 ? '1 task is' : '$left tasks are'} not finished: ${left == 1 ? 'it stays' : 'they stay'} on the owner\'s list with ${left == 1 ? 'its' : 'their'} own date.',
        save: 'Trip done',
        action: () => ref.read(outsideRepositoryProvider).done(trip.id),
      ),
    );
    if (ok != true) return;
    reloadOutside(container);
    messenger.showSnackBar(const SnackBar(content: Text('Trip done.')));
    router.go('/outside');
  }
}
