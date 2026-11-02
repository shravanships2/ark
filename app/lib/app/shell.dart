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

  /// The sidebar's five groups, as the Windows boards draw them. My Day opens from Home (the day's
  /// numbers and Your day) and People from the profile (the person at the bottom), as on the boards.
  static List<ArkaSideGroup> sideGroups({int? attention}) => [
        ArkaSideGroup('Work', [
          const ArkaSideLink(icon: ArkaIcons.home, label: 'Home', path: '/home'),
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
        const ArkaSideGroup('Team', [
          ArkaSideLink(icon: ArkaIcons.salesTeam, label: 'Sales team', path: '/team'),
          ArkaSideLink(icon: ArkaIcons.attendance, label: 'Attendance', path: '/attendance'),
          ArkaSideLink(icon: ArkaIcons.calls, label: 'Calls', path: '/calls'),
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
      final attention = ref.watch(attentionCountProvider);
      return ArkaFrame(
        wide: true,
        child: Scaffold(
          backgroundColor: ArkaColors.bg,
          body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaSidebar(
              groups: sideGroups(attention: attention),
              location: location,
              onGo: (path) => context.go(path),
              name: me?.name,
              photoUrl: ref.watch(staffPhotosProvider).valueOrNull?.of(staffId: me?.id),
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
