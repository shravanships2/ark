import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import 'people_repository.dart';

/// A yes or no sheet before a login changes.
Future<bool> confirmSheet(BuildContext context, {required String title, required String line, required String yes}) async {
  final ok = await showArkaSheet<bool>(
    context,
    builder: (sheet) => ArkaSheet(
      title: title,
      subtitle: line,
      scrollable: false,
      children: [
        const ArkaGap(18),
        ArkaActions(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          ArkaButton(yes, block: true, onPressed: () => Navigator.pop(sheet, true)),
          ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
        ]),
      ],
    ),
  );
  return ok == true;
}

/// Makes a login, or sets a new password, and shows the password once so Shravan can pass it on.
Future<void> newPasswordFor(BuildContext context, WidgetRef ref, {required String staffId, required String name, bool makeLogin = false}) async {
  // Taken before any wait: the screen may change while the server works.
  final repo = ref.read(peopleRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final go = await confirmSheet(
    context,
    title: makeLogin ? 'Make a login for $name?' : 'Set a new password for $name?',
    line: 'Arka makes a password for you to tell them. It stays their password until you set a new one.',
    yes: makeLogin ? 'Make the login' : 'Set a new password',
  );
  if (!go) return;
  try {
    final password = await repo.loginAction(makeLogin ? 'create_login' : 'set_password', staffId);
    refreshPeople(container);
    container.invalidate(passwordRequestsProvider);
    if (password == null || !context.mounted) return;
    await showArkaSheet<void>(context, builder: (sheet) => _PasswordShown(name: name, password: password));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
  }
}

/// Adds or changes a phone number. A person who already has a login gets a new password too, because
/// the login moves to the new number.
Future<void> changePhoneFor(BuildContext context, WidgetRef ref, Person person) async {
  final repo = ref.read(peopleRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final phone = await showArkaSheet<String>(context, builder: (sheet) => _PhoneSheet(person: person));
  if (phone == null) return;
  try {
    await repo.setPhone(person.id, phone);
    refreshPeople(container);
    if (!person.hasLogin) {
      messenger.showSnackBar(SnackBar(content: Text('Phone number saved for ${person.name}.')));
      return;
    }
    final password = await repo.loginAction('set_password', person.id);
    refreshPeople(container);
    if (password == null || !context.mounted) return;
    await showArkaSheet<void>(context, builder: (sheet) => _PasswordShown(name: person.name, password: password));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
  }
}

/// Turns a login off (someone who left) or on again.
Future<void> switchLoginFor(BuildContext context, WidgetRef ref, Person person) async {
  final repo = ref.read(peopleRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final turnOff = person.active;
  final go = await confirmSheet(
    context,
    title: turnOff ? 'Turn off the login for ${person.name}?' : 'Turn the login for ${person.name} back on?',
    line: turnOff ? 'They can no longer log in or see anything. Their past work stays.' : 'They can log in again with their last password.',
    yes: turnOff ? 'Turn off the login' : 'Turn the login on',
  );
  if (!go) return;
  try {
    await repo.loginAction(turnOff ? 'turn_off' : 'turn_on', person.id);
    refreshPeople(container);
    messenger.showSnackBar(SnackBar(content: Text(turnOff ? 'Login turned off.' : 'Login turned on.')));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(PeopleRepository.explain(e))));
  }
}

class _PasswordShown extends StatelessWidget {
  const _PasswordShown({required this.name, required this.password});

  final String name;
  final String password;

  @override
  Widget build(BuildContext context) {
    return ArkaSheet(
      title: 'New password for $name',
      subtitle: 'Tell $name this password on a call or in person. It stays their password until you set a new one here.',
      scrollable: false,
      children: [
        const ArkaGap(16),
        ArkaCard(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Center(child: SelectableText(password, style: ArkaType.largeTitle.copyWith(letterSpacing: 1))),
        ),
        ArkaActions(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), columns: 2, children: [
          ArkaButton(
            'Copy',
            icon: ArkaIcons.document,
            kind: ArkaButtonKind.tint,
            block: true,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: password));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password copied.')));
              }
            },
          ),
          ArkaButton('Done', block: true, onPressed: () => Navigator.pop(context)),
        ]),
      ],
    );
  }
}

class _PhoneSheet extends StatefulWidget {
  const _PhoneSheet({required this.person});

  final Person person;

  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}

class _PhoneSheetState extends State<_PhoneSheet> {
  late final TextEditingController _phone = TextEditingController(text: widget.person.phone ?? '');
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final phone = cleanMobile(_phone.text);
    if (phone == null) {
      setState(() => _error = 'Enter a 10-digit mobile number.');
      return;
    }
    Navigator.pop(context, phone);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: p.phone == null ? 'Phone number for ${p.name}' : 'New phone number for ${p.name}',
        subtitle: p.hasLogin ? 'The login moves to the new number, with a new password to tell them.' : 'The login uses this number.',
        children: [
          const ArkaGap(16),
          ArkaForm(children: [
            ArkaField(
              label: 'Mobile number',
              child: TextField(
                controller: _phone,
                autofocus: true,
                keyboardType: TextInputType.phone,
                onSubmitted: (_) => _save(),
                style: ArkaType.fieldValue,
                cursorColor: ArkaColors.tint,
                decoration: InputDecoration(
                  isCollapsed: true,
                  isDense: true,
                  border: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                  hintText: '98370 12345',
                  hintStyle: ArkaType.fieldPlaceholder,
                ),
              ),
            ),
          ]),
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(32, 8, 16, 0), child: Text(_error!, style: ArkaType.subRed)),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), children: [
            ArkaButton('Save', block: true, onPressed: _save),
            ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}

/// A 10-digit Indian mobile number from whatever was typed (+91, spaces, a leading 0), or null.
String? cleanMobile(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(digits) ? digits : null;
}
