import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/access.dart';
import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/attendance_rules.dart';
import '../calls/call_tracker.dart';
import '../calls/calls_models.dart';
import '../calls/calls_repository.dart';
import '../leads/leads_models.dart' show VisitBooking;
import '../leads/leads_repository.dart';
import '../leads/visit_moves.dart';
import '../location/location_models.dart' show metersBetween;
import '../location/location_screens.dart';
import '../location/location_trail.dart';
import '../my_day/my_day_models.dart';
import '../my_day/my_day_repository.dart';
import '../my_day/my_day_sections.dart';
import '../my_day/my_day_time.dart';
import '../my_day/my_day_visit_row.dart' show VisitStepChips, visitLeaveBy, visitRowButton, visitRowLine;
import '../people/people_actions.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'home_attention.dart';
import 'home_feed.dart';

/// Home, as the Main board draws it: the date and a hello, today's check-in, the on-time streak,
/// what comes next from My Day, the day's numbers, the My Day line with the calls to log, and for those
/// with the rights Needs attention in its two sides (note 43), the Today feed (note 44), Needs you and Team
/// today with where the team was last seen (note 46). On Windows the same in the wide frame. Live: My Day,
/// the calls to log, Needs attention and the feed follow the live feed, and so do the pieces Home borrows
/// (homeLiveProvider); the minute tick only moves the times. View everything (the Founder) is read only.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // "in 49 min" and the Now section move with the clock
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// Pull to refresh: every live screen reloads (a resync), and today's check-in is waited for.
  Future<void> _refresh() async {
    ref.read(liveHubProvider).resync();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    try {
      await ref.read(todayProvider.future);
    } catch (_) {
      // the cell shows the error itself
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(homeLiveProvider);
    final now = ref.watch(clockProvider)();
    // the signed-in person and their rights as the phone last knew them, so Home opens with no network
    final me = ref.watch(dayMeProvider).valueOrNull;
    final rights = ref.watch(dayRightsProvider).valueOrNull ?? const <String>{};
    final roleKeys = ref.watch(myPersonProvider).valueOrNull?.roleKeys ?? const <String>[];
    final name = me?.name ?? '';
    final first = name.trim().split(RegExp(r'\s+')).first;
    final tracked = me?.tracked ?? true;
    final day = ref.watch(myDayProvider).valueOrNull;
    final counts = day == null ? null : countDay(day.tasks, now);
    final see = HomeSees.of(rights, roleKeys: roleKeys);

    if (ArkaFrame.isWide(context)) {
      return _WindowsHome(now: now, name: first, tracked: tracked, day: day, counts: counts, see: see, onRefresh: _refresh);
    }
    // the HomeMorning board: the sun with the greeting, the day's counts, the next visit with its steps, today
    final headline = day == null ? null : homeHeadline(day, now);
    final kinds = day == null ? const <String, int>{} : {for (final (g, n) in filterCounts(day.tasks, now)) g: n};
    final byKind = (kinds['calls'] ?? 0) + (kinds['visits'] ?? 0) + (kinds['quotes'] ?? 0) > 0;
    return ArkaPage(
      onRefresh: _refresh,
      children: [
        _Greeting(name: first, now: now),
        if (counts != null && byKind)
          _DayStrip(calls: kinds['calls'] ?? 0, visits: kinds['visits'] ?? 0, quotes: kinds['quotes'] ?? 0, late: counts.late, onTap: () => context.go('/my-day'))
        else if (counts != null)
          ArkaWidgetGrid(children: [
            ArkaWidget(number: '${counts.toDo}', label: 'To do today', onTap: () => context.go('/my-day')),
            ArkaWidget(number: '${counts.late}', label: 'Late', look: counts.late > 0 ? ArkaWidgetLook.red : ArkaWidgetLook.plain, onTap: () => context.go('/my-day')),
            ArkaWidget(number: '${counts.done}', label: 'Done today', onTap: () => context.go('/my-day')),
          ]),
        if (tracked) ...[const ArkaGap(), const _CheckInCell()],
        if (tracked) const _TrailProblem(),
        if (tracked) const _StreakNote(),
        if (day != null && headline != null)
          (headline.kind == 'visit' && headline.refId != null && day.visits[headline.refId] != null && !see.readOnly
              ? _NextVisitCard(task: headline, visit: day.visits[headline.refId]!, now: now)
              : _NextUp(day: day, now: now, readOnly: see.readOnly)),
        const ArkaGap(),
        if (day != null) _TodayList(day: day, now: now, skip: headline) else _MyDayCell(now: now),
        if (rights.contains('leads.assigned') && me != null) _WonThisMonth(me: me, now: now, day: day),
        if (see.attention) _NeedsAttention(leads: see.leadsSide, jobs: see.jobsSide),
        if (see.feed) const TodayFeedCard(),
        if (see.manage) const _NeedsYou(),
        if (see.team) _TeamToday(lastSeen: see.lastSeen),
        const ArkaGap(24),
        ArkaQuickActions(children: [
          if (see.readOnly) ...[
            // View everything: every screen, nothing that changes a record
            ArkaQuickAction(icon: ArkaIcons.clock, label: 'Today', onTap: () => context.push('/home/today')),
            ArkaQuickAction(icon: ArkaIcons.attention, label: 'Attention', onTap: () => context.push('/leads/attention')),
            ArkaQuickAction(icon: ArkaIcons.leads, label: 'Leads', onTap: () => context.go('/leads')),
            ArkaQuickAction(icon: ArkaIcons.jobs, label: 'Jobs', onTap: () => context.go('/jobs')),
          ] else ...[
            if (see.leads)
              ArkaQuickAction(icon: ArkaIcons.addPerson, label: 'Add lead', onTap: () => context.push('/leads/new'))
            else
              ArkaQuickAction(icon: ArkaIcons.jobs, label: 'Jobs', onTap: () => context.go('/jobs')),
            ArkaQuickAction(icon: ArkaIcons.camera, label: 'Check in', onTap: () => context.push('/check-in')),
            ArkaQuickAction(icon: ArkaIcons.myDay, label: 'My Day', onTap: () => context.go('/my-day')),
            if (see.manage || rights.contains('tasks.watch'))
              ArkaQuickAction(icon: ArkaIcons.people, label: 'People', onTap: () => context.push('/more/people'))
            else if (see.leads)
              ArkaQuickAction(icon: ArkaIcons.jobs, label: 'Jobs', onTap: () => context.go('/jobs'))
            else
              ArkaQuickAction(icon: ArkaIcons.attention, label: 'Attention', onTap: () => context.push('/leads/attention')),
          ],
        ]),
      ],
    );
  }
}

