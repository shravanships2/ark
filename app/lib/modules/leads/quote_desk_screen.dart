import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart' show myRightsProvider;
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'quote_new.dart';

/// The quote desk's list, live: open requests by due time, then those done in the last day.
final quoteRequestsProvider = FutureProvider.autoDispose<List<QuoteRequest>>((ref) async {
  watchLive(ref, {'quote_requests', 'quotes'});
  await ref.watch(meProvider.future);
  return ref.watch(leadsRepositoryProvider).quoteRequests();
});

/// The requests a person sees on the desk: everything for the desk and Every lead; their own (asked or to
/// make) for the rest.
List<QuoteRequest> deskRows(List<QuoteRequest> all, {required String? meId, required bool desk}) =>
    [for (final r in all) if (desk || r.makerId == meId || r.askedBy == meId) r];

/// "Due 7:00 pm", "3 h late", "Sent".
String deskDueWords(QuoteRequest r, DateTime now) {
  if (!r.isOpen) return MeetingWords.states[r.state] ?? r.state;
  final wall = OfficeTime.wall(r.dueAt);
  final today = OfficeTime.todayOf(now);
  final day = OfficeTime.dayOf(wall);
  final at = OfficeTime.clock(wall);
  if (r.isLate(now)) {
    final m = now.toUtc().difference(r.dueAt.toUtc()).inMinutes;
    return m < 60 ? '$m min late' : '${m ~/ 60} h late';
  }
  return day == today ? 'Due $at' : 'Due ${OfficeTime.dayWord(day, now: now)} $at';
}

/// The line under a request: the size, the system, who asked, the budget.
String deskLine(QuoteRequest r, Map<String, String> names) => [
      if (r.sizeKw != null) '${r.sizeKw! % 1 == 0 ? r.sizeKw!.toInt() : r.sizeKw} kW',
      if (r.systemType != null) LeadWords.of(LeadWords.systemTypes, r.systemType),
      'asked by ${names[r.askedBy] ?? 'someone'}',
      if (r.budget != null) 'budget ₹${r.budget!.toStringAsFixed(0)}',
    ].join(' · ');

/// Build 16 (Step 2 C, solution section 7): the quote desk. Every quote request from the field lands with
/// whoever holds the quote desk (the CEO by default), with its due time: by 7 pm when asked before 4 pm,
/// else by noon the next working day. The desk makes it (Open the lead, Being made) or gives it to anyone
/// who makes quotes. On the phone a list; on Windows the Quotes page, one table.
class QuoteDeskScreen extends ConsumerWidget {
  const QuoteDeskScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final me = ref.watch(meProvider).valueOrNull;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final names = <String, String>{for (final p in staff?.people ?? const <StaffMember>[]) p.id: p.name};
    final desk = rights.contains('quotes.desk') || rights.contains('leads.all') || rights.contains('view.all');
    final all = ref.watch(quoteRequestsProvider);
    final wide = ArkaFrame.isWide(context);
    final rows = deskRows(all.valueOrNull ?? const [], meId: me?.id, desk: desk);
    final open = [for (final r in rows) if (r.isOpen) r];
    final ready = [for (final r in rows) if (r.state == 'ready') r];
    final done = [for (final r in rows) if (r.state == 'sent' || r.state == 'cancelled') r];
    final late = open.where((r) => r.isLate(now)).length;
    final summary = '${open.length} open${late > 0 ? ', $late late' : ''}${ready.isEmpty ? '' : ' · ${ready.length} ready to send'}';

    // New quote (request R68): whoever makes quotes starts one here, for a lead or a new customer
    final makes = (rights.contains('quotes.make') || rights.contains('quotes.desk') || rights.contains('leads.all')) && !rights.contains('view.all');
    final newQuote = ArkaButton('New quote', icon: ArkaIcons.add, block: !wide, onPressed: () => startNewQuote(context, ref));

    Widget row(QuoteRequest r) => _DeskRow(request: r, now: now, names: names, desk: desk && !rights.contains('view.all') || rights.contains('quotes.desk'), meId: me?.id);

