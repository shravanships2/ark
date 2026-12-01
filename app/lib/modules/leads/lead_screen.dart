import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../calls/call_tracker.dart';
import '../people/people_repository.dart';
import 'lead_actions.dart';
import 'lead_after_visit.dart';
import 'lead_icons.dart';
import 'lead_location_ui.dart' show lastLeadOpenProvider;
import 'lead_outcome_sheet.dart';
import 'lead_page_activity.dart';
import 'lead_page_details.dart';
import 'lead_page_parts.dart';
import 'lead_page_tabs.dart';
import 'lead_progress.dart';
import 'lead_rating.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_status_card.dart';
import 'lead_visit_steps.dart';
import 'leads_models.dart';
import 'leads_repository.dart';

/// The tabs of the lead page.
enum LeadTab { activity, quotes, visits, details }

/// The lead page (boards LeadPage, LeadDetails and LeadWin): the header with how they pay, the lead score
/// and whose it is; Call, WhatsApp, Log and Visit; the next action first, with where it stands; the stage
/// with the win checklist; and the tabs Activity, Quotes, Visits and Details. On Windows the same parts in
/// two columns. Live: a change on any phone or PC shows by itself. After a call the outcome sheet opens:
/// the call the tracker hands over while the page is open, or the one in `?call=`.
class LeadScreen extends ConsumerStatefulWidget {
  const LeadScreen({super.key, required this.leadId, this.callId, this.feedbackTask, this.initialTab = LeadTab.activity});

  final String leadId;

  /// `call_records.id` from `/leads/<id>?call=<id>`: the call whose outcome sheet opens with the page (a
  /// notification, My Day's calls to log).
  final String? callId;

  /// Build 20 (section 25): `/leads/<id>?feedback=<task>`, from My Day: the visit feedback sheet opens once.
  final String? feedbackTask;

  /// The tab the page opens on.
  final LeadTab initialTab;

  @override
  ConsumerState<LeadScreen> createState() => _LeadScreenState();
}

