import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart' show meProvider;
import 'leads_queue_models.dart';
import 'leads_queue_repository.dart';
import 'leads_queue_widgets.dart';
import 'leads_queue_words.dart';
import 'leads_repository.dart';

/// The two sides of Needs attention (note 43).
enum AttentionSide { leads, jobs }

/// Needs attention (/leads/attention, `?side=jobs` for the Jobs side) in two sides (note 43):
///
/// - **Leads** (needs_attention): the first calls, follow-ups, call outcomes, surveys, quotes and technical
///   checks past their time limit, grouped by kind, each with whose it is and how late; a row opens its
///   lead. Seen by whoever works or watches leads, and by View everything.
/// - **Jobs** (job_attention): late steps, waits past their expected days and open issues, each in its
///   owner's name with the days; a row opens its job. Seen by holders of Every job, View everything or
///   Give tasks and plan trips.
///
/// A person who reads one side sees it alone, without the tabs. Live, and read again every five minutes,
/// since a time limit passes by the clock alone. Nothing here changes anything: each row only opens.
class NeedsAttentionScreen extends ConsumerStatefulWidget {
  const NeedsAttentionScreen({super.key, this.side});

  /// `jobs` opens the Jobs side; anything else the Leads side.
  final String? side;

  @override
  ConsumerState<NeedsAttentionScreen> createState() => _NeedsAttentionScreenState();
}

/// The tile of each kind: a late first call red, an overdue attempt orange, a call without its outcome
/// yellow, a survey to assign blue, a late quote indigo, a late technical check orange (a hammer), no next
/// action red, calls not logged gray.
(IconData, ArkaTileColor) attentionTile(String kind) => switch (kind) {
      'first_call_late' => (ArkaIcons.addPerson, ArkaTileColor.red),
      'hot_quiet' => (ArkaIcons.hot, ArkaTileColor.orange),
      'visit_disputed' => (ArkaIcons.close, ArkaTileColor.red),
      'concern_open' => (ArkaIcons.warning, ArkaTileColor.yellow),
      'attempt_overdue' => (ArkaIcons.call, ArkaTileColor.orange),
      'outcome_missing' => (ArkaIcons.call, ArkaTileColor.yellow),
      'survey_unassigned' => (ArkaIcons.calendarCheck, ArkaTileColor.blue),
      'visit_no_result' => (ArkaIcons.home, ArkaTileColor.blue),
      'quote_late' => (ArkaIcons.quotes, ArkaTileColor.indigo),
      'quote_request_late' => (ArkaIcons.quotes, ArkaTileColor.red),
      'check_late' => (ArkaIcons.build, ArkaTileColor.orange),
      'no_next_action' => (ArkaIcons.warning, ArkaTileColor.red),
      'unlogged_calls' => (ArkaIcons.call, ArkaTileColor.gray),
      _ => (ArkaIcons.attention, ArkaTileColor.gray),
    };

/// The tile of a job row: a late step red, a wait past its days orange, an open issue yellow.
(IconData, ArkaTileColor) jobAttentionTile(String kind) => switch (kind) {
      'step_late' => (ArkaIcons.jobs, ArkaTileColor.red),
      'wait_overdue' => (ArkaIcons.clock, ArkaTileColor.orange),
      'issue_open' => (ArkaIcons.problem, ArkaTileColor.yellow),
      _ => (ArkaIcons.attention, ArkaTileColor.gray),
    };

/// How late a row is now: the server's minutes, or more when the page has been open a while.
int attentionLate(AttentionItem i, DateTime now) {
  final due = i.dueAt;
  if (due == null) return i.lateMinutes;
  final m = now.toUtc().difference(due.toUtc()).inMinutes;
  return m > i.lateMinutes ? m : i.lateMinutes;
}

