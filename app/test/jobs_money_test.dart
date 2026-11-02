import 'dart:io';
import 'dart:typed_data';

import 'package:arka/modules/jobs/job_access.dart';
import 'package:arka/modules/jobs/jobs_format.dart';
import 'package:arka/modules/jobs/jobs_models.dart';
import 'package:arka/modules/jobs/jobs_repository.dart';
import 'package:arka/modules/jobs/jobs_words.dart';
import 'package:arka/modules/jobs/money_ledger.dart';
import 'package:arka/modules/jobs/receipt_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:supabase_flutter/supabase_flutter.dart';

// Build 14, jobs-money: the step proof checks, the amount in Indian words, where each receipt goes in
// the ledger, who may reopen a step, and the words for the new codes.

const receiptPhoto = ProofField(key: 'receipt_photo', label: 'Receipt photo', type: 'photo', required: true);
const afterPhotos = ProofField(key: 'after_photos', label: 'After photos', type: 'photo', required: true, min: 5);
const estimateNo = ProofField(key: 'estimate_no', label: 'Estimate number', type: 'text', required: true);
const amount = ProofField(key: 'amount', label: 'Amount', type: 'number', unit: '₹', required: true);
const paidOn = ProofField(key: 'paid_on', label: 'Date paid', type: 'date', required: true);
const dcr = ProofField(key: 'dcr', label: 'DCR certificate number', type: 'text', required: true, pattern: r'^[0-9]{16}$', locked: true);
const meterType = ProofField(key: 'meter_type', label: 'Meter type', type: 'choice', required: true, options: ['Single phase', 'Three phase']);
const earthing = ProofField(key: 'earthing', label: 'Earthing checked', type: 'yesno', required: true);
const remark = ProofField(key: 'remark', label: 'Remark', type: 'text');

Map<String, dynamic> photo(String path) => {'path': path, 'at': '2026-10-30T04:11:00.000Z'};

JobStep step(String id, {String key = 'estimate_paid', String stage = 'net_meter', String status = 'done', String? by = 'pankaj', DateTime? at, int position = 4}) => JobStep(
      id: id,
      jobId: 'j1',
      recipeKey: key,
      stage: stage,
      position: position,
      kind: 'do',
      title: 'Estimate paid',
      optional: false,
      status: status,
      ownerId: 'pankaj',
      doneBy: status == 'todo' ? null : by,
      doneAt: status == 'todo' ? null : (at ?? DateTime.utc(2026, 10, 24, 4, 30)),
    );

PaymentStep due(String id, int position, String kind, num amountDue, {String payer = 'customer', bool isDue = true}) => PaymentStep.fromMap({
      'id': id,
      'job_id': 'j1',
      'position': position,
      'kind': kind,
      'label': {'booking': 'At booking', 'before_dispatch': 'Before dispatch', 'after_installation': 'After installation'}[kind] ?? kind,
      'payer': payer,
      'amount_due': amountDue,
      'is_due': isDue,
      'amount_paid': 0,
      'amount_verified': 0,
      'status': 'due',
    });

Collection receipt(String id, int no, num amountIn, {String mode = 'upi', String? step, String payer = 'customer', String state = 'collected', int day = 1, String kind = 'milestone', String? reverses, String? reversedBy, String? reason}) =>
    Collection.fromMap({
      'id': id,
      'receipt_no': no,
      'job_id': 'j1',
      'step_id': step,
      'payer': payer,
      'amount': amountIn,
      'mode': mode,
      'kind': kind,
      'state': state,
      'state_at': DateTime.utc(2026, 10, day, 6).toIso8601String(),
      'collected_by': 'aryan',
      'collected_at': DateTime.utc(2026, 10, day, 6).toIso8601String(),
      'reverses': reverses,
      'reversed_by': reversedBy,
      'reverse_reason': reason,
    });

