import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_proof.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'money_entry.dart';
import 'money_ledger.dart';
import 'receipt_pdf.dart';

// The sheets of the receipts ledger: a receipt with where it went and its PDF, Reverse with a reason,
// Add a variation and Refund credit. Each calls one database function and stays open with the reason
// in plain words when it is refused.

/// What the receipt's PDF says, from its row, the job and the company's details.
ReceiptFacts receiptFacts(JobContext c, Collection r, CompanyDetails company, {List<Collection> also = const []}) {
  final dues = c.detail.payments;
  final all = [...c.detail.collections, for (final x in also) if (!c.detail.collections.any((y) => y.id == x.id)) x];
  final ledger = Ledger.of(dues, all);
  return ReceiptFacts(
    company: company,
    receiptNo: r.receiptNo,
    at: r.collectedAt,
    payer: payerLabel(r, customer: c.job.customerName, bank: c.bank),
    amount: r.amount.abs(),
    kind: receiptKindLabel(r, dues),
    mode: wordFor(modeWords, r.mode),
    reference: receiptReference(r),
    jobNo: c.job.jobNoText,
    jobFile: c.job.jobNo,
    customer: c.job.customerName,
    receivedBy: c.name(r.collectedBy),
    forWhat: r.isRefund ? '' : allocationWords(ledger.of(r), dues, receipts: {for (final x in all) x.id: x}),
    reversed: r.isReversed ? (r.reverseReason ?? 'taken back') : null,
    refund: r.isRefund,
    clearing: r.isCheque && r.state != 'cleared' && r.state != 'bounced',
  );
}

/// Makes the receipt's PDF and hands it over: the share sheet on the phone, saved and opened on a PC.
Future<void> shareReceiptPdf(BuildContext context, JobContext c, Collection r) =>
    shareReceiptPdfOn(ScaffoldMessenger.of(context), ProviderScope.containerOf(context, listen: false), c, r);

/// The same, from a snack bar after the page is gone: [also] holds a receipt the job page has not read yet.
Future<void> shareReceiptPdfOn(ScaffoldMessengerState messenger, ProviderContainer container, JobContext c, Collection r, {List<Collection> also = const []}) async {
  try {
    CompanyDetails company;
    try {
      company = await container.read(jobCompanyProvider.future);
    } catch (_) {
      company = const CompanyDetails();
    }
    final facts = receiptFacts(c, r, company, also: also);
    final fonts = await receiptFonts();
    final bytes = await receiptPdf(facts, regular: fonts.regular, bold: fonts.bold);
    final words = await deliverReceipt(bytes, facts.fileName, text: '${facts.refund ? 'Refund' : 'Receipt'} ${r.receiptNo}${company.name.isEmpty ? '' : ', ${company.name}'}');
    if (words != null) messenger.showSnackBar(SnackBar(content: Text(words)));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('The receipt PDF could not be made. Try again.')));
  }
}

bool get _onPhone => !kIsWeb && Platform.isAndroid;

