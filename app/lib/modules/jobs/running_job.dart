import 'jobs_format.dart';

// Add a running job (testing note 49): a customer already in progress on switch-over day is entered at
// the stage the job has reached; the steps before it are marked "Done before Arka" in one go, and the
// money already received goes in as receipts with their dates (job_import). Pure Dart, so the unit tests
// read the rules directly.

/// One amount already received: what it was for, how much, how, when, and its reference.
class RunningReceipt {
  const RunningReceipt({required this.kind, required this.amount, required this.mode, required this.receivedOn, this.reference});

  /// `advance`, `margin`, `loan_disbursement`, `milestone`, `variation` (the booking amount is part of
  /// what the Won asks).
  final String kind;
  final double amount;

  /// `cash`, `upi`, `bank_transfer`, `cheque`, `demand_draft`.
  final String mode;
  final DateTime receivedOn;
  final String? reference;

  /// The bank pays the loan disbursements, by bank transfer; everything else is the customer's.
  String get payer => kind == 'loan_disbursement' ? 'bank' : 'customer';

  /// As job_import takes each receipt: what receipt_record takes, plus the day it was received.
  Map<String, dynamic> toParams() => {
        'amount': amount,
        'mode': kind == 'loan_disbursement' ? 'bank_transfer' : mode,
        'kind': kind,
        'payer': payer,
        'details': {if (reference != null && reference!.trim().isNotEmpty) 'reference': reference!.trim()},
        'received_on': Ist.dateParam(receivedOn),
      };

  /// What stops it, in plain words; null when it can go. [today] is the office day now.
  String? problem(DateTime today) {
    if (amount <= 0) return 'Type an amount more than ₹0.';
    if (receivedOn.isAfter(today)) return 'The day it was received is today or before.';
    if ((mode == 'upi' || mode == 'bank_transfer') && (reference == null || reference!.trim().isEmpty)) return 'UPI and bank transfers need the reference number.';
    if ((mode == 'cheque' || mode == 'demand_draft') && (reference == null || reference!.trim().isEmpty)) return 'A cheque or draft needs its number as the reference.';
    return null;
  }
}

/// What the Won asks, as lead_mark_won takes it: the price, how they pay, the booking amount and how it
/// was paid, the bank's amount on a loan, the segment and whether the subsidy is given up.
class RunningWon {
  const RunningWon({
    required this.price,
    required this.payWay,
    this.token,
    this.tokenMode = 'upi',
    this.bankAmount,
    this.segment = 'residential',
    this.variant = 'standard',
  });

  final double? price;

  /// `own_funds`, `bank_loan`.
  final String payWay;
  final double? token;
  final String tokenMode;
  final double? bankAmount;
  final String segment;
  final String variant;

  bool get loan => payWay == 'bank_loan';

  /// The p_won of job_import: lead_mark_won's parameters by their names, without the `p_`.
  Map<String, dynamic> toParams() => {
        'price': price,
        'pay_way': payWay,
        if (token != null) 'token': token,
        if (token != null) 'token_mode': tokenMode,
        if (loan) 'bank_amount': bankAmount,
        'segment': segment,
        'variant': variant,
      };
}

/// What stops a running job from being added, in plain words; null when it can go.
String? runningJobProblem({required String? leadId, required String? stage, required RunningWon won, required List<RunningReceipt> receipts, required DateTime today}) {
  if (leadId == null) return 'Pick the customer from the open leads.';
  if (stage == null) return 'Pick the stage the job has reached.';
  final price = won.price;
  if (price == null || price <= 0) return 'The price must be more than ₹0.';
  if (won.loan && (won.bankAmount == null || won.bankAmount! <= 0 || won.bankAmount! > price)) return 'A loan job needs the bank amount, up to the price.';
  if (!won.loan && (won.token == null || won.token! <= 0)) return 'An own-funds job needs the booking amount that was paid.';
  for (final r in receipts) {
    final wrong = r.problem(today);
    if (wrong != null) return '${wordFor(receiptKindWords, r.kind)} ${inr(r.amount)}: $wrong';
  }
  // a variation is extra work above the price, so it is not counted against it
  final paid = (won.token ?? 0) + receipts.where((r) => r.payer == 'customer' && r.kind != 'variation').fold(0.0, (s, r) => s + r.amount);
  if (paid > price) return 'The money received from the customer is more than the price. Check the amounts.';
  return null;
}

/// The receipt types a running job's money can have (the booking amount is in the Won).
const runningReceiptKinds = ['advance', 'margin', 'milestone', 'loan_disbursement', 'variation'];
