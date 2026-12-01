import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/data/offline.dart';
import '../../core/ui/arka_ui.dart';
import '../leads/leads_models.dart';
import '../leads/leads_repository.dart';
import '../leads/leads_time.dart' show OfficeTime;
import '../leads/requirement_page.dart';
import '../people/people_repository.dart' show myRightsProvider;
import 'quote_engine.dart';
import 'quote_finish_sheet.dart';
import 'quote_models.dart';
import 'quote_picker.dart';
import 'quote_repository.dart';
import 'quote_rules.dart';
import 'quote_send.dart';
import 'quote_widgets.dart';
import 'quote_words.dart';

/// Making a quote (solution section 20; request R53): one screen in two halves. Half 1, what he wants: the customer
/// from the lead, size and type (off-grid being built), a kit, the system as the PDF's own table (a tap on a row
/// opens the picker), More details. Half 2, the price and terms. The check line names what is left; the draft saves
/// itself as he goes. Preview shows the PDF; Finish later hands it to himself or to the office with a due time.
///
/// Opened for an option ([lineId]), a new option started from another ([copyOf], with [start]: size, hybrid, make,
/// kit or empty), or the first option of a lead. [how] is how the requirement was got (visit, call, whatsapp,
/// office). [embedded]: the PC's builder column, with no bar of its own; [onDraft] tells the PC's live PDF.
class QuoteScreen extends ConsumerStatefulWidget {
  const QuoteScreen({
    super.key,
    required this.leadId,
    this.lineId,
    this.copyOf,
    this.start,
    this.how = 'office',
    this.embedded = false,
    this.onDraft,
    this.onLine,
  });

  final String leadId;
  final String? lineId;
  final String? copyOf;
  final String? start;
  final String how;
  final bool embedded;
  final ValueChanged<QuoteDraft>? onDraft;
  final ValueChanged<String>? onLine;

  @override
  ConsumerState<QuoteScreen> createState() => _QuoteScreenState();
}

class _QuoteScreenState extends ConsumerState<QuoteScreen> {
  QuoteDraft? _d;
  QuoteDraft? _kitBase;
  Timer? _timer;
  bool _saving = false;
  bool _again = false;
  bool _offline = false;
  DateTime? _savedAt;
  String? _error;
  bool _more = false;
  final _price = TextEditingController();
  final _asked = TextEditingController();
  final _notes = TextEditingController();
  final _scroll = ScrollController();
  final _priceKey = GlobalKey();

  // read once: the last save can run while the screen closes, when ref is no longer safe to use
  late final QuoteRepository _repo;
  late final OfflineCache _cache;
  late final DateTime Function() _clock;

  /// A draft kept on this phone when the network was off, put back when the screen opens again.
  Map<String, dynamic>? _kept;
  DateTime? _keptAt;
  bool _keptRead = false;
  bool _keptDirty = false;

  String get _keptKey => 'quote_draft:${widget.leadId}:${widget.lineId ?? 'new'}';

  @override
  void initState() {
    super.initState();
    _repo = ref.read(quoteRepositoryProvider);
    _cache = ref.read(offlineCacheProvider);
    _clock = ref.read(clockProvider);
    unawaited(_readKept());
  }

  Future<void> _readKept() async {
    try {
      final k = await _cache.get(_keptKey);
      if (k != null && k.data is Map) {
        _kept = Map<String, dynamic>.from(k.data as Map);
        _keptAt = k.at;
      }
    } catch (_) {
      // nothing kept
    }
    if (mounted) setState(() => _keptRead = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_d != null && _timer != null) unawaited(_saveNow());
    _price.dispose();
    _asked.dispose();
    _notes.dispose();
    _scroll.dispose();
    super.dispose();
  }

  LeadRow? _lead(LeadPage page) => page.lead;

