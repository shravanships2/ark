import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../core/ui/arka_ui.dart';
import '../modules/calls/call_tracker.dart';
import '../modules/calls/phone_calls.dart';
import '../modules/home/home_attention.dart';
import '../modules/leads/lead_location_ui.dart' show onSharedText;
import '../modules/leads/share_in.dart';
import '../modules/leads/visit_bar.dart';
import '../modules/location/location_screens.dart';
import '../modules/location/location_trail.dart';
import '../modules/my_day/my_day_repository.dart';
import '../modules/people/people_repository.dart';
import '../modules/updates/update_service.dart';
import '../modules/updates/update_prompt.dart';
import '../modules/updates/update_widgets.dart';
import 'access.dart';
import 'env.dart';

/// How many things sit on Needs attention, for the red count in the sidebar: the leads side for those who
/// see it (every lead, the sales team's leads, everything) and the jobs side for its readers (note 43). Null
/// hides the count.
final attentionCountProvider = Provider<int?>((ref) {
  final rights = ref.watch(dayRightsProvider).valueOrNull ?? const <String>{};
  var n = 0;
  var known = false;
  if (seesLeadsAttention(rights)) {
    final rows = ref.watch(homeAttentionProvider).valueOrNull;
    if (rows != null) {
      known = true;
      n += attentionTotal(rows);
    }
  }
  if (seesJobsAttention(rights)) {
    final rows = ref.watch(homeJobAttentionProvider).valueOrNull;
    if (rows != null) {
      known = true;
      n += rows.length;
    }
  }
  return !known || n == 0 ? null : n;
});

