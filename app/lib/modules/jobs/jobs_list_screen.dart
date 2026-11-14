import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../people/people_repository.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'jobs_words.dart';

/// Jobs: every job after booking the person sees. On Windows the table of the Jobs board (what needs
/// action first) or the Board view, a column per stage; on the phone the list by stage. Money shows
/// only to those whose rights allow it (job_list.price).
class JobsListScreen extends ConsumerStatefulWidget {
  const JobsListScreen({super.key, this.view = JobsView.list});

  /// The Windows view to start on.
  final JobsView view;

  @override
  ConsumerState<JobsListScreen> createState() => _JobsListScreenState();
}

enum JobsView { list, board }

class _JobsListScreenState extends ConsumerState<JobsListScreen> {
  final _search = TextEditingController();
  late JobsView _view = widget.view;
  String _query = '';
  String _stage = '';
  JobHealth? _health;
  String _payWay = '';
  String _discom = '';
  String _owner = '';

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

  bool _matches(JobRow j) {
    final q = _query;
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return j.customerName.toLowerCase().contains(q) ||
        (j.customerArea ?? '').toLowerCase().contains(q) ||
        j.jobNo.toLowerCase().contains(q.replaceAll('-', '_')) ||
        (digits.length >= 4 && j.customerPhones.any((p) => p.contains(digits)));
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final list = ref.watch(jobListProvider);
    final names = ref.watch(jobStageNamesProvider).valueOrNull ?? StageNames.fallback;
    final staff = ref.watch(jobStaffProvider).valueOrNull ?? const <String, StaffInfo>{};
    ref.watch(myRightsProvider);
    final wide = ArkaFrame.isWide(context);
    return list.when(
      loading: () => wide ? _WinFrame(title: 'Jobs', sub: 'Looking at the jobs', onRefresh: _refresh, child: const _WinWords('Looking at the jobs')) : _phoneShell(const [LoadingCell('Looking at the jobs')]),
      error: (e, _) => wide
          ? _WinFrame(title: 'Jobs', sub: 'The jobs could not load', onRefresh: _refresh, child: _WinWords(JobsRepository.explain(e), onRetry: _refresh))
          : _phoneShell([ErrorCell(title: 'The jobs could not load', error: e, onRetry: _refresh)]),
      data: (items) {
        final shown = _Shown(items: items, now: now, query: _matches, stage: _stage, health: _health, payWay: _payWay, discom: _discom, owner: _owner);
        return wide ? _windows(shown, names, staff, now) : _phone(shown, names, staff, now);
      },
    );
  }

  Widget _phoneShell(List<Widget> children) => ArkaPage(onRefresh: _refresh, children: [const ArkaLargeTitle(eyebrow: 'Jobs', title: 'Jobs'), ...children]);

  // ---------------------------------------------------------------- the phone