    final body = <Widget>[
      if (all.isLoading && all.valueOrNull == null) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
      if (all.hasError) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: LeadsRepository.explain(all.error!)),
      if (all.valueOrNull != null && rows.isEmpty)
        const ArkaMoment(picture: 'quote', title: 'No quote requests', line: 'When an executive asks the office for a quote, it lands here with its due time. New quote starts one for any customer.'),
      if (open.isNotEmpty) ...[ArkaLabel('Open', trailing: Text('${open.length}', style: ArkaType.caption)), ArkaGroup(children: [for (final r in open) row(r)])],
      if (ready.isNotEmpty) ...[ArkaLabel('Ready to send', trailing: Text('${ready.length}', style: ArkaType.caption)), ArkaGroup(children: [for (final r in ready) row(r)])],
      if (done.isNotEmpty) ...[const ArkaLabel('Done in the last day'), ArkaGroup(children: [for (final r in done) row(r)])],
    ];

    if (wide) {
      return ArkaWinPage(
        children: [
          ArkaTop(title: 'Quotes', sub: 'The quote desk: $summary', actions: [if (makes) newQuote]),
          ArkaWinCard(children: body),
        ],
      );
    }
    return ArkaPage(
      navBar: ArkaNavBar(back: 'More', title: 'Quote desk', onBack: () => context.canPop() ? context.pop() : context.go('/more')),
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 4), child: Text(summary, style: ArkaType.sub)),
        if (makes) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 4), child: newQuote),
        ...body,
      ],
    );
  }
}

class _DeskRow extends ConsumerStatefulWidget {
  const _DeskRow({required this.request, required this.now, required this.names, required this.desk, required this.meId});

  final QuoteRequest request;
  final DateTime now;
  final Map<String, String> names;
  final bool desk;
  final String? meId;

  @override
  ConsumerState<_DeskRow> createState() => _DeskRowState();
}

class _DeskRowState extends ConsumerState<_DeskRow> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action, String words) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      ref.invalidate(quoteRequestsProvider);
      messenger.showSnackBar(SnackBar(content: Text(words)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(LeadsRepository.explain(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _give() async {
    final staff = ref.read(leadStaffProvider).valueOrNull;
    final people = [for (final p in staff?.people ?? const <StaffMember>[]) if (p.active) p];
    final to = await pickPerson(context, title: 'Give the quote to', people: people);
    if (to == null || !mounted) return;
    await _run(() => ref.read(leadsRepositoryProvider).quoteRequestAssign(widget.request.id, to.id), 'Given to ${to.name}. It is on their day now.');
  }

  Future<void> _callOff() async {
    final why = await pickWords(context, title: 'Why call it off', options: const ['The customer bought elsewhere', 'Asked by mistake', 'The customer is not interested now']);
    if (why == null || why.trim().isEmpty || !mounted) return;
    await _run(() => ref.read(leadsRepositoryProvider).quoteRequestCancel(widget.request.id, why), 'Quote request called off.');
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final late = r.isLate(widget.now);
    final maker = r.makerId == null ? null : widget.names[r.makerId];
    final mine = r.makerId == widget.meId;
    final status = r.isOpen
        ? (late ? ArkaStatus.late : (r.state == 'making' ? ArkaStatus.ok : ArkaStatus.wait))
        : (r.state == 'sent' ? ArkaStatus.ok : ArkaStatus.wait);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => context.push('/leads/${r.leadId}'),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const ArkaPicture('quote', size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.leadName ?? 'Lead', style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w700))),
                  ArkaTag(r.isOpen ? (MeetingWords.states[r.state] ?? r.state) : deskDueWords(r, widget.now), status: status, small: true),
                ]),
                Text(deskLine(r, widget.names), style: ArkaType.sub),
                if ((r.note ?? '').isNotEmpty) Text('"${r.note}"', style: ArkaType.sub.copyWith(fontStyle: FontStyle.italic)),
                Text(
                  [if (r.isOpen) deskDueWords(r, widget.now), if (maker != null) 'with ${mine ? 'you' : maker}', if (r.urgent) 'urgent'].join(' · '),
                  style: ArkaType.sub.copyWith(fontWeight: FontWeight.w600, color: late ? ArkaColors.late : ArkaColors.ink2),
                ),
              ]),
            ),
          ]),
        ),
        if (r.isOpen) ...[
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            // Build 17: the quote screen of the option asked for, the same on the phone and the PC
            if (mine || widget.desk)
              ArkaButton('Make the quote', small: true, onPressed: _busy ? null : () => context.push('/leads/${r.leadId}/quotes${r.lineId == null ? '' : '?line=${r.lineId}'}')),
            ArkaButton(_busy ? 'Saving' : 'Open the lead', small: true, kind: ArkaButtonKind.tint, onPressed: _busy ? null : () => context.push('/leads/${r.leadId}')),
            if ((mine || widget.desk) && r.state == 'asked')
              ArkaButton('Being made', small: true, kind: ArkaButtonKind.gray, onPressed: _busy ? null : () => _run(() => ref.read(leadsRepositoryProvider).quoteRequestStart(r.id), 'Marked Being made.')),
            if (widget.desk) ArkaButton('Give to', small: true, kind: ArkaButtonKind.gray, onPressed: _busy ? null : _give),
            if (widget.desk || r.askedBy == widget.meId) ArkaButton('Call off', small: true, kind: ArkaButtonKind.gray, onPressed: _busy ? null : _callOff),
          ]),
        ],
      ]),
    );
  }
}