class _LeadScreenState extends ConsumerState<LeadScreen> {
  late LeadTab _tab = widget.initialTab;
  ActivityFilter _filter = ActivityFilter.key;
  final _scroll = ScrollController();
  final _headKey = GlobalKey();
  bool _showTitle = false;
  CallTracker? _tracker;
  String? _routeCall;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _tracker = ref.read(callTrackerProvider);
    _tracker!.pending.addListener(_onPending);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.callId != null) {
        _openRouteCall();
      } else {
        _onPending();
      }
      if (widget.feedbackTask != null) _openRouteFeedback();
    });
  }

  @override
  void didUpdateWidget(LeadScreen old) {
    super.didUpdateWidget(old);
    if (widget.callId != old.callId && widget.callId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openRouteCall();
      });
    }
  }

  @override
  void dispose() {
    _tracker?.pending.removeListener(_onPending);
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final show = _scroll.hasClients && _scroll.offset > 72;
    if (show != _showTitle) setState(() => _showTitle = show);
  }

  Future<LeadPage?> _page() async {
    try {
      return await ref.read(leadPageProvider(widget.leadId).future);
    } catch (_) {
      return null;
    }
  }

  /// A call that just ended, for this lead: take it and open its outcome sheet.
  void _onPending() {
    final t = _tracker;
    if (t == null || !mounted || _sheetOpen) return;
    final c = t.pending.value;
    if (c == null || c.leadId != widget.leadId) return;
    final taken = t.takeFor(widget.leadId);
    if (taken != null) _openCall(OutcomeCall.fromEnded(taken));
  }

  /// The call of `?call=<id>`: its row from the call log, its sheet once.
  Future<void> _openRouteCall() async {
    final id = widget.callId;
    if (id == null || id == _routeCall) return;
    _routeCall = id;
    CallRecord? record;
    try {
      record = await ref.read(callRecordProvider(id).future);
    } catch (_) {
      record = null;
    }
    if (!mounted) return;
    if (record == null) {
      leadToast(context, "That call is not on this phone's list.");
      return;
    }
    if (record.isLogged) {
      leadToast(context, 'This call is already logged.');
      return;
    }
    // The same call may wait in the tracker too: taken here, so its sheet opens once.
    _tracker?.takeFor(widget.leadId);
    await _openCall(OutcomeCall.fromRecord(record));
  }

  Future<void> _openCall(OutcomeCall call) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    try {
      final page = await _page();
      if (page == null || !mounted) return;
      final task = call.taskId == null ? null : firstOr(page.tasks, (t) => t.id == call.taskId);
      // Build 20 (section 25): a call made for a visit feedback takes the feedback sheet, with the call
      if (task != null && feedbackOf(page, task) != null) {
        await openVisitFeedback(context, page, task, callId: call.callId, afterCall: call.afterCall);
        return;
      }
      await openOutcome(context, page, call, task: task);
    } finally {
      _sheetOpen = false;
    }
  }

  /// The visit feedback of `?feedback=<task>`, its sheet once.
  Future<void> _openRouteFeedback() async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    try {
      final page = await _page();
      if (page == null || !mounted) return;
      final task = firstOr(page.tasks, (t) => t.id == widget.feedbackTask);
      if (task == null) {
        leadToast(context, 'This visit feedback is done already.');
        return;
      }
      await openVisitFeedback(context, page, task);
    } finally {
      _sheetOpen = false;
    }
  }

  Future<void> _refresh() async {
    ref.read(liveHubProvider).resync();
    ref.invalidate(leadPageProvider(widget.leadId));
    try {
      await ref.read(leadPageProvider(widget.leadId).future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/leads');
    }
  }

  void _selectTab(LeadTab t) {
    setState(() => _tab = t);
    // Bring the tabs to the top, so the tab's own content is what shows.
    final head = (_headKey.currentContext?.findRenderObject() as RenderBox?)?.size.height;
    if (head != null && _scroll.hasClients && _scroll.offset < head - 1) {
      _scroll.animateTo(math.min(head, _scroll.position.maxScrollExtent), duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final async = ref.watch(leadPageProvider(widget.leadId));
    // Build 16 (F3): Share to Arka files a location on the lead opened last
    ref.listen<AsyncValue<LeadPage?>>(leadPageProvider(widget.leadId), (_, next) {
      final p = next.valueOrNull;
      if (p != null) ref.read(lastLeadOpenProvider.notifier).state = p.lead;
    });
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final wide = ArkaFrame.isWide(context);

    Widget message(String title, String line, {bool retry = false}) {
      final cell = ArkaGroup(
        margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16),
        children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray),
            title: title,
            subtitle: line,
            trailing: retry ? ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: _refresh) : null,
          ),
        ],
      );
      if (wide) return ArkaWinPage(onRefresh: _refresh, children: [_crumb(context, 'Lead'), cell]);
      return ArkaPage(navBar: ArkaNavBar(back: 'Leads', onBack: _back), onRefresh: _refresh, children: [const ArkaGap(8), cell]);
    }

    return async.when(
      loading: () => message('Opening the lead', 'A moment'),
      error: (e, _) => message('The lead could not load', LeadsRepository.explain(e), retry: true),
      data: (page) {
        if (page == null) return message('Not on your list', 'This lead is not there, or it is not yours to see.');
        final v = LeadView(page: page, now: now, staff: staff, rights: rights, meId: meId, settings: settings);
        return wide ? _windows(context, v) : _phone(context, v);
      },
    );
  }

  List<ArkaSegment<LeadTab>> _segments(LeadPage page) => [
        const ArkaSegment(LeadTab.activity, 'Activity'),
        ArkaSegment(LeadTab.quotes, 'Quotes', count: page.quotes.isEmpty ? null : page.quotes.length),
        ArkaSegment(LeadTab.visits, 'Visits', count: page.visits.isEmpty ? null : page.visits.length),
        const ArkaSegment(LeadTab.details, 'Details'),
      ];

  Widget _tabBody(LeadView v, {required bool wide}) => switch (_tab) {
        LeadTab.activity => ActivityTab(v: v, filter: _filter, onFilter: (f) => setState(() => _filter = f), wide: wide),
        LeadTab.quotes => QuotesTab(v: v, wide: wide),
        LeadTab.visits => VisitsTab(v: v, wide: wide),
        LeadTab.details => DetailsTab(v: v, wide: wide),
      };

  // ------------------------------------------------------------------ the phone

  Widget _phone(BuildContext context, LeadView v) {
    final page = v.page;
    final lead = v.lead;
    final siteOnly = v.rights.onlySiteChecks && !v.works && !v.watching;
    final head = <Widget>[
      LeadHeader(v),
      if (!siteOnly) LeadQuickActions(v),
      if (v.watching)
        ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.blue,
          strong: 'You watch this lead.',
          text: "It is ${v.name(lead.ownerId, nobody: 'the team')}'s. Remind, or give it to someone else; you help when they ask, from My Day.",
        ),
      if (v.viewOnly) const ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.blue, strong: 'Read only.', text: 'You see every lead as it stands; whoever works it makes the changes.'),
      if (siteOnly) const ArkaNote(icon: ArkaIcons.info, text: 'You see this lead for a technical check: the address and your check.'),
      // a won lead: the status card says it all (the job, who has it, the won day)
      if (lead.status == 'won') ...[const ArkaGap(12), LeadStatusCard(v)],
      // Build 16 (F1): on the day of the visit, its steps come first
      if (!siteOnly && lead.status != 'won' && visitToday(v) != null) ...[
        const ArkaGap(12),
        VisitStepsCard(v, visitToday(v)!, waitMinutes: v.settings.visitWaitMinutes),
      ],
      if (!siteOnly && lead.status != 'won' && visitToday(v) == null && meetingLeftOpen(v) != null) ...[
        const ArkaGap(12),
        MeetingLeftOpenCard(v, meetingLeftOpen(v)!),
      ],
      FeedbackDueRow(page),
      if (!siteOnly && lead.status != 'won') ...[const ArkaGap(12), NextActionCard(v)],
      if (!siteOnly && lead.status != 'won') ...[const ArkaGap(12), StageCard(v)],
      if (!siteOnly && lead.status != 'won') RatingCard(v),
      const SizedBox(height: 16),
    ];
    final bottom = MediaQuery.paddingOf(context).bottom + 24;
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: ArkaNavBar(
        back: 'Leads',
        onBack: _back,
        title: _showTitle ? lead.name : null,
        actions: [
          if (!siteOnly) ArkaIconButton(icon: ArkaIcons.menu, label: 'More', onPressed: () => openLeadMenu(context, page, rights: v.rights, works: v.works, meId: v.meId)),
        ],
      ),
      body: LayoutBuilder(builder: (context, box) {
        return RefreshIndicator(
          onRefresh: _refresh,
          color: ArkaColors.tint,
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(child: Column(key: _headKey, crossAxisAlignment: CrossAxisAlignment.stretch, children: head)),
              if (!siteOnly) SliverPersistentHeader(pinned: true, delegate: _TabsHeader(segments: _segments(page), selected: _tab, onSelect: _selectTab)),
              SliverToBoxAdapter(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - _TabsHeader.extent)),
                  child: Padding(
                    padding: EdgeInsets.only(top: siteOnly ? 0 : 12, bottom: bottom),
                    child: siteOnly ? VisitsTab(v: v) : _tabBody(v, wide: false),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  // ------------------------------------------------------------------ Windows

  Widget _crumb(BuildContext context, String name) => Row(children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(onTap: () => context.go('/leads'), child: Text('Leads', style: ArkaType.tiny.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600))),
        ),
        Flexible(child: Text(' › $name', style: ArkaType.tiny, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]);

  Widget _windows(BuildContext context, LeadView v) {
    final page = v.page;
    final lead = v.lead;
    final open = firstOr(page.visits, (b) => b.isOpen);
    final buttons = <Widget>[
      if (v.works) ...[
        ArkaButton('Call', icon: ArkaIcons.call, small: true, onPressed: lead.mainPhone == null ? null : () => callLead(context, page)),
        ArkaButton('WhatsApp', icon: ArkaIcons.whatsapp, kind: ArkaButtonKind.tint, small: true, onPressed: lead.mainPhone == null ? null : () => whatsappLead(context, page)),
        ArkaButton('Log', icon: LeadIcons.log, kind: ArkaButtonKind.tint, small: true, onPressed: () => openLog(context, page)),
        ArkaButton(open == null ? 'Book a visit' : 'Move the visit', icon: LeadIcons.bookVisit, kind: ArkaButtonKind.tint, small: true, onPressed: lead.isClosed ? null : () => openBookVisit(context, page, booking: open)),
      ] else ...[
        if (lead.isOpen && !v.viewOnly) ArkaButton('Remind', icon: LeadIcons.remind, kind: ArkaButtonKind.tint, small: true, onPressed: () => remindLead(context, page, owner: v.ownerName)),
        if (v.rights.canAssign && lead.status != 'won') ArkaButton('Give to someone else', icon: ArkaIcons.addPerson, kind: ArkaButtonKind.tint, small: true, onPressed: () => openAssign(context, page)),
      ],
      ArkaIconButton(icon: ArkaIcons.menu, label: 'More', onPressed: () => openLeadMenu(context, page, rights: v.rights, works: v.works, meId: v.meId)),
    ];
    final top = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      if (lead.hasProgress)
        LeadRing(name: lead.name, size: 64, parts: ringOf(lastTalkAt: lead.lastTalkAt, stage: lead.stage, visitState: lead.visitState, quoteNo: lead.quoteNo, status: lead.status))
      else
        ArkaAvatar(lead.name, size: ArkaAvatarSize.lg, color: ArkaAvatarColor.yellow),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          _crumb(context, lead.name),
          Text(lead.name, style: ArkaType.winTitle),
          Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(leadFacts(v), style: ArkaType.winSub),
            Text('·', style: ArkaType.winSub),
            PayWayMark(lead),
            Text('·', style: ArkaType.winSub),
            LeadScoreMark(hasRating: lead.hasRating, rating: lead.rating, dots: lead.dotsGrey ? 0 : lead.dots, emptyWords: 'No talk yet'),
            Text('·', style: ArkaType.winSub),
            Text(ownerWords(v), style: ArkaType.winSub),
            if (!lead.isOpen) ArkaTag(leadStatusTag(v).text, status: leadStatusTag(v).status, small: true),
          ]),
          // Build 20 (section 25): the brief, two lines under the facts
          LeadBrief(v.page, wide: true),
          MissingLine(v, wide: true),
        ]),
      ),
      const SizedBox(width: 12),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: buttons),
    ]);
    final left = <Widget>[
      if (v.watching)
        ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.blue,
          strong: 'You watch this lead.',
          text: "It is ${v.name(lead.ownerId, nobody: 'the team')}'s. Remind, or give it to someone else.",
          margin: EdgeInsets.zero,
        ),
      if (v.viewOnly)
        const ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.blue,
          strong: 'Read only.',
          text: 'You see every lead as it stands; whoever works it makes the changes.',
          margin: EdgeInsets.zero,
        ),
      if (lead.status != 'won' && visitToday(v) != null) VisitStepsCard(v, visitToday(v)!, waitMinutes: v.settings.visitWaitMinutes),
      if (lead.status != 'won' && visitToday(v) == null && meetingLeftOpen(v) != null) MeetingLeftOpenCard(v, meetingLeftOpen(v)!),
      if (myFeedbackTask(page, meId: v.meId) != null) FeedbackDueRow(page, wide: true),
      if (lead.status == 'won') LeadStatusCard(v, wide: true) else NextActionCard(v, wide: true),
      if (lead.status != 'won') StageCard(v, wide: true),
      if (lead.status != 'won' && lead.hasRating && ratingWord(lead.rating) != null && lead.rating != 'not_fit') RatingCard(v, wide: true),
      if (lead.isOpen || lead.isNurture) WinChecklistCard(v),
      WinConnectionCard(v),
    ];
    return ArkaWinPage(onRefresh: _refresh, children: [
      top,
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 420,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < left.length; i++) ...[if (i > 0) const SizedBox(height: 16), left[i]],
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 440,
                child: ArkaSegmented<LeadTab>(items: _segments(page), selected: _tab, onSelect: (t) => setState(() => _tab = t), margin: EdgeInsets.zero),
              ),
            ),
            const SizedBox(height: 12),
            _tabBody(v, wide: true),
          ]),
        ),
      ]),
    ]);
  }
}

/// The tabs, pinned under the nav bar when the page scrolls: the gray ground with the segmented control.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader({required this.segments, required this.selected, required this.onSelect});

  final List<ArkaSegment<LeadTab>> segments;
  final LeadTab selected;
  final ValueChanged<LeadTab> onSelect;

  /// 4 above the control, which is 36 high.
  static const double extent = 40;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return ColoredBox(
      color: ArkaColors.bg,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(
          alignment: Alignment.topCenter,
          child: ArkaSegmented<LeadTab>(items: segments, selected: selected, onSelect: onSelect),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(_TabsHeader old) => old.selected != selected || old.segments.length != segments.length || !_sameCounts(old);

  bool _sameCounts(_TabsHeader old) {
    for (var i = 0; i < segments.length; i++) {
      if (segments[i].count != old.segments[i].count) return false;
    }
    return true;
  }
}
