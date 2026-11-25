import 'package:arka/modules/leads/lead_visit_steps.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/visit_bar.dart';
import 'package:arka/modules/leads/visit_moves.dart';
import 'package:arka/modules/location/location_models.dart' show metersBetween;
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_visit_row.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part F1 (docs/leads-visits-quotes.md, section 4): where a visit stands among its steps.

VisitBooking visit(Map<String, dynamic> m) => VisitBooking.fromMap({
      'id': 'v1',
      'lead_id': 'l1',
      'day': '2026-11-02',
      'slot': 'morning',
      'visit_at': '2026-11-02T06:30:00Z',
      'status': 'pencilled',
      ...m,
    });

void main() {
  test('the steps, from the booking\'s facts', () {
    expect(visit({}).step, 'confirm');
    expect(visit({'confirm_result': 'no_answer', 'confirm_tries': 1}).step, 'confirm');
    expect(visit({'status': 'confirmed'}).step, 'leave');
    expect(visit({'confirm_result': 'go_anyway'}).step, 'leave');
    expect(visit({'status': 'confirmed', 'left_at': '2026-11-02T05:50:00Z'}).step, 'on_the_way');
    expect(visit({'status': 'confirmed', 'reached_at': '2026-11-02T06:14:00Z'}).step, 'reached');
    expect(visit({'status': 'confirmed', 'reached_at': '2026-11-02T06:14:00Z', 'wait_started_at': '2026-11-02T06:15:00Z'}).step, 'waiting');
    expect(visit({'status': 'confirmed', 'meeting_started_at': '2026-11-02T06:20:00Z'}).step, 'meeting');
    expect(visit({'status': 'met'}).step, 'over');
    expect(visitStepIndex('reached'), 2);
  });

  test('the visit reads its new facts', () {
    final v = visit({'reached_distance_m': 35, 'code_state': 'off', 'verified': false, 'moves_by_customer': 2, 'late_minutes': 20});
    expect(v.reachedDistanceM, 35);
    expect(v.codeState, 'off');
    expect(v.verified, isFalse);
    expect(v.movesByCustomer, 2);
    expect(v.lateMinutes, 20);
    final w = visit({'wait_started_at': '2026-11-02T06:15:00Z'});
    expect(waitedMinutes(w, DateTime.utc(2026, 11, 2, 6, 21)), 6);
  });

  // Build 16, F1 the rest: the visit bar, one row per visit in My Day
  test('the visit bar: the step in words and the next button, Still in the meeting? after 2 hours', () {
    final now = DateTime.utc(2026, 11, 2, 6, 40);
    final way = visitBarWords(visit({'status': 'confirmed', 'left_at': '2026-11-02T05:50:00Z'}), now);
    expect(way.line, 'On the way since 11:20 am');
    expect(way.button, 'I have reached');
    expect(visitBarWords(visit({'status': 'confirmed', 'left_at': '2026-11-02T05:50:00Z', 'reached_at': '2026-11-02T06:14:00Z'}), now).button, 'Start the meeting');
    final meeting = visitBarWords(visit({'status': 'confirmed', 'left_at': '2026-11-02T05:50:00Z', 'meeting_started_at': '2026-11-02T06:20:00Z'}), now);
    expect(meeting.line, 'In the meeting, 20 min');
    expect(meeting.button, 'End the meeting');
    final long = visitBarWords(visit({'status': 'confirmed', 'left_at': '2026-11-02T03:50:00Z', 'meeting_started_at': '2026-11-02T04:30:00Z'}), now);
    expect(long.line, 'Still in the meeting? Started 2 h 10 min ago');
    expect(spanWords(const Duration(minutes: 120)), '2 h');
  });

  test('leave by: the road at 25 km an hour from the office pin, 10 minutes in hand, down to 5 minutes', () {
    final at = DateTime.utc(2026, 11, 2, 5, 0);
    expect(leaveBy(at, officeLat: 27.2, officeLng: 78.0064, siteLat: null, siteLng: 78.0, meters: metersBetween), isNull);
    final by = leaveBy(at, officeLat: 27.2000, officeLng: 78.0064, siteLat: 27.2190, siteLng: 78.0180, meters: metersBetween)!;
    expect(by.isBefore(at), isTrue);
    expect(by.minute % 5, 0);
    expect(at.difference(by).inMinutes, inInclusiveRange(15, 25));
  });

  test('my day: one row per visit, the call before leaving folds into it', () {
    final raw = MyDayRaw(rows: [
      {'task_id': 'c1', 'kind': 'call_before_visit', 'title': 'Call before you leave', 'due_at': '2026-11-02T05:30:00Z', 'ref_table': 'survey_bookings', 'ref_id': 'v1', 'status': 'open'},
      {'task_id': 't1', 'kind': 'visit', 'title': 'Visit: Ritu', 'due_at': '2026-11-02T06:30:00Z', 'ref_table': 'survey_bookings', 'ref_id': 'v1', 'status': 'open'},
      {'task_id': 'c2', 'kind': 'call_before_visit', 'title': 'Call before you leave', 'due_at': '2026-11-02T08:30:00Z', 'ref_table': 'survey_bookings', 'ref_id': 'v9', 'status': 'open'},
    ], visits: [
      {'id': 'v1', 'lead_id': 'l1', 'day': '2026-11-02', 'slot': 'morning', 'visit_at': '2026-11-02T06:30:00Z', 'status': 'confirmed', 'area': 'Kamla Nagar', 'leads': {'name': 'Ritu'}},
    ]);
    final d = MyDayData.fromRaw(raw);
    expect([for (final t in d.tasks) t.id], ['t1', 'c2']);
    final b = d.visits['v1']!;
    expect(visitRowButton(b), 'Start the trip');
    expect(visitRowLine(b), 'Kamla Nagar · confirmed');
    expect(visitRowLine(b, leave: DateTime.utc(2026, 11, 2, 6, 5), km: 5.24), 'Kamla Nagar · 5.2 km · leave by 11:35 am');
  });
}
