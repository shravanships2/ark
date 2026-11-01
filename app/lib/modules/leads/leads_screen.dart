import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Leads: every lead the person may see, by the next step's time (late first). Search by name, phone or
/// area; filter by status, stage, a few quick picks and, for those who see the whole team, the owner.
/// Phones get a list; a wide Windows window gets the denser table of the Pipeline design.
class LeadsScreen extends ConsumerStatefulWidget {
  const LeadsScreen({super.key});

  @override
  ConsumerState<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends ConsumerState<LeadsScreen> {
  String _status = 'open';
  String? _stage;
  final Set<String> _quick = {};

  /// null: everyone; '': nobody yet; else a staff id.
  String? _owner;
  final _search = TextEditingController();
  String _query = '';

  static const _quickWords = {
    'today': 'Due today',
    'late': 'Late',
    'hot': 'Hot',
    'help': 'Help asked',
    'loan': 'Bank loan',
    'mine': 'Mine',
  };

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(leadListProvider(_status));
    try {
      await ref.read(leadListProvider(_status).future);
    } catch (_) {
      // the list shows the error itself
    }
  }

  bool _quickOk(String pick, LeadRow l, String? meId, DateTime now, DateTime today) => switch (pick) {
        'today' => l.nextStepAt != null && OfficeTime.daysBetween(today, OfficeTime.wall(l.nextStepAt!)) == 0,
        'late' => l.nextStepAt != null && l.nextStepAt!.isBefore(now),
        'hot' => l.isHot,
        'help' => l.helpOpen,
        'loan' => l.payWay == 'bank_loan',
        'mine' => meId != null && l.ownerId == meId,
        _ => true,
      };

  List<LeadRow> _filtered(List<LeadRow> all, String? meId) {
    final now = DateTime.now();
    final today = OfficeTime.today();
    final out = <LeadRow>[];
    for (final l in all) {
      if (_stage != null && l.stage != _stage) continue;
      if (_owner != null && (l.ownerId ?? '') != _owner) continue;
      if (!_quick.every((q) => _quickOk(q, l, meId, now, today))) continue;
      if (!l.matches(_query)) continue;
      out.add(l);
    }
    int byMoment(DateTime? a, DateTime? b) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return a.compareTo(b);
    }

