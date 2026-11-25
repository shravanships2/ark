import 'package:arka/app/shell.dart';
import 'package:arka/modules/calls/calls_models.dart';
import 'package:arka/modules/calls/notify_policy.dart';
import 'package:arka/modules/calls/phone_calls.dart';
import 'package:arka/modules/home/home_attention.dart';
import 'package:arka/modules/my_day/my_day_models.dart';
import 'package:arka/modules/my_day/my_day_repository.dart';
import 'package:arka/modules/my_day/my_day_sections.dart';
import 'package:arka/modules/people/people_repository.dart';
import 'package:call_log/call_log.dart';
import 'package:flutter_test/flutter_test.dart';

// The calls-day rules with fixed values (docs/build-14.md, 4.2 and 5.3): matching numbers on the last ten
// digits, grouping redials, the talk line, the quiet notification policy, and My Day's tags and groups.

/// An instant given as office time (Asia/Kolkata), so the tests do not depend on the machine's zone.
DateTime ist(int month, int day, int hour, [int minute = 0, int second = 0]) =>
    DateTime.utc(2026, month, day, hour, minute, second).subtract(const Duration(hours: 5, minutes: 30));

PhoneCall call(String id, String number, DateTime at, {int seconds = 0, CallDirection dir = CallDirection.outgoing, String? sim}) =>
    PhoneCall(deviceId: id, number: number, direction: dir, startedAt: at, seconds: seconds, accountId: sim);

DayTask task(
  String id, {
  String kind = 'follow_up',
  String group = 'calls',
  String title = 'Follow-up',
  required DateTime due,
  String status = 'open',
  String? lead = 'L1',
  String? leadName = 'Rakesh Sharma',
  String? area,
  String? job,
  String? jobNo,
  String? customer,
  String? action,
  String? reason,
  String? coverFor,
  bool canOpen = true,
  bool paused = false,
  int? step,
  int? of,
  int tries = 0,
  String? refId,
  DateTime? doneAt,
}) =>
    DayTask(
      id: id,
      kind: kind,
      filterGroup: group,
      title: title,
      dueAt: due,
      status: status,
      leadId: lead,
      leadName: leadName,
      leadArea: area,
      jobId: job,
      jobNo: jobNo,
      customerName: customer,
      action: action,
      reason: reason,
      coverFor: coverFor,
      canOpen: canOpen,
      paused: paused,
      cadenceStep: step,
      cadenceOf: of,
      tries: tries,
      refId: refId,
      doneAt: doneAt,
      source: job != null ? 'job' : (lead != null ? 'lead' : null),
    );