/// What Home shows a person, from their rights (app/access.dart): the cards, the sides of Needs attention,
/// the Today feed, the team and whether anything may change.
class HomeSees {
  const HomeSees({
    this.readOnly = false,
    this.leads = true,
    this.leadsSide = false,
    this.jobsSide = false,
    this.feed = false,
    this.manage = false,
    this.team = false,
    this.lastSeen = false,
  });

  factory HomeSees.of(Set<String> rights, {Iterable<String> roleKeys = const []}) => HomeSees(
        readOnly: readOnlyRights(rights),
        leads: opensLeads(rights),
        leadsSide: seesLeadsAttention(rights),
        jobsSide: seesJobsAttention(rights),
        feed: seesTodayFeed(rights, roleKeys: roleKeys),
        manage: rights.contains('people.manage'),
        team: rights.contains('attendance.view_all') || rights.contains(viewAllRight),
        lastSeen: seesLastSeen(rights),
      );

  /// View everything and nothing that changes a record.
  final bool readOnly;

  /// Opens the Leads section (Add lead).
  final bool leads;
  final bool leadsSide;
  final bool jobsSide;
  final bool feed;

  /// People and roles (the password requests).
  final bool manage;

  /// Team today.
  final bool team;

  /// Last seen and the day of stops (note 46).
  final bool lastSeen;

  bool get attention => leadsSide || jobsSide;
}

String _clock(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

/// "10:00", the office time without am or pm, for "By 10:00" on the call before a visit.
String _hourMinute(DateTime t) => DateFormat('h:mm').format(OfficeTime.wall(t));

/// Today's check-in as one cell: not checked in yet (opens Check in), checked in (opens the
/// check-out sheet), or checked out.
class _CheckInCell extends ConsumerStatefulWidget {
  const _CheckInCell();

  @override
  ConsumerState<_CheckInCell> createState() => _CheckInCellState();
}

class _CheckInCellState extends ConsumerState<_CheckInCell> {
  bool _busy = false;

  Future<void> _askCheckOut(AttendanceDay day, AttendanceRules rules) async {
    final now = ref.read(clockProvider)();
    final officeEnd = AttendanceRules.clockText(rules.officeEndMinutes);
    final early = rules.isWorkingWeekday(now) ? rules.earlyMinutes(now) : 0;
    final go = await showArkaSheet<bool>(
      context,
      builder: (sheet) => ArkaSheet(
        title: 'Check out',
        subtitle: early > 0
            ? 'It is ${_clock(now)}. $early minutes before $officeEnd count as early leave, unless Shravan approved it.'
            : 'It is ${_clock(now)}. Location sharing stops when you check out.',
        children: [
          const ArkaGap(14),
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.soft),
              title: 'Checked in ${_clock(day.checkInAt!)}',
              subtitle: day.place ?? 'Selfie saved',
              dense: true,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ArkaActions(children: [
              ArkaButton(early > 0 ? 'Check out early' : 'Check out', icon: ArkaIcons.logOut, block: true, onPressed: () => Navigator.pop(sheet, true)),
              ArkaButton('Stay checked in', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
            ]),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    await _checkOut();
  }

  Future<void> _checkOut() async {
    if (_busy) return;
    // Taken before any wait: the cell may be gone by the time the phone answers.
    final repo = ref.read(attendanceRepositoryProvider);
    final trail = ref.read(locationTrailProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final position = await currentPosition();
      // the last stop and what waits go while the database still takes them (only while checked in)
      await trail.beforeCheckOut();
      await repo.checkOut(lat: position.latitude, lng: position.longitude);
      container.invalidate(todayProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AttendanceRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rules = ref.watch(rulesProvider).valueOrNull ?? const AttendanceRules();
    final officeEnd = AttendanceRules.clockText(rules.officeEndMinutes);
    return ref.watch(todayProvider).when(
          loading: () => const ArkaGroup(children: [
            ArkaCell(leading: ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.soft), title: 'Looking at today', dense: true, minHeight: 56),
          ]),
          error: (e, _) => ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
              title: 'Today could not load',
              subtitle: AttendanceRepository.explain(e),
              dense: true,
              minHeight: 56,
            ),
          ]),
          data: (AttendanceDay? day) {
            if (day == null || !day.checkedIn) {
              return ArkaGroup(children: [
                ArkaCell(
                  leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.soft),
                  title: 'Check in with a selfie',
                  subtitle: 'Office hours ${rules.officeHours}, on time until ${rules.onTimeUntil}',
                  dense: true,
                  minHeight: 56,
                  chevron: true,
                  onTap: () => context.push('/check-in'),
                ),
              ]);
            }
            final String status;
            if (day.waitingForApproval) {
              status = 'Away from the office: waiting for Shravan';
            } else if (day.checkOutAt != null) {
              status = 'Checked out ${_clock(day.checkOutAt!)}${day.autoCheckOut ? ', closed at office end' : ''}';
            } else if (_busy) {
              status = 'Checking out';
            } else {
              status = 'Location shared until you check out at $officeEnd';
            }
            final open = day.checkOutAt == null;
            return ArkaGroup(children: [
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.soft),
                title: 'Checked in ${_clock(day.checkInAt!)}, ${day.place ?? 'selfie saved'}',
                subtitle: status,
                dense: true,
                minHeight: 56,
                chevron: open,
                onTap: open && !_busy ? () => _askCheckOut(day, rules) : null,
              ),
            ]);
          },
        );
  }
}