    switch (_status) {
      case 'open':
        // late first, oldest first, then in time order; the stronger lead first at the same time
        out.sort((a, b) {
          final c = byMoment(a.nextStepAt, b.nextStepAt);
          return c != 0 ? c : b.dots.compareTo(a.dots);
        });
      case 'later':
        out.sort((a, b) => byMoment(a.reviveOn, b.reviveOn));
      default:
        out.sort((a, b) => byMoment(b.updatedAt, a.updatedAt));
    }
    return out;
  }

  String _eyebrow(int n) => switch (_status) {
        'open' => '$n open, by the next step',
        'later' => '$n later, by the call-back date',
        'lost' => '$n lost, newest first',
        'not_a_fit' => '$n not a fit, newest first',
        _ => '$n won, newest first',
      };

  @override
  Widget build(BuildContext context) {
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final me = ref.watch(meProvider).valueOrNull;
    final async = ref.watch(leadListProvider(_status));
    final all = async.valueOrNull ?? const <LeadRow>[];
    final shown = _filtered(all, me?.id);
    final now = DateTime.now();
    final today = OfficeTime.today();

    final owners = <String, String>{};
    var nobody = 0;
    for (final l in all) {
      if (l.ownerId == null) {
        nobody++;
      } else {
        owners[l.ownerId!] = l.ownerName ?? 'Someone';
      }
    }

    Widget stateRow() => async.when(
          data: (_) => shown.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
                  child: Text(
                    all.isEmpty ? 'No ${LeadWords.of(LeadWords.statuses, _status).toLowerCase()} leads.' : 'No leads match these picks.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, color: ArkaColors.ink2),
                  ),
                )
              : const SizedBox.shrink(),
          loading: () => const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator())),
          error: (e, _) => Note(icon: Icons.wifi_off_rounded, text: LeadsRepository.explain(e), gold: true),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Leads'),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: _refresh),
          if (rights.canWork) IconButton(tooltip: 'Add a lead', icon: const Icon(Icons.add), onPressed: () => context.go('/leads/new')),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: LayoutBuilder(builder: (context, box) {
          final table = box.maxWidth >= 760;
          final header = <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(_eyebrow(shown.length).toUpperCase(),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink2, letterSpacing: 0.4)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _search,
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Name, phone or area',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _search.clear();
                            setState(() => _query = '');
                          },
                        ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ChipLine(children: [
              for (final s in LeadWords.statuses.keys)
                ArkaChip(
                  label: LeadWords.statuses[s]!,
                  selected: _status == s,
                  onTap: () => setState(() {
                    _status = s;
                    _stage = null;
                  }),
                ),
            ]),
            if (_status != 'won') ...[
              const SizedBox(height: 8),
              ChipLine(children: [
                ArkaChip(label: 'All stages ${all.length}', selected: _stage == null, onTap: () => setState(() => _stage = null)),
                for (final s in LeadWords.stageOrder.where((k) => k != 'won'))
                  ArkaChip(
                    label: '${LeadWords.stages[s]} ${all.where((l) => l.stage == s).length}',
                    selected: _stage == s,
                    onTap: () => setState(() => _stage = _stage == s ? null : s),
                  ),
              ]),
            ],
            const SizedBox(height: 8),
            ChipLine(children: [
              for (final q in _quickWords.entries)
                if (_status == 'open' || !(q.key == 'today' || q.key == 'late' || q.key == 'help'))
                  ArkaChip(
                    label: '${q.value} ${all.where((l) => _quickOk(q.key, l, me?.id, now, today)).length}',
                    selected: _quick.contains(q.key),
                    onTap: () => setState(() {
                      if (!_quick.remove(q.key)) _quick.add(q.key);
                    }),
                  ),
              if (rights.followsTeam && (owners.length > 1 || nobody > 0))
                _OwnerMenu(
                  owners: owners,
                  nobody: nobody,
                  value: _owner,
                  onChanged: (v) => setState(() => _owner = v),
                ),
            ]),
            const SizedBox(height: 14),
            if (table && shown.isNotEmpty) const _TableHead(),
          ];
          final rows = async.hasValue ? shown : const <LeadRow>[];
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            itemCount: header.length + rows.length + 1,
            itemBuilder: (context, i) {
              if (i < header.length) return header[i];
              final k = i - header.length;
              if (k == rows.length) {
                return rows.isEmpty
                    ? stateRow()
                    : const Caption('How they will pay is asked on the first call: own funds, bank loan or not decided yet.');
              }
              final lead = rows[k];
              return _Rounded(
                first: k == 0 && !table,
                last: k == rows.length - 1,
                divider: k > 0 || table,
                child: table ? _TableRow(lead: lead, meId: me?.id) : _LeadTile(lead: lead, meId: me?.id),
              );
            },
          );
        }),
      ),
    );
  }
}

/// A white row that joins the ones above and below into one rounded group.
class _Rounded extends StatelessWidget {
  const _Rounded({required this.first, required this.last, required this.divider, required this.child});

  final bool first;
  final bool last;
  final bool divider;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: ArkaColors.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(first ? ArkaRadius.card : 0),
            bottom: Radius.circular(last ? ArkaRadius.card : 0),
          ),
        ),
        child: Column(children: [
          if (divider) const Divider(height: 1, indent: 16, color: ArkaColors.sep2),
          child,
        ]),
      ),
    );
  }
}

class _LeadTile extends StatelessWidget {
  const _LeadTile({required this.lead, required this.meId});

  final LeadRow lead;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    final when = leadWhen(lead);
    final owner = lead.ownerId == null ? 'nobody yet' : (lead.ownerId == meId ? null : lead.ownerName);
    final step = lead.isOpen && lead.nextStep != null
        ? shortStep(lead.nextStep!, lead.name)
        : (lead.status == 'lost' || lead.status == 'not_a_fit' || lead.status == 'later' ? lead.closeReason : null);
    final created = lead.createdAt;
    final isNew = lead.stage == 'new' && created != null && DateTime.now().toUtc().difference(created).inMinutes < 60;
    const dot = Text(' · ', style: TextStyle(fontSize: 13, color: ArkaColors.ink3));
    return InkWell(
      onTap: () => context.go('/leads/${lead.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Initials(lead.name, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(lead.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600)),
                ),
                if (lead.isHot) ...[const SizedBox(width: 6), hotPill],
                if (isNew) ...[const SizedBox(width: 6), const Pill('New', fg: ArkaColors.goldInk, bg: ArkaColors.goldSoft)],
              ]),
              const SizedBox(height: 4),
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 2, children: [
                Dots(lead.dots),
                dot,
                PayWayText(lead.payWay),
                if ((lead.area ?? '').isNotEmpty) ...[dot, Text(lead.area!, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2))],
                if (owner != null) ...[dot, Text('with $owner', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2))],
              ]),
              if (step != null && step.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(step, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ),
            ]),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage),
                  textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(when.text, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: when.color)),
            ]),
          ),
        ]),
      ),
    );
  }
}

