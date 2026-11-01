import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/tokens.dart';

typedef _Tab = ({String path, String label, IconData icon});

/// Phone: the five tabs at the bottom. Windows (wide): the sidebar on the left.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const List<_Tab> tabs = [
    (path: '/home', label: 'Home', icon: Icons.home_outlined),
    (path: '/my-day', label: 'My Day', icon: Icons.checklist_rounded),
    (path: '/leads', label: 'Leads', icon: Icons.people_outline),
    (path: '/jobs', label: 'Jobs', icon: Icons.wb_sunny_outlined),
    (path: '/more', label: 'More', icon: Icons.grid_view_rounded),
  ];

  int get _index {
    final i = tabs.indexWhere((t) => location.startsWith(t.path));
    return i < 0 ? 0 : i;
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (wide) {
      return Scaffold(
        body: Row(children: [
          _Sidebar(selected: _index, onTap: (i) => context.go(tabs[i].path)),
          const VerticalDivider(width: 1, color: ArkaColors.sep),
          Expanded(child: child),
        ]),
      );
    }
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => context.go(tabs[i].path),
        destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: t.label)],
      ),
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.selected, required this.onTap});

  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 232,
      color: const Color(0xFFF7F7F9),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(8, 4, 8, 16),
          child: Row(children: [
            CircleAvatar(radius: 16, backgroundColor: ArkaColors.tint, child: Icon(Icons.wb_sunny, size: 18, color: Colors.white)),
            SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Arka', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text('ST Green Energy', style: TextStyle(fontSize: 12, color: ArkaColors.ink2)),
            ]),
          ]),
        ),
        for (var i = 0; i < AppShell.tabs.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Material(
              color: i == selected ? const Color(0x1F2E7D32) : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
              child: InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onTap(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(children: [
                    Icon(AppShell.tabs[i].icon, size: 18, color: ArkaColors.tint),
                    const SizedBox(width: 10),
                    Text(AppShell.tabs[i].label,
                        style: TextStyle(fontSize: 14, fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
