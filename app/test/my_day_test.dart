import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_sections.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:flutter_test/flutter_test.dart';

// My Day's rules with fixed times, the same day the database tests use (supabase/tests/run.mjs, "a fixed
// day for Test Exec"), so the phone and the server put things in the same order.

/// An instant given as office time (Asia/Kolkata), so the tests do not depend on the machine's zone.
DateTime ist(int month, int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, month, day, hour, minute).subtract(const Duration(hours: 5, minutes: 30));

/// A my_day row as the database sends it.
Map<String, dynamic> row(
  String title, {
  required DateTime due,
  String kind = 'follow_up',
  String group = 'calls',
  String status = 'open',
  int? dots,
  bool paused = false,
  DateTime? doneAt,
  String? lead = 'L1',
  String? job,
  String? refId,
  String? reason,
  int order = 0,
}) =>
    {
      'task_id': 'id-$title',
      'kind': kind,
      'filter_group': group,
      'title': title,
      'reason': reason,
      'due_at': due.toUtc().toIso8601String(),
      'status': status,
      'section': 'today',
      'is_late': false,
      'paused': paused,
      'is_helper': false,
      'lead_id': lead,
      'lead_name': lead == null ? null : 'Weak Lead',
      'lead_area': lead == null ? null : 'Bodla',
      'dots': dots,
      'pay_way': 'own_funds',
      'job_id': job,
      'job_no': job == null ? null : 'STG_2026_045',
      'customer_name': job == null ? null : 'Kavita Rawat',
      'ref_table': null,
      'ref_id': refId,
      'owner_id': 's1',
      'outcome': null,
      'done_at': doneAt?.toUtc().toIso8601String(),
      'sort_order': order,
    };

DayTask task(String title, {required DateTime due, String kind = 'follow_up', String group = 'calls', String status = 'open',
        int? dots, bool paused = false, DateTime? doneAt, String? lead = 'L1', String? job, String? refId, String? reason}) =>
    DayTask.fromMap(row(title,
        due: due, kind: kind, group: group, status: status, dots: dots, paused: paused, doneAt: doneAt, lead: lead, job: job,
        refId: refId, reason: reason));

/// "title:section" for every row, in order.
List<String> shown(List<DayGroup> groups) => [for (final g in groups) for (final t in g.tasks) '${t.title}:${g.section.name}'];