  Widget _phone(_Shown shown, StageNames names, Map<String, StaffInfo> staff, DateTime now) {
    final running = shown.running;
    final counts = shown.healthCounts;
    int of(JobHealth h) => counts[h] ?? 0;
    final loans = running.where((i) => i.job.isLoan).length;
    final torrent = running.where((i) => discomShort(i.job.discom) == 'Torrent').length;
    final dvvnl = running.where((i) => discomShort(i.job.discom) == 'DVVNL').length;
    final groups = <Widget>[];
    for (final st in names.jobStages) {
      final here = [for (final i in shown.list) if (i.job.stage == st.key) i];
      if (here.isEmpty) continue;
      groups.add(ArkaLabel('${st.position} ${st.label}', trailing: Text('${here.length}', style: ArkaType.label)));
      groups.add(ArkaGroup(children: [for (final i in here) _PhoneCell(item: i, names: names, now: now)]));
    }
    final cancelled = [for (final i in shown.list) if (i.job.isCancelled) i];
    if (cancelled.isNotEmpty) {
      groups.add(ArkaLabel('Cancelled', trailing: Text('${cancelled.length}', style: ArkaType.label)));
      groups.add(ArkaGroup(children: [for (final i in cancelled) _PhoneCell(item: i, names: names, now: now)]));
    }
    return ArkaPage(
      onRefresh: _refresh,
      children: [
        ArkaLargeTitle(eyebrow: '${running.length} running · by stage', title: 'Jobs'),
        ArkaSearchField(hint: 'Name, phone or job number', controller: _search, onChanged: (v) => setState(() => _query = v.trim().toLowerCase())),
        const ArkaGap(14),
        ArkaWidgetGrid(children: [
          ArkaWidget(number: '${running.length}', label: 'Running', onTap: () => setState(() => _health = null)),
          ArkaWidget(number: '${of(JobHealth.late)}', label: 'We are late', look: of(JobHealth.late) > 0 ? ArkaWidgetLook.red : ArkaWidgetLook.plain, onTap: () => setState(() => _health = JobHealth.late)),
          ArkaWidget(number: '${of(JobHealth.outside)}', label: 'Outside, over time', onTap: () => setState(() => _health = JobHealth.outside)),
        ]),
        const ArkaGap(10),
        ArkaWidgetGrid(children: [
          ArkaWidget(number: '${of(JobHealth.customer)}', label: 'Waiting on the customer', look: of(JobHealth.customer) > 0 ? ArkaWidgetLook.gold : ArkaWidgetLook.plain, onTap: () => setState(() => _health = JobHealth.customer)),
          ArkaWidget(number: '${of(JobHealth.waiting)}', label: 'Waiting, in time', onTap: () => setState(() => _health = JobHealth.waiting)),
          ArkaWidget(number: '${of(JobHealth.onTrack) + of(JobHealth.ready) + of(JobHealth.service)}', label: 'On track', onTap: () => setState(() => _health = JobHealth.onTrack)),
        ]),
        const ArkaGap(14),
        ArkaChips(children: [
          ArkaChip('All ${running.length}', state: _health == null && _payWay.isEmpty && _discom.isEmpty ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() {
            _health = null;
            _payWay = '';
            _discom = '';
          })),
          for (final h in [JobHealth.late, JobHealth.outside, JobHealth.customer])
            if (of(h) > 0)
              ArkaChip('${h == JobHealth.late ? 'We are late' : h == JobHealth.outside ? 'Outside' : 'Customer'} ${of(h)}', state: _health == h ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _health = _health == h ? null : h)),
          if (loans > 0) ArkaChip('Loan $loans', state: _payWay == 'bank_loan' ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _payWay = _payWay == 'bank_loan' ? '' : 'bank_loan')),
          if (torrent > 0) ArkaChip('Torrent $torrent', state: _discom == 'Torrent' ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _discom = _discom == 'Torrent' ? '' : 'Torrent')),
          if (dvvnl > 0) ArkaChip('DVVNL $dvvnl', state: _discom == 'DVVNL' ? ArkaChipState.on : ArkaChipState.plain, onTap: () => setState(() => _discom = _discom == 'DVVNL' ? '' : 'DVVNL')),
        ]),
        if (shown.items.isEmpty) ...[
          const ArkaGap(14),
          const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.jobs, color: ArkaTileColor.soft), title: 'No jobs yet', subtitle: 'A job starts when a lead is marked Won')]),
        ] else if (shown.list.isEmpty) ...[
          const ArkaGap(14),
          const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.search, color: ArkaTileColor.soft), title: 'No job matches', subtitle: 'Clear the search or a filter')]),
        ] else
          ...groups,
        const ArkaCaption('Each job says what it waits for and who has it. "Day 6 of 15" is the usual time for that office, set in Settings.'),
        const ArkaGap(14),
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.place, color: ArkaTileColor.teal),
            title: 'Outside work',
            subtitle: 'Tasks at the DISCOM offices, the banks and the portals, by place, and trips',
            chevron: true,
            onTap: () => context.push('/outside'),
          ),
          if (_canImport)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.add, color: ArkaTileColor.purple),
              title: 'Add a running job',
              subtitle: 'A customer already in progress: at the stage reached, with the money received',
              chevron: true,
              onTap: () => context.push('/jobs/running'),
            ),
        ]),
      ],
    );
  }

  /// Outside work and, for the CEO, Add a running job: at the end of the filters on Windows.
  List<Widget> _winLinks() => [
        ArkaChip('Outside work', icon: ArkaIcons.place, onTap: () => context.push('/outside')),
        if (_canImport) ArkaChip('Add a running job', icon: ArkaIcons.add, onTap: () => context.push('/jobs/running')),
      ];

  /// Add a running job: the CEO (Settings).
  bool get _canImport => (ref.read(myRightsProvider).valueOrNull ?? const <String>{}).contains('settings.edit');

  // ---------------------------------------------------------------- Windows

  Widget _windows(_Shown shown, StageNames names, Map<String, StaffInfo> staff, DateTime now) {
    final running = shown.running;
    final counts = shown.healthCounts;
    int of(JobHealth h) => counts[h] ?? 0;
    final date = DateFormat('EEEE, d MMMM').format(Ist.of(now));
    final seesMoney = shown.items.any((i) => i.job.seesMoney);
    final isList = _view == JobsView.list;
    final sub = isList
        ? '${running.length} running · $date · sorted by what needs action first'
        : '${running.length} running, by stage · $date · each card says what we are waiting for, since when, and who has it';
    var bankDue = 0.0;
    var bankJobs = 0;
    for (final i in running) {
      final d = i.moneyDue;
      if (d != null && d.fromBank) {
        bankDue += d.balance;
        bankJobs++;
      }
    }
    final owners = <String, String>{};
    for (final i in running) {
      final w = i.waiting;
      if (w?.ownerId != null) owners[w!.ownerId!] = staff[w.ownerId]?.name ?? 'someone';
    }
    final ownerNames = owners.entries.toList()..sort((a, b) => a.value.compareTo(b.value));

    return ArkaWinPage(
      onRefresh: _refresh,
      children: [
        ArkaTop(title: 'Jobs', sub: sub, actions: [
          ArkaSegmented<JobsView>(
            compact: true,
            items: const [ArkaSegment(JobsView.list, 'List', icon: ArkaIcons.list), ArkaSegment(JobsView.board, 'Board', icon: ArkaIcons.board)],
            selected: _view,
            onSelect: (v) => setState(() => _view = v),
          ),
          ArkaWinSearch(hint: 'Name, phone, job number or serial', controller: _search, onChanged: (v) => setState(() => _query = v.trim().toLowerCase())),
          if (isList) ArkaButton('Export to Excel', icon: ArkaIcons.exportExcel, kind: ArkaButtonKind.tint, small: true, onPressed: () => _export(shown, names, staff, now)),
          RefreshButton(onPressed: _refresh),
        ]),
        if (isList)
          ArkaKpiRow(columns: 5, children: [
            ArkaKpi(label: 'Running jobs', number: '${running.length}', onTap: () => setState(() => _health = null)),
            ArkaKpi(label: 'We are late', number: '${of(JobHealth.late)}', small: 'on our side', look: of(JobHealth.late) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain, onTap: () => setState(() => _health = JobHealth.late)),
            ArkaKpi(label: 'Outside, over its usual time', number: '${of(JobHealth.outside)}', small: 'DISCOM, bank or portal', onTap: () => setState(() => _health = JobHealth.outside)),
            ArkaKpi(label: 'Waiting on the customer', number: '${of(JobHealth.customer)}', look: of(JobHealth.customer) > 0 ? ArkaKpiLook.gold : ArkaKpiLook.plain, onTap: () => setState(() => _health = JobHealth.customer)),
            if (seesMoney)
              ArkaKpi(label: 'Expected from banks', number: inr(bankDue), small: bankJobs == 1 ? 'on 1 job' : 'on $bankJobs jobs')
            else
              ArkaKpi(label: 'On track', number: '${of(JobHealth.onTrack) + of(JobHealth.ready)}', look: ArkaKpiLook.green, onTap: () => setState(() => _health = JobHealth.onTrack)),
          ]),
        if (isList)
          ArkaChips(padding: EdgeInsets.zero, children: [
            _MenuChip(
              label: 'Stage',
              value: _stage,
              allWords: 'all',
              options: [for (final s in names.jobStages) (s.key, '${s.position} ${s.label}')],
              onPick: (v) => setState(() => _stage = v),
            ),
            _MenuChip(label: 'DISCOM', value: _discom, allWords: 'all', options: const [('Torrent', 'Torrent'), ('DVVNL', 'DVVNL')], onPick: (v) => setState(() => _discom = v)),
            _MenuChip(label: '', value: _payWay, allWords: 'Own funds and loan', options: const [('own_funds', 'Own funds'), ('bank_loan', 'Bank loan')], onPick: (v) => setState(() => _payWay = v)),
            _MenuChip(label: 'Owner', value: _owner, allWords: 'all', options: [for (final o in ownerNames) (o.key, o.value)], onPick: (v) => setState(() => _owner = v)),
            if (_health != null) ArkaChip(healthWords[_health] ?? '', state: ArkaChipState.on, trailing: ArkaIcons.close, onTap: () => setState(() => _health = null)),
            ..._winLinks(),
          ])
        else
          ArkaChips(padding: EdgeInsets.zero, children: [
            for (final h in [JobHealth.late, JobHealth.outside, JobHealth.customer, JobHealth.waiting, JobHealth.onTrack])
              _DotChip('${healthWords[h]} ${h == JobHealth.onTrack ? of(h) + of(JobHealth.ready) + of(JobHealth.service) : of(h)}', color: statusOf(h).foreground, selected: _health == h, onTap: () => setState(() => _health = _health == h ? null : h)),
            ..._winLinks(),
          ]),
        if (shown.items.isEmpty)
          const _WinWords('No jobs yet. A job starts when a lead is marked Won.')
        else if (shown.list.isEmpty)
          const _WinWords('No job matches. Clear the search or a filter.')
        else if (isList)
          _JobTable(items: shown.list, names: names, staff: staff, now: now, showMoney: seesMoney)
        else
          _Board(items: shown.list, names: names, staff: staff, now: now),
        Text(
          isList
              ? '"Waiting for" names the thing and the date it started; "usually 15" is the normal time for that office, set in Settings. Own funds means the customer pays without a bank loan.'
              : '"Usually 15 days" is the normal time for that office, set in Settings; "day 9" means 9 days in and within it, "4 days over" means past it. Stage 9, Service, has its own list of AMC visits and complaints.',
          style: ArkaType.tiny,
        ),
      ],
    );
  }

  /// The list as a table for Excel: tab-separated rows on the clipboard, to paste into a sheet.
  Future<void> _export(_Shown shown, StageNames names, Map<String, StaffInfo> staff, DateTime now) async {
    final rows = <List<String>>[
      ['Customer', 'Job', 'kW', 'DISCOM', 'Pay way', 'Area', 'Stage', 'Waiting for', 'Owner', 'Days here', 'Status', 'Money due'],
      for (final i in shown.list)
        [
          i.job.customerName,
          i.job.jobNoText,
          plainNumber(i.job.systemKw),
          i.job.discom ?? '',
          i.job.isCommercial ? 'commercial' : wordFor(payWayWords, i.job.payWay),
          i.job.customerArea ?? '',
          names.numbered(i.job.stage),
          waitingFor(i, now),
          ownerName(i.waiting, staff),
          '${i.daysHere(now)}',
          [if (i.job.cancelAsked) 'Cancel asked', i.status.words].join('; '),
          moneyDue(i, staff, now).words,
        ],
    ];
    final text = rows.map((r) => r.map((c) => c.replaceAll('\t', ' ').replaceAll('\n', ' ')).join('\t')).join('\n');
    await copyWords(context, text, '${shown.list.length} rows copied as a table. Paste them into Excel.');
  }
}

