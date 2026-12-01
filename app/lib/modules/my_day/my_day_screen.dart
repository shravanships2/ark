import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/access.dart';
import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/data/offline.dart';
import '../../core/ui/arka_ui.dart';
import '../calls/call_tracker.dart';
import '../calls/calls_models.dart';
import '../calls/calls_repository.dart';
import '../calls/calls_widgets.dart';
import '../leads/leads_models.dart' show VisitBooking;
import '../leads/leads_repository.dart' show LeadsRepository, crmSettingsProvider, leadsRepositoryProvider;
import '../leads/visit_moves.dart';
import '../location/location_models.dart' show metersBetween;
import '../people/people_photo.dart';
import 'my_day_models.dart';
import 'my_day_offline.dart';
import 'my_day_repository.dart';
import 'my_day_rows.dart';
import 'my_day_sections.dart';
import 'my_day_time.dart';
import 'my_day_visit_row.dart';
import 'spot_checks.dart';
import 'task_done_sheet.dart';

/// My Day (the MyDay and MyDayExec boards): everything the signed-in person has to do, in time order, for
/// every role. The calls waiting for their outcome first, then help requests, late items, today, the tasks
/// covered for someone on leave, tomorrow, the calls waiting while a helper tries, and what was done today.
/// Live: a change on any phone or PC shows by itself (notes 11 and 14); the minute tick only moves the times.
/// With [staffId] it is that person's day, read only, for those who watch the sales team's tasks. With no
/// network it is this phone's copy with the time it was saved, and what was done meanwhile waits on the
/// phone with its mark (note 47). View everything (read only) shows no button that changes anything.
class MyDayScreen extends ConsumerStatefulWidget {
  const MyDayScreen({super.key, this.staffId, this.name});

  /// Someone else's day; null for your own.
  final String? staffId;
  final String? name;

  @override
  ConsumerState<MyDayScreen> createState() => _MyDayScreenState();
}

class _MyDayScreenState extends ConsumerState<MyDayScreen> {
  Timer? _tick;
  String? _filter;

  bool get _watched => widget.staffId != null;

  @override
  void initState() {
    super.initState();
    // the sections are worked out again every minute, so a task turns late on time; the list itself is live
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  AsyncValue<MyDayData> _day() => _watched ? ref.watch(dayOfProvider(widget.staffId!)) : ref.watch(myDayProvider);

  /// Pull to refresh and Refresh: every live screen reloads (a resync), and this one is waited for.
  Future<void> _refresh() async {
    ref.read(liveHubProvider).resync();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    try {
      if (_watched) {
        await ref.read(dayOfProvider(widget.staffId!).future);
      } else {
        await ref.read(myDayProvider.future);
      }
    } catch (_) {
      // the list shows the error itself
    }
  }

  void _open(String route) => context.push(route);

  /// The visit row whose step is being saved (Build 16, F1).
  String? _stepping;

  /// The next step of a visit from its row: the trip, I have reached and the meeting's start here; the call
  /// before leaving and the meeting's end on the lead page, where they take their answers.
  Future<void> _visitStep(VisitBooking b, String? route) async {
    if (b.step == 'confirm' || b.step == 'meeting') {
      if (route != null) _open(route);
      return;
    }
    if (_stepping != null) return;
    final moves = VisitMoves(ref.read(leadsRepositoryProvider));
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _stepping = b.id);
    try {
      switch (b.step) {
        case 'leave':
          await moves.leave(b, lat: b.leadLat, lng: b.leadLng);
        case 'on_the_way':
          await moves.reach(b);
        case 'reached' || 'waiting':
          await moves.startMeeting(b);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e is StateError ? e.message : LeadsRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _stepping = null);
    }
  }

  Future<void> _call(DayTask t, String phone) async {
    final tracker = ref.read(callTrackerProvider);
    final ok = await tracker.dial(phone: phone, leadId: t.leadId!, taskId: t.id);
    if (!ok && mounted) _open('/leads/${t.leadId}');
  }

