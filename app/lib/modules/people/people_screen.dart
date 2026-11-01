import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import 'people_actions.dart';
import 'people_repository.dart';

/// People: everyone in the team, their roles and their login. Shravan (CEO) makes logins, sets new
/// passwords and turns logins off here. The roles editor comes next in this sprint.
class PeopleScreen extends ConsumerWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canManage = rights.contains('people.manage');
    final me = ref.watch(meProvider).valueOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('People')),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(peopleProvider);
          try {
            await ref.read(peopleProvider.future);
          } catch (_) {
            // the list shows the error itself
          }
        },
        child: ref.watch(peopleProvider).when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => ListView(children: [Note(icon: Icons.wifi_off_rounded, text: PeopleRepository.explain(e), gold: true)]),
              data: (people) => ListView(padding: const EdgeInsets.only(bottom: 24), children: [
                if (!canManage)
                  const Note(icon: Icons.info_outline, text: 'Only Shravan (CEO) can change logins. You can see who is in the team.'),
                const SectionLabel('The team'),
                Group(children: [
                  for (final p in people)
                    Cell(
                      icon: p.active ? Icons.person_outline : Icons.person_off_outlined,
                      tile: p.active ? ArkaColors.mint : ArkaColors.waitBg,
                      iconColor: p.active ? ArkaColors.tintDark : ArkaColors.wait,
                      title: p.name,
                      subtitle: [
                        if (p.roles.isNotEmpty) p.roles.join(', '),
                        p.phone ?? 'No phone number',
                      ].join(', '),
                      trailing: _Status(person: p),
                      onTap: canManage ? () => _actions(context, ref, p, isMe: p.id == me?.id) : null,
                    ),
                ]),
              ]),
            ),
      ),
    );
  }

  void _actions(BuildContext context, WidgetRef ref, Person p, {required bool isMe}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) {
        void run(Future<void> Function() action) {
          Navigator.pop(sheet);
          action();
        }

        return SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(p.phone ?? 'No phone number')),
            ListTile(
              leading: const Icon(Icons.phone_outlined),
              title: Text(p.phone == null ? 'Add a phone number' : 'Change the phone number'),
              onTap: () => run(() => changePhoneFor(context, ref, p)),
            ),
            if (!p.hasLogin && p.phone != null)
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: const Text('Make a login'),
                onTap: () => run(() => newPasswordFor(context, ref, staffId: p.id, name: p.name, makeLogin: true)),
              ),
            if (p.hasLogin)
              ListTile(
                leading: const Icon(Icons.lock_reset),
                title: const Text('Set a new password'),
                subtitle: const Text('For a forgotten password'),
                onTap: () => run(() => newPasswordFor(context, ref, staffId: p.id, name: p.name)),
              ),
            if (p.hasLogin && !isMe)
              ListTile(
                leading: Icon(p.active ? Icons.block : Icons.check_circle_outline, color: p.active ? ArkaColors.late : ArkaColors.ok),
                title: Text(p.active ? 'Turn off the login' : 'Turn the login back on'),
                onTap: () => run(() => switchLoginFor(context, ref, p)),
              ),
            const SizedBox(height: 8),
          ]),
        );
      },
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.person});

  final Person person;

  @override
  Widget build(BuildContext context) {
    final (String text, Color fg, Color bg) = !person.active
        ? ('Turned off', ArkaColors.late, ArkaColors.lateBg)
        : person.hasLogin
            ? ('Can log in', ArkaColors.ok, ArkaColors.okBg)
            : ('No login', ArkaColors.wait, ArkaColors.waitBg);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}
