import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/env.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';

/// More: your profile, your password, People for those who manage logins, and log out.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Group(children: [
          Cell(icon: Icons.person_outline, title: me?.name ?? 'Profile', subtitle: 'Your photo and details'),
          Cell(
            icon: Icons.key_outlined,
            title: 'Change password',
            trailing: const Icon(Icons.chevron_right, color: Color(0xFFC7C7CC)),
            onTap: () => context.push('/more/password'),
          ),
        ]),
        if (rights.contains('people.manage') || rights.contains('team.follow')) ...[
          const SizedBox(height: 16),
          Group(children: [
            Cell(
              icon: Icons.groups_outlined,
              title: 'People',
              subtitle: rights.contains('people.manage') ? 'Logins, new passwords, phone numbers' : 'Who is in the team',
              trailing: const Icon(Icons.chevron_right, color: Color(0xFFC7C7CC)),
              onTap: () => context.push('/more/people'),
            ),
          ]),
        ],
        const SizedBox(height: 16),
        Group(children: [
          Cell(
            icon: Icons.logout,
            title: 'Log out',
            tile: ArkaColors.lateBg,
            iconColor: ArkaColors.late,
            onTap: () => Supabase.instance.client.auth.signOut(),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 20),
          child: Text(Env.build.isEmpty ? 'Arka' : 'Arka, build ${Env.build}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: ArkaColors.ink3)),
        ),
      ]),
    );
  }
}
