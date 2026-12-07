import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/access.dart' show seesJobsAttention, seesLastSeen, seesLeadsAttention;
import '../../app/env.dart';
import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_models.dart';
import '../attendance/attendance_repository.dart';
import '../attendance/attendance_requests.dart';
import '../attendance/leave.dart';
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

    // Build 20: leave, for everyone: asked here, decided on the Attendance page
    final myLeaves = [for (final l in ref.watch(leavesProvider).valueOrNull ?? const <Leave>[]) if (l.staffId == me?.id) l];

    final work = <_Setting>[
      _Setting(ArkaIcons.calendarCheck, ArkaTileColor.teal, 'Leave', myLeaveLine(myLeaves, now), () => openMyLeave(context)),
      _Setting(ArkaIcons.person, ArkaTileColor.green, 'Customers', 'Everyone who booked: their jobs, money and service', () => open('/customers', '/customers')),
      _Setting(ArkaIcons.directions, ArkaTileColor.orange, 'Outside work', 'Tasks at the DISCOM offices, the banks and the portals', () => open('/outside', '/outside')),
      if (seesAttendance) _Setting(ArkaIcons.attendance, ArkaTileColor.teal, 'Attendance', attendanceLine, () => open('/attendance', '/attendance'), badge: forMe),
      // Build 20 (piece G): Last seen, as a list or on the map
      if (seesLastSeen(rights))
        _Setting(ArkaIcons.place, ArkaTileColor.blue, 'Last seen', 'Where each office phone is, as a list or on the map', () => open('/location?from=more', '/location')),
      // Build 16 (Step 2 C): the quote desk, for whoever makes quotes or holds the desk
      if (rights.contains('quotes.desk') || rights.contains('quotes.make') || seesAll)
        _Setting(ArkaIcons.quotes, ArkaTileColor.indigo, 'Quote desk', 'Quote requests from the field, with their due times', () => open('/quotes', '/quotes')),
    ];

    final settings = <_Setting>[
      // request R95: only whoever manages people changes a password, their own here and the team's in People
      if (rights.contains('people.manage'))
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
      if (tracked) const _Setting(ArkaIcons.place, ArkaTileColor.green, 'Location', "Shared at any hour on this office phone, as Android's notice shows", null),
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

    // the phone: More as its board draws it (24 Nov): the person in one row (the profile and the password
    // behind it), then one-line rows in Work, Team and Settings, and Log out on its own
    final attention = seesLeadsAttention(rights) || seesJobsAttention(rights);
    final role = person == null || person.roles.isEmpty ? null : person.roles.join(', ');
    Widget row(IconData icon, ArkaTileColor color, String title, VoidCallback? onTap, {String? value, int? badge}) => ArkaCell(
          leading: ArkaTile(icon: icon, color: color),
          title: title,
          trailing: badge != null && badge > 0 ? ArkaBadge(badge) : (value == null ? null : Text(value, style: ArkaType.value)),
          chevron: onTap != null,
          onTap: onTap,
        );
    final team = [
      if (seesPeople) row(ArkaIcons.people, ArkaTileColor.blue, 'People', () => context.push('/more/people')),
      if (seesAttendance)
        row(ArkaIcons.attendance, ArkaTileColor.teal, 'Attendance', () => context.push('/attendance'),
            value: forMe == null || forMe == 0 ? null : (forMe == 1 ? '1 request' : '$forMe requests')),
    ];
    return ArkaPage(
      children: [
        const ArkaLargeTitle(title: 'More'),
        ArkaGroup(children: [
          ArkaCell(
            leading: PersonAvatar(staffId: me?.id, name: name, me: true, diameter: 52, fontSize: 19),
            title: name,
            titleStyle: ArkaType.titleBold,
            subtitle: [if (role != null) role, 'profile and password'].join(' · '),
            chevron: true,
            onTap: () => context.push('/more/profile'),
          ),
        ]),
        const ArkaLabel('Work'),
        ArkaGroup(children: [
          if (attention) row(ArkaIcons.attention, ArkaTileColor.orange, 'Needs attention', () => context.push('/leads/attention')),
          // Build 18: the Monday scorecard, for the CEO and the watchers
          if (rights.contains('leads.all') || rights.contains('leads.watch') || seesAll)
            row(ArkaIcons.booking, ArkaTileColor.indigo, 'Scorecard', () => context.push('/leads/scorecard')),
          row(ArkaIcons.person, ArkaTileColor.green, 'Customers', () => context.push('/customers')),
          row(ArkaIcons.directions, ArkaTileColor.orange, 'Outside work', () => context.push('/outside')),
          // Build 16: the day's visits by executive, for those who give work or see every lead
          if (rights.contains('leads.assign') || rights.contains('leads.all') || seesAll) row(ArkaIcons.visits, ArkaTileColor.green, 'Visits', () => context.push('/visits')),
          if (rights.contains('quotes.desk') || rights.contains('quotes.make') || seesAll) row(ArkaIcons.quotes, ArkaTileColor.indigo, 'Quote desk', () => context.push('/quotes')),
        ]),
        if (team.isNotEmpty) ...[const ArkaLabel('Team'), ArkaGroup(children: team)],
        const ArkaLabel('Settings'),
        ArkaGroup(children: [
          if (rights.contains('people.manage') || rights.contains('settings.edit') || seesAll)
            row(ArkaIcons.settings, ArkaTileColor.gray, 'Roles and Settings', () => context.push('/more/settings')),
          if (onAndroid) row(ArkaIcons.calls, ArkaTileColor.green, 'Calls on this phone', () => context.push('/calls/setup')),
          row(ArkaIcons.refresh, ArkaTileColor.green, 'Updates', () => context.push('/updates'), value: Env.build.isEmpty ? null : 'Build ${Env.build}'),
        ]),
        const ArkaGap(8),
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.logOut, color: ArkaTileColor.gray),
            title: 'Log out',
            titleStyle: ArkaType.title.copyWith(color: ArkaColors.late),
            onTap: () => Supabase.instance.client.auth.signOut(),
          ),
        ]),
        const ArkaGap(20),
        ArkaCaption(_build(), center: true),
      ],
    );
  }
}

