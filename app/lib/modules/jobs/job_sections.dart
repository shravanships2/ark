import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'job_access.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_widgets.dart';

/// The documents checklist (Module 3): Missing, Received, Verified or Rejected with a reason. Only those
/// who see ID and bank documents get rows (row security), so the section hides for everyone else.
class DocumentsSection extends StatelessWidget {
  const DocumentsSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final docs = c.detail.documents;
    if (docs.isEmpty) return const SizedBox.shrink();
    final main = [for (final d in docs) if (!d.inBankFolder) d];
    final bank = [for (final d in docs) if (d.inBankFolder) d];
    final needed = [for (final d in main) if (d.required) d];
    final verified = needed.where((d) => d.status == 'verified').length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel('Documents · $verified of ${needed.length} verified'),
      if (main.isNotEmpty) Group(children: [for (final d in main) _DocumentRow(c: c, document: d)]),
      if (bank.isNotEmpty) ...[
        const SectionLabel('Bank folder'),
        Group(children: [for (final d in bank) _DocumentRow(c: c, document: d)]),
      ],
      if (c.active)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openJobDialog(context, c.job.id, AddDocumentDialog(c: c), done: 'Document added.'),
              icon: const Icon(Icons.note_add_outlined, size: 18),
              label: const Text('Add another document'),
            ),
          ),
        ),
      const Caption('Staff collect and upload the documents first. The document coordinator verifies them, and checks the '
          'bank\'s stamp on the passbook where it is needed. Rejected ones go back to the sales executive as a task.'),
    ]);
  }
}

class _DocumentRow extends StatelessWidget {
  const _DocumentRow({required this.c, required this.document});

  final JobContext c;
  final JobDocument document;

  @override
  Widget build(BuildContext context) {
    final d = document;
    final (IconData icon, Color fg, Color bg, String tone) = switch (d.status) {
      'verified' => (Icons.verified_outlined, ArkaColors.ok, ArkaColors.okBg, 'ok'),
      'received' => (Icons.inbox, ArkaColors.out, ArkaColors.outBg, 'out'),
      'rejected' => (Icons.block, ArkaColors.late, ArkaColors.lateBg, 'late'),
      _ => (Icons.radio_button_unchecked, ArkaColors.wait, ArkaColors.waitBg, d.required ? 'cust' : 'wait'),
    };
    final String sub;
    switch (d.status) {
      case 'verified':
        sub = 'Verified ${momentDay(d.verifiedAt)} by ${c.name(d.verifiedBy)}';
      case 'received':
        sub = 'Received ${momentDay(d.receivedAt)} by ${c.name(d.receivedBy)}, to verify';
      case 'rejected':
        sub = 'Rejected: ${d.rejectReason ?? 'no reason given'}';
      default:
        sub = d.required ? 'Needed for the booking' : 'Only where it is needed';
    }
    return Cell(
      icon: icon,
      tile: bg,
      iconColor: fg,
      title: d.label,
      subtitle: sub,
      trailing: tonePill(wordFor(documentStatusWords, d.status), tone),
      onTap: () => showDocumentSheet(context, c, d),
    );
  }
}

