import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../leads/lead_sheets.dart' show leadToast;
import '../leads/leads_models.dart';
import '../leads/leads_repository.dart';
import '../leads/leads_time.dart' show OfficeTime;
import 'quote_engine.dart';
import 'quote_finish_sheet.dart';
import 'quote_models.dart';
import 'quote_picker.dart' show SheetHead, showQuoteSheet;
import 'quote_repository.dart';
import 'quote_rules.dart';
import 'quote_screen.dart';
import 'quote_send.dart';
import 'quote_widgets.dart';
import 'quote_words.dart';

/// The customer's quote file (solution section 20): every requirement he asked for, as options A, B, C, each with
/// its name, number, state and price; Add an option from the one there with one thing different. On the phone the
/// options are cards; on the PC they are tabs over the builder, with the PDF live beside it.
class QuoteFileScreen extends ConsumerStatefulWidget {
  const QuoteFileScreen({super.key, required this.leadId, this.lineId, this.how = 'office', this.startNew = false});

  final String leadId;

  /// The option to open first (the PC opens it as its tab).
  final String? lineId;
  final String how;

  /// Opens on a new option (the PC's builder starts from a kit).
  final bool startNew;

  @override
  ConsumerState<QuoteFileScreen> createState() => _QuoteFileScreenState();
}

class _QuoteFileScreenState extends ConsumerState<QuoteFileScreen> {
  String? _tab;
  late String? _newStart = widget.startNew ? 'kit' : null;
  String? _newCopy;
  QuoteDraft? _live;
  int _liveVersion = 0;

  /// The PC's builder: a new one for each tab picked or option started, the same one when a new option gets its
  /// line at its first save (so what he is typing stays).
  int _builder = 0;