/// While checked in, a gold note when the location trail cannot run (note 46): the phone's location is off,
/// or Arka may not use it. A tap asks again, with the short why.
class _TrailProblem extends ConsumerWidget {
  const _TrailProblem();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!trailOnThisDevice) return const SizedBox.shrink();
    final trail = ref.watch(locationTrailProvider);
    return ValueListenableBuilder<TrailState>(
      valueListenable: trail.state,
      builder: (context, state, _) => TrailNote(
        state: state,
        onTap: () async {
          if (await showTrailWhy(context, always: true)) await trail.askPermission();
        },
      ),
    );
  }
}

/// "On time 15 days in a row. Thank you." in a mint note, when there is a streak.
class _StreakNote extends ConsumerWidget {
  const _StreakNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    if (streak <= 0) return const SizedBox.shrink();
    return ArkaNote(
      icon: ArkaIcons.badgeCheck,
      kind: ArkaNoteKind.mint,
      strong: 'On time $streak ${streak == 1 ? 'day' : 'days in a row'}.',
      text: 'Thank you.',
    );
  }
}

/// The thing Home leads with: the next on My Day; the call before a visit gives way to its visit.
DayTask? homeHeadline(MyDayData day, DateTime now) {
  final next = nextUp(day.tasks, now, count: 1, skipLate: true);
  if (next.isEmpty) return null;
  final t = next.first;
  if (t.kind == 'call_before_visit' && t.leadId != null) {
    final visits = [
      for (final v in day.tasks)
        if (v.kind == 'visit' && v.isOpen && v.leadId == t.leadId && !v.dueAt.isBefore(now)) v,
    ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    if (visits.isNotEmpty) return visits.first;
  }
  return t;
}

/// "Good morning, Aryan" with the sun, and the day under it (the HomeMorning board).
class _Greeting extends StatelessWidget {
  const _Greeting({required this.name, required this.now});

  final String name;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final hour = OfficeTime.wall(now).hour;
    final part = hour < 12 ? 'Good morning' : (hour < 17 ? 'Good afternoon' : 'Good evening');
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Row(children: [
        const ArkaPicture('sun', size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name.isEmpty ? part : '$part, $name', style: ArkaType.largeTitle.copyWith(fontSize: 28, height: 34 / 28), maxLines: 2),
            Text(DateFormat('EEEE, d MMMM').format(OfficeTime.wall(now)), style: ArkaType.sub.copyWith(fontSize: 15)),
          ]),
        ),
      ]),
    );
  }
}

/// The day's counts in one strip: calls, visits and quotes still to do today, and late when there is any.
class _DayStrip extends StatelessWidget {
  const _DayStrip({required this.calls, required this.visits, required this.quotes, required this.late, this.onTap});

  final int calls;
  final int visits;
  final int quotes;
  final int late;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    Widget cell(int n, String words, {bool red = false}) => Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$n', style: ArkaType.widgetNumber.copyWith(color: red ? ArkaColors.late : null)),
              Text(words, style: ArkaType.widgetLabel.copyWith(color: red ? ArkaColors.late : null), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        );
    Widget line() => Container(width: 1, height: 56, color: ArkaColors.sep);
    return ArkaCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Row(children: [
        cell(calls, calls == 1 ? 'call' : 'calls'),
        line(),
        cell(visits, visits == 1 ? 'visit' : 'visits'),
        line(),
        // with late as a fourth cell the words get shorter, so none is cut
        cell(quotes, late > 0 ? (quotes == 1 ? 'quote' : 'quotes') : (quotes == 1 ? 'quote to make' : 'quotes to make')),
        if (late > 0) ...[line(), cell(late, 'late', red: true)],
      ]),
    );
  }
}

/// The next visit as the board's card: the picture, who and where with Leave by, the four steps and the
/// next step's button (Call to confirm, Start the trip, I have reached, Start the meeting, End the meeting).
class _NextVisitCard extends ConsumerStatefulWidget {
  const _NextVisitCard({required this.task, required this.visit, required this.now});

  final DayTask task;
  final VisitBooking visit;
  final DateTime now;

  @override
  ConsumerState<_NextVisitCard> createState() => _NextVisitCardState();
}

class _NextVisitCardState extends ConsumerState<_NextVisitCard> {
  bool _busy = false;

