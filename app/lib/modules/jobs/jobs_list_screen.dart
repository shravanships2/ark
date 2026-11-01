import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';

/// Jobs: every job after booking that the person sees, by stage or by what needs action first, with what
/// each one waits for and on whom. Money shows only to those whose rights allow it.
class JobsListScreen extends ConsumerStatefulWidget {
  const JobsListScreen({super.key});

  @override
  ConsumerState<JobsListScreen> createState() => _JobsListScreenState();
}

class _JobsListScreenState extends ConsumerState<JobsListScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _stage = '';
  String _health = '';
  String _payWay = '';
  String _discom = '';

  /// '' follows the screen: by stage on a phone, needs action first on a wide window.
  String _order = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(jobListProvider);
    try {
      await ref.read(jobListProvider.future);
    } catch (_) {
      // the list shows the error itself
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(jobListProvider);
    final names = ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback;
    final staff = ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jobs'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: list.when(
          loading: () => const LoadingList('Loading the jobs'),
          error: (e, _) => ListView(children: [
            Note(icon: Icons.wifi_off_rounded, text: 'The jobs did not load. ${JobsRepository.explain(e)}', gold: true),
          ]),
          data: (items) => LayoutBuilder(builder: (context, box) => _page(context, items, names, staff, box.maxWidth)),
        ),
      ),
    );
  }

  bool _matches(JobRow j) {
    final q = _query;
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return j.customerName.toLowerCase().contains(q) ||
        (j.customerArea ?? '').toLowerCase().contains(q) ||
        j.jobNo.toLowerCase().contains(q.replaceAll('-', '_')) ||
        (digits.length >= 4 && j.customerPhones.any((p) => p.contains(digits)));
  }

  Widget _page(BuildContext context, List<JobListItem> items, StageNames names, Map<String, StaffInfo> staff, double width) {
    final wide = width >= 860;
    final order = _order.isEmpty ? (wide ? 'action' : 'stage') : _order;
    final running = [for (final i in items) if (!i.job.isCancelled) i];
    final cancelled = items.length - running.length;
    final pool = _health == JobHealth.cancelled.name ? [for (final i in items) if (i.job.isCancelled) i] : running;
    final shown = [
      for (final i in pool)
        if (_matches(i.job) &&
            (_stage.isEmpty || i.job.stage == _stage) &&
            (_health.isEmpty || i.status.health.name == _health) &&
            (_payWay.isEmpty || i.job.payWay == _payWay) &&
            (_discom.isEmpty || i.job.discom == _discom))
          i,
    ];
    int byAction(JobListItem a, JobListItem b) {
      final h = a.status.health.index.compareTo(b.status.health.index);
      return h != 0 ? h : b.daysHere.compareTo(a.daysHere);
    }

    int byStage(JobListItem a, JobListItem b) {
      final s = names.position('job', a.job.stage).compareTo(names.position('job', b.job.stage));
      return s != 0 ? s : byAction(a, b);
    }

    shown.sort(order == 'stage' ? byStage : byAction);
    final showMoney = shown.any((i) => i.job.seesMoney);

    final healthCounts = <JobHealth, int>{};
    for (final i in running) {
      healthCounts[i.status.health] = (healthCounts[i.status.health] ?? 0) + 1;
    }
    final stageCounts = <String, int>{};
    for (final i in running) {
      stageCounts[i.job.stage] = (stageCounts[i.job.stage] ?? 0) + 1;
    }

    final side = sideFor(width, 1280);
    final filters = Wrap(spacing: 8, runSpacing: 8, children: [
      _MenuChip(
        label: 'Stage',
        value: _stage,
        options: [
          ('', 'All stages'),
          for (final s in names.jobStages) (s.key, '${s.position} ${s.label}${stageCounts[s.key] == null ? '' : ', ${stageCounts[s.key]}'}'),
        ],
        onPick: (v) => setState(() => _stage = v),
      ),
      _MenuChip(
        label: 'Status',
        value: _health,
        options: [
          ('', 'All running'),
          for (final h in JobHealth.values)
            if (h != JobHealth.cancelled || cancelled > 0)
              (h.name, '${healthWords[h]}, ${h == JobHealth.cancelled ? cancelled : healthCounts[h] ?? 0}'),
        ],
        onPick: (v) => setState(() => _health = v),
      ),
      _MenuChip(
        label: 'Pay way',
        value: _payWay,
        options: const [('', 'Own funds and loan'), ('own_funds', 'Own funds'), ('bank_loan', 'Bank loan')],
        onPick: (v) => setState(() => _payWay = v),
      ),
      _MenuChip(
        label: 'DISCOM',
        value: _discom,
        options: const [('', 'Both'), ('Torrent Power', 'Torrent Power'), ('DVVNL', 'DVVNL')],
        onPick: (v) => setState(() => _discom = v),
      ),
      _MenuChip(
        label: 'Order',
        value: order,
        options: const [('stage', 'By stage'), ('action', 'Needs action first')],
        onPick: (v) => setState(() => _order = v),
      ),
    ]);

    final lateCount = healthCounts[JobHealth.late] ?? 0;
    final summary = [
      '${running.length} running',
      if (lateCount > 0) '$lateCount late on our side',
      if ((healthCounts[JobHealth.customer] ?? 0) > 0) '${healthCounts[JobHealth.customer]} waiting on the customer',
      dayWords(Ist.today(), relative: false),
    ].join(' · ');

    final content = <Widget>[];
    if (items.isEmpty) {
      content.add(const Note(icon: Icons.wb_sunny_outlined, text: 'No jobs yet. A job starts when a lead is marked Won.'));
    } else if (shown.isEmpty) {
      content.add(const Note(icon: Icons.search_off, text: 'No job matches. Clear the search or a filter.'));
    } else if (wide) {
      content.add(const SizedBox(height: 12));
      content.add(_JobTable(items: shown, names: names, staff: staff, showMoney: showMoney));
    } else if (order == 'stage') {
      for (final s in names.jobStages) {
        final here = [for (final i in shown) if (i.job.stage == s.key) i];
        if (here.isEmpty) continue;
        content.add(SectionLabel('${s.position} ${s.label} · ${here.length}'));
        content.add(Group(children: [for (final i in here) _JobTile(item: i, names: names, staff: staff)]));
      }
    } else {
      for (final h in JobHealth.values) {
        final here = [for (final i in shown) if (i.status.health == h) i];
        if (here.isEmpty) continue;
        content.add(SectionLabel('${healthWords[h]} · ${here.length}'));
        content.add(Group(children: [for (final i in here) _JobTile(item: i, names: names, staff: staff)]));
      }
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(side, 0, side, 28),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Text(summary, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Name, area, phone or job number',
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: filters),
        ...content,
        const Caption('"Waiting for" names the step and who has it. "Usually 15" is the normal time for that step, '
            'set in Settings. Own funds means the customer pays without a bank loan.'),
      ],
    );
  }
}