/// Build 19 (solution, section 24): Late with the team, for the one who watches the sales team: the team's
/// follow-ups 2 working days late (take_back), not her own, the most late first. Since Build 20 (section 25) a row
/// only opens its lead, tagged Cover call when the office calls once by itself (Take back and Remind are gone).
List<AttentionItem> teamLate(List<AttentionItem>? items, String? me) =>
    [for (final i in items ?? const <AttentionItem>[]) if (i.takeBack && i.ownerId != null && i.ownerId != me) i]
      ..sort((a, b) => b.lateMinutes.compareTo(a.lateMinutes));

/// "Aryan · late since Mon 7 Dec".
String teamLateLine(AttentionItem i, DateTime now) => [
      if (i.ownerName != null) i.ownerName!,
      if (i.dueAt != null) 'late since ${shortDayWords(i.dueAt)}',
    ].join(' · ');

/// "Mon 7 Dec", or "the due day".
String shortDayWords(DateTime? at) => at == null ? 'the due day' : DateFormat('EEE d MMM').format(officeWall(at));

/// The sides a person reads, Leads first.
List<AttentionSide> attentionSides(QueueRights r) => [
      if (r.readsLeadAttention) AttentionSide.leads,
      if (r.readsJobAttention) AttentionSide.jobs,
    ];

/// One row of either side, as the page draws it.
class _Row {
  const _Row({required this.icon, required this.color, required this.title, required this.line, this.tag, this.ownerId, this.ownerName, this.path, this.feedbackId});

  final IconData icon;
  final ArkaTileColor color;
  final String title;
  final String line;
  final String? tag;
  final String? ownerId;
  final String? ownerName;
  final String? path;

  /// A disputed visit (Build 20, section 25): the CEO decides on the row, It happened or Not done.
  final String? feedbackId;
}

class _NeedsAttentionScreenState extends ConsumerState<NeedsAttentionScreen> {
  String _owner = '';
  AttentionSide? _side;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    if (widget.side == 'jobs') _side = AttentionSide.jobs;
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final side = _currentSide(ref.read(queueRightsProvider).valueOrNull);
    if (side == AttentionSide.jobs) {
      ref.invalidate(jobAttentionProvider);
    } else {
      ref.invalidate(needsAttentionProvider);
    }
    try {
      if (side == AttentionSide.jobs) {
        await ref.read(jobAttentionProvider.future);
      } else {
        await ref.read(needsAttentionProvider.future);
      }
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

  /// The side shown: the one picked when this person reads it, else the first they read.
  AttentionSide _currentSide(QueueRights? rights) {
    final sides = rights == null ? const [AttentionSide.leads] : attentionSides(rights);
    if (sides.isEmpty) return AttentionSide.leads;
    final picked = _side;
    return picked != null && sides.contains(picked) ? picked : sides.first;
  }

  void _pick(AttentionSide side) => setState(() {
        _side = side;
        _owner = '';
      });

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final rights = ref.watch(queueRightsProvider).valueOrNull;
    final sides = rights == null ? const [AttentionSide.leads] : attentionSides(rights);
    final side = _currentSide(rights);
    final leads = sides.contains(AttentionSide.leads) ? ref.watch(needsAttentionProvider) : null;
    final jobs = sides.contains(AttentionSide.jobs) ? ref.watch(jobAttentionProvider) : null;
    final async = side == AttentionSide.jobs ? jobs : leads;
    final me = ref.watch(meProvider).valueOrNull?.id;
    final team = side == AttentionSide.jobs ? const <AttentionItem>[] : teamLate(leads?.valueOrNull, me);
    final rows = side == AttentionSide.jobs
        ? _jobGroups(jobs?.valueOrNull)
        : _leadGroups(leads?.valueOrNull?.where((i) => !team.contains(i)).toList(), now);
    final segments = sides.length < 2
        ? null
        : [
            ArkaSegment(AttentionSide.leads, 'Leads', count: leads?.valueOrNull?.length),
            ArkaSegment(AttentionSide.jobs, 'Jobs', count: jobs?.valueOrNull?.length),
          ];
    final view = (async: async, rows: rows, side: side, segments: segments);
    return ArkaFrame.isWide(context) ? _windows(view, now, team) : _phone(view, now, team);
  }

