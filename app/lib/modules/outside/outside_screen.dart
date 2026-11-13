import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../jobs/job_issues.dart';
import '../jobs/job_outbox.dart';
import '../jobs/job_waits.dart';
import '../jobs/jobs_format.dart';
import '../jobs/jobs_models.dart';
import '../jobs/jobs_repository.dart';
import '../jobs/jobs_widgets.dart';
import '../people/people_repository.dart';
import 'outside_models.dart';
import 'outside_repository.dart';
import 'outside_widgets.dart';

/// Outside work (testing note 40): the open tasks that happen somewhere else, grouped by place by
/// themselves (the Torrent office, the DVVNL office, each bank branch, the portals), each with the
/// customer and job, what to do, what to carry, days waiting and the do-by date; the trips planned; and
/// Plan a trip for a place. Everyone sees their own; the holders of "Give tasks and plan trips", every
/// job or View everything see everyone's, as "where jobs are stuck".
class OutsideScreen extends ConsumerStatefulWidget {
  const OutsideScreen({super.key});

  @override
  ConsumerState<OutsideScreen> createState() => _OutsideScreenState();
}

/// Whose list: the signed-in person's, everyone's, or one person's.
enum _Who { mine, everyone }

class _OutsideScreenState extends ConsumerState<OutsideScreen> {
  _Who? _who;
  String _person = '';

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final staff = ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{};
    final outbox = ref.watch(jobOutboxItemsProvider);
    ref.watch(jobStepOutboxProvider);
    final everyoneAllowed = seesEveryonesWork(rights);
    final readOnly = outsideReadOnly(rights);
    final who = everyoneAllowed ? (_who ?? (readOnly || !rights.contains('jobs.assigned') ? _Who.everyone : _Who.mine)) : _Who.mine;
    final wide = ArkaFrame.isWide(context);
    final staffKey = who == _Who.everyone ? null : me?.id;
    final work = me == null && who == _Who.mine ? const AsyncValue<List<OutsideTask>>.loading() : ref.watch(outsideWorkProvider(staffKey));
    final trips = ref.watch(tripsProvider).valueOrNull ?? const <Trip>[];
    final sending = {for (final i in outbox) if (!i.refused) '${i.payload['step_id']}'};