/// What the job waits for, and on whom.
String? waitingWords(JobListItem item, Map<String, StaffInfo> staff, {bool withWho = true}) {
  final s = item.waiting;
  if (s == null) {
    if (item.job.isCancelled) return null;
    return item.job.stage == 'service' ? null : 'Every step done: move it to the next stage';
  }
  final who = s.ownerId == null ? 'nobody yet' : staff[s.ownerId]?.name ?? 'someone';
  final tail = withWho ? ' · $who' : '';
  switch (s.kind) {
    case 'ask':
      return 'Customer: ${s.title}$tail';
    case 'check':
      return '${s.title}$tail';
  }
  return 'Us: ${s.title}$tail';
}

/// The money line, for those who see money: price, paid, and what is due now with whom and when.
String? moneyWords(JobListItem item, Map<String, StaffInfo> staff) {
  final j = item.job;
  if (!j.seesMoney) return null;
  final parts = <String>[inr(j.price)];
  if ((j.paidByCustomer ?? 0) > 0) parts.add('paid ${inr(j.paidByCustomer)}');
  final due = item.moneyDue;
  if (due != null) {
    final who = due.collectorId == null ? null : staff[due.collectorId]?.name;
    final when = due.collectAt == null ? (due.fromBank ? null : 'no date yet') : momentWords(due.collectAt);
    parts.add([
      due.fromBank ? '${inr(due.balance)} from the bank' : '${inr(due.balance)} due',
      if (who != null) who,
      if (when != null) when,
    ].join(', '));
  }
  return parts.join(' · ');
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.item, required this.names, required this.staff});

  final JobListItem item;
  final StageNames names;
  final Map<String, StaffInfo> staff;

  @override
  Widget build(BuildContext context) {
    final j = item.job;
    final waiting = waitingWords(item, staff);
    final money = moneyWords(item, staff);
    final pos = names.position('job', j.stage);
    return InkWell(
      onTap: () => context.go('/jobs/${j.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(9)),
            child: Text('$pos', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ArkaColors.tintDark)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(j.customerName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
              const SizedBox(height: 2),
              Text([j.shortLine, if (j.customerArea != null) j.customerArea!].join(' · '),
                  style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              if (waiting != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(waiting, style: const TextStyle(fontSize: 13, color: ArkaColors.ink)),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StatusPill(item.status),
                  if (j.cancelAsked) tonePill('Cancel asked', 'late'),
                  StagePath(total: names.stageCount, now: pos, stopped: j.isCancelled),
                  Text('${names.stage(j.stage)}, ${item.stepsDone} of ${item.stageSteps.length} steps',
                      style: const TextStyle(fontSize: 12, color: ArkaColors.ink3)),
                ]),
              ),
              if (money != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(money, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink2)),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The denser table for a wide Windows window.
class _JobTable extends StatelessWidget {
  const _JobTable({required this.items, required this.names, required this.staff, required this.showMoney});

  final List<JobListItem> items;
  final StageNames names;
  final Map<String, StaffInfo> staff;
  final bool showMoney;

  static const _head = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ArkaColors.ink2, letterSpacing: 0.3);
  static const _cell = TextStyle(fontSize: 13, color: ArkaColors.ink);
  static const _small = TextStyle(fontSize: 12, color: ArkaColors.ink2);

  List<Widget> _columns(List<Widget> cells) => [
        Expanded(flex: 24, child: cells[0]),
        Expanded(flex: 16, child: cells[1]),
        Expanded(flex: 26, child: cells[2]),
        Expanded(flex: 11, child: cells[3]),
        SizedBox(width: 52, child: cells[4]),
        const SizedBox(width: 12),
        Expanded(flex: 18, child: cells[5]),
        if (showMoney) ...[const SizedBox(width: 12), Expanded(flex: 20, child: cells[6])],
      ];

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
      child: Row(children: _columns(const [
        Text('CUSTOMER', style: _head),
        Text('STAGE', style: _head),
        Text('WAITING FOR', style: _head),
        Text('WITH', style: _head),
        Text('DAYS HERE', style: _head, textAlign: TextAlign.right),
        Text('STATUS', style: _head),
        Text('MONEY', style: _head),
      ])),
    );
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        header,
        for (final i in items) ...[
          const Divider(height: 1, color: ArkaColors.sep2),
          _row(context, i),
        ],
      ]),
    );
  }

  Widget _row(BuildContext context, JobListItem i) {
    final j = i.job;
    final pos = names.position('job', j.stage);
    final s = i.waiting;
    final who = s?.ownerId == null ? '' : staff[s!.ownerId]?.name ?? '';
    return InkWell(
      onTap: () => context.go('/jobs/${j.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: _columns([
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(j.customerName, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
            Text([j.shortLine, if (j.customerArea != null) j.customerArea!].join(' · '), style: _small),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$pos ${names.stage(j.stage)}', style: _cell),
            const SizedBox(height: 4),
            StagePath(total: names.stageCount, now: pos, stopped: j.isCancelled),
          ]),
          Text(waitingWords(i, staff, withWho: false) ?? '', style: _cell),
          Text(who, style: _cell),
          Text('${i.daysHere}', style: _cell, textAlign: TextAlign.right),
          Wrap(spacing: 4, runSpacing: 4, children: [
            StatusPill(i.status),
            if (j.cancelAsked) tonePill('Cancel asked', 'late'),
          ]),
          Text(moneyWords(i, staff) ?? '', style: _small),
        ])),
      ),
    );
  }
}

/// A filter that opens a short menu: "Stage: all stages".
class _MenuChip extends StatelessWidget {
  const _MenuChip({required this.label, required this.value, required this.options, required this.onPick});

  final String label;
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    var words = options.isEmpty ? '' : options.first.$2;
    for (final o in options) {
      if (o.$1 == value) words = o.$2;
    }
    final on = value.isNotEmpty && label != 'Order';
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onPick,
      itemBuilder: (context) => [
        for (final o in options) CheckedPopupMenuItem<String>(value: o.$1, checked: o.$1 == value, child: Text(o.$2)),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: on ? ArkaColors.mint : ArkaColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: on ? ArkaColors.tint : ArkaColors.sep),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('$label: $words', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: on ? ArkaColors.tintDark : ArkaColors.ink)),
          const SizedBox(width: 2),
          Icon(Icons.expand_more, size: 18, color: on ? ArkaColors.tintDark : ArkaColors.ink2),
        ]),
      ),
    );
  }
}
