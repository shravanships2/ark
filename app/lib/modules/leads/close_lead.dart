import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/photos.dart';
import '../../core/theme/tokens.dart';
import '../../core/ui/arka_ui.dart'
    show ArkaButton, ArkaButtonKind, ArkaCaption, ArkaCell, ArkaChips, ArkaField, ArkaFieldText, ArkaForm, ArkaGap, ArkaGroup, ArkaIcons, ArkaLabel, ArkaNavBar, ArkaNote, ArkaNoteKind, ArkaPage, ArkaSegment, ArkaSegmented, ArkaTile, ArkaTileColor, ArkaType;
import '../../core/widgets/grouped.dart';
import 'lead_actions.dart';
import 'lead_sheets.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'won_moment.dart';

/// Booking amount received, make the job (lead_mark_won): the price, how they pay, the booking amount with
/// how it came and the receipt photo, the bank's part on a loan. The receipt photo is taken (a file on a
/// PC) and uploaded to `lead-files/<lead id>/booking-receipt-<millis>.jpg`, passed as p_receipt_path; the
/// job does not exist yet, so it cannot go to job-files. The database makes the customer, the job and
/// everything on it, and the booking amount becomes the job's first receipt. Returns the job.
class WonPage extends ConsumerStatefulWidget {
  const WonPage({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<WonPage> createState() => _WonPageState();
}

class _WonPageState extends ConsumerState<WonPage> {
  final _price = TextEditingController();
  final _amount = TextEditingController();
  final _bank = TextEditingController();
  late String _payWay;
  String _mode = 'upi';
  String? _quoteId;
  String _segment = 'residential';
  String _variant = 'standard';
  String? _receiptPath;
  bool _uploading = false;
  bool _busy = false;
  String? _error;

  List<QuoteRow> get _quotes => [for (final q in widget.page.quotes) if (q.status == 'sent' || q.status == 'not_sent') q];

  @override
  void initState() {
    super.initState();
    final lead = widget.page.lead;
    final linePay = firstOr(widget.page.activeLines, (l) => l.text('pay_way') != null)?.text('pay_way');
    _payWay = lead.payWay == 'own_funds' || lead.payWay == 'bank_loan' ? lead.payWay : (linePay ?? 'own_funds');
    final sent = firstOr(_quotes, (q) => q.status == 'sent');
    if (sent != null) _useQuote(sent);
  }

  void _useQuote(QuoteRow q) {
    _quoteId = q.id;
    // the job's segment follows the quote's (note 117)
    if (q.terms?['segment'] == 'commercial' || q.terms?['segment'] == 'residential') _segment = q.terms!['segment'] as String;
    final price = q.price;
    if (price != null) _price.text = plainNumber(price - q.discount);
  }

  @override
  void dispose() {
    for (final c in [_price, _amount, _bank]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _takeReceipt() async {
    if (_uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      final jpeg = await pickPhoto(camera: canTakePhoto);
      if (jpeg == null) return;
      final stored = await uploadPhoto(bucket: 'lead-files', path: '${widget.page.lead.id}/${photoName('booking-receipt')}', jpeg: jpeg);
      if (mounted) setState(() => _receiptPath = stored.path);
    } on FormatException {
      if (mounted) setState(() => _error = 'That file is not a photo. Take the receipt photo again.');
    } catch (e) {
      if (mounted) setState(() => _error = 'The receipt photo did not upload. ${LeadsRepository.explain(e)}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final price = numberFrom(_price.text);
    final amount = numberFrom(_amount.text);
    final bank = numberFrom(_bank.text);
    String? problem;
    if (price == null || price <= 0) {
      problem = 'Enter the agreed price.';
    } else if (_payWay == 'own_funds' && (amount == null || amount <= 0)) {
      problem = 'Own funds need the booking amount.';
    } else if ((amount ?? 0) > 0 && _receiptPath == null) {
      problem = 'Take the receipt photo of the booking amount.';
    } else if (_payWay == 'bank_loan' && (bank == null || bank <= 0 || bank > price)) {
      problem = 'Enter what the bank pays, up to the price.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final paid = (amount ?? 0) > 0;
      final job = await repo.markWon(
        widget.page.lead.id,
        price: price!,
        payWay: _payWay,
        token: paid ? amount : null,
        tokenMode: paid ? _mode : null,
        receipt: paid ? _receiptPath : null,
        bankAmount: _payWay == 'bank_loan' ? bank : null,
        quote: _quoteId,
        segment: _segment,
        variant: _segment == 'commercial' ? 'standard' : _variant,
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(WonMade(job: job, price: price, token: paid ? amount : null));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final quotes = _quotes;
    final paid = (numberFrom(_amount.text) ?? 0) > 0;
    return ArkaPage(
      navBar: ArkaNavBar(back: lead.firstName, title: 'Booking amount'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lead.name, style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
            Text('Make the job: the price, how they pay and the booking amount with its receipt photo.', style: ArkaType.sub),
          ]),
        ),
        if (quotes.isNotEmpty) ...[
          const ArkaLabel('From the quote'),
          ArkaChips(children: [
            for (final q in quotes) pickChip('${q.label}${q.price != null ? ', ${rupees(q.price! - q.discount)}' : ''}', on: _quoteId == q.id, onTap: () => setState(() => _useQuote(q))),
            pickChip('No quote', on: _quoteId == null, onTap: () => setState(() => _quoteId = null)),
          ]),
          const ArkaCaption('The quote picked becomes Booked. Its price, less its discount, fills the price below.'),
        ],
        const ArkaLabel('Price and payment'),
        ArkaForm(children: [
          ArkaField(label: 'Agreed price, in ₹', child: ArkaFieldText(controller: _price, hint: '2,40,000', keyboardType: TextInputType.number)),
          if (_payWay == 'bank_loan')
            ArkaField(label: 'What the bank pays, in ₹', child: ArkaFieldText(controller: _bank, hint: 'Up to the price', keyboardType: TextInputType.number)),
        ]),
        const ArkaGap(12),
        ArkaSegmented<String>(
          items: const [ArkaSegment('own_funds', 'Own funds'), ArkaSegment('bank_loan', 'Bank loan')],
          selected: _payWay,
          onSelect: (p) => setState(() => _payWay = p),
        ),
        if (_payWay == 'bank_loan')
          const ArkaCaption("The customer's margin money is due before dispatch; the bank pays after installation, as Loan disbursement 1 and 2."),
        const ArkaLabel('Booking amount'),
        ArkaForm(children: [
          ArkaField(
            label: _payWay == 'own_funds' ? 'Booking amount, in ₹' : 'Booking amount, in ₹, if any',
            child: ArkaFieldText(controller: _amount, hint: 'What came today', keyboardType: TextInputType.number, onChanged: (_) => setState(() {})),
          ),
        ]),
        if (paid) ...[
          const ArkaGap(12),
          ArkaChips(children: [
            for (final e in LeadWords.tokenModes.entries) pickChip(e.value, on: _mode == e.key, onTap: () => setState(() => _mode = e.key)),
          ]),
          const ArkaGap(12),
          ArkaGroup(children: [
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.camera, color: _receiptPath == null ? ArkaTileColor.softGold : ArkaTileColor.softGreen),
              title: _receiptPath == null ? 'Receipt photo' : 'Receipt photo added',
              subtitle: _receiptPath == null ? 'The receipt the customer got, in one photo' : 'It goes on the job as the booking receipt',
              trailing: ArkaButton(
                _uploading ? 'Uploading' : (_receiptPath == null ? (canTakePhoto ? 'Take it' : 'Choose a file') : 'Again'),
                kind: _receiptPath == null ? ArkaButtonKind.filled : ArkaButtonKind.tint,
                small: true,
                onPressed: _uploading ? null : _takeReceipt,
              ),
            ),
          ]),
        ],
        const ArkaLabel('The job'),
        ArkaSegmented<String>(
          items: const [ArkaSegment('residential', 'Residential'), ArkaSegment('commercial', 'Commercial')],
          selected: _segment,
          onSelect: (s) => setState(() => _segment = s),
        ),
        if (_segment == 'residential') ...[
          const ArkaGap(10),
          ArkaSegmented<String>(
            items: const [ArkaSegment('standard', 'Standard'), ArkaSegment('give_it_up', 'Give It Up')],
            selected: _variant,
            onSelect: (s) => setState(() => _variant = s),
          ),
        ],
        const ArkaGap(12),
        const ArkaGroup(children: [
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.jobs),
            title: 'The job is made in Booking',
            subtitle: 'Job number, the customer page, the Booking tasks, the documents checklist and the payment plan',
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.softGray),
            title: "The lead's calls and quote task stop",
            subtitle: 'Booked visits stay. A load enhancement or name correction joins the job as its own step.',
          ),
        ]),
        if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: ArkaButton(_busy ? 'Making the job' : 'Make the job', block: true, onPressed: _busy ? null : _save),
        ),
      ],
    );
  }
}

