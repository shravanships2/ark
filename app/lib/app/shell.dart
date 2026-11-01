import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/ui/arka_ui.dart';
import '../modules/attendance/attendance_repository.dart';
import '../modules/people/people_repository.dart';

/// How many things sit on Needs attention, for the red count in the sidebar. Null until the Needs
/// attention module exists (then it replaces this provider); null hides the count.
final attentionCountProvider = Provider<int?>((ref) => null);

/// The two frames of the app. Phone (under 900 px): the five tabs at the bottom, the page scrolling
/// under them. Windows (900 px and wider): the sidebar on the left with the five groups of pages and
/// the signed-in person at the bottom, the page on the right.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  /// The phone's tabs, as Main.dc.html draws them.
  static const List<ArkaTab> tabs = [
    ArkaTab(icon: ArkaIcons.home, label: 'Home', path: '/home'),
    ArkaTab(icon: ArkaIcons.myDay, label: 'My Day', path: '/my-day'),
    ArkaTab(icon: ArkaIcons.leads, label: 'Leads', path: '/leads'),
    ArkaTab(icon: ArkaIcons.jobs, label: 'Jobs', path: '/jobs'),
    ArkaTab(icon: ArkaIcons.more, label: 'More', path: '/more'),
  ];

  /// The sidebar's five groups, as the Windows boards draw them. My Day and People are the app's own
  /// pages that the boards reach another way; here they sit in Work and Team.
  static List<ArkaSideGroup> sideGroups({int? attention, bool people = false}) => [
        ArkaSideGroup('Work', [
          const ArkaSideLink(icon: ArkaIcons.home, label: 'Home', path: '/home'),
          const ArkaSideLink(icon: ArkaIcons.myDay, label: 'My Day', path: '/my-day'),
          const ArkaSideLink(icon: ArkaIcons.jobs, label: 'Jobs', path: '/jobs'),
          const ArkaSideLink(icon: ArkaIcons.leads, label: 'Leads', path: '/leads'),
          const ArkaSideLink(icon: ArkaIcons.visits, label: 'Visits', path: '/visits'),
          const ArkaSideLink(icon: ArkaIcons.quotes, label: 'Quotes', path: '/quotes'),
          ArkaSideLink(icon: ArkaIcons.attention, label: 'Needs attention', path: '/attention', badge: attention),
        ]),
        const ArkaSideGroup('Money', [
          ArkaSideLink(icon: ArkaIcons.money, label: 'Money', path: '/money'),
          ArkaSideLink(icon: ArkaIcons.bank, label: 'Bank desk', path: '/bank'),
        ]),
        const ArkaSideGroup('Operations', [
          ArkaSideLink(icon: ArkaIcons.discom, label: 'DISCOM desk', path: '/discom'),
          ArkaSideLink(icon: ArkaIcons.serials, label: 'Serials and dispatch', path: '/serials'),
        ]),
        ArkaSideGroup('Team', [
          const ArkaSideLink(icon: ArkaIcons.salesTeam, label: 'Sales team', path: '/team'),
          const ArkaSideLink(icon: ArkaIcons.attendance, label: 'Attendance', path: '/attendance'),
          const ArkaSideLink(icon: ArkaIcons.calls, label: 'Calls', path: '/calls'),
          if (people) const ArkaSideLink(icon: ArkaIcons.people, label: 'People', path: '/more/people'),
        ]),
        const ArkaSideGroup('Settings', [
          ArkaSideLink(icon: ArkaIcons.settings, label: 'Roles and Settings', path: '/settings'),
        ]),
      ];

  int get _tabIndex {
    final i = tabs.indexWhere((t) => location == t.path || location.startsWith('${t.path}/'));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = MediaQuery.sizeOf(context).width >= ArkaFrame.breakpoint;
    if (wide) {
      final me = ref.watch(meProvider).valueOrNull;
      final person = ref.watch(myPersonProvider).valueOrNull;
      final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
      final attention = ref.watch(attentionCountProvider);
      return ArkaFrame(
        wide: true,
        child: Scaffold(
          backgroundColor: ArkaColors.bg,
          body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaSidebar(
              groups: sideGroups(attention: attention, people: rights.contains('people.manage') || rights.contains('team.follow')),
              location: location,
              onGo: (path) => context.go(path),
              name: me?.name,
              role: person == null || person.roles.isEmpty ? null : person.roles.first,
              onMe: () => context.go('/more'),
            ),
            Expanded(child: child),
          ]),
        ),
      );
    }
    return ArkaFrame(
      wide: false,
      child: Scaffold(
        backgroundColor: ArkaColors.bg,
        extendBody: true,
        body: child,
        bottomNavigationBar: ArkaTabBar(tabs: tabs, index: _tabIndex, onTap: (i) => context.go(tabs[i].path)),
      ),
    );
  }
}