void main() {
  final now = ist(10, 30, 9, 41);

  group('matching numbers on the last ten digits', () {
    test('one number however it is written; a short number matches nothing', () {
      expect(phoneKey('+91 98370 10015'), '9837010015');
      expect(phoneKey('098370-10015'), '9837010015');
      expect(phoneKey('9837010015'), '9837010015');
      expect(phoneKey('12345'), isNull);
      expect(phoneKey(null), isNull);
    });

    test('the book keeps the lead when a number has a lead and a customer', () {
      final book = phoneBook(const [
        LeadPhone(phone: '9837010015', name: 'Anil Bansal', jobId: 'j1', line: 'Job STG-2026-041'),
        LeadPhone(phone: '+919837010015', name: 'Anil Bansal', leadId: 'L9', line: 'Quote sent · with Aryan'),
        LeadPhone(phone: '9837099999', name: 'Ritu Agrawal', leadId: 'L2'),
      ]);
      expect(book.length, 2);
      expect(book['9837010015']!.leadId, 'L9');
      expect(book['9837010015']!.route, '/leads/L9');
      expect(const LeadPhone(phone: '1', name: 'x', jobId: 'j1').route, '/jobs/j1');
    });

    test('only leads\' and customers\' numbers leave the phone, on the office SIM, ended after the last look', () {
      final book = phoneBook(const [LeadPhone(phone: '9837010015', name: 'Rakesh', leadId: 'L1')]);
      final log = [
        call('1', '+91 98370 10015', ist(10, 30, 9, 0), seconds: 40, sim: 'jio'),
        call('2', '9999988888', ist(10, 30, 9, 5), seconds: 300, sim: 'jio'), // not a lead: stays on the phone
        call('3', '09837010015', ist(10, 30, 9, 10), seconds: 60, sim: 'airtel'), // the other SIM
        call('4', '9837010015', ist(10, 30, 7, 0), seconds: 30, sim: 'jio'), // before the last look
        call('5', '9837010015', ist(10, 30, 9, 20), sim: null), // a phone that does not say its SIM
      ];
      final all = matchCalls(log, book, endedAfter: ist(10, 30, 8, 0));
      expect(all.map((c) => c.deviceId), ['1', '3', '5']);
      final office = matchCalls(log, book, officeSim: 'jio', endedAfter: ist(10, 30, 8, 0));
      expect(office.map((c) => c.deviceId), ['1', '5']);
    });

    test('a long call that started before the last look and ended after it is still sent', () {
      final book = phoneBook(const [LeadPhone(phone: '9837010015', name: 'Rakesh', leadId: 'L1')]);
      final c = call('1', '9837010015', ist(10, 30, 8, 50), seconds: 900);
      expect(matchCalls([c], book, endedAfter: ist(10, 30, 9, 0)).length, 1);
    });

    test('the call placed from Arka is the first outgoing one to the number after the dialer opened', () {
      final dialled = ist(10, 30, 9, 30);
      final log = [
        call('a', '9837010015', ist(10, 30, 9, 10), seconds: 50), // earlier
        call('b', '9837010015', ist(10, 30, 9, 31), dir: CallDirection.incoming, seconds: 20), // incoming
        call('c', '+91 98370 10015', ist(10, 30, 9, 32), seconds: 0),
        call('d', '9837010015', ist(10, 30, 9, 35), seconds: 240),
      ];
      expect(dialledCall(log, phone: '98370 10015', dialledAt: dialled)?.deviceId, 'c');
      expect(dialledCall(log, phone: '9000000000', dialledAt: dialled), isNull);
    });

    test('what calls_sync takes: ten digits, the direction word, the time in UTC', () {
      final c = call('42', '+91 98370 10015', ist(10, 30, 9, 30), seconds: 75, sim: 'jio');
      final m = c.toSync(fromArka: true, leadId: 'L1', taskId: 'T1');
      expect(m['device_id'], '42');
      expect(m['phone'], '9837010015');
      expect(m['direction'], 'outgoing');
      expect(m['started_at'], '2026-10-30T04:00:00.000Z');
      expect(m['seconds'], 75);
      expect(m['sim'], 'jio');
      expect(m['from_arka'], isTrue);
      expect(m['lead_id'], 'L1');
      expect(m['task_id'], 'T1');
    });

    test('a call log entry becomes a call; voicemail, blocked and entries without a number do not', () {
      final at = ist(10, 30, 9, 0).millisecondsSinceEpoch;
      final out = phoneCallOf(CallLogEntry(id: '7', number: '9837010015', callType: CallType.wifiOutgoing, duration: 61, timestamp: at, simDisplayName: 'Jio', phoneAccountId: 'a1'));
      expect(out?.direction, CallDirection.outgoing);
      expect(out?.seconds, 61);
      expect(out?.startedAt, ist(10, 30, 9, 0));
      expect(out?.sim, 'Jio');
      expect(phoneCallOf(CallLogEntry(id: '8', number: '9837010015', callType: CallType.incoming, duration: 20, timestamp: at))?.direction, CallDirection.incoming);
      expect(phoneCallOf(CallLogEntry(id: '9', number: '9837010015', callType: CallType.rejected, timestamp: at))?.direction, CallDirection.rejected);
      expect(phoneCallOf(CallLogEntry(id: '10', number: '9837010015', callType: CallType.blocked, timestamp: at)), isNull);
      expect(phoneCallOf(CallLogEntry(id: '11', number: '9837010015', callType: CallType.voiceMail, timestamp: at)), isNull);
      expect(phoneCallOf(CallLogEntry(id: '12', callType: CallType.outgoing, timestamp: at)), isNull);
    });
  });

  group('grouping redials', () {
    test('a redial within the redial time joins the conversation; its talk time adds up', () {
      final talks = groupRedials([
        call('1', '9837010015', ist(10, 30, 9, 0)),
        call('2', '9837010015', ist(10, 30, 9, 5), seconds: 240),
      ]);
      expect(talks.length, 1);
      expect(talks.first.first.deviceId, '1');
      expect(talks.first.seconds, 240);
      expect(talks.first.answered, isTrue);
    });

    test('the redial time counts from the end of the call before', () {
      final talks = groupRedials([
        call('1', '9837010015', ist(10, 30, 9, 0), seconds: 600), // ends 9:10
        call('2', '9837010015', ist(10, 30, 9, 24)), // 14 minutes after the end
        call('3', '9837010015', ist(10, 30, 9, 45)), // 21 minutes after the one before
      ]);
      expect(talks.map((t) => t.calls.map((c) => c.deviceId).join()), ['12', '3']);
    });

    test('another number, a missed call from the customer and a shorter redial time stay apart', () {
      final calls = [
        call('1', '9837010015', ist(10, 30, 9, 0)),
        call('2', '9837099999', ist(10, 30, 9, 2)),
        call('3', '9837010015', ist(10, 30, 9, 4), dir: CallDirection.missed),
        call('4', '9837010015', ist(10, 30, 9, 12), seconds: 30),
      ];
      expect(groupRedials(calls).map((t) => t.calls.map((c) => c.deviceId).join()), ['14', '2', '3']);
      expect(groupRedials(calls, redial: const Duration(minutes: 5)).map((t) => t.calls.map((c) => c.deviceId).join()), ['1', '2', '3', '4']);
    });
  });

  group('which calls need an outcome', () {
    test('answered at or above the talk line is a call to log; the rest are tries or missed', () {
      expect(callStatus(call('1', '9837010015', now)), 'try');
      expect(callStatus(call('2', '9837010015', now, seconds: 19)), 'try');
      expect(callStatus(call('3', '9837010015', now, seconds: 20)), 'to_log');
      expect(callStatus(call('4', '9837010015', now, seconds: 45, dir: CallDirection.incoming)), 'to_log');
      expect(callStatus(call('5', '9837010015', now, seconds: 10, dir: CallDirection.incoming)), 'try');
      expect(callStatus(call('6', '9837010015', now, dir: CallDirection.missed)), 'missed');
      expect(callStatus(call('7', '9837010015', now, dir: CallDirection.rejected)), 'missed');
      expect(callStatus(call('8', '9837010015', now, seconds: 25), minTalkSeconds: 30), 'try');
    });

    test('a conversation needs its outcome when one of its calls reaches the talk line', () {
      expect(needsOutcome(Conversation([call('1', 'x9837010015', now), call('2', '9837010015', now, seconds: 25)])), isTrue);
      // two short calls do not add up to a conversation: each counts as a try
      expect(needsOutcome(Conversation([call('1', '9837010015', now, seconds: 12), call('2', '9837010015', now, seconds: 15)])), isFalse);
    });

    test('the rules come from Settings, with the defaults when missing', () {
      final r = CallRules.fromSettings({
        'calls': {'min_talk_seconds': 30, 'redial_minutes': 10},
      });
      expect(r.minTalkSeconds, 30);
      expect(r.redial, const Duration(minutes: 10));
      expect(CallRules.fromSettings(null).minTalkSeconds, 20);
      expect(CallRules.fromSettings({'calls': {'min_talk_seconds': 'x'}}).redialMinutes, 15);
    });

    test('what calls_sync answers, and which saved calls wait for their outcome', () {
      final saved = syncedCalls({
        'calls': [
          {'device_id': '1', 'call_id': 'c1', 'lead_id': 'L1', 'lead_name': 'Ritu Agrawal', 'status': 'to_log', 'seconds': 360, 'direction': 'outgoing', 'started_at': '2026-10-30T04:00:00Z'},
          {'device_id': '2', 'call_id': 'c2', 'lead_id': 'L1', 'status': 'grouped', 'seconds': 45, 'direction': 'outgoing'},
          {'device_id': '3', 'call_id': 'c3', 'lead_id': 'L1', 'status': 'grouped', 'seconds': 5, 'direction': 'outgoing'},
          {'device_id': '4', 'call_id': 'c4', 'lead_id': 'L2', 'status': 'try', 'seconds': 0, 'direction': 'outgoing'},
          {'device_id': '5', 'call_id': 'c5', 'lead_id': 'L2', 'status': 'missed', 'seconds': 0, 'direction': 'missed'},
        ],
      });
      expect(saved.length, 5);
      expect(saved.first.leadName, 'Ritu Agrawal');
      expect(saved.first.startedAt, DateTime.utc(2026, 10, 30, 4));
      const rules = CallRules();
      expect([for (final s in saved) s.waitsForOutcome(rules)], [true, true, false, false, false]);
      expect(syncedCalls(null), isEmpty);
    });

    test('the words of a call to log and of the notice', () {
      expect(talkTime(45), '45 s');
      expect(talkTime(110), '2 min');
      expect(talkTime(360), '6 min');
      expect(callsToLogWords(1), '1 call to log');
      expect(callsToLogWords(2), '2 calls to log');
      final c = CallToLog.fromMap({
        'call_id': 'c1',
        'lead_id': 'L1',
        'lead_name': 'Ritu Agrawal',
        'phone': '9837010015',
        'direction': 'outgoing',
        'started_at': ist(10, 30, 9, 36).toIso8601String(),
        'seconds': 360,
        'calls': 1,
      });
      expect(callTitle(c), 'Ritu Agrawal · 6 min');
      expect(callLine(c, now), '9:36 am · you called');
      expect(c.route, '/leads/L1?call=c1');
      final back = CallToLog(callId: 'c2', leadId: 'L2', leadName: 'Sandeep Yadav', phone: '1', startedAt: ist(10, 29, 17, 30), direction: CallDirection.incoming, seconds: 124, calls: 2);
      expect(callLine(back, now), 'yesterday, 5:30 pm · called you, 2 calls');
      expect(callsToLogLine([c, back]), 'Ritu Agrawal, 6 min · Sandeep Yadav, 2 min');
      expect(callsToLogLine([c, c, c, back]), 'Ritu Agrawal, 6 min · Ritu Agrawal, 6 min · Ritu Agrawal, 6 min · 1 more');
      expect(outcomeNoticeTitle('Ritu Agrawal', 360), 'Ritu Agrawal, 6 min');
      expect(outcomeNoticeBody, 'What happened? One tap opens the outcome sheet.');
    });
  });

  group('the quiet notification policy', () {
    test('only four kinds ring; the caller card is silent; the rest wait in My Day', () {
      for (final k in ['new_lead', 'missed_call', visitSoonKind, callOutcomeKind]) {
        expect(noticeLevel(k), NoticeLevel.ring, reason: k);
      }
      expect(noticeLevel(callerKind), NoticeLevel.silent);
      for (final k in ['reminder', 'enquiry', 'covering', 'task', 'lead_moved', 'help_answer', 'visit_moved', 'won', 'task_helper']) {
        expect(noticeLevel(k), NoticeLevel.none, reason: k);
      }
    });

    test('Build 16: time to leave, a quote request and Call on the tablet ring too', () {
      for (final k in ['time_to_leave', 'quote_request', 'dial']) {
        expect(noticeLevel(k), NoticeLevel.ring, reason: k);
      }
    });

    test('a database notification rings only when it is new; an old one waits in My Day', () {
      expect(ringsNow('new_lead', now.subtract(const Duration(minutes: 2)), now), isTrue);
      expect(ringsNow('missed_call', now.subtract(const Duration(minutes: 40)), now), isFalse);
      expect(ringsNow('covering', now, now), isFalse);
      expect(ringsNow('new_lead', null, now), isTrue);
    });

    test('a notification opens what it is about', () {
      expect(routeForNotice(refTable: 'leads', refId: 'L1'), '/leads/L1');
      expect(routeForNotice(refTable: 'jobs', refId: 'J1'), '/jobs/J1');
      expect(routeForNotice(refTable: 'help_requests', refId: 'H1'), '/my-day/help/H1');
      expect(routeForNotice(refTable: 'site_checks', refId: 'S1'), '/my-day/site-check/S1');
      expect(routeForNotice(refTable: 'tasks', refId: 'T1', leadId: 'L2'), '/leads/L2');
      expect(routeForNotice(refTable: 'call_records', refId: 'C1', jobId: 'J2'), '/jobs/J2');
      expect(routeForNotice(refTable: 'tasks', refId: 'T1'), '/my-day');
    });

    test('a visit in 30 minutes: one reminder per visit to come, saying the call before it', () {
      final day = [
        task('v1', kind: 'visit', group: 'visits', title: 'Site survey, Rakesh Sharma', due: ist(10, 30, 10, 30), area: 'Kamla Nagar'),
        task('c1', kind: 'call_before_visit', title: 'Call before you leave', due: ist(10, 30, 10, 0)),
        task('v2', kind: 'visit', group: 'visits', title: 'Site survey, Meena Saxena', due: ist(10, 30, 10, 0), lead: 'L2', leadName: 'Meena Saxena'),
        task('v3', kind: 'visit', group: 'visits', title: 'Site survey, done', due: ist(10, 30, 16, 0), status: 'done', lead: 'L3'),
        task('c2', kind: 'call_before_visit', title: 'Call before you leave', due: ist(10, 30, 15, 0), lead: 'L4', leadName: 'Sanjay Mittal', area: 'Shahganj'),
        task('s1', kind: 'site_check', group: 'visits', title: 'Technical check, Anil Bansal', due: ist(10, 31, 11, 0), lead: 'L5', leadName: 'Anil Bansal', refId: 'chk1'),
        task('v4', kind: 'visit', group: 'visits', title: 'Site survey, next week', due: ist(11, 6, 11, 0), lead: 'L6'),
      ];
      final r = visitReminders(day, now);
      expect(r.map((x) => x.title), ['Visit in 30 min: Rakesh Sharma', 'Visit soon: Sanjay Mittal', 'Visit in 30 min: Anil Bansal']);
      expect(r.first.at, ist(10, 30, 10, 0));
      expect(r.first.body, '10:30 am · Kamla Nagar · call before you leave');
      expect(r.first.route, '/leads/L1');
      expect(r[1].at, ist(10, 30, 15, 0));
      expect(r[2].route, '/my-day/site-check/chk1');
      // the same task keeps its id, in the visit range; the payload changes with the time
      expect(visitReminders(day, now).first.id, r.first.id);
      expect(isVisitNoticeId(r.first.id), isTrue);
      expect(isVisitNoticeId(callNoticeId('c1')), isFalse);
      expect(r.first.payload.startsWith('/leads/L1|'), isTrue);
    });
  });

  group('My Day: tags, titles and groups', () {
    test('a Build 14 my_day row is read with its new columns; a Build 13 row gets the defaults', () {
      final t = DayTask.fromMap({
        'task_id': 't1',
        'kind': 'follow_up',
        'filter_group': 'calls',
        'title': 'Follow-up, Neeraj Goyal',
        'due_at': '2026-10-30T05:30:00+00:00',
        'status': 'open',
        'lead_id': 'L8',
        'lead_name': 'Neeraj Goyal',
        'action': 'call',
        'attempt': 2,
        'cadence': 'proposal',
        'cadence_step': 2,
        'cadence_of': 4,
        'tries': 1,
        'cover_for': 'gaurav',
        'can_open': true,
        'source': 'lead',
      });
      expect(t.doing, 'call');
      expect(t.cadenceStep, 2);
      expect(t.cadenceOf, 4);
      expect(t.tries, 1);
      expect(t.coverFor, 'gaurav');
      expect(t.isJob, isFalse);
      final old = DayTask.fromMap({
        'task_id': 't2',
        'kind': 'job_step',
        'filter_group': 'other',
        'title': 'Register on PM Surya Ghar',
        'due_at': '2026-10-30T05:30:00+00:00',
        'job_id': 'j1',
      });
      expect(old.canOpen, isTrue);
      expect(old.tries, 0);
      expect(old.isJob, isTrue);
      expect(old.doing, 'other');
      expect(actionOfKind('call_before_visit'), 'call');
      expect(actionOfKind('meeting'), 'office_meeting');
      expect(actionOfKind('assign_visit'), 'site_visit');
    });

    test('each task says whether it comes from a lead or a job (note 12)', () {
      expect(sourceTag(task('a', due: now)), 'Lead · Rakesh Sharma');
      expect(sourceTag(task('b', due: now, lead: null, leadName: null, job: 'j1', jobNo: 'STG-2026-041')), 'Job · STG-2026-041');
      expect(sourceTag(task('c', due: now, lead: null, leadName: null, job: 'j1'), jobNo: 'STG-2026-041'), 'Job · STG-2026-041');
      expect(sourceTag(task('d', due: now, lead: null, leadName: null, job: 'j1', customer: 'Anil Bansal')), 'Job · Anil Bansal');
      expect(sourceTag(task('e', due: now, lead: null, leadName: null)), isNull);
    });

    test('the title leaves out what the tag says', () {
      String title(String t, {String? name = 'Rakesh Sharma', String kind = 'follow_up', String? job, String? jobNo}) =>
          rowTitle(task('x', due: now, title: t, leadName: name, kind: kind, lead: job == null ? 'L1' : null, job: job, jobNo: jobNo));
      expect(title('Site survey, Rakesh Sharma'), 'Site survey');
      expect(title('Quote for Rakesh Sharma'), 'Quote');
      expect(title('Call back Rakesh Sharma'), 'Call back');
      expect(title('the quote for Rakesh Sharma'), 'The quote');
      expect(title('Visit: Rakesh Sharma, Kamla Nagar'), 'Visit, Kamla Nagar');
      expect(title("Rakesh Sharma's documents"), 'Documents');
      expect(title('Call before you leave'), 'Call before you leave');
      expect(title('Re-quote: R-118 expired on 15 Nov'), 'Re-quote: R-118 expired on 15 Nov');
      expect(title('Rakesh Sharma', kind: 'other'), 'Task');
      expect(title('Ramesh Kushwaha follow-up', name: 'Ram'), 'Ramesh Kushwaha follow-up');
      expect(title('Register on PM Surya Ghar: STG_2026_045, Kavita Rawat', name: null, kind: 'job_step', job: 'j1', jobNo: 'STG_2026_045'),
          'Register on PM Surya Ghar, Kavita Rawat');
    });

    test('the details: the stage, the area, the cadence step, the tries and the reason, once each', () {
      final t = task('x', due: now, title: 'Follow-up, Rakesh Sharma', area: 'Kamla Nagar', action: 'call', step: 4, of: 6, tries: 2, reason: 'after the quote');
      expect(rowDetails(t), ['Kamla Nagar', 'call 4 of 6', '2 tries, no answer', 'after the quote']);
      expect(rowDetails(task('y', due: now, title: 'Visit, Kamla Nagar', area: 'Kamla Nagar', reason: 'Kamla Nagar')), isEmpty);
      final step = task('z', kind: 'job_step', group: 'other', title: 'Register on PM Surya Ghar', due: now, lead: null, leadName: null, job: 'j1');
      expect(rowDetails(step, area: 'Sikandra', stage: '2 Registration'), ['2 Registration', 'Sikandra']);
      expect(attemptWords(task('w', due: now, action: 'whatsapp', step: 1, of: 3)), 'message 1 of 3');
      expect(attemptWords(task('v', due: now, step: 1)), isNull);
    });

    test('covered tasks: one group per person, counted in what is left today', () {
      final day = [
        task('a', due: ist(10, 30, 11, 0)),
        task('b', due: ist(10, 30, 9, 0), coverFor: 'gaurav'),
        task('c', due: ist(10, 30, 12, 0), coverFor: 'gaurav'),
        task('d', due: ist(10, 30, 13, 0), coverFor: 'akansha'),
        task('e', kind: 'help_request', due: ist(10, 30, 9, 0), coverFor: 'gaurav', refId: 'h1'),
      ];
      final groups = groupDay(day, now);
      expect(groups.map((g) => '${g.section.name}:${g.coverFor ?? ''}:${g.tasks.map((t) => t.id).join()}'),
          ['help::e', 'later::a', 'covering:gaurav:bc', 'covering:akansha:d']);
      const names = {'gaurav': 'Gaurav'};
      expect(groupLabel(groups[2], names: names), 'Covering for Gaurav today');
      expect(groupLabel(groups[3], names: names), 'Covering today');
      expect(countDay(day, now).toDo, 5);
    });

    test('on the boards Now and Later today are one Today group, in time order', () {
      final day = [
        task('late', due: ist(10, 30, 9, 0)),
        task('soon', due: ist(10, 30, 10, 0)),
        task('noon', due: ist(10, 30, 12, 0)),
        task('tomorrow', due: ist(10, 31, 11, 0)),
      ];
      final groups = boardGroups(groupDay(day, now));
      expect(groups.map((g) => '${groupLabel(g)}:${g.tasks.map((t) => t.id).join(',')}'), ['Late:late', 'Today:soon,noon', 'Tomorrow:tomorrow']);
      expect(groupLabel(const DayGroup(DaySection.trying, []), helper: 'Anjali'), 'Anjali is trying');
    });

    test('a job task the watcher cannot open is one line and opens nothing', () {
      final t = task('j', kind: 'job_step', group: 'other', title: 'Register on PM Surya Ghar: STG-2026-041, Anil Bansal', due: now,
          lead: null, leadName: null, job: 'j1', jobNo: 'STG-2026-041', canOpen: false);
      expect(routeFor(t), isNull);
      expect(oneLine(t, ownerName: 'Akansha'), 'Register on PM Surya Ghar, Anil Bansal · Akansha · Job · STG-2026-041');
      expect(routeFor(task('k', kind: 'job_step', group: 'other', due: now, lead: null, leadName: null, job: 'j1')), '/jobs/j1');
    });

    test('the call button: a call to make on a lead, not paused, not a visit', () {
      expect(offersCall(task('a', due: now, action: 'call')), isTrue);
      expect(offersCall(task('b', kind: 'call_back', due: now)), isTrue);
      expect(offersCall(task('c', kind: 'visit', group: 'visits', due: now)), isFalse);
      expect(offersCall(task('d', due: now, paused: true)), isFalse);
      expect(offersCall(task('e', due: now, status: 'done')), isFalse);
      expect(offersCall(task('f', due: now, lead: null)), isFalse);
    });

    test('the day in words: visits first, then calls, quotes and collections', () {
      expect(breakdownWords([('calls', 4), ('money', 1), ('visits', 3), ('quotes', 2), ('other', 0)]), ['3 visits', '4 calls', '2 quotes', '1 collection']);
    });

    test('who a watcher may open: everyone who works leads, but themselves', () {
      const roles = [
        Role(id: 'r-sales', key: 'sales_exec', name: 'Sales executive', rights: ['leads.assigned'], isSystem: true, position: 4),
        Role(id: 'r-tele', key: 'telecaller', name: 'Telecaller', rights: ['leads.new'], isSystem: false, position: 3),
        Role(id: 'r-doc', key: 'doc', name: 'Document coordinator', rights: ['jobs.all'], isSystem: false, position: 5),
      ];
      const people = [
        Person(id: 'anjali', name: 'Anjali', phone: '1', roles: ['Telecaller'], roleIds: ['r-tele'], tracked: true, active: true, hasLogin: true),
        Person(id: 'gaurav', name: 'Gaurav', phone: '2', roles: ['Sales executive'], roleIds: ['r-sales'], tracked: true, active: true, hasLogin: true),
        Person(id: 'aryan', name: 'Aryan', phone: '3', roles: ['Sales executive'], roleIds: ['r-sales'], tracked: true, active: true, hasLogin: true),
        Person(id: 'akansha', name: 'Akansha', phone: '4', roles: ['Document coordinator'], roleIds: ['r-doc'], tracked: true, active: true, hasLogin: true),
        Person(id: 'old', name: 'Old', phone: '5', roles: ['Sales executive'], roleIds: ['r-sales'], tracked: true, active: false, hasLogin: false),
      ];
      expect(teamToWatch(people, roles, me: 'anjali').map((m) => m.name), ['Aryan', 'Gaurav']);
      expect(watchesTeamTasks({'tasks.watch'}), isTrue);
      expect(watchesTeamTasks({'leads.watch'}), isFalse);
      expect(watchesTeamTasks({'leads.all'}), isTrue);
    });
  });

  group('Needs attention on Home', () {
    final rows = [
      AttentionRow.fromMap({'kind': 'first_call_late', 'lead_name': 'Komal Sinha', 'late_minutes': 25}),
      AttentionRow.fromMap({'kind': 'first_call_late', 'lead_name': 'Vikas Jain', 'late_minutes': 125}),
      AttentionRow.fromMap({'kind': 'quote_late', 'lead_name': 'Arvind Singhal', 'late_minutes': 3000}),
      AttentionRow.fromMap({'kind': 'unlogged_calls', 'owner_name': 'Gaurav', 'detail': {'count': 3}}),
      AttentionRow.fromMap({'kind': 'unlogged_calls', 'owner_name': 'Aryan', 'detail': 2}),
    ];

    test('by kind, in order, with the counts and the words', () {
      final groups = attentionGroups(rows);
      expect(groups.map((g) => attentionTitle(g.$1, g.$2)), ['2 first calls late', '1 quote late', '5 calls not logged today']);
      expect(attentionLine(groups.first.$3), 'Vikas Jain, Komal Sinha · up to 2 hours late');
      expect(attentionLine(groups[1].$3), 'Arvind Singhal · 2 days late');
      expect(attentionLine(groups[2].$3), 'Gaurav, Aryan');
      expect(attentionTotal(rows), 8);
      expect(lateWords(0), '1 min');
      expect(lateWords(59), '59 min');
      expect(lateWords(60), '1 hour');
      expect(lateWords(60 * 30), '1 day');
    });
  });

  group('the shell', () {
    test('Calls on this phone belongs to More, the calls to log to My Day', () {
      expect(AppShell.tabFor('/calls/setup'), 4);
      expect(AppShell.tabFor('/calls/to-log'), 1);
      expect(AppShell.tabFor('/my-day/of/aryan'), 1);
      expect(AppShell.tabFor('/leads/abc'), 2);
      expect(AppShell.tabFor('/somewhere'), 0);
    });
  });
}
