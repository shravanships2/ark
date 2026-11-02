import 'dart:math' as math;

import 'jobs_format.dart';
import 'jobs_models.dart';

// The receipts ledger (note 13), as the database counts it, so the money page can say where each
// receipt went. Per payer side (bank receipts to bank dues, the rest to customer dues), a receipt with a
// due clears that due first, then the oldest open dues in order; reversed receipts and cheques or
// drafts not cleared do not count; what is left is credit. The job_money view gives the totals.

/// Why a receipt counts toward the dues, or why not (yet).
enum ReceiptCount {
  counts,

  /// A cheque or a demand draft not cleared yet.
  clearing,
  bounced,

  /// Taken back by a reversing row.
  reversed,

  /// The reversing row itself.
  reversal,

  /// Money paid back from the credit.
  refund,
}

/// Part of a receipt that went to one due.
class ReceiptShare {
  const ReceiptShare(this.stepId, this.amount);

  final String stepId;
  final double amount;
}

/// Where one receipt went: the dues it cleared and what was left as credit.
class ReceiptAllocation {
  const ReceiptAllocation({required this.receipt, required this.count, this.shares = const [], this.credit = 0});

  final Collection receipt;
  final ReceiptCount count;
  final List<ReceiptShare> shares;
  final double credit;

  bool get counts => count == ReceiptCount.counts;
}

/// Whether a receipt counts toward the dues.
ReceiptCount receiptCount(Collection c) {
  if (c.isReversal) return ReceiptCount.reversal;
  if (c.isRefund) return ReceiptCount.refund;
  if (c.isReversed) return ReceiptCount.reversed;
  if (c.state == 'bounced') return ReceiptCount.bounced;
  if (c.isCheque && c.state != 'cleared') return ReceiptCount.clearing;
  if (c.amount <= 0) return ReceiptCount.reversal;
  return ReceiptCount.counts;
}

double _round(double x) => (x * 100).round() / 100;

/// The ledger of one job: where each receipt went, what each due has, the credit and the refunds.
class Ledger {
  const Ledger._({required this.byReceipt, required this.paidByStep, required this.customerCredit, required this.bankCredit, required this.refunded});

  factory Ledger.of(List<PaymentStep> dues, List<Collection> receipts) {
    final sorted = [...receipts]..sort((a, b) {
        final t = a.collectedAt.compareTo(b.collectedAt);
        return t != 0 ? t : a.receiptNo.compareTo(b.receiptNo);
      });
    final byReceipt = <String, ReceiptAllocation>{};
    final paid = <String, double>{};
    final credit = {'customer': 0.0, 'bank': 0.0};
    var refunded = 0.0;
    for (final side in const ['customer', 'bank']) {
      final sideDues = [for (final p in dues) if (p.fromBank == (side == 'bank')) p]..sort((a, b) => a.position.compareTo(b.position));
      final room = {for (final p in sideDues) p.id: p.amountDue};
      for (final r in sorted) {
        if ((r.payer == 'bank') != (side == 'bank')) continue;
        final count = receiptCount(r);
        if (count == ReceiptCount.refund) refunded += r.amount.abs();
        if (count != ReceiptCount.counts) {
          byReceipt[r.id] = ReceiptAllocation(receipt: r, count: count);
          continue;
        }
        var left = r.amount;
        final shares = <ReceiptShare>[];
        void take(PaymentStep p) {
          final open = room[p.id] ?? 0;
          if (open <= 0 || left <= 0) return;
          final x = math.min(open, left);
          room[p.id] = open - x;
          left -= x;
          shares.add(ReceiptShare(p.id, _round(x)));
        }

        for (final p in sideDues) {
          if (p.id == r.stepId) take(p);
        }
        for (final p in sideDues) {
          take(p);
        }
        final rest = _round(left);
        credit[side] = credit[side]! + rest;
        byReceipt[r.id] = ReceiptAllocation(receipt: r, count: count, shares: shares, credit: rest);
      }
      for (final p in sideDues) {
        paid[p.id] = _round(p.amountDue - (room[p.id] ?? 0));
      }
    }
    return Ledger._(
      byReceipt: byReceipt,
      paidByStep: paid,
      customerCredit: _round(credit['customer']!),
      bankCredit: _round(credit['bank']!),
      refunded: _round(refunded),
    );
  }

  final Map<String, ReceiptAllocation> byReceipt;
  final Map<String, double> paidByStep;
  final double customerCredit;
  final double bankCredit;
  final double refunded;

  /// What is left over after every due, less what was paid back.
  double get credit => math.max(0.0, _round(customerCredit + bankCredit - refunded));

