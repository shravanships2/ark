import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../settings/settings_words.dart';
import 'people_actions.dart';
import 'people_photo.dart';
import 'people_repository.dart';

/// One person: their photo, name, roles, attendance and login. [staffId] null adds a new person to the
/// team (name, phone, roles, whether they check in). [base] is the list this page opens from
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

class _PersonScreenState extends ConsumerState<PersonScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  Set<String> _roles = {};
  bool _tracked = true;
  bool _away = false;
  bool _ready = false;
  bool _busy = false;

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

  bool _changed(Person? p) {
    if (_isNew) return _name.text.trim().isNotEmpty && _roles.isNotEmpty;
    return p != null && (_rolesChanged(p) || _detailsChanged(p));
  }

  Future<void> _save(Person? p) async {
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
      refreshPeople(container);
      messenger.showSnackBar(const SnackBar(content: Text('Saved.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final peopleAsync = ref.watch(peopleProvider);
    final rolesAsync = ref.watch(rolesProvider);
    final catalogue = ref.watch(rightsCatalogueProvider).valueOrNull ?? const <RightInfo>[];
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
    final isMe = p != null && p.id == meId;
    final title = _isNew ? 'New person' : p!.name;
    final onSave = canManage && _changed(p) && !_busy ? () => _save(p) : null;

    Widget roleSwitch(Role r) => ArkaSwitch(
          value: _roles.contains(r.id),
          onChanged: canManage ? (v) => setState(() => v ? _roles.add(r.id) : _roles.remove(r.id)) : null,
        );
    final trackedSwitch = ArkaSwitch(value: _tracked, onChanged: canManage ? (v) => setState(() => _tracked = v) : null);
    final awaySwitch = ArkaSwitch(value: _away, onChanged: canManage ? (v) => setState(() => _away = v) : null);
    const trackedWords = ('Checks in every day', 'The selfie check-in, the late rule and the location trail during work hours');
    const awayWords = ('Away check-ins are approved', 'For the installation team on sites: no request to Shravan');

    final fields = ArkaForm(
      margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
      children: [
        ArkaField(
          label: 'Full name',
          child: canManage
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

    // the login and the phone, for a person already in the team
    final loginCells = p == null
        ? const <(IconData, ArkaTileColor, String, String?, VoidCallback?, bool)>[]
        : <(IconData, ArkaTileColor, String, String?, VoidCallback?, bool)>[
            (
              ArkaIcons.call,
              ArkaTileColor.green,
              p.phone ?? 'No phone number',
              p.phone == null ? 'Add it to make a login' : 'Mobile number; the login uses it',
              canManage ? () => changePhoneFor(context, ref, p) : null,
              false,
            ),
            if (canManage && !p.hasLogin && p.phone != null)
              (ArkaIcons.password, ArkaTileColor.yellow, 'Make a login', 'Arka makes a password to tell them', () => newPasswordFor(context, ref, staffId: p.id, name: p.name, makeLogin: true), false),
            if (canManage && p.hasLogin)
              (ArkaIcons.lock, ArkaTileColor.blue, 'Set a new password', 'For a forgotten password', () => newPasswordFor(context, ref, staffId: p.id, name: p.name), false),
            if (canManage && p.hasLogin && !isMe)
              (p.active ? ArkaIcons.close : ArkaIcons.check, p.active ? ArkaTileColor.red : ArkaTileColor.green, p.active ? 'Turn off the login' : 'Turn the login back on',
                  p.active ? 'For someone who left. Their past work stays.' : null, () => switchLoginFor(context, ref, p), p.active),
          ];

    if (wide) {
      return ArkaWinPage(children: [
        ArkaCrumb(first: widget.backWord, firstPath: widget.backPath, name: title),
        ArkaTop(
          title: title,
          sub: _isNew ? 'Their name, roles and whether they check in. The login comes after.' : (p!.roles.isEmpty ? 'No role yet' : p.roles.join(', ')),
          actions: [
            if (p != null) LoginTag(person: p),
            if (canManage) ArkaButton(_isNew ? 'Add to the team' : 'Save', small: true, onPressed: onSave),
          ],
        ),
        ArkaWinColumns(flex: const [2, 3], children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (p != null) ...[
              ArkaWinCard(children: [
                Row(children: [
                  ProfilePhoto(name: p.name, person: p, me: isMe, canChange: canManage || isMe, diameter: 72),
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
            const SizedBox(height: 16),
            ArkaWinCard(title: 'Attendance', children: [
              ArkaRows(children: [
                ArkaRow(title: trackedWords.$1, subtitle: trackedWords.$2, trailing: trackedSwitch),
                ArkaRow(title: awayWords.$1, subtitle: awayWords.$2, trailing: awaySwitch),
              ]),
            ]),
          ]),
        ]),
      ]);
    }

    return ArkaPage(
      navBar: ArkaNavBar(
        title: _isNew ? title : null,
        back: widget.backWord,
        actions: [if (canManage) _SaveWord(label: _isNew ? 'Add' : 'Save', onTap: onSave)],
      ),
      children: [
        if (p != null)
          ArkaCard(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
            child: Column(children: [
              ProfilePhoto(name: p.name, person: p, me: isMe, canChange: canManage || isMe),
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
        const ArkaLabel('Attendance'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: trackedWords.$1, subtitle: trackedWords.$2, trailing: trackedSwitch),
          ArkaCell(title: awayWords.$1, subtitle: awayWords.$2, trailing: awaySwitch),
        ]),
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
        if (_isNew && canManage)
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