  /// The first draft: the option as saved, a copy of another with one thing different, or a new one from the lead.
  QuoteDraft _startDraft(LeadPage page, ProductList list, QuoteSettings settings) {
    final lead = page.lead;
    RequirementLine? line;
    for (final l in page.lines) {
      if (l.id == (widget.lineId ?? widget.copyOf)) line = l;
    }
    QuoteDraft d;
    if (line != null) {
      d = QuoteDraft.fromLine(line.raw);
      if (widget.lineId == null) {
        // a new option from another: the same parts, no price, no letter yet
        d
          ..lineId = null
          ..letter = null
          ..price = null
          ..discount = null
          ..version = 0;
        if (widget.start == 'hybrid') {
          d.systemType = 'hybrid';
          d.parts.remove('inverter');
        }
      }
    } else {
      d = QuoteDraft(systemType: lead.systemType == 'hybrid' ? 'hybrid' : 'on_grid', systemKw: lead.sizeWantedKw ?? lead.suggestedKw, payWay: lead.payWay == 'bank_loan' ? 'bank_loan' : null);
      d.terms['segment'] = segmentFor(lead);
      if (widget.start == 'empty') {
        d.systemKw = null;
      } else {
        d.systemKw ??= _suggest(lead, list, d.systemType, settings);
        final kits = d.systemKw == null ? const <QuoteKit>[] : list.kitsFor(d.systemType, d.systemKw!, phase: lead.phase);
        if (kits.isNotEmpty) applyKit(d, kits.first, list, phase: lead.phase, settings: settings);
      }
    }
    // the draft kept on this phone while the network was off, unless the option changed since: put back and saved
    final kept = _kept, keptAt = _keptAt, changedAt = line?.updatedAt;
    if (kept != null && (widget.lineId == null || changedAt == null || (keptAt != null && keptAt.isAfter(changedAt)))) {
      d = QuoteDraft.fromLine({...?line?.raw, ...kept, 'id': d.lineId, 'letter': d.letter, 'name': d.name, 'version': d.version});
      _keptDirty = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_saveNow());
      });
    }
    if (d.systemType == 'off_grid') d.systemType = 'on_grid';
    fillAuto(d, list, phase: lead.phase, settings: settings);
    d.pdfKind ??= null;
    _price.text = d.price == null ? '' : indian(d.price!);
    _asked.text = d.asked ?? '';
    _notes.text = d.notes ?? '';
    _kitBase = _kitDraft(d, list, lead.phase, settings);
    return d;
  }

  /// The kit's own parts, to mark the rows that differ from it (Changed).
  QuoteDraft? _kitDraft(QuoteDraft d, ProductList list, String? phase, QuoteSettings settings) {
    final kit = list.kits.where((k) => k.id == d.kitId).firstOrNull;
    if (kit == null) return null;
    final base = QuoteDraft();
    applyKit(base, kit, list, phase: phase, settings: settings);
    return base;
  }

  double? _suggest(LeadRow lead, ProductList list, String type, QuoteSettings settings) {
    final units = (lead.monthlyUnits ?? 0) > 0
        ? lead.monthlyUnits!.toDouble()
        : ((lead.monthlyBill ?? 0) > 0 ? QuoteEngine.unitsFromBill(lead.monthlyBill!.toDouble(), lead.sanctionedKw ?? 3) : 0.0);
    final sizes = {...list.kitSizes(type), 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0}.toList();
    return QuoteEngine.suggestSize(units, sizes, perKwpYear: settings.perKwpYear);
  }

  void _changed() {
    widget.onDraft?.call(_d!);
    setState(() {});
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), () => unawaited(_saveNow()));
  }

  Future<void> _saveNow() async {
    final d = _d;
    if (d == null) return;
    if (_saving) {
      _again = true;
      return;
    }
    _saving = true;
    _timer = null;
    try {
      final line = await _repo.saveOption(widget.leadId, d.toSave(), line: d.lineId, how: widget.how, copyOf: d.lineId == null ? widget.copyOf : null);
      final first = d.lineId == null;
      d
        ..lineId = line.id
        ..letter = line.text('letter')
        ..version = line.version
        ..name = line.name;
      if (first && mounted) widget.onLine?.call(line.id);
      _offline = false;
      _error = null;
      _savedAt = _clock();
      if (_keptDirty) {
        _keptDirty = false;
        unawaited(_cache.put(_keptKey, null));
      }
    } catch (e) {
      if (isOfflineError(e)) {
        // kept on this phone, and tried again while the screen is open; put back when it opens again
        _offline = true;
        _keptDirty = true;
        unawaited(_cache.put(_keptKey, d.toSave()));
        if (mounted) _timer = Timer(const Duration(seconds: 20), () => unawaited(_saveNow()));
      } else {
        _error = QuoteRepository.explain(e);
      }
    } finally {
      _saving = false;
      if (mounted) setState(() {});
      if (_again) {
        _again = false;
        unawaited(_saveNow());
      }
    }
  }

  // ------------------------------------------------------------------ the changes
  void _setType(String type, ProductList list, LeadRow lead, QuoteSettings settings) {
    final d = _d!;
    if (type == d.systemType) return;
    d.systemType = type;
    d.kitId = null;
    d.parts.remove('inverter');
    fillAuto(d, list, phase: lead.phase, settings: settings);
    _kitBase = null;
    _changed();
  }

  void _setSize(double kw, ProductList list, LeadRow lead, QuoteSettings settings) {
    final d = _d!;
    d.systemKw = kw;
    final kits = list.kitsFor(d.systemType, kw, phase: lead.phase);
    final kit = kits.where((k) => k.id == d.kitId).firstOrNull;
    if (kit == null && kits.isNotEmpty && d.kitId != null) {
      applyKit(d, kits.first, list, phase: lead.phase, settings: settings);
    } else {
      fillAuto(d, list, phase: lead.phase, settings: settings);
    }
    _kitBase = _kitDraft(d, list, lead.phase, settings);
    _changed();
  }

  void _useKit(QuoteKit k, ProductList list, LeadRow lead, QuoteSettings settings) {
    applyKit(_d!, k, list, phase: lead.phase, settings: settings);
    _kitBase = _kitDraft(_d!, list, lead.phase, settings);
    _changed();
  }

  Future<void> _tapPart(String key, ProductList list, LeadRow lead, QuoteSettings settings, bool canAdd) async {
    final d = _d!;
    Map<String, dynamic>? got;
    if (key == 'cable' || key == 'box') {
      got = await pickMakes(context, part: key, draft: d, list: list);
    } else if (key == 'earthing') {
      got = await pickEarthing(context, draft: d, list: list);
    } else {
      got = await pickPart(context, part: key, draft: d, list: list, phase: lead.phase, customer: lead.name.split(' ').first, canAdd: canAdd);
    }
    if (got == null || !mounted) return;
    d.parts[key] = got;
    if (key == 'cable' && got['sqmm_auto'] == null) got['sqmm_auto'] = true;
    final left = d.leftOut..remove(key);
    d.parts['left_out'] = left;
    fillAuto(d, list, phase: lead.phase, settings: settings);
    _changed();
  }

  Future<void> _holdPart(String key) async {
    final d = _d!;
    final out = d.leftOut.contains(key);
    final yes = await showQuoteSheet<bool>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead(partName(key), line: out ? 'The customer brings it himself. Put it back on the quote?' : 'Does the customer bring this himself?'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: ArkaButton(out ? 'Put it back on the quote' : 'Leave it out: by the customer', block: true, onPressed: () => Navigator.pop(ctx, true)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(ctx, false)),
        ),
      ]),
    );
    if (yes != true || !mounted) return;
    final left = d.leftOut;
    out ? left.remove(key) : left.add(key);
    d.parts['left_out'] = left;
    _changed();
  }

  Future<void> _addLine(ProductList list, LeadRow lead, bool canAdd) async {
    final got = await pickPart(context, part: 'extras', draft: _d!, list: list, phase: lead.phase, canAdd: canAdd);
    if (got == null || !mounted) return;
    _d!.parts['extras'] = [..._d!.extras, got];
    _changed();
  }

  Future<void> _tapExtra(int i) async {
    final d = _d!;
    final items = d.extras;
    final e = items[i];
    var count = ((e['count'] as num?) ?? 1).toInt();
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => ArkaSheet(children: [
          SheetHead((e['typed'] == true ? e['text'] : e['label'])?.toString() ?? 'Extra', line: 'Something more on this quote'),
          ArkaGroup(inset: ArkaInset.none, children: [
            ArkaCell(title: 'How many', trailing: CountStepper(value: count, onChanged: (v) => set(() => count = v))),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: ArkaButton('Keep it', block: true, onPressed: () => Navigator.pop(ctx, 'keep'))),
          Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0), child: ArkaButton('Take it off the quote', kind: ArkaButtonKind.red, block: true, onPressed: () => Navigator.pop(ctx, 'remove'))),
        ]),
      ),
    );
    if (r == null || !mounted) return;
    if (r == 'remove') {
      items.removeAt(i);
    } else {
      items[i] = {...e, 'count': count};
    }
    d.parts['extras'] = items;
    _changed();
  }

  Future<void> _otherSize(ProductList list, LeadRow lead, QuoteSettings settings) async {
    final c = TextEditingController(text: _d!.systemKw == null ? '' : kwText(_d!.systemKw!));
    final kw = await showQuoteSheet<double>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        const SheetHead('The size', line: 'In kW, such as 7 or 3.6'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaInput(hint: 'kW', controller: c, autofocus: true, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaButton('Use this size', block: true, onPressed: () {
            final v = double.tryParse(c.text.trim());
            if (v != null && v > 0 && v <= 500) Navigator.pop(ctx, v);
          }),
        ),
      ]),
    );
    c.dispose();
    if (kw != null && mounted) _setSize(kw, list, lead, settings);
  }

  Future<void> _allKits(ProductList list, LeadRow lead, QuoteSettings settings) async {
    final kits = [for (final k in list.kits) if (!k.retired && k.systemType == _d!.systemType) k];
    final k = await showQuoteSheet<QuoteKit>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead('Kits, ${systemTypeLower(_d!.systemType)}', line: 'One tap fills every part'),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final k in kits) ArkaCell(dense: true, title: k.name, subtitle: k.phase == null ? null : phaseWord(k.phase), onTap: () => Navigator.pop(ctx, k)),
        ]),
      ]),
    );
    if (k != null && mounted) _useKit(k, list, lead, settings);
  }

  Future<void> _numberSheet(String title, String line, double? now, ValueChanged<double?> done) async {
    final c = TextEditingController(text: now == null || now == 0 ? '' : indian(now));
    final v = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead(title, line: line),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaInput(hint: 'Rupees', controller: c, autofocus: true, keyboardType: TextInputType.number),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: ArkaButton('Done', block: true, onPressed: () => Navigator.pop(ctx, c.text))),
      ]),
    );
    c.dispose();
    if (v == null || !mounted) return;
    final n = double.tryParse(v.replaceAll(RegExp(r'[^0-9.]'), ''));
    done(n);
    _changed();
  }

  Future<void> _subsidySheet(QuoteFigures f) async {
    final d = _d!;
    final mode = (d.terms['subsidy'] as String?) ?? 'auto';
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        const SheetHead('Subsidy to his bank', line: 'PM Surya Ghar and Uttar Pradesh, paid after the net meter'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: 'Auto', subtitle: 'By the size, as Settings has it', trailing: mode == 'auto' ? const Icon(ArkaIcons.check, color: ArkaColors.tint) : null, onTap: () => Navigator.pop(ctx, 'auto')),
          ArkaCell(title: 'No subsidy', subtitle: 'Non-DCR panels, or not a home', trailing: mode == 'none' ? const Icon(ArkaIcons.check, color: ArkaColors.tint) : null, onTap: () => Navigator.pop(ctx, 'none')),
          ArkaCell(title: 'Type the amounts', subtitle: 'Central and state', trailing: mode == 'custom' ? const Icon(ArkaIcons.check, color: ArkaColors.tint) : null, onTap: () => Navigator.pop(ctx, 'custom')),
        ]),
      ]),
    );
    if (r == null || !mounted) return;
    d.terms['subsidy'] = r;
    if (r == 'custom') {
      await _numberSheet('Central subsidy', 'PM Surya Ghar', (d.terms['central'] as num?)?.toDouble() ?? f.central.toDouble(), (v) => d.terms['central'] = v?.round() ?? 0);
      if (!mounted) return;
      await _numberSheet('State subsidy', 'Uttar Pradesh', (d.terms['state'] as num?)?.toDouble() ?? f.state.toDouble(), (v) => d.terms['state'] = v?.round() ?? 0);
    }
    _changed();
  }

  Future<void> _paySheet() async {
    final d = _d!;
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        const SheetHead('How he pays', line: 'The payment steps on the PDF follow it'),
        ArkaGroup(inset: ArkaInset.none, children: [
          ArkaCell(title: 'Own funds', subtitle: 'At booking, before dispatch, after installation', trailing: d.payWay != 'bank_loan' ? const Icon(ArkaIcons.check, color: ArkaColors.tint) : null, onTap: () => Navigator.pop(ctx, 'own_funds')),
          ArkaCell(title: 'A bank loan', subtitle: 'The bank\'s share, then his own', trailing: d.payWay == 'bank_loan' ? const Icon(ArkaIcons.check, color: ArkaColors.tint) : null, onTap: () => Navigator.pop(ctx, 'bank_loan')),
        ]),
      ]),
    );
    if (r == null || !mounted) return;
    d.payWay = r;
    _changed();
  }

  Future<void> _warrantySheet() async {
    final d = _d!;
    final w = Map<String, dynamic>.from(d.terms['warranty'] is Map ? d.terms['warranty'] as Map : const {});
    final rows = <(String, String, bool)>[
      ('panel_power', 'Panels, on power', true),
      ('panel', 'Panels, the product', false),
      ('inverter', 'Inverter', false),
      ('structure', 'Structure', false),
      if (d.isHybrid) ('battery', 'Battery', false),
    ];
    int yearsOf((String, String, bool) r) {
      final key = r.$1;
      if (w[key] is num) return (w[key] as num).toInt();
      final part = key == 'panel_power' ? 'panel' : key;
      return (warrantyYears(d, part, power: r.$3) ?? 0).round();
    }

    final done = await showQuoteSheet<bool>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => ArkaSheet(children: [
          const SheetHead('Warranty years', line: 'From the product list; change them for this quote only'),
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final r in rows)
              ArkaCell(title: r.$2, subtitle: '${yearsOf(r)} years', trailing: CountStepper(value: yearsOf(r), min: 0, max: 40, onChanged: (v) => set(() => w[r.$1] = v))),
          ]),
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 0), child: ArkaButton('Done', block: true, onPressed: () => Navigator.pop(ctx, true))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: ArkaButton('As in the product list', kind: ArkaButtonKind.white, block: true, onPressed: () {
              w.clear();
              Navigator.pop(ctx, true);
            }),
          ),
        ]),
      ),
    );
    if (done != true || !mounted) return;
    if (w.isEmpty) {
      d.terms.remove('warranty');
    } else {
      d.terms['warranty'] = w;
    }
    _changed();
  }

  /// Whom the customer calls from the quote (note 118).
  Future<void> _contactSheet(LeadRow lead, StaffDirectory? staff, String officePhone) async {
    final d = _d!;
    final phones = await ref.read(staffPhonesProvider.future).catchError((_) => <String, String?>{});
    if (!mounted) return;
    final people = staff?.leadWorkers ?? const <StaffMember>[];
    final r = await pickContact(context, currentId: contactIdOf(d, lead), people: people, phones: phones, officePhone: officePhone);
    if (r == null || !mounted) return;
    d.terms['contact'] = r;
    _changed();
  }

  /// The PDF of this quote: Short or Full, the front page, the pages (notes 111, 114 and 126). What is as in the
  /// settings is not kept in the quote, so a change in the settings reaches it.
  Future<void> _pdfSheet(QuoteSettings settings) async {
    final d = _d!;
    final r = await pickPdf(context, draft: d, settings: settings);
    if (r == null || !mounted) return;
    d.pdfKind = r.kind == settings.pdf ? null : r.kind;
    if (r.front == settings.front) {
      d.terms.remove('front');
    } else {
      d.terms['front'] = r.front;
    }
    final own = {
      for (final e in r.pages.entries)
        if (e.value.join(',') != settings.pages(e.key).join(',')) e.key: e.value,
    };
    if (own.isEmpty) {
      d.terms.remove('pages');
    } else {
      d.terms['pages'] = own;
    }
    _changed();
  }

  Future<void> _preview(LeadPage page) async {
    await _saveNow();
    if (!mounted || _d?.lineId == null) return;
    final left = missing(_d!);
    if (left.isNotEmpty) {
      setState(() => _error = 'Still to fill before the PDF: ${left.map(missingWord).join(', ')}.');
      return;
    }
    final words = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => QuoteSendPage(leadId: widget.leadId, lineId: _d!.lineId!)));
    if (words != null && mounted) Navigator.of(context).pop(words);
  }

  Future<void> _finishLater(LeadPage page) async {
    await _saveNow();
    if (!mounted || _d?.lineId == null) return;
    final words = await showFinishLater(context, lead: page.lead, lineId: _d!.lineId!, left: missing(_d!));
    if (words != null && mounted) Navigator.of(context).pop(words);
  }

  // ------------------------------------------------------------------ the screen
  @override
  Widget build(BuildContext context) {
    final pageA = ref.watch(leadPageProvider(widget.leadId));
    final listA = ref.watch(productListProvider);
    final setA = ref.watch(quoteSettingsProvider);
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final page = pageA.valueOrNull, list = listA.valueOrNull, settings = setA.valueOrNull;
    if (page == null || list == null || settings == null) {
      final err = pageA.error ?? listA.error ?? setA.error;
      final body = Center(child: Padding(padding: const EdgeInsets.all(40), child: err != null ? Text(LeadsRepository.explain(err), style: ArkaType.sub) : const CircularProgressIndicator()));
      return widget.embedded ? body : ArkaPage(navBar: const ArkaNavBar(back: 'Quotes', title: 'Quote'), children: [body]);
    }
    final lead = _lead(page)!;
    if (_d == null && !_keptRead) {
      // a moment, while the draft kept on this phone (if any) is read
      const wait = Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
      return widget.embedded ? wait : ArkaPage(navBar: const ArkaNavBar(back: 'Quotes', title: 'Quote'), children: const [wait]);
    }
    if (_d == null && widget.lineId != null && !page.lines.any((l) => l.id == widget.lineId)) {
      // never a new option in its place: that would make a second one
      final gone = Center(child: Padding(padding: const EdgeInsets.all(40), child: Text('This option is not in the quote file any more.', style: ArkaType.sub)));
      return widget.embedded ? gone : ArkaPage(navBar: const ArkaNavBar(back: 'Quotes', title: 'Quote'), children: [gone]);
    }
    if (_d == null) {
      final d0 = _d = _startDraft(page, list, settings);
      // the PC's live PDF hears of the first draft after this frame (a parent cannot change while this builds)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDraft?.call(d0);
      });
      if (widget.lineId == null && (widget.copyOf != null || widget.start != null)) {
        WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_saveNow()));
      }
      if (widget.start == 'make') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_tapPart('panel', list, lead, settings, rights.contains('products.edit')));
        });
      }
    }
    final d = _d!;
    final canAdd = rights.contains('products.edit');
    final now = ref.watch(clockProvider)();
    final f = figuresOf(d, monthlyUnits: lead.monthlyUnits?.toDouble(), monthlyBill: lead.monthlyBill?.toDouble(), sanctionedKw: lead.sanctionedKw, settings: settings);
    final left = missing(d);
    final ready = left.isEmpty;
    final number = d.letter == null && d.lineId == null && lead.quoteFileNo == null ? 'Draft' : quoteShort(lead.quoteFileNo, d.letter);
    final saved = _offline
        ? 'Kept on this phone'
        : _saving
            ? 'Saving'
            : _savedAt != null
                ? 'saved ${OfficeTime.clock(OfficeTime.wall(_savedAt!))}'
                : 'The draft saves itself';
    final sizes = {...list.kitSizes(d.systemType, phase: lead.phase), if (d.systemKw != null) d.systemKw!}.toList()..sort();
    final suggest = _suggest(lead, list, d.systemType, settings);
    final kits = d.systemKw == null ? const <QuoteKit>[] : list.kitsFor(d.systemType, d.systemKw!, phase: lead.phase);
    final allKits = list.kits.where((k) => !k.retired && k.systemType == d.systemType).length;
    final first = lead.name.split(' ').first;
    final validUntil = OfficeTime.todayOf(now).add(Duration(days: ref.watch(quoteSalesBitsProvider).valueOrNull?.validDays ?? 15));
    final payWords = d.payWay == 'bank_loan' ? '${settings.loan[0]}% bank · ${settings.loan[1]}% own' : settings.payments.map((p) => '$p%').join(' · ');
    final warrantyChanged = d.terms['warranty'] is Map && (d.terms['warranty'] as Map).isNotEmpty;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final company = ref.watch(quoteSalesBitsProvider).valueOrNull?.company;
    final officePhone = (company?.phone ?? '').split(RegExp(r'[,/;]')).map((x) => x.trim()).firstWhere((x) => x.isNotEmpty, orElse: () => '');
    final contactId = contactIdOf(d, lead);
    final contactWords = contactId == null ? 'Office' : staff?.nameOf(contactId, nobody: 'Office').split(' ').first ?? 'Office';
    final pdfKind = d.pdfKind ?? settings.pdf;
    final pdfPages = pagesOf(d, settings, pdfKind);
    // short words, so the row never runs out of room: the page count when pages are left out, else the front page
    final pdfWords = '${pdfKindWord(pdfKind)} · ${pdfPages.length != (quotePageOrder[pdfKind]?.length ?? 0) ? pagesWord(pdfPages.length) : pdfKind == 'short' ? frontWord(frontOf(d, settings)).toLowerCase() : pagesWord(pdfPages.length)}';

    Widget partRow(String key) {
      final (line, detail) = partLines(d, key, phase: lead.phase);
      final p = d.part(key);
      final base = _kitBase?.part(key);
      final out = d.leftOut.contains(key);
      final marks = <Widget>[
        if (p?['typed'] == true) const QuoteMark('Not in our list', kind: QuoteMarkKind.gold),
        if (!out && p?['typed'] != true && ((key == 'inverter' && p?['auto'] == true) || (key == 'cable' && p?['sqmm_auto'] == true))) const QuoteMark('Auto'),
        if (!out && base != null && p != null && p['typed'] != true && base['product_id'] != null && base['product_id'] != p['product_id'])
          const QuoteMark('Changed', kind: QuoteMarkKind.green),
      ];
      return ArkaTap(
        onLongPress: () => _holdPart(key),
        child: QuotePartRow(
          picture: partPicture(key),
          part: partName(key),
          line: line,
          detail: detail,
          marks: marks,
          faded: out,
          onTap: () => _tapPart(key, list, lead, settings, canAdd),
        ),
      );
    }

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(optionName(d).trim().isEmpty ? 'New option' : optionName(d), style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
              Text('$number · ${d.lineId == null ? 'Draft, not saved yet' : 'Draft'} · $saved', style: ArkaType.sub),
            ]),
          ),
          // the PC's builder has no bar of its own: Save as kit, All details and Remove sit here
          if (widget.embedded) ArkaIconButton(icon: ArkaIcons.menu, onPressed: () => _menu(list, lead, canAdd)),
        ]),
      ),
      const ArkaLabel('For · from the lead'),
      ArkaGroup(inset: ArkaInset.avatar, children: [
        ArkaCell(
          leading: ArkaAvatar(lead.name),
          title: lead.name,
          subtitleWidget: Text(
            [
              [lead.area ?? lead.address, lead.discom].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
              [if (lead.sanctionedKw != null) '${kwText(lead.sanctionedKw!)} kW', if (lead.phase != null) phaseWord(lead.phase), if (lead.monthlyBill != null) 'bill ${inr(lead.monthlyBill!)} a month'].join(', '),
              d.payWay == 'bank_loan' ? 'A bank loan${lead.loanBank == null ? '' : ', ${lead.loanBank}'}' : 'Own funds, no loan',
            ].where((s) => s.isNotEmpty).join('\n'),
            style: ArkaType.sub,
          ),
        ),
      ]),
      const ArkaLabel('Size and type'),
      _TypeSegments(selected: d.systemType, onSelect: (t) => _setType(t, list, lead, settings)),
      const ArkaGap(8),
      // residential or commercial (note 117): a commercial site takes no subsidy
      ArkaSegmented<String>(
        items: [for (final g in const ['residential', 'commercial']) ArkaSegment(g, segmentWord(g))],
        selected: d.segment,
        margin: const EdgeInsets.symmetric(horizontal: 16),
        onSelect: (g) {
          d.terms['segment'] = g;
          _changed();
        },
      ),
      const ArkaGap(10),
      ArkaChips(children: [
        for (final s in sizes) ArkaChip('${kwText(s)} kW', state: s == d.systemKw ? ArkaChipState.on : ArkaChipState.plain, onTap: () => _setSize(s, list, lead, settings)),
        ArkaChip('Other', onTap: () => _otherSize(list, lead, settings)),
      ]),
      if (suggest != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(
            suggest == d.systemKw ? '✓ ${kwText(suggest)} kW fits $first\'s ${lead.monthlyBill != null ? '${inr(lead.monthlyBill!)} bill' : 'units'}' : 'For $first\'s bill Arka suggests ${kwText(suggest)} kW',
            style: ArkaType.caption.copyWith(color: suggest == d.systemKw ? ArkaColors.ok : ArkaColors.ink2, fontWeight: FontWeight.w600),
          ),
        ),
      ArkaLabel('Kit · one tap fills every part', action: allKits > 0 ? 'All $allKits' : null, onAction: () => _allKits(list, lead, settings)),
      if (kits.isEmpty)
        const ArkaCaption('No kit of this size and type yet: pick the parts below, or Save as kit from the menu.')
      else
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 10, runSpacing: 10, children: [
            for (final k in kits.take(4))
              SizedBox(
                width: (MediaQuery.sizeOf(context).width.clamp(320, widget.embedded ? 760 : 560) - 42) / 2,
                child: KitCard(title: _kitTitle(k, list), line: k.line, on: k.id == d.kitId, onTap: () => _useKit(k, list, lead, settings)),
              ),
          ]),
        ),
      ArkaLabel('The system', trailing: Text('As $first will read it', style: ArkaType.caption)),
      ArkaGroup(inset: ArkaInset.none, children: [
        for (final key in quotePartOrder)
          if (key != 'battery' || d.isHybrid) partRow(key),
        for (var i = 0; i < d.extras.length; i++)
          QuotePartRow(
            picture: 'dbbox',
            part: 'Extra',
            line: '${(d.extras[i]['count'] as num? ?? 1) > 1 ? '${d.extras[i]['count']} x ' : ''}${d.extras[i]['typed'] == true ? d.extras[i]['text'] : d.extras[i]['label']}',
            detail: d.extras[i]['typed'] == true ? 'Not in our list' : '',
            onTap: () => _tapExtra(i),
          ),
        ArkaCell(
          dense: true,
          leading: const ArkaPicture('plus', size: 24),
          title: 'Add a line',
          titleStyle: ArkaType.body.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
          onTap: () => _addLine(list, lead, canAdd),
        ),
      ]),
      const ArkaCaption('Hold a row when the customer brings that part himself.'),
      for (final w in warnings(d, sanctionedKw: lead.sanctionedKw)) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: w),
      ArkaGroup(inset: ArkaInset.none, children: [
        ArkaCell(
          dense: true,
          title: 'More details',
          subtitle: _more ? null : 'The roof, the roof design, what he asked, notes',
          trailing: Icon(_more ? ArkaIcons.chevronDown : ArkaIcons.chevron, size: 18, color: ArkaColors.chevron),
          onTap: () => setState(() => _more = !_more),
        ),
        if (_more) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('The roof', style: ArkaType.caption),
              const SizedBox(height: 6),
              ArkaChips(padding: EdgeInsets.zero, children: [
                for (final r in const [('rcc', 'RCC'), ('tin_shed', 'Tin shed'), ('tiled', 'Tiled')])
                  ArkaChip(r.$2, state: d.roofType == r.$1 ? ArkaChipState.on : ArkaChipState.plain, onTap: () {
                    d.roofType = r.$1;
                    _changed();
                  }),
              ]),
            ]),
          ),
          ArkaCell(
            dense: true,
            title: 'He wants the roof design',
            trailing: ArkaSwitch(value: d.roofDesignWanted == true, onChanged: (v) {
              d.roofDesignWanted = v;
              _changed();
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ArkaTextArea(hint: 'What he asked to change', controller: _asked, lines: 2, onChanged: (v) {
              d.asked = v.trim().isEmpty ? null : v.trim();
              _changed();
            }),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: ArkaTextArea(hint: 'Notes', controller: _notes, lines: 2, onChanged: (v) {
              d.notes = v.trim().isEmpty ? null : v.trim();
              _changed();
            }),
          ),
        ],
      ]),
      ArkaLabel('Price and terms', key: _priceKey),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card), border: Border.all(color: ArkaColors.sep)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: 'PRICE, WITH GST', style: ArkaType.caption.copyWith(fontWeight: FontWeight.w600, letterSpacing: 0.6)),
                TextSpan(text: ' · typed for now', style: ArkaType.caption),
              ])),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.input), border: Border.all(color: ArkaColors.sep)),
                child: Row(children: [
                  Text('₹', style: ArkaType.title.copyWith(color: ArkaColors.ink3)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _price,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9,]'))],
                      style: ArkaType.title.copyWith(fontWeight: FontWeight.w700, fontSize: 20),
                      cursorColor: ArkaColors.tint,
                      decoration: arkaBareDecoration(hint: 'The price', hintStyle: ArkaType.inputHint),
                      onChanged: (v) {
                        d.price = double.tryParse(v.replaceAll(',', ''));
                        _changed();
                      },
                    ),
                  ),
                ]),
              ),
            ]),
          ),
          PriceRow(
            label: 'Discount',
            value: (d.discount ?? 0) > 0 ? inr(d.discount!) : 'None',
            onTap: () => _numberSheet('Discount', 'Inside your limit it goes out as it is', d.discount, (v) => d.discount = v),
          ),
          PriceRow(label: 'He pays ST Green', value: (d.price ?? 0) > 0 ? inr(f.pay) : 'No price yet', strong: true),
          PriceRow(
            label: 'Subsidy to his bank',
            value: f.subsidy > 0 ? inr(f.subsidy) : 'None',
            mark: QuoteMark(switch (d.terms['subsidy']) { 'none' => 'Off', 'custom' => 'Typed', _ => 'Auto' }),
            onTap: () => _subsidySheet(f),
          ),
          PriceRow(label: 'Net cost', value: (d.price ?? 0) > 0 ? inr(f.net) : '·'),
          PriceRow(label: 'Payment', value: payWords, onTap: _paySheet),
          PriceRow(label: 'Valid until', value: OfficeTime.shortDay(OfficeTime.moment(validUntil)).replaceFirst(RegExp(r' \d{4}$'), '')),
          PriceRow(label: 'Warranty years', value: warrantyChanged ? 'Changed for this quote' : 'As in the settings', onTap: _warrantySheet),
          PriceRow(label: 'Contact on the quote', value: contactWords, onTap: () => _contactSheet(lead, staff, officePhone)),
          PriceRow(label: 'The PDF', value: pdfWords, onTap: () => _pdfSheet(settings)),
        ]),
      ),
      if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!),
      if (_offline) const ArkaNote(icon: ArkaIcons.offline, kind: ArkaNoteKind.blue, text: 'No network: the draft is kept on this phone and saves by itself when the network is back. The number and the sending wait for it.'),
      const ArkaGap(20),
    ];

    final bar = QuoteBottomBar(
      ready: ready,
      check: ready ? 'Ready for the PDF' : '${left.length} ${left.length == 1 ? 'thing' : 'things'} left: ${left.map(missingWord).join(', ')}',
      saved: _offline ? 'Kept on this phone' : 'The draft saves itself',
      onCheck: ready ? null : () => Scrollable.ensureVisible(_priceKey.currentContext ?? context, duration: const Duration(milliseconds: 250)),
      left: ArkaButton('Finish later', kind: ArkaButtonKind.white, block: true, onPressed: () => _finishLater(page)),
      right: ArkaButton('Preview', block: true, onPressed: () => _preview(page)),
    );

    if (widget.embedded) {
      return Column(children: [
        Expanded(child: ListView(controller: _scroll, padding: const EdgeInsets.only(top: 8), children: children)),
        bar,
      ]);
    }
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: ArkaNavBar(
        back: 'Quotes',
        title: d.letter == null ? (d.lineId == null && page.lines.where((l) => l.active).isNotEmpty ? 'New option' : 'Option A') : 'Option ${d.letter}',
        actions: [ArkaIconButton(icon: ArkaIcons.menu, onPressed: () => _menu(list, lead, canAdd))],
      ),
      body: ListView(controller: _scroll, padding: const EdgeInsets.only(bottom: 16), children: children),
      bottomNavigationBar: bar,
    );
  }

  String _kitTitle(QuoteKit k, ProductList list) {
    final inv = list.product(k.parts['inverter']?['product_id'] as String?);
    final pan = list.product(k.parts['panel']?['product_id'] as String?);
    final names = [if (inv != null) list.brandName(inv), if (pan != null) list.brandName(pan)];
    return names.isEmpty ? k.name : names.join(' + ');
  }

  Future<void> _menu(ProductList list, LeadRow lead, bool canAdd) async {
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        const SheetHead('This option'),
        ArkaGroup(children: [
          if (canAdd) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.add), title: 'Save as kit', subtitle: 'Its parts become a kit of this size', onTap: () => Navigator.pop(ctx, 'kit')),
          ArkaCell(leading: const ArkaTile(icon: ArkaIcons.list), title: 'All details', subtitle: 'The long requirement form', onTap: () => Navigator.pop(ctx, 'details')),
          if (_d?.lineId != null) ArkaCell(leading: const ArkaTile(icon: ArkaIcons.archive), title: 'Remove this option', subtitle: 'It stays in the file\'s history', onTap: () => Navigator.pop(ctx, 'remove')),
        ]),
      ]),
    );
    if (r == null || !mounted) return;
    final d = _d!;
    final repo = ref.read(quoteRepositoryProvider);
    try {
      if (r == 'kit') {
        final parts = <String, dynamic>{
          for (final k in ['panel', 'inverter', 'battery', 'structure'])
            if (d.part(k)?['product_id'] != null) k: {'product_id': d.part(k)!['product_id'], if (d.part(k)!['count'] != null) 'count': d.part(k)!['count']},
          if (d.part('earthing') != null) 'earthing': {if (d.part('earthing')!['product_id'] != null) 'product_id': d.part('earthing')!['product_id'], 'pits': d.part('earthing')!['pits']},
          if (d.part('cable') != null) 'cable': {'makes': d.part('cable')!['makes']},
          if (d.part('box') != null) 'box': {if (d.part('box')!['make'] != null) 'make': d.part('box')!['make'], if (d.part('box')!['makes'] != null) 'makes': d.part('box')!['makes']},
        };
        final kit = await repo.kitSave(null, {'system_type': d.systemType, 'system_kw': d.systemKw, 'phase': lead.phase, 'parts': parts});
        d.kitId = kit.id;
        _changed();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved as the kit "${kit.name}"')));
      } else if (r == 'details') {
        final page = ref.read(leadPageProvider(widget.leadId)).valueOrNull;
        final line = page?.lines.where((l) => l.id == d.lineId).firstOrNull;
        if (page != null && mounted) await openAllDetails(context, page, line, widget.how);
      } else if (r == 'remove') {
        await repo.saveOption(widget.leadId, {'active': false}, line: d.lineId, how: widget.how);
        if (mounted) Navigator.of(context).pop('Option removed');
      }
    } catch (e) {
      if (mounted) setState(() => _error = QuoteRepository.explain(e));
    }
  }
}

