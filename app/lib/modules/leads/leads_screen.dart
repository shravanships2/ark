import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/clock.dart';
import '../../core/contact.dart' show openWhatsApp;
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../calls/call_tracker.dart' show callTrackerProvider;
import 'leads_queue_models.dart';
import 'leads_queue_repository.dart';
import 'leads_queue_widgets.dart';
import 'leads_queue_words.dart';

/// The Windows views of Leads.
enum LeadsView { list, pipeline }

/// Leads (docs/build-14.md, 5.2). The telecaller, and whoever sees every lead, gets the work queues: Due now
/// (late, due within the hour, or a deadline task due today), New, Follow-ups, Visits, Nurture, All, and
/// Team for watchers (LeadQueue board). An executive gets My leads: his own leads and those he helps on
/// (LeadQueueExec board). On Windows the queues are a table with filters and Give to for several leads at
/// once, or the Pipeline, a column per stage. Live: the rows reload when leads, tasks, visits or quotes
/// change anywhere.
class LeadsScreen extends ConsumerStatefulWidget {
  const LeadsScreen({super.key, this.queue, this.view = LeadsView.list});

  /// The queue to open on (Due now).
  final LeadQueue? queue;

  /// The Windows view to open on.
  final LeadsView view;

  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen> {
  late LeadQueue _queue = widget.queue ?? LeadQueue.dueNow;
  late LeadsView _view = widget.view;
  final _search = TextEditingController();
  String _query = '';

  /// The search the server looks up closed leads for, a moment after the typing stops.
  String _closedQuery = '';
  Timer? _searchWait;
  String _stage = '';
  String _pay = '';
  String _source = '';
  String _owner = '';
  final Set<String> _picked = {};
  bool _giving = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // "3 min left" and "1 h late" follow the clock, not only the data
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _searchWait?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String v) {
    final q = v.trim();
    setState(() => _query = q);
    _searchWait?.cancel();
    _searchWait = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _closedQuery = q);
    });
  }

  /// Lost, Disqualified and won leads matching the search, from the server.
  List<QueueLead> _closedMatches() {
    if (_query.isEmpty || _closedQuery.length < 2 || _closedQuery != _query) return const [];
    return ref.watch(queueSearchProvider(_closedQuery)).valueOrNull ?? const <QueueLead>[];
  }

  Future<void> _refresh() async {
    ref.invalidate(queueLeadsProvider);
    ref.invalidate(callsToLogProvider);
    ref.invalidate(needsAttentionProvider);
    try {
      await ref.read(queueLeadsProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  void _open(QueueLead l) => context.push('/leads/${l.id}');

  void _pick(LeadQueue q) => setState(() {
        _queue = q;
        _query = '';
        _closedQuery = '';
        _search.clear();
        _picked.clear();
      });

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final rightsAsync = ref.watch(queueRightsProvider);
    final rights = rightsAsync.valueOrNull ?? const QueueRights({});
    final me = ref.watch(meProvider).valueOrNull;
    final leads = ref.watch(queueLeadsProvider);
    final staff = ref.watch(queueStaffProvider).valueOrNull ?? const <QueueStaff>[];
    final viewer = QueueViewer(rights: rights, meId: me?.id);
    // Hot shows once the leads carry the rating (a database from Build 16 on)
    final queues = queuesFor(rights, rated: leads.valueOrNull?.any((l) => l.hasRating) ?? false);
    final queue = queues.contains(_queue) ? _queue : LeadQueue.dueNow;
    final state = _Loaded(
      now: now,
      rights: rights,
      viewer: viewer,
      queues: queues,
      queue: queue,
      meName: me?.name,
      staff: staff,
      leads: leads,
      rightsLoading: rightsAsync.isLoading && !rightsAsync.hasValue,
    );
    return PlainFields(child: ArkaFrame.isWide(context) ? _windows(state) : _phone(state));
  }

  // ---------------------------------------------------------------- the phone

  Widget _phone(_Loaded s) {
    final all = s.leads.valueOrNull ?? const <QueueLead>[];
    final counts = queueCounts(all, s.queues, now: s.now, viewer: s.viewer);
    final open = all.where((l) => isWorked(l) && l.isOpen).length;
    final calls = ref.watch(callsToLogProvider).valueOrNull ?? const <CallToLog>[];
    // the LeadsQueue board: Leads, how many are open and due now, the views in one row that scrolls
    final due = counts[LeadQueue.dueNow] ?? 0;
    return ArkaPage(
      onRefresh: _refresh,
      children: [
        ArkaLargeTitle(
          title: 'Leads',
          sub: !s.leads.hasValue ? null : '$open open, $due due now',
          trailing: s.rights.canAdd ? ArkaRoundButton(icon: ArkaIcons.add, label: 'Add a lead', onPressed: () => context.push('/leads/new')) : null,
        ),
        ArkaSearchField(hint: 'Name, phone or area', controller: _search, onChanged: _typed),
        const ArkaGap(12),
        ArkaChips(scroll: true, children: [
          for (final q in s.queues) QueueChip(queueWords[q]!, count: s.leads.hasValue ? counts[q] : null, on: q == s.queue && _query.isEmpty, onTap: () => _pick(q)),
        ]),
        if (calls.isNotEmpty) ...[
          const ArkaGap(14),
          CallsToLogRow(calls: calls, onAdd: (c) {
            final path = c.path;
            if (path != null) context.push(path);
          }),
        ],
        if (s.rights.takesNew && _query.isEmpty && (s.queue == LeadQueue.dueNow || s.queue == LeadQueue.fresh || s.queue == LeadQueue.all))
          ArkaNote(
            icon: ArkaIcons.addPerson,
            kind: ArkaNoteKind.mint,
            strong: 'New leads come to you first.',
            text: '${_executivesWords(s)} see a lead only once you give it to them.',
          ),
        ..._phoneRows(s, all),
        ArkaCaption(_caption(s)),
      ],
    );
  }

  List<Widget> _phoneRows(_Loaded s, List<QueueLead> all) {
    if (s.rightsLoading || (s.leads.isLoading && !s.leads.hasValue)) {
      return [
        const ArkaLabel('Leads'),
        const ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.leads, color: ArkaTileColor.soft), title: 'Looking at the leads')]),
      ];
    }
    final error = s.leads.error;
    if (error != null && !s.leads.hasValue) {
      return [
        const ArkaLabel('Leads'),
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
            title: 'The leads could not load',
            subtitle: LeadsQueueRepository.explain(error),
            trailing: ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: _refresh),
          ),
        ]),
      ];
    }
    var sections = _query.isEmpty ? queueSections(all, s.queue, now: s.now, viewer: s.viewer) : _searchSections(s, all);
    final out = <Widget>[];
    // Up next: the most urgent lead of Due now on its own card, out of the list under it (the board)
    if (_query.isEmpty && s.queue == LeadQueue.dueNow && sections.isNotEmpty && sections.first.leads.isNotEmpty) {
      final top = sections.first.leads.first;
      out
        ..add(const ArkaGap(14))
        ..add(_upNext(s, top));
      sections = [
        QueueSection(sections.first.title, sections.first.leads.skip(1).toList(), hint: sections.first.hint, ownerName: sections.first.ownerName),
        ...sections.skip(1),
      ];
      if (sections.first.leads.isEmpty) sections = sections.skip(1).toList();
    }
    for (final section in sections) {
      out.add(ArkaLabel(section.title, trailing: section.hint == null ? null : LabelHint(section.hint!)));
      if (section.leads.isEmpty) {
        final (title, line) = _emptyWords(s, all);
        // nothing due: the moment of the empty list (solution, section 14); other empty lists stay a row
        if (s.queue == LeadQueue.dueNow && _query.isEmpty && sections.length == 1) {
          out.add(ArkaMoment(picture: 'house', title: title, line: line));
        } else {
          out.add(ArkaGroup(children: [ArkaCell(leading: const ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.soft), title: title, subtitle: line)]));
        }
        continue;
      }
      out.add(ArkaGroup(
        inset: ArkaInset.avatar,
        children: [
          for (final l in section.leads)
            QueueRow(lead: l, now: s.now, owner: section.ownerName == null ? _ownerFor(l, s.viewer) : null, onTap: () => _open(l)),
        ],
      ));
    }
    return out;
  }

  /// While searching: the person's leads that match, then the closed ones from the server.
  List<QueueSection> _searchSections(_Loaded s, List<QueueLead> all) {
    final matches = [
      for (final l in all)
        if ((isWorked(l) || isTeamLead(l, s.viewer)) && l.matches(_query)) l,
    ]..sort((a, b) => compareQueue(a, b, s.now));
    final closed = _closedMatches();
    return [
      QueueSection('Matches', matches, hint: matches.length == 1 ? '1 lead' : '${matches.length} leads'),
      if (closed.isNotEmpty) QueueSection('Closed leads', closed, hint: 'Lost, Disqualified and Won'),
    ];
  }

  /// The Up next card: Call through Arka on the phone (its outcome sheet follows), else the lead opens.
  Widget _upNext(_Loaded s, QueueLead l) {
    final phone = l.phones.isEmpty ? null : l.phones.first;
    final works = isWorked(l) && !s.rights.viewOnly && !l.isViewOnly;
    return UpNextCard(
      lead: l,
      now: s.now,
      onOpen: () => _open(l),
      onCall: !works
          ? null
          : () async {
              final tracker = ref.read(callTrackerProvider);
              final ok = phone != null && await tracker.dial(phone: phone, leadId: l.id, taskId: l.nextTaskId);
              if (!ok && mounted) _open(l);
            },
      onWhatsApp: !works || phone == null ? null : () => openWhatsApp(phone),
    );
  }

  (String, String) _emptyWords(_Loaded s, List<QueueLead> all) {
    if (_query.isNotEmpty) return ('No lead matches', 'Search by name, area or phone number. Lost, Disqualified and Won leads show too.');
    switch (s.queue) {
      case LeadQueue.dueNow:
        final next = [
          for (final l in all)
            if (isWorked(l) && !l.isClosed && l.nextAt != null && l.nextAt!.isAfter(s.now)) l,
        ]..sort((a, b) => compareQueue(a, b, s.now));
        if (next.isEmpty) return ('All calls done for today', 'Every lead has its next action in time.');
        final n = next.first;
        final day = dayWord(n.nextAt!, s.now);
        return (day == 'today' ? 'Nothing due now' : 'All calls done for today', 'Next: ${n.name}, $day ${officeClock(n.nextAt!)}');
      case LeadQueue.fresh:
        return ('No new leads', 'A lead from the website, IVR, Meta or added by hand shows here first.');
      case LeadQueue.hot:
        return ('No Hot leads', 'A lead turns Hot when the house and the bill fit, you spoke this week and they show they want to buy.');
      case LeadQueue.followUps:
        return ('No follow-ups', 'Calls and WhatsApp after the first contact show here.');
      case LeadQueue.visits:
        return ('No visits', 'Booked surveys and office visits show here.');
      case LeadQueue.quotes:
        return ('No quotes to make', 'A lead shows here once its survey is done.');
      case LeadQueue.nurture:
        return ('Nobody in Nurture', 'A lead waiting for a later date shows here, by its call-back day.');
      case LeadQueue.all:
        return ('No open leads', s.rights.queueView ? 'A new lead shows here as soon as it comes in.' : 'A lead shows here once it is given to you.');
      case LeadQueue.team:
        return ('No team leads', 'The sales team\'s leads show here, read only.');
    }
  }

  String _emptyLine(_Loaded s, List<QueueLead> all) {
    final (title, line) = _emptyWords(s, all);
    return '$title. $line';
  }

  /// Whose lead a row is, when that is worth saying: someone else's lead in the telecaller's queues or
  /// Team; never on an executive's own list, nor when the next action is the viewer's own.
  String? _ownerFor(QueueLead l, QueueViewer v) {
    if (!v.rights.queueView && !l.isWatched) return null;
    if (l.nextOwnerId != null && l.nextOwnerId == v.meId) return null;
    if (l.workerId == null || l.workerId == v.meId) return null;
    return l.workerName;
  }

  String _executivesWords(_Loaded s) {
    final names = [
      for (final p in s.staff)
        if (p.active && p.isExecutive && p.id != s.viewer.meId) p.name,
    ];
    return names.isEmpty ? 'The sales executives' : namesInWords(names);
  }

  String _caption(_Loaded s) {
    final telecallers = [
      for (final p in s.staff)
        if (p.active && p.isTelecaller) p.name,
    ];
    final telecaller = telecallers.isEmpty ? 'the telecaller' : namesInWords(telecallers);
    if (s.rights.viewOnly) return 'Every lead as it stands, read only. Open one to see its activity, quotes, visits and details.';
    if (s.queue == LeadQueue.team && _query.isEmpty) {
      return 'The sales team\'s leads, read only. Open one to remind whoever has it${s.rights.canAssign ? ', or give it to someone else' : ''}.';
    }
    if (s.rights.takesNew) {
      final others = [
        for (final p in s.staff)
          if (p.active && p.seesAll && p.id != s.viewer.meId) p.name,
      ];
      final first = 'Every lead from the website, IVR, Meta or added by hand lands here, with ${s.meName ?? 'you'}.';
      return others.isEmpty ? first : '$first ${namesInWords(others)} ${others.length == 1 ? 'sees' : 'see'} them too.';
    }
    if (s.rights.queueView) return 'Every lead, by its next action. A new lead lands with $telecaller first, who gives it to an executive.';
    return 'Only the leads given to you, and those you help on. A new lead stays with $telecaller until it is given to you.';
  }

  // ---------------------------------------------------------------- Windows

  Widget _windows(_Loaded s) {
    final all = s.leads.valueOrNull ?? const <QueueLead>[];
    final counts = queueCounts(all, s.queues, now: s.now, viewer: s.viewer);
    final open = all.where((l) => isWorked(l) && l.isOpen).length;
    final date = DateFormat('EEEE, d MMMM').format(officeWall(s.now));
    final isList = _view == LeadsView.list;
    final title = s.rights.queueView ? 'Leads' : 'My leads';
    final rated = all.any((l) => l.hasRating);
    final order = rated ? 'late first, Hot first each day' : 'late first, then by time';
    final sub = isList ? '$open open · $date, ${officeClock(s.now)} · $order' : '$open open, by stage · $date, ${officeClock(s.now)}';
    final attention = ref.watch(needsAttentionProvider).valueOrNull;
    final due = queueLeads(all, LeadQueue.dueNow, now: s.now, viewer: s.viewer);
    final late = due.where((l) => l.isLateAt(s.now)).length;
    final visits = queueLeads(all, LeadQueue.visits, now: s.now, viewer: s.viewer);
    final nextVisit = ([for (final l in visits) if (l.visitAt != null && l.visitAt!.isAfter(s.now)) l.visitAt!]..sort()).firstOrNull;
    final help = [for (final l in all) if (isWorked(l) && l.isOpen && (l.helpOpen || l.nextKind == 'help_request')) l];
    final shown = _windowRows(s, all);
    final closed = _closedMatches();
    final rows = [...shown, ...closed];
    final picking = s.rights.canAssign && isList;
    final pickedLeads = [for (final l in rows) if (_picked.contains(l.id)) l];

    return ArkaWinPage(
      onRefresh: _refresh,
      children: [
        ArkaTop(title: title, sub: sub, actions: [
          ArkaSegmented<LeadsView>(
            compact: true,
            items: const [ArkaSegment(LeadsView.list, 'List', icon: ArkaIcons.list), ArkaSegment(LeadsView.pipeline, 'Pipeline', icon: ArkaIcons.board)],
            selected: _view,
            onSelect: (v) => setState(() => _view = v),
          ),
          ArkaWinSearch(hint: 'Name, phone or area', controller: _search, onChanged: _typed),
          if (s.rights.canAdd) ArkaButton('Add lead', icon: ArkaIcons.add, small: true, onPressed: () => context.push('/leads/new')),
        ]),
        ArkaKpiRow(columns: 5, children: [
          ArkaKpi(label: 'Open leads', number: '$open', onTap: () => _pick(LeadQueue.all)),
          ArkaKpi(
            label: 'Due now',
            number: '${counts[LeadQueue.dueNow] ?? 0}',
            small: late == 0 ? 'none late' : (late == 1 ? '1 late' : '$late late'),
            look: late > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
            onTap: () => _pick(LeadQueue.dueNow),
          ),
          ArkaKpi(
            label: 'Visits to come',
            number: '${visits.length}',
            small: nextVisit == null ? 'none booked' : 'next ${dayWord(nextVisit, s.now)} ${officeClock(nextVisit)}',
            onTap: () => _pick(LeadQueue.visits),
          ),
          if (s.rights.queueView)
            ArkaKpi(
              label: 'Help asked',
              number: '${help.length}',
              small: help.isEmpty ? 'nobody waiting' : namesInWords([for (final l in help.take(2)) l.name]) + (help.length > 2 ? ' and more' : ''),
              look: help.isEmpty ? ArkaKpiLook.plain : ArkaKpiLook.gold,
            )
          else
            ArkaKpi(label: 'Quotes to make', number: '${counts[LeadQueue.quotes] ?? 0}', small: 'after the survey', onTap: () => _pick(LeadQueue.quotes)),
          ArkaKpi(
            label: 'Needs attention',
            number: attention == null ? '...' : '${attention.length}',
            small: 'late first calls, follow-ups, outcomes',
            look: (attention?.length ?? 0) > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain,
            onTap: () => context.push('/leads/attention'),
          ),
        ]),
        if (isList)
          ArkaChips(padding: EdgeInsets.zero, children: [
            for (final q in s.queues) QueueChip(queueWords[q]!, count: s.leads.hasValue ? counts[q] : null, on: q == s.queue && _query.isEmpty, onTap: () => _pick(q)),
            QueueMenuChip(
              label: 'Stage',
              value: _stage,
              options: [for (final k in queueStageOrder) (k, stageWords(k))],
              onPick: (v) => setState(() => _stage = v),
            ),
            QueueMenuChip(label: 'Payment', value: _pay, options: [for (final e in queuePayWords.entries) (e.key, e.value)], onPick: (v) => setState(() => _pay = v)),
            QueueMenuChip(label: 'Source', value: _source, options: [for (final e in queueSourceWords.entries) (e.key, e.value)], onPick: (v) => setState(() => _source = v)),
            if (s.rights.queueView || s.rights.showsTeam)
              QueueMenuChip(label: 'Owner', value: _owner, allWords: 'everyone', options: _owners(all), onPick: (v) => setState(() => _owner = v)),
          ]),
        if (picking && pickedLeads.isNotEmpty) _pickedBar(s, pickedLeads, rows, all),
        if (s.rightsLoading || (s.leads.isLoading && !s.leads.hasValue))
          const _WinWords('Looking at the leads')
        else if (s.leads.hasError && !s.leads.hasValue)
          _WinWords(LeadsQueueRepository.explain(s.leads.error!), onRetry: _refresh)
        else if (isList)
          (rows.isEmpty
              ? _WinWords(_query.isEmpty ? _emptyLine(s, all) : 'No lead matches. Search by name, area or phone number.')
              : QueueTable(
                  leads: rows,
                  now: s.now,
                  meId: s.viewer.meId,
                  onOpen: _open,
                  selected: picking ? _picked : null,
                  onSelect: (l, on) => setState(() => on ? _picked.add(l.id) : _picked.remove(l.id)),
                ))
        else
          QueuePipeline(leads: _pipelineLeads(s, all), now: s.now, meId: s.viewer.meId, onOpen: _open),
        Text(
          isList
              ? 'Payment is asked on the first call: own funds, bank loan or not decided yet.${picking ? ' Tick leads to give them to someone at once.' : ''} Team leads are read only.'
              : 'A lead moves on by what happened: a connected call makes it Contacted, a booked visit Survey booked, the survey Survey done, a sent quote Quote sent. Cards are never dragged.',
          style: ArkaType.tiny,
        ),
      ],
    );
  }

  /// The table's rows: the queue (or every lead matching the search), then the filters.
  List<QueueLead> _windowRows(_Loaded s, List<QueueLead> all) {
    final base = _query.isEmpty
        ? queueLeads(all, s.queue, now: s.now, viewer: s.viewer)
        : ([
            for (final l in all)
              if ((isWorked(l) || isTeamLead(l, s.viewer)) && l.matches(_query)) l,
          ]..sort((a, b) => compareQueue(a, b, s.now)));
    return [
      for (final l in base)
        if ((_stage.isEmpty || l.stage == _stage) &&
            (_pay.isEmpty || l.payWay == _pay) &&
            (_source.isEmpty || l.source == _source) &&
            (_owner.isEmpty || l.workerId == _owner))
          l,
    ];
  }

  List<QueueLead> _pipelineLeads(_Loaded s, List<QueueLead> all) => [
        for (final l in all)
          if (isWorked(l) && l.isOpen && l.matches(_query) && (_owner.isEmpty || l.workerId == _owner)) l,
      ];

  List<(String, String)> _owners(List<QueueLead> all) {
    final names = <String, String>{};
    for (final l in all) {
      final id = l.workerId;
      if (id != null) names[id] = l.workerName ?? 'Someone';
    }
    final list = names.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return [for (final e in list) (e.key, e.value)];
  }

  Widget _pickedBar(_Loaded s, List<QueueLead> picked, List<QueueLead> rows, List<QueueLead> all) {
    return ArkaWinCard(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      children: [
        Row(children: [
          Expanded(child: Text(picked.length == 1 ? '1 lead ticked' : '${picked.length} leads ticked', style: ArkaType.rowName)),
          ArkaButton('Tick all ${rows.length} shown', kind: ArkaButtonKind.plain, onPressed: () => setState(() => _picked.addAll([for (final l in rows) if (!l.isClosed) l.id]))),
          const SizedBox(width: 6),
          ArkaButton('Clear', kind: ArkaButtonKind.plain, onPressed: () => setState(_picked.clear)),
          const SizedBox(width: 10),
          ArkaButton(_giving ? 'Giving' : 'Give to', icon: ArkaIcons.addPerson, small: true, onPressed: _giving ? null : () => _giveTo(s, picked, all)),
        ]),
      ],
    );
  }

  Future<void> _giveTo(_Loaded s, List<QueueLead> leads, List<QueueLead> all) async {
    final people = [
      for (final p in s.staff)
        if (p.active && p.worksLeads) p,
    ]..sort((a, b) {
        final e = (b.isExecutive ? 1 : 0).compareTo(a.isExecutive ? 1 : 0);
        return e != 0 ? e : a.name.compareTo(b.name);
      });
    final openBy = <String, int>{};
    for (final l in all) {
      final o = l.ownerId;
      if (l.isOpen && o != null) openBy[o] = (openBy[o] ?? 0) + 1;
    }
    final choice = await showGiveTo(context, leads: leads, people: people, openByOwner: openBy);
    if (choice == null || !mounted) return;
    final repo = ref.read(leadsQueueRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _giving = true);
    final failed = <String>[];
    for (final l in leads) {
      try {
        await repo.assign(l.id, choice.to, firstTask: choice.firstTask, note: choice.note);
      } catch (e) {
        failed.add('${l.name}, ${LeadsQueueRepository.explain(e)}');
      }
    }
    if (!mounted) return;
    setState(() {
      _giving = false;
      _picked.clear();
    });
    ref.invalidate(queueLeadsProvider);
    final given = leads.length - failed.length;
    String leadsWord(int n) => n == 1 ? '1 lead' : '$n leads';
    messenger.showSnackBar(SnackBar(
      content: Text(failed.isEmpty
          ? 'Given ${leadsWord(given)} to ${choice.toName}.'
          : '${given == 0 ? 'No lead' : leadsWord(given)} given to ${choice.toName}. Not given: ${failed.join('; ')}'),
    ));
  }
}

/// What the build reads, in one place for the phone and Windows layouts.
class _Loaded {
  const _Loaded({
    required this.now,
    required this.rights,
    required this.viewer,
    required this.queues,
    required this.queue,
    required this.meName,
    required this.staff,
    required this.leads,
    required this.rightsLoading,
  });

  final DateTime now;
  final QueueRights rights;
  final QueueViewer viewer;
  final List<LeadQueue> queues;
  final LeadQueue queue;
  final String? meName;
  final List<QueueStaff> staff;
  final AsyncValue<List<QueueLead>> leads;
  final bool rightsLoading;
}

/// A white card with a line of words on Windows: loading, nothing to show, or an error with Try again.
class _WinWords extends StatelessWidget {
  const _WinWords(this.text, {this.onRetry});

  final String text;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return ArkaWinCard(children: [
      Row(children: [
        Expanded(child: Text(text, style: ArkaType.winBody)),
        if (onRetry != null) ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: onRetry),
      ]),
    ]);
  }
}