/// Nurture until a date (lead_mark_later): no calls until then; one call is due that day at 11 am for
/// whoever has the lead.
class LaterSheet extends ConsumerStatefulWidget {
  const LaterSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<LaterSheet> createState() => _LaterSheetState();
}

class _LaterSheetState extends ConsumerState<LaterSheet> {
  final _reason = TextEditingController();
  DateTime? _until;
  String? _pick;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = OfficeTime.today();
    final day = await pickDay(context, initial: _until ?? DateTime(today.year, today.month, today.day + 7), first: DateTime(today.year, today.month, today.day + 1));
    if (day == null || !mounted) return;
    setState(() {
      _until = day;
      _pick = 'picked';
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_until == null) {
      setState(() => _error = 'Pick the day to call again.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final reason = _reason.text.trim();
      await repo.markLater(widget.page.lead.id, _until!, reason: reason.isEmpty ? null : reason);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text('Nurture until ${OfficeTime.date(_until!)}.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = OfficeTime.today();
    const picks = {'week': ('In a week', 7), 'fortnight': ('In 2 weeks', 14), 'month': ('In a month', 30), 'quarter': ('In 3 months', 90)};
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 2),
                child: Text('Nurture until a date', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(widget.page.lead.name, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
              const SectionLabel('Call again on'),
              ChipWrap(children: [
                for (final e in picks.entries)
                  ArkaChip(
                    label: e.value.$1,
                    selected: _pick == e.key,
                    onTap: () => setState(() {
                      _pick = e.key;
                      _until = DateTime(today.year, today.month, today.day + e.value.$2);
                    }),
                  ),
                ArkaChip(label: 'Pick a date', selected: _pick == 'picked', onTap: _pickDay),
              ]),
              if (_until != null) ...[
                const SizedBox(height: 10),
                PickedField(icon: Icons.event_outlined, text: OfficeTime.date(_until!), onTap: _pickDay),
              ],
              const SectionLabel('Why, in their words'),
              FormBox(controller: _reason, hint: 'After Diwali, will talk to the family', lines: 2),
              const Caption('No calls until then. One call is due that day at 11 am, for whoever has the lead. A call, a visit or a quote before then brings it back.'),
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: _until == null ? 'Nurture' : 'Nurture until ${OfficeTime.date(_until!)}', busy: _busy, onPressed: _save),
      ]),
    );
  }
}

