import 'package:arka/modules/leads/lead_visit_steps.dart';
import 'package:arka/modules/leads/leads_models.dart';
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
}