/// The items after the search and the filters, sorted by what needs action first.
class _Shown {
  _Shown({
    required this.items,
    required this.now,
    required bool Function(JobRow) query,
    required String stage,
    required JobHealth? health,
    required String payWay,
    required String discom,
    required String owner,
  }) {
    running = [for (final i in items) if (!i.job.isCancelled) i];
    for (final i in running) {
      healthCounts[i.status.health] = (healthCounts[i.status.health] ?? 0) + 1;
    }
    final pool = health == JobHealth.cancelled ? [for (final i in items) if (i.job.isCancelled) i] : running;
    bool healthOk(JobListItem i) {
      if (health == null) return true;
      if (health == JobHealth.onTrack) return i.status.health == JobHealth.onTrack || i.status.health == JobHealth.ready || i.status.health == JobHealth.service;
      return i.status.health == health;
    }

    list = [
      for (final i in pool)
        if (query(i.job) &&
            (stage.isEmpty || i.job.stage == stage) &&
            healthOk(i) &&
            (payWay.isEmpty || i.job.payWay == payWay) &&
            (discom.isEmpty || discomShort(i.job.discom) == discom) &&
            (owner.isEmpty || i.waiting?.ownerId == owner))
          i,
    ];
    list.sort((a, b) {
      final h = a.status.health.index.compareTo(b.status.health.index);
      if (h != 0) return h;
      final att = (isAttention(b, now) ? 1 : 0).compareTo(isAttention(a, now) ? 1 : 0);
      if (att != 0) return att;
      return b.daysHere(now).compareTo(a.daysHere(now));
    });
  }

