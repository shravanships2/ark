import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/location.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/attendance_rules.dart';
import '../my_day/my_day_summary.dart';
import '../people/people_actions.dart';
import '../people/people_repository.dart';

/// Home: who you are, today's check-in, the on-time streak, what needs you, the team today, and what
/// comes next.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).valueOrNull;
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    final tracked = me?.tracked ?? true;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(meProvider); // today, the streak, the requests and the team follow it
            ref.invalidate(rulesProvider);
            try {
              await ref.read(todayProvider.future);
            } catch (_) {
              // the card shows the error itself
            }
          },
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(DateFormat('EEEE, d MMMM').format(DateTime.now()).toUpperCase(),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink2, letterSpacing: 0.4)),
                const SizedBox(height: 2),
                Text('Hello, ${me?.name ?? ''}',
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: ArkaColors.ink)),
              ]),
            ),
            const MyDaySummary(),
            if (tracked) const _TodayCard(),
            if (tracked && streak > 0)
              Note(icon: Icons.verified_outlined, text: 'On time $streak ${streak == 1 ? 'day' : 'days in a row'}. Thank you.'),
            if (rights.contains('people.manage')) const _PasswordRequests(),
            if (rights.contains('attendance.view_all')) const _TeamToday(),
            const SectionLabel('Coming next'),
            const Group(children: [
              Cell(icon: Icons.currency_rupee, title: 'Money and bank loans', subtitle: 'The money page, collections by person, the loan lane'),
              Cell(icon: Icons.photo_camera_outlined, title: 'Photos and documents', subtitle: 'Saved to Google Drive, scanners on the phone'),
              Cell(icon: Icons.calculate_outlined, title: 'Quote Maker', subtitle: 'Built in, for Windows and Android'),
              Cell(icon: Icons.insights_outlined, title: 'Owner dashboards and service', subtitle: 'The whole business on one page, service tickets'),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _TodayCard extends ConsumerStatefulWidget {
  const _TodayCard();

  @override
  ConsumerState<_TodayCard> createState() => _TodayCardState();
}

class _TodayCardState extends ConsumerState<_TodayCard> {
  bool _busy = false;

  static String _clock(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

  Future<void> _checkOut(AttendanceRules rules) async {
    if (_busy) return;
    // Taken before any wait: the card may be gone by the time the phone answers.
    final repo = ref.read(attendanceRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final officeEnd = AttendanceRules.clockText(rules.officeEndMinutes);
    final now = DateTime.now();
    final early = rules.isWorkingWeekday(now) ? rules.earlyMinutes(now) : 0;
    if (early > 0) {
      final go = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Check out before $officeEnd?'),
          content: Text('$early minutes before office end count as early leave, unless Shravan approved it.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Stay checked in')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Check out')),
          ],
        ),
      );
      if (go != true) return;
    }
    if (mounted) setState(() => _busy = true);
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
          loading: () => const Group(children: [Cell(icon: Icons.photo_camera_outlined, title: 'Looking at today')]),
          error: (e, _) => Group(children: [
            Cell(icon: Icons.wifi_off_rounded, title: 'Today could not load', subtitle: AttendanceRepository.explain(e)),
          ]),
          data: (AttendanceDay? day) {
            if (day == null || !day.checkedIn) {
              return Group(children: [
                Cell(
                  icon: Icons.photo_camera_outlined,
                  title: 'Check in with a selfie',
                  subtitle: 'Office hours ${rules.officeHours}, on time until ${rules.onTimeUntil}',
                  trailing: const Icon(Icons.chevron_right, color: Color(0xFFC7C7CC)),
                  onTap: () => context.push('/check-in'),
                ),
              ]);
            }
            final String status;
            if (day.waitingForApproval) {
              status = 'Away from the office: waiting for Shravan';
            } else if (day.checkOutAt != null) {
              status = 'Checked out ${_clock(day.checkOutAt!)}${day.autoCheckOut ? ', closed at office end' : ''}';
            } else {
              status = 'Location shared until you check out at $officeEnd';
            }
            return Group(children: [
              Cell(
                icon: Icons.photo_camera_outlined,
                title: 'Checked in ${_clock(day.checkInAt!)}, ${day.place ?? 'selfie saved'}',
                subtitle: status,
                trailing: day.checkOutAt == null
                    ? TextButton(
                        onPressed: _busy ? null : () => _checkOut(rules),
                        child: Text(_busy ? 'Checking out' : 'Check out'),
                      )
                    : null,
              ),
            ]);
          },
        );
  }
}

/// Forgotten-password requests, for Shravan (CEO): one tap sets a new password to pass on.
class _PasswordRequests extends ConsumerWidget {
  const _PasswordRequests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.watch(passwordRequestsProvider).valueOrNull ?? const <PasswordRequest>[];
    if (requests.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('Needs you'),
      Group(children: [
        for (final r in requests)
          Cell(
            icon: Icons.lock_reset,
            tile: ArkaColors.goldSoft,
            iconColor: ArkaColors.goldInk,
            title: '${r.name} forgot the password',
            subtitle: 'Set a new one and tell them',
            trailing: const Icon(Icons.chevron_right, color: Color(0xFFC7C7CC)),
            onTap: () => newPasswordFor(context, ref, staffId: r.staffId, name: r.name),
          ),
      ]),
    ]);
  }
}

/// Who checked in today, when and where, for those who see everyone's attendance.
class _TeamToday extends ConsumerWidget {
  const _TeamToday();

  static String _clock(DateTime t) => DateFormat('h:mm a').format(t).toLowerCase();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionLabel('Team today'),
      ref.watch(teamTodayProvider).when(
            loading: () => const Group(children: [Cell(icon: Icons.groups_outlined, title: 'Looking at the team')]),
            error: (e, _) => Group(children: [
              Cell(icon: Icons.wifi_off_rounded, title: 'The team could not load', subtitle: AttendanceRepository.explain(e)),
            ]),
            data: (rows) => Group(children: [for (final t in rows) _line(t)]),
          ),
    ]);
  }

  Widget _line(TeamDay t) {
    final d = t.day;
    if (d == null || !d.checkedIn) {
      return Cell(icon: Icons.schedule, tile: ArkaColors.waitBg, iconColor: ArkaColors.wait, title: t.name, subtitle: 'Not checked in yet');
    }
    final isLate = d.lateCountedMinutes > 0 && !d.excused;
    final parts = <String>['In ${_clock(d.checkInAt!)}'];
    if (d.place != null) parts.add(d.place!);
    if (d.checkOutAt != null) parts.add('out ${_clock(d.checkOutAt!)}${d.autoCheckOut ? ' (closed by Arka)' : ''}');
    if (d.waitingForApproval) {
      parts.add('away, waiting for approval');
    } else if (isLate) {
      parts.add('counts late');
    }
    final (Color tile, Color fg, IconData icon) = d.waitingForApproval
        ? (ArkaColors.goldSoft, ArkaColors.goldInk, Icons.place_outlined)
        : isLate
            ? (ArkaColors.lateBg, ArkaColors.late, Icons.timer_outlined)
            : (ArkaColors.okBg, ArkaColors.ok, Icons.check_circle_outline);
    return Cell(icon: icon, tile: tile, iconColor: fg, title: t.name, subtitle: parts.join(', '));
  }
}
