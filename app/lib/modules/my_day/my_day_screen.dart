import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_rows.dart';
import 'my_day_sections.dart';
import 'my_day_time.dart';
import 'my_day_widgets.dart';
import 'task_done_sheet.dart';

/// My Day: everything the signed-in person has to do, in time order, for every role. Help requests first,
/// then late items, now, later today, tomorrow, the calls waiting while a helper tries, and what was done
/// today. Tapping a task opens its lead, its job, its technical check or the help request.
class MyDayScreen extends ConsumerStatefulWidget {
  const MyDayScreen({super.key});

  @override
  ConsumerState<MyDayScreen> createState() => _MyDayScreenState();
}

class _MyDayScreenState extends ConsumerState<MyDayScreen> {
  Timer? _tick;
  int _ticks = 0;
  DateTime _now = DateTime.now();
  String? _filter;

  @override
  void initState() {
    super.initState();
    // Every minute the sections are worked out again (a task turns late on time); every five the list reloads.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      setState(() => _now = DateTime.now());
      _ticks++;
      if (_ticks % 5 == 0) ref.invalidate(myDayProvider);
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(myDayProvider);
    try {
      await ref.read(myDayProvider.future);
    } catch (_) {
      // the list shows the error itself
    }
    if (mounted) setState(() => _now = DateTime.now());
  }

  /// Opens a task's page; My Day reloads when the person comes back, since the work happened there.
  Future<void> _open(String route) async {
    await context.push(route);
    if (!mounted) return;
    ref.invalidate(myDayProvider);
    setState(() => _now = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final day = ref.watch(myDayProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Day'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: day.when(
          loading: () => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [ListMessage(icon: Icons.checklist_rounded, text: 'Looking at your day')],
          ),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Note(icon: Icons.wifi_off_rounded, text: 'My Day could not load. ${MyDayRepository.explain(e)}', gold: true),
            ],
          ),
          data: _list,
        ),
      ),
    );
  }

  Widget _list(MyDayData d) {
    final now = _now;
    final filters = filterCounts(d.tasks, now);
    // A filter that has nothing left falls back to All.
    final filter = filters.any((f) => f.$1 == _filter) ? _filter : null;
    final groups = groupDay(d.tasks, now, filter: filter);
    final counts = countDay(d.tasks, now);
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: wideListPadding(context),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: Text(OfficeTime.longDate(now).toUpperCase(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink2, letterSpacing: 0.4)),
        ),
        _Summary(counts: counts),
        if (filters.length > 1) ...[
          const SizedBox(height: 14),
          Seg<String?>(
            items: [
              (null, 'All', counts.toDo),
              for (final (g, n) in filters) (g, groupWords[g] ?? humanize(g), n),
            ],
            selected: filter,
            onSelect: (v) => setState(() => _filter = v),
          ),
        ],
        if (groups.isEmpty)
          ListMessage(
            icon: Icons.wb_sunny_outlined,
            text: filter == null
                ? 'Nothing on your day. A task shows here as soon as it is yours.'
                : 'Nothing in ${groupWords[filter] ?? filter} today.',
          ),
        for (final g in groups) ...[
          DayLabel(_label(g, d), count: g.tasks.length, color: _labelColor(g.section)),
          Group(children: [for (final t in g.tasks) _row(t, g.section, d, now)]),
        ],
        if (groups.isNotEmpty)
          const Caption('Late first, then in time order. When two fall at the same time, the stronger lead comes first.'),
      ],
    );
  }

  String _label(DayGroup g, MyDayData d) {
    if (g.section != DaySection.trying) return sectionWords[g.section]!;
    final helpers = {for (final t in g.tasks) d.trying[t.leadId]?.toStaff};
    final only = helpers.length == 1 ? helpers.first : null;
    final name = only == null ? null : d.names[only];
    return name == null ? 'Help asked, your calls wait' : '$name is trying';
  }

  Color _labelColor(DaySection s) => switch (s) {
        DaySection.help => ArkaColors.out,
        DaySection.late => ArkaColors.late,
        _ => ArkaColors.ink2,
      };

  Widget _row(DayTask t, DaySection section, MyDayData d, DateTime now) {
    final route = routeFor(t);
    final VoidCallback? onTap = route == null ? null : () => _open(route);
    if (section == DaySection.help) {
      final ask = t.refId == null ? null : d.help[t.refId];
      return HelpRow(task: t, now: now, request: ask, fromName: ask == null ? null : d.names[ask.fromStaff], onTap: onTap);
    }
    if (section == DaySection.trying) {
      final ask = d.trying[t.leadId];
      return TryingRow(task: t, now: now, request: ask, helperName: ask == null ? null : d.names[ask.toStaff], onTap: onTap);
    }
    return TaskRow(
      task: t,
      section: section,
      now: now,
      job: t.jobId == null ? null : d.jobs[t.jobId],
      ownerName: t.ownerId == null ? null : d.names[t.ownerId],
      onTap: onTap,
      onDone: canMarkDone(t) ? () => showDoneSheet(context, t) : null,
    );
  }
}

/// The day in one card: how many left, how many done, by section, and a bar.
class _Summary extends StatelessWidget {
  const _Summary({required this.counts});

  final DayCounts counts;

  @override
  Widget build(BuildContext context) {
    final c = counts;
    String n(int count, String one, String many) => '$count ${count == 1 ? one : many}';
    final parts = [
      if (c.of(DaySection.help) > 0) n(c.of(DaySection.help), 'help request', 'help requests'),
      if (c.late > 0) '${c.late} late',
      if (c.of(DaySection.now) > 0) '${c.of(DaySection.now)} now',
      if (c.of(DaySection.later) > 0) '${c.of(DaySection.later)} later today',
      if (c.of(DaySection.tomorrow) > 0) '${c.of(DaySection.tomorrow)} tomorrow',
      if (c.of(DaySection.trying) > 0) n(c.of(DaySection.trying), 'call waiting for a helper', 'calls waiting for a helper'),
    ];
    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Text(c.toDo == 0 ? 'Nothing left for today' : '${c.toDo} to do',
                style: const TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: ArkaColors.ink)),
          ),
          if (c.done > 0)
            Text('${c.done} done today', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ok)),
        ]),
        if (parts.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(parts.join(' · '), style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
          ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: c.progress,
            minHeight: 6,
            backgroundColor: const Color(0xFFE5E5EA),
            color: ArkaColors.tint,
          ),
        ),
      ]),
    );
  }
}
