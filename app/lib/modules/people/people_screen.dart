import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../settings/settings_words.dart';
import 'people_photo.dart';
import 'people_repository.dart';

/// People: everyone in the team with their photo, roles and login, and the archived people apart at the
/// bottom. Those with People and roles open a person to change their roles, photo, phone, login and the
/// rights given to them alone, and add new people; the others see the team.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key, this.base = '/more/people'});

  /// Where this list sits; a person opens at `[base]/:id`, a new one at `[base]/new`.
  final String base;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    refreshPeople(ProviderScope.containerOf(context, listen: false));
    try {
      await ref.read(peopleProvider.future);
    } catch (_) {
      // the list shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canManage = rights.contains('people.manage');
    final async = ref.watch(peopleProvider);
    final everyone = async.valueOrNull;
    final team = everyone == null ? null : [for (final p in everyone) if (!p.archived) p];
    final archived = everyone == null ? const <Person>[] : [for (final p in everyone) if (p.archived) p];
    void open(Person p) => context.push('$base/${p.id}');
    void add() => context.push('$base/new');
    final sub = team == null ? null : '${team.where((p) => p.active).length} in the team · ${team.where((p) => p.active && p.hasLogin).length} can log in';
    const onlyNote = 'Only someone with People and roles changes people and logins. You can see who is in the team.';
    const archivedCaption = 'Out of every list and picker; their names stay on the history. Open one to restore them.';

    if (ArkaFrame.isWide(context)) {
      return ArkaWinPage(onRefresh: () => _refresh(context, ref), children: [
        ArkaTop(title: 'People', sub: sub, actions: [
          if (canManage) ArkaButton('Add a person', icon: ArkaIcons.addPerson, kind: ArkaButtonKind.tint, small: true, onPressed: add),
        ]),
        if (!canManage) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote, margin: EdgeInsets.zero),
        if (async.hasError && everyone == null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(async.error!), margin: EdgeInsets.zero)
        else if (team == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)))
        else ...[
          ArkaTable(
            columns: const [
              ArkaTableColumn('Name', flex: 1.4),
              ArkaTableColumn('Roles', flex: 1.6),
              ArkaTableColumn('Phone', width: 130),
              ArkaTableColumn('Checks in', width: 100),
              ArkaTableColumn('Login', width: 120),
            ],
            rows: [
              for (final p in team)
                ArkaTableRow([
                  Row(children: [
                    PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
                    const SizedBox(width: 10),
                    Expanded(child: ArkaTableName(p.name, onTap: canManage ? () => open(p) : null)),
                  ]),
                  ArkaTableText(p.roles.isEmpty ? 'No role yet' : p.roles.join(', ')),
                  ArkaTableText(p.phone ?? 'No number', tabular: true),
                  ArkaTableText(p.tracked ? 'Every day' : 'No'),
                  Align(alignment: Alignment.centerLeft, child: LoginTag(person: p)),
                ]),
            ],
          ),
          if (archived.isNotEmpty)
            ArkaWinCard(title: 'Archived', trailing: Text('${archived.length}', style: ArkaType.small), children: [
              ArkaRows(children: [
                for (final p in archived)
                  ArkaRow(
                    leading: PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
                    title: p.name,
                    subtitle: _archivedLine(p, everyone!),
                    trailing: canManage ? const ArkaChevron() : null,
                    onTap: canManage ? () => open(p) : null,
                    minHeight: 48,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
              ]),
              const SizedBox(height: 8),
              Text(archivedCaption, style: ArkaType.tiny),
            ]),
        ],
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(title: 'People', back: 'Profile', actions: [
        if (canManage) ArkaIconButton(icon: ArkaIcons.addPerson, label: 'Add a person', onPressed: add),
      ]),
      onRefresh: () => _refresh(context, ref),
      children: [
        if (!canManage) const ArkaNote(icon: ArkaIcons.lock, text: onlyNote),
        if (async.hasError && everyone == null)
          ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(async.error!))
        else if (team == null)
          const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)))
        else ...[
          ArkaLabel(sub ?? 'The team', first: true),
          ArkaGroup(inset: ArkaInset.avatar, children: [
            for (final p in team)
              ArkaCell(
                leading: PersonAvatar(staffId: p.id, name: p.name),
                title: p.name,
                subtitle: [p.roles.isEmpty ? 'No role yet' : p.roles.join(', '), p.phone ?? 'No phone number'].join(' · '),
                trailing: LoginTag(person: p),
                onTap: canManage ? () => open(p) : null,
              ),
          ]),
          if (canManage) const ArkaCaption('Open a person to change their roles, photo, phone number or login.'),
          if (archived.isNotEmpty) ...[
            ArkaLabel('Archived', trailing: Text('${archived.length}', style: ArkaType.label)),
            ArkaGroup(inset: ArkaInset.avatar, children: [
              for (final p in archived)
                ArkaCell(
                  leading: PersonAvatar(staffId: p.id, name: p.name),
                  title: p.name,
                  titleStyle: ArkaType.title.copyWith(color: ArkaColors.ink2),
                  subtitle: _archivedLine(p, everyone!),
                  chevron: canManage,
                  onTap: canManage ? () => open(p) : null,
                ),
            ]),
            const ArkaCaption(archivedCaption),
          ],
        ],
      ],
    );
  }
}

/// "Installer · archived on 20 Oct by Shravan".
String _archivedLine(Person p, List<Person> everyone) {
  final by = everyone.where((x) => x.id == p.archivedBy).map((x) => x.name).firstOrNull;
  return [
    if (p.roles.isNotEmpty) p.roles.join(', '),
    'archived on ${shortDate(p.archivedAt!)}${by == null ? '' : ' by $by'}',
  ].join(' · ');
}
