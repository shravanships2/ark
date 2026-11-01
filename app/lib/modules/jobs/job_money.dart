import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'job_access.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_widgets.dart';

/// A payment step's status in words and colour (Module 4: Due, Collection set, Promised, Collected,
/// Cheque clearing, Verified, On hold).
(String, String) paymentStatus(JobContext c, PaymentStep p) {
  final overdue = p.collectAt != null && p.collectAt!.isBefore(DateTime.now().toUtc()) && !p.paidInFull;
  switch (p.status) {
    case 'verified':
      return (p.fromBank ? 'Received' : 'Verified', 'ok');
    case 'collected':
      return ('Collected, not verified yet', 'out');
    case 'cheque_clearing':
      return ('By cheque, clearing', 'out');
    case 'on_hold':
      return (p.holdReason == null ? 'On hold' : 'On hold: ${p.holdReason}', 'cust');
    case 'not_due':
      return ('Not due yet', 'wait');
    case 'promised':
      return ('Promised ${momentWords(p.collectAt)}', overdue ? 'late' : 'cust');
    case 'collection_set':
      return ('${overdue ? 'Overdue since' : 'Set for'} ${momentWords(p.collectAt)}', overdue ? 'late' : 'wait');
  }
  return (p.fromBank ? 'Due from the bank' : 'Due, no date set', p.fromBank ? 'out' : 'late');
}

/// A collection's place in words and colour: cash, UPI and bank money are collected then verified; a
/// cheque is with the executive, at the office, deposited, then cleared or bounced.
(String, String) collectionPlace(JobContext c, Collection col) {
  switch (col.state) {
    case 'collected':
      return ('To verify', 'cust');
    case 'verified':
      return ('Verified', 'ok');
    case 'with_executive':
      return ('In hand: ${c.name(col.heldBy)}', 'wait');
    case 'at_office':
      return ('At the office', 'wait');
    case 'deposited':
      return ('Deposited, clearing', 'out');
    case 'cleared':
      return ('Cleared', 'ok');
    case 'bounced':
      return ('Bounced', 'late');
  }
  return (col.state, 'wait');
}

/// Money on the job: the payment plan, what came in, and where each cheque is. Only for those who see
/// money (the rows come back empty otherwise).
class MoneySection extends StatelessWidget {
  const MoneySection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final d = c.detail;
    if (d.payments.isEmpty) return const SizedBox.shrink();
    final j = d.job;
    final bankPaid = d.bankSteps.fold(0.0, (sum, p) => sum + p.amountVerified);
    final toPay = d.customerTotal - d.customerPaid;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionLabel('Money'),
      Group(children: [
        KeyValue('Price', inr(j.price ?? (d.customerTotal + d.bankTotal)), strong: true),
        for (final p in d.payments) _PaymentRow(c: c, step: p),
        KeyValue(j.isLoan ? 'Paid by the customer' : 'Paid so far', inr(d.customerPaid)),
        KeyValue(j.isLoan ? 'Still to pay by the customer' : 'Still to pay', inr(toPay < 0 ? 0 : toPay)),
        if (j.isLoan) KeyValue('From the bank', '${inr(bankPaid)} of ${inr(d.bankTotal)}'),
      ]),
      if (d.bankAtRisk > 0)
        Note(
          icon: Icons.warning_amber_rounded,
          gold: true,
          text: 'The material went out before the bank paid, so ${inr(d.bankAtRisk)} is at risk until the bank pays.',
        ),
      if (d.collections.isNotEmpty) ...[
        const SectionLabel('Receipts and cheques'),
        Group(children: [for (final col in d.collections) _CollectionRow(c: c, collection: col)]),
      ],
      const Caption('Money counts as received once it is verified, or cleared for a cheque. A bounced cheque makes its '
          'payment due again. More than agreed moves on to the next payment by itself.'),
    ]);
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.c, required this.step});

  final JobContext c;
  final PaymentStep step;

  @override
  Widget build(BuildContext context) {
    final p = step;
    final (words, tone) = paymentStatus(c, p);
    final collect = c.canCollect(p);
    final schedule = c.canSchedule(p);
    final lines = <String>[
      if (p.fromBank) 'From the bank${c.detail.loan?.bank == null ? '' : ', ${c.detail.loan!.bank}'}',
      if (!p.isDue && p.dueStage != null) 'Falls due at ${c.names.stage(p.dueStage!)}',
      if (p.amountPaid > 0 && !p.paidInFull) '${inr(p.amountPaid)} paid, ${inr(p.balance)} to come',
      if (!p.fromBank && p.collectorId != null && !p.paidInFull) 'Collects: ${c.name(p.collectorId)}',
      if (p.promisedReason != null && !p.paidInFull) 'Why: ${p.promisedReason}',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.label, style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
              if (lines.isNotEmpty) Text(lines.join(' · '), style: const TextStyle(fontSize: 12, color: ArkaColors.ink2)),
            ]),
          ),
          const SizedBox(width: 12),
          Text(inr(p.amountDue), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            tonePill(words, tone),
            if (collect)
              TextButton(
                onPressed: () => context.push('/jobs/${c.job.id}/collect/${p.id}'),
                child: const Text('Collect'),
              ),
            if (schedule && !p.fromBank)
              TextButton(
                onPressed: () => openJobDialog(context, c.job.id, ScheduleDialog(c: c, step: p), done: 'Date saved.'),
                child: Text(p.collectAt == null ? 'Set a date' : 'New date'),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _CollectionRow extends StatelessWidget {
  const _CollectionRow({required this.c, required this.collection});

  final JobContext c;
  final Collection collection;

  @override
  Widget build(BuildContext context) {
    final col = collection;
    final (words, tone) = collectionPlace(c, col);
    String? stepLabel;
    for (final p in c.detail.payments) {
      if (p.id == col.stepId) stepLabel = p.label;
    }
    final lines = <String>[
      'Receipt ${col.receiptNo}',
      if (stepLabel != null) stepLabel,
      momentWords(col.collectedAt),
      c.name(col.collectedBy),
      if (col.isCheque) '${col.chequeBank ?? ''} ${col.chequeNo ?? ''}, dated ${dayWords(col.chequeDate, relative: false)}',
      if (col.reference != null) 'Ref ${col.reference}',
      if (col.clearing || col.state == 'bounced') 'since ${momentWords(col.stateAt)}',
    ];
    final actions = collectionHasActions(c, col);
    return InkWell(
      onTap: () => showCollectionSheet(context, c, col),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${inr(col.amount)} ${modeIn(col.mode)}',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: col.state == 'bounced' ? ArkaColors.ink3 : ArkaColors.ink,
                    decoration: col.state == 'bounced' ? TextDecoration.lineThrough : null,
                  )),
              Text(lines.join(' · '), style: const TextStyle(fontSize: 12, color: ArkaColors.ink2)),
            ]),
          ),
          const SizedBox(width: 8),
          tonePill(words, tone),
          if (actions) const Icon(Icons.chevron_right, color: ArkaColors.ink3),
        ]),
      ),
    );
  }
}