  Future<void> _step() async {
    final b = widget.visit;
    final route = routeFor(widget.task);
    if (b.step == 'confirm') {
      // the call goes through Arka on the phone, so its outcome sheet follows (CallTracker)
      final tracker = ref.read(callTrackerProvider);
      final phone = b.leadId.isEmpty ? null : ref.read(leadPhoneByLeadProvider)[b.leadId];
      final ok = phone != null && await tracker.dial(phone: phone, leadId: b.leadId, taskId: widget.task.id);
      if (!ok && route != null && mounted) await context.push(route);
      return;
    }
    if (b.step == 'meeting') {
      if (route != null) await context.push(route);
      return;
    }
    if (_busy) return;
    final moves = VisitMoves(ref.read(leadsRepositoryProvider));
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.visit;
    final crm = ref.watch(crmSettingsProvider).valueOrNull;
    final leave = visitLeaveBy(b, officeLat: crm?.officeLat, officeLng: crm?.officeLng, meters: metersBetween);
    final button = b.step == 'confirm' ? 'Call to confirm' : visitRowButton(b);
    final name = b.leadName ?? widget.task.leadName ?? widget.task.name;
    final route = routeFor(widget.task);
    return Column(children: [
      const ArkaGap(),
      ArkaCard(
        onTap: route == null ? null : () => context.push(route),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const ArkaEyebrow('Next visit'),
          const SizedBox(height: 10),
          Row(children: [
            const ArkaPicture('calendar', size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name == null ? 'Site visit' : 'Site visit, $name', style: ArkaType.cardName, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${OfficeTime.clock(b.visitAt)} · ${visitRowLine(b, leave: leave)}', style: ArkaType.sub),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          VisitStepChips(step: b.step),
          if (button != null) ...[
            const SizedBox(height: 14),
            ArkaButton(_busy ? 'Saving' : button, icon: b.step == 'confirm' ? ArkaIcons.call : null, block: true, onPressed: _busy ? null : _step),
          ],
        ]),
      ),
    ]);
  }
}

/// The time on a Today row: "11:30" today, "Thu" on another day.
String homeClock(DateTime at, DateTime now) {
  if (OfficeTime.dayDiff(now, at) != 0) return DateFormat('EEE').format(OfficeTime.wall(at));
  return DateFormat('h:mm').format(OfficeTime.wall(at));
}

/// A Today row's title as the board words it: "Call Ritu Agrawal", "Site visit, Nitin Garg", "Quote for
/// Sanjay Mittal"; the task's own title for the rest.
String homeRowTitle(DayTask t) {
  final name = t.leadName ?? t.customerName;
  if (name == null) return t.title;
  return switch (t.filterGroup) {
    'calls' => 'Call $name',
    'visits' => 'Site visit, $name',
    'quotes' => 'Quote for $name',
    _ => t.title,
  };
}

/// The line under it: "Lead · day 3 after the quote", "Sikandra", "3 kW on-grid with the loan".
String homeRowLine(DayTask t, MyDayData day) {
  final area = t.jobId == null ? t.leadArea : day.jobs[t.jobId]?.area;
  return switch (t.filterGroup) {
    'calls' => [if (t.leadId != null) 'Lead', if (t.reason != null) t.reason!].join(' · '),
    'visits' => [if (area != null) area, if (t.reason != null) t.reason!].join(' · '),
    _ => [if (t.reason != null) t.reason! else if (area != null) area].join(' · '),
  };
}

/// Today: the next few things after the headline, one line each as the board draws them, with See all.
class _TodayList extends ConsumerWidget {
  const _TodayList({required this.day, required this.now, this.skip});

  final MyDayData day;
  final DateTime now;
  final DayTask? skip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counts = countDay(day.tasks, now);
    // what comes next today (late work is the red count in the strip, and My Day leads with it)
    final rows = [
      for (final t in nextUp(day.tasks, now, count: 8, skipLate: true))
        if (t.id != skip?.id && !(t.kind == 'call_before_visit' && t.leadId != null && t.leadId == skip?.leadId)) t,
    ].take(4).toList();
    if (rows.isEmpty) return _MyDayCell(now: now);
    final calls = ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[];
    final more = [
      if (counts.late > 0) counts.late == 1 ? '1 late' : '${counts.late} late',
      if (calls.isNotEmpty) callsToLogWords(calls.length),
      if (counts.done > 0) '${counts.done} done',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Today ${counts.toDo}', action: 'See all', onAction: () => context.go('/my-day')),
      ArkaGroup(inset: ArkaInset.none, children: [
        for (final t in rows)
          ArkaCell(
            leading: SizedBox(
              width: 52,
              child: Text(homeClock(t.dueAt, now), style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600, fontFeatures: ArkaType.tabular)),
            ),
            title: homeRowTitle(t),
            titleStyle: ArkaType.titleBold,
            subtitle: homeRowLine(t, day),
            chevron: routeFor(t) != null,
            onTap: routeFor(t) == null ? null : () => context.push(routeFor(t)!),
          ),
      ]),
      if (more.isNotEmpty) ArkaCaption(more.join(' · ')),
    ]);
  }
}

/// The next thing on My Day as the board's Next visit card: the time, who, where, the call before
/// it if one is due, and the buttons.
class _NextUp extends ConsumerWidget {
  const _NextUp({required this.day, required this.now, this.readOnly = false});

  final MyDayData day;
  final DateTime now;

  /// View everything: the card opens the task but never dials (a call ends in an outcome to save).
  final bool readOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = nextUp(day.tasks, now, count: 1, skipLate: true);
    if (next.isEmpty) return const SizedBox.shrink();
    var t = next.first;
    // the call before a visit belongs to the visit: the visit is the headline, the call its strip
    if (t.kind == 'call_before_visit' && t.leadId != null) {
      final visits = [
        for (final v in day.tasks)
          if (v.kind == 'visit' && v.isOpen && v.leadId == t.leadId && !v.dueAt.isBefore(now)) v,
      ]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
      if (visits.isNotEmpty) t = visits.first;
    }
    final isVisit = t.kind == 'visit' || t.kind == 'site_check';
    final isCall = t.filterGroup == 'calls';
    final eyebrow = isVisit ? 'Next visit' : (isCall ? 'Next call' : 'Next up');
    final area = t.jobId == null ? t.leadArea : day.jobs[t.jobId]?.area;
    final who = t.name ?? t.title;
    final line = [
      if (t.kind == 'visit') 'Site survey' else if (t.kind != 'other') kindWord(t.kind),
      if (area != null) area,
      if (t.reason != null) t.reason!,
    ].join(' · ');
    final sameDay = OfficeTime.dayDiff(now, t.dueAt) == 0;
    final when = sameDay ? OfficeTime.dueIn(t.dueAt, now) : OfficeTime.whenCapital(t.dueAt, now);
    final route = routeFor(t);
    DayTask? callBefore;
    if (isVisit && t.leadId != null) {
      for (final c in day.tasks) {
        if (c.kind == 'call_before_visit' && c.isOpen && c.leadId == t.leadId) callBefore = c;
      }
    }
    final whoFirst = who.trim().split(RegExp(r'\s+')).first;
    // on the phone the call goes through Arka, so its outcome sheet opens after it (CallTracker)
    final tracker = ref.watch(callTrackerProvider);
    final phone = !readOnly && tracker.canDial && t.leadId != null ? ref.watch(leadPhoneByLeadProvider)[t.leadId] : null;
    Future<void> call() async {
      final ok = phone != null && await tracker.dial(phone: phone, leadId: t.leadId!, taskId: callBefore?.id ?? t.id);
      if (!ok && route != null && context.mounted) await context.push(route);
    }
    return Column(children: [
      const ArkaGap(),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: ArkaEyebrow(eyebrow, color: ArkaColors.tint)),
            ArkaTag(when, status: ArkaStatus.wait),
          ]),
          Padding(padding: const EdgeInsets.only(top: 2), child: Text(OfficeTime.clock(t.dueAt), style: ArkaType.clock)),
          Row(children: [
            Flexible(child: Text(who, style: ArkaType.cardName, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (t.dots != null) ...[const SizedBox(width: 8), ArkaDots(t.dots!)],
          ]),
          if (line.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: ArkaType.sub)),
          if (callBefore != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Material(
                color: ArkaColors.goldSoft,
                borderRadius: BorderRadius.circular(ArkaRadius.panel),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: route == null ? null : () => context.push(route),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.yellow),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(callBefore.title.isEmpty ? 'Call before you leave' : callBefore.title, style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600)),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              ['By ${_hourMinute(callBefore.dueAt)}', if (callBefore.reason != null) callBefore.reason!].join(' · '),
                              style: ArkaType.sub.copyWith(color: ArkaColors.onGoldSoft),
                            ),
                          ),
                        ]),
                      ),
                      const ArkaChevron(color: ArkaColors.goldChevron),
                    ]),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ArkaActions(columns: 2, children: [
              ArkaButton(
                (isCall || isVisit) && !readOnly ? 'Call $whoFirst' : 'Open',
                icon: (isCall || isVisit) && !readOnly ? ArkaIcons.call : ArkaIcons.chevron,
                onPressed: route == null && phone == null ? null : ((isCall || isVisit) && !readOnly ? call : () => context.push(route!)),
              ),
              ArkaButton('My Day', icon: ArkaIcons.myDay, kind: ArkaButtonKind.tint, onPressed: () => context.go('/my-day')),
            ]),
          ),
        ]),
      ),
    ]);
  }
}