/// The profile behind More's first row (the Profile board): the person with their photo, name, role and
/// phone; the month's numbers for those who check in; Change password (for whoever manages people) and where
/// the location goes.
class MyProfileScreen extends ConsumerWidget {
  const MyProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final me = ref.watch(meProvider).valueOrNull;
    final person = ref.watch(myPersonProvider).valueOrNull;
    final month = ref.watch(monthProvider).valueOrNull;
    final streak = ref.watch(streakProvider).valueOrNull ?? 0;
    final name = me?.name ?? '';
    final tracked = me?.tracked ?? true;
    final managesPeople = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('people.manage');
    final roleLine = person == null
        ? null
        : [if (person.roles.isNotEmpty) person.roles.join(', '), if (person.phone != null) person.phone!].join(' · ');
    return ArkaPage(
      navBar: ArkaNavBar(back: 'More', title: 'Profile', onBack: () => context.canPop() ? context.pop() : context.go('/more')),
      children: [
        const ArkaGap(8),
        ArkaCard(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
          child: Column(children: [
            ProfilePhoto(name: name, person: person, me: true, canChange: person != null),
            Padding(padding: const EdgeInsets.only(top: 14), child: Text(name, style: ArkaType.profileName)),
            if (roleLine != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(roleLine, style: ArkaType.sub, textAlign: TextAlign.center)),
          ]),
        ),
        if (tracked) ...[
          ArkaLabel(DateFormat('MMMM').format(OfficeTime.wall(now))),
          _MonthNumbers(month: month, streak: streak, wide: false),
        ],
        if (managesPeople || tracked) ...[
          const ArkaLabel('Settings'),
          ArkaGroup(children: [
            // request R95: only whoever manages people changes a password
            if (managesPeople)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.password, color: ArkaTileColor.yellow),
                title: 'Change password',
                chevron: true,
                onTap: () => context.push('/more/password'),
              ),
            if (tracked)
              const ArkaCell(
                leading: ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.green),
                title: 'Location',
                subtitle: 'On during work hours, from check-in to check-out',
              ),
          ]),
        ],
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
