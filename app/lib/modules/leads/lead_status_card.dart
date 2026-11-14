import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_icons.dart';
import 'lead_page_parts.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The status card of a won lead ("Anjali and the Jobs section", Build 15): what a customer may know of the
/// job (lead_job_status), the stage, what is happening now and who has it ("Net meter: waiting for the
/// Torrent inspection, with Pankaj"), the next expected date, a call button for that person, and Pass a
/// message, which gives the customer's question or complaint to whoever holds the job's step now
/// (job_message). The job page stays closed to whoever may not open it; whoever may gets Open the job.
/// Before the status comes in, or without it, the won line shows as before.
class LeadStatusCard extends ConsumerWidget {
  const LeadStatusCard(this.v, {super.key, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(leadJobStatusProvider(v.lead.id)).valueOrNull;
    if (rows == null || rows.isEmpty) return JobLine(v, wide: wide);
    final cards = [for (final s in rows) _card(context, s)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: 12), cards[i]],
    ]);
  }

  Widget _card(BuildContext context, LeadJobStatus s) {
    final link = firstOr(v.page.jobs, (j) => j.id == s.jobId);
    final canOpen = link?.canOpen == true;
    final who = (s.ownerName ?? '').trim();
    final phone = s.ownerPhone;
    final stage = s.stageName ?? LeadWords.plain(s.stage ?? 'booking');
    final line = [
      if (who.isNotEmpty) 'With $who',
      if (s.nextOn != null) 'next expected ${OfficeTime.dayWord(s.nextOn!, now: v.now)}',
    ].join(' · ');
    final buttons = <Widget>[
      // passing a message is a change: never for View everything
      if (!v.viewOnly) ArkaButton('Pass a message', icon: LeadIcons.message, small: wide, onPressed: () => passMessage(context, v, s)),
      if (phone != null && who.isNotEmpty)
        ArkaButton('Call ${_first(who)}', icon: ArkaIcons.call, kind: ArkaButtonKind.tint, small: wide, onPressed: () => callStaff(context, phone: phone, name: who)),
    ];
    final content = <Widget>[
      Row(children: [
        Expanded(child: ArkaEyebrow('Job ${s.jobNo} · $stage', color: ArkaColors.tint)),
        ArkaTag(v.lead.wonAt == null ? 'Won' : 'Won ${OfficeTime.date(OfficeTime.wall(v.lead.wonAt!), now: v.now)}', status: ArkaStatus.ok),
      ]),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const ArkaTile(icon: LeadIcons.won, color: ArkaTileColor.yellow, large: true),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text((s.nowText ?? '').trim().isEmpty ? stage : s.nowText!.trim(), style: ArkaType.titleBold.copyWith(fontSize: 17, height: 22 / 17)),
            if (line.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: leadSub)),
          ]),
        ),
      ]),
      if (buttons.isNotEmpty) ...[
        const SizedBox(height: 14),
        if (wide) Wrap(spacing: 8, runSpacing: 8, children: buttons) else ArkaActions(children: buttons),
      ],
      if (canOpen)
        Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerLeft, child: LeadLink('Open the job', onTap: () => context.go('/jobs/${s.jobId}'))))
      else
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text('What the customer may know. The steps, the money and the documents stay with the job team.', style: leadTiny),
        ),
    ];
    if (wide) return ArkaWinCard(children: content);
    return ArkaCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content));
  }

  static String _first(String name) {
    final w = name.trim().split(RegExp(r'\s+'));
    return w.isEmpty ? name : w.first;
  }
}

/// Calls a member of the team from the dialer (not tracked: it is not a customer's call). On a PC, or a
/// phone that cannot dial, the number shows with Copy.
Future<void> callStaff(BuildContext context, {required String phone, required String name}) async {
  final ok = await openDialer(phone);
  if (!ok && context.mounted) await showNumberToDial(context, phone: phone, name: name);
}

/// The quick picks of Pass a message: what customers call about once they have booked.
const List<String> messagePicks = [
  'Asks when the installer comes',
  'Asks about the subsidy',
  'Asks about the net meter',
  'Wants a call back',
  'A complaint about the work',
];

/// Pass a message: the customer's question or complaint, a pick or in their words, as a task for whoever
/// holds the job's current step (job_message), with a `message` line on the job.
Future<void> passMessage(BuildContext context, LeadView v, LeadJobStatus s) async {
  final sent = await showLeadSheet<bool>(context, builder: (_) => PassMessageSheet(v: v, status: s));
  if (sent == true && context.mounted) {
    final who = (s.ownerName ?? '').trim();
    leadToast(context, who.isEmpty ? 'Message passed on. It is on the job team\'s My Day.' : 'Passed to $who. It is on their My Day.');
  }
}

class PassMessageSheet extends ConsumerStatefulWidget {
  const PassMessageSheet({super.key, required this.v, required this.status});

  final LeadView v;
  final LeadJobStatus status;

  @override
  ConsumerState<PassMessageSheet> createState() => _PassMessageSheetState();
}

class _PassMessageSheetState extends ConsumerState<PassMessageSheet> {
  String? _pick;
  final _words = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  /// "Asks about the subsidy: when does it come?", the pick and the words together.
  String? get _text {
    final own = _words.text.trim();
    if (_pick == null) return own.isEmpty ? null : own;
    return own.isEmpty ? _pick : '$_pick: $own';
  }

  Future<void> _send() async {
    final text = _text;
    if (text == null) {
      setState(() => _error = 'Pick what the customer asked, or write it.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.passMessage(widget.status.jobId, text);
      navigator.pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.status;
    final who = (s.ownerName ?? '').trim();
    return LeadSheetBody(children: [
      LeadSheetTitle(
        title: who.isEmpty ? 'Pass a message' : 'Pass a message to $who',
        line: '${widget.v.lead.name} · Job ${s.jobNo}. It goes as a task to whoever has the job now.',
      ),
      const ArkaLabel('What the customer asked'),
      ArkaChips(children: [
        for (final p in messagePicks) pickChip(p, on: _pick == p, onTap: () => setState(() => _pick = _pick == p ? null : p)),
      ]),
      const ArkaGap(10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: ArkaTextArea(hint: 'In the customer\'s words, if the picks do not say it', controller: _words, lines: 2, onChanged: (_) => setState(() {})),
      ),
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Passing it on' : (who.isEmpty ? 'Pass it on' : 'Pass it to $who'), icon: LeadIcons.message, block: true, onPressed: _busy || _text == null ? null : _send),
      ),
      const ArkaCaption('You do not chase it: whoever has the step answers the customer, and the job keeps the line.', center: true),
    ]);
  }
}