/// The ladder of jobs won this month (1, 3, 5, 7, 10), for a sales executive, with the strongest open
/// lead under it so the first call of the day is the right one.
class _WonThisMonth extends ConsumerWidget {
  const _WonThisMonth({required this.me, required this.now, required this.day});

  final Staff me;
  final DateTime now;
  final MyDayData? day;

  static const List<int> rungs = [1, 3, 5, 7, 10];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final won = ref.watch(leadListProvider('won')).valueOrNull;
    if (won == null) return const SizedBox.shrink();
    final month = OfficeTime.wall(now);
    var count = 0;
    for (final l in won) {
      final at = l.wonAt;
      if (l.ownerId != me.id || at == null) continue;
      final w = OfficeTime.wall(at);
      if (w.year == month.year && w.month == month.month) count++;
    }
    final next = rungs.where((r) => r > count).firstOrNull;
    DayTask? strongest;
    for (final t in day?.tasks ?? const <DayTask>[]) {
      if (!t.isOpen || t.dots == null || t.leadId == null) continue;
      if (strongest == null || t.dots! > strongest.dots!) strongest = t;
    }
    final line = strongest == null
        ? null
        : 'Strongest open lead: ${strongest.name ?? strongest.title}, ${kindWord(strongest.kind).toLowerCase()} ${OfficeTime.when(strongest.dueAt, now)}.';
    return Column(children: [
      const ArkaGap(),
      ArkaCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Expanded(child: Text(count == 1 ? '1 won this month' : '$count won this month', style: ArkaType.titleBold)),
            if (next != null) Text('${next - count} more to $next', style: ArkaType.subGreen.copyWith(color: ArkaColors.tint)),
          ]),
          ArkaLadder(rungs: rungs, count: count),
          if (line != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(line, style: ArkaType.sub)),
        ]),
      ),
    ]);
  }
}

/// The words of a day's count by kind, visits first as the board reads: "3 visits, 4 calls, 2 quotes,
/// 1 collection".
String _breakdown(List<(String, int)> counts) {
  String word(String group, int n) => switch (group) {
        'calls' => n == 1 ? 'call' : 'calls',
        'visits' => n == 1 ? 'visit' : 'visits',
        'quotes' => n == 1 ? 'quote' : 'quotes',
        'money' => n == 1 ? 'collection' : 'collections',
        _ => 'other',
      };
  const order = ['visits', 'calls', 'quotes', 'money', 'other'];
  final sorted = [...counts]..sort((a, b) => order.indexOf(a.$1).compareTo(order.indexOf(b.$1)));
  return [for (final (g, n) in sorted) if (n > 0) '$n ${word(g, n)}'].join(', ');
}

/// The My Day line (the board's "10 to do: 3 visits, 4 calls, 2 quotes, 1 collection" with the late
/// ones in red under it). Opens My Day.
class _MyDayCell extends ConsumerWidget {
  const _MyDayCell({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void open() => context.go('/my-day');
    return ref.watch(myDayProvider).when(
          loading: () => const ArkaGroup(children: [
            ArkaCell(leading: ArkaTile(icon: ArkaIcons.myDay, color: ArkaTileColor.orange), title: 'Looking at your day', dense: true),
          ]),
          error: (e, _) => ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
              title: 'My Day could not load',
              subtitle: MyDayRepository.explain(e),
              dense: true,
              chevron: true,
              onTap: open,
            ),
          ]),
          data: (d) {
            final counts = countDay(d.tasks, now);
            DayTask? oldestLate;
            for (final g in groupDay(d.tasks, now)) {
              if (g.section == DaySection.late && g.tasks.isNotEmpty) oldestLate = g.tasks.first;
            }
            final help = counts.of(DaySection.help);
            final tomorrow = counts.of(DaySection.tomorrow);
            final breakdown = _breakdown(filterCounts(d.tasks, now));
            final title = counts.toDo == 0 ? 'Nothing left for today' : '${counts.toDo} to do${breakdown.isEmpty ? '' : ': $breakdown'}';
            final calls = ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[];
            final parts = [
              if (oldestLate != null) counts.late == 1 ? '1 late: ${oldestLate.title}' : '${counts.late} late, the oldest ${oldestLate.title}',
              if (calls.isNotEmpty) callsToLogWords(calls.length),
              if (help > 0) help == 1 ? '1 help request' : '$help help requests',
              if (counts.done > 0) '${counts.done} done',
              if (counts.toDo == 0 && tomorrow > 0) '$tomorrow tomorrow',
              if (counts.toDo == 0 && tomorrow == 0 && counts.done == 0) 'New tasks show on My Day as soon as they are yours',
            ];
            return ArkaGroup(children: [
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.myDay, color: ArkaTileColor.orange),
                title: title,
                subtitle: parts.isEmpty ? null : parts.join(' · '),
                subtitleStyle: counts.late > 0 || calls.isNotEmpty ? ArkaType.sub.copyWith(color: ArkaColors.late) : null,
                dense: true,
                chevron: true,
                onTap: open,
              ),
            ]);
          },
        );
  }
}