  // ---------------------------------------------------------------- the rows of each side

  List<MapEntry<String, List<_Row>>>? _leadGroups(List<AttentionItem>? items, DateTime now) {
    if (items == null) return null;
    return [
      for (final g in attentionGroups(items))
        MapEntry(attentionTitle(g.key), [
          for (final i in g.value)
            _Row(
              icon: attentionTile(g.key).$1,
              color: attentionTile(g.key).$2,
              title: i.kind == 'unlogged_calls' ? (i.ownerName ?? 'Someone') : (i.leadName ?? 'A lead'),
              line: attentionLine(i, now),
              tag: switch (i.kind) {
                'unlogged_calls' => null,
                'concern_open' || 'visit_disputed' => openWords(attentionLate(i, now)),
                _ => lateWords(attentionLate(i, now)),
              },
              ownerId: i.ownerId,
              ownerName: i.ownerName,
              path: i.path,
              feedbackId: i.kind == 'visit_disputed' ? i.feedbackId : null,
            ),
        ]),
    ];
  }

  List<MapEntry<String, List<_Row>>>? _jobGroups(List<JobAttentionItem>? items) {
    if (items == null) return null;
    return [
      for (final g in jobAttentionGroups(items))
        MapEntry(jobAttentionTitle(g.key), [
          for (final i in g.value)
            _Row(
              icon: jobAttentionTile(g.key).$1,
              color: jobAttentionTile(g.key).$2,
              title: i.customer ?? (i.jobNo == null ? 'A job' : 'Job ${jobNoWords(i.jobNo!)}'),
              line: jobAttentionLine(i),
              tag: jobAttentionTag(i),
              ownerId: i.ownerId,
              ownerName: i.ownerName,
              path: i.path,
            ),
        ]),
    ];
  }

  String _emptyWords(AttentionSide side) => side == AttentionSide.jobs
      ? 'Every step is in time, no wait is past its days and no issue is open.'
      : 'Every first call, follow-up, call outcome, quote and technical check is in time, every Hot lead was touched and no concern waits.';

  String _limitsWords(AttentionSide side) => side == AttentionSide.jobs
      ? 'A step past its due day, a wait past its expected days, an issue still open, each in its owner\'s name. Each row opens its job.'
      : 'The time limits are in Settings, Sales: the first call, a try that is overdue, a call left without its outcome, a quote, a technical check and a Hot lead nobody touched. Each row opens its lead.';