/// A receipt: what it is for, who paid and how, where it went (the dues it cleared and any credit), who
/// received it, where a cheque is, its photos; then its PDF and the next taps.
void showReceiptSheet(BuildContext context, JobContext c, Collection col) {
  showArkaSheet<void>(
    context,
    builder: (sheet) {
      void run(WidgetBuilder builder, String done) {
        Navigator.pop(sheet);
        openJobSheet(context, c.job.id, builder, done: done);
      }

      final dues = c.detail.payments;
      final ledger = Ledger.of(dues, c.detail.collections);
      String? collector;
      for (final p in dues) {
        if (p.id == col.stepId) collector = p.collectorId;
      }
      final who = c.name(col.heldBy ?? collector ?? col.collectedBy);
      final now = c.now;
      final reference = receiptReference(col);
      final where = allocationWords(ledger.of(col), dues, receipts: {for (final x in c.detail.collections) x.id: x});
      final draft = col.mode == 'demand_draft';
      return ArkaSheet(
        title: '${inr(col.amount.abs())} · ${receiptKindLabel(col, dues)}',
        subtitle: 'Receipt ${col.receiptNo} · ${momentWords(col.collectedAt, now: now)}',
        children: [
          const ArkaGap(14),
          ArkaGroup(inset: ArkaInset.none, children: [
            ArkaKeyValue(label: col.isRefund ? 'Paid to' : 'From', value: payerLabel(col, customer: c.job.customerName, bank: c.bank)),
            ArkaKeyValue(label: 'How', value: wordFor(modeWords, col.mode)),
            if (reference.isNotEmpty) ArkaKeyValue(label: col.isCheque ? (draft ? 'Draft' : 'Cheque') : 'Reference', value: reference),
            if (where.isNotEmpty && !col.isRefund) ArkaKeyValue(label: 'Goes to', value: where),
            ArkaKeyValue(label: col.isRefund ? 'Paid by' : 'Received by', value: c.name(col.collectedBy)),
            if (col.depositBank != null) ArkaKeyValue(label: 'Deposited', value: '${col.depositBank}, ${dayWords(col.depositOn, now: now)}'),
            if (col.note != null) ArkaKeyValue(label: 'Note', value: col.note!),
            ArkaKeyValue(label: 'Where it is', value: collectionTag(col, who).text),
          ]),
          if (col.photos.isNotEmpty) ...[
            const ArkaGap(),
            ArkaCard(padding: const EdgeInsets.all(12), child: StoredPhotos(col.photos)),
          ],
          const ArkaGap(14),
          ArkaGroup(children: [
            if (!col.isReversal)
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.document, color: ArkaTileColor.purple),
                title: col.isRefund ? 'Refund PDF' : 'Receipt PDF',
                subtitle: _onPhone ? 'Share it on WhatsApp or by mail' : 'Saved on this PC and opened',
                chevron: true,
                onTap: () {
                  Navigator.pop(sheet);
                  shareReceiptPdf(context, c, col);
                },
              ),
            if (c.canVerify(col))
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.green),
                title: 'Verify against the bank',
                subtitle: 'You found it in the bank statement',
                chevron: true,
                onTap: () => run(
                  (_) => ConfirmSheet(title: 'Verify ${inr(col.amount)}', words: 'Receipt ${col.receiptNo}, ${modeIn(col.mode)}. It counts as verified once you save.', save: 'Verify', action: () => c.repo.verifyCollection(col.id)),
                  'Verified.',
                ),
              ),
            for (final to in col.nextPlaces)
              if (c.canMoveCheque(col, to))
                ArkaCell(
                  leading: ArkaTile(icon: to == 'bounced' ? ArkaIcons.problem : ArkaIcons.chevron, color: to == 'bounced' ? ArkaTileColor.red : ArkaTileColor.soft),
                  title: chequePlaceWords[to] ?? to,
                  subtitle: chequePlaceHelp[to],
                  chevron: true,
                  onTap: () => run(
                    (_) => to == 'deposited'
                        ? DepositSheet(c: c, collection: col)
                        : ConfirmSheet(
                            title: chequePlaceWords[to] ?? to,
                            words: to == 'bounced'
                                ? '${draft ? 'Draft' : 'Cheque'} ${col.chequeNo ?? ''} for ${inr(col.amount)} stops counting. It goes back to $who as a task, and the payment is due again.'
                                : '${draft ? 'Draft' : 'Cheque'} ${col.chequeNo ?? ''} for ${inr(col.amount)}.',
                            save: chequePlaceWords[to] ?? 'Save',
                            red: to == 'bounced',
                            action: () => c.repo.moveCheque(col.id, to),
                          ),
                    to == 'bounced' ? 'Marked bounced.' : 'Saved: ${(chequePlaceWords[to] ?? '').toLowerCase()}.',
                  ),
                ),
            if (c.canReverse(col))
              ArkaCell(
                leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.red),
                title: 'Reverse, with a reason',
                titleStyle: ArkaType.title.copyWith(color: ArkaColors.late),
                subtitle: 'No edits: a reversing line is added and this receipt stops counting',
                chevron: true,
                onTap: () => run((_) => ReverseSheet(c: c, receipt: col), 'Receipt ${col.receiptNo} reversed.'),
              ),
          ]),
        ],
      );
    },
  );
}

/// Reverse with a reason (receipt_reverse): a reversing row with the negative amount, and the receipt
/// marked; both stay on the ledger.
class ReverseSheet extends StatefulWidget {
  const ReverseSheet({super.key, required this.c, required this.receipt});

  final JobContext c;
  final Collection receipt;

  @override
  State<ReverseSheet> createState() => _ReverseSheetState();
}

class _ReverseSheetState extends State<ReverseSheet> with SavingState<ReverseSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.reverseReceipt(widget.receipt.id, _reason.text));
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    return ArkaSheet(
      title: 'Reverse receipt ${r.receiptNo}',
      subtitle: '${inr(r.amount)} ${modeIn(r.mode)}, ${momentWords(r.collectedAt, now: widget.c.now)}',
      children: [
        sheetWords('A receipt is never edited. Reversing adds a line that takes it back, so it stops counting toward the dues; both stay on the ledger with your reason.'),
        const ArkaGap(14),
        ArkaForm(children: [textField('Why it is reversed', _reason, autofocus: true, hint: 'Typed twice; the same money as receipt 21')]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Reverse it', onSave: _save, saving: saving, red: true),
      ],
    );
  }
}

/// Add a variation (payment_variation_add): extra work the customer agreed to, as a due at a stage.
class VariationSheet extends StatefulWidget {
  const VariationSheet({super.key, required this.c});

  final JobContext c;

  @override
  State<VariationSheet> createState() => _VariationSheetState();
}

