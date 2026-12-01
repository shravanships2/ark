import 'package:arka/modules/leads/lead_after_visit.dart';
import 'package:arka/modules/leads/lead_rules.dart';
import 'package:arka/modules/leads/leads_models.dart';
import 'package:arka/modules/leads/leads_queue_models.dart';
import 'package:arka/modules/leads/leads_queue_words.dart';
import 'package:arka/modules/leads/scorecard_screen.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screenshots/leads_page_fakes.dart';

// Build 20 (docs/leads-visits-quotes.md, section 25; request R87): after the visit. The feedback call is the office's
// and never the lead's next action; a concern stands beside the executive's view; a disputed visit waits for the CEO;
// the cover call and Give up the lead replace Hand back; the numbers are in Settings, Sales. On Ritu's story.

String _name(String? id) => switch (id) {
      'aryan' => 'Aryan Singh',
      'anjali' => 'Anjali Sharma',
      _ => 'Someone',
    };

VisitFeedback _fb({String id = 'f1', String? result, String? concern, String? note, String? decision, String? taskId, DateTime? closed}) => VisitFeedback(
      id: id,
      leadId: rituId,
      callerId: 'anjali',
      madeAt: ist(10, 31, 12, 30),
      dueAt: ist(10, 31, 19, 0),
      executiveId: 'aryan',
      taskId: taskId,
      result: result,
      concern: concern,
      note: note,
      decision: decision,
      concernClosedAt: closed,
      doneAt: result == null ? null : ist(11, 2, 12, 0),
    );

final LeadTask _feedbackTask = LeadTask(
  id: 't-vf',
  kind: 'visit_feedback',
  title: 'Visit feedback',
  dueAt: ist(11, 2, 19, 0),
  status: 'open',
  ownerId: 'anjali',
  leadId: rituId,
);

/// Aryan's pick on a visit line: where the customer stands, in the call's words.
TimelineLine _said(String said, {int id = 40, String by = 'aryan'}) => TimelineLine(
      id: id,
      at: ist(10, 31, 12, 31),
      kind: 'visit',
      summary: 'Site visit by Aryan',
      tags: const [],
      detail: {'said': said},
      result: 'met',
      byStaff: by,
      leadId: rituId,
    );

LeadPage _page({List<VisitFeedback> feedback = const [], List<LeadTask>? tasks, List<TimelineLine> more = const []}) {
  final p = rituPage();
  return LeadPage(
    lead: p.lead,
    tasks: tasks ?? p.tasks,
    visits: p.visits,
    checks: p.checks,
    lines: p.lines,
    quotes: p.quotes,
    timeline: [...more, ...p.timeline]..sort(TimelineLine.newestFirst),
    help: p.help,
    helperIds: p.helperIds,
    jobs: p.jobs,
    surveys: p.surveys,
    feedback: feedback,
  );
}