  /// A visit the customer says did not happen (Build 20, section 25): the CEO decides. It happened puts the
  /// visit back on the record; Not done counts on the executive's scorecard.
  Future<void> _decide(_Row r, {required bool happened}) async {
    final id = r.feedbackId;
    if (id == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(leadsRepositoryProvider).disputeDecide(id, happened: happened);
      ref.invalidate(needsAttentionProvider);
      messenger.showSnackBar(SnackBar(content: Text(happened ? 'Saved: it happened.' : 'Saved: not done. ${r.ownerName ?? 'The executive'} sees it now.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
    }
  }

  List<Widget> _decideButtons(_Row r) => [
        ArkaButton('It happened', kind: ArkaButtonKind.tint, small: true, onPressed: () => _decide(r, happened: true)),
        ArkaButton('Not done', kind: ArkaButtonKind.white, small: true, onPressed: () => _decide(r, happened: false)),
      ];

  void _go(_Row r) {
    final path = r.path;
    if (path != null) context.push(path);
  }

  // ---------------------------------------------------------------- the phone

  Widget _phone(
    ({AsyncValue<Object?>? async, List<MapEntry<String, List<_Row>>>? rows, AttentionSide side, List<ArkaSegment<AttentionSide>>? segments}) view,
    DateTime now,
    List<AttentionItem> team,
  ) {
    final children = <Widget>[];
    final segments = view.segments;
    if (segments != null) {
      children.addAll([const ArkaGap(4), ArkaSegmented<AttentionSide>(items: segments, selected: view.side, onSelect: _pick)]);
    }
    if (team.isNotEmpty) {
      children.add(ArkaLabel('Late with the team', first: segments == null, trailing: LabelHint('${team.length}')));
      children.add(ArkaGroup(children: [
        for (final i in team)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.red),
            title: i.leadName ?? 'A lead',
            subtitle: teamLateLine(i, now),
            trailing: i.covered ? const ArkaTag('Cover call', status: ArkaStatus.out, small: true) : null,
            chevron: i.path != null,
            onTap: i.path == null ? null : () => context.push(i.path!),
          ),
      ]));
    }
    final groups = view.rows;
    if (groups == null) {
      final error = view.async?.error;
      children.addAll([
        const ArkaGap(8),
        ArkaGroup(children: [
          if (error == null)
            const ArkaCell(leading: ArkaTile(icon: ArkaIcons.attention, color: ArkaTileColor.soft), title: 'Looking at what is late')
          else
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
              title: 'Needs attention could not load',
              subtitle: LeadsQueueRepository.explain(error),
              trailing: ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
            ),
        ]),
      ]);
    } else if (groups.isEmpty) {
      children.addAll([
        const ArkaGap(8),
        ArkaGroup(children: [
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.soft), title: 'Nothing needs attention', subtitle: _emptyWords(view.side)),
        ]),
      ]);
    } else {
      for (var g = 0; g < groups.length; g++) {
        final rows = groups[g].value;
        children.add(ArkaLabel(groups[g].key, first: g == 0 && segments == null, trailing: LabelHint('${rows.length}')));
        children.add(ArkaGroup(children: [
          for (final r in rows)
            if (r.feedbackId != null)
              // the name and the line whole, the two buttons under them
              ArkaCell(
                leading: ArkaTile(icon: r.icon, color: r.color),
                title: r.title,
                subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(r.line, style: ArkaType.sub),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: _decideButtons(r)),
                ]),
                onTap: r.path == null ? null : () => _go(r),
              )
            else
              ArkaCell(
                leading: ArkaTile(icon: r.icon, color: r.color),
                title: r.title,
                subtitle: r.line,
                trailing: r.tag == null ? null : ArkaTag(r.tag!, status: ArkaStatus.late, small: true),
                chevron: r.path != null,
                onTap: r.path == null ? null : () => _go(r),
              ),
        ]));
      }
    }
    children.add(ArkaCaption(_limitsWords(view.side)));
    return ArkaPage(
      navBar: ArkaNavBar(title: 'Needs attention', back: view.side == AttentionSide.jobs && segments == null ? 'Back' : 'Leads', onBack: _back),
      onRefresh: _refresh,
      children: children,
    );
  }

  // ---------------------------------------------------------------- Windows

  Widget _windows(
    ({AsyncValue<Object?>? async, List<MapEntry<String, List<_Row>>>? rows, AttentionSide side, List<ArkaSegment<AttentionSide>>? segments}) view,
    DateTime now,
    List<AttentionItem> team,
  ) {
    final groups = view.rows;
    final all = [for (final g in groups ?? const <MapEntry<String, List<_Row>>>[]) ...g.value];
    final date = DateFormat('EEEE, d MMMM').format(officeWall(now));
    final owners = <String, ({String name, int count})>{};
    for (final r in all) {
      final id = r.ownerId;
      if (id == null) continue;
      final o = owners[id];
      owners[id] = (name: r.ownerName ?? 'Someone', count: (o?.count ?? 0) + 1);
    }
    final shown = [
      for (final g in groups ?? const <MapEntry<String, List<_Row>>>[])
        MapEntry(g.key, [for (final r in g.value) if (_owner.isEmpty || r.ownerId == _owner) r]),
    ].where((g) => g.value.isNotEmpty).toList();
    final left = <Widget>[];
    final right = <Widget>[];
    for (var g = 0; g < shown.length; g++) {
      final rows = shown[g].value;
      final card = ArkaWinCard(
        title: shown[g].key,
        trailing: Text('${rows.length}', style: ArkaType.winCardTitle.copyWith(color: ArkaColors.ink2)),
        children: [
          ArkaRows(children: [
            for (final r in rows)
              ArkaRow(
                leading: ArkaTile(icon: r.icon, color: r.color),
                title: r.title,
                subtitle: r.line,
                trailing: r.feedbackId != null
                    ? Row(mainAxisSize: MainAxisSize.min, children: [_decideButtons(r)[0], const SizedBox(width: 8), _decideButtons(r)[1]])
                    : (r.tag == null ? null : ArkaTag(r.tag!, status: ArkaStatus.late, small: true)),
                onTap: r.path == null ? null : () => _go(r),
              ),
          ]),
        ],
      );
      (g.isEven ? left : right).add(card);
    }
    Widget column(List<Widget> cards) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 16), cards[i]],
        ]);
    final sorted = owners.entries.toList()..sort((a, b) => a.value.name.compareTo(b.value.name));
    final segments = view.segments;
    return ArkaWinPage(
      onRefresh: _refresh,
      children: [
        const ArkaCrumb(first: 'Leads', firstPath: '/leads', name: 'Needs attention'),
        ArkaTop(
          title: 'Needs attention',
          sub: groups == null ? date : '${all.length} past the time limit · $date, ${officeClock(now)} · the most late first',
          actions: [
            if (segments != null)
              SizedBox(width: 240, child: ArkaSegmented<AttentionSide>(items: segments, selected: view.side, onSelect: _pick, compact: true, margin: EdgeInsets.zero)),
            ArkaButton('Refresh', icon: ArkaIcons.refresh, kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
          ],
        ),
        if (sorted.length > 1)
          ArkaChips(padding: EdgeInsets.zero, children: [
            QueueChip('Everyone', count: all.length, on: _owner.isEmpty, onTap: () => setState(() => _owner = '')),
            for (final e in sorted) QueueChip(e.value.name, count: e.value.count, on: _owner == e.key, onTap: () => setState(() => _owner = _owner == e.key ? '' : e.key)),
          ]),
        if (team.isNotEmpty)
          ArkaWinCard(
            title: 'Late with the team',
            trailing: Text('${team.length}', style: ArkaType.winCardTitle.copyWith(color: ArkaColors.ink2)),
            children: [
              ArkaRows(children: [
                for (final i in team)
                  ArkaRow(
                    leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.red),
                    title: i.leadName ?? 'A lead',
                    subtitle: teamLateLine(i, now),
                    onTap: i.path == null ? null : () => context.push(i.path!),
                    trailing: i.covered ? const ArkaTag('Cover call', status: ArkaStatus.out, small: true) : null,
                  ),
              ]),
            ],
          ),
        if (groups == null)
          ArkaWinCard(children: [
            Row(children: [
              Expanded(child: Text(view.async?.error == null ? 'Looking at what is late' : LeadsQueueRepository.explain(view.async!.error!), style: ArkaType.winBody)),
              if (view.async?.error != null) ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
            ]),
          ])
        else if (shown.isEmpty)
          ArkaWinCard(children: [Text('Nothing needs attention. ${_emptyWords(view.side)}', style: ArkaType.winBody)])
        else
          ArkaWinColumns(flex: const [1, 1], children: [column(left), column(right)]),
        Text(_limitsWords(view.side), style: ArkaType.tiny),
      ],
    );
  }
}