  final List<JobListItem> items;
  final DateTime now;
  late final List<JobListItem> running;
  late final List<JobListItem> list;
  final healthCounts = <JobHealth, int>{};
}

/// One job on the phone list: the stage's icon on a soft tile in the status colour, the name, the
/// line and what it waits for, and the status in a small tag.
class _PhoneCell extends StatelessWidget {
  const _PhoneCell({required this.item, required this.names, required this.now});

  final JobListItem item;
  final StageNames names;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final j = item.job;
    final h = item.status.health;
    final tile = switch (h) {
      JobHealth.late => ArkaTileColor.softRed,
      JobHealth.outside => ArkaTileColor.softBlue,
      JobHealth.customer => ArkaTileColor.softGold,
      JobHealth.waiting || JobHealth.cancelled => ArkaTileColor.softGray,
      _ => ArkaTileColor.softGreen,
    };
    final short = switch (h) {
      JobHealth.late => item.status.words.replaceFirst('We are ', ''),
      JobHealth.outside => item.status.words.replaceFirst(RegExp(r' the usual.*$'), ''),
      JobHealth.customer => item.status.words.startsWith('Needs') ? 'Needs the code' : (item.status.words.startsWith('Promised') ? 'Promised' : 'Customer'),
      JobHealth.waiting => item.status.words.replaceFirst(', usually ', ' of '),
      _ => item.status.words,
    };
    final waiting = waitingFor(item, now);
    return ArkaCell(
      leading: ArkaTile(color: tile, child: stageIcon(names.position('job', j.stage), size: 17)),
      title: j.customerName,
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(j.shortLine, style: ArkaType.sub),
        Text(waiting, style: ArkaType.sub.copyWith(color: h == JobHealth.late ? ArkaColors.late : ArkaColors.ink)),
      ]),
      trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        ArkaTag(short, status: statusOf(h), small: true),
        if (j.cancelAsked) const Padding(padding: EdgeInsets.only(top: 4), child: ArkaTag('Cancel asked', status: ArkaStatus.late, small: true)),
      ]),
      onTap: () => context.push('/jobs/${j.id}'),
    );
  }
}

