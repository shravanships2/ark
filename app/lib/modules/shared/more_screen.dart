import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/attendance_requests.dart';
import '../my_day/my_day_time.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';

/// Profile (the More tab), as the Profile board draws it: the person with their photo, name, role
/// and phone; the month's numbers; then the work pages that have no tab (Customers, Outside work, and
/// Attendance for those who approve it or see everyone's); then Settings: the password, People for those who
/// manage people, watch the sales team or see everything, Roles and Settings, the calls on this phone
/// (Android), where the location goes, and Log out. View everything (the Founder) opens People and Roles and
/// Settings to read. The build number at the bottom.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key, this.android});

  /// Whether this is the Android phone (the calls setup is there only); null asks the platform.
  final bool? android;

  static String _build() => Env.build.isEmpty ? 'Arka' : 'Arka, build ${Env.build}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final me = ref.watch(meProvider).valueOrNull;
    final person = ref.watch(myPersonProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final month = ref.watch(monthProvider).valueOrNull;
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    final name = me?.name ?? '';
    final tracked = me?.tracked ?? true;
    final roleLine = person == null
        ? null
        : [if (person.roles.isNotEmpty) person.roles.join(', '), if (person.phone != null) person.phone!].join(' · ');
    final monthName = DateFormat('MMMM').format(OfficeTime.wall(now));
    final seesAll = rights.contains('view.all');
    // People and roles, watching the sales team (the person rights of Build 14), or View everything (read only)
    final seesPeople = rights.contains('people.manage') || rights.contains('tasks.watch') || rights.contains('leads.watch') || seesAll;
    final onAndroid = android ?? (!kIsWeb && Platform.isAndroid);
    final wide = ArkaFrame.isWide(context);
    void open(String phonePath, String widePath) => wide ? context.go(widePath) : context.push(phonePath);

    // attendance: those who approve it, with what waits for them, and those who see everyone's
    final approves = rights.contains('attendance.approve');
    final seesAttendance = approves || rights.contains('attendance.view_all');
    final waiting = approves ? ref.watch(attendanceRequestsProvider).valueOrNull?.waiting : null;
    final forMe = waiting == null ? null : waitingFor(waiting, meId: me?.id, rights: rights);
    final attendanceLine = forMe == null || forMe == 0
        ? 'Today\'s check-ins and the requests'
        : (forMe == 1 ? '1 request waiting for you' : '$forMe requests waiting for you');

    final work = <_Setting>[
      _Setting(ArkaIcons.person, ArkaTileColor.green, 'Customers', 'Everyone who booked: their jobs, money and service', () => open('/customers', '/customers')),
      _Setting(ArkaIcons.directions, ArkaTileColor.orange, 'Outside work', 'Tasks at the DISCOM offices, the banks and the portals', () => open('/outside', '/outside')),
      if (seesAttendance) _Setting(ArkaIcons.attendance, ArkaTileColor.teal, 'Attendance', attendanceLine, () => open('/attendance', '/attendance'), badge: forMe),
      // Build 16 (Step 2 C): the quote desk, for whoever makes quotes or holds the desk
      if (rights.contains('quotes.desk') || rights.contains('quotes.make') || seesAll)
        _Setting(ArkaIcons.quotes, ArkaTileColor.indigo, 'Quote desk', 'Quote requests from the field, with their due times', () => open('/quotes', '/quotes')),
    ];

    final settings = <_Setting>[
      _Setting(ArkaIcons.password, ArkaTileColor.yellow, 'Change password', null, () => context.push('/more/password')),
      if (seesPeople)
        _Setting(
          ArkaIcons.people,
          ArkaTileColor.blue,
          'People',
          rights.contains('people.manage') ? 'Logins, new passwords, phone numbers' : (seesAll ? 'Everyone in the team, read only' : 'Who is in the team'),
          () => context.push('/more/people'),
        ),
      if (rights.contains('people.manage') || rights.contains('settings.edit') || seesAll)
        _Setting(
          ArkaIcons.settings,
          ArkaTileColor.gray,
          'Roles and Settings',
          rights.contains('people.manage') || rights.contains('settings.edit') ? 'Roles, steps, follow-ups and the office pin' : 'Roles, steps and every setting, read only',
          () => open('/more/settings', '/settings'),
        ),
      if (onAndroid)
        _Setting(ArkaIcons.calls, ArkaTileColor.green, 'Calls on this phone', 'The call log, the office SIM and notifications', () => context.push('/calls/setup')),
      if (tracked) const _Setting(ArkaIcons.place, ArkaTileColor.green, 'Location', 'On during work hours, from check-in to check-out', null),
      _Setting(ArkaIcons.logOut, ArkaTileColor.gray, 'Log out', null, () => Supabase.instance.client.auth.signOut(), red: true),
    ];

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(children: [
        const ArkaTop(title: 'Profile'),
        ArkaWinColumns(flex: const [3, 2], children: [
          ArkaWinCard(
            header: Row(children: [
              ProfilePhoto(name: name, person: person, me: true, canChange: person != null, diameter: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name, style: ArkaType.profileName),
                  if (roleLine != null) Text(roleLine, style: ArkaType.small),
                ]),
              ),
            ]),
            children: [
              if (tracked) ...[
                const SizedBox(height: 6),
                Text(monthName, style: ArkaType.winCardTitle),
                const SizedBox(height: 8),
                _MonthNumbers(month: month, streak: streak, wide: true),
              ],
            ],
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaWinCard(
              title: 'Work',
              children: [
                ArkaRows(children: [
                  for (final s in work)
                    ArkaRow(
                      leading: ArkaTile(icon: s.icon, color: s.color),
                      title: s.title,
                      subtitle: s.subtitle,
                      trailing: _Trailing(setting: s),
                      onTap: s.onTap,
                    ),
                ]),
              ],
            ),
            const SizedBox(height: 16),
            ArkaWinCard(
              title: 'Settings',
              children: [
                ArkaRows(children: [
                  for (final s in settings)
                    ArkaRow(
                      leading: ArkaTile(icon: s.icon, color: s.color),
                      title: s.title,
                      subtitle: s.subtitle,
                      trailing: s.onTap == null || s.red ? null : const ArkaChevron(),
                      onTap: s.onTap,
                    ),
                ]),
              ],
            ),
          ]),
        ]),
        Text(_build(), style: ArkaType.tiny),
      ]);
    }

    return ArkaPage(
      children: [
        const ArkaLargeTitle(title: 'Profile'),
        ArkaCard(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
          child: Column(children: [
            ProfilePhoto(name: name, person: person, me: true, canChange: person != null),
            Padding(padding: const EdgeInsets.only(top: 14), child: Text(name, style: ArkaType.profileName)),
            if (roleLine != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(roleLine, style: ArkaType.sub, textAlign: TextAlign.center)),
          ]),
        ),
        if (tracked) ...[
          ArkaLabel(monthName),
          _MonthNumbers(month: month, streak: streak, wide: false),
        ],
        const ArkaLabel('Work'),
        ArkaGroup(children: [
          for (final s in work)
            ArkaCell(
              leading: ArkaTile(icon: s.icon, color: s.color),
              title: s.title,
              subtitle: s.subtitle,
              trailing: s.badge == null || s.badge == 0 ? null : ArkaBadge(s.badge!),
              chevron: true,
              onTap: s.onTap,
            ),
        ]),
        const ArkaLabel('Settings'),
        ArkaGroup(children: [
          for (final s in settings)
            ArkaCell(
              leading: ArkaTile(icon: s.icon, color: s.color),
              title: s.title,
              titleStyle: s.red ? ArkaType.title.copyWith(color: ArkaColors.late) : null,
              subtitle: s.subtitle,
              chevron: s.onTap != null && !s.red,
              onTap: s.onTap,
            ),
        ]),
        const ArkaGap(20),
        ArkaCaption(_build(), center: true),
      ],
    );
  }
}

