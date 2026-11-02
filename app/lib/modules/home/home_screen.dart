import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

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
import '../leads/leads_repository.dart';
import '../my_day/my_day_models.dart';
import '../my_day/my_day_repository.dart';
import '../my_day/my_day_sections.dart';
import '../my_day/my_day_time.dart';
import '../people/people_actions.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'home_attention.dart';

/// Home, as the Main board draws it: the date and a hello, today's check-in, the on-time streak,
/// what comes next from My Day, the day's numbers, the My Day line with the calls to log, and for those
/// with the rights Needs attention (every lead), Needs you and Team today. On Windows the same in the wide
/// frame. Live: My Day, the calls to log and Needs attention follow the live feed, and so do the pieces
/// Home borrows (homeLiveProvider); the minute tick only moves the times.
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
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(dayRightsProvider).valueOrNull ?? const <String>{};
    final name = me?.name ?? '';
    final first = name.trim().split(RegExp(r'\s+')).first;
    final tracked = me?.tracked ?? true;
    final day = ref.watch(myDayProvider).valueOrNull;
    final counts = day == null ? null : countDay(day.tasks, now);
    final canManage = rights.contains('people.manage');
    final seesTeam = rights.contains('attendance.view_all');
    final seesAttention = rights.contains('leads.all');

    if (ArkaFrame.isWide(context)) {
      return _WindowsHome(
        now: now,
        name: first,
        tracked: tracked,
        day: day,
        counts: counts,
        canManage: canManage,
        seesTeam: seesTeam,
        seesAttention: seesAttention,
        onRefresh: _refresh,
      );
    }
    return ArkaPage(
      onRefresh: _refresh,
      children: [
        ArkaLargeTitle(
          eyebrow: OfficeTime.longDate(now),
          title: 'Hello, $first',
          trailing: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => context.go('/more'),
            child: Semantics(button: true, label: 'My profile', child: PersonAvatar(staffId: me?.id, name: name, me: true)),
          ),
        ),
        if (tracked) const _CheckInCell(),
        if (tracked) const _StreakNote(),
        if (day != null) _NextUp(day: day, now: now),
        if (rights.contains('leads.assigned') && me != null) _WonThisMonth(me: me, now: now, day: day),
        if (counts != null) ...[
          const ArkaGap(),
          ArkaWidgetGrid(children: [
            ArkaWidget(number: '${counts.toDo}', label: 'To do today', onTap: () => context.go('/my-day')),
            ArkaWidget(number: '${counts.late}', label: 'Late', look: counts.late > 0 ? ArkaWidgetLook.red : ArkaWidgetLook.plain, onTap: () => context.go('/my-day')),
            ArkaWidget(number: '${counts.done}', label: 'Done today', onTap: () => context.go('/my-day')),
          ]),
        ],
        const ArkaGap(),
        _MyDayCell(now: now),
        if (seesAttention) const _NeedsAttention(),
        if (canManage) const _NeedsYou(),
        if (seesTeam) const _TeamToday(),
        const ArkaGap(24),
        ArkaQuickActions(children: [
          ArkaQuickAction(icon: ArkaIcons.addPerson, label: 'Add lead', onTap: () => context.push('/leads/new')),
          ArkaQuickAction(icon: ArkaIcons.camera, label: 'Check in', onTap: () => context.push('/check-in')),
          ArkaQuickAction(icon: ArkaIcons.myDay, label: 'My Day', onTap: () => context.go('/my-day')),
          if (canManage || rights.contains('tasks.watch'))
            ArkaQuickAction(icon: ArkaIcons.people, label: 'People', onTap: () => context.push('/more/people'))
          else
            ArkaQuickAction(icon: ArkaIcons.jobs, label: 'Jobs', onTap: () => context.go('/jobs')),
        ]),
      ],
    );
  }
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
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final position = await currentPosition();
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

/// The next thing on My Day as the board's Next visit card: the time, who, where, the call before
/// it if one is due, and the buttons.
class _NextUp extends ConsumerWidget {
  const _NextUp({required this.day, required this.now});

  final MyDayData day;
  final DateTime now;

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
    final phone = tracker.canDial && t.leadId != null ? ref.watch(leadPhoneByLeadProvider)[t.leadId] : null;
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
                isCall || isVisit ? 'Call $whoFirst' : 'Open',
                icon: isCall || isVisit ? ArkaIcons.call : ArkaIcons.chevron,
                onPressed: route == null && phone == null ? null : ((isCall || isVisit) ? call : () => context.push(route!)),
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

/// Needs attention, for those who see every lead: what broke its time limit, by kind, each opening the
/// Needs attention page.
class _NeedsAttention extends ConsumerWidget {
  const _NeedsAttention();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(homeAttentionProvider).valueOrNull;
    if (rows == null) return const SizedBox.shrink();
    final groups = attentionGroups(rows);
    void open() => context.push('/leads/attention');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel(
        'Needs attention',
        color: groups.isEmpty ? null : ArkaColors.late,
        action: groups.isEmpty ? null : 'See all',
        onAction: open,
      ),
      ArkaGroup(children: [
        if (groups.isEmpty)
          const ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft),
            title: 'Nothing is late',
            subtitle: 'First calls, follow-ups and call outcomes are all on time',
            dense: true,
          ),
        for (final (kind, n, list) in groups.take(4))
          ArkaCell(
            leading: ArkaTile(icon: kind == 'outcome_missing' || kind == 'unlogged_calls' ? ArkaIcons.call : ArkaIcons.attention, color: ArkaTileColor.softRed),
            title: attentionTitle(kind, n),
            subtitle: attentionLine(list),
            dense: true,
            chevron: true,
            onTap: open,
          ),
        if (groups.length > 4)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.attention, color: ArkaTileColor.softGray),
            title: '${groups.length - 4} more kinds',
            dense: true,
            chevron: true,
            onTap: open,
          ),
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

