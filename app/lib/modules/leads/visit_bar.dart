import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/contact.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import 'lead_actions.dart' show openMeetingEnd;
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'visit_moves.dart';

/// The person's visit from Start the trip to the end of the meeting, live: the visit bar's.
final myOpenVisitProvider = FutureProvider.autoDispose<VisitBooking?>((ref) async {
  watchLive(ref, {'survey_bookings'});
  final me = await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).myOpenVisit(me.id);
});

/// What the bar says and which button it holds at each step (solution, section 11 A).
({String line, String? button}) visitBarWords(VisitBooking b, DateTime now) {
  String at(DateTime t) => OfficeTime.clock(OfficeTime.wall(t));
  switch (b.step) {
    case 'on_the_way':
      return (line: 'On the way since ${at(b.leftAt!)}${b.lateMinutes == null ? '' : ', ${b.lateMinutes} min late'}', button: 'I have reached');
    case 'reached':
      return (line: 'Reached at ${at(b.reachedAt!)}', button: 'Start the meeting');
    case 'waiting':
      return (line: 'Customer not here, waiting since ${at(b.waitStartedAt!)}', button: 'Customer came');
    case 'meeting':
      final ran = now.toUtc().difference(b.meetingStartedAt!.toUtc());
      return ran >= stillInMeetingAfter
          ? (line: 'Still in the meeting? Started ${spanWords(ran)} ago', button: 'End the meeting')
          : (line: 'In the meeting, ${spanWords(ran)}', button: 'End the meeting');
    default:
      return (line: '', button: null);
  }
}

/// Build 16 (F1, solution section 11 A): one slim bar above the tab bar on every phone screen while a visit
/// is on the way or in its meeting. It names the customer and the step and holds the next button, so the
/// executive can leave the lead page for a call, the map or another lead and still go on with the visit.
/// After 2 hours in a meeting it asks "Still in the meeting?". A tap on the bar opens the lead.
class VisitBar extends ConsumerStatefulWidget {
  const VisitBar({super.key, this.onEndMeeting});

  /// End the meeting opens the End the meeting page (openMeetingEnd); given here to replace it in tests.
  final void Function(BuildContext context, VisitBooking visit)? onEndMeeting;

  @override
  ConsumerState<VisitBar> createState() => _VisitBarState();
}

class _VisitBarState extends ConsumerState<VisitBar> {
  bool _busy = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _go(VisitBooking b) async {
    if (_busy) return;
    if (b.step == 'meeting') {
      final end = widget.onEndMeeting;
      if (end != null) {
        end(context, b);
      } else {
        await openMeetingEnd(context, b.leadId, b.id);
      }
      return;
    }
    final moves = VisitMoves(ref.read(leadsRepositoryProvider));
    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _busy = true);
    try {
      switch (b.step) {
        case 'on_the_way':
          await moves.reach(b);
        case 'reached' || 'waiting':
          await moves.startMeeting(b);
      }
      ref.invalidate(myOpenVisitProvider);
    } catch (e) {
      messenger?.showSnackBar(SnackBar(content: Text(e is StateError ? e.message : LeadsRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(myOpenVisitProvider).valueOrNull;
    if (b == null || !b.isOpen || b.leftAt == null) return const SizedBox.shrink();
    final now = ref.watch(clockProvider)();
    final words = visitBarWords(b, now);
    return Material(
      color: ArkaColors.okBg,
      child: InkWell(
        onTap: () => context.push('/leads/${b.leadId}'),
        child: Container(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep))),
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(children: [
            const ArkaPicture('navigate', size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(b.leadName ?? 'Site visit', maxLines: 1, overflow: TextOverflow.ellipsis, style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w700)),
                Text(words.line, maxLines: 1, overflow: TextOverflow.ellipsis, style: ArkaType.caption),
              ]),
            ),
            // Build 16 (F3): the route to the site, while on the way
            if (b.step == 'on_the_way' && b.leadLat != null && b.leadLng != null)
              ArkaIconButton(icon: ArkaIcons.directions, label: 'Open in Maps', onPressed: () => openMaps(lat: b.leadLat, lng: b.leadLng)),
            if (words.button != null) ...[
              const SizedBox(width: 10),
              ArkaButton(_busy ? 'Saving' : words.button!, small: true, onPressed: _busy ? null : () => _go(b)),
            ],
          ]),
        ),
      ),
    );
  }
}
