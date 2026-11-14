import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../settings/settings_words.dart';
import 'people_actions.dart';
import 'people_archive.dart';
import 'people_photo.dart';
import 'people_repository.dart';

/// One person: their photo, name, roles, the rights given to them alone (Watch the sales team's leads, and
/// tasks), attendance with the backup for leave cover, the login, and leaving the team (archive, restore,
/// delete). [staffId] null adds a new person to the team. [base] is the list this page opens from
/// (/more/people or /settings/people); [backWord] and [backPath] are the way back.
class PersonScreen extends ConsumerStatefulWidget {
  const PersonScreen({super.key, this.staffId, this.base = '/more/people', this.backWord = 'People', this.backPath = '/more/people'});

  final String? staffId;
  final String base;
  final String backWord;
  final String backPath;

  @override
  ConsumerState<PersonScreen> createState() => _PersonScreenState();
}

/// Two sets with the same members.
bool _same(Set<String> a, Set<String> b) => a.length == b.length && a.containsAll(b);

class _PersonScreenState extends ConsumerState<PersonScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  Set<String> _roles = {};
  bool _tracked = true;
  bool _away = false;
  bool _ready = false;
  bool _busy = false;

  /// The person rights switched on here, and whether they differ from what is saved.
  Set<String> _rights = {};
  bool _rightsTouched = false;

  /// The backup picked here.
  String? _backup;
  bool _backupTouched = false;

  bool get _isNew => widget.staffId == null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _fill(Person? p) {
    if (_ready) return;
    _ready = true;
    if (p == null) return;
    _name.text = p.name;
    _roles = {...p.roleIds};
    _tracked = p.tracked;
    _away = p.awayPreapproved;
  }

  bool _rolesChanged(Person p) => _roles.length != p.roleIds.length || !_roles.containsAll(p.roleIds);

  bool _detailsChanged(Person p) => _name.text.trim() != p.name || _tracked != p.tracked || _away != p.awayPreapproved;

  bool _changed(Person? p, Set<String> savedRights) {
    if (_isNew) return _name.text.trim().isNotEmpty && _roles.isNotEmpty;
    return p != null && (_rolesChanged(p) || _detailsChanged(p) || !_same(_rights, savedRights) || _backup != p.backupId);
  }

  Future<void> _save(Person? p, Set<String> savedRights) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final repo = ref.read(peopleRepositoryProvider);
    final name = _name.text.trim();
    String? problem;
    String? phone;
    if (name.isEmpty) problem = 'Give their name.';
    if (_roles.isEmpty) problem ??= 'Give at least one role.';
    if (_isNew && _phone.text.trim().isNotEmpty) {
      phone = cleanMobile(_phone.text);
      if (phone == null) problem ??= 'Enter a 10-digit mobile number, or leave it empty for now.';
    }
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    setState(() => _busy = true);
    try {
      if (_isNew) {
        final id = await repo.addPerson(name: name, phone: phone, roleIds: _roles, tracked: _tracked);
        if (_away) await repo.updatePerson(id, name: name, tracked: _tracked, awayPreapproved: true);
        for (final right in _rights) {
          await repo.setPersonRight(id, right, true);
        }
        if (_backup != null) await repo.setBackup(id, _backup);
        refreshPeople(container);
        messenger.showSnackBar(SnackBar(
          content: Text(phone == null ? '$name is in the team. Add the phone number to make a login.' : '$name is in the team. Make a login when they are ready.'),
        ));
        router.pushReplacement('${widget.base}/$id');
        return;
      }
      if (p == null) return;
      if (_rolesChanged(p)) await repo.setRoles(p.id, _roles);
      if (_detailsChanged(p)) await repo.updatePerson(p.id, name: name, tracked: _tracked, awayPreapproved: _away);
      for (final right in {..._rights, ...savedRights}) {
        final on = _rights.contains(right);
        if (on != savedRights.contains(right)) await repo.setPersonRight(p.id, right, on);
      }
      if (_backup != p.backupId) await repo.setBackup(p.id, _backup);
      refreshPeople(container);
      messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickBackup(Person? p, List<Person> people) async {
    final who = p?.name ?? (_name.text.trim().isEmpty ? 'them' : _name.text.trim());
    final choices = p == null ? teamOf(people) : handOverChoices(p, people);
    final picked = await showArkaSheet<String>(context, builder: (_) => BackupSheet(name: who, current: _backup, choices: choices));
    if (picked == null || !mounted) return;
    setState(() {
      _backup = picked.isEmpty ? null : picked;
      _backupTouched = true;
    });
  }

  Future<void> _archive(Person p) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final done = await showArkaSheet<String>(context, builder: (_) => ArchiveSheet(person: p));
    if (done == null) return;
    refreshPeople(container);
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _restore(Person p) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(peopleRepositoryProvider);
    final go = await confirmSheet(
      context,
      title: 'Restore ${p.name} to the team?',
      line: 'Back in the lists and pickers, with the roles they had. Their old leads and tasks stay with whoever took them.',
      yes: 'Restore ${p.name}',
    );
    if (!go) return;
    try {
      await repo.restore(p.id);
      refreshPeople(container);
      messenger.showSnackBar(SnackBar(content: Text('${p.name} is back in the team.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    }
  }

  Future<void> _delete(Person p) async {
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    final result = await showArkaSheet<String>(context, builder: (_) => DeleteSheet(person: p));
    if (result == 'archive') {
      if (mounted) await _archive(p);
      return;
    }
    if (result != 'deleted') return;
    refreshPeople(container);
    messenger.showSnackBar(SnackBar(content: Text('${p.name} deleted.')));
    router.go(widget.backPath);
  }

  @override
  Widget build(BuildContext context) {
    final peopleAsync = ref.watch(peopleProvider);
    final rolesAsync = ref.watch(rolesProvider);
    final catalogue = ref.watch(rightsCatalogueProvider).valueOrNull ?? const <RightInfo>[];
    final givenRights = ref.watch(personRightsProvider).valueOrNull ?? const <String, Set<String>>{};
    final canManage = (ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).contains('people.manage');
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final people = peopleAsync.valueOrNull;
    final roles = rolesAsync.valueOrNull;
    final wide = ArkaFrame.isWide(context);
    final error = peopleAsync.error ?? rolesAsync.error;

    Widget frame(String title, Widget body) => wide
        ? ArkaWinPage(children: [ArkaCrumb(first: widget.backWord, firstPath: widget.backPath, name: title), body])
        : ArkaPage(navBar: ArkaNavBar(title: title, back: widget.backWord), children: [body]);

    if (people == null || roles == null) {
      return frame(
        'Person',
        error != null
            ? ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.gold, text: PeopleRepository.explain(error), margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0))
            : const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: Center(child: CircularProgressIndicator(color: ArkaColors.tint))),
      );
    }
    Person? person;
    for (final p in people) {
      if (p.id == widget.staffId) person = p;
    }
    if (!_isNew && person == null) {
      return frame('Person', ArkaNote(icon: ArkaIcons.info, text: 'This person is no longer in the list.', margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0)));
    }
    _fill(person);

    final p = person;
    final savedRights = p == null ? const <String>{} : (givenRights[p.id] ?? const <String>{});
    if (_rightsTouched && _same(_rights, savedRights)) _rightsTouched = false;
    if (!_rightsTouched) _rights = {...savedRights};
    if (p != null) {
      if (_backupTouched && _backup == p.backupId) _backupTouched = false;
      if (!_backupTouched) _backup = p.backupId;
    }

    final isMe = p != null && p.id == meId;
    final archived = p?.archived ?? false;
    final canEdit = canManage && !archived;
    final title = _isNew ? 'New person' : p!.name;
    final onSave = canEdit && _changed(p, savedRights) && !_busy ? () => _save(p, savedRights) : null;
    String nameOf(String? id) => people.where((x) => x.id == id).map((x) => x.name).firstOrNull ?? 'someone';
    final who = p?.name ?? (_name.text.trim().isEmpty ? 'this person' : _name.text.trim());

    Widget roleSwitch(Role r) => ArkaSwitch(
          value: _roles.contains(r.id),
          onChanged: canEdit ? (v) => setState(() => v ? _roles.add(r.id) : _roles.remove(r.id)) : null,
        );
    final trackedSwitch = ArkaSwitch(value: _tracked, onChanged: canEdit ? (v) => setState(() => _tracked = v) : null);
    final awaySwitch = ArkaSwitch(value: _away, onChanged: canEdit ? (v) => setState(() => _away = v) : null);
    const trackedWords = ('Checks in every day', 'The selfie check-in, the late rule and the location trail during work hours');
    const awayWords = ('Away check-ins are approved', 'For the installation team on sites: no request to approve');

    // the rights given to this person alone, each with its one-line meaning from the rights table
    final personRights = [for (final r in catalogue) if (r.forPerson) r];
    Widget rightSwitch(RightInfo r) => ArkaSwitch(
          value: _rights.contains(r.key),
          onChanged: canEdit
              ? (v) => setState(() {
                    _rightsTouched = true;
                    if (v) {
                      _rights.add(r.key);
                    } else {
                      _rights.remove(r.key);
                    }
                  })
              : null,
        );
    const rightsCaption = 'These go with the person, not a role. Switch one off when it is no longer needed.';

    // leave cover
    final backupName = _backup == null ? null : nameOf(_backup);
    final onBackup = canEdit && _tracked ? () => _pickBackup(p, people) : null;
    const backupTitle = 'Backup for leave cover';
    final backupLine = _tracked ? 'Takes their calls on a day they do not check in' : 'Only for people who check in';
    final coverCaption = _tracked && backupName != null
        ? 'If $who has not checked in an hour after the office opens, the calls and WhatsApp follow-ups due that day go to $backupName until $who checks in.'
        : null;

    final fields = ArkaForm(
      margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        ArkaField(
          label: 'Full name',
          child: canEdit
              ? ArkaFieldText(controller: _name, hint: 'Full name', textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() {}))
              : Text(_name.text, style: ArkaType.fieldValue),
        ),
        if (_isNew)
          ArkaField(
            label: 'Mobile number',
            child: ArkaFieldText(controller: _phone, hint: '98370 12345', keyboardType: TextInputType.phone, onChanged: (_) => setState(() {})),
          ),
      ],
    );

    // the login and the phone, for a person in the team (an archived person keeps only their number here)
    final loginCells = p == null
        ? const <(IconData, ArkaTileColor, String, String?, VoidCallback?, bool)>[]
        : <(IconData, ArkaTileColor, String, String?, VoidCallback?, bool)>[
            (
              ArkaIcons.call,
              ArkaTileColor.green,
              p.phone ?? 'No phone number',
              p.phone == null ? 'Add it to make a login' : 'Mobile number; the login uses it',
              canEdit ? () => changePhoneFor(context, ref, p) : null,
              false,
            ),
            if (canEdit && !p.hasLogin && p.phone != null)
              (ArkaIcons.password, ArkaTileColor.yellow, 'Make a login', 'Arka makes a password to tell them', () => newPasswordFor(context, ref, staffId: p.id, name: p.name, makeLogin: true), false),
            if (canEdit && p.hasLogin)
              (ArkaIcons.lock, ArkaTileColor.blue, 'Set a new password', 'For a forgotten password', () => newPasswordFor(context, ref, staffId: p.id, name: p.name), false),
            if (canEdit && p.hasLogin && !isMe)
              (p.active ? ArkaIcons.close : ArkaIcons.check, p.active ? ArkaTileColor.red : ArkaTileColor.green, p.active ? 'Turn off the login' : 'Turn the login back on',
                  p.active ? 'Stops the login for now. To take someone out of the team, archive them.' : null, () => switchLoginFor(context, ref, p), p.active),
          ];

    // leaving the team: archive (or restore) and delete, for someone else, by People and roles
    final leaving = p == null || !canManage || isMe
        ? const <(IconData, ArkaTileColor, String, String, VoidCallback, bool)>[]
        : <(IconData, ArkaTileColor, String, String, VoidCallback, bool)>[
            if (!p.archived) (ArkaIcons.logOut, ArkaTileColor.orange, 'Archive ${p.name}', 'Out of every list and picker; the open work goes to someone else', () => _archive(p), false),
            if (p.archived) (ArkaIcons.refresh, ArkaTileColor.green, 'Restore to the team', 'Back in the lists and pickers, with their roles', () => _restore(p), false),
            (ArkaIcons.close, ArkaTileColor.red, 'Delete ${p.name}', 'Only for someone added by mistake, with no work at all', () => _delete(p), true),
          ];

    final archivedNote = p != null && p.archived
        ? ArkaNote(
            icon: ArkaIcons.info,
            kind: ArkaNoteKind.gold,
            strong: 'Archived on ${shortDate(p.archivedAt!)}${p.archivedBy == null ? '' : ' by ${nameOf(p.archivedBy)}'}.',
            text: 'Out of every list and picker. The name stays on the history.',
            margin: wide ? EdgeInsets.zero : const EdgeInsets.fromLTRB(16, 12, 16, 0),
          )
        : null;

    // an archived person: who they were and what they held, with Restore and Delete; nothing else changes
    if (p != null && p.archived) {
      final held = [for (final r in roles) if (p.roleIds.contains(r.id)) r];
      if (wide) {
        return ArkaWinPage(children: [
          ArkaCrumb(first: widget.backWord, firstPath: widget.backPath, name: title),
          ArkaTop(title: title, sub: p.roles.isEmpty ? 'No role' : p.roles.join(', '), actions: [LoginTag(person: p)]),
          archivedNote!,
          ArkaWinColumns(flex: const [2, 3], children: [
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ArkaWinCard(children: [
                Row(children: [
                  PersonAvatar(staffId: p.id, name: p.name, diameter: 72, fontSize: 24),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(p.name, style: ArkaType.profileName),
                      Text(p.phone ?? 'No phone number', style: ArkaType.small),
                    ]),
                  ),
                ]),
              ]),
              if (leaving.isNotEmpty) ...[
                const SizedBox(height: 16),
                ArkaWinCard(title: 'Leaving the team', children: [
                  ArkaRows(children: [
                    for (final c in leaving) ArkaRow(leading: ArkaTile(icon: c.$1, color: c.$2), title: c.$3, subtitle: c.$4, trailing: const ArkaChevron(), onTap: c.$5),
                  ]),
                ]),
              ],
            ]),
            ArkaWinCard(title: 'Roles they held', children: [
              ArkaRows(children: [
                if (held.isEmpty) const ArkaRow(title: 'No role', minHeight: 44),
                for (final r in held) ArkaRow(leading: _RoleTile(role: r), title: r.name, subtitle: rightsSummary(r, catalogue)),
              ]),
            ]),
          ]),
        ]);
      }
      return ArkaPage(
        navBar: ArkaNavBar(back: widget.backWord),
        children: [
          ArkaCard(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
            child: Column(children: [
              PersonAvatar(staffId: p.id, name: p.name, diameter: 96, fontSize: 32),
              Padding(padding: const EdgeInsets.only(top: 14), child: Text(p.name, style: ArkaType.profileName, textAlign: TextAlign.center)),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text([if (p.roles.isNotEmpty) p.roles.join(', '), p.phone ?? 'No phone number'].join(' · '), style: ArkaType.sub, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 10),
              LoginTag(person: p),
            ]),
          ),
          archivedNote!,
          const ArkaLabel('Roles they held'),
          ArkaGroup(children: [
            if (held.isEmpty) const ArkaCell(title: 'No role'),
            for (final r in held) ArkaCell(leading: _RoleTile(role: r), title: r.name, subtitle: rightsSummary(r, catalogue)),
          ]),
          if (leaving.isNotEmpty) ...[
            const ArkaLabel('Leaving the team'),
            ArkaGroup(children: [
              for (final c in leaving)
                ArkaCell(
                  leading: ArkaTile(icon: c.$1, color: c.$2),
                  title: c.$3,
                  titleStyle: c.$6 ? ArkaType.title.copyWith(color: ArkaColors.late) : null,
                  subtitle: c.$4,
                  chevron: !c.$6,
                  onTap: c.$5,
                ),
            ]),
          ],
        ],
      );
    }

    if (wide) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: widget.backWord, firstPath: widget.backPath, name: title),
        ArkaTop(
          title: title,
          sub: _isNew ? 'Their name, roles and whether they check in. The login comes after.' : (p!.roles.isEmpty ? 'No role yet' : p.roles.join(', ')),
          actions: [
            if (p != null) LoginTag(person: p),
            if (canEdit) ArkaButton(_isNew ? 'Add to the team' : 'Save', small: true, onPressed: onSave),
          ],
        ),
        ArkaWinColumns(flex: const [2, 3], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (p != null) ...[
              ArkaWinCard(children: [
                Row(children: [
                  ProfilePhoto(name: p.name, person: p, me: isMe, canChange: canEdit || isMe, diameter: 72),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(p.name, style: ArkaType.profileName),
                      Text(p.phone ?? 'No phone number', style: ArkaType.small),
                    ]),
                  ),
                ]),
              ]),
              const SizedBox(height: 16),
            ],
            fields,
            if (loginCells.isNotEmpty) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'Login', children: [
                ArkaRows(children: [
                  for (final c in loginCells)
                    ArkaRow(
                      leading: ArkaTile(icon: c.$1, color: c.$2),
                      title: c.$3,
                      subtitle: c.$4,
                      trailing: c.$5 == null ? null : const ArkaChevron(),
                      onTap: c.$5,
                    ),
                ]),
              ]),
            ],
            if (leaving.isNotEmpty) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'Leaving the team', children: [
                ArkaRows(children: [
                  for (final c in leaving) ArkaRow(leading: ArkaTile(icon: c.$1, color: c.$2), title: c.$3, subtitle: c.$4, trailing: const ArkaChevron(), onTap: c.$5),
                ]),
              ]),
            ],
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaWinCard(title: 'Roles', children: [
              ArkaRows(children: [
                for (final r in roles)
                  ArkaRow(
                    leading: _RoleTile(role: r),
                    title: r.name,
                    subtitle: rightsSummary(r, catalogue),
                    trailing: roleSwitch(r),
                    minHeight: 52,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('One person can hold more than one role, with the rights of both.', style: ArkaType.tiny),
            ]),
            if (personRights.isNotEmpty) ...[
              const SizedBox(height: 16),
              ArkaWinCard(title: 'For this person only', children: [
                ArkaRows(children: [
                  for (final r in personRights)
                    ArkaRow(title: r.label, subtitle: r.detail, trailing: rightSwitch(r), minHeight: 52, padding: const EdgeInsets.symmetric(vertical: 8)),
                ]),
                const SizedBox(height: 8),
                Text(rightsCaption, style: ArkaType.tiny),
              ]),
            ],
            const SizedBox(height: 16),
            ArkaWinCard(title: 'Attendance', children: [
              ArkaRows(children: [
                ArkaRow(title: trackedWords.$1, subtitle: trackedWords.$2, trailing: trackedSwitch),
                ArkaRow(title: awayWords.$1, subtitle: awayWords.$2, trailing: awaySwitch),
                ArkaRow(
                  title: backupTitle,
                  subtitle: backupLine,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(backupName ?? 'None', style: ArkaType.small),
                    if (onBackup != null) ...[const SizedBox(width: 6), const ArkaChevron()],
                  ]),
                  onTap: onBackup,
                ),
              ]),
              if (coverCaption != null) ...[const SizedBox(height: 8), Text(coverCaption, style: ArkaType.tiny)],
            ]),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(
        title: _isNew ? title : null,
        back: widget.backWord,
        actions: [if (canEdit) _SaveWord(label: _isNew ? 'Add' : 'Save', onTap: onSave)],
      ),
      children: [
        if (p != null)
          ArkaCard(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
            child: Column(children: [
              ProfilePhoto(name: p.name, person: p, me: isMe, canChange: canEdit || isMe),
              Padding(padding: const EdgeInsets.only(top: 14), child: Text(p.name, style: ArkaType.profileName, textAlign: TextAlign.center)),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text([if (p.roles.isNotEmpty) p.roles.join(', '), p.phone ?? 'No phone number'].join(' · '), style: ArkaType.sub, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 10),
              LoginTag(person: p),
            ]),
          ),
        ArkaLabel(_isNew ? 'Who' : 'Name', first: _isNew),
        fields,
        if (_isNew) const ArkaCaption('The login uses the mobile number. It can come later.'),
        const ArkaLabel('Roles'),
        ArkaGroup(children: [
          for (final r in roles) ArkaCell(leading: _RoleTile(role: r), title: r.name, subtitle: rightsSummary(r, catalogue), trailing: roleSwitch(r)),
        ]),
        const ArkaCaption('One person can hold more than one role, with the rights of both.'),
        if (personRights.isNotEmpty) ...[
          const ArkaLabel('For this person only'),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final r in personRights) ArkaCell(title: r.label, subtitle: r.detail, trailing: rightSwitch(r)),
          ]),
          const ArkaCaption(rightsCaption),
        ],
        const ArkaLabel('Attendance'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: trackedWords.$1, subtitle: trackedWords.$2, trailing: trackedSwitch),
          ArkaCell(title: awayWords.$1, subtitle: awayWords.$2, trailing: awaySwitch),
          ArkaCell(title: backupTitle, subtitle: backupLine, value: backupName ?? 'None', chevron: onBackup != null, onTap: onBackup),
        ]),
        if (coverCaption != null) ArkaCaption(coverCaption),
        if (loginCells.isNotEmpty) ...[
          const ArkaLabel('Login'),
          ArkaGroup(children: [
            for (final c in loginCells)
              ArkaCell(
                leading: ArkaTile(icon: c.$1, color: c.$2),
                title: c.$3,
                titleStyle: c.$6 ? ArkaType.title.copyWith(color: ArkaColors.late) : null,
                subtitle: c.$4,
                chevron: c.$5 != null && !c.$6,
                onTap: c.$5,
              ),
          ]),
        ],
        if (leaving.isNotEmpty) ...[
          const ArkaLabel('Leaving the team'),
          ArkaGroup(children: [
            for (final c in leaving)
              ArkaCell(
                leading: ArkaTile(icon: c.$1, color: c.$2),
                title: c.$3,
                titleStyle: c.$6 ? ArkaType.title.copyWith(color: ArkaColors.late) : null,
                subtitle: c.$4,
                chevron: !c.$6,
                onTap: c.$5,
              ),
          ]),
        ],
        if (_isNew && canEdit)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: ArkaButton('Add to the team', block: true, onPressed: onSave),
          ),
      ],
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({required this.role});

  final Role role;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = roleLook(role.key);
    return ArkaTile(icon: icon, color: color);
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
