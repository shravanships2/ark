import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import 'job_access.dart';
import 'job_sections.dart';
import 'job_sheets.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';
import 'jobs_widgets.dart';
import 'money_ledger.dart';
import 'money_sheets.dart';

/// A job's money as a receipts ledger (note 13): what is planned, received, due now, on its way and
/// over as credit; the payment schedule with what each due has; every receipt with its type, payer,
/// mode, reference, photo, who received it and where it went; the payment steps that clear themselves;
/// and Record a receipt, Add a variation and Refund credit. In the look of the Job and Money boards.
class MoneyScreen extends ConsumerWidget {
  const MoneyScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final detail = ref.watch(jobDetailProvider(id));
    final wide = ArkaFrame.isWide(context);
    Future<void> refresh() async {
      ref.invalidate(jobDetailProvider(id));
      try {
        await ref.read(jobDetailProvider(id).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/jobs/$id');
      }
    }

    Widget shell(List<Widget> children, {String? name}) => wide
        ? ArkaWinPage(onRefresh: refresh, children: [
            WinCrumb(first: 'Jobs', firstPath: '/jobs', name: name == null ? 'Money' : '$name / Money'),
            ArkaTop(title: 'Money', actions: [RefreshButton(onPressed: refresh)]),
            ...children,
          ])
        : ArkaPage(navBar: ArkaNavBar(back: 'Job', title: 'Money', onBack: back), onRefresh: refresh, children: [const ArkaGap(8), ...children]);

    return detail.when(
      loading: () => shell(const [LoadingCell('Opening the money', icon: ArkaIcons.rupee)]),
      error: (e, _) => shell([ErrorCell(title: 'The money could not load', error: e, onRetry: refresh)]),
      data: (d) {
        final c = d == null ? null : JobContext.watch(ref, d, now);
        if (d == null || c == null || !c.seesMoney) {
          return shell(const [
            ArkaGroup(children: [ArkaCell(leading: ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray), title: 'Not on your list', subtitle: 'Only those who see the job\'s money see its receipts')]),
          ]);
        }
        final m = MoneyView(c);
        return wide ? _WinMoney(m: m, onRefresh: refresh) : _PhoneMoney(m: m, onRefresh: refresh, onBack: back);
      },
    );
  }
}

/// What the money page shows, worked out once: the database's totals (job_money) and the ledger.
class MoneyView {
  MoneyView(this.c) {
    dues = [...c.detail.payments]..sort((a, b) => a.position.compareTo(b.position));
    receipts = [...c.detail.collections]..sort((a, b) {
        final t = b.collectedAt.compareTo(a.collectedAt);
        return t != 0 ? t : b.receiptNo.compareTo(a.receiptNo);
      });
    ledger = Ledger.of(dues, receipts);
    byId = {for (final r in receipts) r.id: r};
    onItsWay = [for (final r in receipts) if (ledger.of(r)?.count == ReceiptCount.clearing) r];
    totals = c.detail.money ?? _fallback();
  }

  final JobContext c;
  late final List<PaymentStep> dues;
  late final List<Collection> receipts;
  late final Ledger ledger;
  late final Map<String, Collection> byId;
  late final List<Collection> onItsWay;
  late final JobMoney totals;

  /// Without the view (it could not be read), the same totals from the rows.
  JobMoney _fallback() {
    final planned = dues.fold(0.0, (sum, p) => sum + p.amountDue);
    var received = 0.0;
    for (final r in receipts) {
      if (ledger.of(r)?.counts ?? false) received += r.amount;
    }
    final dueNow = dues.where((p) => p.isDue).fold(0.0, (sum, p) => sum + math.max(0.0, p.amountDue - (ledger.paidByStep[p.id] ?? 0)));
    final bank = dues.where((p) => p.fromBank);
    return JobMoney(
      planned: planned,
      received: received,
      dueNow: dueNow,
      credit: ledger.credit,
      refunded: ledger.refunded,
      bankPlanned: bank.fold(0.0, (sum, p) => sum + p.amountDue),
      bankReceived: bank.fold(0.0, (sum, p) => sum + (ledger.paidByStep[p.id] ?? 0)),
    );
  }

