import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'leads_queue_models.dart';
import 'leads_queue_repository.dart';
import 'leads_queue_widgets.dart';
import 'leads_queue_words.dart';

/// Needs attention (/leads/attention; docs/build-14.md, 5.2): the first calls, follow-ups, call outcomes,
/// surveys and quotes that broke their time limit (needs_attention), grouped by kind, with whose they are
/// and how late; each opens its lead (a call waiting for its outcome opens the lead with its outcome
/// sheet). Holders of leads.all see everyone's, watchers the sales team's and their own, the others their
/// own. Live, and read again every five minutes since a time limit passes by the clock alone.
class NeedsAttentionScreen extends ConsumerStatefulWidget {
  const NeedsAttentionScreen({super.key});

  @override
  ConsumerState<NeedsAttentionScreen> createState() => _NeedsAttentionScreenState();
}

/// The tile of each kind: a late first call red, an overdue attempt orange, a call without its outcome
/// yellow, a survey to assign blue, a late quote indigo, no next action red, calls not logged gray.
(IconData, ArkaTileColor) attentionTile(String kind) => switch (kind) {
      'first_call_late' => (ArkaIcons.addPerson, ArkaTileColor.red),
      'attempt_overdue' => (ArkaIcons.call, ArkaTileColor.orange),
      'outcome_missing' => (ArkaIcons.call, ArkaTileColor.yellow),
      'survey_unassigned' => (ArkaIcons.calendarCheck, ArkaTileColor.blue),
      'quote_late' => (ArkaIcons.quotes, ArkaTileColor.indigo),
      'no_next_action' => (ArkaIcons.warning, ArkaTileColor.red),
      'unlogged_calls' => (ArkaIcons.call, ArkaTileColor.gray),
      _ => (ArkaIcons.attention, ArkaTileColor.gray),
    };

/// How late a row is now: the server's minutes, or more when the page has been open a while.
int attentionLate(AttentionItem i, DateTime now) {
  final due = i.dueAt;
  if (due == null) return i.lateMinutes;
  final m = now.toUtc().difference(due.toUtc()).inMinutes;
  return m > i.lateMinutes ? m : i.lateMinutes;
}

class _NeedsAttentionScreenState extends ConsumerState<NeedsAttentionScreen> {
  String _owner = '';
  Timer? _tick;

