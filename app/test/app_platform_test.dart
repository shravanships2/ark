import 'package:arka/core/ui/arka_ui.dart';
import 'package:arka/modules/attendance/attendance_models.dart';
import 'package:arka/modules/attendance/attendance_place.dart';
import 'package:arka/modules/attendance/attendance_requests.dart';
import 'package:arka/modules/customers/customers_models.dart';
import 'package:arka/modules/my_day/my_day_time.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:arka/modules/settings/drive.dart';
import 'package:arka/modules/settings/office_hours.dart';
import 'package:arka/modules/settings/places.dart';
import 'package:arka/modules/settings/proof_rules.dart';
import 'package:arka/modules/settings/settings_models.dart';
import 'package:arka/modules/settings/settings_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 15, app-platform: attendance approvals (never your own), the customers list and page, office hours and
// holidays, the two new limits, places, the Drive test, the checklist field, the roles and the core/ui polish.
void main() {
  // Friday 30 October 2026, 9:41 am office time
  final now = DateTime.utc(2026, 10, 30, 4, 11);
  DateTime officeAt(int day, int h, int m) => OfficeTime.at(DateTime.utc(2026, 10, day), h, m);

  AttendanceRequest request(String staff, String kind, DateTime day, {String status = 'pending', String? atTime, String? place, DateTime? sent, DateTime? decided}) =>
      AttendanceRequest(
        id: '$staff-$kind',
        staffId: staff,
        kind: kind,
        day: day,
        reason: 'A reason',
        status: status,
        createdAt: sent ?? officeAt(30, 9, 0),
        atTime: atTime,
        place: place,
        decidedAt: decided,
      );

  group('attendance requests', () {
    const approver = {'attendance.approve', 'attendance.view_all'};

    test('an approver decides another person\'s waiting request, never their own', () {
      final gaurav = request('gaurav', 'away', DateTime.utc(2026, 10, 31));
      final mine = request('mukesh', 'late', DateTime.utc(2026, 10, 30));
      final decided = request('anjali', 'early_leave', DateTime.utc(2026, 10, 29), status: 'approved');
      expect(canDecide(gaurav, meId: 'mukesh', rights: approver), isTrue);
      expect(canDecide(mine, meId: 'mukesh', rights: approver), isFalse);
      expect(canDecide(decided, meId: 'mukesh', rights: approver), isFalse);
      expect(canDecide(gaurav, meId: 'aryan', rights: const {'attendance.view_all'}), isFalse);
      expect(canDecide(gaurav, meId: null, rights: approver), isFalse);
      expect(waitingFor([gaurav, mine], meId: 'mukesh', rights: approver), 1);
      expect(waitingFor([gaurav, mine], meId: 'sonveer', rights: approver), 2);
    });

    test('a request in words: what, which day, the time', () {
      expect(requestTitle(request('gaurav', 'away', DateTime.utc(2026, 10, 31)), 'Gaurav', now), 'Gaurav · check-in away, tomorrow Sat 31 Oct');
      expect(requestTitle(request('anjali', 'early_leave', DateTime.utc(2026, 11, 2), atTime: '17:00:00'), 'Anjali', now), 'Anjali · early leave, Mon 2 Nov from 5:00 pm');
      expect(requestTitle(request('mukesh', 'late', DateTime.utc(2026, 10, 30), atTime: '11:30'), 'Mukesh', now), 'Mukesh · late, today, by 11:30 am');
      expect(requestDayWords(DateTime.utc(2026, 10, 29), now), 'yesterday Thu 29 Oct');
      expect(timeOfDayWords('00:15:00'), '12:15 am');
      expect(timeOfDayWords('12:00'), '12:00 pm');
      expect(timeOfDayWords('25:00'), isNull);
      expect(timeOfDayWords(null), isNull);
    });

    test('the line: the reason, the place, sent or decided, and whose', () {
      final away = request('gaurav', 'away', DateTime.utc(2026, 10, 31), place: 'Lohamandi', sent: officeAt(29, 18, 41));
      expect(requestLine(away, now), '"A reason" · at Lohamandi · sent yesterday, 6:41 pm');
      expect(requestLine(away, now, own: true), contains('yours: another approver decides it'));
      final done = request('saurav', 'early_leave', DateTime.utc(2026, 10, 30), status: 'approved', decided: officeAt(30, 9, 20));
      expect(requestLine(done, now, decidedByName: 'Shravan'), '"A reason" · approved 9:20 am by Shravan');
      expect(decidedWords(done), 'Approved');
      expect(decidedWords(request('a', 'late', DateTime.utc(2026, 10, 30), status: 'declined')), 'Declined');
    });

    test('what approve and decline do, by kind', () {
      expect(approveMeans(request('a', 'late', DateTime.utc(2026, 10, 30))), contains('excused'));
      expect(declineMeans(request('a', 'away', DateTime.utc(2026, 10, 30))), contains('late check-in'));
      expect(declineMeans(request('a', 'early_leave', DateTime.utc(2026, 10, 30))), contains('early leave'));
    });

    test('waiting: the oldest day first; decided: the newest decision first', () {
      final a = request('a', 'late', DateTime.utc(2026, 11, 2));
      final b = request('b', 'late', DateTime.utc(2026, 10, 31), sent: officeAt(30, 9, 30));
      final c = request('c', 'away', DateTime.utc(2026, 10, 31), sent: officeAt(30, 9, 10));
      expect([for (final r in sortWaiting([a, b, c])) r.staffId], ['c', 'b', 'a']);
      final d1 = request('d1', 'late', DateTime.utc(2026, 10, 28), status: 'approved', decided: officeAt(28, 10, 0));
      final d2 = request('d2', 'late', DateTime.utc(2026, 10, 29), status: 'declined', decided: officeAt(29, 10, 0));
      expect([for (final r in sortDecided([d1, d2, a])) r.staffId], ['d2', 'd1']);
    });

    test('a request as the database sends it', () {
      final r = AttendanceRequest.fromMap({
        'id': 'r1',
        'staff_id': 'gaurav',
        'kind': 'away',
        'day': '2026-10-31',
        'at_time': null,
        'place': 'Lohamandi',
        'reason': ' Survey ',
        'status': 'pending',
        'decided_by': null,
        'decided_at': null,
        'created_at': '2026-10-29T13:11:00+00:00',
      });
      expect(r.day, DateTime.utc(2026, 10, 31));
      expect(r.reason, 'Survey');
      expect(r.pending, isTrue);
      expect(r.createdAt, DateTime.utc(2026, 10, 29, 13, 11));
    });

    test('today\'s team: the tag of each day and the numbers', () {
      AttendanceDay day({bool away = false, String? status, int late = 0, bool excused = false}) => AttendanceDay(
            checkInAt: officeAt(30, 9, 4),
            place: 'Office',
            away: away,
            awayStatus: status,
            lateCountedMinutes: late,
            excused: excused,
            checkOutAt: null,
            autoCheckOut: false,
          );
      expect(dayTag(null).words, 'Not in yet');
      expect(dayTag(day()).words, 'On time');
      expect(dayTag(day(late: 150)).words, 'Late, 2 h 30 m counted');
      expect(dayTag(day(late: 120, excused: true)).words, 'Excused');
      expect(dayTag(day(away: true, status: 'pending')).words, 'Away, waiting');
      expect(dayTag(day(away: true, status: 'approved')).words, 'Away, approved');
      final n = teamNumbers([TeamDay(name: 'A', day: day()), TeamDay(name: 'B', day: day(late: 120)), const TeamDay(name: 'C', day: null)]);
      expect((n.checkedIn, n.of, n.late), (2, 3, 1));
    });
  });

  group('customers', () {
    CustomerRow row(String id, String name, {String? phone, String? stage, String? discom, String pay = 'own_funds', String? jobNo, double due = 0, String? consumer, int day = 1}) =>
        CustomerRow(
          leadId: id,
          name: name,
          phone: phone,
          area: 'Sikandra',
          discom: discom,
          consumerNo: consumer,
          payWay: pay,
          jobNo: jobNo,
          stage: stage,
          moneyDue: due,
          lastActivityAt: DateTime.utc(2026, 10, day),
        );

    test('a row as customer_list sends it, and its line', () {
      final c = CustomerRow.fromMap({
        'lead_id': 'c1',
        'name': 'Rajendra Prasad Bhatt',
        'phone': '9837010015',
        'area': 'Kamla Nagar',
        'address': null,
        'discom': 'Torrent Power',
        'consumer_no': '2100458812',
        'pay_way': 'bank_loan',
        'job_id': 'j1',
        'job_no': 'STG_2026_043',
        'stage': 'net_meter',
        'stage_name': 'Net meter',
        'state': 'active',
        'jobs': 1,
        'money_due': '12500.00',
        'won_at': '2026-09-12T06:30:00+00:00',
        'last_activity_at': null,
        'referred_leads': 2,
        'open_tickets': 0,
      });
      expect(c.moneyDue, 12500);
      expect(c.referredLeads, 2);
      expect(c.line, 'STG-2026-043 · Net meter · Torrent · loan · Kamla Nagar');
      expect(CustomerRow.fromMap({'lead_id': 'c2', 'name': 'Geeta Devi', 'state': null}).line, 'Won');
    });

    test('search by name, area, job number, phone digits or consumer number', () {
      final c = row('c1', 'Geeta Devi', phone: '9837010021', jobNo: 'STG_2026_052', consumer: '2100458812');
      bool hit(String q) => customerMatches(c, CustomerFilter(query: q));
      expect(hit('geeta'), isTrue);
      expect(hit('sikandra'), isTrue);
      expect(hit('STG-2026-052'), isTrue);
      expect(hit('2026_052'), isTrue);
      expect(hit('98370 10021'), isTrue);
      expect(hit('0021'), isTrue);
      expect(hit('458812'), isTrue);
      expect(hit('kamla'), isFalse);
      expect(hit('777'), isFalse);
    });

    test('the filters: stage, DISCOM and pay way; the most recently active first', () {
      final all = [
        row('a', 'A', stage: 'net_meter', discom: 'Torrent Power', pay: 'bank_loan', day: 3),
        row('b', 'B', stage: 'installation', discom: 'DVVNL', day: 9),
        row('c', 'C', stage: 'net_meter', discom: 'DVVNL', day: 5),
      ];
      List<String> ids(CustomerFilter f) => [for (final c in filterCustomers(all, f)) c.leadId];
      expect(ids(const CustomerFilter()), ['b', 'c', 'a']);
      expect(ids(const CustomerFilter(stage: 'net_meter')), ['c', 'a']);
      expect(ids(const CustomerFilter(discom: 'DVVNL')), ['b', 'c']);
      expect(ids(const CustomerFilter(payWay: 'bank_loan')), ['a']);
      expect(const CustomerFilter(stage: 'x').copyWith(clearStage: true).stage, isNull);
      expect(const CustomerFilter().isEmpty, isTrue);
    });

    test('the list numbers: money due and open tickets', () {
      final n = customerNumbers([row('a', 'A', due: 4500), row('b', 'B', due: 0), row('c', 'C', due: 18750)]);
      expect((n.count, n.due, n.dueTotal), (3, 2, 23250.0));
      expect(rupees(123456), '₹1,23,456');
      expect(rupees(4500.4), '₹4,500');
    });

    test('the words: stages, pay way, DISCOM, documents, tickets and referrals', () {
      expect(stageNumber('net_meter'), 6);
      expect(stageNumber(null), 0);
      expect(stageWords('solar_on'), 'Solar ON');
      expect(stageWords('net_meter', name: 'Net meter (Torrent)'), 'Net meter (Torrent)');
      expect(payWayWords('bank_loan'), 'Bank loan');
      expect(discomShort('Torrent Power'), 'Torrent');
      expect(documentStatusWords('received'), 'Received');
      expect(const CustomerTicket(id: 't', ticketNo: 3, kind: 'complaint', category: 'low_generation').title, 'Complaint: Low generation');
      expect(const CustomerTicket(id: 't', ticketNo: 4, kind: 'amc_visit').title, 'AMC visit');
      expect(const CustomerReferral(leadId: 'l', name: 'V', stage: 'quote_sent').standing, 'Quote sent');
      expect(const CustomerReferral(leadId: 'l', name: 'V', status: 'later').standing, 'Nurture');
      expect(const CustomerReferral(leadId: 'l', name: 'V', status: 'not_a_fit').standing, 'Disqualified');
      expect(kwWords(3.24), '3.24 kW');
      expect(kwWords(3), '3 kW');
    });

    test('the page: contact from the lead or the customers row, the connection, the money of every job', () {
      final page = CustomerPage(
        leadId: 'c1',
        row: row('c1', 'Rajendra', phone: '9837010015', discom: 'Torrent Power', pay: 'bank_loan'),
        lead: const {'phones': ['9837010015', '9837010099'], 'name_on_bill': 'R P Bhatt', 'monthly_units': 420, 'loan_bank': 'SBI'},
        customer: const {'sanctioned_kw': 3, 'phase': 'single'},
        money: const [
          CustomerMoney(jobId: 'j1', planned: 40000, received: 30000, dueNow: 10000, bankPlanned: 100000, bankReceived: 70000),
          CustomerMoney(jobId: 'j2', planned: 1500, received: 1500),
        ],
        documents: const [
          CustomerDocument(id: 'd1', kind: 'pan', label: 'PAN', status: 'verified'),
          CustomerDocument(id: 'd2', kind: 'bill', label: 'Bill', status: 'missing'),
        ],
      );
      expect(page.phones, ['9837010015', '9837010099']);
      final facts = {for (final (k, v) in page.connection) k: v};
      expect(facts['Sanctioned load'], '3 kW');
      expect(facts['Phase'], 'Single phase');
      expect(facts['Name on the bill'], 'R P Bhatt');
      expect(facts['Pays by'], 'Bank loan');
      expect(facts['Bank'], 'SBI');
      final m = page.moneyAll;
      expect((m.planned, m.received, m.dueNow, m.bankReceived), (41500.0, 31500.0, 10000.0, 70000.0));
      expect((page.documentCount.inHand, page.documentCount.of), (1, 2));
    });
  });

  group('office hours and holidays', () {
    test('the defaults the database reads when a key is missing', () {
      final s = AttendanceSettings(const {});
      expect(s.startMinutes, 600);
      expect(s.endMinutes, 1140);
      expect(s.officeDayMinutes, 540);
      expect(s.daysOff, [0]);
      expect(officeHoursWords(s), '10:00 am to 7:00 pm, 9 hours');
    });

    test('a patch of the office hours sends only the keys it changes', () {
      final s = AttendanceSettings(const {'office_start': '10:00', 'office': {'name': 'Office'}});
      expect(s.patch({const ['office_end']: '18:30'}), {'office_end': '18:30'});
      expect(s.patch({const ['weekly_off']: [0, 6]}), {'weekly_off': [0, 6]});
    });

    test('the checks before saving: closes after it opens, the alert after the notice, a working day left', () {
      final s = AttendanceSettings(const {});
      expect(officeHoursProblem(s, {const ['office_end']: '09:30'}), isNotNull);
      expect(officeHoursProblem(s, {const ['office_end']: '12:00'}), contains('4 hours'));
      expect(officeHoursProblem(s, {const ['office_end']: '18:00'}), isNull);
      expect(lateDaysProblem(s, {const ['alert_after_late_days']: 2}), isNotNull);
      expect(lateDaysProblem(s, {const ['alert_after_late_days']: 3}), isNull);
      expect(daysOffProblem(s, {const ['weekly_off']: [0, 1, 2, 3, 4, 5, 6]}), isNotNull);
      expect(daysOffProblem(s, {const ['weekly_off']: [0, 6]}), isNull);
    });

    test('days off read Monday first', () {
      expect(daysOffWords([0, 6]), 'Saturday and Sunday');
      expect(daysOffWords([]), 'No day off');
      expect(ordinal(1), '1st');
      expect(ordinal(12), '12th');
      expect(ordinal(23), '23rd');
    });

    test('holidays: the words, ahead and passed, what stops an add', () {
      final today = DateTime.utc(2026, 10, 30);
      final list = [
        Holiday(day: DateTime.utc(2026, 10, 20), name: 'Dussehra'),
        Holiday(day: DateTime.utc(2026, 11, 8), name: 'Diwali'),
        Holiday(day: DateTime.utc(2027, 1, 26), name: 'Republic Day'),
      ];
      expect(holidayWords(DateTime.utc(2026, 11, 8), today), 'Sun 8 Nov');
      expect(holidayWords(DateTime.utc(2027, 1, 26), today), 'Tue 26 Jan 2027');
      expect(holidayWhen(DateTime.utc(2026, 10, 31), today), 'Tomorrow');
      expect(holidayWhen(DateTime.utc(2026, 11, 8), today), 'In 9 days');
      expect([for (final h in upcomingHolidays(list, today)) h.name], ['Diwali', 'Republic Day']);
      expect([for (final h in pastHolidays(list, today)) h.name], ['Dussehra']);
      expect(holidayProblem(DateTime.utc(2026, 11, 8), 'Diwali', list), 'That day is already on the list.');
      expect(holidayProblem(null, 'Holi', list), 'Pick the day.');
      expect(holidayProblem(DateTime.utc(2026, 11, 9), ' ', list), isNotNull);
      expect(holidayProblem(DateTime.utc(2026, 11, 9), 'Govardhan Puja', list), isNull);
      expect(holidayNote(DateTime.utc(2026, 11, 8), const [0]), contains('Sunday'));
      expect(holidayIso(DateTime.utc(2026, 1, 5)), '2026-01-05');
      expect(Holiday.tryFrom(const {'day': '2026-11-08', 'name': 'Diwali'})!.day, DateTime.utc(2026, 11, 8));
      expect(nextDate(1, 26, today), DateTime.utc(2027, 1, 26));
    });

    test('a clock time and its minutes', () {
      expect(clockMinutes('10:30'), 630);
      expect(clockMinutes('24:00'), isNull);
      expect(clockOf(630), '10:30');
    });
  });

  group('the two new limits (note 27)', () {
    test('they sit with the response times and read in working days', () {
      final items = salesGroups.expand((g) => g.items).toList();
      final quote = items.firstWhere((i) => i.title == 'A quote overdue');
      final check = items.firstWhere((i) => i.title == 'A technical check overdue');
      expect(quote.parts.single.path, ['sla', 'quote_late_minutes']);
      expect(check.parts.single.path, ['sla', 'check_late_minutes']);
      final s = SalesSettings(const {}, officeDayMinutes: 540);
      expect(quote.summary(s), 'Late after 1 working day');
      expect(check.summary(s), 'Late after 1 working day');
    });

    test('a limit saves the whole sla group, with its five limits', () {
      final s = SalesSettings(const {'sla': {'first_call_minutes': 20}});
      final patch = s.patch({const ['sla', 'quote_late_minutes']: 1080});
      expect(patch.keys, ['sla']);
      expect(patch['sla'], {
        'first_call_minutes': 20,
        'attempt_overdue_minutes': 120,
        'outcome_missing_minutes': 30,
        'quote_late_minutes': 1080,
        'check_late_minutes': 540,
      });
    });

    test('office minutes in words, and the choices a sheet offers', () {
      expect(officeMinutesWords(540), '1 working day');
      expect(officeMinutesWords(1080), '2 working days');
      expect(officeMinutesWords(240), '4 office hours');
      expect(officeMinutesWords(30), '30 office minutes');
      expect(officeMinutesWords(90), '1 h 30 min of office time');
      expect(officeMinutesWords(480, dayMinutes: 480), '1 working day');
      expect(officeMinuteChoices(540), [60, 120, 240, 540, 1080, 1620]);
    });
  });

  group('places', () {
    test('what stops a place from saving', () {
      const others = [Place(id: 'p1', kind: 'discom', name: 'Torrent Power office', lat: 27.2, lng: 78.0)];
      expect(placeProblem(const PlaceDraft(kind: 'discom', name: 'X', lat: 27.2, lng: 78.0)), isNotNull);
      expect(placeProblem(const PlaceDraft(kind: 'bank', name: 'SBI, Sanjay Place branch')), contains('pin'));
      expect(placeProblem(const PlaceDraft(kind: 'bank', name: 'SBI', lat: 27.2, lng: 78.0, radiusM: 20)), contains('radius'));
      expect(placeProblem(const PlaceDraft(kind: 'discom', name: 'torrent power office', lat: 27.2, lng: 78.0), others: others), contains('already called'));
      expect(placeProblem(const PlaceDraft(id: 'p1', kind: 'discom', name: 'Torrent Power office', lat: 27.2, lng: 78.0), others: others), isNull);
      expect(placeProblem(const PlaceDraft(kind: 'unknown', name: 'Store', lat: 27.2, lng: 78.0)), isNotNull);
    });

    test('the list by kind, and the places to suggest', () {
      final places = [
        Place.fromMap(const {'id': 'a', 'kind': 'bank', 'name': 'SBI', 'lat': 27.1, 'lng': 78.1, 'radius_m': 100, 'active': true}),
        Place.fromMap(const {'id': 'b', 'kind': 'discom', 'name': 'Torrent Power office', 'lat': '27.2', 'lng': '78.0', 'radius_m': 150, 'active': true}),
        Place.fromMap(const {'id': 'c', 'kind': 'bank', 'name': 'Axis', 'lat': 27.1, 'lng': 78.1, 'radius_m': 100, 'active': false}),
      ];
      final byKind = {for (final (k, l) in placesByKind(places)) k: [for (final p in l) p.name]};
      expect(byKind['bank'], ['SBI']);
      expect(byKind['discom'], ['Torrent Power office']);
      expect(places[1].lat, 27.2);
      final suggested = placeSuggestions(places, const OfficePin(lat: 27.19, lng: 78.0, radiusM: 120, name: 'Office, Sanjay Place'));
      expect([for (final d in suggested) d.name], ['Office, Sanjay Place', 'DVVNL office']);
      expect(suggested.first.radiusM, 120);
    });
  });

  group('the Drive test', () {
    test('the status answer, whatever its keys', () {
      expect(DriveStatus.fromResponse({'ready': true}).ready, isTrue);
      expect(DriveStatus.fromResponse({'configured': true, 'folder': 'Arka'}).folder, 'Arka');
      final missing = DriveStatus.fromResponse({'ready': false, 'missing': ['GOOGLE_REFRESH_TOKEN']});
      expect(missing.ready, isFalse);
      expect(missing.line, contains('The refresh token of developerstgreen@gmail.com'));
      expect(DriveStatus.fromResponse({'secrets': {'GOOGLE_CLIENT_ID': true, 'DRIVE_FOLDER_ID': false}}).missing, ['DRIVE_FOLDER_ID']);
      expect(DriveStatus.fromResponse(null).ready, isFalse);
    });

    test('the test answer gives its link', () {
      final at = DateTime.utc(2026, 10, 30);
      expect(DriveTest.fromResponse({'link': 'https://drive.google.com/file/d/x/view'}, at: at).hasLink, isTrue);
      expect(DriveTest.fromResponse({'file': {'webViewLink': 'https://drive.google.com/x', 'name': 'a.txt'}}, at: at).name, 'a.txt');
      expect(DriveTest.fromResponse({'ok': true}, at: at).hasLink, isFalse);
    });

    test('the error codes in plain words', () {
      expect(driveErrorWords({'error': 'not_allowed'}), contains('Settings'));
      expect(driveErrorWords({'error': 'invalid_grant'}), contains('refresh token'));
      expect(driveErrorWords('not_configured'), contains('docs/ACCOUNTS.md'));
      expect(driveErrorWords(null, status: 404), contains('not on the server'));
    });
  });

  group('the checklist field', () {
    final dvvnl = ProofField.fromMap({
      'key': 'dvvnl_file',
      'label': 'Papers in the DVVNL file',
      'type': 'checklist',
      'required': true,
      'locked': true,
      'items': [
        {'key': 'jcr', 'label': 'JCR', 'document_kind': 'jcr'},
        {'key': 'empanelment_letter', 'label': 'Empanelment letter', 'document_kind': null},
      ],
    });

    test('read and written as the contract keeps it: items with a label and an optional document kind', () {
      expect(dvvnl.items!.length, 2);
      expect(dvvnl.items!.first.documentKind, 'jcr');
      expect(dvvnl.items!.last.documentKind, isNull);
      final json = dvvnl.toJson();
      expect(json['type'], 'checklist');
      expect(json['items'], [
        {'key': 'jcr', 'label': 'JCR', 'document_kind': 'jcr'},
        {'key': 'empanelment_letter', 'label': 'Empanelment letter', 'document_kind': null},
      ]);
      expect(ProofField.fromMap(const {'key': 'a', 'label': 'A', 'type': 'text'}).toJson().containsKey('items'), isFalse);
    });

    test('its line, its checks, and a locked one keeps its items', () {
      expect(proofLine(dvvnl), 'Checklist of 2 items · every item ticked');
      expect(checklistProblem(const []), isNotNull);
      expect(checklistProblem(const [ChecklistItem(key: 'a', label: 'JCR'), ChecklistItem(key: 'b', label: 'jcr')]), contains('Two items'));
      expect(checklistProblem(const [ChecklistItem(key: 'a', label: 'JCR', documentKind: 'nothing')]), isNotNull);
      expect(checklistProblem(const [ChecklistItem(key: 'a', label: 'JCR', documentKind: 'jcr')]), isNull);
      final fewer = dvvnl.copyWith(items: [dvvnl.items!.first]);
      expect(proofFieldProblem(fewer, before: dvvnl), contains('items'));
      final renamed = dvvnl.copyWith(items: [dvvnl.items!.first.copyWith(label: 'Job completion report'), dvvnl.items!.last]);
      expect(proofFieldProblem(renamed, before: dvvnl), isNull);
    });

    test('a new item gets a key from its words; another kind drops the items', () {
      expect(checklistKeyFor('Feasibility letter', const []), 'feasibility_letter');
      expect(checklistKeyFor('JCR', const ['jcr']), 'jcr_2');
      expect(checklistKeyFor('12 photos', const []), 'item_12_photos');
      expect(dvvnl.withType('text').items, isNull);
      expect(const ProofField(key: 'x', label: 'X', type: 'photo').withType('checklist').items, isEmpty);
      expect(proofTypes, contains('checklist'));
      expect(documentKindWords('acknowledgement_letter'), 'Acknowledgement letter');
    });
  });

  group('roles', () {
    test('View everything on a role, in words', () {
      expect(viewAllMore(const {'view.all', 'attendance.view_all'}), '$viewAllWords.');
      expect(viewAllMore(const {'view.all', 'attendance.view_all', 'attendance.approve'}), contains('approving attendance'));
    });

    test('the CEO role keeps its locked rights; no other role is locked', () {
      const ceo = Role(id: 'r1', key: 'owner', name: 'CEO', rights: [], isSystem: true, position: 1);
      const founder = Role(id: 'r2', key: 'founder', name: 'Founder', rights: [], isSystem: false, position: 2);
      const every = RightInfo(key: 'jobs.all', area: 'jobs', position: 1, label: 'Every job', detail: '');
      const give = RightInfo(key: 'tasks.give', area: 'jobs', position: 8, label: 'Give tasks and plan trips', detail: '');
      expect(lockedOn(ceo, every), isTrue);
      expect(lockedOn(ceo, give), isFalse);
      expect(lockedOn(founder, every), isFalse);
      expect(roleLook('founder').$2, ArkaTileColor.gray);
    });
  });

  group('the core/ui polish', () {
    test('sub, caption and tiny use the board\'s letter spacing', () {
      expect(ArkaType.sub.letterSpacing, closeTo(13 * -0.006, 1e-9));
      expect(ArkaType.caption.letterSpacing, closeTo(13 * -0.006, 1e-9));
      expect(ArkaType.tiny.letterSpacing, closeTo(12 * -0.006, 1e-9));
    });

    test('the bare decoration has no line in any state', () {
      final d = arkaBareDecoration(hint: 'x');
      for (final b in [d.border, d.enabledBorder, d.focusedBorder, d.disabledBorder, d.errorBorder, d.focusedErrorBorder]) {
        expect(b, InputBorder.none);
      }
    });

    testWidgets('a focused field draws no outline; formatters keep what can be typed', (tester) async {
      final controller = TextEditingController();
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ArkaFieldText(controller: controller, autofocus: true, inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)]),
        ),
      ));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '98a37 0123456');
      expect(controller.text, '9837012345');
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.decoration!.focusedBorder, InputBorder.none);
    });

    testWidgets('a quick action without a tap is drawn disabled; with one, in the tint', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Row(children: [
            const Expanded(child: ArkaQuickAction(icon: ArkaIcons.directions, label: 'Maps')),
            Expanded(child: ArkaQuickAction(icon: ArkaIcons.call, label: 'Call', onTap: () {})),
          ]),
        ),
      ));
      // the icons are 3D pictures since 25 Nov (R34): a disabled square draws its picture gray and faint
      ArkaPicture picture(String name) => tester.widget<ArkaPicture>(find.byWidgetPredicate((w) => w is ArkaPicture && w.name == name));
      expect(picture('navigate').look, ArkaPictureLook.disabled);
      expect(tester.widget<Text>(find.text('Maps')).style?.color, ArkaColors.disabledText);
      expect(picture('phone').look, ArkaPictureLook.normal);
      expect(tester.widget<Text>(find.text('Call')).style?.color, ArkaColors.tint);
      await tester.tap(find.text('Maps'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a button keeps every word in a narrow room', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: Center(child: SizedBox(width: 120, child: ArkaButton('Set to where I am now', block: true, onPressed: _none)))),
      ));
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text('Set to where I am now'));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(text.maxLines, 1);
    });

    test('the three new icons', () {
      expect(ArkaIcons.office, isNotNull);
      expect(ArkaIcons.battery, isNotNull);
      expect(ArkaIcons.bellRing, isNotNull);
    });
  });
}

void _none() {}