    Future<void> refresh() async {
      reloadOutside(ProviderScope.containerOf(context, listen: false));
      try {
        await ref.read(outsideWorkProvider(staffKey).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/more');
      }
    }

    final segmented = everyoneAllowed
        ? ArkaSegmented<_Who>(
            compact: wide,
            margin: wide ? EdgeInsets.zero : null,
            items: const [ArkaSegment(_Who.mine, 'Mine'), ArkaSegment(_Who.everyone, 'Everyone')],
            selected: who,
            onSelect: (v) => setState(() {
              _who = v;
              _person = '';
            }),
          )
        : null;

    return work.when(
      loading: () => _frame(context, wide: wide, now: now, back: back, refresh: refresh, segmented: segmented, children: const [LoadingCell('Looking at the outside work', icon: ArkaIcons.place)]),
      error: (e, _) => _frame(context, wide: wide, now: now, back: back, refresh: refresh, segmented: segmented, children: [ErrorCell(title: 'Outside work could not load', error: e, onRetry: refresh)]),
      data: (all) {
        final people = <String, String>{};
        for (final t in all) {
          if (t.ownerId != null) people[t.ownerId!] = t.ownerName ?? staff[t.ownerId]?.name ?? 'Someone';
        }
        final shown = [for (final t in all) if (_person.isEmpty || t.ownerId == _person) t];
        final groups = groupByPlace(shown);
        final mayGiveAll = mayGive(rights) && !readOnly;
        final view = _View(
          now: now,
          meId: me?.id,
          tasks: shown,
          groups: groups,
          trips: [for (final t in trips) if (who == _Who.everyone || t.staffId == me?.id) t],
          staff: staff,
          showOwner: who == _Who.everyone,
          readOnly: readOnly,
          mayGive: mayGiveAll,
          sending: sending,
        );
        final personChips = who == _Who.everyone && people.length > 1
            ? ArkaChips(padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: [
                ArkaChip('Everyone ${all.length}', state: _person.isEmpty ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _person = '')),
                for (final p in (people.entries.toList()..sort((a, b) => a.value.compareTo(b.value))))
                  ArkaChip('${p.value} ${all.where((t) => t.ownerId == p.key).length}', state: _person == p.key ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _person = _person == p.key ? '' : p.key)),
              ])
            : null;
        return wide
            ? _frame(context, wide: true, now: now, back: back, refresh: refresh, segmented: segmented, sub: view.sub, children: [
                ArkaKpiRow(columns: 4, children: [
                  ArkaKpi(label: 'Open outside', number: '${shown.length}', small: groups.length == 1 ? 'at 1 place' : 'at ${groups.length} places'),
                  ArkaKpi(label: 'Due today or late', number: '${view.dueCount}', look: view.lateCount > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain, small: view.lateCount > 0 ? '${view.lateCount} late' : null),
                  ArkaKpi(label: 'Waiting longest', number: dayCount(view.longest), small: view.longestAt),
                  ArkaKpi(label: 'Trips planned', number: '${view.trips.length}', look: ArkaKpiLook.green),
                ]),
                if (personChips != null) personChips,
                ArkaWinColumns(flex: const [3, 2], children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (groups.isEmpty) ArkaWinCard(children: [Text(view.emptyWords, style: ArkaType.winBody)]),
                    for (final g in groups) ...[_WinPlaceCard(view: view, group: g), const SizedBox(height: 16)],
                  ]),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    _WinTripsCard(view: view),
                    const SizedBox(height: 16),
                    ArkaWinCard(title: 'How it works', children: [Text(view.howWords, style: ArkaType.winBody)]),
                  ]),
                ]),
              ])
            : _frame(context, wide: false, now: now, back: back, refresh: refresh, segmented: segmented, children: [
                if (personChips != null) ...[const ArkaGap(10), personChips],
                const ArkaGap(14),
                ArkaWidgetGrid(children: [
                  ArkaWidget(number: '${shown.length}', label: groups.length == 1 ? 'Open at 1 place' : 'Open at ${groups.length} places'),
                  ArkaWidget(number: '${view.dueCount}', label: 'Due today or late', look: view.lateCount > 0 ? ArkaWidgetLook.red : ArkaWidgetLook.plain),
                  ArkaWidget(number: '${view.trips.length}', label: view.trips.length == 1 ? 'Trip planned' : 'Trips planned'),
                ]),
                if (view.trips.isNotEmpty) ...[
                  const ArkaLabel('Trips'),
                  ArkaGroup(children: [for (final t in view.trips) _TripCell(view: view, trip: t)]),
                ],
                if (groups.isEmpty) ...[
                  const ArkaGap(14),
                  ArkaGroup(children: [ArkaCell(leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft), title: 'Nothing open outside', subtitle: view.emptyWords)]),
                ],
                for (final g in groups) ..._phoneGroup(context, view, g),
                ArkaCaption(view.howWords),
              ]);
      },
    );
  }

  Widget _frame(
    BuildContext context, {
    required bool wide,
    required DateTime now,
    required VoidCallback back,
    required Future<void> Function() refresh,
    required List<Widget> children,
    Widget? segmented,
    String? sub,
  }) {
    if (wide) {
      return ArkaWinPage(onRefresh: refresh, children: [
        ArkaTop(title: 'Outside work', sub: sub ?? DateFormat('EEEE, d MMMM').format(Ist.of(now)), actions: [if (segmented != null) segmented, RefreshButton(onPressed: refresh)]),
        ...children,
      ]);
    }
    return ArkaPage(
      navBar: ArkaNavBar(back: 'Back', title: 'Outside work', onBack: back),
      onRefresh: refresh,
      children: [if (segmented != null) ...[const ArkaGap(8), segmented], ...children],
    );
  }

  List<Widget> _phoneGroup(BuildContext context, _View view, PlaceGroup g) {
    final due = g.dueCount(view.now);
    final plan = view.canPlan(g);
    return [
      ArkaLabel(g.name, trailing: Text([if (due > 0) '$due due', '${g.tasks.length} open'].join(' · '), style: ArkaType.label)),
      ArkaGroup(children: [
        for (final t in g.tasks) _TaskCell(view: view, task: t),
        if (plan)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.soft),
            title: 'Plan a trip to ${g.name}',
            titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
            subtitle: 'Tick the tasks; one carry list for all',
            dense: true,
            onTap: () => context.push(planTripPath(place: g.key, staff: view.showOwner ? null : view.meId)),
          ),
      ]),
    ];
  }
}

/// What the page shows, worked out once.
class _View {
  _View({
    required this.now,
    required this.meId,
    required this.tasks,
    required this.groups,
    required this.trips,
    required this.staff,
    required this.showOwner,
    required this.readOnly,
    required this.mayGive,
    required this.sending,
  });

