import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/theme/tokens.dart';

/// Staff log in with the office phone number and the password Shravan gave them.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final phone = digits.length == 12 && digits.startsWith('91') ? digits.substring(2) : digits;
    if (phone.length != 10 || _password.text.isEmpty) {
      setState(() => _error = 'Enter your 10-digit phone number and your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(email: Env.loginEmailFor(phone), password: _password.text);
    } on AuthRetryableFetchException {
      // no network, or the server is busy: not a wrong password
      if (mounted) setState(() => _error = 'Could not reach Arka. Check the network and try again.');
    } on AuthException {
      if (mounted) setState(() => _error = 'That phone number and password do not match. Ask Shravan if you forgot it.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not reach Arka. Check the network and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(24), children: [
              const CircleAvatar(radius: 34, backgroundColor: ArkaColors.tint, child: Icon(Icons.wb_sunny, color: Colors.white, size: 34)),
              const SizedBox(height: 14),
              const Text('Arka', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
              const Text('ST Green Energy', textAlign: TextAlign.center, style: TextStyle(color: ArkaColors.ink2)),
              const SizedBox(height: 28),
              TextField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                decoration: const InputDecoration(labelText: 'Phone number'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _logIn(),
                decoration: const InputDecoration(labelText: 'Password'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, style: const TextStyle(color: ArkaColors.late)),
                ),
              const SizedBox(height: 20),
              FilledButton(onPressed: _busy ? null : _logIn, child: Text(_busy ? 'Logging in' : 'Log in')),
            ]),
          ),
        ),
      ),
    );
  }
}
