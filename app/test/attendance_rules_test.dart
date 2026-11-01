import 'package:flutter_test/flutter_test.dart';
import 'package:arka/modules/attendance/attendance_rules.dart';

// The same cases as the database tests (supabase/tests/run.mjs), so the phone and the server agree.
void main() {
  const rules = AttendanceRules();
  DateTime at(int h, int m, [int s = 0]) => DateTime(2026, 10, 30, h, m, s);
  int counted(DateTime t) => rules.countedLateMinutes(rules.actualLateMinutes(t));

  test('before 10:00 is on time', () => expect(counted(at(9, 4)), 0));

  test('up to 10:10 is on time, the grace minutes', () {
    expect(counted(at(10, 10)), 0);
    expect(counted(at(10, 10, 59)), 0);
  });

  test('10:11 counts 2 hours late', () => expect(counted(at(10, 11)), 120));

  test('10:18 is 18 minutes late and counts 2 hours', () {
    expect(rules.actualLateMinutes(at(10, 18)), 18);
    expect(counted(at(10, 18)), 120);
  });

  test('12:40 counts the real time, 2 h 40 m', () => expect(counted(at(12, 40)), 160));

  test('early leave counts the minutes to 7 pm', () {
    expect(rules.earlyMinutes(at(17, 32)), 88);
    expect(rules.earlyMinutes(at(18, 20)), 40);
    expect(rules.earlyMinutes(at(19, 0)), 0);
  });

  test('the numbers come from Settings', () {
    final s = AttendanceRules.fromSettings({'office_start': '09:30', 'grace_minutes': 15, 'late_counts_minutes': 60});
    expect(s.countedLateMinutes(s.actualLateMinutes(at(9, 45))), 0);
    expect(s.countedLateMinutes(s.actualLateMinutes(at(9, 46))), 60);
    expect(s.onTimeUntil, '9:45 am');
  });

  test('a weekly day off is not a working day', () {
    expect(rules.isWorkingWeekday(DateTime(2026, 11, 8)), isFalse); // Sunday
    expect(rules.isWorkingWeekday(DateTime(2026, 11, 9)), isTrue); // Monday
    expect(AttendanceRules.fromSettings({'weekly_off': [0, 6]}).isWorkingWeekday(DateTime(2026, 11, 7)), isFalse); // Saturday
  });

  test('the words on screen', () {
    expect(rules.officeHours, '10:00 am to 7:00 pm');
    expect(rules.onTimeUntil, '10:10 am');
  });
}
