import 'package:arka/modules/leads/lead_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_words.dart';
import 'package:arka/modules/leads/leads_time.dart';
import 'package:arka/modules/leads/leads_words.dart';
import 'package:arka/modules/leads/needs_attention_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshots/app_leads_fakes.dart';
import 'screenshots/leads_page_fakes.dart';

// Build 15, app-leads (docs/build-15.md 5.1): what the customer said and its follow-up (note 24), the
// missing words (25), the technical check line (26), whose late work it is (28), the quote numbers and
// states (30, 31), where the quote task stands (32), and the two sides of Needs attention (43).

NextProposal _call(DateTime at) => NextProposal(type: 'call', at: at, ownerId: 'aryan', ownerName: 'Aryan', label: 'Follow-up 2 of 4 after the quote');

LeadTask _task({required String kind, required DateTime due, String? owner = 'aryan', int tries = 0, String action = 'call', String title = 'Call Ritu Agrawal', String? progress}) => LeadTask(
      id: 't-$kind',
      kind: kind,
      title: title,
      dueAt: due,
      status: 'open',
      leadId: rituId,
      ownerId: owner,
      action: action,
      tries: tries,
      progress: progress,
    );

QueueLead _row({String? owner, String? ownerName, String? nextOwner, String? nextOwnerName, String kind = 'follow_up', String action = 'call', int tries = 0, required DateTime next}) => QueueLead.fromMap({
      'id': 'l-1',
      'name': 'Sunita Gupta',
      'phones': ['9837010040'],
      'stage': 'contacted',
      'status': 'open',
      'owner_id': owner,
      'owner_name': ownerName,
      'next_step_owner': nextOwner,
      'next_owner_name': nextOwnerName,
      'next_kind': kind,
      'next_action': action,
      'next_step_at': next.toUtc().toIso8601String(),
      'next_tries': tries,
      'access': 'full',
    });