/// The table of the Jobs board: Customer, Stage, Waiting for, Owner, Days here, Status, Money due.
class _JobTable extends StatelessWidget {
  const _JobTable({required this.items, required this.names, required this.staff, required this.now, required this.showMoney});

  final List<JobListItem> items;
  final StageNames names;
  final Map<String, StaffInfo> staff;
  final DateTime now;
  final bool showMoney;

  @override
  Widget build(BuildContext context) {
    return ArkaTable(
      columns: [
        const ArkaTableColumn('Customer', flex: 1.5),
        const ArkaTableColumn('Stage', flex: 1.25),
        const ArkaTableColumn('Waiting for', flex: 2.05),
        const ArkaTableColumn('Owner', flex: 0.78),
        const ArkaTableColumn('Days here', width: 92, right: true),
        const ArkaTableColumn('Status', flex: 2.1),
        if (showMoney) const ArkaTableColumn('Money due', flex: 1.65, right: true),
      ],
      rows: [
        for (final i in items)
          ArkaTableRow(
            attention: isAttention(i, now),
            [
              _tap(context, i, ArkaTableName(i.job.customerName, line: i.job.shortLine)),
              _tap(context, i, ArkaTableText(names.numbered(i.job.stage))),
              _tap(context, i, ArkaTableText(waitingFor(i, now))),
              _tap(context, i, ArkaTableText(ownerName(i.waiting, staff))),
              _tap(context, i, ArkaTableText('${i.daysHere(now)}', tabular: true)),
              _tap(
                context,
                i,
                Wrap(spacing: 4, runSpacing: 4, children: [
                  if (i.job.cancelAsked) const ArkaTag('Cancel asked', status: ArkaStatus.late, small: true),
                  ArkaTag(i.status.words, status: statusOf(i.status.health), small: true),
                ]),
              ),
              if (showMoney)
                _tap(context, i, Builder(builder: (context) {
                  final m = moneyDue(i, staff, now);
                  return m.strong ? ArkaTableText(m.words, bold: true, tabular: true) : ArkaTableText(m.words, tiny: true);
                })),
            ],
          ),
      ],
    );
  }