/// Lost, or Disqualified, with the reason (lead_mark_lost, p_not_a_fit for Disqualified): open tasks,
/// visits and checks are cancelled and sent quotes become Lost.
class LostSheet extends ConsumerStatefulWidget {
  const LostSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<LostSheet> createState() => _LostSheetState();
}

class _LostSheetState extends ConsumerState<LostSheet> {
  bool _notAFit = false;
  String? _reason;
  final _typed = TextEditingController();
  final _note = TextEditingController();
  final _competitor = TextEditingController();
  final _price = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_typed, _note, _competitor, _price]) {
      c.dispose();
    }
    super.dispose();
  }

  String? get _reasonText {
    if (_reason == '_typed') {
      final t = _typed.text.trim();
      return t.isEmpty ? null : t;
    }
    return _reason;
  }

  Future<void> _save() async {
    if (_busy) return;
    final reason = _reasonText;
    if (reason == null) {
      setState(() => _error = 'Pick the reason, or type it in.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final note = _note.text.trim();
      final competitor = _competitor.text.trim();
      await repo.markLost(
        widget.page.lead.id,
        reason,
        note: note.isEmpty ? null : note,
        competitor: competitor.isEmpty || _notAFit ? null : competitor,
        competitorPrice: _notAFit ? null : numberFrom(_price.text),
        notAFit: _notAFit,
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(_notAFit ? 'Marked Disqualified.' : 'Marked Lost.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reasons = _notAFit ? LeadWords.notAFitReasons : LeadWords.lostReasons;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
                child: Text(_notAFit ? 'Disqualified, with the reason' : 'Lost, with a reason', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(widget.page.lead.name, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
              OneOf<bool>(
                options: const {false: 'Lost', true: 'Disqualified'},
                value: _notAFit,
                onChanged: (v) => setState(() {
                  _notAFit = v ?? false;
                  _reason = null;
                }),
              ),
              const SectionLabel('Reason'),
              OneOf<String>(
                options: {for (final r in reasons) r: r, '_typed': 'Type it in'},
                value: _reason,
                onChanged: (v) => setState(() => _reason = v),
              ),
              if (_reason == '_typed') ...[
                const SizedBox(height: 10),
                FormBox(controller: _typed, hint: 'The reason', autofocus: true),
              ],
              if (!_notAFit) ...[
                const SectionLabel('Competitor, if known'),
                Row(children: [
                  Expanded(flex: 3, child: FormBox(controller: _competitor, label: 'Who')),
                  Expanded(flex: 2, child: FormBox(controller: _price, label: 'Their price', keyboard: TextInputType.number, suffix: '₹')),
                ]),
              ],
              const SectionLabel('Note'),
              FormBox(controller: _note, hint: 'Anything else, in your words', lines: 2),
              Caption(_notAFit
                  ? 'Disqualified sets the lead score to 0 with a grey tag. Open tasks, visits and checks are cancelled.'
                  : 'Open tasks, visits and checks are cancelled; sent quotes are marked Lost.'),
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: _notAFit ? 'Mark Disqualified' : 'Mark Lost', busy: _busy, onPressed: _save),
      ]),
    );
  }
}