void main() {
  group('the feedback call', () {
    test('it is the office\'s call, never the lead\'s next action', () {
      final page = _page(tasks: [rituFollowUp, _feedbackTask], feedback: [_fb(taskId: 't-vf')]);
      expect(page.nextTask?.id, rituFollowUp.id);
      expect(feedbackOf(page, _feedbackTask)?.id, 'f1');
      expect(feedbackOf(page, rituFollowUp), isNull);
      expect(myFeedbackTask(page, meId: 'anjali')?.id, 't-vf');
      expect(myFeedbackTask(page, meId: 'aryan'), isNull);
    });

    test('a feedback that is done is not open any more; a visit is disputed until the CEO decides', () {
      expect(_fb().isOpen, isTrue);
      expect(_fb(result: 'went_well').isOpen, isFalse);
      expect(_fb(result: 'did_not_happen').disputed, isTrue);
      expect(_fb(result: 'did_not_happen', decision: 'happened').disputed, isFalse);
    });
  });

  group('the two views and the brief', () {
    test('a concern stands beside the executive\'s view on Where it stands', () {
      final page = _page(feedback: [_fb(result: 'concern', concern: 'price', note: 'ZAM costs too much')], more: [_said('thinking')]);
      final lines = whereItStands(page, now: rituNow, name: _name);
      final aryan = lines.firstWhere((l) => l.label == 'Aryan');
      final office = lines.firstWhere((l) => l.label == 'To the office');
      expect(aryan.value, 'Thinking it over');
      expect(office.value, 'Price: ZAM costs too much');
      expect(saidBy(page, 'aryan'), 'Thinking it over');
      expect(saidBy(page, 'anjali'), isNull);
    });

    test('a concern answered by a Connected talk leaves the page', () {
      final page = _page(feedback: [_fb(result: 'concern', concern: 'price', closed: ist(11, 2, 11, 40))], more: [_said('thinking')]);
      expect(page.openConcern, isNull);
      expect(whereItStands(page, now: rituNow, name: _name).any((l) => l.label == 'To the office'), isFalse);
    });

    test('a disputed visit shows until the CEO decides', () {
      final open = whereItStands(_page(feedback: [_fb(result: 'did_not_happen')]), now: rituNow, name: _name);
      expect(open.firstWhere((l) => l.label == 'Disputed').value, contains('says it did not happen'));
      final decided = whereItStands(_page(feedback: [_fb(result: 'did_not_happen', decision: 'happened')]), now: rituNow, name: _name);
      expect(decided.any((l) => l.label == 'Disputed'), isFalse);
    });

    test('the brief: where the customer stands and the concern, then the next step', () {
      final page = _page(feedback: [_fb(result: 'concern', concern: 'price')], more: [_said('comparing')]);
      final brief = leadBrief(page, now: rituNow, nameOf: _name);
      expect(brief.first, 'Comparing other installers. Concern: price.');
      expect(brief, hasLength(2));
      expect(brief.last, startsWith('Next: '));
    });

    test('with no concern the brief names the worry', () {
      final brief = leadBrief(_page(), now: rituNow, nameOf: _name);
      expect(brief.first, 'Worry: How long the load enhancement takes.');
    });

    test('Talked today: someone else reached the customer today, not the one about to call', () {
      final page = _page();
      final t = talkedTodayBy(page, meId: 'anjali', now: rituNow, nameOf: _name);
      expect(t?.name, 'Aryan');
      expect(t?.at, ist(11, 2, 11, 40));
      expect(talkedTodayBy(page, meId: 'aryan', now: rituNow, nameOf: _name), isNull);
      expect(talkedTodayBy(page, meId: 'anjali', now: ist(11, 3, 10, 0), nameOf: _name), isNull);
    });
  });

  group('cover calls and Needs attention', () {
    test('a cover call takes a follow-up or Collect the booking amount, never a visit or the feedback call', () {
      LeadTask t(String kind) => LeadTask(id: kind, kind: kind, title: kind, dueAt: rituNow, status: 'open');
      expect(t('follow_up').canCover, isTrue);
      expect(t('collect_booking').canCover, isTrue);
      expect(t('whatsapp').canCover, isTrue);
      expect(t('visit').canCover, isFalse);
      expect(t('visit_feedback').canCover, isFalse);
    });

    test('the rows of a concern and a disputed visit: fixed short labels', () {
      const concern = AttentionItem(kind: 'concern_open', leadName: 'Shree Balaji Traders', ownerName: 'Gaurav', detail: {'concern': 'price', 'feedback_id': 'f2'});
      expect(attentionLine(concern, rituNow), 'with Gaurav · Concern: price');
      expect(concern.feedbackId, 'f2');
      expect(attentionTitle('concern_open'), 'Concerns still open');
      final disputed = AttentionItem(kind: 'visit_disputed', leadName: 'Neeraj Goyal', ownerName: 'Aryan', dueAt: ist(11, 1, 12, 40), detail: const {'feedback_id': 'f3'});
      expect(attentionLine(disputed, rituNow), 'visit by Aryan · yesterday · Disputed');
      expect(attentionTitle('visit_disputed'), 'Visits disputed');
      expect(openWords(3 * 24 * 60), 'Open 3 days');
      expect(openWords(90), 'Open 1 h');
      expect(openWords(0), 'Open now');
    });

    test('Late with the team shows a cover call on the row; Take back and Remind are gone', () {
      const late = AttentionItem(kind: 'attempt_overdue', ownerId: 'aryan', detail: {'take_back': true, 'covered': true});
      expect(late.takeBack, isTrue);
      expect(late.covered, isTrue);
      expect(const AttentionItem(kind: 'attempt_overdue').covered, isFalse);
      final groups = attentionGroups(const [
        AttentionItem(kind: 'concern_open', lateMinutes: 10),
        AttentionItem(kind: 'attempt_overdue', lateMinutes: 10),
        AttentionItem(kind: 'visit_disputed', lateMinutes: 10),
        AttentionItem(kind: 'first_call_late', lateMinutes: 10),
      ]);
      expect(groups.map((g) => g.key), ['first_call_late', 'visit_disputed', 'concern_open', 'attempt_overdue']);
    });

    test('the scorecard counts the cover calls, the leads given up and the visits not done', () {
      const quiet = ScoreRow(staffId: 'g', name: 'Gaurav');
      expect(quiet.coverWords, 'None');
      expect(quiet.attention, isFalse);
      const aryan = ScoreRow(staffId: 'a', name: 'Aryan', coversAsked: 1, coversLate: 2, visitsDisputed: 1);
      expect(aryan.coverWords, '1 asked, 2 late');
      expect(aryan.attention, isTrue);
      expect(ScoreRow.fromMap(const {'staff_id': 'a', 'name': 'Aryan', 'covers_asked': 2, 'covers_late': 0, 'visits_disputed': 0}).coverWords, '2 asked, 0 late');
    });
  });

  group('Settings, Sales', () {
    test('the lead code letters: A to Z, at most three, AG by default', () {
      expect(SalesSettings(const {}).leadCodeLetters, 'AG');
      expect(SalesSettings(const {'lead_code_letters': 'up1'}).leadCodeLetters, 'UP');
      expect(SalesSettings(const {'lead_code_letters': 'abcd'}).leadCodeLetters, 'ABC');
      expect(SalesSettings(const {'lead_code_letters': ''}).leadCodeLetters, 'AG');
    });

    test('After the visit: the feedback call and the cover calls read in words', () {
      final s = SalesSettings(const {});
      SettingItem item(String title) => salesGroups.expand((g) => g.items).firstWhere((i) => i.title == title);
      expect(item('Visit feedback').summary(s), 'Same day before 4:00 pm, else next day by 1:00 pm');
      expect(item('Feedback: no answer').summary(s), '3 tries within 2 days');
      expect(item('A concern still open').summary(s), 'On Needs attention after 2 days');
      expect(item('Cover calls').summary(s), '3 a day by themselves, 2 asked at a time');
      final patch = s.patch({const ['cover', 'per_day']: 4});
      expect(patch.keys, ['cover']);
      expect(patch['cover'], {'per_day': 4, 'asked_open': 2});
    });
  });
}
