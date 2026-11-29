import 'package:arka/modules/leads/lead_add_widgets.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_words.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// The rules of the Leads queues (docs/build-14.md, 5.2): which queue a lead falls in, their order, the
// words on the right of a row, the next action's words, and the duplicate card on Add a lead.

/// An office time in 2026 as the instant it is (India time, 5 h 30 min ahead of UTC).
DateTime ist(int month, int day, int hour, int minute) => DateTime.utc(2026, month, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

/// Friday 30 October 2026, 10:05 am office time: the LeadQueue board's clock.
final now = ist(10, 30, 10, 5);

QueueLead lead(
  String name, {
  String stage = 'contacted',
  String status = 'open',
  String? kind,
  String? action,
  DateTime? next,
  int score = 0,
  String access = 'full',
  String? owner,
  String? ownerName,
  String? telecaller,
  String? nextOwner,
  String? title,
  String? reason,
  int tries = 0,
  String? visitStatus,
  DateTime? visitAt,
  String? area,
  String source = 'call',
  String payWay = 'not_asked',
  DateTime? reviveOn,
  DateTime? created,
  int? step,
  int? of,
}) =>
    QueueLead(
      id: name.toLowerCase().replaceAll(' ', '-'),
      name: name,
      stage: stage,
      status: status,
      nextKind: kind,
      nextAction: action,
      nextAt: next,
      score: score,
      access: access,
      ownerId: owner,
      ownerName: ownerName,
      telecallerId: telecaller,
      telecallerName: telecaller == null ? null : 'Anjali',
      nextOwnerId: nextOwner,
      nextTitle: title,
      nextReason: reason,
      nextTries: tries,
      visitId: visitStatus == null ? null : 'v-$name',
      visitStatus: visitStatus,
      visitAt: visitAt,
      area: area,
      source: source,
      payWay: payWay,
      reviveOn: reviveOn,
      createdAt: created,
      nextCadenceStep: step,
      nextCadenceOf: of,
    );

const telecaller = QueueRights({'leads.new', 'leads.assign'});
const watcher = QueueRights({'leads.new', 'leads.assign', 'leads.watch'});
const executive = QueueRights({'leads.assigned'});
const owner = QueueRights({'leads.all', 'leads.assign'});

const anjali = QueueViewer(rights: watcher, meId: 'anjali');
const aryan = QueueViewer(rights: executive, meId: 'aryan');
const shravan = QueueViewer(rights: owner, meId: 'shravan');

bool inq(QueueLead l, LeadQueue q, [QueueViewer v = anjali]) => inQueue(l, q, now: now, viewer: v);

void main() {
  group('the queues a person has', () {
    test('the telecaller works New, Follow-ups and Visits; Team only with leads.watch', () {
      expect(queuesFor(telecaller), [LeadQueue.dueNow, LeadQueue.fresh, LeadQueue.followUps, LeadQueue.visits, LeadQueue.nurture, LeadQueue.all]);
      expect(queuesFor(watcher).last, LeadQueue.team);
    });

    test('an executive gets My leads in the board\'s order, with Quotes to make', () {
      expect(queuesFor(executive), [LeadQueue.dueNow, LeadQueue.visits, LeadQueue.followUps, LeadQueue.quotes, LeadQueue.nurture, LeadQueue.all]);
    });

    test('whoever sees every lead gets the work queues and Team', () {
      expect(queuesFor(owner), [LeadQueue.dueNow, LeadQueue.fresh, LeadQueue.followUps, LeadQueue.visits, LeadQueue.nurture, LeadQueue.all, LeadQueue.team]);
      expect(owner.queueView, isTrue);
      expect(executive.queueView, isFalse);
    });
  });

  group('which queue a lead falls in', () {
    test('Due now: late, or due within the hour', () {
      expect(inq(lead('Late', kind: 'follow_up', next: ist(10, 30, 9, 0)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Soon', kind: 'follow_up', next: ist(10, 30, 10, 50)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Exactly an hour', kind: 'follow_up', next: ist(10, 30, 11, 5)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Later today', kind: 'call_back', next: ist(10, 30, 18, 0)), LeadQueue.dueNow), isFalse);
    });

    test('Due now: a deadline task due today can be done now; tomorrow it cannot', () {
      expect(inq(lead('Assign', kind: 'assign_visit', next: ist(10, 30, 19, 0)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Quote', kind: 'quote', next: ist(10, 30, 19, 0)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Quote tomorrow', kind: 'quote', next: ist(10, 31, 19, 0)), LeadQueue.dueNow), isFalse);
    });

    test('Due now: an open lead with no next action needs one now; Nurture waits for its call-back', () {
      expect(inq(lead('Nothing'), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Paused', status: 'later'), LeadQueue.dueNow), isFalse);
      expect(inq(lead('Call back day', status: 'later', kind: 'call_back', next: ist(10, 30, 10, 30)), LeadQueue.dueNow), isTrue);
      expect(inq(lead('Lost', status: 'lost', next: ist(10, 30, 9, 0)), LeadQueue.dueNow), isFalse);
    });

    test('New is every open lead at stage New', () {
      expect(inq(lead('Fresh', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8)), LeadQueue.fresh), isTrue);
      expect(inq(lead('Talked', kind: 'follow_up', next: ist(11, 2, 11, 0)), LeadQueue.fresh), isFalse);
    });

    test('Follow-ups are calls and WhatsApp after the first contact; an executive has no New queue', () {
      expect(inq(lead('Call', kind: 'call_back', next: ist(10, 30, 18, 0)), LeadQueue.followUps), isTrue);
      expect(inq(lead('Chat', kind: 'whatsapp', next: ist(10, 30, 14, 0)), LeadQueue.followUps), isTrue);
      expect(inq(lead('First', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8)), LeadQueue.followUps), isFalse);
      expect(inq(lead('First', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8)), LeadQueue.followUps, aryan), isTrue);
      expect(inq(lead('Quote', kind: 'quote', next: ist(10, 30, 19, 0)), LeadQueue.followUps), isFalse);
      expect(inq(lead('By the action', action: 'call', next: ist(10, 30, 19, 0)), LeadQueue.followUps), isTrue);
    });

    test('Visits: the survey, its call before, its assigning, an office visit, or any open visit', () {
      expect(inq(lead('Survey', stage: 'survey_booked', kind: 'visit', next: ist(10, 31, 10, 30)), LeadQueue.visits), isTrue);
      expect(inq(lead('Before', stage: 'survey_booked', kind: 'call_before_visit', next: ist(10, 30, 12, 0)), LeadQueue.visits), isTrue);
      expect(inq(lead('Office', kind: 'meeting', next: ist(10, 31, 12, 0)), LeadQueue.visits), isTrue);
      expect(inq(lead('Booked', kind: 'follow_up', next: ist(10, 30, 12, 0), visitStatus: 'pencilled'), LeadQueue.visits), isTrue);
      expect(inq(lead('Done', kind: 'follow_up', next: ist(10, 30, 12, 0), visitStatus: 'done'), LeadQueue.visits), isFalse);
    });

    test('Quotes to make: a quote task, or a survey done without a sent quote', () {
      expect(inq(lead('Quote', kind: 'quote', next: ist(10, 30, 19, 0)), LeadQueue.quotes, aryan), isTrue);
      expect(inq(lead('Surveyed', stage: 'survey_done', kind: 'follow_up', next: ist(10, 31, 11, 0)), LeadQueue.quotes, aryan), isTrue);
      expect(inq(lead('Sent', stage: 'quote_sent', kind: 'follow_up', next: ist(10, 31, 11, 0)), LeadQueue.quotes, aryan), isFalse);
    });

    test('Nurture is status later; All is every open lead', () {
      final paused = lead('Paused', status: 'later', kind: 'call_back', next: ist(11, 10, 11, 0));
      expect(inq(paused, LeadQueue.nurture), isTrue);
      expect(inq(paused, LeadQueue.all), isFalse);
      expect(inq(lead('Open', kind: 'follow_up', next: ist(11, 10, 11, 0)), LeadQueue.all), isTrue);
    });

    test('Team: a watched lead is in Team only, never in the work queues', () {
      final watched = lead('Watched', access: 'watch', owner: 'aryan', ownerName: 'Aryan', kind: 'follow_up', next: ist(10, 30, 9, 0));
      expect(inq(watched, LeadQueue.team), isTrue);
      expect(inq(watched, LeadQueue.dueNow), isFalse);
      expect(inq(watched, LeadQueue.all), isFalse);
      expect(inq(watched, LeadQueue.team, const QueueViewer(rights: telecaller, meId: 'anjali')), isFalse);
    });

    test('Team for whoever sees every lead: the leads someone else owns', () {
      expect(inq(lead('Aryan\'s', owner: 'aryan', kind: 'follow_up', next: ist(10, 31, 11, 0)), LeadQueue.team, shravan), isTrue);
      expect(inq(lead('Unowned', telecaller: 'anjali', kind: 'first_call', next: ist(10, 30, 10, 8)), LeadQueue.team, shravan), isFalse);
      expect(inq(lead('Aryan\'s', owner: 'aryan', kind: 'follow_up', next: ist(10, 30, 9, 0)), LeadQueue.dueNow, shravan), isTrue);
    });

    test('the counts of each queue', () {
      final all = [
        lead('A', stage: 'new', kind: 'first_call', next: ist(10, 30, 9, 0)),
        lead('B', kind: 'call_back', next: ist(10, 30, 18, 0)),
        lead('C', status: 'later', kind: 'call_back', next: ist(11, 10, 11, 0)),
      ];
      final counts = queueCounts(all, queuesFor(telecaller), now: now, viewer: const QueueViewer(rights: telecaller, meId: 'anjali'));
      expect(counts[LeadQueue.dueNow], 1);
      expect(counts[LeadQueue.fresh], 1);
      expect(counts[LeadQueue.followUps], 1);
      expect(counts[LeadQueue.nurture], 1);
      expect(counts[LeadQueue.all], 2);
    });
  });

  group('the order: late first, then due time, then lead score', () {
    test('late leads come first, the most late first', () {
      final list = [
        lead('Soon', kind: 'follow_up', next: ist(10, 30, 10, 30)),
        lead('Late a bit', kind: 'follow_up', next: ist(10, 30, 10, 0)),
        lead('Late long', kind: 'follow_up', next: ist(10, 30, 9, 0)),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(list.map((l) => l.name), ['Late long', 'Late a bit', 'Soon']);
    });

    test('at the same time the stronger lead score first, then by name', () {
      final at = ist(10, 30, 11, 0);
      final list = [
        lead('Weak', kind: 'follow_up', next: at, score: 1),
        lead('Strong', kind: 'follow_up', next: at, score: 4),
        lead('Also strong', kind: 'follow_up', next: at, score: 4),
      ]..sort((a, b) => compareQueue(a, b, now));
      expect(list.map((l) => l.name), ['Also strong', 'Strong', 'Weak']);
    });

    test('a help request is due now but never late: it sorts by the time it was asked', () {
      final help = lead('Help', kind: 'help_request', next: ist(10, 30, 9, 56));
      expect(help.isLateAt(now), isFalse);
      expect(inq(help, LeadQueue.dueNow), isTrue);
      final list = [lead('Soon', kind: 'first_call', stage: 'new', next: ist(10, 30, 10, 8)), help, lead('Late', kind: 'follow_up', next: ist(10, 30, 9, 0))]
        ..sort((a, b) => compareQueue(a, b, now));
      expect(list.map((l) => l.name), ['Late', 'Help', 'Soon']);
    });

    test('an open lead with nothing planned comes before every late one', () {
      final list = [lead('Late', kind: 'follow_up', next: ist(10, 29, 9, 0)), lead('Nothing')]..sort((a, b) => compareQueue(a, b, now));
      expect(list.first.name, 'Nothing');
    });

    test('Due now is followed by what is coming later today and this week', () {
      final all = [
        lead('Now', kind: 'follow_up', next: ist(10, 30, 10, 30)),
        lead('Evening', kind: 'call_back', next: ist(10, 30, 18, 0)),
        lead('Monday', kind: 'follow_up', next: ist(11, 2, 11, 0)),
        lead('Next month', kind: 'follow_up', next: ist(11, 20, 11, 0)),
      ];
      final sections = queueSections(all, LeadQueue.dueNow, now: now, viewer: anjali);
      expect(sections.map((s) => s.title), ['Due now', 'Later today', 'This week']);
      expect(sections.map((s) => s.leads.map((l) => l.name).join(',')), ['Now', 'Evening', 'Monday']);
      expect(sections.first.hint, 'Late first');
    });

    test('Team is grouped by whose leads they are', () {
      final all = [
        lead('One', access: 'watch', owner: 'gaurav', ownerName: 'Gaurav', kind: 'follow_up', next: ist(10, 31, 11, 0)),
        lead('Two', access: 'watch', owner: 'aryan', ownerName: 'Aryan', kind: 'follow_up', next: ist(10, 31, 11, 0)),
        lead('Three', access: 'watch', owner: 'aryan', ownerName: 'Aryan', kind: 'follow_up', next: ist(10, 31, 12, 0)),
      ];
      final sections = queueSections(all, LeadQueue.team, now: now, viewer: anjali);
      expect(sections.map((s) => s.title), ['With Aryan', 'With Gaurav']);
      expect(sections.first.hint, '2 leads');
    });
  });

  group('the words on the right of a row', () {
    String due(QueueLead l, [DateTime? at]) => dueWords(l, at ?? now).toString();

    test('late: how late, and since when', () {
      expect(due(lead('V', stage: 'new', kind: 'first_call', next: ist(10, 30, 9, 0))), '1 h late / since 9:00');
      // Build 15, note 28: a late quote task in the office queue says whose it is
      expect(due(lead('S', kind: 'quote', next: ist(10, 30, 10, 45)), ist(10, 30, 11, 50)), 'Office queue, 1 h late / since 10:45');
      expect(due(lead('Y', kind: 'follow_up', next: ist(10, 29, 11, 0))), '23 h late / since yesterday');
      expect(due(lead('D', kind: 'follow_up', next: ist(10, 27, 11, 0))), '2 days late / since Tue');
    });

    test('a first call within the hour counts down', () {
      expect(due(lead('K', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8))), '3 min left / call by 10:08');
    });

    test('a deadline task says by when', () {
      expect(due(lead('S', kind: 'assign_visit', next: ist(10, 30, 19, 0))), 'By 7 pm / today');
      expect(due(lead('R', kind: 'call_before_visit', next: ist(10, 30, 12, 0)), ist(10, 30, 11, 50)), 'By 12:00 / today');
      expect(due(lead('Q', kind: 'quote', next: ist(10, 31, 19, 0))), 'By 7 pm / tomorrow');
    });

    test('an appointment says its time and day', () {
      expect(due(lead('N', kind: 'call_back', next: ist(10, 30, 10, 30))), '10:30 am / today');
      expect(due(lead('T', kind: 'follow_up', next: ist(10, 31, 11, 0))), 'Tomorrow / 11:00 am');
      expect(due(lead('R', kind: 'follow_up', next: ist(10, 30, 11, 0)), ist(10, 28, 11, 50)), 'Fri / 11:00 am');
      expect(due(lead('L', kind: 'follow_up', next: ist(11, 10, 11, 0))), '10 Nov / 11:00 am');
    });

    test('help asked, no next action, Nurture and the closed ones', () {
      expect(due(lead('H', kind: 'help_request', next: ist(10, 30, 9, 56))), 'Help / 9:56 am');
      expect(due(lead('X')), 'No next action');
      expect(due(lead('P', status: 'later', reviveOn: DateTime(2026, 11, 10))), 'Nurture / until 10 Nov');
      expect(dueWords(lead('L', status: 'lost'), now).tag, 'Lost');
      expect(dueWords(lead('D', status: 'not_a_fit'), now).tag, 'Disqualified');
      expect(dueWords(lead('W', status: 'won'), now).tone, DueTone.won);
    });

    test('the tone of each', () {
      expect(dueWords(lead('V', kind: 'follow_up', next: ist(10, 30, 9, 0)), now).tone, DueTone.late);
      expect(dueWords(lead('K', stage: 'new', kind: 'first_call', next: ist(10, 30, 10, 8)), now).tone, DueTone.soon);
      expect(dueWords(lead('H', kind: 'help_request', next: ist(10, 30, 9, 56)), now).tone, DueTone.help);
      expect(dueWords(lead('N', kind: 'call_back', next: ist(10, 30, 10, 30)), now).tone, DueTone.plain);
    });

    test('a clock inside a phrase: the morning plain, the rest with am or pm', () {
      expect(compactClock(ist(10, 30, 9, 0)), '9:00');
      expect(compactClock(ist(10, 30, 12, 0)), '12:00');
      expect(compactClock(ist(10, 30, 19, 0)), '7 pm');
      expect(compactClock(ist(10, 30, 14, 30)), '2:30 pm');
      expect(compactClock(ist(10, 30, 8, 0)), '8 am');
      expect(officeClock(ist(10, 30, 18, 0)), '6:00 pm');
    });

    test('how late, in words', () {
      expect(lateWords(0), '1 min late');
      expect(lateWords(25), '25 min late');
      expect(lateWords(65), '1 h late');
      expect(lateWords(24 * 60), '1 day late');
      expect(lateWords(3 * 24 * 60 + 5), '3 days late');
    });

    test('the Due cell and the status tag of the Windows table', () {
      expect(dueCellWords(lead('A', kind: 'assign_visit', next: ist(10, 30, 19, 0)), now), 'By 7 pm today');
      expect(dueCellWords(lead('B', kind: 'follow_up', next: ist(10, 31, 10, 30)), now), 'Tomorrow 10:30 am');
      expect(dueCellWords(lead('H', kind: 'help_request', next: ist(10, 30, 9, 56)), now), 'Asked 9:56');
      expect(dueCellWords(lead('L', kind: 'follow_up', next: ist(10, 30, 9, 0)), now), '1 h late');
      // Build 15, note 28: whose it is and how late, in place of "Our delay" (nobody named here)
      expect(statusWordsOf(lead('V', kind: 'follow_up', next: ist(10, 29, 9, 0)), now).words, '1 day late');
      expect(statusWordsOf(lead('S', stage: 'survey_booked', kind: 'assign_visit', next: ist(10, 30, 19, 0)), now).words, 'No executive yet');
      expect(statusWordsOf(lead('N', kind: 'call_back', next: ist(10, 30, 18, 0)), now).words, 'On track');
    });
  });

  group('the next action in words', () {
    test('as the boards write them', () {
      expect(actionLine(lead('Vikas Jain', stage: 'new', kind: 'first_call', title: 'First call: Vikas Jain', tries: 4, next: ist(10, 30, 9, 0))), 'New · first call · 4 tries');
      expect(actionLine(lead('Neha Rastogi', kind: 'call_back', title: 'Call back: Neha Rastogi', next: ist(10, 30, 10, 30))), 'Call back requested');
      expect(actionLine(lead('Anita Verma', kind: 'call_back', reason: 'she asked for the evening', next: ist(10, 30, 18, 0))), 'Call back, she asked for the evening');
      expect(actionLine(lead('Sanjay Mittal', kind: 'assign_visit', title: 'Assign the visit: Sanjay Mittal', reason: 'wants Sat 11:00', next: ist(10, 30, 19, 0))), 'Assign the visit · wants Sat 11:00');
      expect(
        actionLine(lead('Sandeep Yadav', kind: 'help_request', title: 'Help request from Aryan: Sandeep Yadav', reason: 'try the office number', next: ist(10, 30, 9, 56))),
        'Help asked by Aryan: try the office number',
      );
      expect(actionLine(lead('Manoj Kushwaha', kind: 'visit', area: 'Kamla Nagar', title: 'Visit: Manoj Kushwaha, Kamla Nagar', next: ist(10, 31, 10, 30))), 'Site visit · Kamla Nagar');
      expect(
        actionLine(lead('Rakesh Sharma', kind: 'call_before_visit', title: 'Call before you leave: Rakesh Sharma', visitAt: ist(10, 30, 12, 30), next: ist(10, 30, 12, 0))),
        'Visit at 12:30 pm · call first',
      );
      expect(actionLine(lead('Sunita Gupta', kind: 'quote', title: 'Make the quote: Sunita Gupta', reason: '3 kW, SBI loan', next: ist(10, 30, 10, 45))), 'Make the quote · 3 kW, SBI loan');
      expect(actionLine(lead('Neeraj Goyal', kind: 'follow_up', title: 'Follow-up 1 of 4 after the quote: Neeraj Goyal', next: ist(10, 30, 14, 0))), 'Follow-up 1 of 4 after the quote');
      expect(actionLine(lead('Ritu Agrawal', kind: 'follow_up', title: 'Follow-up: Ritu Agrawal', step: 2, of: 4, reason: 'decides by Friday', next: ist(10, 30, 11, 0))), 'Follow-up 2 of 4 · decides by Friday');
    });

    test('a tentative survey says so; the owner goes first on someone else\'s lead', () {
      expect(actionLine(lead('M', kind: 'visit', visitStatus: 'pencilled', area: 'Sikandra', next: ist(10, 31, 10, 30))), 'Site visit, tentative · Sikandra');
      expect(actionLine(lead('R', kind: 'call_back', next: ist(10, 30, 18, 0)), owner: 'Aryan'), 'with Aryan · Call back requested');
      expect(actionLine(lead('X')), 'No next action yet');
    });

    test('Build 19: a row says the next step in a few words, and the due in a word or two', () {
      expect(actionShort(lead('Vikas Jain', stage: 'new', kind: 'first_call', title: 'First call: Vikas Jain', tries: 4, next: ist(10, 30, 9, 0)), now), 'First call');
      expect(actionShort(lead('Ritu Agrawal', kind: 'follow_up', title: 'Follow-up: Ritu Agrawal', step: 2, of: 4, reason: 'decides by Friday', next: ist(10, 30, 11, 0)), now),
          'Follow-up 2 of 4');
      expect(actionShort(lead('Sunita Gupta', kind: 'quote', title: 'Make the quote: Sunita Gupta', reason: '3 kW, SBI loan', next: ist(10, 30, 10, 45)), now), 'Make the quote');
      expect(actionShort(lead('X'), now), 'No next action');
      expect(lateShort(45), '45m late');
      expect(lateShort(3 * 60 + 5), '3h late');
      expect(lateShort(2 * 24 * 60 + 30), '2d late');
    });

    test('where a new lead is from, with how long ago it came in', () {
      expect(placeLine(lead('K', stage: 'new', area: 'Dayal Bagh', source: 'meta_form', created: ist(10, 30, 10, 3)), now), 'Dayal Bagh · Meta ad, 2 min ago');
      expect(placeLine(lead('V', stage: 'new', area: 'Sikandra', source: 'justdial', created: ist(10, 29, 9, 0)), now), 'Sikandra · JustDial');
      expect(placeLine(lead('D', area: 'Shahganj', source: 'ivr'), now), 'Shahganj · IVR');
    });
  });

  group('the duplicate card on Add a lead', () {
    PhoneMatch match(String status, {bool canOpen = true, String? job}) =>
        PhoneMatch(leadId: 'l1', name: 'Ritu Agrawal', status: status, stage: 'quote_sent', canOpen: canOpen, ownerName: 'Aryan', area: 'Sikandra', jobNo: job);

    test('an open lead takes the enquiry, and a new lead is refused', () {
      final c = duplicateChoices(match('open'), telecaller);
      expect(c.buttons, [DuplicateChoice.openLead, DuplicateChoice.addEnquiry]);
      expect(c.primary, DuplicateChoice.addEnquiry);
      expect(c.blocksNewLead, isTrue);
      expect(duplicateChoices(match('open', canOpen: false), executive).buttons, [DuplicateChoice.addEnquiry]);
    });

    test('a Nurture lead takes the enquiry or is reopened by those who may', () {
      final c = duplicateChoices(match('later'), telecaller);
      expect(c.buttons, [DuplicateChoice.openLead, DuplicateChoice.addEnquiry, DuplicateChoice.reopen]);
      expect(c.primary, DuplicateChoice.reopen);
      final e = duplicateChoices(match('later', canOpen: false), executive);
      expect(e.buttons, [DuplicateChoice.addEnquiry]);
      expect(e.primary, DuplicateChoice.addEnquiry);
      expect(e.blocksNewLead, isTrue);
    });

    test('a Lost or Disqualified lead is reopened; without the right a new lead is possible', () {
      for (final status in ['lost', 'not_a_fit']) {
        final c = duplicateChoices(match(status), owner);
        expect(c.buttons, [DuplicateChoice.openLead, DuplicateChoice.reopen]);
        expect(c.primary, DuplicateChoice.reopen);
        expect(c.blocksNewLead, isTrue);
        final e = duplicateChoices(match(status, canOpen: false), executive);
        expect(e.buttons, isEmpty);
        expect(e.blocksNewLead, isFalse);
      }
    });

    test('a won customer can be opened; a new enquiry from them is a new lead', () {
      final c = duplicateChoices(match('won', job: 'STG_2026_045'), telecaller);
      expect(c.buttons, [DuplicateChoice.openLead]);
      expect(c.blocksNewLead, isFalse);
      expect(matchLine(match('won', job: 'STG_2026_045')), 'Won · Job STG-2026-045 · Sikandra');
    });

    test('the lead in words, and the last contact', () {
      expect(matchLine(match('open')), 'Quote sent · with Aryan · Sikandra');
      expect(matchLine(match('later')), 'Nurture · with Aryan · Sikandra');
      expect(matchLine(match('not_a_fit')), 'Disqualified · with Aryan · Sikandra');
      expect(lastContactWords(ist(10, 30, 11, 40), ist(10, 30, 12, 20)), 'Last contact today, 11:40 am');
      expect(lastContactWords(ist(10, 29, 16, 15), ist(10, 30, 12, 20)), 'Last contact yesterday, 4:15 pm');
      expect(lastContactWords(ist(10, 26, 16, 15), ist(10, 30, 12, 20)), 'Last contact Mon 26 Oct');
    });

    test('who may open a lead they just added', () {
      expect(canOpenNewLead(rights: telecaller, meId: 'anjali', telecallerId: 'anjali'), isTrue);
      expect(canOpenNewLead(rights: executive, meId: 'aryan', telecallerId: 'anjali'), isFalse);
      expect(canOpenNewLead(rights: owner, meId: 'shravan', telecallerId: 'anjali'), isTrue);
      expect(canOpenNewLead(rights: executive, meId: 'aryan', ownerId: 'aryan'), isTrue);
    });
  });

  group('the number', () {
    test('ten digits from whatever was typed', () {
      expect(phoneDigits('+91 98370 10015'), '9837010015');
      expect(phoneDigits('09837010015'), '9837010015');
      expect(phoneDigits('98370-10015'), '9837010015');
      expect(phoneDigits('98370'), '98370');
      expect(isMobile('9837010015'), isTrue);
      expect(isMobile('5837010015'), isFalse);
      expect(spacedDigits('9837010015'), '98370 10015');
    });

    test('the field keeps it spaced as it is typed', () {
      final f = PhoneDigitsFormatter();
      TextEditingValue typed(String text) => f.formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)));
      expect(typed('983701').text, '98370 1');
      expect(typed('983701').selection.baseOffset, 7);
      expect(typed('+919837010015').text, '98370 10015');
      expect(typed('98370100159').text, '98370 10015');
    });
  });

  group('Needs attention', () {
    test('grouped by kind in the page\'s order, the most late first', () {
      final items = [
        const AttentionItem(kind: 'quote_late', leadName: 'Q', lateMinutes: 30),
        const AttentionItem(kind: 'first_call_late', leadName: 'A', lateMinutes: 10),
        const AttentionItem(kind: 'first_call_late', leadName: 'B', lateMinutes: 50),
        const AttentionItem(kind: 'something_new', leadName: 'N', lateMinutes: 5),
      ];
      final groups = attentionGroups(items);
      expect(groups.map((g) => g.key), ['first_call_late', 'quote_late', 'something_new']);
      expect(groups.first.value.map((i) => i.leadName), ['B', 'A']);
      expect(attentionTitle('something_new'), 'Something new');
    });

    test('each row opens its lead, a call waiting for its outcome with its sheet', () {
      expect(const AttentionItem(kind: 'first_call_late', leadId: 'l1').path, '/leads/l1');
      expect(const AttentionItem(kind: 'outcome_missing', leadId: 'l1', callId: 'c1').path, '/leads/l1?call=c1');
      expect(const AttentionItem(kind: 'unlogged_calls', detail: {'count': 4}).path, isNull);
      expect(attentionLine(const AttentionItem(kind: 'unlogged_calls', detail: {'count': 4}), now), '4 calls today with no outcome');
      expect(attentionLine(AttentionItem(kind: 'first_call_late', ownerName: 'Anjali', dueAt: ist(10, 30, 9, 0)), now), 'with Anjali · was due 9:00');
    });
  });

  group('a row from lead_list', () {
    test('reads the Build 14 columns', () {
      final l = QueueLead.fromMap({
        'id': 'l1',
        'name': 'Ritu Agrawal',
        'phones': ['9837010015'],
        'stage': 'quote_sent',
        'status': 'open',
        'dots': 4,
        'pay_way': 'own_funds',
        'owner_id': 'aryan',
        'owner_name': 'Aryan',
        'next_step': 'Follow-up 2 of 4 after the quote: Ritu Agrawal',
        'next_step_at': '2026-10-30T05:30:00+00:00',
        'next_step_owner': 'aryan',
        'next_action': 'call',
        'next_kind': 'follow_up',
        'next_cadence': 'proposal',
        'next_cadence_step': 2,
        'next_cadence_of': 4,
        'next_tries': 1,
        'quote_no': 'R-118',
        'quote_valid_until': '2026-11-15',
        'access': 'watch',
        'visit_status': 'done',
      });
      expect(l.score, 4);
      expect(l.nextAt, DateTime.utc(2026, 10, 30, 5, 30));
      expect(l.what, 'call');
      expect(l.isWatched, isTrue);
      expect(l.quoteValidUntil, DateTime(2026, 11, 15));
      expect(l.hasOpenVisit, isFalse);
      expect(l.matches('10015'), isTrue);
      expect(l.matches('ritu'), isTrue);
      expect(l.matches('kamla'), isFalse);
    });

    test('a lead score outside 0 to 5 is kept inside it', () {
      expect(QueueLead.fromMap({'id': 'x', 'dots': 9}).score, 5);
      expect(QueueLead.fromMap({'id': 'x', 'dots': -1}).score, 0);
    });
  });
}
