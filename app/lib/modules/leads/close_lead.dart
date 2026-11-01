import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Token received, make the job (lead_mark_won): the price, how they pay, the token with its mode and
/// receipt, the bank amount on a loan. The database makes the customer, the job and everything on it.
/// Returns the job, so the lead page can offer to open it.
class WonPage extends ConsumerStatefulWidget {
  const WonPage({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<WonPage> createState() => _WonPageState();
}

class _WonPageState extends ConsumerState<WonPage> {
  final _price = TextEditingController();
  final _token = TextEditingController();
  final _bank = TextEditingController();
  final _receipt = TextEditingController();
  late String _payWay;
  String _tokenMode = 'upi';
  String? _quoteId;
  String _segment = 'residential';
  String _variant = 'standard';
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
    final price = q.price;
    if (price != null) _price.text = plainNumber(price - q.discount);
  }

  @override
  void dispose() {
    for (final c in [_price, _token, _bank, _receipt]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final price = numberFrom(_price.text);
    final token = numberFrom(_token.text);
    final bank = numberFrom(_bank.text);
    final receipt = _receipt.text.trim();
    String? problem;
    if (price == null || price <= 0) {
      problem = 'Enter the agreed price.';
    } else if (_payWay == 'own_funds' && (token == null || token <= 0)) {
      problem = 'Own funds need the token amount.';
    } else if ((token ?? 0) > 0 && receipt.isEmpty) {
      problem = 'A token needs its receipt.';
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
      final hasToken = (token ?? 0) > 0;
      final job = await repo.markWon(
        widget.page.lead.id,
        price: price!,
        payWay: _payWay,
        token: hasToken ? token : null,
        tokenMode: hasToken ? _tokenMode : null,
        receipt: hasToken ? receipt : null,
        bankAmount: _payWay == 'bank_loan' ? bank : null,
        quote: _quoteId,
        segment: _segment,
        variant: _segment == 'commercial' ? 'standard' : _variant,
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(job);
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
    return Scaffold(
      appBar: AppBar(title: const Text('Token received')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(lead.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text('Make the job: the price, how they pay and the token.', style: TextStyle(fontSize: 14, color: ArkaColors.ink2)),
            ),
            if (quotes.isNotEmpty) ...[
              const SectionLabel('From the quote'),
              ChipWrap(children: [
                for (final q in quotes)
                  ArkaChip(
                    label: '${q.label}${q.price != null ? ', ${rupees(q.price)}' : ''}',
                    selected: _quoteId == q.id,
                    onTap: () => setState(() => _useQuote(q)),
                  ),
                ArkaChip(label: 'No quote', selected: _quoteId == null, onTap: () => setState(() => _quoteId = null)),
              ]),
              const Caption('The quote picked becomes Booked. Its price, less its discount, fills the price below.'),
            ],
            const SectionLabel('Price'),
            FormBox(controller: _price, label: 'Agreed price', keyboard: TextInputType.number, suffix: '₹'),
            const SectionLabel('How they pay'),
            OneOf<String>(
              options: const {'own_funds': 'Own funds', 'bank_loan': 'Bank loan'},
              value: _payWay,
              onChanged: (v) => setState(() => _payWay = v ?? _payWay),
            ),
            if (_payWay == 'bank_loan') ...[
              const SizedBox(height: 12),
              FormBox(controller: _bank, label: 'What the bank pays', keyboard: TextInputType.number, suffix: '₹'),
              const Caption('The customer pays the rest before dispatch; the bank pays in two parts after installation.'),
            ],
            const SectionLabel('Token'),
            FormBox(
              controller: _token,
              label: _payWay == 'own_funds' ? 'Token amount' : 'Token amount, if any',
              keyboard: TextInputType.number,
              suffix: '₹',
              onChanged: (_) => setState(() {}),
            ),
            if ((numberFrom(_token.text) ?? 0) > 0) ...[
              OneOf<String>(options: LeadWords.tokenModes, value: _tokenMode, onChanged: (v) => setState(() => _tokenMode = v ?? _tokenMode)),
              const SizedBox(height: 12),
              FormBox(controller: _receipt, label: 'Receipt number'),
              const Caption('The receipt photo uploads to Drive in a later sprint. Until then, type the receipt number.'),
            ],
            const SectionLabel('The job'),
            OneOf<String>(
              options: const {'residential': 'Residential', 'commercial': 'Commercial'},
              value: _segment,
              onChanged: (v) => setState(() => _segment = v ?? _segment),
            ),
            if (_segment == 'residential') ...[
              const SizedBox(height: 10),
              OneOf<String>(
                options: const {'standard': 'Standard', 'give_it_up': 'Give It Up'},
                value: _variant,
                onChanged: (v) => setState(() => _variant = v ?? _variant),
              ),
            ],
            const SizedBox(height: 12),
            const Group(children: [
              Cell(
                icon: Icons.work_outline,
                title: 'The job is made in Booking',
                subtitle: 'Job number, the customer page link, the Booking tasks, the documents checklist and the payment plan',
              ),
              Cell(
                icon: Icons.phone_disabled,
                tile: ArkaColors.waitBg,
                iconColor: ArkaColors.wait,
                title: "The lead's calls and quote task stop",
                subtitle: 'Booked visits stay. Documents are collected now, in scan mode.',
              ),
            ]),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(label: 'Make the job', busy: _busy, onPressed: _save),
    );
  }
}

/// Later, until a date (lead_mark_later): no calls until then; one call is due that day at 11 am for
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
      setState(() => _error = 'Pick the date to call again.');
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
      messenger.showSnackBar(SnackBar(content: Text('Later until ${OfficeTime.date(_until!)}.')));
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
                child: Text('Later, until a date', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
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
        ActionBar(label: _until == null ? 'Later' : 'Later until ${OfficeTime.date(_until!)}', busy: _busy, onPressed: _save),
      ]),
    );
  }
}

/// Lost, or Not a fit, with the reason (lead_mark_lost): open tasks, visits and checks are cancelled and
/// sent quotes become Lost.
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
      messenger.showSnackBar(SnackBar(content: Text(_notAFit ? 'Marked Not a fit.' : 'Marked Lost.')));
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
                child: Text(_notAFit ? 'Not a fit, with the reason' : 'Lost, with a reason',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(widget.page.lead.name, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
              OneOf<bool>(
                options: const {false: 'Lost', true: 'Not a fit'},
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
                  ? 'Not a fit shows 0 dots and a grey tag. Open tasks, visits and checks are cancelled.'
                  : 'Open tasks, visits and checks are cancelled; sent quotes are marked Lost.'),
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: _notAFit ? 'Mark Not a fit' : 'Mark Lost', busy: _busy, onPressed: _save),
      ]),
    );
  }
}