class _Setting {
  const _Setting(this.icon, this.color, this.title, this.subtitle, this.onTap, {this.red = false, this.badge});

  final IconData icon;
  final ArkaTileColor color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool red;

  /// A red count on the right (requests waiting for you).
  final int? badge;
}

/// The right side of a Work row on Windows: the red count when something waits, then the chevron.
class _Trailing extends StatelessWidget {
  const _Trailing({required this.setting});

  final _Setting setting;

  @override
  Widget build(BuildContext context) {
    final n = setting.badge ?? 0;
    if (n == 0) return const ArkaChevron();
    return Row(mainAxisSize: MainAxisSize.min, children: [ArkaBadge(n), const SizedBox(width: 8), const ArkaChevron()]);
  }
}

/// The month so far as three widgets (phone) or three KPI cards (Windows).
class _MonthNumbers extends StatelessWidget {
  const _MonthNumbers({required this.month, required this.streak, required this.wide});

  final MonthSummary? month;
  final int streak;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final present = month == null ? '' : '${month!.present}';
    final late = month == null ? '' : '${month!.lateDays}';
    final lateWords = month == null
        ? 'Late days'
        : month!.lateDays == 0
            ? 'Late days'
            : '${month!.lateDays == 1 ? 'Late day' : 'Late days'}, ${month!.lateHours} ${month!.lateHours == 1 ? 'hour' : 'hours'}';
    if (wide) {
      return ArkaKpiRow(columns: 3, children: [
        ArkaKpi(label: 'Days present', number: present),
        ArkaKpi(label: lateWords, number: late, look: (month?.lateDays ?? 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain),
        ArkaKpi(label: 'On time in a row', number: '$streak', look: ArkaKpiLook.green),
      ]);
    }
    return ArkaWidgetGrid(children: [
      ArkaWidget(number: present, label: 'Days present'),
      ArkaWidget(number: late, label: lateWords),
      ArkaWidget(number: '$streak', label: 'On time in a row'),
    ]);
  }
}
