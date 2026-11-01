import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import 'people_repository.dart';

/// Makes a login, or sets a new password, and shows the password once so Shravan can pass it on.
Future<void> newPasswordFor(BuildContext context, WidgetRef ref, {required String staffId, required String name, bool makeLogin = false}) async {
  // Taken before any wait: the screen may change while the server works.
  final repo = ref.read(peopleRepositoryProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(makeLogin ? 'Make a login for $name?' : 'Set a new password for $name?'),
      content: const Text('Arka makes a password for you to tell them. They choose their own when they log in.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(makeLogin ? 'Make login' : 'Set password')),
      ],
    ),
  );
  if (go != true) return;
  try {
    final password = await repo.loginAction(makeLogin ? 'create_login' : 'set_password', staffId);
    container.invalidate(peopleProvider);
    container.invalidate(passwordRequestsProvider);
    if (password == null) return;
    if (!context.mounted) return;
    await showDialog<void>(context: context, builder: (context) => _PasswordShown(name: name, password: password));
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
  final phone = await showDialog<String>(context: context, builder: (context) => _PhoneDialog(person: person));
  if (phone == null) return;
  try {
    await repo.setPhone(person.id, phone);
    container.invalidate(peopleProvider);
    if (!person.hasLogin) {
      messenger.showSnackBar(SnackBar(content: Text('Phone number saved for ${person.name}.')));
      return;
    }
    final password = await repo.loginAction('set_password', person.id);
    container.invalidate(peopleProvider);
    if (password == null) return;
    if (!context.mounted) return;
    await showDialog<void>(context: context, builder: (context) => _PasswordShown(name: person.name, password: password));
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
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(turnOff ? 'Turn off the login for ${person.name}?' : 'Turn the login for ${person.name} back on?'),
      content: Text(turnOff
          ? 'They can no longer log in or see anything. Their past work stays.'
          : 'They can log in again with their last password.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(turnOff ? 'Turn off' : 'Turn on')),
      ],
    ),
  );
  if (go != true) return;
  try {
    await repo.loginAction(turnOff ? 'turn_off' : 'turn_on', person.id);
    container.invalidate(peopleProvider);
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
    return AlertDialog(
      title: Text('New password for $name'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        SelectableText(password, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: 1)),
        const SizedBox(height: 12),
        Text('Tell $name this password on a call or in person. It works once: at the next login they choose their own.',
            style: const TextStyle(color: ArkaColors.ink2)),
      ]),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: password));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password copied.')));
            }
          },
          child: const Text('Copy'),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Done')),
      ],
    );
  }
}

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog({required this.person});

  final Person person;

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  late final TextEditingController _phone = TextEditingController(text: widget.person.phone ?? '');
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final phone = digits.length == 12 && digits.startsWith('91') ? digits.substring(2) : digits;
    if (!RegExp(r'^[6-9][0-9]{9}$').hasMatch(phone)) {
      setState(() => _error = 'Enter a 10-digit mobile number.');
      return;
    }
    Navigator.pop(context, phone);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.person.phone == null ? 'Phone number for ${widget.person.name}' : 'New phone number for ${widget.person.name}'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(
          controller: _phone,
          autofocus: true,
          keyboardType: TextInputType.phone,
          onSubmitted: (_) => _save(),
          decoration: InputDecoration(labelText: 'Mobile number', errorText: _error),
        ),
        if (widget.person.hasLogin)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Their login moves to the new number, with a new password to tell them.',
                style: TextStyle(color: ArkaColors.ink2)),
          ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Not now')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
