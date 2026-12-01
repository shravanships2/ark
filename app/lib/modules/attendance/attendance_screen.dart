import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../my_day/my_day_time.dart';
import '../people/people_actions.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'attendance_models.dart';
import 'attendance_repository.dart';
import 'attendance_requests.dart';
import 'leave.dart';

/// Attendance (the sidebar's Attendance; More on the phone), as the Attendance board draws it: the requests
/// waiting for a decision (coming late, leaving early, checking in away) with Approve and Decline for the
/// holders of `attendance.approve` (the CEO, the Operations manager and the Founder), never on their own; the
/// requests decided this week; and, for those who see everyone's attendance, today's team. The month day by
/// day and the salary table come with the reports (sprint 3e). Someone without the attendance rights sees
/// their own requests here.
class AttendanceScreen extends ConsumerStatefulWidget {
  const AttendanceScreen({super.key});

  @override
  ConsumerState<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends ConsumerState<AttendanceScreen> {
  final Set<String> _busy = {};

  Future<void> _refresh() async {
    final container = ProviderScope.containerOf(context, listen: false);
    container.invalidate(attendanceRequestsProvider);
    container.invalidate(teamTodayProvider);
    try {
      await container.read(attendanceRequestsProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  /// Approves, or declines after a yes when [ask] (Windows: one click on Decline is not enough).
  Future<void> _decide(AttendanceRequest r, String name, {required bool approve, bool ask = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(attendanceRepositoryProvider);
    final now = ref.read(clockProvider)();
    if (!approve && ask) {
      final go = await confirmSheet(context, title: 'Decline $name\'s request?', line: declineMeans(r), yes: 'Decline');
      if (!go || !mounted) return;
    }
    setState(() => _busy.add(r.id));
    try {
      await repo.decide(r.id, approve: approve);
      container.invalidate(attendanceRequestsProvider);
      container.invalidate(teamTodayProvider);
      messenger.showSnackBar(SnackBar(content: Text('${approve ? 'Approved' : 'Declined'}: ${requestTitle(r, name, now)}.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(AttendanceRepository.explainDecision(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _open(AttendanceRequest r, String name) async {
    final now = ref.read(clockProvider)();
    final approve = await showArkaSheet<bool>(context, builder: (_) => RequestSheet(request: r, name: name, now: now));
    if (approve == null || !mounted) return;
    await _decide(r, name, approve: approve);
  }

  @override
  Widget build(BuildContext context) {
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final now = ref.watch(clockProvider)();
    final async = ref.watch(attendanceRequestsProvider);
    final book = async.valueOrNull;
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final seesAll = rights.contains('attendance.view_all');
    final approves = rights.contains('attendance.approve');
    final team = seesAll ? ref.watch(teamTodayProvider).valueOrNull : null;
    final ahead = ref.watch(leavesAheadProvider).valueOrNull ?? const <LeaveAhead>[];
    final wide = ArkaFrame.isWide(context);

    String nameOf(String? id) => people.where((p) => p.id == id).map((p) => p.name).firstOrNull ?? 'Someone';
    Person? personNamed(String name) => people.where((p) => p.name == name && !p.archived).firstOrNull;

    final waiting = book?.waiting ?? const <AttendanceRequest>[];
    final decided = book?.decided ?? const <AttendanceRequest>[];
    final forMe = waitingFor(waiting, meId: meId, rights: rights);
    final decidedToday = decided.where((r) => r.decidedAt != null && OfficeTime.dayDiff(r.decidedAt!, now) == 0).length;
    final numbers = team == null ? null : teamNumbers(team);

    final note = !approves
        ? (seesAll
            ? 'Read only: you see everyone\'s requests. The CEO, the Operations manager and the Founder decide them.'
            : 'Your own requests. The CEO, the Operations manager and the Founder decide them.')
        : null;
    const rule = 'Nobody decides their own request: another approver does. Away from the office, a check-in waits for a decision and counts '
        'once approved, at the time it was made; declined, it counts as late.';
    final error = async.hasError && book == null ? AttendanceRepository.explainDecision(async.error!) : null;
    final waitingTitle = approves ? 'Waiting for you' : 'Waiting for a decision';

    // the waiting requests: the approver's buttons on Windows, a tap to decide on the phone
    Widget? waitingTrailing(AttendanceRequest r) {
      final name = nameOf(r.staffId);
      if (canDecide(r, meId: meId, rights: rights)) {
        if (!wide) return null;
        final busy = _busy.contains(r.id);
        return Row(mainAxisSize: MainAxisSize.min, children: [
          ArkaButton('Decline', kind: ArkaButtonKind.gray, small: true, onPressed: busy ? null : () => _decide(r, name, approve: false, ask: true)),
          const SizedBox(width: 8),
          ArkaButton('Approve', small: true, onPressed: busy ? null : () => _decide(r, name, approve: true)),
        ]);
      }
      if (r.staffId == meId) return const ArkaTag('Yours', small: true);
      return const ArkaTag('Waiting', small: true);
    }

    ArkaStatus toneOf(String tone) => switch (tone) {
          'ok' => ArkaStatus.ok,
          'late' => ArkaStatus.late,
          'out' => ArkaStatus.out,
          'cust' => ArkaStatus.cust,
          'mint' => ArkaStatus.mint,
          _ => ArkaStatus.wait,
        };
    Widget decidedTag(AttendanceRequest r) => ArkaTag(decidedWords(r), status: r.status == 'approved' ? ArkaStatus.ok : ArkaStatus.late, small: true);
    // Build 20: someone on leave today and not checked in reads On leave, not Not in yet
    ({String words, String tone}) tagOf(TeamDay t) =>
        (t.day == null || !t.day!.checkedIn) && onLeaveToday(ahead, t.staffId, now) ? (words: 'On leave', tone: 'out') : dayTag(t.day);
    String dayLine(AttendanceDay? d, {String? staffId}) {
      if ((d == null || !d.checkedIn) && onLeaveToday(ahead, staffId, now)) return onLeaveWords(ahead, staffId, now) ?? 'On leave';
      if (d == null || !d.checkedIn) return 'Not checked in yet';
      final inAt = OfficeTime.clock(d.checkInAt!);
      final where = (d.place ?? '').trim();
      final out = d.checkOutAt == null ? '' : ' · out ${OfficeTime.clock(d.checkOutAt!)}${d.autoCheckOut ? ', auto' : ''}';
      return '${where.isEmpty ? 'In $inAt' : 'In $inAt, $where'}$out';
    }

    if (wide) {
      final sub = [
        OfficeTime.longDate(now),
        if (numbers != null) '${numbers.checkedIn} of ${numbers.of} checked in',
        waiting.isEmpty ? 'nothing waiting' : (waiting.length == 1 ? '1 request waiting' : '${waiting.length} requests waiting'),
      ].join(' · ');
      return ArkaWinPage(onRefresh: _refresh, children: [
        ArkaTop(title: 'Attendance', sub: sub),
        if (note != null) ArkaNote(icon: ArkaIcons.lock, text: note, margin: EdgeInsets.zero),
        if (error != null) ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: error, margin: EdgeInsets.zero),
        ArkaKpiRow(columns: 4, children: [
          ArkaKpi(label: 'Checked in today', number: numbers == null ? '' : '${numbers.checkedIn} of ${numbers.of}'),
          ArkaKpi(label: 'Late today', number: numbers == null ? '' : '${numbers.late}', look: (numbers?.late ?? 0) > 0 ? ArkaKpiLook.gold : ArkaKpiLook.plain),
          ArkaKpi(
            label: approves ? 'Waiting for you' : 'Waiting',
            number: '${approves ? forMe : waiting.length}',
            small: approves ? 'requests to approve or decline' : 'requests not decided yet',
            look: (approves ? forMe : 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
          ),
          ArkaKpi(label: 'Decided today', number: '$decidedToday', small: decided.isEmpty ? null : '${decided.length} this week'),
        ]),
        if (team != null)
          ArkaTable(
            columns: const [
              ArkaTableColumn('Person', flex: 1.2),
              ArkaTableColumn('Checked in', width: 110),
              ArkaTableColumn('Where', flex: 1.6),
              ArkaTableColumn('Checked out', width: 120),
              ArkaTableColumn('Today', width: 190),
            ],
            rows: [
              for (final t in team)
                ArkaTableRow([
                  Row(children: [
                    PersonAvatar(staffId: personNamed(t.name)?.id, name: t.name, size: ArkaAvatarSize.sm),
                    const SizedBox(width: 10),
                    Expanded(child: ArkaTableName(t.name, line: personNamed(t.name)?.roles.join(', '))),
                  ]),
                  ArkaTableText(t.day?.checkInAt == null ? 'Not yet' : OfficeTime.clock(t.day!.checkInAt!), tabular: true),
                  ArkaTableText((t.day?.place ?? '').trim().isEmpty ? '' : t.day!.place!.trim()),
                  ArkaTableText(t.day?.checkOutAt == null ? '' : '${OfficeTime.clock(t.day!.checkOutAt!)}${t.day!.autoCheckOut ? ', auto' : ''}', tabular: true),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ArkaTag(tagOf(t).words, status: toneOf(tagOf(t).tone), small: true),
                  ),
                ], attention: t.day?.waitingForApproval ?? false),
            ],
          ),
        const LeaveSection(wide: true),
        ArkaWinColumns(children: [
          ArkaWinCard(
            title: waitingTitle,
            trailing: Text('${waiting.length}', style: ArkaType.small),
            children: [
              ArkaRows(children: [
                if (book == null && error == null) const ArkaRow(title: 'Looking at the requests'),
                if (book != null && waiting.isEmpty)
                  const ArkaRow(
                    leading: ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.softGreen),
                    title: 'Nothing waiting',
                    subtitle: 'A new request shows here, and in the notifications of everyone who approves.',
                  ),
                for (final r in waiting)
                  ArkaRow(
                    leading: PersonAvatar(staffId: r.staffId, name: nameOf(r.staffId), size: ArkaAvatarSize.sm),
                    title: requestTitle(r, nameOf(r.staffId), now),
                    subtitle: requestLine(r, now, own: r.staffId == meId),
                    trailing: waitingTrailing(r),
                  ),
              ]),
              const SizedBox(height: 12),
              Text('Decided this week', style: ArkaType.winCardTitle),
              const SizedBox(height: 4),
              ArkaRows(children: [
                if (book != null && decided.isEmpty) const ArkaRow(title: 'None this week', minHeight: 44),
                for (final r in decided)
                  ArkaRow(
                    leading: PersonAvatar(staffId: r.staffId, name: nameOf(r.staffId), size: ArkaAvatarSize.sm),
                    title: requestTitle(r, nameOf(r.staffId), now),
                    subtitle: requestLine(r, now, decidedByName: r.decidedBy == null ? null : nameOf(r.decidedBy)),
                    trailing: decidedTag(r),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(rule, style: ArkaType.tiny),
            ],
          ),
          if (team == null)
            const ArkaWinCard(title: 'Today', children: [
              ArkaRows(children: [
                ArkaRow(title: 'Everyone\'s check-ins', subtitle: 'Shown to those who see everyone\'s attendance.'),
              ]),
            ])
          else
            ArkaWinCard(title: 'What counts', children: [
              ArkaRows(children: const [
                ArkaRow(
                  leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.orange),
                  title: 'Late, early leave and away',
                  subtitle: 'The office hours, the grace and the days off are in Settings, Office hours and holidays.',
                ),
                ArkaRow(
                  leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.green),
                  title: 'Who decides',
                  subtitle: 'The CEO, the Operations manager and the Founder approve or decline. Nobody decides their own.',
                ),
              ]),
            ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: const ArkaNavBar(title: 'Attendance', back: 'Profile'),
      onRefresh: _refresh,
      children: [
        if (note != null) ArkaNote(icon: ArkaIcons.lock, text: note),
        if (error != null) ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: error),
        if (numbers != null) ...[
          const ArkaGap(),
          ArkaWidgetGrid(children: [
            ArkaWidget(number: '${numbers.checkedIn} of ${numbers.of}', label: 'Checked in today'),
            ArkaWidget(number: '${numbers.late}', label: 'Late today', look: numbers.late > 0 ? ArkaWidgetLook.gold : ArkaWidgetLook.plain),
            ArkaWidget(
              number: '${approves ? forMe : waiting.length}',
              label: approves ? 'Waiting for you' : 'Waiting',
              look: approves && forMe > 0 ? ArkaWidgetLook.red : ArkaWidgetLook.plain,
            ),
          ]),
        ],
        ArkaLabel(waitingTitle, first: note == null && numbers == null, trailing: Text('${waiting.length}', style: ArkaType.small)),
        ArkaGroup(children: [
          if (book == null && error == null) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.clock, color: ArkaTileColor.softGray), title: 'Looking at the requests'),
          if (book != null && waiting.isEmpty)
            const ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.softGreen),
              title: 'Nothing waiting',
              subtitle: 'A new request shows here and in the notifications.',
            ),
          for (final r in waiting)
            ArkaCell(
              leading: PersonAvatar(staffId: r.staffId, name: nameOf(r.staffId)),
              title: requestTitle(r, nameOf(r.staffId), now),
              subtitle: requestLine(r, now, own: r.staffId == meId),
              trailing: _busy.contains(r.id) ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: ArkaColors.tint)) : waitingTrailing(r),
              chevron: canDecide(r, meId: meId, rights: rights) && !_busy.contains(r.id),
              onTap: canDecide(r, meId: meId, rights: rights) && !_busy.contains(r.id) ? () => _open(r, nameOf(r.staffId)) : null,
            ),
        ]),
        const ArkaCaption(rule),
        const LeaveSection(),
        const ArkaLabel('Decided this week'),
        ArkaGroup(children: [
          if (book != null && decided.isEmpty) const ArkaCell(title: 'None this week'),
          for (final r in decided)
            ArkaCell(
              leading: PersonAvatar(staffId: r.staffId, name: nameOf(r.staffId)),
              title: requestTitle(r, nameOf(r.staffId), now),
              subtitle: requestLine(r, now, decidedByName: r.decidedBy == null ? null : nameOf(r.decidedBy)),
              trailing: decidedTag(r),
            ),
        ]),
        if (team != null) ...[
          const ArkaLabel('Today'),
          ArkaGroup(children: [
            for (final t in team)
              ArkaCell(
                leading: PersonAvatar(staffId: personNamed(t.name)?.id, name: t.name),
                title: t.name,
                subtitle: dayLine(t.day, staffId: t.staffId),
                trailing: ArkaTag(tagOf(t).words, status: toneOf(tagOf(t).tone), small: true),
              ),
          ]),
        ],
      ],
    );
  }
}

/// One request to decide, on the phone: who asks what for which day, the reason, and what Approve and Decline
/// each do to the day. Pops true for Approve, false for Decline.
class RequestSheet extends StatelessWidget {
  const RequestSheet({super.key, required this.request, required this.name, required this.now});

  final AttendanceRequest request;
  final String name;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final r = request;
    return ArkaSheet(
      title: name,
      subtitle: requestWhat(r, now),
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: r.reason.isEmpty ? 'No reason given' : '"${r.reason}"', subtitle: 'Sent ${OfficeTime.when(r.createdAt, now)}'),
          if (r.kind == 'away' && (r.place ?? '').trim().isNotEmpty) ArkaCell(title: r.place!.trim(), subtitle: 'Where they check in'),
        ]),
        const ArkaLabel('What it does'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.green), title: 'Approve', subtitle: approveMeans(r)),
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.gray), title: 'Decline', subtitle: declineMeans(r)),
        ]),
        const ArkaCaption('A decision cannot be changed here afterwards. They get a notification either way.'),
        ArkaActions(padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), children: [
          ArkaButton('Approve', icon: ArkaIcons.check, block: true, onPressed: () => Navigator.pop(context, true)),
          ArkaButton('Decline', kind: ArkaButtonKind.gray, block: true, onPressed: () => Navigator.pop(context, false)),
          ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
        ]),
      ],
    );
  }
}