/// The two frames of the app. Phone (under 900 px): the tabs at the bottom, the page scrolling under them.
/// Windows (900 px and wider): the sidebar on the left with the groups of pages and the signed-in person at
/// the bottom, the page on the right. The tabs and the sidebar follow the person's rights: the Leads pages
/// only with a lead right or View everything, so the Operations manager has no Leads tab and the Founder
/// sees every tab (13 Nov 2026).
///
/// The shell also finishes a call placed from Arka: when the call ended (CallTracker.pending) and no lead
/// page takes it within half a second, it opens `/leads/<id>?call=<call id>`. On the phone's first open
/// after the update it asks once, with a short why, for the call log, the phone state and notifications.
/// Build 15: the strip "New build, tap to update" sits above the page while a new build is offered (note 48),
/// and while checked in the phone asks for the location with a short why when the trail needs it (note 46).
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

  /// The tabs a person sees: Leads only with a lead right or View everything. While the rights are not known
  /// yet ([rights] null), all five.
  static List<ArkaTab> tabsFor(Set<String>? rights) =>
      rights == null || opensLeads(rights) ? tabs : [for (final t in tabs) if (t.path != '/leads') t];

  /// The sidebar's groups, as the Windows boards draw them, by the person's rights ([rights] null: all of
  /// them). My Day opens from Home (the day's numbers and Your day) and People from the profile (the person
  /// at the bottom), as on the boards. Build 15 adds Customers, Outside work and Last seen.
  static List<ArkaSideGroup> sideGroups({int? attention, Set<String>? rights}) {
    final leads = rights == null || opensLeads(rights);
    final attentionShown = rights == null || seesAttention(rights);
    final lastSeen = rights != null && seesLastSeen(rights);
    return [
      ArkaSideGroup('Work', [
        const ArkaSideLink(icon: ArkaIcons.home, label: 'Home', path: '/home'),
        const ArkaSideLink(icon: ArkaIcons.jobs, label: 'Jobs', path: '/jobs'),
        if (leads) ...const [
          ArkaSideLink(icon: ArkaIcons.leads, label: 'Leads', path: '/leads'),
          ArkaSideLink(icon: ArkaIcons.visits, label: 'Visits', path: '/visits'),
          ArkaSideLink(icon: ArkaIcons.quotes, label: 'Quotes', path: '/quotes'),
        ],
        const ArkaSideLink(icon: LucideIcons.userCheck, label: 'Customers', path: '/customers'),
        if (attentionShown) ArkaSideLink(icon: ArkaIcons.attention, label: 'Needs attention', path: '/leads/attention', badge: attention),
        if (rights != null && (rights.contains('leads.all') || rights.contains('leads.watch') || rights.contains('view.all')))
          const ArkaSideLink(icon: ArkaIcons.booking, label: 'Scorecard', path: '/leads/scorecard'),
      ]),
      const ArkaSideGroup('Money', [
        ArkaSideLink(icon: ArkaIcons.money, label: 'Money', path: '/money'),
        ArkaSideLink(icon: ArkaIcons.bank, label: 'Bank desk', path: '/bank'),
      ]),
      const ArkaSideGroup('Operations', [
        ArkaSideLink(icon: ArkaIcons.place, label: 'Outside work', path: '/outside'),
        ArkaSideLink(icon: ArkaIcons.discom, label: 'DISCOM desk', path: '/discom'),
        ArkaSideLink(icon: ArkaIcons.serials, label: 'Serials and dispatch', path: '/serials'),
      ]),
      ArkaSideGroup('Team', [
        if (leads) const ArkaSideLink(icon: ArkaIcons.salesTeam, label: 'Sales team', path: '/team'),
        const ArkaSideLink(icon: ArkaIcons.attendance, label: 'Attendance', path: '/attendance'),
        if (lastSeen) const ArkaSideLink(icon: LucideIcons.locateFixed, label: 'Last seen', path: '/location'),
        if (leads) const ArkaSideLink(icon: ArkaIcons.calls, label: 'Calls', path: '/calls'),
      ]),
      const ArkaSideGroup('Settings', [
        ArkaSideLink(icon: ArkaIcons.settings, label: 'Roles and Settings', path: '/settings'),
      ]),
    ];
  }

  /// The tab a location belongs to, among the tabs shown ([shown], all five by default): Calls on this phone
  /// and Updates open from More, the calls to log from My Day, Last seen and the Today feed from Home. A page
  /// of a tab not shown (Needs attention for the Operations manager) lights Home.
  static int tabFor(String location, [List<ArkaTab> shown = tabs]) {
    int at(String path) {
      final i = shown.indexWhere((t) => t.path == path);
      return i < 0 ? 0 : i;
    }

    if (location.startsWith('/calls/setup') || location.startsWith('/updates')) return at('/more');
    if (location.startsWith('/calls/')) return at('/my-day');
    if (location.startsWith('/location')) return at('/home');
    final i = shown.indexWhere((t) => location == t.path || location.startsWith('${t.path}/'));
    return i < 0 ? 0 : i;
  }

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  CallTracker? _tracker;
  Timer? _openCall;
  LocationTrail? _trail;
  Timer? _trailAsk;
  bool _asking = false;
  bool _askedToAllow = false;

  @override
  void initState() {
    super.initState();
    final tracker = ref.read(callTrackerProvider);
    _tracker = tracker;
    tracker.pending.addListener(_onPending);
    if (phoneHasCalls && Env.isConfigured) WidgetsBinding.instance.addPostFrameCallback((_) => _askOnce());
    if (trailOnThisDevice && Env.isConfigured) {
      final trail = ref.read(locationTrailProvider);
      _trail = trail;
      trail.state.addListener(_onTrail);
      trail.onlyWhileOpen.addListener(_onTrail);
      _onTrail();
    }
    // Build 16 (G2): the update popup, when a newer build is found and he is on a list
    if (updatesOnThisDevice && Env.isConfigured) {
      _updates = ref.read(updateControllerProvider);
      _updates!.state.addListener(_promptSoon);
    }
    // Build 16 (F3): Share to Arka, a location shared from Maps or WhatsApp lands on the lead opened last
    if (phoneHasCalls && Env.isConfigured) {
      _shares = listenForShares((text) {
        if (mounted) onSharedText(context, ref, text);
      });
    }
  }

  StreamSubscription<void>? _shares;
  UpdateController? _updates;
  bool _prompting = false;

  /// The tab pages, where the update popup may show (never over a visit, a form or a sheet).
  static const _lists = {'/home', '/leads', '/my-day', '/jobs', '/more', '/quotes'};

  bool get _onList => _lists.contains(widget.location) && (ModalRoute.of(context)?.isCurrent ?? true);

  void _promptSoon() => WidgetsBinding.instance.addPostFrameCallback((_) => _maybePrompt());

  Future<void> _maybePrompt() async {
    final updates = _updates;
    if (updates == null || _prompting || !mounted) return;
    if (updates.state.value.step != UpdateStep.ready || !_onList) return;
    if (ref.read(myOpenVisitProvider).valueOrNull != null) return;
    final now = DateTime.now();
    _prompting = true;
    try {
      if (!await PromptCounts.allowed(now) || !mounted || !_onList) return;
      await PromptCounts.shown(now);
      if (mounted) await showUpdatePrompt(context, updates);
    } finally {
      _prompting = false;
    }
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) _promptSoon();
  }

  @override
  void dispose() {
    _updates?.state.removeListener(_promptSoon);
    _shares?.cancel();
    _openCall?.cancel();
    _trailAsk?.cancel();
    _tracker?.pending.removeListener(_onPending);
    _trail?.state.removeListener(_onTrail);
    _trail?.onlyWhileOpen.removeListener(_onTrail);
    super.dispose();
  }

  /// The trail changed: ask for the location a moment later, once nothing else is being asked.
  void _onTrail() {
    _trailAsk?.cancel();
    _trailAsk = Timer(const Duration(seconds: 2), () => unawaited(_askTrail()));
  }

  /// While checked in: when Arka may not use the location, the short why and Android's question, once per
  /// opening (Home's note asks again on a tap); when it may use it only while open, once a day the offer of
  /// "Allow all the time".
  Future<void> _askTrail() async {
    final trail = _trail;
    if (trail == null || _asking || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent == false) {
      _onTrail(); // a sheet is open: later
      return;
    }
    final needs = trail.state.value == TrailState.needsPermission;
    final always = !needs && await trail.shouldAskAlways();
    if (!mounted || (!needs && !always) || (needs && _askedToAllow)) return;
    _asking = true;
    try {
      if (needs) _askedToAllow = true;
      if (always) await trail.markAsked();
      if (!mounted) return;
      final yes = await showTrailWhy(context, always: always || needs);
      if (yes) await trail.askPermission();
    } finally {
      _asking = false;
    }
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
    final rights = ref.watch(dayRightsProvider).valueOrNull;
    final updates = ref.watch(updateControllerProvider);
    if (wide) {
      final me = ref.watch(dayMeProvider).valueOrNull;
      final person = ref.watch(myPersonProvider).valueOrNull;
      final attention = ref.watch(attentionCountProvider);
      return ArkaFrame(
        wide: true,
        child: Scaffold(
          backgroundColor: ArkaColors.bg,
          body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ArkaSidebar(
              groups: AppShell.sideGroups(attention: attention, rights: rights),
              location: widget.location,
              onGo: (path) => context.go(path),
              name: me?.name,
              photoUrl: ref.watch(staffPhotosProvider).valueOrNull?.of(staffId: me?.id),
              role: person == null || person.roles.isEmpty ? null : person.roles.first,
              onMe: () => context.go('/more'),
            ),
            Expanded(child: WithUpdateBanner(controller: updates, child: JobsPreview(location: widget.location, child: widget.child))),
          ]),
        ),
      );
    }
    final tabs = AppShell.tabsFor(rights);
    return ArkaFrame(
      wide: false,
      child: Scaffold(
        backgroundColor: ArkaColors.bg,
        extendBody: true,
        body: WithUpdateBanner(controller: updates, child: JobsPreview(location: widget.location, child: widget.child)),
        // Build 16 (F1): the visit bar rides above the tab bar while a visit is on the way or in its meeting
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const VisitBar(),
          ArkaTabBar(
            tabs: tabs,
            index: AppShell.tabFor(widget.location, tabs),
            onTap: (i) => context.go(tabs[i].path),
          ),
        ]),
      ),
    );
  }
}