  @override
  void initState() {
    super.initState();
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
    ref.invalidate(needsAttentionProvider);
    try {
      await ref.read(needsAttentionProvider.future);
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

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final async = ref.watch(needsAttentionProvider);
    return ArkaFrame.isWide(context) ? _windows(async, now) : _phone(async, now);
  }

  String _title(AttentionItem i) => i.kind == 'unlogged_calls' ? (i.ownerName ?? 'Someone') : (i.leadName ?? 'A lead');

  Widget? _lateTag(AttentionItem i, DateTime now) {
    if (i.kind == 'unlogged_calls') return null;
    return ArkaTag(lateWords(attentionLate(i, now)), status: ArkaStatus.late, small: true);
  }

  void _go(AttentionItem i) {
    final path = i.path;
    if (path != null) context.push(path);
  }

  // ---------------------------------------------------------------- the phone

  Widget _phone(AsyncValue<List<AttentionItem>> async, DateTime now) {
    final children = <Widget>[];
    final items = async.valueOrNull;
    if (items == null) {
      final error = async.error;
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
    } else if (items.isEmpty) {
      children.addAll(const [
        ArkaGap(8),
        ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.soft),
            title: 'Nothing needs attention',
            subtitle: 'Every first call, follow-up and call outcome is in time.',
          ),
        ]),
      ]);
    } else {
      final groups = attentionGroups(items);
      for (var g = 0; g < groups.length; g++) {
        final kind = groups[g].key;
        final rows = groups[g].value;
        final (icon, color) = attentionTile(kind);
        children.add(ArkaLabel(attentionTitle(kind), first: g == 0, trailing: LabelHint('${rows.length}')));
        children.add(ArkaGroup(children: [
          for (final i in rows)
            ArkaCell(
              leading: ArkaTile(icon: icon, color: color),
              title: _title(i),
              subtitle: attentionLine(i, now),
              trailing: _lateTag(i, now),
              chevron: i.path != null,
              onTap: i.path == null ? null : () => _go(i),
            ),
        ]));
      }
    }
    children.add(const ArkaCaption('The time limits are in Settings, Sales: the first call, a try that is overdue, a call left without its outcome.'));
    return ArkaPage(
      navBar: ArkaNavBar(title: 'Needs attention', back: 'Leads', onBack: _back),
      onRefresh: _refresh,
      children: children,
    );
  }

  // ---------------------------------------------------------------- Windows

  Widget _windows(AsyncValue<List<AttentionItem>> async, DateTime now) {
    final items = async.valueOrNull;
    final date = DateFormat('EEEE, d MMMM').format(officeWall(now));
    final owners = <String, ({String name, int count})>{};
    for (final i in items ?? const <AttentionItem>[]) {
      final id = i.ownerId;
      if (id == null) continue;
      final o = owners[id];
      owners[id] = (name: i.ownerName ?? 'Someone', count: (o?.count ?? 0) + 1);
    }
    final shown = [
      for (final i in items ?? const <AttentionItem>[])
        if (_owner.isEmpty || i.ownerId == _owner) i,
    ];
    final groups = attentionGroups(shown);
    final left = <Widget>[];
    final right = <Widget>[];
    for (var g = 0; g < groups.length; g++) {
      final kind = groups[g].key;
      final rows = groups[g].value;
      final (icon, color) = attentionTile(kind);
      final card = ArkaWinCard(
        title: attentionTitle(kind),
        trailing: Text('${rows.length}', style: ArkaType.winCardTitle.copyWith(color: ArkaColors.ink2)),
        children: [
          ArkaRows(children: [
            for (final i in rows)
              ArkaRow(
                leading: ArkaTile(icon: icon, color: color),
                title: _title(i),
                subtitle: attentionLine(i, now),
                trailing: _lateTag(i, now),
                onTap: i.path == null ? null : () => _go(i),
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
    return ArkaWinPage(
      onRefresh: _refresh,
      children: [
        const ArkaCrumb(first: 'Leads', firstPath: '/leads', name: 'Needs attention'),
        ArkaTop(
          title: 'Needs attention',
          sub: items == null ? date : '${items.length} past the time limit · $date, ${officeClock(now)} · the most late first',
          actions: [ArkaButton('Refresh', icon: ArkaIcons.refresh, kind: ArkaButtonKind.tint, small: true, onPressed: _refresh)],
        ),
        if (sorted.length > 1)
          ArkaChips(padding: EdgeInsets.zero, children: [
            QueueChip('Everyone', count: items?.length, on: _owner.isEmpty, onTap: () => setState(() => _owner = '')),
            for (final e in sorted) QueueChip(e.value.name, count: e.value.count, on: _owner == e.key, onTap: () => setState(() => _owner = _owner == e.key ? '' : e.key)),
          ]),
        if (items == null)
          ArkaWinCard(children: [
            Row(children: [
              Expanded(child: Text(async.error == null ? 'Looking at what is late' : LeadsQueueRepository.explain(async.error!), style: ArkaType.winBody)),
              if (async.error != null) ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
            ]),
          ])
        else if (shown.isEmpty)
          ArkaWinCard(children: [Text('Nothing needs attention. Every first call, follow-up and call outcome is in time.', style: ArkaType.winBody)])
        else
          ArkaWinColumns(flex: const [1, 1], children: [column(left), column(right)]),
        Text('The time limits are in Settings, Sales: the first call, a try that is overdue, a call left without its outcome. Each row opens its lead.', style: ArkaType.tiny),
      ],
    );
  }
}
