import 'package:arka/modules/leads/lead_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_time.dart';
import 'package:arka/modules/leads/leads_words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshots/leads_page_fakes.dart';

// The lead page's rules (lead_rules.dart) on the boards' story: Ritu Agrawal, a 4 kW on-grid quote sent,
// two unanswered tries and a 6 minute call today, the next follow-up on Friday.

TimelineLine _call(int id, DateTime at, String result, {bool shortCall = false}) => TimelineLine(
      id: id,
      at: at,
      kind: 'call',
      summary: 'Call by Aryan',
      tags: const [],
      detail: {if (shortCall) 'try': true, 'seconds': shortCall ? 12 : 0},
      result: result,
      byStaff: 'aryan',
      leadId: rituId,
    );

LeadPage _withLines(LeadPage p, List<TimelineLine> more) => LeadPage(
      lead: p.lead,
      tasks: p.tasks,
      visits: p.visits,
      checks: p.checks,
      lines: p.lines,
      quotes: p.quotes,
      timeline: [...more, ...p.timeline]..sort(TimelineLine.newestFirst),
      help: p.help,
      helperIds: p.helperIds,
      jobs: p.jobs,
      surveys: p.surveys,
    );

LeadRow _lead(Map<String, dynamic> extra) => LeadRow.fromMap({
      'id': 'x',
      'name': 'Komal Sinha',
      'phones': ['9837010003'],
      'source': 'walk_in',
      'stage': 'contacted',
      'status': 'open',
      ...extra,
    });

List<int> _ids(List<ActivityItem> items) => [for (final i in items) (i as ActivityLine).line.id];

