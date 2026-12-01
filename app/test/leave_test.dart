import 'package:arka/modules/attendance/leave.dart';
import 'package:flutter_test/flutter_test.dart';

// Build 20 (docs/attendance-leave-and-live.md, section 1; request R89): leave in the app. The rules are the database's;
// these are the words: the days of a leave, the On leave tag wherever a person is picked, the line on More.

// Friday 30 Oct 2026, 9:41 am in Agra
final DateTime _now = DateTime.utc(2026, 10, 30, 4, 11);

Leave _leave(String from, String to, {String part = 'full', String status = 'approved', String staff = 'pankaj', String reason = 'sick'}) =>
    Leave.fromMap({'id': 'l-$from', 'staff_id': staff, 'from_day': from, 'to_day': to, 'part': part, 'reason': reason, 'status': status});

LeaveAhead _ahead(String from, String to, {String part = 'full', String staff = 'pankaj'}) =>
    LeaveAhead.fromMap({'staff_id': staff, 'from_day': from, 'to_day': to, 'part': part});

void main() {
  group('a leave in words', () {
    test('the days, the half, why', () {
      expect(_leave('2026-11-02', '2026-11-03', reason: 'family').words, 'Mon 2 Nov to Tue 3 Nov · Family');
      expect(_leave('2026-11-02', '2026-11-02', part: 'first_half').dayWords, 'Mon 2 Nov, first half');
      expect(_leave('2026-11-02', '2026-11-02', part: 'second_half', reason: 'out_of_town').words, 'Mon 2 Nov, second half · Out of town');
      expect(_leave('2026-11-02', '2026-11-04').days, 3);
    });

    test('which days it covers', () {
      final l = _leave('2026-11-02', '2026-11-03');
      expect(l.covers(DateTime.utc(2026, 11, 2)), isTrue);
      expect(l.covers(DateTime(2026, 11, 3)), isTrue);
      expect(l.covers(DateTime.utc(2026, 11, 4)), isFalse);
      expect(l.pending, isFalse);
      expect(_leave('2026-11-02', '2026-11-03', status: 'pending').pending, isTrue);
    });
  });

  group('On leave wherever a person is picked', () {
    test('today, until a weekday, a day to come, nothing', () {
      expect(onLeaveWords([_ahead('2026-10-30', '2026-10-30')], 'pankaj', _now), 'On leave today');
      expect(onLeaveWords([_ahead('2026-10-29', '2026-11-03')], 'pankaj', _now), 'On leave until Tue');
      expect(onLeaveWords([_ahead('2026-10-29', '2026-11-20')], 'pankaj', _now), 'On leave until Fri 20 Nov');
      expect(onLeaveWords([_ahead('2026-11-02', '2026-11-02', part: 'first_half')], 'pankaj', _now), 'On leave Mon 2 Nov, first half');
      expect(onLeaveWords([_ahead('2026-10-30', '2026-10-30')], 'aryan', _now), isNull);
      expect(onLeaveWords([_ahead('2026-10-20', '2026-10-29')], 'pankaj', _now), isNull);
    });

    test('the nearest leave is the one named', () {
      final ahead = [_ahead('2026-11-16', '2026-11-17'), _ahead('2026-11-02', '2026-11-02')];
      expect(onLeaveWords(ahead, 'pankaj', _now), 'On leave Mon 2 Nov');
    });

    test('on leave today, or on a given day', () {
      final ahead = [_ahead('2026-10-30', '2026-10-31')];
      expect(onLeaveToday(ahead, 'pankaj', _now), isTrue);
      expect(onLeaveToday(ahead, 'gaurav', _now), isFalse);
      expect(onLeaveOn(ahead, 'pankaj', DateTime(2026, 10, 31)), isTrue);
      expect(onLeaveOn(ahead, 'pankaj', DateTime(2026, 11, 2)), isFalse);
    });
  });

  group('Leave on More', () {
    test('on leave, waiting, to come, or ask', () {
      expect(myLeaveLine([_leave('2026-10-30', '2026-10-30')], _now), 'On leave today');
      expect(myLeaveLine([_leave('2026-10-29', '2026-11-03')], _now), 'On leave until Tue');
      expect(myLeaveLine([_leave('2026-11-02', '2026-11-03', status: 'pending')], _now), 'Waiting: Mon 2 Nov to Tue 3 Nov');
      expect(myLeaveLine([_leave('2026-11-09', '2026-11-09')], _now), 'On leave Mon 9 Nov');
      expect(myLeaveLine(const [], _now), 'Ask for leave');
    });
  });

  test('the database\'s codes in plain words', () {
    expect(LeaveRepository.explain(Exception('leave_overlaps')), 'There is a leave on those days already.');
    expect(LeaveRepository.explain(Exception('leave_too_long')), startsWith('That is longer than one request allows'));
    expect(LeaveRepository.explain(Exception('half_one_day')), 'A half day is for one day.');
    expect(LeaveRepository.explain(Exception('date_in_past')), 'A leave starts today or later.');
    expect(LeaveRepository.explain(Exception('something else')), startsWith('That did not go through'));
  });
}