void main() {
  group('reading the rows', () {
    test('a my_day row is read with its lead, its times and its flags', () {
      final t = DayTask.fromMap({
        'task_id': 't1',
        'kind': 'visit',
        'filter_group': 'visits',
        'title': 'Visit: Rakesh Sharma, Kamla Nagar',
        'reason': 'Tue 3 Nov, morning at 10:30 am',
        'due_at': '2026-11-03T05:00:00+00:00',
        'status': 'open',
        'section': 'today',
        'is_late': false,
        'paused': false,
        'is_helper': true,
        'lead_id': 'L1',
        'lead_name': 'Rakesh Sharma',
        'lead_area': 'Kamla Nagar',
        'dots': 4,
        'pay_way': 'bank_loan',
        'job_id': null,
        'job_no': null,
        'customer_name': null,
        'ref_table': 'survey_bookings',
        'ref_id': 'b1',
        'owner_id': 's2',
        'outcome': null,
        'done_at': null,
        'sort_order': 3,
      });
      expect(t.dueAt, ist(11, 3, 10, 30));
      expect(t.isHelper, isTrue);
      expect(t.dots, 4);
      expect(t.name, 'Rakesh Sharma');
      expect(t.refId, 'b1');
      expect(t.sortOrder, 3);
      expect(OfficeTime.clock(t.dueAt), '10:30 am');
      expect(OfficeTime.date(t.dueAt), 'Tue 3 Nov');
    });

    test('a job task names the customer; blank words read as nothing', () {
      final t = DayTask.fromMap(row('Register on PM Surya Ghar: STG_2026_045, Kavita Rawat',
          due: ist(11, 3, 10), kind: 'job_step', group: 'other', lead: null, job: 'j1', reason: '  '));
      expect(t.name, 'Kavita Rawat');
      expect(t.leadId, isNull);
      expect(t.reason, isNull);
      expect(t.dots, isNull);
    });

    test('a help request, a technical check and the survey facts', () {
      final h = HelpAsk.fromMap({
        'id': 'h1',
        'lead_id': 'L1',
        'job_id': null,
        'from_staff': 'aryan',
        'to_staff': 'anjali',
        'message': 'No answer for two days, 4 tries',
        'asks': ['try_office_number', 'remind_take_call'],
        'status': 'open',
        'outcome': null,
        'outcome_note': null,
        'task_id': 't9',
        'created_at': '2026-11-03T04:26:00+00:00',
        'closed_by': null,
        'closed_at': null,
      });
      expect(h.isOpen, isTrue);
      expect(h.asks.map((a) => askWords[a]), ['Try from the office number', 'Remind them to take the call']);
      expect(OfficeTime.clock(h.createdAt), '9:56 am');

      final c = SiteCheck.fromMap({
        'id': 'c1',
        'lead_id': 'L1',
        'booking_id': null,
        'asked_by': 'aryan',
        'asked_at': '2026-10-30T07:10:00+00:00',
        'installer_id': 'saurav',
        'check_at': '2026-11-02T11:00:00+00:00',
        'what': ['roof_strength', 'structure_height'],
        'note': 'Old slab over the back room',
        'photos': ['demo/1/roof1.jpg'],
        'status': 'asked',
        'result': null,
        'changes': null,
        'result_note': null,
        'result_photos': [],
        'reached_at': null,
        'reached_lat': null,
        'reached_lng': null,
        'done_at': null,
      });
      expect(c.isOpen, isTrue);
      expect(OfficeTime.dateTime(c.checkAt), 'Mon 2 Nov, 4:30 pm');
      expect(c.what.map((w) => checkWhatWords[w]), ['Roof strength', 'Structure height']);
      expect(c.photos.length, 1);

      final s = SurveyFacts.fromMap({
        'roof_length_ft': 30,
        'roof_width_ft': 24.5,
        'floors': 2,
        'parapet_height_ft': 3,
        'recommended_kw': 5,
        'panel_count': 10,
        'roof_objects': [
          {'object': 'Water tank', 'spot': 'North-east corner'},
        ],
      });
      expect(s.lines, ['Roof 30 x 24.5 ft', '2 floors', 'Parapet 3 ft', '5 kW, 10 panels suggested', 'On the roof: Water tank, North-east corner']);
    });

    test('numbers and keys in plain words', () {
      expect(number(3), '3');
      expect(number(3.2), '3.2');
      expect(number(3.25), '3.25');
      expect(humanize('feasible_with_changes'), 'Feasible with changes');
      expect(kindWord('call_before_visit'), 'Call before you leave');
      expect(kindWord('something_new'), 'Something new');
    });
  });

  group('the sections', () {
    final now = ist(11, 3, 12);
    // The database test's day, given out of order.
    final day = [
      task('E tomorrow', due: ist(11, 4, 11), dots: 0),
      task('C at 4 pm, weak', due: ist(11, 3, 16), dots: 0),
      task('G done this morning', due: ist(11, 3, 10), status: 'done', doneAt: ist(11, 3, 10, 30)),
      task('First call: Weak Lead', due: ist(11, 3, 10, 5), kind: 'first_call', dots: 0),
      task('B late this morning', due: ist(11, 3, 9, 30), dots: 0),
      task('D at 4 pm, strong', due: ist(11, 3, 16), dots: 2),
      task('F next week', due: ist(11, 10, 11), dots: 0),
      task('First call: Strong Lead', due: ist(11, 3, 10, 5), kind: 'first_call', dots: 2),
      task('A late yesterday', due: ist(11, 2, 15), dots: 0),
    ];

    test('late first (oldest first), then today in time order with the stronger lead first, then tomorrow, then done', () {
      expect(shown(groupDay(day, now)), [
        'A late yesterday:late',
        'B late this morning:late',
        'First call: Strong Lead:late',
        'First call: Weak Lead:late',
        'D at 4 pm, strong:later',
        'C at 4 pm, weak:later',
        'E tomorrow:tomorrow',
        'G done this morning:done',
      ]);
    });

    test('Now is the next hour; later today is the rest of the day', () {
      final at = ist(11, 3, 15, 30);
      final more = [
        ...day,
        task('H at 4:30 pm', due: ist(11, 3, 16, 30)),
        task('I at 4:31 pm', due: ist(11, 3, 16, 31)),
      ];
      final groups = groupDay(more, at);
      expect(shown(groups).where((s) => s.endsWith(':now')), ['D at 4 pm, strong:now', 'C at 4 pm, weak:now', 'H at 4:30 pm:now']);
      expect(shown(groups).where((s) => s.endsWith(':later')), ['I at 4:31 pm:later']);
    });

    test('a task turns late the minute its time passes', () {
      final t = task('Call back', due: ist(11, 3, 16));
      expect(sectionOf(t, ist(11, 3, 16)), DaySection.now);
      expect(sectionOf(t, ist(11, 3, 16, 1)), DaySection.late);
    });

    test('the day ends at midnight in Agra, not in UTC', () {
      // 7 pm UTC on 3 Nov is 12:30 am on 4 Nov in Agra: tomorrow, not today.
      final t = task('Early call', due: DateTime.utc(2026, 11, 3, 19));
      expect(sectionOf(t, now), DaySection.tomorrow);
      final late = ist(11, 3, 23, 30);
      expect(sectionOf(task('Quarter past midnight', due: ist(11, 4, 0, 15)), late), DaySection.tomorrow);
      expect(sectionOf(task('Quarter to midnight', due: ist(11, 3, 23, 45)), late), DaySection.now);
    });

    test('help requests come first; calls that wait for a helper are kept apart and not late', () {
      final list = [
        task('A late yesterday', due: ist(11, 2, 15)),
        task('Waiting call', due: ist(11, 2, 11), paused: true),
        task('Help request from Aryan: Kavita Verma', due: ist(11, 3, 9), kind: 'help_request', refId: 'h1'),
      ];
      final groups = groupDay(list, now);
      expect(groups.map((g) => g.section), [DaySection.help, DaySection.late, DaySection.trying]);
      final counts = countDay(list, now);
      expect(counts.toDo, 2);
      expect(counts.late, 1);
      expect(counts.of(DaySection.trying), 1);
    });

    test('done yesterday and called off do not show', () {
      expect(sectionOf(task('Done yesterday', due: ist(11, 2, 10), status: 'done', doneAt: ist(11, 2, 18)), now), isNull);
      expect(sectionOf(task('Called off', due: ist(11, 3, 14), status: 'cancelled'), now), isNull);
      expect(sectionOf(task('Next week', due: ist(11, 10, 11)), now), isNull);
    });

    test('a visit to assign sits on today even when its deadline is days away', () {
      final assign = task('Assign the visit: Sanjay Mittal', due: ist(11, 6, 19), kind: 'assign_visit', group: 'visits');
      expect(sectionOf(assign, now), DaySection.later);
    });

    test('the counts, the filters and what is next', () {
      final counts = countDay(day, now);
      expect(counts.toDo, 6);
      expect(counts.done, 1);
      expect(counts.of(DaySection.tomorrow), 1);
      expect(counts.progress, closeTo(1 / 7, 0.0001));

      final mixed = [
        ...day,
        task('Visit: Rakesh Sharma', due: ist(11, 3, 17), kind: 'visit', group: 'visits', refId: 'b1'),
        task('Collect: Anil Bansal', due: ist(11, 4, 11), kind: 'collection', group: 'money', lead: null, job: 'j1'),
      ];
      // Money has only tomorrow's collection: offered, with nothing left today.
      expect(filterCounts(mixed, now), [('calls', 6), ('visits', 1), ('money', 0)]);
      expect(shown(groupDay(mixed, now, filter: 'visits')), ['Visit: Rakesh Sharma:later']);
      expect(nextUp(mixed, now).map((t) => t.title), ['A late yesterday', 'B late this morning']);
      expect(nextUp(mixed, now, skipLate: true).map((t) => t.title), ['D at 4 pm, strong', 'C at 4 pm, weak']);
    });
  });

  group('acting on a task', () {
    final due = ist(11, 3, 16);

    test('Done only where task_done closes it; the rest close through their own action', () {
      bool done(String kind, {String group = 'other', String? refId, bool paused = false, String status = 'open'}) =>
          canMarkDone(task('x', due: due, kind: kind, group: group, refId: refId, paused: paused, status: status));
      expect(done('follow_up', group: 'calls'), isFalse);
      expect(done('help_request', group: 'calls'), isFalse);
      expect(done('site_check', group: 'visits'), isFalse);
      expect(done('assign_visit', group: 'visits'), isFalse);
      expect(done('visit', group: 'visits', refId: 'b1'), isFalse);
      expect(done('job_step'), isFalse);
      expect(done('collection', group: 'money'), isFalse);
      expect(done('service'), isFalse);
      expect(done('refund', group: 'money'), isFalse);
      expect(done('visit', group: 'visits'), isTrue);
      expect(done('quote', group: 'quotes'), isTrue);
      expect(done('fix'), isTrue);
      expect(done('document'), isTrue);
      expect(done('cheque_bounced', group: 'money'), isTrue);
      expect(done('other'), isTrue);
      expect(done('other', status: 'done'), isFalse);
    });

    test('a tap opens the technical check, the help request, the job or the lead', () {
      expect(routeFor(task('x', due: due, kind: 'site_check', group: 'visits', refId: 'c1')), '/my-day/site-check/c1');
      expect(routeFor(task('x', due: due, kind: 'help_request', refId: 'h1')), '/my-day/help/h1');
      expect(routeFor(task('x', due: due, kind: 'job_step', group: 'other', lead: null, job: 'j1')), '/jobs/j1');
      expect(routeFor(task('x', due: due)), '/leads/L1');
    });

    test('the words under the title say only what the title does not', () {
      final visit = DayTask(
        id: 'v',
        kind: 'visit',
        filterGroup: 'visits',
        title: 'Visit: Rakesh Sharma, Kamla Nagar',
        dueAt: due,
        leadName: 'Rakesh Sharma',
        leadArea: 'Kamla Nagar',
        reason: 'Tue 3 Nov, morning at 10:30 am',
      );
      expect(detailParts(visit), ['Tue 3 Nov, morning at 10:30 am']);
      final byHand = DayTask(
          id: 'o', kind: 'other', filterGroup: 'other', title: 'Send the brochure', dueAt: due, leadName: 'Komal Sinha', leadArea: 'Dayal Bagh');
      expect(detailParts(byHand), ['Komal Sinha', 'Dayal Bagh']);
      final call = DayTask(
          id: 'c', kind: 'follow_up', filterGroup: 'calls', title: 'Call Ramesh Kushwaha', dueAt: due, leadName: 'Ramesh Kushwaha', reason: 'Talked');
      expect(detailParts(call), ['Follow-up', 'Talked']);
      final step = DayTask(
        id: 's',
        kind: 'job_step',
        filterGroup: 'other',
        title: 'Register on PM Surya Ghar: STG_2026_045, Kavita Rawat',
        dueAt: due,
        jobId: 'j1',
        jobNo: 'STG_2026_045',
        customerName: 'Kavita Rawat',
        reason: 'Registration',
      );
      expect(detailParts(step, area: 'Sikandra', stage: 'Registration'), ['Registration', 'Sikandra']);
    });
  });

  group('office time in words', () {
    final now = ist(11, 3, 10, 5);

    test('how late', () {
      expect(OfficeTime.lateBy(ist(11, 3, 9, 40), now), '25 min late');
      expect(OfficeTime.lateBy(ist(11, 3, 10, 5), ist(11, 3, 10, 5).add(const Duration(seconds: 30))), '1 min late');
      expect(OfficeTime.lateBy(ist(11, 3, 7, 0), ist(11, 3, 10, 30)), '3 hours late');
      expect(OfficeTime.lateBy(ist(11, 2, 17, 30), now), '1 day late');
      expect(OfficeTime.lateBy(ist(10, 31, 17, 30), now), '3 days late');
    });

    test('how soon, and when', () {
      expect(OfficeTime.dueIn(ist(11, 3, 10, 30), now), 'in 25 min');
      expect(OfficeTime.dueIn(ist(11, 3, 12, 30), now), 'in 2 hours');
      expect(OfficeTime.when(ist(11, 3, 18), now), '6:00 pm');
      expect(OfficeTime.when(ist(11, 4, 11), now), 'tomorrow, 11:00 am');
      expect(OfficeTime.when(ist(11, 2, 17, 30), now), 'yesterday, 5:30 pm');
      expect(OfficeTime.when(ist(11, 9, 16, 30), now), 'Mon 9 Nov, 4:30 pm');
      expect(OfficeTime.longDate(now), 'Tuesday, 3 November');
    });

    test('the time column', () {
      expect(OfficeTime.column(ist(11, 3, 10, 30), now), ('10:30', 'am'));
      expect(OfficeTime.column(ist(11, 4, 19), now), ('7:00', 'pm'));
      expect(OfficeTime.column(ist(11, 2, 17, 30), now), ('Mon', '5:30 pm'));
      expect(OfficeTime.column(ist(10, 20, 9), now), ('20 Oct', '9:00 am'));
    });

    test('a picked office date and time is the right instant', () {
      expect(OfficeTime.at(DateTime(2026, 11, 2), 16, 30), DateTime.utc(2026, 11, 2, 11));
      expect(OfficeTime.daysLater(ist(11, 3, 23, 50), 1, 11, 0), ist(11, 4, 11));
      expect(OfficeTime.isoDay(DateTime.utc(2026, 11, 20)), '2026-11-20');
    });
  });
}