const _laneWords = {
  'pre_check': 'Pre-check',
  'jan_samarth': 'Jan Samarth',
  'branch_visit': 'Branch visit',
  'sanction': 'Sanction',
  'wcr_bank_visit': 'WCR and visit',
  'bank_payments': 'Bank payments',
};

/// The loan track beside the stages, on loan jobs (Module 4).
class LoanSection extends StatelessWidget {
  const LoanSection({super.key, required this.c});

  final JobContext c;

  @override
  Widget build(BuildContext context) {
    final loan = c.detail.loan;
    if (loan == null) return const SizedBox.shrink();
    final lane = [for (final s in c.names.loanSteps) if (s.key != 'done') s];
    final pos = loan.done ? lane.length + 1 : c.names.position('loan', loan.step);
    final facts = <String>[
      if (loan.officerName != null) 'Officer: ${loan.officerName}${loan.officerPhone == null ? '' : ', ${loan.officerPhone}'}',
      if (loan.eToken != null) 'e-token ${loan.eToken}',
      if (loan.sanctionAmount != null) 'Sanctioned ${inr(loan.sanctionAmount)}${loan.sanctionedOn == null ? '' : ' on ${dayWords(loan.sanctionedOn)}'}',
      if (loan.loanAccountNo != null) 'Loan account ${loan.loanAccountNo}',
      if (loan.bankCheckedOn != null) 'Checked by the bank ${dayWords(loan.bankCheckedOn)}',
      if (loan.wcrSentOn != null) 'WCR sent ${dayWords(loan.wcrSentOn)}',
      if (loan.bankVisitAskedOn != null) 'Bank visit asked ${dayWords(loan.bankVisitAskedOn)}',
      if (loan.nextCheckOn != null && !loan.done) 'Next check ${dayWords(loan.nextCheckOn)}',
    ];
    final pre = loan.preCheck;
    final preWords = <String>[
      if (pre['cibil'] != null) 'CIBIL ${pre['cibil']}',
      if (pre['age'] != null) 'age ${pre['age']}',
      if (pre['running_emis'] == true) 'running EMIs',
      if (pre['aadhaar_mobile_linked'] == false) 'Aadhaar mobile not linked',
      if (pre['co_borrower'] != null) 'co-borrower ${pre['co_borrower']}',
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionLabel(loan.bankWords.isEmpty ? 'Loan' : 'Loan · ${loan.bankWords}'),
      JobCard(children: [
        Text(loan.done ? 'Loan complete' : 'Step $pos of ${lane.length}: ${c.names.label('loan', loan.step)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ArkaColors.ink)),
        const SizedBox(height: 12),
        StagePath(total: lane.length, now: pos, big: true),
        const SizedBox(height: 6),
        Row(children: [
          for (final s in lane)
            Expanded(
              child: Text(_laneWords[s.key] ?? s.label,
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, height: 1.2, color: ArkaColors.ink2)),
            ),
        ]),
        if (preWords.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 12), child: Text('Pre-check: ${preWords.join(', ')}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2))),
        if (facts.isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 8), child: Text(facts.join(' · '), style: const TextStyle(fontSize: 13, color: ArkaColors.ink2))),
        if (loan.updatedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Updated ${momentWords(loan.updatedAt)} by ${c.name(loan.updatedBy)}', style: const TextStyle(fontSize: 12, color: ArkaColors.ink3)),
          ),
        if (c.canEditLoan)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: () => openJobDialog(context, c.job.id, LoanDialog(c: c), done: 'Loan saved.'),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Update the loan'),
              ),
            ),
          ),
      ]),
      Caption(loanHint(loan.step)),
    ]);
  }
}
