import 'package:arka/modules/leads/lead_progress.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_words.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 16, part E1 (docs/leads-visits-quotes.md, section 3): Progress and the ring of 4 parts, in the app.

void main() {
  test('the ring: each part lit by its own fact, in any order', () {
    final quoteFirst = ringOf(lastTalkAt: DateTime.utc(2026, 11, 2), stage: 'quote_sent', visitState: 'not_booked', quoteNo: 'Q-0118', status: 'open');
    expect(quoteFirst, (contact: true, visit: false, quote: true, booking: false));
    final fresh = ringOf(lastTalkAt: null, stage: 'new', visitState: 'not_booked', quoteNo: null, status: 'open');
    expect(fresh, (contact: false, visit: false, quote: false, booking: false));
    final won = ringOf(lastTalkAt: null, stage: 'won', visitState: 'done', quoteNo: 'Q-0101', status: 'won');
    expect(won, (contact: true, visit: true, quote: true, booking: true));
    expect(LeadRing.initials('Ritu Agrawal'), 'RA');
    expect(LeadRing.initials('Shree Balaji Traders'), 'ST');
    expect(LeadRing.initials('Komal'), 'K');
  });

  test('a lead_list row carries the visit\'s own answer; before Build 16 there is no Progress', () {
    final l = LeadRow.fromMap({'id': 'r', 'name': 'Ritu', 'visit_state': 'not_booked', 'quote_before_visit': true});
    expect(l.hasProgress, isTrue);
    expect(l.quoteBeforeVisit, isTrue);
    expect(LeadRow.fromMap({'id': 'r', 'name': 'Old'}).hasProgress, isFalse);
  });

  test('a row names the visit still to do when the quote went first', () {
    const first = QueueLead(id: 'a', name: 'Ravi Goel', stage: 'quote_sent', nextKind: 'follow_up', nextAction: 'call', nextTitle: 'Call', visitState: 'not_booked', quoteBeforeVisit: true);
    expect(first.visitNotDone, isTrue);
    expect(actionLine(first), contains('quote sent, visit not done'));
    const after = QueueLead(id: 'b', name: 'Ritu', stage: 'quote_sent', nextKind: 'follow_up', nextAction: 'call', visitState: 'done', quoteBeforeVisit: true);
    expect(after.visitNotDone, isFalse);
    expect(stageWords('survey_booked'), 'Visit booked');
    expect(stageWords('survey_done'), 'Visit done');
  });
}
