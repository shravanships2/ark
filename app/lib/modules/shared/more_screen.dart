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
import '../my_day/my_day_time.dart';
import '../people/people_repository.dart';

/// Profile (the More tab), as the Profile board draws it: the person with their photo, name, role
/// and phone; the month's numbers; then Settings: the password, People for those who manage logins
/// or follow the team, where the location goes, and Log out. The build number at the bottom.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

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
    final seesPeople = rights.contains('people.manage') || rights.contains('team.follow');

    final settings = <_Setting>[
      _Setting(ArkaIcons.password, ArkaTileColor.yellow, 'Change password', null, () => context.push('/more/password')),
      if (seesPeople)
        _Setting(ArkaIcons.people, ArkaTileColor.blue, 'People', rights.contains('people.manage') ? 'Logins, new passwords, phone numbers' : 'Who is in the team',
            () => context.push('/more/people')),
      if (tracked) const _Setting(ArkaIcons.place, ArkaTileColor.green, 'Location', 'On during work hours, from check-in to check-out', null),
      _Setting(ArkaIcons.logOut, ArkaTileColor.gray, 'Log out', null, () => Supabase.instance.client.auth.signOut(), red: true),
    ];

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(children: [
        ArkaTop(title: 'Profile', sub: roleLine),
        ArkaWinColumns(flex: const [3, 2], children: [
          ArkaWinCard(
            header: Row(children: [
              ArkaAvatar.me(name.isEmpty ? '?' : name, size: ArkaAvatarSize.lg),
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
          ArkaWinCard(
            title: 'Settings',
            children: [
              ArkaRows(children: [
                for (final s in settings)
                  ArkaRow(
                    leading: ArkaTile(icon: s.icon, color: s.color),
                    title: s.title,
                    subtitle: s.subtitle,
                    trailing: s.onTap == null ? null : const ArkaChevron(),
                    onTap: s.onTap,
                  ),
              ]),
            ],
          ),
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
            _PhotoAvatar(name: name),
            Padding(padding: const EdgeInsets.only(top: 10), child: Text(name, style: ArkaType.profileName)),
            if (roleLine != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(roleLine, style: ArkaType.sub, textAlign: TextAlign.center)),
          ]),
        ),
        if (tracked) ...[
          ArkaLabel(monthName),
          _MonthNumbers(month: month, streak: streak, wide: false),
        ],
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
  const _Setting(this.icon, this.color, this.title, this.subtitle, this.onTap, {this.red = false});

  final IconData icon;
  final ArkaTileColor color;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool red;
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

/// The big avatar with the gold camera button at its corner, which opens the photo sheet.
class _PhotoAvatar extends StatelessWidget {
  const _PhotoAvatar({required this.name});

  final String name;

  void _openSheet(BuildContext context) {
    showArkaSheet<void>(
      context,
      builder: (sheet) => ArkaSheet(
        title: 'Profile photo',
        subtitle: 'Your team and your customers will see it.',
        children: [
          const ArkaGap(14),
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.green),
              title: 'Take a photo',
              onTap: () => _notYet(sheet),
            ),
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.blue),
              title: 'Choose from the gallery',
              onTap: () => _notYet(sheet),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)),
          ),
        ],
      ),
    );
  }

  void _notYet(BuildContext sheet) {
    final messenger = ScaffoldMessenger.of(sheet);
    Navigator.pop(sheet);
    messenger.showSnackBar(const SnackBar(content: Text('Profile photos come with the photo upload, in a later build.')));
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 96,
      height: 96,
      child: Stack(clipBehavior: Clip.none, children: [
        ArkaAvatar.me(name.isEmpty ? '?' : name, diameter: 96, fontSize: 32),
        Positioned(
          right: -2,
          bottom: -2,
          child: Semantics(
            button: true,
            label: 'Change photo',
            child: Material(
              color: ArkaColors.gold,
              shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 3)),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => _openSheet(context),
                child: const SizedBox(width: 36, height: 36, child: Icon(ArkaIcons.camera, size: 16, color: ArkaColors.ink)),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
