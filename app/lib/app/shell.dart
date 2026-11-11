import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../core/ui/arka_ui.dart';
import '../modules/attendance/attendance_repository.dart';
import '../modules/calls/call_tracker.dart';
import '../modules/calls/phone_calls.dart';
import '../modules/home/home_attention.dart';
import '../modules/my_day/my_day_repository.dart';
import '../modules/people/people_repository.dart';
import 'env.dart';

/// How many things sit on Needs attention, for the red count in the sidebar: for those who see every lead or
/// watch the sales team's leads. Null hides the count.
final attentionCountProvider = Provider<int?>((ref) {
  final rights = ref.watch(dayRightsProvider).valueOrNull ?? const <String>{};
  if (!rights.contains('leads.all') && !rights.contains('leads.watch')) return null;
  final rows = ref.watch(homeAttentionProvider).valueOrNull;
  if (rows == null) return null;
  final n = attentionTotal(rows);
  return n == 0 ? null : n;
});

/// The two frames of the app. Phone (under 900 px): the five tabs at the bottom, the page scrolling
/// under them. Windows (900 px and wider): the sidebar on the left with the five groups of pages and
/// the signed-in person at the bottom, the page on the right.
///
/// The shell also finishes a call placed from Arka: when the call ended (CallTracker.pending) and no lead
/// page takes it within half a second, it opens `/leads/<id>?call=<call id>`. On the phone's first open
/// after the update it asks once, with a short why, for the call log, the phone state and notifications.
class AppShell extends ConsumerStatefulWidget {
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
          ArkaSideLink(icon: ArkaIcons.attention, label: 'Needs attention', path: '/leads/attention', badge: attention),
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

  /// The tab a location belongs to: Calls on this phone opens from More, the calls to log from My Day.
  static int tabFor(String location) {
    if (location.startsWith('/calls/setup')) return 4;
    if (location.startsWith('/calls/')) return 1;
    final i = tabs.indexWhere((t) => location == t.path || location.startsWith('${t.path}/'));
    return i < 0 ? 0 : i;
  }

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  CallTracker? _tracker;
  Timer? _openCall;

  @override
  void initState() {
    super.initState();
    final tracker = ref.read(callTrackerProvider);
    _tracker = tracker;
    tracker.pending.addListener(_onPending);
    if (phoneHasCalls && Env.isConfigured) WidgetsBinding.instance.addPostFrameCallback((_) => _askOnce());
  }

  @override
  void dispose() {
    _openCall?.cancel();
    _tracker?.pending.removeListener(_onPending);
    super.dispose();
  }

  /// A call ended: the lead page of its lead takes it; when none does within half a second, the lead page
  /// opens with that call's outcome sheet.
  void _onPending() {
    _openCall?.cancel();
    final tracker = _tracker;
    final call = tracker?.pending.value;
    if (tracker == null || call == null) return;
    _openCall = Timer(const Duration(milliseconds: 500), () {
      if (!mounted || tracker.pending.value != call) return;
      final router = GoRouter.maybeOf(context);
      if (router == null) return;
      final callId = call.callId;
      if (callId != null) {
        tracker.takeFor(call.leadId);
        router.push('/leads/${call.leadId}?call=$callId');
      } else {
        // without a saved call the lead page takes the waiting call itself when it opens
        router.push('/leads/${call.leadId}');
      }
    });
  }

  /// Once on this phone: why Arka asks for the call log, the phone state and notifications, then Android's
  /// own questions. Calls on this phone (from More) changes it later.
  Future<void> _askOnce() async {
    if (await PhoneCalls.askedOnce()) return;
    if (await PhoneCalls.callsAccess() == Access.allowed && await PhoneCalls.notificationsAccess() == Access.allowed) {
      await PhoneCalls.setAskedOnce();
      return;
    }
    if (!mounted) return;
    await PhoneCalls.setAskedOnce();
    if (!mounted) return;
    final allow = await showArkaSheet<bool>(
      context,
      builder: (sheet) => ArkaSheet(
        title: 'Calls with leads',
        subtitle: 'Android asks next. Calls are never recorded.',
        children: [
          const ArkaGap(14),
          const ArkaGroup(children: [
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.calls, color: ArkaTileColor.green),
              title: 'The call log',
              subtitle: 'The number, time and length of your calls with leads and customers, so each one asks what happened. Other calls never leave the phone.',
            ),
            ArkaCell(
              leading: ArkaTile(icon: LucideIcons.bellRing, color: ArkaTileColor.blue),
              title: 'The phone state',
              subtitle: 'Who is calling, when a lead\'s number rings; and the end of the call.',
            ),
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.bell, color: ArkaTileColor.orange),
              title: 'Notifications',
              subtitle: 'Only four ring: a new lead to call, a missed call from a customer, a visit in 30 minutes, a call waiting for what happened.',
            ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: ArkaActions(children: [
              ArkaButton('Allow', block: true, onPressed: () => Navigator.pop(sheet, true)),
              ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet, false)),
            ]),
          ),
        ],
      ),
    );
    if (allow != true) return;
    final calls = await PhoneCalls.askCalls();
    await PhoneCalls.askNotifications();
    if (calls == Access.allowed) await _tracker?.scanNow();
  }

  @override
  Widget build(BuildContext context) {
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
              groups: AppShell.sideGroups(attention: attention),
              location: widget.location,
              onGo: (path) => context.go(path),
              name: me?.name,
              photoUrl: ref.watch(staffPhotosProvider).valueOrNull?.of(staffId: me?.id),
              role: person == null || person.roles.isEmpty ? null : person.roles.first,
              onMe: () => context.go('/more'),
            ),
            Expanded(child: widget.child),
          ]),
        ),
      );
    }
    return ArkaFrame(
      wide: false,
      child: Scaffold(
        backgroundColor: ArkaColors.bg,
        extendBody: true,
        body: widget.child,
        bottomNavigationBar: ArkaTabBar(
          tabs: AppShell.tabs,
          index: AppShell.tabFor(widget.location),
          onTap: (i) => context.go(AppShell.tabs[i].path),
        ),
      ),
    );
  }
}