class _VariationSheetState extends State<VariationSheet> with SavingState<VariationSheet> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  late String _stage = widget.c.job.stage;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final amount = typedAmount(_amount);
    if (amount == null) return refuse('Type the amount, more than ₹0.');
    if (_reason.text.trim().isEmpty) return refuse('Say what the extra work is.');
    save(() => widget.c.repo.addVariation(widget.c.job.id, amount, _reason.text, _stage));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final here = c.names.position('job', c.job.stage);
    final stages = [for (final st in c.names.jobStages) if (st.position >= here) st];
    return ArkaSheet(
      title: 'Add a variation',
      subtitle: 'Extra work ${firstName(c.job.customerName)} agreed to',
      children: [
        sheetWords('It goes on the payment schedule as a due of its own, at the stage you pick, and receipts clear it like any other due.'),
        const ArkaGap(14),
        ArkaForm(children: [
          ArkaField(
            label: 'Amount',
            child: Row(children: [
              Text('₹', style: ArkaType.fieldValue),
              const SizedBox(width: 2),
              Expanded(
                child: TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [IndianGrouping()],
                  style: ArkaType.fieldValue.copyWith(fontFeatures: ArkaType.tabular),
                  cursorColor: ArkaColors.tint,
                  decoration: InputDecoration(isCollapsed: true, isDense: true, border: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, hintText: '0', hintStyle: ArkaType.fieldPlaceholder),
                ),
              ),
            ]),
          ),
          textField('What the extra work is', _reason, hint: 'A taller structure, 2 m'),
        ]),
        const ArkaLabel('Due at'),
        ArkaChips(children: [
          for (final st in stages) ArkaChip('${st.position} ${st.label}', state: _stage == st.key ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _stage = st.key)),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Add the due', onSave: _save, saving: saving, icon: ArkaIcons.add),
      ],
    );
  }
}

/// Refund credit (receipt_refund): pays back what the customer paid over the dues.
class RefundSheet extends StatefulWidget {
  const RefundSheet({super.key, required this.c, required this.credit});

  final JobContext c;
  final double credit;

  @override
  State<RefundSheet> createState() => _RefundSheetState();
}

class _RefundSheetState extends State<RefundSheet> with SavingState<RefundSheet> {
  late final TextEditingController _amount = TextEditingController(text: groupedDigits(plainNumber(widget.credit.floorToDouble())));
  final _reference = TextEditingController();
  final _reason = TextEditingController();
  String _mode = 'upi';

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _save() {
    final amount = typedAmount(_amount);
    if (amount == null) return refuse('Type the amount, more than ₹0.');
    if (amount > widget.credit) return refuse('The refund is more than the credit on this job (${inr(widget.credit)}).');
    if (_mode != 'cash' && _reference.text.trim().isEmpty) return refuse('Type the reference of the payment.');
    if (_reason.text.trim().isEmpty) return refuse('Give the reason.');
    save(() => widget.c.repo.refundCredit(widget.c.job.id, amount, _mode, _reference.text, _reason.text), words: {'refund_over_credit': 'The refund is more than the credit on this job (${inr(widget.credit)}).'});
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ArkaSheet(
      title: 'Refund credit',
      subtitle: '${inr(widget.credit)} credit · ${c.job.customerName}',
      children: [
        sheetWords('What ${firstName(c.job.customerName)} paid over the dues, paid back. It goes on the ledger as a refund with your reason.'),
        const ArkaLabel('How it goes back'),
        ArkaChips(children: [
          for (final m in const ['upi', 'bank_transfer', 'cash', 'cheque']) ArkaChip(wordFor(modeWords, m), state: _mode == m ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _mode = m)),
        ]),
        const ArkaGap(14),
        ArkaForm(children: [
          ArkaField(
            label: 'Amount',
            child: Row(children: [
              Text('₹', style: ArkaType.fieldValue),
              const SizedBox(width: 2),
              Expanded(
                child: TextField(
                  controller: _amount,
                  keyboardType: TextInputType.number,
                  inputFormatters: const [IndianGrouping()],
                  style: ArkaType.fieldValue.copyWith(fontFeatures: ArkaType.tabular),
                  cursorColor: ArkaColors.tint,
                  decoration: InputDecoration(isCollapsed: true, isDense: true, border: InputBorder.none, filled: false, contentPadding: EdgeInsets.zero, hintText: '0', hintStyle: ArkaType.fieldPlaceholder),
                ),
              ),
            ]),
          ),
          textField(_mode == 'cheque' ? 'Cheque number' : (_mode == 'cash' ? 'Reference (optional)' : 'Reference'), _reference),
          textField('Why', _reason, hint: 'Paid the booking amount twice'),
        ]),
        ProblemNote(problem),
        sheetButtons(context, save: 'Pay back', onSave: _save, saving: saving),
      ],
    );
  }
}
