import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'settings_words.dart';

/// Roles and Settings: the roles with who holds them, the people with their roles, the steps of each stage,
/// the settings (sales, the office pin, the company details for receipts) and what comes to this page next.
/// On Windows it is the sidebar's last page; on the phone it opens from Profile. [base] is where this page sits
/// (/settings or /more/settings); [peopleBase] where a person opens.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key, this.base = '/settings', this.peopleBase = '/settings/people'});

  final String base;
  final String peopleBase;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    refreshPeople(ProviderScope.containerOf(context, listen: false));
    try {
      await Future.wait([ref.read(rolesProvider.future), ref.read(peopleProvider.future)]);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canManage = rights.contains('people.manage');
    final rolesAsync = ref.watch(rolesProvider);
    final peopleAsync = ref.watch(peopleProvider);
    final roles = rolesAsync.valueOrNull;
    final everyone = peopleAsync.valueOrNull;
    final people = everyone == null ? null : [for (final p in everyone) if (!p.archived) p];
    final archivedCount = everyone == null ? 0 : everyone.where((p) => p.archived).length;
    final error = rolesAsync.error ?? peopleAsync.error;
    final office = ref.watch(rulesProvider).valueOrNull?.office;

    void openRole(Role r) => context.push('$base/roles/${r.id}');
    void newRole() => context.push('$base/roles/new');
    void openPerson(Person p) => context.push('$peopleBase/${p.id}');
    void newPerson() => context.push('$peopleBase/new');
    void openPeople() => context.push(peopleBase);
    void openSteps() => context.push('$base/steps');

    final waiting = roles == null || people == null;
    final sub = waiting ? null : '${roles.length} roles · ${people.where((p) => p.active).length} people';
    final archivedWords = archivedCount == 1 ? '1 person, out of every list and picker' : '$archivedCount people, out of every list and picker';

    // the settings, each opening its page
    final settings = <(IconData, ArkaTileColor, String, String, String)>[
      (ArkaIcons.calls, ArkaTileColor.green, 'Sales settings', 'Follow-ups, tries a day, response times, the default telecaller and the WhatsApp messages', '$base/sales'),
      (
        ArkaIcons.place,
        ArkaTileColor.blue,
        'Office pin',
        office == null ? 'Where the office is, for check-in' : (office.isSet ? '${office.name} · within ${office.radiusM} m' : 'Not set yet: nobody counts as away'),
        '$base/office',
      ),
      (ArkaIcons.document, ArkaTileColor.purple, 'Company details', 'The name, address, phone, email and GSTIN on receipts', '$base/company'),
    ];

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(onRefresh: () => _refresh(context, ref), children: [
        ArkaTop(title: 'Roles and Settings', sub: sub),
        if (!canManage) const _OnlyOwnerNote(),
        if (error != null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(error), margin: EdgeInsets.zero)
        else if (waiting)
          const _Loading()
        else
          ArkaWinColumns(flex: const [1, 1], children: [
            ArkaWinCard(
              title: 'Roles',
              trailing: canManage ? ArkaButton('Add a role', icon: ArkaIcons.add, kind: ArkaButtonKind.tint, small: true, onPressed: newRole) : null,
              children: [
                ArkaRows(children: [
                  for (final r in roles)
                    ArkaRow(
                      leading: _RoleTile(role: r),
                      title: r.name,
                      subtitle: '${holdersLine(r, people)} · ${ticksWords(r.rights.length)}',
                      trailing: canManage ? const ArkaChevron() : null,
                      onTap: canManage ? () => openRole(r) : null,
                    ),
                ]),
                const SizedBox(height: 10),
                Text('Everyone sees the leads and jobs they have a step or a task on. A role adds what it ticks.', style: ArkaType.tiny),
              ],
            ),
            ArkaWinCard(
              title: 'People',
              trailing: canManage ? ArkaButton('Add a person', icon: ArkaIcons.addPerson, kind: ArkaButtonKind.tint, small: true, onPressed: newPerson) : null,
              children: [
                ArkaRows(children: [
                  for (final p in people)
                    ArkaRow(
                      leading: PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
                      title: p.name,
                      subtitle: p.roles.isEmpty ? 'No role yet' : p.roles.join(', '),
                      trailing: LoginTag(person: p),
                      onTap: canManage ? () => openPerson(p) : null,
                    ),
                  if (archivedCount > 0)
                    ArkaRow(
                      leading: const ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.softGray),
                      title: 'Archived',
                      subtitle: archivedWords,
                      trailing: const ArkaChevron(),
                      onTap: openPeople,
                    ),
                ]),
              ],
            ),
          ]),
        if (!waiting && error == null)
          ArkaWinCard(title: 'Jobs', children: [
            ArkaRows(children: [
              ArkaRow(
                leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.green),
                title: 'Steps of each stage',
                subtitle: 'Who does each step on a job, in how many days, the proof it needs, and the team\'s own steps',
                trailing: const ArkaChevron(),
                onTap: openSteps,
              ),
            ]),
          ]),
        if (!waiting && error == null)
          ArkaWinCard(title: 'Settings', children: [
            ArkaRows(children: [
              for (final c in settings)
                ArkaRow(leading: ArkaTile(icon: c.$1, color: c.$2), title: c.$3, subtitle: c.$4, trailing: const ArkaChevron(), onTap: () => context.push(c.$5)),
            ]),
          ]),
        if (!waiting && error == null)
          ArkaWinCard(title: 'Coming to this page', children: [
            ArkaRows(children: [for (final c in _coming) ArkaRow(leading: ArkaTile(icon: c.$1, color: ArkaTileColor.softGray), title: c.$2, subtitle: c.$3)]),
          ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(title: 'Roles and Settings', back: 'Profile'),
      onRefresh: () => _refresh(context, ref),
      children: [
        if (!canManage) const _OnlyOwnerNote(),
        if (error != null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(error))
        else if (waiting)
          const _Loading()
        else ...[
          ArkaLabel('Roles', first: true, action: canManage ? 'Add' : null, onAction: canManage ? newRole : null),
          ArkaGroup(children: [
            for (final r in roles)
              ArkaCell(
                leading: _RoleTile(role: r),
                title: r.name,
                subtitle: holdersLine(r, people),
                value: '${r.rights.length}',
                chevron: canManage,
                onTap: canManage ? () => openRole(r) : null,
              ),
          ]),
          const ArkaCaption('Everyone sees the leads and jobs they have a step or a task on. A role adds what it ticks; the number is how many.'),
          ArkaLabel('People', action: canManage ? 'Add' : null, onAction: canManage ? newPerson : null),
          ArkaGroup(inset: ArkaInset.avatar, children: [
            for (final p in people)
              ArkaCell(
                leading: PersonAvatar(staffId: p.id, name: p.name),
                title: p.name,
                subtitle: p.roles.isEmpty ? 'No role yet' : p.roles.join(', '),
                trailing: LoginTag(person: p),
                onTap: canManage ? () => openPerson(p) : null,
              ),
            if (archivedCount > 0)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.person, color: ArkaTileColor.softGray),
                title: 'Archived',
                subtitle: archivedWords,
                chevron: true,
                onTap: openPeople,
              ),
          ]),
          const ArkaLabel('Jobs'),
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.green),
              title: 'Steps of each stage',
              subtitle: 'Who does each step on a job, in how many days, and the proof it needs',
              chevron: true,
              onTap: openSteps,
            ),
          ]),
          const ArkaLabel('Settings'),
          ArkaGroup(children: [
            for (final c in settings)
              ArkaCell(leading: ArkaTile(icon: c.$1, color: c.$2), title: c.$3, subtitle: c.$4, chevron: true, onTap: () => context.push(c.$5)),
          ]),
          const ArkaLabel('Coming to this page'),
          ArkaGroup(children: [
            for (final c in _coming)
              ArkaCell(leading: ArkaTile(icon: c.$1, color: ArkaTileColor.softGray), title: c.$2, subtitle: c.$3),
          ]),
        ],
      ],
    );
  }
}

/// What this page gets next, in the order of the build plan.
const List<(IconData, String, String)> _coming = [
  (ArkaIcons.clock, 'Office hours and holidays', 'With the rest of Settings in sprint 3e.'),
  (ArkaIcons.calendarCheck, 'Survey slots and prices', 'Sprint 3e.'),
];

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role});

  final Role role;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = roleLook(role.key);
    return ArkaTile(icon: icon, color: color);
  }
}

class _OnlyOwnerNote extends StatelessWidget {
  const _OnlyOwnerNote();

  @override
  Widget build(BuildContext context) {
    return ArkaNote(
      icon: ArkaIcons.lock,
      text: 'Only someone with People and roles changes roles. You can see who does what.',
      margin: ArkaFrame.isWide(context) ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 40),
      child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)),
    );
  }
}
