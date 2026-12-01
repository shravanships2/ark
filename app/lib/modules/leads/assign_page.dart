import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/leave.dart' show LeaveAhead, confirmOnLeave, leavesAheadProvider, onLeaveWords;
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Give to an executive (leads.assign: Anjali and Shravan): who, the first task (a call to understand what
/// they want, the quote, or a visit) and a note. The first task is due within the hour of office time, the
/// calls waiting on the lead stop, and the old owner is told. Calls lead_assign.
class AssignPage extends ConsumerStatefulWidget {
  const AssignPage({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<AssignPage> createState() => _AssignPageState();
}

class _AssignPageState extends ConsumerState<AssignPage> {
  String? _to;

  /// understand_call, quote, visit, or '' for no first task.
  String _first = 'understand_call';
  final _note = TextEditingController();
  Map<String, int> _openLeads = const {};
  List<VisitBooking> _today = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(leadsRepositoryProvider);
    try {
      final counts = await repo.openLeadsByOwner();
      final visits = await repo.visitsOn(OfficeTime.today());
      if (!mounted) return;
      setState(() {
        _openLeads = counts;
        _today = visits;
      });
    } catch (_) {
      // the counts are only a help; the page works without them
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _give(String name) async {
    if (_busy || _to == null) return;
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      await repo.assign(widget.page.lead.id, _to!, firstTask: _first.isEmpty ? null : _first, note: note.isEmpty ? null : note);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text('Given to $name. They get a push now.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final people = [...staff.executives, ...staff.leadWorkers.where((p) => !p.isExecutive)];
    final picked = staff.byId(_to);
    final ahead = ref.watch(leavesAheadProvider).valueOrNull ?? const <LeaveAhead>[];
    final now = ref.watch(clockProvider)();
    final known = [
      if (lead.ownHouse == true) 'Own house',
      if (lead.ownHouse == false) 'Rented',
      if (lead.monthlyBill != null) 'bill about ${rupees(lead.monthlyBill)} a month',
      if (lead.monthlyUnits != null) '${lead.monthlyUnits} units',
      if (lead.discom != null) lead.discom!,
      if ((lead.wants ?? '').isNotEmpty) 'wants ${lead.wants}',
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Give to an executive')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(lead.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text(
                [
                  if ((lead.area ?? '').isNotEmpty) lead.area!,
                  LeadWords.of(LeadWords.sources, lead.source),
                  if (lead.createdAt != null) OfficeTime.dayAndTime(lead.createdAt!),
                ].join(' · '),
                style: const TextStyle(fontSize: 14, color: ArkaColors.ink2),
              ),
            ),
            LeadCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('What you know so far', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                SubLine(known.isEmpty ? 'Nothing asked yet.' : known.join(', ')),
                const SizedBox(height: 4),
                PayWayText(lead.payWay, bank: lead.loanBank),
              ]),
            ),
            const SectionLabel('Who'),
            Group(children: [
              for (final p in people) _person(p, lead, leave: onLeaveWords(ahead, p.id, now)),
            ]),
            const SectionLabel('First task'),
            Group(children: [
              for (final e in {...LeadWords.firstTasks, '': 'No first task'}.entries)
                _Choice(
                  on: _first == e.key,
                  title: e.value,
                  subtitle: switch (e.key) {
                    'understand_call' => 'For a lead that needs working out before any requirement',
                    'quote' => 'When you already took the requirement on your call',
                    'visit' => 'A visit to book on the board',
                    _ => 'Only the lead moves; no task with it',
                  },
                  onTap: () => setState(() => _first = e.key),
                ),
            ]),
            SectionLabel(picked == null ? 'Note' : 'Note for ${picked.name}'),
            FormBox(controller: _note, hint: 'What they should know before the first call', lines: 3),
            Caption('Due within the hour in office hours, as set in Settings. ${picked?.name ?? 'They'} get${picked == null ? '' : 's'} a push now. '
                'The calls waiting on this lead stop; booked visits keep their executive.'),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(
        label: picked == null ? 'Pick who works it' : 'Give to ${picked.name}',
        busy: _busy,
        onPressed: picked == null ? null : () => _give(picked.name),
      ),
    );
  }

  Widget _person(StaffMember p, LeadRow lead, {String? leave}) {
    final now = lead.ownerId == p.id;
    final visits = _today.where((v) => v.executiveId == p.id).toList()..sort((a, b) => a.visitAt.compareTo(b.visitAt));
    final open = _openLeads[p.id] ?? 0;
    final facts = [
      // Build 20: On leave first; picking them still works, after one warning
      if (leave != null) leave,
      if (p.isExecutive) '${visits.length} ${visits.length == 1 ? 'visit' : 'visits'} today',
      '$open open ${open == 1 ? 'lead' : 'leads'}',
      if (visits.isNotEmpty && (visits.first.area ?? '').isNotEmpty) 'in ${visits.first.area} at ${OfficeTime.clock(OfficeTime.wall(visits.first.visitAt))}',
      if (now) 'has it now',
    ];
    return _Choice(
      on: _to == p.id,
      title: p.name,
      subtitle: facts.join(' · '),
      leading: Initials(p.name, size: 30),
      onTap: now
          ? null
          : () async {
              if (leave != null && !await confirmOnLeave(context, name: p.name, words: leave)) return;
              if (mounted) setState(() => _to = p.id);
            },
    );
  }
}

/// One choice in a list: a tick, the words, and an optional badge.
class _Choice extends StatelessWidget {
  const _Choice({required this.on, required this.title, required this.subtitle, required this.onTap, this.leading});

  final bool on;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? const Color(0xFFF2F8F2) : ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: on ? ArkaColors.tint : ArkaColors.ink3),
            const SizedBox(width: 12),
            if (leading != null) ...[leading!, const SizedBox(width: 10)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: onTap == null && !on ? ArkaColors.ink3 : ArkaColors.ink)),
                if (subtitle.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: SubLine(subtitle)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
