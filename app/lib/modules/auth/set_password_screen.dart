import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';

/// Change your own password, from More. Since request R95 (7 Dec 2026) only whoever manages people has
/// the row: everyone else's password is set in People and stays until it is set again there. The forced
/// form (a temporary password to replace at the first login) is no longer reached.
class SetPasswordScreen extends StatefulWidget {
  const SetPasswordScreen({super.key, required this.forced});

  /// True right after logging in with a temporary password: no way past it but choosing one.
  final bool forced;

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final password = _password.text;
    if (password.length < 8) {
      setState(() => _error = 'Use at least 8 characters.');
      return;
    }
    if (password != _again.text) {
      setState(() => _error = 'The two passwords are not the same.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.updateUser(UserAttributes(password: password, data: {'temp_password': false}));
      if (!mounted) return;
      if (widget.forced) {
        context.go('/home');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed.')));
        context.pop();
      }
    } on AuthRetryableFetchException {
      if (mounted) setState(() => _error = 'Could not reach Arka. Check the network and try again.');
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not reach Arka. Check the network and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.forced ? 'Choose your password' : 'Change password'),
        automaticallyImplyLeading: !widget.forced,
        actions: [
          if (widget.forced)
            TextButton(onPressed: () => Supabase.instance.client.auth.signOut(), child: const Text('Log out')),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
            if (widget.forced)
              const Note(icon: Icons.key_outlined, text: 'You logged in with a password Shravan gave you. Choose your own to carry on.'),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: !_show,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'New password',
                helperText: 'At least 8 characters',
                suffixIcon: IconButton(
                  icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                  onPressed: () => setState(() => _show = !_show),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _again,
              obscureText: !_show,
              onSubmitted: (_) => _save(),
              decoration: const InputDecoration(labelText: 'The same password again'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: const TextStyle(color: ArkaColors.late)),
              ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving' : 'Save my password')),
          ]),
        ),
      ),
    );
  }
}
