import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart' show myRightsProvider;
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// One day of the Visits page: the site visits (with the lead), the technical surveys, and for the CEO the
/// visits of the last 7 days to check.
typedef VisitsDay = ({List<VisitBooking> visits, List<Map<String, dynamic>> surveys, List<({VisitBooking visit, String why})> toCheck});

final visitsDayProvider = FutureProvider.autoDispose.family<VisitsDay, String>((ref, dayKey) async {
  watchLive(ref, {'survey_bookings', 'site_checks', 'surveys'});
  await ref.watch(meProvider.future);
  final repo = ref.watch(leadsRepositoryProvider);
  final day = DateTime.parse(dayKey);
  final rights = await ref.watch(myRightsProvider.future);
  final checks = rights.contains('leads.all') || rights.contains('view.all') || rights.contains('quotes.desk');
  final parts = await Future.wait<Object>([
    repo.visitsOn(day),
    repo.surveysOn(day),
    if (checks) repo.visitsToCheck(),
  ]);
  return (
    visits: parts[0] as List<VisitBooking>,
    surveys: parts[1] as List<Map<String, dynamic>>,
    toCheck: checks ? parts[2] as List<({VisitBooking visit, String why})> : const <({VisitBooking visit, String why})>[],
  );
});

/// Where a visit stands, in words, for the board.
String boardVisitWords(VisitBooking b) => switch (b.status) {
      'met' || 'done' => b.verified == true ? 'Met, verified' : 'Met',
      'couldnt_meet' => 'Not done',
      'cancelled' => 'Called off',
      _ => switch (b.step) {
          'on_the_way' => 'On the way',
          'reached' || 'waiting' => 'At the site',
          'meeting' => 'In the meeting',
          'leave' => 'Confirmed',
          _ => b.status == 'confirmed' ? 'Confirmed' : 'Tentative',
        },
    };

ArkaStatus boardVisitStatus(VisitBooking b) => switch (b.status) {
      'met' || 'done' => ArkaStatus.ok,
      'couldnt_meet' => ArkaStatus.late,
      _ => b.leftAt != null ? ArkaStatus.out : ArkaStatus.wait,
    };

/// Build 16 (Step 2 D): the Windows Visits page, the survey board of one day: the visits still to give an
/// executive at the top, then each executive's visits by time with where each stands, the technical surveys
/// of the day, and for the CEO the visits of the last 7 days to check (Not verified, no photos, the pin
/// moved over 1 km).
class VisitsBoardScreen extends ConsumerStatefulWidget {
  const VisitsBoardScreen({super.key});

  @override
  ConsumerState<VisitsBoardScreen> createState() => _VisitsBoardScreenState();
}

class _VisitsBoardScreenState extends ConsumerState<VisitsBoardScreen> {
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final day = _day ?? OfficeTime.todayOf(now);
    final async = ref.watch(visitsDayProvider(OfficeTime.dayKey(day)));
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final d = async.valueOrNull;
    final visits = [for (final b in d?.visits ?? const <VisitBooking>[]) b]..sort((a, b) => a.visitAt.compareTo(b.visitAt));
    final unassigned = [for (final b in visits) if (b.executiveId == null && b.isOpen) b];
    final byExec = <String, List<VisitBooking>>{};
    for (final b in visits) {
      if (b.executiveId != null) byExec.putIfAbsent(b.executiveId!, () => []).add(b);
    }

    Widget visitRow(VisitBooking b, {String? why}) => ArkaRow(
          title: b.leadName ?? 'Lead',
          subtitle: why ?? [OfficeTime.clock(OfficeTime.wall(b.visitAt)), if ((b.area ?? '').isNotEmpty) b.area!, LeadWords.of(LeadWords.slots, b.slot)].join(' · '),
          trailing: ArkaTag(why == null ? boardVisitWords(b) : OfficeTime.dayAndTime(b.meetingStartedAt ?? b.visitAt), status: why == null ? boardVisitStatus(b) : ArkaStatus.cust, small: true),
          onTap: () => context.go('/leads/${b.leadId}'),
          minHeight: 48,
        );

    final dayWords = OfficeTime.dayWord(day, now: now);
    return ArkaWinPage(children: [
      ArkaTop(title: 'Visits', sub: '$dayWords · ${visits.length} ${visits.length == 1 ? 'visit' : 'visits'} · ${d?.surveys.length ?? 0} technical ${d?.surveys.length == 1 ? 'survey' : 'surveys'}', actions: [
        ArkaButton('Earlier', kind: ArkaButtonKind.gray, small: true, onPressed: () => setState(() => _day = day.subtract(const Duration(days: 1)))),
        ArkaButton('Today', kind: ArkaButtonKind.gray, small: true, onPressed: () => setState(() => _day = null)),
        ArkaButton('Later', kind: ArkaButtonKind.gray, small: true, onPressed: () => setState(() => _day = day.add(const Duration(days: 1)))),
      ]),
      if (async.hasError) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: LeadsRepository.explain(async.error!)),
      if (async.isLoading && d == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      if (d != null)
        ArkaWinColumns(flex: const [3, 2], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (unassigned.isNotEmpty) ...[
              ArkaWinCard(title: 'To give an executive', children: [ArkaRows(children: [for (final b in unassigned) visitRow(b)])]),
              const SizedBox(height: 16),
            ],
            if (byExec.isEmpty && unassigned.isEmpty) const ArkaWinCard(children: [Text('No site visits on this day.')]),
            for (final e in byExec.entries) ...[
              ArkaWinCard(title: staff?.nameOf(e.key) ?? 'Executive', children: [ArkaRows(children: [for (final b in e.value) visitRow(b)])]),
              const SizedBox(height: 16),
            ],
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaWinCard(title: 'Technical surveys', children: [
              if (d.surveys.isEmpty) const Text('None on this day.'),
              ArkaRows(children: [
                for (final c in d.surveys)
                  ArkaRow(
                    title: '${readMap(c['leads'])['name'] ?? 'Lead'}',
                    subtitle: [
                      if (c['check_at'] is String) OfficeTime.clock(OfficeTime.wall(DateTime.parse(c['check_at'] as String))),
                      'with ${staff?.nameOf(c['installer_id'] as String?) ?? 'the technician'}',
                    ].join(' · '),
                    trailing: ArkaTag(
                      c['status'] == 'done' ? LeadWords.of(LeadWords.checkResults, c['result'] as String?) : (c['reached_at'] != null ? 'At the site' : (c['left_at'] != null ? 'On the way' : 'Asked')),
                      status: c['status'] == 'done' ? ArkaStatus.ok : ArkaStatus.wait,
                      small: true,
                    ),
                    onTap: () => context.go('/leads/${c['lead_id']}'),
                    minHeight: 48,
                  ),
              ]),
            ]),
            if (d.toCheck.isNotEmpty) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'To check, last 7 days', children: [ArkaRows(children: [for (final x in d.toCheck) visitRow(x.visit, why: x.why)])]),
            ],
          ]),
        ]),
    ]);
  }
}