  String get _title => _watched ? (widget.name == null ? 'Their day' : "${widget.name}'s day") : 'My Day';

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final day = _day();
    final wide = ArkaFrame.isWide(context);
    final calls = _watched ? const <CallToLog>[] : (ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[]);
    final team = _watched ? const <TeamMember>[] : (ref.watch(teamToWatchProvider).valueOrNull ?? const <TeamMember>[]);
    final tracker = ref.watch(callTrackerProvider);
    final rights = ref.watch(dayRightsProvider).valueOrNull ?? const <String>{};
    final readOnly = _watched || readOnlyRights(rights);
    final phones = !readOnly && tracker.canDial ? ref.watch(leadPhoneByLeadProvider) : const <String, String>{};
    final me = ref.watch(dayMeProvider).valueOrNull;
    final waiting = _watched ? const <OutboxItem>[] : ref.watch(outboxWaitingProvider);

    return day.when(
      loading: () => _frame(wide, now, me?.id, me?.name, [_message(wide, ArkaIcons.myDay, 'Looking at the day')]),
      error: (e, _) => _frame(wide, now, me?.id, me?.name, [
        ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: 'My Day could not load. ${MyDayRepository.explain(e)}'),
      ]),
      data: (d) {
        final view = _DayView.of(d, now, filter: _filter, calls: calls);
        if (view.filter != _filter && _filter != null) {
          // a filter with nothing left falls back to All
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) setState(() => _filter = null);
          });
        }
        final act = _Act(readOnly: readOnly, saved: savedOnPhone(waiting), phones: phones);
        return wide
            ? _windows(d, view, now, calls: calls, team: team, act: act, waiting: waiting)
            : _phone(d, view, now, me: me?.id, myName: me?.name, calls: calls, team: team, act: act, waiting: waiting);
      },
    );
  }

  Widget _frame(bool wide, DateTime now, String? meId, String? myName, List<Widget> children) {
    if (wide) {
      return ArkaWinPage(onRefresh: _refresh, children: [
        if (_watched) const ArkaCrumb(first: 'My Day', firstPath: '/my-day', name: 'The sales team'),
        ArkaTop(title: _title, sub: OfficeTime.longDate(now)),
        ...children,
      ]);
    }
    return ArkaPage(
      onRefresh: _refresh,
      navBar: _watched ? ArkaNavBar(title: _title, back: 'My Day') : null,
      children: [
        if (!_watched) _largeTitle(now, meId, myName),
        ...children,
      ],
    );
  }

  Widget _largeTitle(DateTime now, String? meId, String? myName) => ArkaLargeTitle(
        eyebrow: OfficeTime.longDate(now),
        title: 'My Day',
        trailing: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.go('/more'),
          child: Semantics(button: true, label: 'My profile', child: PersonAvatar(staffId: meId, name: myName ?? '', me: true)),
        ),
      );

  Widget _message(bool wide, IconData icon, String text) {
    final cell = ArkaCell(leading: ArkaTile(icon: icon, color: ArkaTileColor.softGray), title: text, dense: true);
    return wide ? ArkaWinCard(children: [cell]) : ArkaGroup(children: [cell]);
  }

  // ------------------------------------------------------------ phone

  Widget _phone(
    MyDayData d,
    _DayView v,
    DateTime now, {
    String? me,
    String? myName,
    required List<CallToLog> calls,
    required List<TeamMember> team,
    required _Act act,
    required List<OutboxItem> waiting,
  }) {
    return ArkaPage(
      onRefresh: _refresh,
      navBar: _watched ? ArkaNavBar(title: _title, back: 'My Day') : null,
      children: [
        if (!_watched) _largeTitle(now, me, myName) else const ArkaGap(8),
        _SummaryCard(view: v),
        if (d.savedAt != null && !_watched) SavedCopyNote(savedAt: d.savedAt!),
        if (waiting.isNotEmpty) ...[
          const ArkaGap(),
          WaitingCell(items: waiting),
        ],
        if (v.filters.length > 1) ...[
          const ArkaGap(14),
          _filters(v),
        ],
        if (calls.isNotEmpty) ...[
          const ArkaGap(14),
          ArkaGroup(children: [CallsToLogCell(calls: calls, onTap: () => _open('/calls/to-log'))]),
        ],
        if (v.groups.isEmpty)
          // My Day done: the moment of the empty list (solution, section 14); a filter with nothing stays a row
          v.filter == null && !_watched
              ? const ArkaMoment(picture: 'house', title: 'Nothing left for today', line: 'A task shows here as soon as it is yours.')
              : Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: _message(false, ArkaIcons.myDay, _emptyWords(v)),
                ),
        for (final g in v.groups) ...[
          ArkaLabel(groupLabel(g, names: d.names, helper: _helper(g, d)), color: _labelColor(g.section), trailing: _count(g)),
          ArkaGroup(inset: ArkaInset.none, children: [for (final t in g.tasks) _row(t, g, d, now, act: act)]),
        ],
        // note 103: the spot checks after the day's work, as one row
        if (_spotChecks.isNotEmpty) SpotChecksRow(checks: _spotChecks),
        if (team.isNotEmpty) ...[
          const ArkaLabel('The sales team today'),
          ArkaGroup(inset: ArkaInset.avatar, children: [
            for (final p in team)
              ArkaCell(
                leading: PersonAvatar(staffId: p.id, name: p.name),
                title: p.name,
                subtitle: [if (p.role != null) p.role!, 'their tasks from leads and jobs'].join(' · '),
                chevron: true,
                onTap: () => _open('/my-day/of/${p.id}?name=${Uri.encodeQueryComponent(p.name)}'),
              ),
          ]),
        ],
        if (v.groups.isNotEmpty) ArkaCaption(_caption),
      ],
    );
  }

  String get _caption => _watched
      ? 'Read only. A lead opens in watch mode; a job task opens only with a Jobs right.'
      : 'Late first, then today in time order; when two fall at the same time, the stronger lead comes first. '
          'Every call ends with what happened and the next action, so nothing slides.';

  String _emptyWords(_DayView v) => v.filter == null
      ? (_watched ? 'Nothing on this day.' : 'Nothing on your day. A task shows here as soon as it is yours.')
      : 'Nothing in ${groupWords[v.filter] ?? v.filter} today.';

  /// Build 19 (solution, section 23): on a phone, chips that scroll sideways ("Calls 2"), only the kinds with
  /// something to do; on Windows the segments as before.
  Widget _filters(_DayView v, {bool compact = false}) {
    if (!compact) {
      String words(String label, int n) => n > 0 ? '$label $n' : label;
      return ArkaChips(scroll: true, children: [
        ArkaChip(words('All', v.counts.toDo),
            state: v.filter == null ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _filter = null)),
        for (final (g, n) in v.filters)
          if (n > 0 || v.filter == g)
            ArkaChip(words(groupWords[g] ?? humanize(g), n),
                state: v.filter == g ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _filter = g)),
      ]);
    }
    return ArkaSegmented<String?>(
      compact: compact,
      items: [
        ArkaSegment<String?>(null, 'All', count: v.counts.toDo),
        for (final (g, n) in v.filters) ArkaSegment<String?>(g, groupWords[g] ?? humanize(g), count: n > 0 ? n : null),
      ],
      selected: v.filter,
      onSelect: (f) => setState(() => _filter = f),
    );
  }

  Widget _count(DayGroup g) => Text('${g.tasks.length}', style: ArkaType.label.copyWith(color: _labelColor(g.section)));

  Color? _labelColor(DaySection s) => switch (s) {
        DaySection.help => ArkaColors.out,
        DaySection.late => ArkaColors.late,
        _ => null,
      };

  String? _helper(DayGroup g, MyDayData d) {
    if (g.section != DaySection.trying) return null;
    final helpers = {for (final t in g.tasks) d.trying[t.leadId]?.toStaff};
    final only = helpers.length == 1 ? helpers.first : null;
    return only == null ? null : d.names[only];
  }

  Widget _row(DayTask t, DayGroup g, MyDayData d, DateTime now, {required _Act act, bool wide = false}) {
    final padding = wide ? const EdgeInsets.symmetric(vertical: 11) : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final route = routeFor(t);
    final VoidCallback? onTap = route == null ? null : () => _open(route);
    final job = t.jobId == null ? null : d.jobs[t.jobId];
    // Build 16 (F1, solution section 11 B): one visit, one row, through its steps
    final visit = t.kind == 'visit' && t.refId != null ? d.visits[t.refId] : null;
    if (visit != null && t.canOpen && g.section != DaySection.help && g.section != DaySection.trying) {
      final crm = ref.watch(crmSettingsProvider).valueOrNull;
      return VisitDayRow(
        task: t,
        visit: visit,
        now: now,
        leave: visitLeaveBy(visit, officeLat: crm?.officeLat, officeLng: crm?.officeLng, meters: metersBetween),
        km: visitRoadKm(visit, officeLat: crm?.officeLat, officeLng: crm?.officeLng, meters: metersBetween),
        onTap: onTap,
        busy: _stepping == visit.id,
        onStep: act.readOnly || visitRowButton(visit) == null ? null : () => _visitStep(visit, route),
        padding: padding,
      );
    }
    if (!t.canOpen) {
      return DayOneLineRow(task: t, now: now, ownerName: d.names[t.ownerId], jobNo: t.jobNo ?? job?.jobNo, padding: padding);
    }
    if (g.section == DaySection.help) {
      final ask = t.refId == null ? null : d.help[t.refId];
      return HelpRow(
        task: t,
        now: now,
        request: ask,
        fromName: ask == null ? null : d.names[ask.fromStaff],
        fromId: ask?.fromStaff,
        onTap: onTap,
        padding: padding,
      );
    }
    if (g.section == DaySection.trying) {
      final ask = d.trying[t.leadId];
      return TryingRow(
        task: t,
        now: now,
        request: ask,
        helperName: ask == null ? null : d.names[ask.toStaff],
        helperId: ask?.toStaff,
        onTap: onTap,
        padding: padding,
      );
    }
    final phone = t.leadId == null ? null : act.phones[t.leadId];
    final onPhone = isSavedOnPhone(t, act.saved);
    return DayTaskRow(
      task: t,
      section: g.section,
      now: now,
      job: job,
      ownerName: t.ownerId == null ? null : d.names[t.ownerId],
      onTap: onTap,
      onDone: !act.readOnly && !onPhone && canMarkDone(t) ? () => showDoneSheet(context, t) : null,
      onCall: !act.readOnly && !onPhone && phone != null && offersCall(t) ? () => _call(t, phone) : null,
      padding: padding,
      savedOnPhone: onPhone,
    );
  }

  // ------------------------------------------------------------ Windows

  Widget _windows(
    MyDayData d,
    _DayView v,
    DateTime now, {
    required List<CallToLog> calls,
    required List<TeamMember> team,
    required _Act act,
    required List<OutboxItem> waiting,
  }) {
    final c = v.counts;
    final sub = [
      OfficeTime.longDate(now),
      c.toDo == 0 ? 'nothing left for today' : '${c.toDo} to do',
      if (c.late > 0) '${c.late} late',
      if (c.done > 0) '${c.done} done',
    ].join(' · ');
    final cards = <Widget>[
      for (final g in v.groups)
        ArkaWinCard(
          title: groupLabel(g, names: d.names, helper: _helper(g, d)),
          trailing: Text('${g.tasks.length}', style: ArkaType.small.copyWith(color: _labelColor(g.section))),
          children: [ArkaRows(children: [for (final t in g.tasks) _row(t, g, d, now, act: act, wide: true)])],
        ),
      if (v.groups.isEmpty)
        v.filter == null && !_watched
            ? const ArkaWinCard(children: [ArkaMoment(picture: 'house', title: 'Nothing left for today', line: 'A task shows here as soon as it is yours.')])
            : _message(true, ArkaIcons.myDay, _emptyWords(v)),
    ];
    final side = <Widget>[
      _SummaryCard(view: v, wide: true),
      if (d.savedAt != null && !_watched) SavedCopyNote(savedAt: d.savedAt!, margin: EdgeInsets.zero),
      if (waiting.isNotEmpty) ArkaWinCard(children: [ArkaRows(children: [WaitingCell(items: waiting, wide: true)])]),
      if (calls.isNotEmpty)
        ArkaWinCard(
          title: 'Calls to log',
          trailing: Text(calls.length == 1 ? '1 call' : '${calls.length} calls', style: ArkaType.small),
          children: [
            ArkaRows(children: [
              for (final call in calls)
                CallToLogRow(call: call, now: now, onAdd: () => _open(call.route), padding: const EdgeInsets.symmetric(vertical: 11)),
            ]),
          ],
        ),
      if (_spotChecks.isNotEmpty) SpotChecksRow(checks: _spotChecks, wide: true),
      if (team.isNotEmpty)
        ArkaWinCard(
          title: 'The sales team today',
          children: [
            ArkaRows(children: [
              for (final p in team)
                ArkaRow(
                  leading: PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
                  title: p.name,
                  subtitle: p.role,
                  trailing: const ArkaChevron(),
                  onTap: () => _open('/my-day/of/${p.id}?name=${Uri.encodeQueryComponent(p.name)}'),
                ),
            ]),
          ],
        ),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(_caption, style: ArkaType.tiny)),
    ];
    return ArkaWinPage(onRefresh: _refresh, children: [
      if (_watched) const ArkaCrumb(first: 'My Day', firstPath: '/my-day', name: 'The sales team'),
      ArkaTop(title: _title, sub: sub, actions: [
        if (v.filters.length > 1) _filters(v, compact: true),
        ArkaButton('Refresh', icon: ArkaIcons.refresh, kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
      ]),
      ArkaWinColumns(flex: const [3, 2], children: [
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _spaced(cards)),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _spaced(side)),
      ]),
    ]);
  }

  /// Build 18: the spot checks waiting for the signed-in person (the one who watches the sales team).
  List<SpotCheck> get _spotChecks => _watched ? const <SpotCheck>[] : (ref.watch(spotChecksProvider).valueOrNull ?? const <SpotCheck>[]);

  List<Widget> _spaced(List<Widget> items) => [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 16), items[i]],
      ];
}