/// The words when a side has nothing late.
const String leadsClearWords = 'Nothing is late: first calls, follow-ups and call outcomes are on time';
const String jobsClearWords = 'No step late, no wait past its days, no issue open';

/// Needs attention in its two sides (note 43): Leads (needs_attention) for the CEO, the Founder and Anjali
/// for the sales team; Jobs (job_attention) for the CEO, the Founder, the Operations manager and the
/// Document coordinator. Each side is one cell with its count and its kinds, opening the Needs attention page.
class _NeedsAttention extends ConsumerWidget {
  const _NeedsAttention({required this.leads, required this.jobs});

  final bool leads;
  final bool jobs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leadRows = leads ? ref.watch(homeAttentionProvider).valueOrNull : null;
    final jobRows = jobs ? ref.watch(homeJobAttentionProvider).valueOrNull : null;
    if (leadRows == null && jobRows == null) return const SizedBox.shrink();
    final l = leadRows == null ? null : leadsSide(leadRows);
    final j = jobRows == null ? null : jobsSide(jobRows);
    final total = (l?.count ?? 0) + (j?.count ?? 0);
    void open() => context.push('/leads/attention');
    ArkaCell side(AttentionSide s, IconData icon, String title, String clear) => ArkaCell(
          leading: ArkaTile(icon: icon, color: s.clear ? ArkaTileColor.soft : ArkaTileColor.softRed),
          title: title,
          subtitle: s.line(clear),
          subtitleStyle: s.clear ? null : ArkaType.sub.copyWith(color: ArkaColors.late),
          value: '${s.count}',
          strongValue: !s.clear,
          chevron: true,
          onTap: open,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Needs attention', color: total == 0 ? null : ArkaColors.late, action: 'See all', onAction: open),
      ArkaGroup(children: [
        if (l != null) side(l, ArkaIcons.leads, 'Leads', leadsClearWords),
        if (j != null) side(j, ArkaIcons.jobs, 'Jobs', jobsClearWords),
      ]),
    ]);
  }
}

/// Forgotten-password requests, for Shravan (CEO): one tap sets a new password to pass on.
class _NeedsYou extends ConsumerWidget {
  const _NeedsYou();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(passwordRequestsProvider).valueOrNull ?? const <PasswordRequest>[];
    if (requests.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Needs you', trailing: Text('${requests.length}', style: ArkaType.label)),
      ArkaGroup(children: [
        for (final r in requests)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.password, color: ArkaTileColor.softGold),
            title: '${r.name} forgot the password',
            subtitle: 'Set a new one and tell them',
            chevron: true,
            onTap: () => newPasswordFor(context, ref, staffId: r.staffId, name: r.name),
          ),
      ]),
    ]);
  }
}

/// A person's line on Team today: what to say and in which colour.
({String words, String tag, ArkaStatus status}) _teamLine(TeamDay t) {
  final d = t.day;
  if (d == null || !d.checkedIn) return (words: 'Not checked in yet', tag: 'Not in', status: ArkaStatus.wait);
  final isLate = d.lateCountedMinutes > 0 && !d.excused;
  final parts = <String>['In ${_clock(d.checkInAt!)}'];
  if (d.place != null) parts.add(d.place!);
  if (d.checkOutAt != null) parts.add('out ${_clock(d.checkOutAt!)}${d.autoCheckOut ? ' (closed by Arka)' : ''}');
  if (d.waitingForApproval) {
    return (words: parts.join(', '), tag: 'Away, waiting', status: ArkaStatus.cust);
  }
  if (isLate) {
    return (words: parts.join(', '), tag: 'Late', status: ArkaStatus.late);
  }
  if (d.checkOutAt != null) {
    return (words: parts.join(', '), tag: 'Out', status: ArkaStatus.wait);
  }
  return (words: parts.join(', '), tag: 'In', status: ArkaStatus.ok);
}

/// Who checked in today, when and where, for those who see everyone's attendance; with [lastSeen], the
/// way to where each tracked person was last seen and their day of stops (note 46).
class _TeamToday extends ConsumerWidget {
  const _TeamToday({this.lastSeen = false});

  final bool lastSeen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamTodayProvider);
    final rows = team.valueOrNull;
    final inCount = rows?.where((t) => t.day?.checkedIn ?? false).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Team today', trailing: rows == null ? null : Text('$inCount of ${rows.length} in', style: ArkaType.label)),
      if (lastSeen) ...[
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.green),
            title: 'Last seen',
            subtitle: 'Where each person in the field was last, and their day of stops',
            dense: true,
            chevron: true,
            onTap: () => context.push('/location'),
          ),
        ]),
        const ArkaGap(),
      ],
      team.when(
        loading: () => const ArkaGroup(inset: ArkaInset.avatar, children: [
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.team, color: ArkaTileColor.soft), title: 'Looking at the team'),
        ]),
        error: (e, _) => ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
            title: 'The team could not load',
            subtitle: AttendanceRepository.explain(e),
          ),
        ]),
        data: (rows) => ArkaGroup(inset: ArkaInset.avatar, children: [
          for (final t in rows)
            Builder(builder: (context) {
              final line = _teamLine(t);
              return ArkaCell(
                leading: PersonAvatar(name: t.name),
                title: t.name,
                subtitle: line.words,
                trailing: ArkaTag(line.tag, status: line.status),
              );
            }),
        ]),
      ),
    ]);
  }
}