  final DateTime now;
  final String? meId;
  final List<OutsideTask> tasks;
  final List<PlaceGroup> groups;
  final List<Trip> trips;
  final Map<String, StaffInfo> staff;
  final bool showOwner;
  final bool readOnly;
  final bool mayGive;

  /// The steps whose Done waits on this phone.
  final Set<String> sending;

  int get dueCount => tasks.where((t) => t.dueBy(now)).length;
  int get lateCount => tasks.where((t) => t.late(now)).length;

  int get longest => tasks.fold(0, (m, t) => (t.waitingDays ?? 0) > m ? (t.waitingDays ?? 0) : m);

  String? get longestAt {
    OutsideTask? best;
    for (final t in tasks) {
      if (best == null || (t.waitingDays ?? 0) > (best.waitingDays ?? 0)) best = t;
    }
    return best == null || (best.waitingDays ?? 0) == 0 ? null : '${best.customer}, ${best.placeName}';
  }

  String get sub {
    final date = DateFormat('EEEE, d MMMM').format(Ist.of(now));
    return '${tasks.length} open at ${groups.length == 1 ? '1 place' : '${groups.length} places'} · $date${showOwner ? ' · where jobs are stuck' : ''}';
  }

  String get emptyWords => showOwner ? 'No open task at a DISCOM office, a bank or a portal.' : 'None of your open tasks is at a DISCOM office, a bank or a portal.';

  String get howWords =>
      'A task never waits for a trip: on its do-by date it is on My Day by itself. A trip only takes along tasks that are open at the same place, and each one is still finished on its own with its proof.';

  /// Plan a trip at this place: not read only, and a task the person may put on a trip (their own, or
  /// anyone's for a giver).
  bool canPlan(PlaceGroup g) => !readOnly && g.free.any((t) => mayGive || t.mine(meId));

  String nameOf(String? id) => id == null ? 'Someone' : staff[id]?.name ?? 'Someone';
}

/// One open task: what to do, the customer and job, what to carry, and its tag.
class _TaskCell extends ConsumerWidget {
  const _TaskCell({required this.view, required this.task});

  final _View view;
  final OutsideTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = task;
    final late = t.late(view.now);
    return ArkaCell(
      leading: ArkaTile(icon: placeIcon(t.placeKey), color: late ? ArkaTileColor.softRed : (t.dueBy(view.now) ? ArkaTileColor.softGold : ArkaTileColor.soft)),
      title: t.stepTitle,
      subtitle: outsideLine(t, owner: view.showOwner),
      subtitleStyle: late ? ArkaType.subRed : null,
      trailing: outsideTag(t, view.now, sending: view.sending.contains(t.stepId)),
      onTap: () => _showOutsideTaskSheet(context, ref, view, t),
    );
  }
}

/// A trip as a cell: the place, the day, who goes and how many tasks.
class _TripCell extends StatelessWidget {
  const _TripCell({required this.view, required this.trip});

  final _View view;
  final Trip trip;

  @override
  Widget build(BuildContext context) {
    final t = trip;
    return ArkaCell(
      leading: ArkaTile(icon: placeIcon(t.placeKey), color: ArkaTileColor.soft),
      title: t.placeName,
      subtitle: [dayWords(t.day, now: view.now), view.nameOf(t.staffId), t.taskIds.length == 1 ? '1 task' : '${t.taskIds.length} tasks'].join(' · '),
      chevron: true,
      onTap: () => context.push('/outside/trip/${t.id}'),
    );
  }
}

/// One place on Windows: its tasks as rows, and Plan a trip.
class _WinPlaceCard extends ConsumerWidget {
  const _WinPlaceCard({required this.view, required this.group});

  final _View view;
  final PlaceGroup group;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = group;
    final due = g.dueCount(view.now);
    return ArkaWinCard(
      title: g.name,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Text([if (due > 0) '$due due', '${g.tasks.length} open'].join(' · '), style: ArkaType.small),
        if (view.canPlan(g)) ...[
          const SizedBox(width: 10),
          ArkaButton('Plan a trip', icon: ArkaIcons.place, kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push(planTripPath(place: g.key, staff: view.showOwner ? null : view.meId))),
        ],
      ]),
      children: [
        ArkaRows(children: [
          for (final t in g.tasks)
            ArkaRow(
              leading: ArkaTile(icon: placeIcon(t.placeKey), color: t.late(view.now) ? ArkaTileColor.softRed : (t.dueBy(view.now) ? ArkaTileColor.softGold : ArkaTileColor.soft)),
              title: t.stepTitle,
              subtitle: outsideLine(t, owner: view.showOwner),
              trailing: outsideTag(t, view.now, sending: view.sending.contains(t.stepId)),
              minHeight: 52,
              onTap: () => _showOutsideTaskSheet(context, ref, view, t),
            ),
        ]),
      ],
    );
  }
}