  Widget _tap(BuildContext context, JobListItem i, Widget child) => GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => context.push('/jobs/${i.job.id}'), child: child);
}

/// The Board view: a column per stage (Service has its own list) with a card per job.
class _Board extends StatelessWidget {
  const _Board({required this.items, required this.names, required this.staff, required this.now});

  final List<JobListItem> items;
  final StageNames names;
  final Map<String, StaffInfo> staff;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final stages = [for (final s in names.jobStages) if (s.key != 'service') s];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var n = 0; n < stages.length; n++) ...[
        if (n > 0) const SizedBox(width: 10),
        Expanded(
          child: Builder(builder: (context) {
            final s = stages[n];
            final here = [for (final i in items) if (i.job.stage == s.key && !i.job.isCancelled) i];
            return ArkaBoardColumn(
              title: '${s.position} ${s.key == 'discom_approval' ? 'Approval' : s.label}',
              count: here.length,
              children: [
                for (final i in here)
                  ArkaBoardCard(
                    title: i.job.customerName,
                    line: i.job.shortLine,
                    tag: ArkaTag(boardTag(i, now), status: statusOf(i.status.health), small: true, wrap: true),
                    note: boardNote(i, staff, now),
                    onTap: () => context.push('/jobs/${i.job.id}'),
                  ),
              ],
            );
          }),
        ),
      ],
    ]);
  }
}

/// A filter chip that opens a short menu: "Stage: all", "Owner: Akansha".
class _MenuChip extends StatelessWidget {
  const _MenuChip({required this.label, required this.value, required this.allWords, required this.options, required this.onPick});

  final String label;
  final String value;
  final String allWords;
  final List<(String, String)> options;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    var words = allWords;
    for (final o in options) {
      if (o.$1 == value) words = o.$2;
    }
    final text = label.isEmpty ? words : '$label: $words';
    return PopupMenuButton<String>(
      tooltip: label.isEmpty ? allWords : label,
      onSelected: onPick,
      itemBuilder: (context) => [
        PopupMenuItem<String>(value: '', child: Text(allWords, style: ArkaType.winBody)),
        for (final o in options) PopupMenuItem<String>(value: o.$1, child: Text(o.$2, style: ArkaType.winBody)),
      ],
      child: ArkaChip(text, state: value.isEmpty ? ArkaChipState.plain : ArkaChipState.selected, trailing: ArkaIcons.chevronDown),
    );
  }
}

/// A chip with a coloured dot before the words, as the Board's filters have (core/ui's ArkaChip has
/// an icon but no dot): the same 36 px white stadium.
class _DotChip extends StatelessWidget {
  const _DotChip(this.label, {required this.color, required this.selected, required this.onTap});

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? ArkaColors.mint : ArkaColors.card,
      shape: StadiumBorder(side: selected ? const BorderSide(color: ArkaColors.tint, width: 1.5) : BorderSide.none),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ArkaDot(color: color),
            const SizedBox(width: 6),
            Text(label, style: ArkaType.chip.copyWith(color: selected ? ArkaColors.tintDark : ArkaColors.ink, fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

/// The Windows page while it loads or when it could not.
class _WinFrame extends StatelessWidget {
  const _WinFrame({required this.title, required this.sub, required this.onRefresh, required this.child});

  final String title;
  final String sub;
  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ArkaWinPage(onRefresh: onRefresh, children: [ArkaTop(title: title, sub: sub, actions: [RefreshButton(onPressed: onRefresh)]), child]);
  }
}

/// A line of words in a white card on a Windows page, with Try again when there is something to retry.
class _WinWords extends StatelessWidget {
  const _WinWords(this.words, {this.onRetry});

  final String words;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return ArkaWinCard(children: [
      Row(children: [
        const ArkaTile(icon: ArkaIcons.jobs, color: ArkaTileColor.soft),
        const SizedBox(width: 12),
        Expanded(child: Text(words, style: ArkaType.winBody)),
        if (onRetry != null) ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: onRetry),
      ]),
    ]);
  }
}