  Future<void> _open(BuildContext context, {String? lineId, String? copyOf, String? start}) async {
    if (ArkaFrame.isWide(context)) {
      setState(() {
        _tab = lineId;
        _newCopy = lineId == null ? copyOf : null;
        _newStart = lineId == null ? (start ?? 'empty') : null;
        _live = null;
        _builder++;
      });
      return;
    }
    final words = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => QuoteScreen(leadId: widget.leadId, lineId: lineId, copyOf: copyOf, start: start, how: widget.how),
    ));
    if (words != null && context.mounted) leadToast(context, words);
  }

  Future<void> _send(BuildContext context, String lineId) async {
    final words = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => QuoteSendPage(leadId: widget.leadId, lineId: lineId)));
    if (words != null && context.mounted) leadToast(context, words);
  }

  @override
  Widget build(BuildContext context) {
    final pageA = ref.watch(leadPageProvider(widget.leadId));
    final page = pageA.valueOrNull;
    if (page == null) {
      return ArkaPage(
        navBar: const ArkaNavBar(back: 'Lead', title: 'Quotes'),
        children: [Center(child: Padding(padding: const EdgeInsets.all(40), child: pageA.hasError ? Text(LeadsRepository.explain(pageA.error!), style: ArkaType.sub) : const CircularProgressIndicator()))],
      );
    }
    final lines = [for (final l in page.lines) if (l.active) l];
    if (ArkaFrame.isWide(context)) return _wide(context, page, lines);
    return _phone(context, page, lines);
  }

  /// The current quote of an option: the newest that is not replaced.
  QuoteRow? _quoteOf(LeadPage page, RequirementLine l) {
    QuoteRow? best;
    for (final q in page.quotes) {
      if (q.lineId != l.id || q.state == 'replaced') continue;
      if (best == null || q.version > best.version) best = q;
    }
    return best;
  }

  String _letter(RequirementLine l) => l.text('letter') ?? 'A';

  /// The option's name; two options that differ only by a make get the make ("5 kW on-grid, Adani").
  String _name(RequirementLine l, List<RequirementLine> all) {
    final same = all.where((x) => x.id != l.id && x.name == l.name).isNotEmpty;
    final make = l.text('panel_brand');
    return same && make != null ? '${l.name}, $make' : l.name;
  }

  Widget _phone(BuildContext context, LeadPage page, List<RequirementLine> lines) {
    final lead = page.lead;
    final now = ref.watch(clockProvider)();
    final task = page.tasks.where((t) => t.kind == 'quote').firstOrNull;
    final first = lead.name.split(' ').first;
    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(lead.name, style: ArkaType.sectionTitle.copyWith(fontSize: 26, height: 32 / 26)),
          Text(
            [lead.area, lead.discom, if (lead.sanctionedKw != null) '${kwText(lead.sanctionedKw!)} kW, ${phaseWord(lead.phase)}'].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
            style: ArkaType.sub,
          ),
          const SizedBox(height: 10),
          // the options tag goes under the number when a small phone has no room beside it
          Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const ArkaPicture('quote', size: 26),
            Text(lead.quoteFileNo ?? 'No quote number yet', style: ArkaType.title.copyWith(fontWeight: FontWeight.w600)),
            if (lines.isNotEmpty) ArkaTag('${lines.length} ${lines.length == 1 ? 'option' : 'options'}', small: true),
          ]),
        ]),
      ),
      const ArkaGap(14),
      for (final l in lines) _card(context, page, l, lines, now, task),
      if (lines.isEmpty)
        ArkaMoment(
          picture: 'quote',
          title: 'No quote yet',
          line: 'Start with a kit of the size that fits $first\'s bill.',
          children: [ArkaButton('Make the quote', block: true, onPressed: () => _open(context, start: 'kit'))],
        )
      else
        _addOption(context, lines),
      if (lines.length > 1) ArkaCaption('When $first books one option, the other ${lines.length > 2 ? 'options close' : 'closes'} as Not chosen.'),
      const ArkaGap(24),
    ];
    return ArkaPage(navBar: const ArkaNavBar(back: 'Lead', title: 'Quotes'), children: children);
  }

  Widget _card(BuildContext context, LeadPage page, RequirementLine l, List<RequirementLine> all, DateTime now, LeadTask? task) {
    final q = _quoteOf(page, l);
    final draft = QuoteDraft.fromLine(l.raw);
    final left = missing(draft);
    final sent = q != null && q.isSent;
    final rev = q?.revision ?? 1;
    final stateWord = q == null ? 'Draft' : quoteStateWord(status: q.status, state: q.state, revision: rev);
    final status = switch (q?.status) { 'sent' => ArkaStatus.ok, 'booked' => ArkaStatus.ok, 'lost' => ArkaStatus.wait, 'not_sent' => ArkaStatus.out, _ => ArkaStatus.wait };
    final price = q?.netCost ?? ((draft.price ?? 0) > 0 ? draft.price! - (draft.discount ?? 0) : null);
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final changed = q != null && sent && (q.lineVersion ?? 0) < l.version;
    return ArkaCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          OptionLetter(_letter(l)),
          const SizedBox(width: 10),
          Expanded(child: Text(_name(l, all), style: ArkaType.title.copyWith(fontWeight: FontWeight.w600))),
          ArkaTag(stateWord, status: status, small: true),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Text(q?.quoteNo == null ? quoteShort(page.lead.quoteFileNo, l.text('letter')) : quoteNoShort(q!.quoteNo), style: ArkaType.sub)),
          Text(price == null ? 'No price yet' : inr(price), style: price == null ? ArkaType.sub : ArkaType.title.copyWith(fontWeight: FontWeight.w700)),
        ]),
        if (sent && q.sentAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Sent ${OfficeTime.shortDay(q.sentAt!)}${q.sentBy == null ? '' : ' by ${staff?.nameOf(q.sentBy) ?? ''}'}${q.validUntil == null ? '' : ' · valid until ${OfficeTime.shortDay(OfficeTime.moment(q.validUntil!))}'}',
              style: ArkaType.caption,
            ),
          ),
        if (q != null && rev > 1 && q.changes != null)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'Rev $rev: ', style: ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
              TextSpan(text: '${q.changes}. Rev ${rev - 1} is kept.', style: ArkaType.body),
            ])),
          ),
        if (changed) const Padding(padding: EdgeInsets.only(top: 8), child: ArkaTag('Changed since it went: send it as the next revision', status: ArkaStatus.cust, small: true, wrap: true)),
        if (!sent && q?.status != 'booked' && q?.status != 'lost') ...[
          if (left.isNotEmpty || task != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                const ArkaDot(color: ArkaColors.cust),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    [
                      if (left.isNotEmpty) '${left.length} ${left.length == 1 ? 'thing' : 'things'} left: ${left.map(missingWord).join(', ').toLowerCase()}',
                      if (task != null) 'due ${dueWords(task.dueAt, now).toLowerCase()}',
                    ].join(' · '),
                    style: ArkaType.caption.copyWith(color: ArkaColors.cust, fontWeight: FontWeight.w600),
                  ),
                ),
              ]),
            ),
          const SizedBox(height: 12),
          ArkaButton(q?.status == 'not_sent' ? 'Send' : 'Continue', block: true, onPressed: () => q?.status == 'not_sent' && left.isEmpty && !changed ? _send(context, l.id) : _open(context, lineId: l.id)),
          Center(child: ArkaButton('Remove', kind: ArkaButtonKind.plain, small: true, onPressed: () => _remove(context, l, sent: false))),
        ] else ...[
          const SizedBox(height: 10),
          Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
            ArkaButton('Open the PDF', kind: ArkaButtonKind.plain, small: true, onPressed: () => _send(context, l.id)),
            if (q?.status != 'booked' && q?.status != 'lost') ...[
              ArkaButton('Revise', kind: ArkaButtonKind.plain, small: true, onPressed: () => _open(context, lineId: l.id)),
              ArkaButton('Send again', kind: ArkaButtonKind.plain, small: true, onPressed: () => _send(context, l.id)),
              ArkaButton('Withdraw', kind: ArkaButtonKind.plain, small: true, onPressed: () => _remove(context, l, sent: true)),
            ],
          ]),
        ],
      ]),
    );
  }

  Widget _addOption(BuildContext context, List<RequirementLine> lines) {
    final last = lines.last;
    final lastType = last.text('system_type');
    final letters = lines.map(_letter).join(' or ');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ArkaColors.bg,
        borderRadius: BorderRadius.circular(ArkaRadius.card),
        border: Border.all(color: ArkaColors.ink3.withValues(alpha: 0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const ArkaPicture('plus', size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Add an option', style: ArkaType.title.copyWith(fontWeight: FontWeight.w600)),
              Text('A copy of $letters, with one thing different.', style: ArkaType.sub),
            ]),
          ),
        ]),
        const SizedBox(height: 10),
        ArkaChips(padding: EdgeInsets.zero, children: [
          ArkaChip('Another size', onTap: () => _open(context, copyOf: last.id, start: 'size')),
          if (lastType == 'on_grid') ArkaChip('Hybrid with a battery', onTap: () => _open(context, copyOf: last.id, start: 'hybrid')),
          ArkaChip('Another make', onTap: () => _open(context, copyOf: last.id, start: 'make')),
          ArkaChip('From a kit', onTap: () => _open(context, start: 'kit')),
          ArkaChip('Start empty', onTap: () => _open(context, start: 'empty')),
        ]),
      ]),
    );
  }

  // ------------------------------------------------------------------ the PC: tabs, the builder, the PDF live
  Widget _wide(BuildContext context, LeadPage page, List<RequirementLine> lines) {
    final lead = page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final open = _newStart != null ? null : (_tab ?? widget.lineId ?? (lines.isEmpty ? null : lines.last.id));
    final creating = _newStart != null || lines.isEmpty;
    Widget tab(RequirementLine l) {
      final q = _quoteOf(page, l);
      final on = !creating && l.id == open;
      final sub = [
        q?.quoteNo == null ? quoteShort(lead.quoteFileNo, l.text('letter')) : quoteNoShort(q!.quoteNo),
        q == null ? 'Draft' : quoteStateWord(status: q.status, state: q.state, revision: q.revision ?? 1),
      ].join(' · ');
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: Material(
          color: ArkaColors.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: on ? ArkaColors.ink : ArkaColors.sep, width: on ? 1.6 : 1)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() {
              _tab = l.id;
              _newStart = null;
              _newCopy = null;
              _live = null;
              _builder++;
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                OptionLetter(_letter(l), size: 28),
                const SizedBox(width: 10),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_name(l, lines), style: ArkaType.body.copyWith(fontWeight: FontWeight.w600)),
                  Text(sub, style: ArkaType.caption),
                ]),
              ]),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: ArkaColors.bg,
      body: Padding(
        padding: const EdgeInsets.fromLTRB(26, 18, 26, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ArkaCrumb(first: 'Leads', firstPath: '/leads/${widget.leadId}', name: 'Quotes, ${lead.name}'),
          const SizedBox(height: 4),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(lead.name, style: ArkaType.winTitle),
                Text(
                  [
                    lead.quoteFileNo,
                    lead.area,
                    lead.discom,
                    if (lead.sanctionedKw != null) '${kwText(lead.sanctionedKw!)} kW, ${phaseWord(lead.phase)}',
                    if (lead.monthlyBill != null) 'bill ${inr(lead.monthlyBill!)}',
                    if (lead.ownerId != null) 'with ${staff?.nameOf(lead.ownerId) ?? ''}',
                  ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                  style: ArkaType.winSub,
                ),
              ]),
            ),
            if (open != null && !creating) ...[
              if (_canRemove(page, open)) ...[
                ArkaButton(_sentOf(page, open) ? 'Withdraw' : 'Remove', kind: ArkaButtonKind.plain, small: true, onPressed: () {
                  final l = lines.where((x) => x.id == open).firstOrNull;
                  if (l != null) _remove(context, l, sent: _sentOf(page, open));
                }),
                const SizedBox(width: 6),
              ],
              ArkaButton('Finish later', kind: ArkaButtonKind.white, small: true, onPressed: () async {
                final words = await showFinishLater(context, lead: lead, lineId: open, left: _live == null ? const [] : missing(_live!));
                if (words != null && context.mounted) leadToast(context, words);
              }),
              const SizedBox(width: 10),
              ArkaButton('Send on WhatsApp', icon: ArkaIcons.whatsapp, small: true, onPressed: () => _send(context, open)),
            ],
          ]),
          const SizedBox(height: 14),
          SizedBox(
            height: 62,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final l in lines) tab(l),
              Material(
                color: _newStart != null ? ArkaColors.okBg : ArkaColors.bg,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: ArkaColors.ink3.withValues(alpha: 0.5))),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _addWide(context, lines),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(children: [
                      const ArkaPicture('plus', size: 24),
                      const SizedBox(width: 8),
                      Text(_newStart != null ? 'New option' : 'Add an option', style: ArkaType.body.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(
                flex: 3,
                child: Container(
                  decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(ArkaRadius.card)),
                  clipBehavior: Clip.antiAlias,
                  child: QuoteScreen(
                    key: ValueKey('builder-$_builder'),
                    leadId: widget.leadId,
                    lineId: creating ? null : open,
                    copyOf: _newCopy,
                    start: creating ? (_newStart ?? 'kit') : null,
                    how: widget.how,
                    embedded: true,
                    onDraft: (d) => setState(() {
                      _live = d;
                      _liveVersion++;
                    }),
                    onLine: (id) => setState(() {
                      _tab = id;
                      _newStart = null;
                      _newCopy = null;
                    }),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Container(
                  decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card), border: Border.all(color: ArkaColors.sep)),
                  clipBehavior: Clip.antiAlias,
                  child: LiveQuotePdf(leadId: widget.leadId, draft: _live, version: _liveVersion),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
        ]),
      ),
    );
  }

  bool _sentOf(LeadPage page, String lineId) => page.quotes.any((q) => q.lineId == lineId && q.status == 'sent');

  /// A booked or lost option stays; any other can be removed (never sent) or withdrawn (sent).
  bool _canRemove(LeadPage page, String lineId) =>
      !page.quotes.any((q) => q.lineId == lineId && (q.status == 'booked' || (q.status == 'lost' && q.state != 'replaced')));

  /// Remove (never sent: the option and its draft go) or Withdraw (sent: closed with a reason, kept on record).
  Future<void> _remove(BuildContext context, RequirementLine l, {required bool sent}) async {
    final letter = _letter(l);
    final reason = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead(sent ? 'Withdraw option $letter' : 'Remove option $letter', line: sent ? 'It closes, and stays on record' : 'It leaves the quote file'),
        if (sent)
          ArkaGroup(inset: ArkaInset.none, children: [
            for (final r in withdrawReasons) ArkaCell(title: r, dense: true, chevron: true, onTap: () => Navigator.pop(ctx, r)),
          ])
        else
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: ArkaButton('Remove option $letter', kind: ArkaButtonKind.red, block: true, onPressed: () => Navigator.pop(ctx, '')),
          ),
      ]),
    );
    if (reason == null || !context.mounted) return;
    try {
      await ref.read(quoteRepositoryProvider).removeOption(l.id, reason: sent ? reason : null);
      if (_tab == l.id) setState(() => _tab = null);
      if (context.mounted) leadToast(context, sent ? 'Option $letter withdrawn.' : 'Option $letter removed.');
    } catch (e) {
      if (context.mounted) leadToast(context, QuoteRepository.explain(e));
    }
  }

  Future<void> _addWide(BuildContext context, List<RequirementLine> lines) async {
    if (lines.isEmpty) {
      await _open(context, start: 'kit');
      return;
    }
    final last = lines.last;
    final r = await showQuoteSheet<String>(
      context,
      builder: (ctx) => ArkaSheet(children: [
        SheetHead('Add an option', line: 'A copy of ${_letter(last)} with one thing different, or a new one'),
        ArkaGroup(inset: ArkaInset.none, children: [
          for (final o in [
            ('size', 'Another size', 'A copy of ${_letter(last)}, another size'),
            if (last.text('system_type') == 'on_grid') ('hybrid', 'Hybrid with a battery', 'A copy of ${_letter(last)}, as a hybrid'),
            ('make', 'Another make', 'A copy of ${_letter(last)}, other panels'),
            ('kit', 'From a kit', 'A new option from a kit'),
            ('empty', 'Start empty', 'Nothing filled'),
          ])
            ArkaCell(title: o.$2, subtitle: o.$3, chevron: true, onTap: () => Navigator.pop(ctx, o.$1)),
        ]),
      ]),
    );
    if (r == null || !context.mounted) return;
    await _open(context, copyOf: r == 'kit' || r == 'empty' ? null : last.id, start: r);
  }
}