/// Home in the Windows frame: the hello and the date, the day's numbers as KPI cards, then Your day (with
/// the calls to log) and the Today feed on the left, and Needs attention (its two sides), Needs you and Team
/// today on the right. View everything shows no button that changes anything.
class _WindowsHome extends ConsumerWidget {
  const _WindowsHome({
    required this.now,
    required this.name,
    required this.tracked,
    required this.day,
    required this.counts,
    required this.see,
    required this.onRefresh,
  });

  final DateTime now;
  final String name;
  final bool tracked;
  final MyDayData? day;
  final DayCounts? counts;
  final HomeSees see;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider).valueOrNull;
    final inAt = today?.checkInAt;
    final outAt = today?.checkOutAt;
    final place = today?.place ?? 'selfie saved';
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    final requests = see.manage ? (ref.watch(passwordRequestsProvider).valueOrNull ?? const <PasswordRequest>[]) : const <PasswordRequest>[];
    final team = see.team ? ref.watch(teamTodayProvider).valueOrNull : null;
    final teamIn = team?.where((t) => t.day?.checkedIn ?? false).length;
    final teamLate = team?.where((t) => t.day != null && t.day!.lateCountedMinutes > 0 && !t.day!.excused).length;
    final checkedIn = inAt != null;
    final calls = ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[];
    final leadRows = see.leadsSide ? ref.watch(homeAttentionProvider).valueOrNull : null;
    final jobRows = see.jobsSide ? ref.watch(homeJobAttentionProvider).valueOrNull : null;
    final leadGroups = leadRows == null ? const <(String, int, List<AttentionRow>)>[] : attentionGroups(leadRows);
    final jobGroups = jobRows == null ? const <(String, int, List<JobAttentionRow>)>[] : jobAttentionGroups(jobRows);
    final attentionCount = leadRows == null && jobRows == null
        ? null
        : (leadRows == null ? 0 : attentionTotal(leadRows)) + (jobRows?.length ?? 0);
    void openAttention() => context.push('/leads/attention');
    final kpis = <Widget>[
      ArkaKpi(label: 'To do today', number: '${counts?.toDo ?? 0}', small: day == null ? null : _breakdown(filterCounts(day!.tasks, now)), onTap: () => context.go('/my-day')),
      ArkaKpi(
        label: 'Late',
        number: '${counts?.late ?? 0}',
        small: oldestLateTitle(day, now),
        look: (counts?.late ?? 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
        onTap: () => context.go('/my-day'),
      ),
      ArkaKpi(label: 'Done today', number: '${counts?.done ?? 0}', look: ArkaKpiLook.green, onTap: () => context.go('/my-day')),
      if (see.attention)
        ArkaKpi(
          label: 'Needs attention',
          number: attentionCount == null ? '' : '$attentionCount',
          small: attentionCount == null
              ? null
              : [
                  if (leadRows != null) 'leads ${attentionTotal(leadRows)}',
                  if (jobRows != null) 'jobs ${jobRows.length}',
                ].join(', '),
          look: (attentionCount ?? 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
          onTap: openAttention,
        ),
      if (see.team) ArkaKpi(label: 'Team checked in', number: team == null ? '' : '$teamIn of ${team.length}', small: teamLate == null || teamLate == 0 ? 'nobody late' : '$teamLate late'),
      if (see.manage) ArkaKpi(label: 'Needs you', number: '${requests.length}', small: 'forgot the password', look: requests.isEmpty ? ArkaKpiLook.plain : ArkaKpiLook.gold),
    ];
    final sub = [
      OfficeTime.longDate(now),
      if (tracked && inAt != null) 'checked in ${_clock(inAt)}, $place',
      if (tracked && inAt == null) 'not checked in yet',
      if (see.readOnly) 'read only',
    ].join(' · ');
    final next = <DayTask>[];
    if (day != null) next.addAll(nextUp(day!.tasks, now, count: 4));

    Widget attentionCard(String title, int? count, List<Widget> rows) => ArkaWinCard(
          title: title,
          trailing: count == null || count == 0 ? null : Text('$count', style: ArkaType.small.copyWith(color: ArkaColors.late)),
          children: [ArkaRows(children: rows)],
        );

    final right = <Widget>[
      if (leadRows != null)
        attentionCard('Needs attention: leads', attentionTotal(leadRows), [
          if (leadGroups.isEmpty)
            const ArkaRow(leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft), title: 'Nothing is late', subtitle: 'First calls, follow-ups and call outcomes are all on time'),
          for (final (kind, n, list) in leadGroups.take(5))
            ArkaRow(
              leading: ArkaTile(icon: kind == 'outcome_missing' || kind == 'unlogged_calls' ? ArkaIcons.call : ArkaIcons.attention, color: ArkaTileColor.softRed),
              title: attentionTitle(kind, n),
              subtitle: attentionLine(list),
              trailing: const ArkaChevron(),
              onTap: openAttention,
            ),
        ]),
      if (jobRows != null)
        attentionCard('Needs attention: jobs', jobRows.length, [
          if (jobGroups.isEmpty) const ArkaRow(leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft), title: 'Nothing is stuck', subtitle: jobsClearWords),
          for (final (kind, n, list) in jobGroups)
            ArkaRow(
              leading: ArkaTile(icon: _jobAttentionIcon(kind), color: ArkaTileColor.softRed),
              title: jobAttentionTitle(kind, n),
              subtitle: jobAttentionLine(list),
              trailing: const ArkaChevron(),
              onTap: openAttention,
            ),
        ]),
      if (see.manage && requests.isNotEmpty)
        ArkaWinCard(
          title: 'Needs you',
          trailing: Text('${requests.length}', style: ArkaType.small),
          children: [
            ArkaRows(children: [
              for (final r in requests)
                ArkaRow(
                  leading: const ArkaTile(icon: ArkaIcons.password, color: ArkaTileColor.softGold),
                  title: '${r.name} forgot the password',
                  subtitle: 'Set a new one and tell them',
                  trailing: ArkaButton('Set password', small: true, kind: ArkaButtonKind.tint, onPressed: () => newPasswordFor(context, ref, staffId: r.staffId, name: r.name)),
                ),
            ]),
          ],
        ),
      if (see.team)
        ArkaWinCard(
          title: 'Team today',
          trailing: see.lastSeen
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.go('/location'),
                  child: Text('Last seen', style: ArkaType.labelAction),
                )
              : (team == null ? null : Text('$teamIn of ${team.length} in', style: ArkaType.small)),
          children: [
            ArkaRows(children: [
              for (final t in team ?? const <TeamDay>[])
                Builder(builder: (context) {
                  final line = _teamLine(t);
                  return ArkaRow(
                    leading: PersonAvatar(name: t.name, size: ArkaAvatarSize.sm),
                    title: t.name,
                    subtitle: line.words,
                    trailing: ArkaTag(line.tag, status: line.status, small: true),
                    minHeight: 52,
                  );
                }),
            ]),
          ],
        ),
    ];

    final left = <Widget>[
      ArkaWinCard(
        title: 'Your day',
        trailing: streak > 0 ? Text('On time $streak days in a row', style: ArkaType.small) : null,
        children: [
          ArkaRows(children: [
            if (tracked)
              ArkaRow(
                leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.soft),
                title: inAt != null ? 'Checked in ${_clock(inAt)}, $place' : 'Check in with a selfie',
                subtitle: inAt == null
                    ? 'On the phone, from the Home tab'
                    : (outAt != null ? 'Checked out ${_clock(outAt)}' : 'Location shared until you check out'),
              ),
            for (final t in next)
              ArkaRow(
                leading: ArkaTile(icon: _kindIcon(t.kind), color: _kindTile(t)),
                title: t.title,
                subtitle: [
                  OfficeTime.whenCapital(t.dueAt, now),
                  if (t.kind != 'other') kindWord(t.kind),
                  if (_areaOf(t, day) != null) _areaOf(t, day)!,
                ].join(' · '),
                trailing: OfficeTime.dayDiff(now, t.dueAt) == 0 && !t.dueAt.isBefore(now)
                    ? ArkaTag(OfficeTime.dueIn(t.dueAt, now), status: ArkaStatus.wait, small: true)
                    : null,
                onTap: () => context.go('/my-day'),
              ),
            if (calls.isNotEmpty && !see.readOnly)
              ArkaRow(
                leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.orange),
                title: callsToLogWords(calls.length),
                subtitle: callsToLogLine(calls),
                trailing: const ArkaChevron(),
                onTap: () => context.push('/calls/to-log'),
              ),
            if (next.isEmpty && day != null)
              const ArkaRow(leading: ArkaTile(icon: ArkaIcons.myDay, color: ArkaTileColor.orange), title: 'Nothing left for today', subtitle: 'New tasks show on My Day as soon as they are yours'),
          ]),
        ],
      ),
      if (see.feed) const TodayFeedCard(wide: true, count: 8),
    ];

    List<Widget> spaced(List<Widget> items) => [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(height: 16), items[i]],
        ];

    return ArkaWinPage(
      onRefresh: onRefresh,
      children: [
        ArkaTop(title: 'Hello, $name', sub: sub, actions: [
          if (!see.readOnly && see.leads)
            ArkaButton('Add a lead', icon: ArkaIcons.addPerson, kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push('/leads/new')),
          if (tracked && !checkedIn) ArkaButton('Check in', icon: ArkaIcons.camera, small: true, onPressed: () => context.push('/check-in')),
        ]),
        ArkaKpiRow(columns: kpis.length < 5 ? 5 : kpis.length, children: kpis),
        ArkaWinColumns(flex: const [3, 2], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(left)),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(right)),
        ]),
      ],
    );
  }
}