/// The type of the system: on-grid, hybrid, and off-grid greyed with "Being built" (request R53).
class _TypeSegments extends StatelessWidget {
  const _TypeSegments({required this.selected, required this.onSelect});

  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget seg(String key, String label, {String? under, bool enabled = true}) {
      final on = key == selected;
      return Expanded(
        child: ArkaTap(
          onTap: enabled ? () => onSelect(key) : null,
          child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(color: on ? ArkaColors.card : Colors.transparent, borderRadius: BorderRadius.circular(9)),
            child: Column(children: [
              Text(label, style: ArkaType.body.copyWith(fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: enabled ? ArkaColors.ink : ArkaColors.ink3)),
              if (under != null) Text(under, style: ArkaType.tiny.copyWith(color: ArkaColors.cust, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: ArkaColors.control, borderRadius: BorderRadius.circular(ArkaRadius.segmented + 2)),
      child: Row(children: [
        seg('on_grid', 'On-grid'),
        seg('hybrid', 'Hybrid'),
        seg('off_grid', 'Off-grid', under: offGridBeingBuilt, enabled: false),
      ]),
    );
  }
}

/// All details: the long requirement form of Build 16, for the office and unusual jobs. Both write the same line.
Future<void> openAllDetails(BuildContext context, LeadPage page, RequirementLine? line, String how) =>
    Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RequirementPage(page: page, line: line, how: how)));
