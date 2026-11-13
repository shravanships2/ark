import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_actions.dart';
import '../people/people_photo.dart';
import '../people/people_repository.dart';
import 'settings_words.dart';
import 'step_sheet.dart';

/// One role: its name, what it can see and do (the ticks, in four areas, each with its meaning line), who holds
/// it and the steps it does on jobs. [roleId] null makes a new role, starting from the ticks of another if
/// wanted. The CEO role's kept rights show a lock. Someone without People and roles (View everything) reads it
/// with no Save and no Remove. [base] is the Roles and Settings page this one opens from; [peopleBase] where a
/// person opens.
class RoleScreen extends ConsumerStatefulWidget {
  const RoleScreen({super.key, this.roleId, this.base = '/settings', this.peopleBase = '/settings/people'});

  final String? roleId;
  final String base;
  final String peopleBase;

  @override
  ConsumerState<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends ConsumerState<RoleScreen> {
  final _name = TextEditingController();
  Set<String> _rights = {};
  String? _from;
  bool _ready = false;
  bool _busy = false;

  bool get _isNew => widget.roleId == null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Role? _role(List<Role> roles) {
    for (final r in roles) {
      if (r.id == widget.roleId) return r;
    }
    return null;
  }

  void _fill(Role? role) {
    if (_ready) return;
    _ready = true;
    if (role == null) return;
    _name.text = role.name;
    _rights = {...role.rights};
  }

  bool _changed(Role? role) {
    final name = _name.text.trim();
    if (_isNew) return name.isNotEmpty;
    if (role == null) return false;
    return name != role.name || _rights.length != role.rights.length || !_rights.containsAll(role.rights);
  }

  void _tick(Role? role, RightInfo right, bool on) {
    if (lockedOn(role, right)) return;
    setState(() => on ? _rights.add(right.key) : _rights.remove(right.key));
  }

  void _startFrom(Role r) => setState(() {
        _from = r.id;
        _rights = {...r.rights};
      });

  Future<void> _save(Role? role) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final name = _name.text.trim();
    if (name.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Give the role a name.')));
      return;
    }
    // only the role rights the catalogue knows: a right given to one person, or one no longer in the list,
    // would be refused (unknown_right)
    final known = {for (final r in ref.read(rightsCatalogueProvider).valueOrNull ?? const <RightInfo>[]) if (!r.forPerson) r.key};
    final rights = known.isEmpty ? _rights : _rights.where(known.contains).toSet();
    setState(() => _busy = true);
    try {
      final saved = await ref.read(peopleRepositoryProvider).saveRole(roleId: role?.id, name: name, rights: rights);
      refreshPeople(container);
      if (_isNew) {
        messenger.showSnackBar(SnackBar(content: Text('${saved.name} added. Give it to people on their pages.')));
        router.pushReplacement('${widget.base}/roles/${saved.id}');
      } else {
        messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Role role) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final go = await confirmSheet(context,
        title: 'Remove the role ${role.name}?', line: 'Nobody holds it and it does no steps on jobs.', yes: 'Remove the role');
    if (!go) return;
    try {
      await ref.read(peopleRepositoryProvider).removeRole(role.id);
      refreshPeople(container);
      messenger.showSnackBar(SnackBar(content: Text('${role.name} removed.')));
      router.go(widget.base);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rolesAsync = ref.watch(rolesProvider);
    final catalogueAsync = ref.watch(rightsCatalogueProvider);
    final people = ref.watch(peopleProvider).valueOrNull ?? const <Person>[];
    final recipe = ref.watch(recipeStepsProvider).valueOrNull ?? const <RecipeStepInfo>[];
    final myRights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canManage = myRights.contains('people.manage');
    // View everything opens the people with the role to read
    final canOpenPeople = canManage || myRights.contains('view.all');
    final roles = rolesAsync.valueOrNull;
    // rights given to one person (scope person) are switched on their page in People, not ticked on a role
    final catalogue = catalogueAsync.valueOrNull == null ? null : [for (final r in catalogueAsync.valueOrNull!) if (!r.forPerson) r];
    final wide = ArkaFrame.isWide(context);
    final error = rolesAsync.error ?? catalogueAsync.error;

    if (roles == null || catalogue == null) {
      final body = error != null
          ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(error), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
          : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint)));
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Role'), body])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Role', back: 'Settings'), children: [body]);
    }
    final role = _role(roles);
    if (!_isNew && role == null) {
      const gone = ArkaNote(icon: ArkaIcons.info, text: 'This role is no longer there.');
      return wide
          ? ArkaWinPage(children: [ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: 'Role'), gone])
          : ArkaPage(navBar: const ArkaNavBar(title: 'Role', back: 'Settings'), children: const [gone]);
    }
    _fill(role);

    final holders = role == null ? const <Person>[] : holdersOf(role, people);
    final steps = role == null ? const <RecipeStepInfo>[] : stepsOf(role, recipe);
    final kept = role == null ? null : whyKept(role, holders, steps);
    final changed = _changed(role);
    final title = _isNew ? 'New role' : role!.name;
    final onSave = canManage && changed && !_busy ? () => _save(role) : null;
    final onRemove = canManage && role != null && kept == null && !_busy ? () => _remove(role) : null;

    Widget toggle(RightInfo r) {
      final on = _rights.contains(r.key);
      final locked = lockedOn(role, r);
      final enabled = canManage && !locked;
      final knob = Opacity(
        opacity: enabled ? 1 : 0.5,
        child: ArkaSwitch(value: on || locked, onChanged: enabled ? (v) => _tick(role, r, v) : null),
      );
      if (!locked) return knob;
      return Semantics(
        label: 'Locked on',
        child: Row(mainAxisSize: MainAxisSize.min, children: [const Icon(ArkaIcons.lock, size: 16, color: ArkaColors.ink3), const SizedBox(width: 8), knob]),
      );
    }

    String detailOf(RightInfo r) => lockedOn(role, r) ? ownerKeepsWords : r.detail;
    final readOnlyNote = canManage
        ? null
        : ArkaNote(
            icon: ArkaIcons.lock,
            text: 'Read only: only someone with People and roles changes a role.',
            margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
          );
    // View everything ticked: the role reads every screen; what else it ticks is what it may change
    final viewAllNote = _rights.contains('view.all')
        ? ArkaNote(
            icon: ArkaIcons.info,
            kind: ArkaNoteKind.mint,
            strong: 'View everything is read only.',
            text: viewAllMore(_rights),
            margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
          )
        : null;

    final nameField = ArkaForm(
      margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        ArkaField(
          label: 'Role name',
          child: canManage
              ? ArkaFieldText(controller: _name, hint: 'Bank coordinator', onChanged: (_) => setState(() {}))
              : Text(_name.text, style: ArkaType.fieldValue),
        ),
      ],
    );

    final startFrom = _isNew
        ? ArkaChips(
            padding: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final r in roles)
                ArkaChip(r.name, state: _from == r.id ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => _startFrom(r)),
            ],
          )
        : null;

    void openPerson(Person p) => context.push('${widget.peopleBase}/${p.id}');
    final canEdit = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');
    final stages = ref.watch(jobStagesProvider).valueOrNull ?? const <JobStage>[];
    void openStep(RecipeStepInfo s) => openStepSheet(context,
        step: s, stage: stages.firstWhere((x) => x.key == s.stage, orElse: () => JobStage(key: s.stage, label: s.stageName, position: s.stagePosition)));

    if (wide) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: 'Roles and Settings', firstPath: widget.base, name: title),
        ArkaTop(
          title: title,
          sub: _isNew ? 'Name it, tick what it can see and do, then give it to people' : '${holdersLine(role!, people)} · ${ticksWords(_rights.length)}',
          actions: [
            if (!_isNew && kept == null && canManage) ArkaButton('Remove this role', kind: ArkaButtonKind.red, small: true, onPressed: onRemove),
            if (canManage) ArkaButton(_isNew ? 'Add the role' : 'Save', small: true, onPressed: onSave),
          ],
        ),
        if (readOnlyNote != null) readOnlyNote,
        ArkaWinColumns(flex: const [3, 2], children: [
          ArkaWinCard(title: 'What this role can see and do', children: [
            Text('Everyone sees the leads and jobs they have a step or a task on. The ticks add more.', style: ArkaType.small),
            if (viewAllNote != null) ...[const SizedBox(height: 10), viewAllNote],
            for (final (area, heading) in rightAreas) ...[
              Padding(padding: const EdgeInsets.only(top: 16, bottom: 2), child: Text(heading.toUpperCase(), style: ArkaType.label)),
              ArkaRows(children: [
                for (final r in catalogue)
                  if (r.area == area) ArkaRow(title: r.label, subtitle: detailOf(r), trailing: toggle(r), minHeight: 52, padding: const EdgeInsets.symmetric(vertical: 8)),
              ]),
            ],
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            nameField,
            if (startFrom != null) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'Start from the ticks of', children: [startFrom]),
            ],
            if (!_isNew) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'People with this role', children: [
                ArkaRows(children: [
                  if (holders.isEmpty) const ArkaRow(title: 'Nobody yet', subtitle: 'Give it to someone on their page in People.', minHeight: 44),
                  for (final p in holders)
                    ArkaRow(
                      leading: PersonAvatar(staffId: p.id, name: p.name, size: ArkaAvatarSize.sm),
                      title: p.name,
                      subtitle: p.roles.join(', '),
                      trailing: canOpenPeople ? const ArkaChevron() : null,
                      onTap: canOpenPeople ? () => openPerson(p) : null,
                      minHeight: 48,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                ]),
              ]),
              const SizedBox(height: 16),
              ArkaWinCard(title: 'Steps this role does on jobs', children: [
                ArkaRows(children: [
                  if (steps.isEmpty) const ArkaRow(title: 'No steps on jobs', minHeight: 44),
                  for (final s in steps)
                    ArkaRow(
                      title: s.title,
                      subtitle: stepLine(s),
                      trailing: canEdit ? const ArkaChevron() : null,
                      onTap: canEdit ? () => openStep(s) : null,
                      minHeight: 48,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                ]),
                const SizedBox(height: 8),
                Text('Open a step to give it to another role or one person, or change its days.', style: ArkaType.tiny),
              ]),
              if (kept != null) ...[
                const SizedBox(height: 12),
                Text(kept, style: ArkaType.tiny),
              ],
            ],
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(
        title: title,
        back: 'Settings',
        actions: [if (canManage) _SaveWord(label: _isNew ? 'Add' : 'Save', onTap: onSave)],
      ),
      children: [
        if (readOnlyNote != null) readOnlyNote,
        ArkaLabel('Name', first: readOnlyNote == null),
        nameField,
        if (startFrom != null) ...[
          const ArkaLabel('Start from the ticks of'),
          startFrom,
        ],
        const ArkaNote(icon: ArkaIcons.info, text: 'Everyone sees the leads and jobs they have a step or a task on. The ticks add more.'),
        if (viewAllNote != null) viewAllNote,
        for (final (area, heading) in rightAreas) ...[
          ArkaLabel(heading),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final r in catalogue)
              if (r.area == area) ArkaCell(title: r.label, subtitle: detailOf(r), trailing: toggle(r)),
          ]),
        ],
        if (!_isNew) ...[
          ArkaLabel('People with this role', trailing: Text('${holders.length}', style: ArkaType.label)),
          ArkaGroup(inset: ArkaInset.avatar, children: [
            if (holders.isEmpty) const ArkaCell(title: 'Nobody yet', subtitle: 'Give it to someone on their page in People.'),
            for (final p in holders)
              ArkaCell(
                leading: PersonAvatar(staffId: p.id, name: p.name),
                title: p.name,
                subtitle: p.roles.join(', '),
                chevron: canOpenPeople,
                onTap: canOpenPeople ? () => openPerson(p) : null,
              ),
          ]),
          const ArkaLabel('Steps this role does on jobs'),
          ArkaGroup(inset: ArkaInset.none, children: [
            if (steps.isEmpty) const ArkaCell(title: 'No steps on jobs'),
            for (final s in steps) ArkaCell(title: s.title, subtitle: stepLine(s), chevron: canEdit, onTap: canEdit ? () => openStep(s) : null),
          ]),
          const ArkaCaption('Open a step to give it to another role or one person, or change its days.'),
          if (canManage) ...[
            const ArkaGap(24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ArkaButton('Remove this role', kind: ArkaButtonKind.red, block: true, onPressed: onRemove),
            ),
            if (kept != null) ArkaCaption(kept, center: true),
          ],
        ],
        if (_isNew && canManage)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: ArkaButton('Add the role', block: true, onPressed: onSave),
          ),
      ],
    );
  }
}

/// "Save" in the tint on the right of the nav bar, gray while there is nothing to save.
class _SaveWord extends StatelessWidget {
  const _SaveWord({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Text(label, style: ArkaType.navBack.copyWith(fontWeight: FontWeight.w600, color: onTap == null ? ArkaColors.ink3 : ArkaColors.tint)),
        ),
      ),
    );
  }
}