/// Service (Module 6): complaints, AMC visits, portal complaints, inspection defects and the first bill
/// check, each with its clock.
class ServiceSection extends StatelessWidget {
  const ServiceSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final tickets = [...c.detail.tickets]..sort((a, b) {
        if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
        return a.isOpen ? a.dueAt.compareTo(b.dueAt) : b.openedAt.compareTo(a.openedAt);
      });
    final open = tickets.where((t) => t.isOpen).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(open == 0 ? 'Service' : 'Service · $open open'),
      Group(children: [
        if (tickets.isEmpty)
          const Cell(
            icon: Icons.build_outlined,
            tile: ArkaColors.waitBg,
            iconColor: ArkaColors.wait,
            title: 'No complaints or visits yet',
            subtitle: 'AMC visits, complaints, portal complaints and inspection defects show here with their clocks',
          ),
        for (final t in tickets) _TicketRow(c: c, ticket: t),
      ]),
      if (c.canOpenTicket)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => openJobDialog(context, c.job.id, OpenTicketDialog(c: c), done: 'Ticket opened. Its owner has the task.'),
              icon: const Icon(Icons.add_circle_outline, size: 18),
              label: const Text('Open a ticket'),
            ),
          ),
        ),
    ]);
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.c, required this.ticket});

  final JobContext c;
  final ServiceTicket ticket;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final now = DateTime.now().toUtc();
    final title = [
      '${wordFor(ticketKindWords, t.kind)} ${t.ticketNo}',
      if (t.category != null) wordFor(ticketCategoryWords, t.category),
    ].join(' · ');
    final String sub;
    final Widget pill;
    if (t.isOpen) {
      final reply = t.replyBy;
      final overdue = t.dueAt.isBefore(now) || (reply != null && reply.isBefore(now));
      sub = [
        t.description,
        c.name(t.ownerId),
        if (reply != null) 'reply by ${momentWords(reply)}',
        'due ${momentWords(t.dueAt)}',
      ].join(' · ');
      pill = overdue ? tonePill('Late', 'late') : tonePill('Open', 'cust');
    } else {
      sub = [
        t.resolution ?? 'Closed',
        'closed ${momentDay(t.closedAt)} by ${c.name(t.closedBy)}',
        if (t.customerConfirmed == true) 'the customer confirmed',
        if (t.rating != null) 'rated ${t.rating} of 5',
        if (t.inverterReading != null) 'inverter ${t.inverterReading}',
      ].join(' · ');
      pill = tonePill('Closed', 'ok');
    }
    final canClose = c.canCloseTicket(t);
    return Cell(
      icon: t.isOpen ? Icons.build_outlined : Icons.check_circle_outline,
      tile: t.isOpen ? ArkaColors.custBg : ArkaColors.okBg,
      iconColor: t.isOpen ? ArkaColors.cust : ArkaColors.ok,
      title: title,
      subtitle: sub,
      trailing: pill,
      onTap: canClose ? () => openJobDialog(context, c.job.id, CloseTicketDialog(c: c, ticket: t), done: 'Ticket closed.') : null,
    );
  }
}

/// When a booked customer cancels: anyone on the job flags it; the owner decides and does the refund.
class CancelSection extends StatelessWidget {
  const CancelSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final j = c.job;
    final d = c.detail;
    if (j.isCancelled) {
      final x = d.decidedCancel;
      final words = x == null
          ? 'This booking is cancelled. It is never deleted: the reason, the money, the paperwork and the stock stay on it.'
          : [
              'Cancelled ${momentDay(x.decidedAt)} by ${c.name(x.decidedBy)}: ${x.reason}, at ${c.names.stage(x.stageReached)}.',
              if (x.paidAmount != null) 'The customer had paid ${inr(x.paidAmount)}.',
              if ((x.refundAmount ?? 0) > 0)
                'Refund ${inr(x.refundAmount)}${x.refundHow == null ? '' : ' by ${x.refundHow}'}, '
                    '${x.refundPaidOn == null ? 'still to pay' : 'paid ${dayWords(x.refundPaidOn)}'}.',
              if ((x.keptAmount ?? 0) > 0) 'Kept ${inr(x.keptAmount)}.',
              if (x.decisionNote != null) '"${x.decisionNote}"',
            ].join(' ');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionLabel('Cancelled'),
        Note(icon: Icons.cancel_outlined, gold: true, text: words),
        if (c.canMarkRefundPaid)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: FilledButton(
              onPressed: () => openJobDialog(context, j.id, RefundPaidDialog(c: c), done: 'Refund marked paid.'),
              child: const Text('Mark the refund paid'),
            ),
          ),
      ]);
    }
    if (j.cancelAsked) {
      final x = d.askedCancel;
      final words = x == null
          ? 'Someone on the job flagged that the customer wants to cancel. Only the owner cancels a booked job and decides the refund.'
          : '${c.name(x.askedBy)} flagged it ${momentWords(x.askedAt)}: ${x.reason}.${x.note == null ? '' : ' "${x.note}"'} '
              'Only the owner cancels a booked job and decides the refund; the job goes on until then.';
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionLabel('Cancel asked'),
        Note(icon: Icons.info_outline, gold: true, text: words),
        if (c.canDecideCancel)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: FilledButton(
              onPressed: () => openJobDialog(context, j.id, DecideCancelDialog(c: c), done: 'Decision saved.'),
              child: const Text('Decide: keep or cancel'),
            ),
          ),
      ]);
    }
    if (!c.canAskCancel) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('If the customer wants to cancel'),
      Group(children: [
        Cell(
          icon: Icons.cancel_outlined,
          tile: ArkaColors.lateBg,
          iconColor: ArkaColors.late,
          title: 'Customer wants to cancel',
          subtitle: 'Flag it with the reason. The owner decides and does the refund.',
          onTap: () => openJobDialog(context, j.id, AskCancelDialog(c: c), done: 'Flagged. The owner decides.'),
        ),
      ]),
    ]);
  }
}