const _flex = [26, 11, 11, 22, 13, 10, 12];

class _TableHead extends StatelessWidget {
  const _TableHead();

  @override
  Widget build(BuildContext context) {
    const labels = ['Lead and interest', 'Pays', 'Stage', 'Next step', 'Due', 'Owner', 'Status'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
        decoration: const BoxDecoration(
          color: ArkaColors.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(ArkaRadius.card)),
        ),
        child: Row(children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              flex: _flex[i],
              child: Text(labels[i], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ArkaColors.ink2)),
            ),
        ]),
      ),
    );
  }
}

class _TableRow extends StatelessWidget {
  const _TableRow({required this.lead, required this.meId});

  final LeadRow lead;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    final when = leadWhen(lead);
    final step = lead.isOpen ? (lead.nextStep == null ? 'Nothing planned' : shortStep(lead.nextStep!, lead.name)) : (lead.closeReason ?? '');
    final under = [
      if ((lead.area ?? '').isNotEmpty) lead.area!,
      LeadWords.of(LeadWords.sources, lead.source),
    ].join(' · ');
    const small = TextStyle(fontSize: 13.5, color: ArkaColors.ink);
    return InkWell(
      onTap: () => context.go('/leads/${lead.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(children: [
          Expanded(
            flex: _flex[0],
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(lead.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                ),
                if (lead.isHot) ...[const SizedBox(width: 6), hotPill],
                const SizedBox(width: 8),
                Dots(lead.dots, size: 6),
              ]),
              const SizedBox(height: 2),
              Text(under, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: ArkaColors.ink2)),
            ]),
          ),
          Expanded(flex: _flex[1], child: PayWayText(lead.payWay)),
          Expanded(flex: _flex[2], child: Text(lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage), style: small)),
          Expanded(flex: _flex[3], child: Text(step, maxLines: 2, overflow: TextOverflow.ellipsis, style: small)),
          Expanded(
            flex: _flex[4],
            child: Text(when.text, maxLines: 2, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: when.color)),
          ),
          Expanded(
            flex: _flex[5],
            child: Text(lead.ownerId == null ? 'Nobody yet' : (lead.ownerId == meId ? 'You' : lead.ownerName ?? ''), style: small),
          ),
          Expanded(flex: _flex[6], child: Align(alignment: Alignment.centerLeft, child: statusPill(lead))),
        ]),
      ),
    );
  }
}

/// Whose leads: everyone, nobody yet, or one person.
class _OwnerMenu extends StatelessWidget {
  const _OwnerMenu({required this.owners, required this.nobody, required this.value, required this.onChanged});

  final Map<String, String> owners;
  final int nobody;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final label = value == null ? 'Everyone' : (value!.isEmpty ? 'Nobody yet' : 'With ${owners[value] ?? 'someone'}');
    final on = value != null;
    final sorted = owners.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return PopupMenuButton<String>(
      tooltip: 'Whose leads',
      onSelected: (v) => onChanged(v == '*' ? null : v),
      itemBuilder: (context) => [
        const PopupMenuItem(value: '*', child: Text('Everyone')),
        if (nobody > 0) PopupMenuItem(value: '', child: Text('Nobody yet, $nobody')),
        for (final e in sorted) PopupMenuItem(value: e.key, child: Text('With ${e.value}')),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
        decoration: BoxDecoration(color: on ? ArkaColors.tint : ArkaColors.card, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? Colors.white : ArkaColors.ink)),
          Icon(Icons.expand_more, size: 18, color: on ? Colors.white : ArkaColors.ink2),
        ]),
      ),
    );
  }
}