/// Jobs are on hold since 24 Nov: they show sample data, with a label saying so above every Jobs page (25 Nov,
/// request R38). Since R39 they take the new look and the 3D icons, their functions unchanged.
class JobsPreview extends StatelessWidget {
  const JobsPreview({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static bool isJobs(String location) => location == '/jobs' || location.startsWith('/jobs/');

  @override
  Widget build(BuildContext context) {
    if (!isJobs(location)) return child;
    // Since 25 Nov, 9:32 pm (R39) Jobs take the new look and the 3D icons; their functions stay as they are
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const JobsPreviewLabel(),
      Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
    ]);
  }
}

/// The label over the Jobs pages. On the phone it takes the status bar's room, as the update strip does.
class JobsPreviewLabel extends StatelessWidget {
  const JobsPreviewLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final style = ArkaType.note.copyWith(color: ArkaColors.goldInk);
    return Material(
      color: ArkaColors.goldSoft,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(children: [
            const Icon(ArkaIcons.info, size: 18, color: ArkaColors.goldInk),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: 'Preview. ', style: style.copyWith(fontWeight: FontWeight.w600)),
                  const TextSpan(text: 'Jobs show sample data and are not fully built yet.'),
                ]),
                style: style,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The page with the update strip above it while a new build is offered or installing (note 48). On the
/// phone the strip takes the status bar's room, so the page under it starts right below.
class WithUpdateBanner extends StatelessWidget {
  const WithUpdateBanner({super.key, required this.controller, required this.child});

  final UpdateController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: controller.dismissed,
      builder: (context, dismissed, _) => ValueListenableBuilder<UpdateState>(
        valueListenable: controller.state,
        builder: (context, s, _) {
          final shown = bannerWords(s, installed: controller.installed, dismissed: dismissed) != null;
          if (!shown) return child;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            UpdateBanner(controller: controller),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
          ]);
        },
      ),
    );
  }
}