/// The trips on Windows.
class _WinTripsCard extends StatelessWidget {
  const _WinTripsCard({required this.view});

  final _View view;

  @override
  Widget build(BuildContext context) {
    return ArkaWinCard(
      title: 'Trips',
      trailing: Text(view.trips.isEmpty ? 'None planned' : '${view.trips.length} planned', style: ArkaType.small),
      children: [
        if (view.trips.isEmpty)
          Text('Plan a trip from a place: tick its tasks and take one carry list.', style: ArkaType.winBody)
        else
          ArkaRows(children: [
            for (final t in view.trips)
              ArkaRow(
                leading: ArkaTile(icon: placeIcon(t.placeKey), color: ArkaTileColor.soft),
                title: t.placeName,
                subtitle: [dayWords(t.day, now: view.now), view.nameOf(t.staffId), t.taskIds.length == 1 ? '1 task' : '${t.taskIds.length} tasks'].join(' · '),
                trailing: const ArkaChevron(),
                minHeight: 52,
                onTap: () => context.push('/outside/trip/${t.id}'),
              ),
          ]),
      ],
    );
  }
}

/// One outside task's sheet: where, what to carry, how long it has waited, whose it is, the trip; and
/// for those who may: Done or Check now (its owner), Give to (a giver), Plan a trip with it, the job.
Future<void> _showOutsideTaskSheet(BuildContext context, WidgetRef ref, _View view, OutsideTask t) => showArkaSheet<void>(
      context,
      builder: (sheet) {
        void then(VoidCallback action) {
          Navigator.pop(sheet);
          action();
        }

        final mine = t.mine(view.meId) && !view.readOnly;
        final owner = t.ownerName ?? view.nameOf(t.ownerId);
        return ArkaSheet(
          title: t.stepTitle,
          subtitle: '${t.customer} · ${t.jobNoText}',
          children: [
            const ArkaGap(14),
            ArkaGroup(inset: ArkaInset.none, children: [
              ArkaKeyValue(label: 'Where', value: t.placeName),
              if (t.carry.isNotEmpty) ArkaKeyValue(label: 'Carry', value: joinAnd(t.carry)),
              if (t.waitingDays != null) ArkaKeyValue(label: 'Waiting', value: dayCount(t.waitingDays!)),
              if (t.dueAt != null) ArkaKeyValue(label: 'Do by', value: dayWords(Ist.dayOf(t.dueAt!), now: view.now)),
              ArkaKeyValue(label: 'Whose', value: owner),
              if (t.onTrip) const ArkaKeyValue(label: 'Trip', value: 'On a trip'),
            ]),
            if (mine) TakeAlongHint(taskId: t.taskId),
            const ArkaGap(14),
            ArkaGroup(children: [
              if (mine && t.stepId != null)
                ArkaCell(
                  leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.green),
                  title: 'Do it now',
                  subtitle: 'Done with its proof, or Check now on a wait',
                  chevron: true,
                  onTap: () => then(() => finishOutsideTask(context, ref, jobId: t.jobId, stepId: t.stepId, now: view.now)),
                ),
              if (!view.readOnly && !t.onTrip && (mine || view.mayGive))
                ArkaCell(
                  leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.teal),
                  title: 'Plan a trip with it',
                  subtitle: 'With the other open tasks at ${t.placeName}',
                  chevron: true,
                  onTap: () => then(() => context.push(planTripPath(place: t.placeKey, staff: t.ownerId, task: t.taskId))),
                ),
              if (view.mayGive)
                ArkaCell(
                  leading: const ArkaTile(icon: ArkaIcons.addPerson, color: ArkaTileColor.blue),
                  title: 'Give to someone else',
                  subtitle: 'With a one-tap reason; $owner is told',
                  chevron: true,
                  onTap: () => then(() => openGiveSheet(
                        context,
                        GiveTarget(taskId: t.taskId, title: t.stepTitle, ownerId: t.ownerId, jobLine: '${t.customer} · ${t.jobNoText}', place: t.placeKey, jobId: t.jobId),
                        view.staff,
                        reload: () => reloadOutside(ProviderScope.containerOf(context, listen: false)),
                      )),
                ),
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.jobs, color: ArkaTileColor.soft),
                title: 'Open the job',
                chevron: true,
                onTap: () => then(() => context.push('/jobs/${t.jobId}')),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: ArkaButton('Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
            ),
          ],
        );
      },
    );