void main() {
  group('step proof', () {
    test('a proof list reads from the step row, keys first', () {
      final fields = ProofField.listOf([
        {'key': 'receipt_photo', 'label': 'Receipt photo', 'type': 'photo', 'required': true, 'min': 1, 'unit': null, 'options': null, 'pattern': null, 'locked': false},
        {'key': 'amount', 'label': 'Amount', 'type': 'number', 'required': true, 'unit': '₹'},
        {'label': 'No key'},
      ]);
      expect(fields.map((f) => f.key), ['receipt_photo', 'amount']);
      expect(fields.first.isPhoto, isTrue);
      expect(fields.last.unit, '₹');
      final s = JobStep.fromMap({
        'id': 's1',
        'proof': [
          {'key': 'x', 'label': 'X', 'type': 'yesno'},
        ],
        'values': {'x': true},
        'undo_until': '2026-10-30T04:11:30Z',
      });
      expect(s.proof.single.type, 'yesno');
      expect(s.values['x'], isTrue);
      expect(s.undoUntil, DateTime.utc(2026, 10, 30, 4, 11, 30));
    });

    test('Estimate paid needs its receipt photo, number, amount and date: the missing ones are named in one line', () {
      const fields = [receiptPhoto, estimateNo, amount, paidOn];
      expect(proofWords(fields, {}), 'Needs the receipt photo, the estimate number, the amount and the date paid.');
      expect(proofWords(fields, {'estimate_no': 'EST 4471', 'amount': 2500}), 'Needs the receipt photo and the date paid.');
      expect(
        proofWords(fields, {
          'receipt_photo': [photo('j1/steps/s1/receipt_photo-1.jpg')],
          'estimate_no': 'EST 4471',
          'amount': 2500,
          'paid_on': '2026-10-24',
        }),
        isNull,
      );
    });

    test('photos count against the minimum', () {
      expect(proofWords([afterPhotos], {}), 'Needs at least 5 after photos.');
      expect(proofWords([afterPhotos], {'after_photos': [photo('a'), photo('b'), photo('c')]}), 'Needs at least 5 after photos, 3 so far.');
      expect(proofWords([afterPhotos], {'after_photos': [for (final p in ['a', 'b', 'c', 'd', 'e']) photo(p)]}), isNull);
      expect(photoCountOf(['old/plain/path.jpg', photo('x'), 7]), 2);
    });

    test('a number is a number, a text keeps its shape, a choice is one of its options, yes or no is answered', () {
      expect(proofWords([amount], {'amount': 'two thousand'}), 'Type the amount as a number.');
      expect(proofWords([amount], {'amount': '2,500'}), isNull);
      expect(proofWords([dcr], {'dcr': '1234'}), 'The DCR certificate number has 16 digits.');
      expect(proofWords([dcr], {'dcr': '1234567890123456'}), isNull);
      expect(proofWords([meterType], {'meter_type': 'Two phase'}), 'Pick one of the choices for the meter type.');
      expect(proofWords([meterType], {'meter_type': 'Three phase'}), isNull);
      expect(proofWords([earthing], {}), 'Needs a yes or no for the earthing checked.');
      expect(proofWords([earthing], {'earthing': false}), isNull);
      expect(proofWords([paidOn], {'paid_on': 'yesterday'}), 'Pick the date paid from the calendar.');
    });

    test('optional fields may stay empty', () {
      expect(proofWords([remark], {}), isNull);
      expect(proofWords([const ProofField(key: 'p', label: 'Photo of the bill', type: 'photo')], {}), isNull);
    });

    test('the shape of a pattern, in words', () {
      expect(patternWords(r'^[0-9]{16}$'), '16 digits');
      expect(patternWords(r'^\d{10}$'), '10 digits');
      expect(patternWords(r'^[0-9]{6,8}$'), '6 to 8 digits');
      expect(patternWords(r'^PMSG/.+$'), isNull);
    });

    test('values read back in words, in the proof order', () {
      final lines = proofLines([receiptPhoto, estimateNo, amount, paidOn], {
        'receipt_photo': [photo('x')],
        'estimate_no': 'EST 4471',
        'amount': 2500,
        'paid_on': '2026-10-24',
        'old_key': 'kept',
      });
      expect([for (final l in lines) '${l.label}: ${l.words}'], ['Estimate number: EST 4471', 'Amount: ₹2,500', 'Date paid: 24 Oct 2026', 'Old key: kept']);
      expect(proofValueWords(const ProofField(key: 'kw', label: 'Installed kW', type: 'number', unit: 'kW'), 3.24), '3.24 kW');
      expect(valuePhotos({'a': [photo('one')], extraPhotosKey: [photo('two')], 'n': 3}), ['one', 'two']);
    });

    test('a label inside a sentence', () {
      expect(lowerFirst('Receipt photo'), 'receipt photo');
      expect(lowerFirst('DCR certificate number'), 'DCR certificate number');
      expect(joinAnd(['a', 'b', 'c']), 'a, b and c');
    });

    test('the history of a step from its lines: done, reopened with the reason, done again', () {
      final s = step('s1', at: DateTime.utc(2026, 10, 25, 5));
      final lines = [
        TimelineLine(id: 3, at: DateTime.utc(2026, 10, 25, 5), kind: 'step', summary: 'Estimate paid', byStaff: 'pankaj', detail: const {'step_id': 's1', 'action': 'done', 'values': {'amount': 2500}}),
        TimelineLine(id: 1, at: DateTime.utc(2026, 10, 24, 4), kind: 'step', summary: 'Estimate paid', byStaff: 'pankaj', detail: const {'step_id': 's1', 'action': 'done', 'values': {'amount': 250}}),
        TimelineLine(id: 2, at: DateTime.utc(2026, 10, 24, 9), kind: 'step', summary: 'Reopened', byStaff: 'shravan', detail: const {'step_id': 's1', 'action': 'reopened', 'reason': 'Wrong amount'}),
        TimelineLine(id: 4, at: DateTime.utc(2026, 10, 26, 5), kind: 'step', summary: 'Another step', detail: const {'step_id': 's2', 'action': 'done'}),
      ];
      final h = stepHistory(s, lines);
      expect([for (final e in h) e.action], ['done', 'reopened', 'done']);
      expect(h[1].reason, 'Wrong amount');
      expect(h[2].values['amount'], 2500);
      // a step done before the lines carried the facts gets its done from the step itself
      final old = stepHistory(step('s9'), const []);
      expect(old.single.action, 'done');
      expect(old.single.by, 'pankaj');
    });
  });

  group('amounts in Indian words', () {
    test('lakh and crore', () {
      expect(rupeesInWords(0), 'Rupees Zero only');
      expect(rupeesInWords(1), 'Rupees One only');
      expect(rupeesInWords(1001), 'Rupees One Thousand One only');
      expect(rupeesInWords(54500), 'Rupees Fifty Four Thousand Five Hundred only');
      expect(rupeesInWords(100000), 'Rupees One Lakh only');
      expect(rupeesInWords(120500), 'Rupees One Lakh Twenty Thousand Five Hundred only');
      expect(rupeesInWords(179000), 'Rupees One Lakh Seventy Nine Thousand only');
      expect(rupeesInWords(10000000), 'Rupees One Crore only');
      expect(rupeesInWords(15000000), 'Rupees One Crore Fifty Lakh only');
      expect(rupeesInWords(1234567890), 'Rupees One Hundred Twenty Three Crore Forty Five Lakh Sixty Seven Thousand Eight Hundred Ninety only');
    });

    test('paise after "and"; a minus sign is dropped (a refund prints what went back)', () {
      expect(rupeesInWords(1250.5), 'Rupees One Thousand Two Hundred Fifty and Fifty Paise only');
      expect(rupeesInWords(12.05), 'Rupees Twelve and Five Paise only');
      expect(rupeesInWords(-5000), 'Rupees Five Thousand only');
      expect(indianWords(19), 'Nineteen');
      expect(indianWords(90), 'Ninety');
    });
  });

  group('the receipts ledger', () {
    final dues = [due('p1', 1, 'token', 5000), due('p2', 2, 'booking', 54500), due('p3', 3, 'before_dispatch', 85000, isDue: false)];

    test('a receipt clears its own due first, then the oldest open dues in order; the rest is credit', () {
      final r1 = receipt('r1', 21, 5000, step: 'p1', day: 1);
      final r2 = receipt('r2', 22, 60000, step: 'p2', day: 2);
      final l = Ledger.of(dues, [r2, r1]);
      expect(allocationWords(l.of(r1), dues), 'To Booking amount ₹5,000');
      expect(allocationWords(l.of(r2), dues), 'To At booking ₹54,500 · Before dispatch ₹5,500');
      expect(l.paidByStep, {'p1': 5000, 'p2': 54500, 'p3': 5500});
      expect(l.credit, 0);

      final big = receipt('r3', 23, 100000, day: 3);
      final l2 = Ledger.of(dues, [r1, r2, big]);
      expect(allocationWords(l2.of(big), dues), 'To Before dispatch ₹79,500 · ₹20,500 credit');
      expect(l2.credit, 20500);
    });

    test('a due already paid sends the receipt on to the oldest open one', () {
      final r1 = receipt('r1', 21, 5000, step: 'p1', day: 1);
      final again = receipt('r2', 22, 3000, step: 'p1', day: 2);
      final l = Ledger.of(dues, [r1, again]);
      expect(allocationWords(l.of(again), dues), 'To At booking ₹3,000');
    });

    test('cheques and drafts count once cleared; bounced and reversed receipts never; a reversal says what it takes back', () {
      final cheque = receipt('c1', 24, 50000, mode: 'cheque', state: 'with_executive', step: 'p2', day: 3);
      final draft = receipt('d1', 26, 10000, mode: 'demand_draft', state: 'deposited', day: 4);
      final bounced = receipt('b1', 27, 10000, mode: 'cheque', state: 'bounced', day: 4);
      final reversed = receipt('x1', 23, 5000, mode: 'cash', step: 'p1', day: 2, reversedBy: 'x2', reason: 'Typed twice');
      final reversal = receipt('x2', 25, -5000, mode: 'cash', day: 3, reverses: 'x1');
      final cleared = receipt('c2', 28, 20000, mode: 'cheque', state: 'cleared', day: 5);
      final all = [cheque, draft, bounced, reversed, reversal, cleared];
      final l = Ledger.of(dues, all);
      final byId = {for (final r in all) r.id: r};
      expect(allocationWords(l.of(cheque), dues), 'Counts once the cheque clears');
      expect(allocationWords(l.of(draft), dues), 'Counts once the draft clears');
      expect(allocationWords(l.of(bounced), dues), 'Bounced: it does not count');
      expect(allocationWords(l.of(reversed), dues), 'Reversed: Typed twice');
      expect(allocationWords(l.of(reversal), dues, receipts: byId), 'Reverses receipt 23');
      expect(allocationWords(l.of(cleared), dues), 'To Booking amount ₹5,000 · At booking ₹15,000');
      expect(receiptCount(cheque), ReceiptCount.clearing);
      expect(l.paidByStep['p2'], 15000);
    });

    test('the bank\'s money goes to the bank\'s dues only; refunds come off the credit', () {
      final loan = [due('t', 1, 'token', 5000), due('m', 2, 'balance', 1000), due('b1', 3, 'bank_first', 120000, payer: 'bank'), due('b2', 4, 'bank_last', 59000, payer: 'bank')];
      final bank = receipt('k1', 30, 120000, mode: 'bank_transfer', payer: 'bank', kind: 'loan_disbursement', day: 6);
      final over = receipt('k2', 31, 8000, day: 7);
      final refund = receipt('k3', 32, -2000, kind: 'refund', day: 8);
      final l = Ledger.of(loan, [bank, over, refund]);
      expect(allocationWords(l.of(bank), loan), 'To Loan disbursement 1 ₹1,20,000');
      expect(allocationWords(l.of(over), loan), 'To Booking amount ₹5,000 · Margin money ₹1,000 · ₹2,000 credit');
      expect(allocationWords(l.of(refund), loan), 'Paid back from the credit');
      expect(l.customerCredit, 2000);
      expect(l.refunded, 2000);
      expect(l.credit, 0);
      expect(receiptKindLabel(receipt('k4', 33, 59000, mode: 'bank_transfer', payer: 'bank', kind: 'loan_disbursement', step: 'b2'), loan), 'Loan disbursement 2');
    });

    test('the dues in the glossary\'s words', () {
      expect(dueLabel(due('t', 1, 'token', 5000)), 'Booking amount');
      expect(dueLabel(due('m', 2, 'balance', 1000)), 'Margin money');
      expect(dueLabel(due('b', 3, 'bank_first', 1, payer: 'bank'), bankDues: 2), 'Loan disbursement 1');
      expect(dueLabel(due('b', 4, 'bank_last', 1, payer: 'bank'), bankDues: 2), 'Loan disbursement 2');
      expect(dueLabel(due('b', 3, 'bank_first', 1, payer: 'bank')), 'Loan disbursement');
      expect(dueLabel(due('p', 2, 'booking', 1)), 'At booking');
    });

    test('money taken back or paid back shows with a minus; a reversed pair drops out of what the customer paid', () {
      final cash = receipt('r1', 21, 5000, mode: 'cash', step: 'p1', day: 1);
      final twice = receipt('x1', 23, 5000, mode: 'cash', step: 'p1', day: 2, reversedBy: 'x2');
      final back = receipt('x2', 25, -5000, mode: 'cash', day: 3, reverses: 'x1');
      final refund = receipt('k3', 32, 2000, kind: 'refund', day: 8);
      final bounced = receipt('b1', 27, 10000, mode: 'cheque', state: 'bounced', day: 4);
      final other = Collection.fromMap({'id': 'o1', 'receipt_no': 33, 'amount': 3000, 'mode': 'upi', 'payer': 'other', 'payer_name': 'Rahul Bansal'});
      final bank = receipt('k1', 30, 120000, mode: 'bank_transfer', payer: 'bank', kind: 'loan_disbursement', day: 6);
      expect(ledgerAmount(cash), '₹5,000');
      expect(ledgerAmount(back), '-₹5,000');
      expect(ledgerAmount(refund), '-₹2,000');
      final all = [cash, twice, back, refund, bounced, other, bank];
      expect([for (final c in standingCustomerMoney(all)) c.id], ['r1', 'k3', 'o1']);
      expect(customerNet(all), 6000);
    });

    test('a receipt\'s reference: the cheque with its bank and date, else the UPI or bank reference', () {
      final c = Collection.fromMap({'id': 'c', 'amount': 50000, 'mode': 'cheque', 'cheque_no': '004512', 'cheque_bank': 'SBI', 'cheque_date': '2026-10-30'});
      expect(receiptReference(c), 'SBI 004512, dated 30 Oct 2026');
      expect(receiptReference(Collection.fromMap({'id': 'u', 'amount': 5000, 'mode': 'upi', 'reference': 'UPI641120'})), 'UPI641120');
      expect(payerLabel(Collection.fromMap({'id': 'o', 'amount': 1, 'payer': 'other', 'payer_name': 'Rahul Bansal'}), customer: 'Anil Bansal'), 'Rahul Bansal');
    });
  });

  group('who may reopen a step', () {
    final t0 = DateTime.utc(2026, 10, 24, 4, 30);
    final done = step('s1', at: t0);

    test('the person who did it, while the stage is open and no later step of it is done', () {
      expect(mayReopen(step: done, steps: [done], jobStage: 'net_meter', meId: 'pankaj', reopenRight: false), isTrue);
      final before = step('s0', key: 'portal_upload', at: t0.subtract(const Duration(days: 2)), by: 'akansha', position: 2);
      expect(mayReopen(step: done, steps: [before, done], jobStage: 'net_meter', meId: 'pankaj', reopenRight: false), isTrue);
    });

    test('not once another step of the stage was done after it, nor once the job moved on', () {
      final after = step('s2', key: 'net_meter', at: t0.add(const Duration(days: 1)), by: 'akansha', position: 5);
      expect(mayReopen(step: done, steps: [done, after], jobStage: 'net_meter', meId: 'pankaj', reopenRight: false), isFalse);
      expect(mayReopen(step: done, steps: [done], jobStage: 'solar_on', meId: 'pankaj', reopenRight: false), isFalse);
    });

    test('someone else only with Reopen any step, at any stage', () {
      expect(mayReopen(step: done, steps: [done], jobStage: 'net_meter', meId: 'aryan', reopenRight: false), isFalse);
      final after = step('s2', key: 'net_meter', at: t0.add(const Duration(days: 1)), position: 5);
      expect(mayReopen(step: done, steps: [done, after], jobStage: 'solar_on', meId: 'shravan', reopenRight: true), isTrue);
    });

    test('never a step still to do, one the database does itself, or on a cancelled job', () {
      expect(mayReopen(step: step('s3', status: 'todo'), steps: const [], jobStage: 'net_meter', meId: 'pankaj', reopenRight: true), isFalse);
      final milestone = step('s4', key: 'cash_before_dispatch', stage: 'payment', by: 'aryan');
      expect(milestone.clearsByLedger, isTrue);
      expect(mayReopen(step: milestone, steps: [milestone], jobStage: 'payment', meId: 'aryan', reopenRight: true), isFalse);
      expect(mayReopen(step: done, steps: [done], jobStage: 'net_meter', meId: 'pankaj', reopenRight: true, active: false), isFalse);
    });
  });

  group('the words for the new codes', () {
    test('proof_missing names the field from its label', () {
      expect(JobsRepository.explain(PostgrestException(message: 'proof_missing', details: 'receipt_photo', hint: 'Receipt photo')), 'Needs the receipt photo.');
      expect(JobsRepository.explain(PostgrestException(message: 'proof_missing')), 'This step needs its proof: the photos and values marked Required.');
    });

    test('undo, reopen, the DISCOM steps and the ledger', () {
      String w(String code) => JobsRepository.explain(PostgrestException(message: code));
      expect(w('undo_expired'), startsWith('Too late to undo'));
      expect(w('undo_blocked'), startsWith('Something else changed on this job since'));
      expect(w('already_on_job'), 'This step is already on the job.');
      expect(w('done_by_ledger'), startsWith('This payment step clears by itself'));
      expect(w('payment_due'), 'The payments due before dispatch are not in yet. Dispatch opens once they are received.');
      expect(w('already_reversed'), 'This receipt is already reversed.');
      expect(w('refund_over_credit'), 'The refund is more than the credit on this job.');
      expect(w('locked_field'), contains('cannot be taken out'));
    });
  });

  group('the receipt PDF', () {
    test('it builds, with the company details given and the amount in words', () async {
      pw.Font font(String name) => pw.Font.ttf(ByteData.view(Uint8List.fromList(File('assets/fonts/Inter-$name.ttf').readAsBytesSync()).buffer));
      final facts = ReceiptFacts(
        company: const CompanyDetails(name: 'ST Green Energy', address: 'Sanjay Place, Agra', gstin: ''),
        receiptNo: 24,
        at: DateTime.utc(2026, 10, 30, 4, 2),
        payer: 'Anil Bansal',
        amount: 50000,
        kind: 'Milestone payment',
        mode: 'Cheque',
        reference: 'SBI 004512, dated 30 Oct 2026',
        jobNo: 'STG-2026-051',
        jobFile: 'STG_2026_051',
        customer: 'Anil Bansal',
        receivedBy: 'Aryan',
        forWhat: 'Counts once the cheque clears',
        clearing: true,
      );
      final bytes = await receiptPdf(facts, regular: font('Regular'), bold: font('Bold'));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(facts.fileName, 'Receipt_24_STG_2026_051.pdf');
    });
  });
}