void main() {
  group('the activity', () {
    test('key events by day, the tries of a day folded, the rest counted under Show everything', () {
      final view = buildActivity(rituTimeline, ActivityFilter.key);
      expect(view.hidden, 9);
      expect([for (final d in view.days) d.day], [DateTime(2026, 11, 2), DateTime(2026, 10, 31), DateTime(2026, 10, 29)]);

      final today = view.days.first.items;
      expect(today, hasLength(2));
      expect((today.first as ActivityLine).line.id, 16);
      final fold = today.last as ActivityFold;
      expect([for (final l in fold.lines) l.id], [15, 14]);
      expect(foldTitle(fold.lines), '2 tries, no answer');
      expect(foldTimes(fold.lines), '10:05 and 10:50 am');

      // The stage lines written with the quote and the survey are not repeated.
      expect(_ids(view.days[1].items), [11, 9]);

      // The visit booked with the hand off to Aryan is one row.
      final first = view.days.last.items;
      expect(_ids(first), [7, 4, 2, 1]);
      expect((first.first as ActivityLine).merged?.id, 6);
    });

    test('a missed call from the customer is never folded', () {
      final missed = TimelineLine(
        id: 18,
        at: ist(11, 2, 10, 30),
        kind: 'call',
        summary: 'Missed call from Ritu Agrawal',
        tags: const [],
        detail: const {'direction': 'missed', 'seconds': 0},
        result: 'missed',
        leadId: rituId,
      );
      expect(isTry(missed), isFalse);
      final today = buildActivity([...rituTimeline, missed], ActivityFilter.key).days.first.items;
      expect(today, hasLength(3));
      expect([for (final l in today.whereType<ActivityFold>().single.lines) l.id], [15, 14]);
      expect([for (final i in today.whereType<ActivityLine>()) i.line.id], [16, 18]);
    });

    test('Calls shows every try, Changes the field changes, Show everything every line', () {
      final calls = buildActivity(rituTimeline, ActivityFilter.calls);
      expect(_ids([for (final d in calls.days) ...d.items]), [16, 15, 14, 2]);
      expect(calls.hidden, 13);

      final changes = buildActivity(rituTimeline, ActivityFilter.changes);
      expect(_ids([for (final d in changes.days) ...d.items]), [17, 13, 12, 10, 8, 7, 5, 3]);

      final visits = buildActivity(rituTimeline, ActivityFilter.visits);
      expect(_ids([for (final d in visits.days) ...d.items]), [9, 6]);

      final all = buildActivity(rituTimeline, ActivityFilter.everything);
      expect(all.hidden, 0);
      expect([for (final d in all.days) ...d.items], hasLength(rituTimeline.length));
    });

    test('the times and the words of a fold', () {
      expect(foldTimes([_call(2, ist(11, 3, 16, 30), 'busy'), _call(1, ist(11, 3, 10, 5), 'no_answer')]), '10:05 am and 4:30 pm');
      expect(
        foldTimes([_call(3, ist(11, 3, 10, 50), 'no_answer'), _call(2, ist(11, 3, 10, 5), 'no_answer'), _call(1, ist(11, 3, 9, 10), 'busy')]),
        '9:10, 10:05 and 10:50 am',
      );
      expect(foldTitle([_call(2, ist(11, 3, 10, 50), 'busy'), _call(1, ist(11, 3, 10, 5), 'no_answer')]), '2 tries: no answer, busy');
      final short = _call(1, ist(11, 3, 10, 5), 'talked', shortCall: true);
      expect(isTry(short), isTrue);
      expect(foldTitle([short]), '1 try, under the talk line');
    });

    test('where it stands: the last contact and what it waits on', () {
      final lines = whereItStands(rituPage(), now: rituNow, name: rituStaff.nameOf);
      expect([for (final l in lines) '${l.label}: ${l.value}'], [
        'Last contact: Today 11:40 am · spoke 6 min',
        "Waiting on: Ritu's decision, by Fri 6 Nov",
      ]);
      expect([for (final l in lines) l.tone], ['ok', 'cust']);
    });

    test('the first call counts the minutes from the enquiry', () {
      final page = rituPage();
      final first = rituTimeline.firstWhere((l) => l.id == 2);
      final today = rituTimeline.firstWhere((l) => l.id == 16);
      expect(firstCallGap(first, page.lead, rituTimeline), '3 min after the enquiry');
      expect(firstCallGap(today, page.lead, rituTimeline), isNull);
    });
  });

  group('eligibility under the scheme', () {
    test('Ritu: eligible after the load enhancement, 3 kW to 4 kW', () {
      final page = rituPage();
      expect(plannedKw(page), 4);
      final e = eligibilityOf(page.lead, survey: page.survey, planned: plannedKw(page));
      expect(e.state, EligibilityState.afterCorrections);
      expect(e.title, 'Eligible after 1 correction');
      expect(
        eligibilityLine(e, discom: page.lead.discom, inventoryName: 'Pankaj'),
        "Load enhancement, 3 kW to 4 kW. Arka adds it to the job as Pankaj's step at Torrent, started at booking.",
      );
    });

    test('a rented house, a bill not seen yet, a load that covers the plan, two corrections', () {
      final rented = eligibilityOf(_lead({'own_house': false, 'discom': 'DVVNL', 'sanctioned_kw': 2}), planned: 3);
      expect(rented.state, EligibilityState.notEligible);
      expect(rented.title, 'Not eligible');
      expect(eligibilityLine(rented), "Rented house: the scheme needs the roof owner's connection.");

      final unknown = eligibilityOf(_lead({}), planned: 3);
      expect(unknown.title, 'Eligibility not checked yet');
      expect(eligibilityLine(unknown), 'Ask for the bill: the DISCOM, the sanctioned load and the name on it decide.');

      expect(eligibilityOf(_lead({'own_house': true, 'discom': 'DVVNL', 'sanctioned_kw': 5, 'names_match': true}), planned: 3).title, 'Eligible');

      final two = eligibilityOf(_lead({'own_house': true, 'discom': 'DVVNL', 'sanctioned_kw': 2, 'names_match': false}), planned: 3);
      expect(two.title, 'Eligible after 2 corrections');
      expect(
        eligibilityLine(two, discom: 'DVVNL'),
        "Load enhancement, 2 kW to 3 kW; name correction on the bill. Arka adds them to the job as the inventory manager's steps at DVVNL, started at booking.",
      );
    });

    test('the short line of the Windows note', () {
      final page = rituPage();
      final e = eligibilityOf(page.lead, survey: page.survey, planned: plannedKw(page));
      expect(eligibilityShort(e, discom: page.lead.discom, inventoryName: 'Pankaj'), "load enhancement, 3 kW to 4 kW, as Pankaj's step at Torrent from booking.");
      final fine = eligibilityOf(_lead({'own_house': true, 'discom': 'DVVNL', 'sanctioned_kw': 5, 'names_match': true}), planned: 3);
      expect(eligibilityShort(fine), 'the sanctioned load covers the plan and the bill is in the right name.');
    });

    test('the size from the bill, and how far the customer is', () {
      expect(sizeFromUnits(450), 4);
      expect(sizeFromUnits(300), 2.5);
      expect(sizeFromUnits(null), isNull);
      expect(sizeLine(rituPage().lead, rituSurvey), '450 units a month suits about 4 kW, the size the survey found room for.');
      expect(kmFromOffice(rituPage().lead, rituSettings), closeTo(10.8, 0.5));
      expect(kmFromOffice(rituPage().lead, const CrmSettings()), isNull);
    });

    test('the qualifying answers still missing', () {
      expect(missingAnswers(rituPage().lead), isEmpty);
      expect(missingAnswers(_lead({})), ['monthly_bill', 'own_house', 'discom', 'sanctioned_kw', 'pay_way', 'decider', 'decides_by', 'worry', 'roof_type']);
    });

    test('the win checklist: 4 of 5 done, the worry still to answer', () {
      final items = winChecklist(rituPage(), now: rituNow);
      expect([for (final i in items) i.title], ['Who decides', 'How they pay', 'Requirement agreed', 'Quote the same day', 'Main worry answered']);
      expect(items.where((i) => i.done), hasLength(4));
      expect(items[0].line, 'Ritu and Rajesh, by Friday');
      expect(items[1].line, 'Own funds');
      expect(items[2].line, '4 kW on-grid, 8 panels');
      expect(items[3].line, 'R-118 on Sat 31 Oct, the day of the survey');
      expect(items[4].done, isFalse);
      expect(items[4].next, 'tell Ritu how long the load enhancement takes');
    });

    test('a worry is a question to answer, or a thing to talk through', () {
      expect(isQuestionPhrase('How long the load enhancement takes'), isTrue);
      expect(isQuestionPhrase('The price'), isFalse);
      expect(worryHeard('How long the load enhancement takes'), 'asked how long the load enhancement takes');
      expect(worryHeard('The price'), 'worried about the price');
      expect(worryHeard('DVVNL delays'), 'worried about DVVNL delays');
    });

    test('the worry counts as answered once a line says so after it was written down', () {
      final page = rituPage();
      expect(worryAnswered(page), isFalse);
      final answered = TimelineLine(
          id: 18, at: ist(11, 2, 12, 5), kind: 'note', summary: 'Note by Aryan', tags: const ['worry_answered'], detail: const {}, byStaff: 'aryan', leadId: rituId);
      expect(worryAnswered(_withLines(page, [answered])), isTrue);
      final changedAgain = TimelineLine(
          id: 19, at: ist(11, 2, 12, 30), kind: 'details', summary: 'Details updated by Aryan', tags: const [], detail: const {'fields': ['worry']}, byStaff: 'aryan', leadId: rituId);
      expect(worryAnswered(_withLines(page, [answered, changedAgain])), isFalse);
    });
  });

  group('the next action words', () {
    test('the plan in a phrase', () {
      expect(cadenceLabel('proposal', 2, 4), 'follow-up 2 of 4 after the quote');
      expect(cadenceLabel('speed_to_lead', 3, null), 'first contact, try 3');
      expect(cadenceLabel('visit_confirmation', 1, 1), 'confirm the visit');
      expect(cadenceLabel(null, 2, 4), isNull);
      expect(capital(cadenceLabel('proposal', 2, 4)!), 'Follow-up 2 of 4 after the quote');
    });

    test('the card: what, when, how soon and whose', () {
      final page = rituPage();
      final task = page.nextTask!;
      expect(task.id, 't-fu2');
      expect(nextActionTitle(task, page.lead), 'Call Ritu: follow-up 2 of 4 after the quote');
      expect(nextWhen(task.dueAt, now: rituNow), 'Fri 6 Nov, 11:00 am');
      expect(dueTag(task.dueAt, now: rituNow), (text: 'In 4 days', status: 'out'));
      expect(nextWhose(task, owner: 'Aryan'), "Aryan's · she decides with her husband by Friday");
    });

    test('how late or how soon', () {
      expect(dueTag(ist(11, 2, 11, 0), now: rituNow), (text: '52 min late', status: 'late'));
      expect(dueTag(ist(11, 2, 12, 20), now: rituNow), (text: 'In 28 min', status: 'ok'));
      expect(dueTag(ist(11, 2, 16, 0), now: rituNow), (text: 'Today', status: 'ok'));
      expect(dueTag(ist(11, 3, 11, 0), now: rituNow), (text: 'Tomorrow', status: 'out'));
    });

    test('a call back, a task of the office queue', () {
      final lead = rituPage().lead;
      final back = LeadTask(id: 't', kind: 'call_back', title: 'Call back Ritu Agrawal', dueAt: ist(11, 2, 16, 0), status: 'open', ownerId: 'aryan', tries: 2);
      expect(nextActionTitle(back, lead), 'Call Ritu: call back requested');
      expect(nextWhose(back, owner: 'Aryan'), "Aryan's · 2 tries today");
      final office = LeadTask(id: 'o', kind: 'other', title: 'Send the agreement copy', dueAt: ist(11, 3, 11, 0), status: 'open');
      expect(nextActionTitle(office, lead), 'Send the agreement copy');
      expect(nextWhose(office, owner: 'Nobody yet'), 'Office queue');
    });

    test('Build 19: the card in a few words: what, the step, whose only when not yours', () {
      final page = rituPage();
      final task = page.nextTask!;
      expect(nextActionShort(task, page.lead), 'Call Ritu');
      expect(nextPurpose(task), 'Follow-up 2 of 4 after the quote');
      expect(nextWhoseShort(task, owner: 'Aryan', mine: true), isNull);
      expect(nextWhoseShort(task, owner: 'Aryan', mine: false), "Aryan's");
      final back = LeadTask(id: 't', kind: 'call_back', title: 'Call back Ritu Agrawal', dueAt: ist(11, 2, 16, 0), status: 'open', ownerId: 'aryan', tries: 2);
      expect(nextWhoseShort(back, owner: 'Aryan', mine: true), '2 tries today');
      expect(nextPurpose(back), 'Call back requested');
    });

    test('the quick times on working days, at the follow-up time', () {
      final times = quickTimes(now: rituNextNow, time: (hour: 11, minute: 0));
      expect([for (final t in times) t.label], ['Tomorrow, 11 am', 'Thu, 11 am', 'Next week']);
      expect([for (final t in times) t.at], [ist(11, 3, 11, 0), ist(11, 5, 11, 0), ist(11, 9, 11, 0)]);
      final saturday = quickTimes(now: ist(11, 7, 10, 0), time: (hour: 11, minute: 30));
      expect([for (final t in saturday) t.label], ['Mon, 11:30 am', 'Wed, 11:30 am', 'Next week']);
      expect(saturday.first.at, ist(11, 9, 11, 30));
    });

    test('office time in words', () {
      expect(OfficeTime.happened(ist(11, 2, 11, 40), now: rituNow), 'Today 11:40 am');
      expect(OfficeTime.happened(ist(10, 31, 17, 10), now: rituNow), 'Sat 31 Oct, 5:10 pm');
      expect(OfficeTime.dayWord(DateTime(2026, 11, 6), now: rituNow), 'Friday');
      expect(OfficeTime.dayWord(DateTime(2026, 11, 15), now: rituNow), '15 Nov');
      expect(talkTime(360), '6 min');
      expect(talkTime(40), '40 sec');
    });
  });

  group('the proposal and what Save sends', () {
    test('lead_next_proposal is read with its plan, or as a close to Nurture', () {
      final p = NextProposal.fromMap({
        'type': 'call',
        'at': '2026-11-06T05:30:00+00:00',
        'owner': 'aryan',
        'owner_name': 'Aryan',
        'cadence': 'proposal',
        'step': 2,
        'of': 4,
        'label': 'Follow-up 2 of 4 after the quote',
        'why': 'Two days after the last follow-up, at the follow-up time',
      });
      expect(p.closes, isFalse);
      expect(p.at, ist(11, 6, 11, 0));
      expect(p.ownerName, 'Aryan');
      expect((p.step, p.of), (2, 4));

      final close = NextProposal.fromMap({'close': 'nurture', 'until': '2027-02-01', 'why': 'Four follow-ups and no answer'});
      expect(close.closes, isTrue);
      expect(close.until, DateTime(2027, 2, 1));
      final c = NextChoice.fromProposal(close);
      expect(c.type, 'nurture');
      expect(nextPayload(c, close), {'close': 'nurture', 'until': '2027-02-01', 'reason': 'Four follow-ups and no answer'});
      expect(nextProblem(c, now: rituNow, proposal: close), isNull);
    });

    test('taking the proposal as it is needs no reason and says proposed', () {
      final c = NextChoice.fromProposal(rituProposal);
      expect(sameAsProposal(c, rituProposal), isTrue);
      expect(nextProblem(c, now: rituCallNow, proposal: rituProposal), isNull);
      expect(nextPayload(c, rituProposal), {'type': 'call', 'at': '2026-11-06T05:30:00.000Z', 'owner': 'aryan', 'reason': null, 'proposed': true});
    });

    test('changing it asks why, and the reason goes with it', () {
      final thursday = NextChoice.fromProposal(rituProposal).copyWith(at: ist(11, 5, 11, 0));
      expect(sameAsProposal(thursday, rituProposal), isFalse);
      expect(nextProblem(thursday, now: rituCallNow, proposal: rituProposal), 'Pick why it moves.');
      final why = thursday.copyWith(reason: 'Customer asked');
      expect(nextProblem(why, now: rituCallNow, proposal: rituProposal), isNull);
      expect(nextPayload(why, rituProposal), {'type': 'call', 'at': '2026-11-05T05:30:00.000Z', 'owner': 'aryan', 'reason': 'Customer asked', 'proposed': false});
    });

    test('a visit proposed is the same whatever its time', () {
      const proposal = NextProposal(type: 'site_visit', label: 'Book the survey');
      expect(sameAsProposal(const NextChoice(type: 'site_visit'), proposal), isTrue);
      expect(nextPayload(const NextChoice(type: 'site_visit'), proposal), isNull);
    });

    test('what stops Save', () {
      expect(nextProblem(null, now: rituNow), 'Pick the next action.');
      expect(nextProblem(null, now: rituNow, needed: false), isNull);
      expect(nextProblem(const NextChoice(type: 'call'), now: rituNow), 'Pick when.');
      expect(nextProblem(NextChoice(type: 'call', at: ist(11, 2, 11, 0)), now: rituNow), 'That time has passed. Pick a later time.');
      expect(nextProblem(const NextChoice(type: 'nurture'), now: rituNow), 'Pick until when.');
      expect(nextProblem(NextChoice(type: 'nurture', until: DateTime(2026, 11, 2), reason: 'After Diwali'), now: rituNow), 'Pick a day after today.');
      expect(nextProblem(const NextChoice(type: 'lost'), now: rituNow), 'Give the reason.');
      expect(nextProblem(NextChoice(type: 'nurture', until: DateTime(2027, 1, 4)), now: rituNow, current: rituFollowUp), 'Pick why it moves.');
      expect(
        nextPayload(const NextChoice(type: 'lost', reason: 'Went with another vendor', note: 'Cheaper by Rs 20,000'), null),
        {'close': 'lost', 'reason': 'Went with another vendor', 'note': 'Cheaper by Rs 20,000'},
      );
    });

    test('Change on the card: the same type moves the task, another type logs a new next action', () {
      final thursday = quickTimes(now: rituNextNow, time: (hour: 11, minute: 0))[1].at;
      final base = NextChoice.fromTask(rituFollowUp);
      expect(sameAsTask(base, rituFollowUp), isTrue);

      final move = changePlan(rituFollowUp, base.copyWith(at: thursday, reason: 'Customer asked'), now: rituNextNow);
      expect(move, isA<MovePlan>());
      final m = move as MovePlan;
      expect((m.task, m.at, m.reason, m.owner), ('t-fu2', ist(11, 5, 11, 0), 'Customer asked', null));

      final toGaurav = changePlan(rituFollowUp, base.copyWith(at: thursday, ownerId: 'gaurav', reason: 'My schedule'), now: rituNextNow);
      expect((toGaurav as MovePlan).owner, 'gaurav');

      final other = changePlan(rituFollowUp, NextChoice(type: 'whatsapp', at: thursday, ownerId: 'aryan', reason: 'Customer asked'), now: rituNextNow);
      expect(other, isA<LogPlan>());
      final log = other as LogPlan;
      expect(log.task, 't-fu2');
      expect(log.next, {'type': 'whatsapp', 'at': '2026-11-05T05:30:00.000Z', 'owner': 'aryan', 'reason': 'Customer asked', 'proposed': false});
      expect(log.note, 'Next action: WhatsApp, Thu 5 Nov, 11:00 am. Customer asked.');

      expect(changePlan(rituFollowUp, const NextChoice(type: 'site_visit'), now: rituNextNow), isA<VisitPlan>());
      expect(changePlan(rituFollowUp, const NextChoice(type: 'won'), now: rituNextNow), isA<WonPlan>());
    });

    test('a lead with no next action takes the proposal with lead_log', () {
      final plan = changePlan(null, NextChoice.fromProposal(rituProposal), now: rituNow, proposal: rituProposal);
      expect(plan, isA<LogPlan>());
      final log = plan as LogPlan;
      expect(log.task, isNull);
      expect(log.next['proposed'], isTrue);
      expect(log.note, 'Next action: Call, Fri 6 Nov, 11:00 am.');
    });
  });

  group('the glossary', () {
    test('lines the database wrote read in the glossary words', () {
      expect(LeadWords.glossary('Call by Aryan: Talked'), 'Call by Aryan: Connected');
      expect(LeadWords.glossary('Later until 5 Feb: wants it after the wedding'), 'Nurture until 5 Feb: wants it after the wedding');
      expect(LeadWords.glossary('Marked Not a fit by Anjali'), 'Marked Disqualified by Anjali');
      expect(LeadWords.glossary('Visit booked for Sat 31 Oct, morning (pencilled in)'), 'Visit booked for Sat 31 Oct, morning (tentative)');
      expect(LeadWords.glossary('Token received: Rs 25,000'), 'Booking amount received: Rs 25,000');
      expect(LeadWords.of(LeadWords.statuses, 'later'), 'Nurture');
      expect(LeadWords.of(LeadWords.statuses, 'not_a_fit'), 'Disqualified');
      expect(LeadWords.of(LeadWords.callResults, 'talked'), 'Connected');
      expect(LeadWords.of(LeadWords.visitStatuses, 'pencilled'), 'Tentative');
    });
  });
}