/// Who checked in today, when and where, for those who see everyone's attendance.
class _TeamToday extends ConsumerWidget {
  const _TeamToday();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamTodayProvider);
    final rows = team.valueOrNull;
    final inCount = rows?.where((t) => t.day?.checkedIn ?? false).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Team today', trailing: rows == null ? null : Text('$inCount of ${rows.length} in', style: ArkaType.label)),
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

/// Home in the Windows frame: the hello and the date, the day's numbers as KPI cards, then Your day
/// (with the calls to log) on the left and Needs attention, Needs you and Team today on the right.
class _WindowsHome extends ConsumerWidget {
  const _WindowsHome({
    required this.now,
    required this.name,
    required this.tracked,
    required this.day,
    required this.counts,
    required this.canManage,
    required this.seesTeam,
    required this.seesAttention,
    required this.onRefresh,
  });

  final DateTime now;
  final String name;
  final bool tracked;
  final MyDayData? day;
  final DayCounts? counts;
  final bool canManage;
  final bool seesTeam;
  final bool seesAttention;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider).valueOrNull;
    final inAt = today?.checkInAt;
    final outAt = today?.checkOutAt;
    final place = today?.place ?? 'selfie saved';
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    final requests = canManage ? (ref.watch(passwordRequestsProvider).valueOrNull ?? const <PasswordRequest>[]) : const <PasswordRequest>[];
    final team = seesTeam ? ref.watch(teamTodayProvider).valueOrNull : null;
    final teamIn = team?.where((t) => t.day?.checkedIn ?? false).length;
    final teamLate = team?.where((t) => t.day != null && t.day!.lateCountedMinutes > 0 && !t.day!.excused).length;
    final checkedIn = inAt != null;
    final calls = ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[];
    final attention = seesAttention ? ref.watch(homeAttentionProvider).valueOrNull : null;
    final attentionGroupsNow = attention == null ? const <(String, int, List<AttentionRow>)>[] : attentionGroups(attention);
    final attentionCount = attention == null ? null : attentionTotal(attention);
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
      if (seesAttention)
        ArkaKpi(
          label: 'Needs attention',
          number: attentionCount == null ? '' : '$attentionCount',
          small: attentionCount == null ? null : (attentionCount == 0 ? 'nothing late' : 'late on the time limits'),
          look: (attentionCount ?? 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
          onTap: () => context.push('/leads/attention'),
        ),
      if (seesTeam) ArkaKpi(label: 'Team checked in', number: team == null ? '' : '$teamIn of ${team.length}', small: teamLate == null || teamLate == 0 ? 'nobody late' : '$teamLate late'),
      if (canManage) ArkaKpi(label: 'Needs you', number: '${requests.length}', small: 'forgot the password', look: requests.isEmpty ? ArkaKpiLook.plain : ArkaKpiLook.gold),
    ];
    final sub = [
      OfficeTime.longDate(now),
      if (tracked && inAt != null) 'checked in ${_clock(inAt)}, $place',
      if (tracked && inAt == null) 'not checked in yet',
    ].join(' · ');
    final next = <DayTask>[];
    if (day != null) next.addAll(nextUp(day!.tasks, now, count: 4));
    return ArkaWinPage(
      onRefresh: onRefresh,
      children: [
        ArkaTop(title: 'Hello, $name', sub: sub, actions: [
          ArkaButton('Add a lead', icon: ArkaIcons.addPerson, kind: ArkaButtonKind.tint, small: true, onPressed: () => context.push('/leads/new')),
          if (tracked && !checkedIn) ArkaButton('Check in', icon: ArkaIcons.camera, small: true, onPressed: () => context.push('/check-in')),
        ]),
        ArkaKpiRow(columns: kpis.length < 5 ? 5 : kpis.length, children: kpis),
        ArkaWinColumns(flex: const [3, 2], children: [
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
                if (calls.isNotEmpty)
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
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (seesAttention && attention != null) ...[
              ArkaWinCard(
                title: 'Needs attention',
                trailing: attentionCount == null || attentionCount == 0 ? null : Text('$attentionCount', style: ArkaType.small.copyWith(color: ArkaColors.late)),
                children: [
                  ArkaRows(children: [
                    if (attentionGroupsNow.isEmpty)
                      const ArkaRow(
                        leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft),
                        title: 'Nothing is late',
                        subtitle: 'First calls, follow-ups and call outcomes are all on time',
                      ),
                    for (final (kind, n, list) in attentionGroupsNow.take(5))
                      ArkaRow(
                        leading: ArkaTile(icon: kind == 'outcome_missing' || kind == 'unlogged_calls' ? ArkaIcons.call : ArkaIcons.attention, color: ArkaTileColor.softRed),
                        title: attentionTitle(kind, n),
                        subtitle: attentionLine(list),
                        trailing: const ArkaChevron(),
                        onTap: () => context.push('/leads/attention'),
                      ),
                  ]),
                ],
              ),
              const SizedBox(height: 16),
            ],
            if (canManage && requests.isNotEmpty) ...[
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
              const SizedBox(height: 16),
            ],
            if (seesTeam)
              ArkaWinCard(
                title: 'Team today',
                trailing: team == null ? null : Text('$teamIn of ${team.length} in', style: ArkaType.small),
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
          ]),
        ]),
      ],
    );
  }
}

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