/// What the rows may offer: nothing that changes a record when read only, no Done or call on a task done
/// on this phone and waiting to send, and the call buttons where the phone can dial.
class _Act {
  const _Act({required this.readOnly, required this.saved, required this.phones});

  final bool readOnly;
  final ({Set<String> tasks, Set<String> steps}) saved;
  final Map<String, String> phones;
}

/// What one look at the day shows: the groups as the boards draw them, the counts and the filters.
class _DayView {
  const _DayView({required this.groups, required this.counts, required this.filters, required this.filter, required this.calls, required this.breakdown});

  factory _DayView.of(MyDayData d, DateTime now, {String? filter, List<CallToLog> calls = const []}) {
    final filters = filterCounts(d.tasks, now);
    final f = filters.any((x) => x.$1 == filter) ? filter : null;
    return _DayView(
      groups: boardGroups(groupDay(d.tasks, now, filter: f)),
      counts: countDay(d.tasks, now),
      filters: filters,
      filter: f,
      calls: calls.length,
      breakdown: breakdownWords(filters),
    );
  }

  final List<DayGroup> groups;
  final DayCounts counts;
  final List<(String, int)> filters;
  final String? filter;
  final int calls;
  final List<String> breakdown;
}

/// The day in one card, as the boards draw it: how many to do, how many done, what they are and a bar.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.view, this.wide = false});

  final _DayView view;
  final bool wide;

  static final TextStyle _big = ArkaType.largeTitle.copyWith(fontSize: 28, height: 32 / 28, letterSpacing: -0.84);

  @override
  Widget build(BuildContext context) {
    final c = view.counts;
    final help = c.of(DaySection.help);
    // Build 19 (solution, section 23): "14 to do · 14 late"; what they are is on the chips
    final parts = [
      if (wide) ...view.breakdown,
      if (c.late > 0) '${c.late} late',
      if (view.calls > 0) callsToLogWords(view.calls),
      if (help > 0) help == 1 ? '1 help request' : '$help help requests',
      if (c.toDo == 0 && c.of(DaySection.tomorrow) > 0) '${c.of(DaySection.tomorrow)} tomorrow',
    ];
    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(c.toDo == 0 ? 'Nothing left for today' : '${c.toDo} to do', style: c.toDo == 0 ? ArkaType.titleBold : _big)),
        if (c.done > 0) Text(c.done == 1 ? '1 done' : '${c.done} done', style: ArkaType.subGreen),
      ]),
      if (parts.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(parts.join(' · '), style: ArkaType.sub)),
      Padding(padding: const EdgeInsets.only(top: 12), child: ArkaProgress(value: c.progress)),
    ]);
    if (wide) return ArkaWinCard(children: [body]);
    return ArkaCard(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: body);
  }
}