  JobRow get job => c.job;
  double get onItsWayTotal => onItsWay.fold(0.0, (sum, r) => sum + r.amount);
  double get variations => dues.where((p) => p.kind == 'variation').fold(0.0, (sum, p) => sum + p.amountDue);
  int get bankDues => dues.where((p) => p.fromBank).length;
  List<JobStep> get milestones => [for (final s in c.detail.steps) if (s.clearsByLedger) s]..sort((a, b) => c.names.position('job', a.stage).compareTo(c.names.position('job', b.stage)));

  String label(PaymentStep p) => dueLabel(p, bankDues: bankDues);

  /// "₹10,000 of ₹54,500 paid · due at 1 Booking".
  String dueLine(PaymentStep p) {
    final paid = p.amountPaid;
    final stage = p.dueStage == null ? null : c.names.numbered(p.dueStage!);
    final money = paid <= 0 ? 'Nothing paid yet' : (p.paidInFull ? 'Paid in full' : '${inr(paid)} of ${inr(p.amountDue)} paid');
    return [money, if (p.fromBank) 'from ${c.bank ?? 'the bank'}', if (stage != null) (p.isDue ? 'due from $stage' : 'falls due at $stage')].join(' · ');
  }

  /// "Receipt 23 · Wed 28 Oct · cash · Aryan".
  String receiptLine(Collection r) => [
        'Receipt ${r.receiptNo}',
        momentDay(r.collectedAt, now: c.now),
        wordFor(modeWords, r.mode).toLowerCase() == 'upi' ? 'UPI' : wordFor(modeWords, r.mode).toLowerCase(),
        if (receiptReference(r).isNotEmpty) receiptReference(r),
        c.name(r.collectedBy),
      ].join(' · ');

  String where(Collection r) => allocationWords(ledger.of(r), dues, receipts: byId);

  String holder(Collection r) {
    String? collector;
    for (final p in dues) {
      if (p.id == r.stepId) collector = p.collectorId;
    }
    return c.name(r.heldBy ?? collector ?? r.collectedBy);
  }

  /// "3 kW · own funds · price ₹1,70,000".
  String get line => [job.jobNoText, job.systemWords, job.isLoan ? '${c.bank ?? 'Bank'} loan' : (job.isCommercial ? 'commercial, own funds' : 'own funds')].join(' · ');

  /// The milestone's line: cleared by the receipts, or what clears it.
  String milestoneLine(JobStep s) {
    if (s.isDone) return 'Cleared by itself ${momentShort(s.doneAt, now: c.now)}, when its dues were paid';
    if (s.isSkipped) return 'Not applicable';
    return 'Clears by itself once the dues of ${c.names.numbered(s.stage)} are paid; nobody ticks it';
  }
}

ArkaTileColor _receiptTile(Collection r) {
  if (r.isReversed || r.state == 'bounced') return ArkaTileColor.red;
  if (r.isReversal) return ArkaTileColor.gray;
  if (r.isRefund) return ArkaTileColor.blue;
  return ArkaTileColor.yellow;
}

TextStyle? _struck(Collection r, TextStyle base) =>
    r.isReversed || r.state == 'bounced' ? base.copyWith(color: ArkaColors.ink3, decoration: TextDecoration.lineThrough) : null;

/// The actions of the page, by right.
List<({String label, IconData icon, bool main, VoidCallback onTap})> _actions(BuildContext context, MoneyView m) {
  final c = m.c;
  return [
    if (c.canRecordReceipt) (label: 'Record a receipt', icon: ArkaIcons.add, main: true, onTap: () => context.push('/jobs/${c.job.id}/receipt')),
    if (c.canAddVariation) (label: 'Add a variation', icon: ArkaIcons.edit, main: false, onTap: () => openJobSheet(context, c.job.id, (_) => VariationSheet(c: c), done: 'Variation added to the schedule.')),
    if (c.canRefund(m.totals.credit))
      (label: 'Refund credit', icon: ArkaIcons.send, main: false, onTap: () => openJobSheet(context, c.job.id, (_) => RefundSheet(c: c, credit: m.totals.credit), done: 'Refund saved on the ledger.')),
  ];
}

