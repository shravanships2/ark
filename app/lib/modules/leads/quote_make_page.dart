import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/data/photos.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_quote_files.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_widgets.dart' show FormWidth, numberFrom;
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'requirement_page.dart';

/// Make the quote (note 32), in three short steps on one page: 1, confirm the requirement (filled from
/// the survey, or the line already saved); 2, enter the quote and attach its file (quote_add, then
/// quote_attach); 3, send it (quote_mark_sent, on WhatsApp or by hand). The quote task's progress shows at
/// the top ("Requirement saved, quote to send"); the task closes by itself once the quote is sent.
///
/// [revise] is the sent quote this one changes (Revise the quote): the new one goes in with `p_replaces`,
/// and Arka numbers it (R2) and writes what changed. Pops with the words to show, or null.
class MakeQuotePage extends ConsumerStatefulWidget {
  const MakeQuotePage({super.key, required this.page, this.task, this.revise});

  final LeadPage page;
  final LeadTask? task;
  final QuoteRow? revise;

  @override
  ConsumerState<MakeQuotePage> createState() => _MakeQuotePageState();
}

class _MakeQuotePageState extends ConsumerState<MakeQuotePage> {
  String? _lineId;
  final _kw = TextEditingController();
  final _kit = TextEditingController();
  final _price = TextEditingController();
  final _discount = TextEditingController();
  final _net = TextEditingController();
  QuoteFile? _file;
  QuoteRow? _made;
  bool _filled = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lineId = widget.revise?.lineId;
    _fill(_line(widget.page));
  }

  @override
  void dispose() {
    for (final c in [_kw, _kit, _price, _discount, _net]) {
      c.dispose();
    }
    super.dispose();
  }

  /// The lead as it is now (the page reads it live), else as it was when the flow opened.
  LeadPage get _page => ref.watch(leadPageProvider(widget.page.lead.id)).valueOrNull ?? widget.page;

  /// The line this quote is for: the one picked, the revised quote's, the first without a quote, or the
  /// first.
  RequirementLine? _line(LeadPage page) {
    final lines = page.activeLines;
    if (lines.isEmpty) return null;
    final picked = firstOr(lines, (l) => l.id == _lineId);
    if (picked != null) return picked;
    return firstOr(lines, (l) => !page.quotes.any((q) => q.lineId == l.id && q.status != 'lost')) ?? lines.first;
  }

  /// The quote made for this line and not sent yet (step 2 done).
  QuoteRow? _unsent(LeadPage page, RequirementLine? line) {
    final made = _made;
    if (made != null) return firstOr(page.quotes, (q) => q.id == made.id) ?? made;
    final revise = widget.revise;
    if (revise != null) return firstOr(page.quotes, (q) => q.status == 'not_sent' && q.replaces == revise.id);
    if (line == null) return null;
    return firstOr(page.quotes, (q) => q.status == 'not_sent' && !q.isReplaced && q.replaces == null && (q.lineId == null || q.lineId == line.id));
  }

  /// The form starts from the line (its size and kit) and, for a revision, the quote it changes.
  void _fill(RequirementLine? line) {
    if (_filled || (line == null && widget.revise == null)) return;
    _filled = true;
    final r = widget.revise;
    final kw = line?.number('system_kw') ?? r?.systemKw;
    if (kw != null) _kw.text = plainNumber(kw);
    final kit = (r?.kit ?? '').trim().isNotEmpty ? r!.kit! : line?.summary ?? '';
    _kit.text = kit;
    // amounts with the Indian grouping, as people read them (numberFrom takes the commas off)
    String amount(num n) => rupees(n).replaceAll('₹', '');
    if (r?.price != null) _price.text = amount(r!.price!);
    if (r != null && r.discount > 0) _discount.text = amount(r.discount);
    if (r?.netCost != null) _net.text = amount(r!.netCost!);
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on FormatException {
      if (mounted) setState(() => _error = 'That file is not a photo.');
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ------------------------------------------------------------------ step 1: the requirement

  Future<void> _confirmDraft(LeadPage page, Map<String, dynamic> draft) => _run(() async {
        final repo = ref.read(leadsRepositoryProvider);
        final container = ProviderScope.containerOf(context, listen: false);
        final line = await repo.saveRequirement(page.lead.id, draft, how: page.survey != null ? 'visit' : 'office');
        refreshAfterAction(container, page.lead.id);
        if (mounted) setState(() => _lineId = line.id);
      });

  Future<void> _changeLine(LeadPage page, RequirementLine? line) async {
    await openPage<bool>(context, RequirementPage(page: page, line: line, how: page.survey != null ? 'visit' : 'office'));
    if (!mounted) return;
    ref.invalidate(leadPageProvider(page.lead.id));
    LeadPage? fresh;
    try {
      fresh = await ref.read(leadPageProvider(page.lead.id).future);
    } catch (_) {
      fresh = null;
    }
    if (!mounted) return;
    // a changed line refills the form from its new size and kit (outside build: the fields listen)
    final now = fresh ?? page;
    setState(() {
      if (line == null && now.activeLines.isNotEmpty) _lineId = now.activeLines.last.id;
      _filled = false;
      _fill(_line(now));
    });
  }

  // ------------------------------------------------------------------ step 2: the quote and its file

  Future<void> _pickFile() => _run(() async {
        final file = await pickQuoteFile();
        if (file != null && mounted) setState(() => _file = file);
      });

  Future<void> _saveQuote(LeadPage page, RequirementLine line) async {
    final kw = numberFrom(_kw.text);
    final price = numberFrom(_price.text);
    final discount = numberFrom(_discount.text) ?? 0;
    final net = numberFrom(_net.text);
    String? problem;
    if (kw == null || kw <= 0) {
      problem = 'Enter the size in kW.';
    } else if (price == null || price <= 0) {
      problem = 'Enter the price.';
    } else if (discount < 0 || discount >= price) {
      problem = 'The discount must be less than the price.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    await _run(() async {
      final repo = ref.read(leadsRepositoryProvider);
      final container = ProviderScope.containerOf(context, listen: false);
      var quote = await repo.addQuote(
        page.lead.id,
        {
          'status': 'not_sent',
          'system_kw': kw,
          if (_kit.text.trim().isNotEmpty) 'kit': _kit.text.trim(),
          'price': price,
          'discount': discount,
          if (net != null) 'net_cost': net,
        },
        line: line.id,
        option: widget.revise?.option ?? quoteOption(page, line),
        replaces: widget.revise?.id,
      );
      final file = _file;
      if (file != null) {
        quote = await uploadQuoteFile(repo, leadId: page.lead.id, quote: quote.id, file: file);
      }
      refreshAfterAction(container, page.lead.id);
      if (mounted) {
        setState(() {
          _made = quote;
          _file = null;
        });
      }
    });
  }

  Future<void> _attachTo(LeadPage page, QuoteRow q) => _run(() async {
        final repo = ref.read(leadsRepositoryProvider);
        final container = ProviderScope.containerOf(context, listen: false);
        final file = await pickQuoteFile();
        if (file == null) return;
        final quote = await uploadQuoteFile(repo, leadId: page.lead.id, quote: q.id, file: file);
        refreshAfterAction(container, page.lead.id);
        if (mounted) setState(() => _made = quote);
      });

  // ------------------------------------------------------------------ step 3: send

  Future<void> _send(LeadPage page, QuoteRow q, {required bool whatsapp}) => _run(() async {
        final repo = ref.read(leadsRepositoryProvider);
        final container = ProviderScope.containerOf(context, listen: false);
        final navigator = Navigator.of(context);
        final now = ref.read(clockProvider)();
        String? shared;
        if (whatsapp) shared = await shareQuote(context, page, q, now: now);
        final sent = await repo.markQuoteSent(q.id, how: whatsapp ? 'whatsapp' : 'by_hand');
        refreshAfterAction(container, page.lead.id);
        final valid = sent.validUntil;
        navigator.pop([
          'Quote ${sent.label} sent${whatsapp ? '' : ' by hand'}.',
          if (valid != null) 'It holds until ${OfficeTime.date(valid, now: now)}; the follow-ups start.',
          if (shared != null) shared,
        ].join(' '));
      });

  // ------------------------------------------------------------------ the page

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final lead = page.lead;
    final line = _line(page);
    if (!_filled && line != null) {
      // a line saved after the flow opened (Confirm, or the requirement page): fill the form from it once
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_filled) setState(() => _fill(line));
      });
    }
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final unsent = _unsent(page, line);
    final revise = widget.revise;
    final task = firstOr(page.tasks, (t) => t.id == widget.task?.id) ?? widget.task ?? firstOr(page.tasks, (t) => t.kind == 'quote');
    final done = line == null ? 0 : (unsent == null ? 1 : 2);
    // where the task stands: the database's words when it keeps them, else what this page sees
    final progress = (task?.progress ?? '').trim().isNotEmpty && _made == null
        ? quoteProgressWords(page, task)
        : (done == 2 ? (unsent!.hasFile ? 'Quote and its file in, to send' : 'Quote made, to send') : (done == 1 ? 'Requirement saved, quote to send' : quoteProgressWords(page, task)));
    final title = revise != null ? 'Revise the quote' : 'Make the quote';

    Widget stepLabel(int n, String words, bool isDone) => ArkaLabel(
          '$n · $words',
          trailing: isDone ? const ArkaTag('Done', status: ArkaStatus.ok, small: true) : null,
        );

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lead.name, style: ArkaType.sectionTitle.copyWith(fontSize: 24, height: 30 / 24)),
          Text(progress, style: ArkaType.sub.copyWith(color: ArkaColors.tintDark, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          ArkaProgress(value: done / 3),
        ]),
      ),
      if (revise != null)
        ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.blue,
          strong: 'Revising ${revise.label}.',
          text: 'The new one becomes ${quoteNumber(no: revise.quoteNo, option: revise.option, revision: (revise.revision ?? 1) + 1)}, and Arka writes what changed. ${revise.label} then reads Replaced.',
        ),
      if ((task?.reason ?? '').trim().isNotEmpty && task!.isRevise) ArkaNote(icon: ArkaIcons.build, kind: ArkaNoteKind.gold, text: task.reason!.trim()),
      // 1: the requirement
      stepLabel(1, 'The requirement', line != null),
      ..._stepRequirement(page, line),
      // 2: the quote and its file
      stepLabel(2, 'The quote and its file', unsent != null),
      if (line == null)
        const ArkaGroup(children: [
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.softGray), title: 'After the requirement', subtitle: 'The size and the kit come from it'),
        ])
      else if (unsent != null)
        ..._stepMade(page, unsent)
      else
        ..._stepForm(page, line),
      // 3: send
      stepLabel(3, 'Send it', false),
      if (unsent == null)
        const ArkaGroup(children: [
          ArkaCell(leading: ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.softGray), title: 'Once the quote is in', subtitle: 'On WhatsApp with its file, or given by hand'),
        ])
      else ...[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ArkaActions(columns: 2, children: [
            ArkaButton('On WhatsApp', icon: ArkaIcons.whatsapp, onPressed: _busy ? null : () => _send(page, unsent, whatsapp: true)),
            ArkaButton('Given by hand', kind: ArkaButtonKind.tint, onPressed: _busy ? null : () => _send(page, unsent, whatsapp: false)),
          ]),
        ),
        ArkaCaption('It holds for ${settings.quoteValidDays} days from today; the follow-ups after the quote start. The quote task closes by itself.'),
      ],
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      if (_busy) const ArkaCaption('Working on it', center: true),
    ];
    return ArkaPage(
      navBar: ArkaNavBar(back: lead.firstName, title: title),
      children: [FormWidth(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children))],
    );
  }

  List<Widget> _stepRequirement(LeadPage page, RequirementLine? line) {
    final lines = page.activeLines;
    final out = <Widget>[];
    if (lines.length > 1) {
      out.add(ArkaChips(children: [
        for (final l in lines)
          pickChip('${quoteOption(page, l) ?? ''}: ${l.name}', on: l.id == line?.id, onTap: widget.revise != null ? null : () => setState(() {
                _lineId = l.id;
                _filled = false;
                _fill(_line(page));
              })),
      ]));
      out.add(const ArkaGap(10));
    }
    if (line != null) {
      out.add(ArkaGroup(children: [
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.green),
          title: line.name,
          subtitle: [
            if (line.summary.isNotEmpty) line.summary,
            '${LeadWords.of(LeadWords.basis, line.basis)}, version ${line.version}',
          ].join(' · '),
          trailing: LeadLink('Change', onTap: () => _changeLine(page, line)),
        ),
      ]));
      if (lines.length > 1) out.add(const ArkaCaption('Two lines go together as options: their quotes read A and B.'));
      return out;
    }
    final draft = requirementFromSurvey(page, type: 'on_grid');
    final kw = readNum(draft['system_kw']);
    final survey = page.survey;
    out.add(ArkaGroup(children: [
      ArkaCell(
        leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.soft),
        title: kw == null ? 'No size yet' : '${plainNumber(kw)} kW on-grid',
        titleStyle: kw == null ? ArkaType.titleSmall.copyWith(color: ArkaColors.cust) : null,
        subtitle: [
          survey != null ? 'From the survey of ${OfficeTime.shortDay(survey.doneAt)}' : 'From the bill',
          if (draft['panel_count'] != null) '${draft['panel_count']} panels',
          if (draft['discom'] != null) '${draft['discom']}',
          if (draft['load_enhancement'] == true) 'load enhancement to ${plainNumber(kw)} kW',
        ].join(' · '),
      ),
    ]));
    out.add(Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ArkaActions(columns: 2, children: [
        ArkaButton('Confirm', icon: ArkaIcons.check, onPressed: kw == null || _busy ? null : () => _confirmDraft(page, draft)),
        ArkaButton('Change it', kind: ArkaButtonKind.tint, onPressed: _busy ? null : () => _changeLine(page, null)),
      ]),
    ));
    out.add(ArkaCaption(kw == null ? 'Fill the requirement: the size, the panels and the inverter.' : 'Confirm saves it as the requirement line. Change it opens every field.'));
    return out;
  }

  List<Widget> _stepForm(LeadPage page, RequirementLine line) {
    final file = _file;
    return [
      ArkaForm(children: [
        ArkaField(label: 'Size, in kW', child: ArkaFieldText(controller: _kw, hint: '4', keyboardType: const TextInputType.numberWithOptions(decimal: true))),
        ArkaField(label: 'Kit', child: ArkaFieldText(controller: _kit, hint: 'Waaree 540 W x 8, Solis 4 kW on-grid')),
        ArkaField(label: 'Price, in ₹', child: ArkaFieldText(controller: _price, hint: '2,40,000', keyboardType: TextInputType.number)),
        ArkaField(label: 'Discount, in ₹', child: ArkaFieldText(controller: _discount, hint: 'None', keyboardType: TextInputType.number)),
        ArkaField(label: 'After the subsidy, in ₹', child: ArkaFieldText(controller: _net, hint: 'Optional', keyboardType: TextInputType.number)),
      ]),
      const ArkaGap(12),
      ArkaGroup(children: [
        ArkaCell(
          leading: ArkaTile(icon: ArkaIcons.camera, color: file == null ? ArkaTileColor.softGold : ArkaTileColor.softGreen),
          title: file == null ? 'The quote file' : 'Quote photo added',
          subtitle: file == null ? 'A photo of the quote, or of its PDF on the screen' : 'It goes with the quote, to open and share later',
          trailing: ArkaButton(file == null ? (canTakePhoto ? 'Take it' : 'Choose') : 'Again', kind: file == null ? ArkaButtonKind.filled : ArkaButtonKind.tint, small: true, onPressed: _busy ? null : _pickFile),
        ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : 'Save the quote', block: true, onPressed: _busy ? null : () => _saveQuote(page, line)),
      ),
      const ArkaCaption('Saved as made, not sent. Arka gives it the next number: Q-0118, A and B for options, R2 for a change.'),
    ];
  }

  List<Widget> _stepMade(LeadPage page, QuoteRow q) => [
        ArkaGroup(children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.indigo),
            title: [q.label, if (q.systemKw != null) '${plainNumber(q.systemKw)} kW'].join(' · '),
            subtitle: [
              if (q.price != null) rupees(q.price! - q.discount),
              'made, not sent',
              if (quoteChangeLine(q) != null) quoteChangeLine(q)!,
            ].join(' · '),
          ),
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.camera, color: q.hasFile ? ArkaTileColor.softGreen : ArkaTileColor.softGold),
            title: q.hasFile ? 'File attached' : 'No file yet',
            titleStyle: q.hasFile ? null : ArkaType.titleSmall.copyWith(color: ArkaColors.cust),
            subtitle: q.hasFile ? 'Opens and shares from the Quotes tab' : 'Attach it so the quote can be opened later',
            trailing: q.hasFile
                ? ArkaButton('Open', kind: ArkaButtonKind.tint, small: true, onPressed: () => openQuoteFile(context, q))
                : ArkaButton(canTakePhoto ? 'Take it' : 'Choose', small: true, onPressed: _busy ? null : () => _attachTo(page, q)),
          ),
        ]),
      ];
}