void main() {
  group('what the customer said, and the next follow-up (note 24)', () {
    final now = rituCallNow;

    test('the eight picks, in the order the sheet offers them (Build 18)', () {
      expect(LeadWords.saidPicks, ['ready_to_book', 'wants_visit', 'wants_quote', 'thinking', 'family_money', 'comparing', 'call_later', 'not_interested']);
      expect([for (final k in LeadWords.saidPicks) LeadWords.said[k]], [
        'Ready to book',
        'Wants a visit',
        'Wants a quote or a new price',
        'Thinking it over',
        'Waiting on family or money',
        'Comparing other installers',
        'Call me on a day',
        'Not interested',
      ]);
    });

    test('wants a visit: the site visit, booked next', () {
      final c = saidChoice('wants_visit', now: now)!;
      expect(c.type, 'site_visit');
      expect(c.reason, 'Wants a visit');
      final fits = saidChoice('wants_visit', now: now, proposal: const NextProposal(type: 'site_visit'))!;
      expect(fits.reason, isNull);
    });

    test('thinking it over: the plan\'s call on the day they decide, else the day picked', () {
      final planned = saidChoice('thinking', now: now, proposal: _call(ist(11, 6, 11, 0)))!;
      expect(planned.type, 'call');
      expect(planned.at, ist(11, 6, 11, 0));
      expect(sameAsProposal(planned, _call(ist(11, 6, 11, 0))), isTrue);
      // the day is a must: nothing until it is known or picked
      expect(saidChoice('thinking', now: now), isNull);
      expect(saidNeedsDay('thinking', const NextProposal(type: 'call')), isTrue);
      final own = saidChoice('thinking', now: now, callAt: ist(11, 4, 11, 0))!;
      expect([own.type, own.at, own.reason], ['call', ist(11, 4, 11, 0), 'Decides that day']);
      expect(nextProblem(own, now: now, proposal: const NextProposal(type: 'site_visit')), isNull);
    });

    test('ready to book: Collect the booking on the day picked; family or money and comparing call again', () {
      expect(saidChoice('ready_to_book', now: now), isNull);
      final b = saidChoice('ready_to_book', now: now, callAt: ist(11, 4, 17, 0))!;
      expect([b.type, b.at, b.reason], ['collect_booking', ist(11, 4, 17, 0), 'Ready to book']);
      expect(nextPayload(b, null)!['type'], 'collect_booking');
      // Mon 2 Nov: 2 working days on is Wed 4 Nov; the next working day is Tue 3 Nov
      expect(saidChoice('family_money', now: now, followUp: (hour: 11, minute: 0))!.at, OfficeTime.at(DateTime(2026, 11, 4), 11, 0));
      expect(saidChoice('comparing', now: now, followUp: (hour: 11, minute: 0))!.at, OfficeTime.at(DateTime(2026, 11, 3), 11, 0));
      expect(saidChoice('wants_quote', now: now, proposal: const NextProposal(type: 'quote'))!.type, 'quote');
    });

    test('call me later: nothing until the day is picked, then a call that day', () {
      expect(saidChoice('call_later', now: now), isNull);
      final c = saidChoice('call_later', now: now, callAt: ist(11, 5, 18, 0))!;
      expect([c.type, c.at, c.reason], ['call', ist(11, 5, 18, 0), 'Customer asked to be called then']);
    });

    test('not interested: Nurture for three months by default, or Lost with its reason', () {
      final n = saidChoice('not_interested', now: now)!;
      expect(n.type, 'nurture');
      expect(n.until, DateTime(2027, 2, 2));
      expect(nextPayload(n, null)!['close'], 'nurture');
      final picked = saidChoice('not_interested', now: now, until: DateTime(2026, 12, 2))!;
      expect(picked.until, DateTime(2026, 12, 2));
      final lost = saidChoice('not_interested', now: now, close: 'lost', reason: 'Went with another company')!;
      expect([lost.type, lost.reason], ['lost', 'Went with another company']);
      expect(nextProblem(saidChoice('not_interested', now: now, close: 'lost'), now: now), 'Give the reason.');
    });

    test('the proposal fits a pick only when it is that kind of follow-up', () {
      expect(proposalFitsSaid('thinking', _call(ist(11, 6, 11, 0))), isTrue);
      expect(proposalFitsSaid('thinking', const NextProposal(type: 'site_visit')), isFalse);
      expect(proposalFitsSaid('not_interested', const NextProposal(close: 'nurture')), isTrue);
      expect(proposalFitsSaid('wants_visit', _call(ist(11, 6, 11, 0))), isFalse);
    });
  });

  group('the header names what is missing (note 25)', () {
    test('three named, the rest counted', () {
      expect(missingWords(const []), '');
      expect(missingWords(const ['discom']), 'the DISCOM');
      expect(missingWords(const ['discom', 'pay_way']), 'the DISCOM and how they pay');
      expect(missingWords(const ['monthly_bill', 'discom', 'pay_way', 'decider', 'worry']), 'the bill, the DISCOM, how they pay and 2 more');
    });

    test('the database\'s list wins; without it the page works it out', () {
      expect(leadMissing(kavitaPage().lead), ['monthly_bill', 'discom', 'pay_way', 'decider']);
      expect(leadMissing(rituPage().lead), isEmpty);
    });

    test('the bill once: the card waits on the bill, so the header leaves it out', () {
      final page = kavitaPage();
      expect(waitsOnBill(page), isTrue);
      expect(headerMissing(page), ['discom', 'pay_way', 'decider']);
      final stands = whereItStands(page, now: appNow, name: rituStaff.nameOf);
      expect([for (final l in stands) '${l.label}: ${l.value}'], ['Last contact: Not reached yet', "Waiting on: Kavita's electricity bill"]);
    });

    test('a closed or complete lead names nothing', () {
      expect(headerMissing(rituPage()), isEmpty);
      expect(headerMissing(rajendraPage()), isEmpty);
    });
  });

  group('the technical check beside the quote (note 26)', () {
    test('Waiting on names Saurav, when and how late; the quote stays the next action', () {
      final page = poojaPage();
      expect(page.openCheck?.id, 'sc-pooja');
      final stands = whereItStands(page, now: appNow, name: rituStaff.nameOf);
      expect(stands.map((l) => '${l.label}: ${l.value}').toList(), [
        'Last contact: Wed 4 Nov, 12:20 pm · the survey',
        'Waiting on: Saurav, technical check Thu 5 Nov · 8 days late',
      ]);
      expect(stands.last.tone, 'late');
      expect(page.nextTask?.kind, 'quote');
    });

    test('before it is due it says the day and time', () {
      final early = ist(11, 4, 15, 0);
      expect(checkWords(poojaCheck, who: 'Saurav', now: early), 'Saurav, technical check Thu 5 Nov, 10:00 am');
    });

    test('a quote task brought back reads Revise the quote', () {
      final revise = _task(kind: 'quote', due: appNow, action: 'quote', title: 'Revise the quote: Ritu Agrawal');
      expect(revise.isRevise, isTrue);
      expect(poojaQuoteTask.isRevise, isFalse);
      expect(quoteButtonWords(rituPage(), revise), 'Revise the quote');
      expect(quoteProgressWords(rituPage(), revise), 'Revise the quote');
    });
  });

  group('whose late work it is (note 28)', () {
    final now = appNow;

    test('the person and how late, the office queue, or the customer', () {
      final late = _task(kind: 'follow_up', due: ist(11, 11, 11, 0));
      expect(nextStatusTag(late, who: 'Aryan', now: now), (text: 'Aryan, 2 days late', status: 'late'));
      final queue = _task(kind: 'quote', due: ist(11, 13, 10, 20), owner: null, action: 'quote');
      expect(nextStatusTag(queue, who: null, now: now).text, 'Office queue, 1 h late');
      final unanswered = _task(kind: 'follow_up', due: ist(11, 13, 9, 0), tries: 2);
      expect(nextStatusTag(unanswered, who: 'Aryan', now: now), (text: 'Waiting on customer', status: 'cust'));
      expect(nextStatusTag(_task(kind: 'follow_up', due: ist(11, 14, 11, 0)), who: 'Aryan', now: now).text, 'On track');
    });

    test('the queue rows say the same', () {
      final row = _row(owner: 'aryan', ownerName: 'Aryan', nextOwner: 'aryan', next: ist(11, 11, 11, 0));
      expect(statusWordsOf(row, appNow).words, 'Aryan, 2 days late');
      expect(dueWords(row, appNow).tag, 'Aryan, 2 days late');
      final named = _row(nextOwner: 'gaurav', nextOwnerName: 'Gaurav', next: ist(11, 13, 10, 0));
      expect(statusWordsOf(named, appNow).words, 'Gaurav, 1 h late');
      final customer = _row(owner: 'aryan', ownerName: 'Aryan', nextOwner: 'aryan', tries: 3, next: ist(11, 13, 9, 0));
      expect(statusWordsOf(customer, appNow).words, 'Waiting on customer');
      expect(dueWords(customer, appNow).tone, DueTone.customer);
    });
  });

  group('quote numbers and states (notes 30 and 31)', () {
    test('one number per lead, a letter for options, R2 for a change; older numbers kept', () {
      expect(quoteNumber(no: 'Q-0118'), 'Q-0118');
      expect(quoteNumber(no: 'Q-0118', option: 'A'), 'Q-0118 A');
      expect(quoteNumber(no: 'Q-0118', revision: 2), 'Q-0118 R2');
      expect(quoteNumber(no: 'Q-0118', revision: 1), 'Q-0118');
      expect(quoteNumber(no: 'Q-0118 R2', revision: 2), 'Q-0118 R2');
      expect(quoteNumber(no: 'Q-0118 R2', revision: 3), 'Q-0118 R3');
      expect(quoteNumber(no: 'Q-0118 A'), 'Q-0118 A');
      expect(quoteNumber(no: 'R-118'), 'R-118');
      expect(quoteNumber(no: null, version: 2), 'Quote 2');
      expect(rituQ118R2.label, 'Q-0118 R2');
      expect(rituQ118R2.shortLabel, 'R2');
    });

    test('Current, Replaced by R2, Booked', () {
      final all = [rituQ118R2, rituQ118];
      expect(quoteStateTag(rituQ118R2, all), (text: 'Current', status: 'mint'));
      expect(quoteStateTag(rituQ118, all), (text: 'Replaced by R2', status: 'wait'));
      final booked = QuoteRow.fromMap({'id': 'q-b', 'status': 'booked', 'quote_no': 'Q-0120', 'state': 'booked'});
      expect(quoteStateTag(booked, [booked]), (text: 'Booked', status: 'ok'));
      expect(quoteStateTag(rituQuote, [rituQuote]), isNull);
    });

    test('what changed, as Arka wrote it', () {
      expect(quoteChangeLine(rituQ118R2), 'R2: 4 kW to 5 kW');
      expect(quoteChangeLine(rituQ118), isNull);
      expect(rituQ118R2.beforeCheck, isTrue);
      expect(rituQ118R2.hasFile, isTrue);
    });

    test('options go together: A and B only when there are two lines', () {
      expect(quoteOption(rituPage(), rituLine), isNull);
    });
  });

  group('Make the quote (note 32)', () {
    test('where the task stands, from the database or the lead', () {
      expect(quoteProgressWords(poojaPage(), poojaQuoteTask), 'Requirement saved, quote to send');
      final bare = _task(kind: 'quote', due: appNow, action: 'quote', title: 'Make the quote');
      expect(quoteProgressWords(poojaPage(), bare), 'Requirement saved, quote to make');
      expect(quoteProgressWords(kavitaPage(), bare), 'Requirement to confirm');
      expect(quoteButtonWords(poojaPage(), bare), 'Make the quote');
    });

    test('the requirement from the survey: the size it found room for and the connection', () {
      final draft = requirementFromSurvey(poojaPage(), type: 'on_grid');
      expect(draft['system_type'], 'on_grid');
      expect(draft['system_kw'], 5);
      expect(draft['panel_count'], 10);
      expect(draft['discom'], 'Torrent Power');
      expect(draft.containsKey('load_enhancement'), isFalse);
    });
  });

  group('survey photos and documents (note 36)', () {
    test('the survey keeps its photos by group', () {
      expect(poojaSurvey.photoCount, 6);
      expect(poojaSurvey.photoPaths.first, 'pooja/survey/house_front-1.jpg');
      expect(readPaths([
        'a.jpg',
        {'path': 'b.jpg'},
        3,
      ]), ['a.jpg', 'b.jpg']);
    });

    test('landmark and best time to call come from lead_list', () {
      final lead = rituPage15().lead;
      expect(lead.landmark, 'Near the Shiv temple, blue gate');
      expect(lead.bestTime, 'After 6 pm');
    });
  });

  group('Needs attention in two sides (note 43)', () {
    test('who reads which side', () {
      expect(attentionSides(const QueueRights(ceoRights)), [AttentionSide.leads, AttentionSide.jobs]);
      expect(attentionSides(const QueueRights(founderRights)), [AttentionSide.leads, AttentionSide.jobs]);
      expect(attentionSides(const QueueRights({'jobs.all', 'money.all', 'tasks.give'})), [AttentionSide.jobs]);
      expect(attentionSides(const QueueRights({'leads.new', 'leads.assign', 'leads.watch'})), [AttentionSide.leads]);
      expect(const QueueRights(founderRights).viewOnly, isTrue);
      expect(const QueueRights(ceoRights).viewOnly, isFalse);
    });

    test('the jobs side: by kind, the most days first, in its owner\'s name', () {
      final groups = jobAttentionGroups(attentionJobs15);
      expect([for (final g in groups) g.key], ['step_late', 'wait_overdue', 'issue_open']);
      expect(jobAttentionTag(attentionJobs15[0]), '3 days late');
      expect(jobAttentionTag(attentionJobs15[1]), '2 days over');
      expect(jobAttentionTag(attentionJobs15[2]), 'Open 4 days');
      expect(jobAttentionLine(attentionJobs15[2]), "with Aryan · Loan status checked · Job 1037 · SBI asks for the co-applicant's PAN");
      expect(attentionJobs15[0].path, '/jobs/j-1040');
    });

    test('a late check is a kind of its own, in Saurav\'s name', () {
      expect(attentionTitle('check_late'), 'Technical checks late');
      expect(attentionKinds, contains('check_late'));
    });
  });
}