// ------------------------------------------------------------------ the phone

class _PhoneMoney extends StatelessWidget {
  const _PhoneMoney({required this.m, required this.onRefresh, required this.onBack});

  final MoneyView m;
  final Future<void> Function() onRefresh;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final c = m.c;
    final t = m.totals;
    final actions = _actions(context, m);
    return ArkaPage(
      navBar: ArkaNavBar(back: 'Job', title: 'Money', onBack: onBack),
      onRefresh: onRefresh,
      children: [
        JobHeader(name: m.job.customerName, lines: [m.line], photo: false, bottom: 14),
        ArkaCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Received and counted', style: ArkaType.sub)),
              Text('of ${inr(t.planned)} planned', style: ArkaType.sub),
            ]),
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(inr(t.received), style: JobType.amount)),
            Padding(padding: const EdgeInsets.only(top: 10), child: ArkaProgress(value: t.planned <= 0 ? 0 : (t.received / t.planned).clamp(0.0, 1.0))),
          ]),
        ),
        const ArkaGap(),
        ArkaGroup(inset: ArkaInset.none, children: [
          AccountRow(label: 'Due now', amount: inr(t.dueNow), strong: t.dueNow > 0, color: t.dueNow > 0 ? ArkaColors.late : null),
          AccountRow(label: 'On its way', amount: m.onItsWay.isEmpty ? inr(0) : '${inr(m.onItsWayTotal)}, ${m.onItsWay.length == 1 ? '1 cheque' : '${m.onItsWay.length} cheques'}'),
          if (t.bankPlanned > 0) AccountRow(label: 'From ${c.bank ?? 'the bank'}', amount: '${inr(t.bankReceived)} of ${inr(t.bankPlanned)}'),
          AccountRow(label: 'Credit', amount: inr(t.credit), color: t.credit > 0 ? ArkaColors.cust : null),
          if (t.refunded > 0) AccountRow(label: 'Paid back', amount: inr(t.refunded)),
        ]),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: ArkaActions(columns: actions.length == 1 ? 1 : 2, children: [
              for (final a in actions) ArkaButton(a.label, icon: a.icon, kind: a.main ? ArkaButtonKind.filled : ArkaButtonKind.tint, block: true, onPressed: a.onTap),
            ]),
          ),
        ArkaLabel('Payment schedule', trailing: Text(m.variations > 0 ? 'Variations ${inr(m.variations)}' : '${m.dues.length} dues', style: ArkaType.label)),
        ArkaGroup(children: [
          if (m.dues.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.rupee, color: ArkaTileColor.softGray), title: 'No dues on this job yet'),
          for (final p in m.dues)
            ArkaCell(
              leading: ArkaTile(icon: p.fromBank ? ArkaIcons.bank : ArkaIcons.rupee, color: p.paidInFull ? ArkaTileColor.softGreen : (p.isDue ? ArkaTileColor.softRed : ArkaTileColor.softGray)),
              title: m.label(p),
              subtitle: m.dueLine(p),
              trailing: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
                Text(inr(p.amountDue), style: ArkaType.valueStrong.copyWith(fontFeatures: ArkaType.tabular)),
                const SizedBox(height: 4),
                paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p)),
              ]),
              onTap: paymentTap(context, c, p),
            ),
        ]),
        if (m.milestones.isNotEmpty) ...[
          const ArkaLabel('Payment steps on the job'),
          ArkaGroup(children: [
            for (final s in m.milestones)
              StepCell(
                check: s.isDone ? ArkaCheckState.done : (s.isSkipped ? ArkaCheckState.open : ArkaCheckState.part),
                title: s.title,
                line: m.milestoneLine(s),
                minHeight: 56,
              ),
          ]),
        ],
        ArkaLabel('Receipts', trailing: Text('${m.receipts.length}', style: ArkaType.label)),
        ArkaGroup(children: [
          if (m.receipts.isEmpty) const ArkaCell(leading: ArkaTile(icon: ArkaIcons.rupee, color: ArkaTileColor.softGray), title: 'No receipts yet', subtitle: 'Each payment received is recorded here as a receipt'),
          for (final r in m.receipts)
            ArkaCell(
              leading: ArkaTile(icon: r.isCheque ? ArkaIcons.document : ArkaIcons.rupee, color: _receiptTile(r)),
              title: '${inr(r.amount)} · ${receiptKindLabel(r, m.dues)}',
              titleStyle: _struck(r, ArkaType.title),
              subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(m.receiptLine(r), style: ArkaType.sub),
                if (m.where(r).isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(m.where(r), style: m.ledger.of(r)?.counts ?? false ? ArkaType.sub.copyWith(color: ArkaColors.ink) : ArkaType.sub.copyWith(color: ArkaColors.cust)),
                  ),
              ]),
              trailing: collectionTag(r, m.holder(r)),
              onTap: () => showReceiptSheet(context, c, r),
            ),
        ]),
        const ArkaCaption('Cheques and drafts count once they clear. A receipt is never edited: it is reversed with a reason, and both stay here.'),
        const ArkaGap(24),
      ],
    );
  }
}