IconData _jobAttentionIcon(String kind) => switch (kind) {
      'wait_overdue' => ArkaIcons.clock,
      'issue_open' => ArkaIcons.problem,
      _ => ArkaIcons.attention,
    };

/// The title of the oldest late task, for the Late number.
String? oldestLateTitle(MyDayData? day, DateTime now) {
  if (day == null) return null;
  for (final g in groupDay(day.tasks, now)) {
    if (g.section == DaySection.late && g.tasks.isNotEmpty) return g.tasks.first.title;
  }
  return null;
}

/// The area a task is about: the lead's, or the job's customer's.
String? _areaOf(DayTask t, MyDayData? day) => t.jobId == null ? t.leadArea : day?.jobs[t.jobId]?.area;

/// The icon of a task's kind, from the design's set.
IconData _kindIcon(String kind) => switch (kind) {
      'first_call' || 'understand_call' || 'follow_up' || 'call_back' || 'call_before_visit' => ArkaIcons.call,
      'visit' || 'assign_visit' => ArkaIcons.visits,
      'quote' => ArkaIcons.quotes,
      'help_request' => ArkaIcons.help,
      'site_check' => ArkaIcons.discomApproval,
      'collection' || 'cheque_bounced' || 'refund' => ArkaIcons.rupee,
      'job_step' => ArkaIcons.myDay,
      'document' => ArkaIcons.document,
      'fix' || 'service' => ArkaIcons.service,
      'stock_return' => ArkaIcons.truck,
      _ => ArkaIcons.myDay,
    };

ArkaTileColor _kindTile(DayTask t) => switch (t.filterGroup) {
      'calls' => ArkaTileColor.green,
      'visits' => ArkaTileColor.blue,
      'quotes' => ArkaTileColor.purple,
      'money' => ArkaTileColor.yellow,
      _ => ArkaTileColor.gray,
    };
