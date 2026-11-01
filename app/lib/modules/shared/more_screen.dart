import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';

/// More: your profile, and log out. Roles and Settings arrive later in this sprint.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(meProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(children: [
        Group(children: [
          Cell(icon: Icons.person_outline, title: me?.name ?? 'Profile', subtitle: 'Your photo and details'),
        ]),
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
      ]),
    );
  }
}