// ------------------------------------------------------------------ Windows

class _WinMoney extends StatelessWidget {
  const _WinMoney({required this.m, required this.onRefresh});

  final MoneyView m;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = m.c;
    final t = m.totals;
    final price = t.planned - m.variations;
    return ArkaWinPage(
      onRefresh: onRefresh,
      children: [
        WinCrumb(first: 'Jobs', firstPath: '/jobs', name: '${m.job.customerName} / Money'),
        ArkaTop(title: 'Money', sub: '${m.job.customerName} · ${m.line}', actions: [
          for (final a in _actions(context, m)) ArkaButton(a.label, icon: a.icon, kind: a.main ? ArkaButtonKind.filled : ArkaButtonKind.tint, small: true, onPressed: a.onTap),
          RefreshButton(onPressed: onRefresh),
        ]),
        ArkaKpiRow(columns: 5, children: [
          ArkaKpi(label: 'Planned', number: inr(t.planned), small: m.variations > 0 ? 'price ${inr(price)} · variations ${inr(m.variations)}' : 'the payment plan'),
          ArkaKpi(label: 'Received', number: inr(t.received), small: 'counted toward the dues', look: ArkaKpiLook.green),
          ArkaKpi(label: 'Due now', number: inr(t.dueNow), small: t.dueNow > 0 ? 'from the stages reached' : 'nothing due now', look: t.dueNow > 0 ? ArkaKpiLook.red : ArkaKpiLook.plain),
          ArkaKpi(
            label: 'On its way',
            number: inr(m.onItsWayTotal),
            small: m.onItsWay.isEmpty ? 'no cheque waiting' : (m.onItsWay.length == 1 ? '1 cheque not cleared yet' : '${m.onItsWay.length} cheques not cleared yet'),
            look: m.onItsWay.isEmpty ? ArkaKpiLook.plain : ArkaKpiLook.gold,
          ),
          ArkaKpi(label: 'Credit', number: inr(t.credit), small: t.refunded > 0 ? '${inr(t.refunded)} paid back' : 'paid over the dues'),
        ]),
        ArkaWinColumns(flex: const [3, 2], children: [
          ArkaWinCard(
            title: 'Payment schedule',
            trailing: Text('Each due with what it has; payment steps clear themselves', style: ArkaType.small),
            children: [
              ArkaRows(children: [
                for (final p in m.dues)
                  ArkaRow(
                    leading: ArkaTile(icon: p.fromBank ? ArkaIcons.bank : ArkaIcons.rupee, color: p.paidInFull ? ArkaTileColor.softGreen : (p.isDue ? ArkaTileColor.softRed : ArkaTileColor.softGray)),
                    title: m.label(p),
                    subtitle: m.dueLine(p),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(inr(p.amountDue), style: ArkaType.rowName.copyWith(fontFeatures: ArkaType.tabular)),
                      const SizedBox(width: 12),
                      paymentTag(p, now: c.now, small: true, paidOn: paidOn(c, p)),
                    ]),
                    minHeight: 56,
                    onTap: paymentTap(context, c, p),
                  ),
                if (m.dues.isEmpty) const ArkaRow(title: 'No dues on this job yet', minHeight: 44),
              ]),
            ],
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (m.milestones.isNotEmpty) ...[
              ArkaWinCard(
                title: 'Payment steps on the job',
                children: [
                  ArkaRows(children: [
                    for (final s in m.milestones)
                      ArkaRow(
                        leading: ArkaCheck(state: s.isDone ? ArkaCheckState.done : (s.isSkipped ? ArkaCheckState.open : ArkaCheckState.part)),
                        title: s.title,
                        subtitle: m.milestoneLine(s),
                        minHeight: 52,
                      ),
                  ]),
                ],
              ),
              const SizedBox(height: 16),
            ],
            ArkaWinCard(
              title: 'How it counts',
              children: [
                Text(
                  'Each receipt clears the due it was for, then the oldest open dues in order; the bank\'s money goes to the bank\'s dues. '
                  'Cheques and drafts count once they clear. What is paid over the dues is credit, paid back with Refund credit. '
                  'A receipt is never edited: it is reversed with a reason.',
                  style: ArkaType.winBody.copyWith(color: ArkaColors.ink2),
                ),
              ],
            ),
          ]),
        ]),
        Row(children: [
          Expanded(child: Text('Receipts', style: ArkaType.winCardTitle)),
          Text('${m.receipts.length} on this job · click one for its PDF', style: ArkaType.small),
        ]),
        if (m.receipts.isEmpty)
          ArkaWinCard(children: [Text('No receipts yet. Each payment received is recorded here as a receipt.', style: ArkaType.winBody)])
        else
          ArkaTable(
            columns: const [
              ArkaTableColumn('Receipt', width: 112),
              ArkaTableColumn('What · from', flex: 1.5),
              ArkaTableColumn('How', flex: 1.6),
              ArkaTableColumn('Amount', width: 104, right: true),
              ArkaTableColumn('Goes to', flex: 2.2),
              ArkaTableColumn('Received by', width: 108),
              ArkaTableColumn('Where it is', width: 134),
            ],
            rows: [
              for (final r in m.receipts)
                ArkaTableRow([
                  _tap(context, r, ArkaTableName('No. ${r.receiptNo}', line: momentShort(r.collectedAt, now: c.now))),
                  _tap(context, r, ArkaTableName(receiptKindLabel(r, m.dues), line: payerLabel(r, customer: m.job.customerName, bank: c.bank))),
                  _tap(context, r, ArkaTableName(wordFor(modeWords, r.mode), line: receiptReference(r).isEmpty ? null : receiptReference(r))),
                  _tap(
                    context,
                    r,
                    Text(inr(r.amount), style: (_struck(r, ArkaType.tableName) ?? ArkaType.tableName).copyWith(fontFeatures: ArkaType.tabular), textAlign: TextAlign.right),
                  ),
                  _tap(context, r, ArkaTableText(m.where(r), tiny: !(m.ledger.of(r)?.counts ?? false))),
                  _tap(context, r, ArkaTableText(c.name(r.collectedBy))),
                  _tap(context, r, collectionTag(r, m.holder(r))),
                ]),
            ],
          ),
        Text(
          'Received counts cash, UPI and bank money as it comes, and cheques once cleared. Due now is what the stages reached have made due and the receipts have not cleared. '
          'Subsidies go to the customer or the loan account, so they are never a receipt.',
          style: ArkaType.tiny,
        ),
      ],
    );
  }

  Widget _tap(BuildContext context, Collection r, Widget child) =>
      GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => showReceiptSheet(context, m.c, r), child: child);
}