  ReceiptAllocation? of(Collection c) => byReceipt[c.id];
}

/// The words of a due on the payment schedule: the glossary's Booking amount, Margin money and Loan
/// disbursement 1 and 2, else the plan's own label.
String dueLabel(PaymentStep p, {int bankDues = 1}) => switch (p.kind) {
      'token' => 'Booking amount',
      'balance' => 'Margin money',
      'bank_first' => bankDues > 1 ? 'Loan disbursement 1' : 'Loan disbursement',
      'bank_last' => bankDues > 1 ? 'Loan disbursement 2' : 'Loan disbursement',
      _ => p.label,
    };

/// Where a receipt went, in one line: "To At booking ₹44,500 · Before dispatch ₹5,500 · ₹500 credit".
String allocationWords(ReceiptAllocation? a, List<PaymentStep> dues, {Map<String, Collection> receipts = const {}}) {
  if (a == null) return '';
  final bankDues = dues.where((p) => p.fromBank).length;
  String label(String id) {
    for (final p in dues) {
      if (p.id == id) return dueLabel(p, bankDues: bankDues);
    }
    return 'A due';
  }

  final r = a.receipt;
  switch (a.count) {
    case ReceiptCount.clearing:
      return r.mode == 'demand_draft' ? 'Counts once the draft clears' : 'Counts once the cheque clears';
    case ReceiptCount.bounced:
      return 'Bounced: it does not count';
    case ReceiptCount.reversed:
      return r.reverseReason == null ? 'Reversed: it does not count' : 'Reversed: ${r.reverseReason}';
    case ReceiptCount.reversal:
      final original = receipts[r.reverses];
      return original == null ? 'Reverses a receipt' : 'Reverses receipt ${original.receiptNo}';
    case ReceiptCount.refund:
      return 'Paid back from the credit';
    case ReceiptCount.counts:
      final parts = [for (final s in a.shares) '${label(s.stepId)} ${inr(s.amount)}', if (a.credit > 0) '${inr(a.credit)} credit'];
      return parts.isEmpty ? 'Nothing left to clear' : 'To ${parts.join(' · ')}';
  }
}

/// The receipt's type in words; a loan disbursement says which (1 or 2) by the due it went to.
String receiptKindLabel(Collection r, List<PaymentStep> dues) {
  if (r.isReversal) return 'Reversal';
  if (r.kind == 'loan_disbursement' && r.hasStep) {
    for (final p in dues) {
      if (p.id == r.stepId) return dueLabel(p, bankDues: dues.where((x) => x.fromBank).length);
    }
  }
  return wordFor(receiptKindWords, r.kind);
}

/// Who paid, in words: the customer's name, the bank, or the person named.
String payerLabel(Collection r, {required String customer, String? bank}) => switch (r.payer) {
      'bank' => bank == null || bank.isEmpty ? 'The bank' : bank,
      'other' => r.payerName == null || r.payerName!.isEmpty ? 'Someone else' : r.payerName!,
      _ => r.payerName == null || r.payerName!.isEmpty ? customer : r.payerName!,
    };

/// A receipt's amount as a list shows it: money taken back (a reversing row) or paid back (a refund)
/// with a minus before the rupee sign, "-₹5,000"; the rest as it came in, "₹5,000".
String ledgerAmount(Collection r) => r.isReversal || r.isRefund || r.amount < 0 ? '-${inr(r.amount.abs())}' : inr(r.amount);

/// The customer's money that stands, for the lists of what was paid: receipts on the customer's side
/// (the customer, or someone for them) that did not bounce and were not reversed, and the refunds. A
/// reversed receipt and its reversing row cancel out, so both are left out.
List<Collection> standingCustomerMoney(List<Collection> all) =>
    [for (final c in all) if (c.payer != 'bank' && c.state != 'bounced' && !c.isReversed && !c.isReversal) c];

/// What the customer's side has paid, less what was paid back.
double customerNet(List<Collection> all) {
  var sum = 0.0;
  for (final c in standingCustomerMoney(all)) {
    sum += c.isRefund ? -c.amount.abs() : c.amount;
  }
  return _round(sum);
}

/// The cheque, draft or reference of a receipt: "SBI 004512, dated 30 Oct 2026", "UPI641120".
String receiptReference(Collection r) {
  if (r.isCheque) {
    final what = [if (r.chequeBank != null) r.chequeBank!, if (r.chequeNo != null) r.chequeNo!].join(' ');
    final dated = r.chequeDate == null ? '' : ', dated ${fullDate(r.chequeDate)}';
    return '$what$dated'.trim();
  }
  return r.reference ?? '';
}
