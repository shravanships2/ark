import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_icons.dart';
import 'lead_page_parts.dart';
import 'lead_quote_files.dart';
import 'lead_rules.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'survey_page.dart';

/// How a quote's validity reads: "Valid until 15 Nov" (gray), amber in its last 3 days, red once past
/// ("Expired on 15 Nov").
({String text, ArkaStatus status})? quoteValidity(QuoteRow q, {required DateTime now}) {
  final until = q.validUntil;
  if (until == null || q.status == 'booked' || q.status == 'lost') return null;
  final left = OfficeTime.daysBetween(OfficeTime.todayOf(now), until);
  final day = OfficeTime.date(until, now: now);
  if (left < 0) return (text: 'Expired on $day', status: ArkaStatus.late);
  if (left <= 2) return (text: 'Valid until $day', status: ArkaStatus.cust);
  return (text: 'Valid until $day', status: ArkaStatus.wait);
}

EdgeInsets _margin(bool wide) => wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16);

/// The Quotes tab (notes 26, 30, 31 and 32): the requirement lines, the quote task with where it stands
/// and Make the quote, and every quote with its number as the database gives it (Q-0118, Q-0118 A,
/// Q-0118 R2), its state (Current, Replaced by R2, Booked), what changed, how long it holds, "Before
/// technical check" when it went before the check, and Open and Share for its file; Attach for one that
/// has none, Revise once the requirement changed or it ran out.
class QuotesTab extends ConsumerWidget {
  const QuotesTab({super.key, required this.v, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = v.page;
    final lead = v.lead;
    final canEdit = v.works && (lead.isOpen || lead.isNurture);
    final lines = page.activeLines;
    final tasks = [for (final t in page.tasks) if (t.kind == 'quote') t];
    final quotes = [...page.quotes]..sort(quoteOrder);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Requirement, one quote per line', first: true, action: canEdit ? 'Add a line' : null, onAction: () => openRequirement(context, page)),
      ArkaGroup(margin: _margin(wide), children: [
        if (lines.isEmpty)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.soft),
            title: 'No requirement yet',
            subtitle: 'Add a line when the customer says what they want, before or after the survey',
            onTap: canEdit ? () => openRequirement(context, page) : null,
          ),
        for (final l in lines)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.list, color: ArkaTileColor.soft),
            title: [if (lines.length > 1 && quoteOption(page, l) != null) '${quoteOption(page, l)}:', l.name].join(' '),
            subtitle: [
              if (l.summary.isNotEmpty) l.summary,
              '${LeadWords.of(LeadWords.basis, l.basis)}, version ${l.version}',
              if (l.notInList.isNotEmpty) '${l.notInList.join(', ')} not in our list',
            ].join(' · '),
            chevron: canEdit,
            onTap: canEdit ? () => openRequirement(context, page, line: l) : null,
          ),
      ]),
      if (tasks.isNotEmpty) ...[
        ArkaLabel(tasks.any((t) => t.isRevise) ? 'Quote to revise' : 'Quote to make'),
        ArkaGroup(margin: _margin(wide), children: [
          for (final t in tasks)
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.quotes, color: t.isRevise ? ArkaTileColor.softOrange : ArkaTileColor.softBlue),
              title: t.isRevise ? 'Revise the quote' : shortStep(t.title, lead.name),
              subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(quoteProgressWords(page, t), style: ArkaType.sub.copyWith(color: ArkaColors.tintDark, fontWeight: FontWeight.w600)),
                Text(
                  [
                    OfficeTime.late(t.dueAt, now: v.now) ?? 'Due ${OfficeTime.dayAndTime(t.dueAt, now: v.now)}',
                    t.ownerId == null ? 'office queue' : v.name(t.ownerId),
                    if (t.isRevise && (t.reason ?? '').trim().isNotEmpty) t.reason!.trim(),
                  ].join(' · '),
                  style: OfficeTime.late(t.dueAt, now: v.now) == null ? ArkaType.sub : ArkaType.subRed,
                ),
                if (v.works)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      ArkaButton(quoteButtonWords(page, t), icon: ArkaIcons.quotes, small: true, onPressed: () => openMakeQuote(context, page, task: t, revise: t.isRevise ? currentQuote(page) : null)),
                      ArkaButton('Close', kind: ArkaButtonKind.gray, small: true, onPressed: () => closeTaskByHand(context, ref, page, t)),
                    ]),
                  ),
              ]),
            ),
        ]),
        if (v.works) const ArkaCaption('The task closes by itself once the quote is sent.'),
      ],
      ArkaLabel('Quotes', action: canEdit ? 'Make the quote' : null, onAction: () => openMakeQuote(context, page, task: firstOr(tasks, (t) => !t.isRevise))),
      ArkaGroup(margin: _margin(wide), children: [
        if (quotes.isEmpty)
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.softGray),
            title: 'No quote yet',
            subtitle: canEdit ? 'Make the quote: the requirement, the quote with its file, then send' : 'The quote shows here once it is made',
          ),
        for (final q in quotes) _quoteCell(context, ref, q, quotes, canEdit),
      ]),
      ArkaCaption('A quote holds for ${v.settings.quoteValidDays} days from the day it is sent. Revise makes the next number (R2) and says what changed; the one before reads Replaced.'),
    ]);
  }

  Widget _quoteCell(BuildContext context, WidgetRef ref, QuoteRow q, List<QuoteRow> all, bool canEdit) {
    final page = v.page;
    final state = quoteStateTag(q, all);
    final current = !q.isReplaced && !q.isBooked && q.status != 'lost';
    final valid = current ? quoteValidity(q, now: v.now) : null;
    final line = q.lineId == null ? null : firstOr(page.lines, (l) => l.id == q.lineId);
    final type = line?.text('system_type');
    final expired = valid?.status == ArkaStatus.late;
    final change = quoteChangeLine(q);
    final canFile = q.hasFile || q.hasLink;
    final buttons = <Widget>[
      if (canFile) ArkaButton('Open', icon: LeadIcons.open, kind: ArkaButtonKind.tint, small: true, onPressed: () => openQuoteFile(context, q)),
      if (q.isSent && !v.viewOnly && (canFile || page.lead.mainPhone != null)) ArkaButton('Share', icon: LeadIcons.share, kind: ArkaButtonKind.tint, small: true, onPressed: () => shareQuoteWithWords(context, page, q, now: v.now)),
      if (!q.hasFile && v.works && q.status != 'lost') ArkaButton('Attach the file', icon: LeadIcons.attach, kind: ArkaButtonKind.gray, small: true, onPressed: () => attachQuoteFile(context, page, q)),
      if (q.status == 'not_sent' && canEdit && !q.isReplaced) ArkaButton('Send', icon: ArkaIcons.send, small: true, onPressed: () => openMakeQuote(context, page)),
      if (current && q.isSent && canEdit && (expired || q.requirementChanged)) ArkaButton('Revise', icon: ArkaIcons.edit, small: true, onPressed: () => openMakeQuote(context, page, revise: q, task: firstOr(page.tasks, (t) => t.kind == 'quote'))),
    ];
    final tags = <Widget>[
      if (state != null) ArkaTag(state.text, status: ArkaStatus.values.byName(state.status), small: true),
      if (valid != null) ArkaTag(valid.text, status: valid.status, small: true),
      if (q.beforeCheck) const ArkaTag('Before technical check', status: ArkaStatus.cust, small: true),
      if (q.requirementChanged && current) const ArkaTag('Requirement changed since', status: ArkaStatus.cust, small: true),
    ];
    return ArkaCell(
      leading: ArkaTile(icon: ArkaIcons.quotes, color: current ? ArkaTileColor.indigo : ArkaTileColor.softGray),
      title: [
        q.label,
        if (q.systemKw != null) [('${plainNumber(q.systemKw)} kW'), if (type != null) LeadWords.of(LeadWords.systemTypes, type).toLowerCase()].join(' '),
      ].join(' · '),
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          [
            if (q.isEstimate) roofNotSeen(v.page, q) ? 'Estimate, roof not seen' : 'Estimate, before survey',
            if (q.sentAt != null) 'Sent ${OfficeTime.dayAndTime(q.sentAt!, now: v.now)} ${LeadWords.sentHow[q.sentHow] ?? ''}'.trim() else LeadWords.of(LeadWords.quoteStatuses, q.status),
            if (q.price != null) rupees(q.price! - q.discount),
            if (!q.hasFile && !q.hasLink) 'no file',
          ].join(' · '),
          style: ArkaType.sub,
        ),
        if (change != null) Text(change, style: ArkaType.sub.copyWith(color: ArkaColors.ink, fontWeight: FontWeight.w500)),
        if (tags.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(spacing: 6, runSpacing: 4, children: tags)),
        if (buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, runSpacing: 8, children: buttons)),
      ]),
    );
  }
}

/// The newest first: the current quote, then those not sent, then booked, replaced and lost, each by its
/// number.
int quoteOrder(QuoteRow a, QuoteRow b) {
  int rank(QuoteRow q) => q.isBooked ? 1 : (q.isReplaced || q.status == 'lost' ? 2 : 0);
  final r = rank(a).compareTo(rank(b));
  if (r != 0) return r;
  final at = (b.sentAt ?? b.madeAt ?? DateTime(2000)).compareTo(a.sentAt ?? a.madeAt ?? DateTime(2000));
  return at != 0 ? at : b.version.compareTo(a.version);
}

/// The words of a visit's status, with the glossary's Tentative: "Tentative: held for Aryan, not confirmed
/// yet".
String visitStatusWords(VisitBooking b, LeadView v) => switch (b.status) {
      'pencilled' => 'Tentative: held for ${v.name(b.executiveId, nobody: 'the executive')}, not confirmed yet',
      'confirmed' => 'Confirmed',
      'met' => 'Met, the survey to record',
      'couldnt_meet' => "Couldn't meet${(b.outcomeNote ?? '').isEmpty ? '' : ': ${b.outcomeNote}'}",
      'done' => 'Survey done',
      'cancelled' => 'Called off${(b.outcomeNote ?? '').isEmpty ? '' : ': ${b.outcomeNote}'}',
      _ => LeadWords.of(LeadWords.visitStatuses, b.status),
    };

/// The Visits tab: the survey visits (Tentative or Confirmed, with Confirm and Move as today) and the
/// technical checks.
class VisitsTab extends ConsumerWidget {
  const VisitsTab({super.key, required this.v, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = v.page;
    final lead = v.lead;
    final open = firstOr(page.visits, (b) => b.isOpen);
    final canBook = v.works && !lead.isClosed && open == null && !page.visits.any((b) => b.status == 'met' || b.status == 'done');
    final canAsk = v.works && lead.isOpen;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaLabel('Survey visits', first: true, action: canBook ? 'Book a visit' : null, onAction: () => openBookVisit(context, page)),
      ArkaGroup(margin: _margin(wide), children: [
        if (page.visits.isEmpty)
          ArkaCell(
            leading: const ArkaTile(icon: LeadIcons.house, color: ArkaTileColor.softGray),
            title: 'No visit yet',
            subtitle: 'Book it with Visit: the day, the slot and who goes',
            onTap: canBook ? () => openBookVisit(context, page) : null,
          ),
        for (final b in page.visits) ...[
          _visitCell(context, ref, b),
          if (_canSurvey(b))
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.camera, color: ArkaTileColor.green),
              title: 'Record the survey',
              subtitle: 'The photos in six groups, then how it went',
              chevron: true,
              onTap: () => openSurvey(context, page, b),
            ),
          if (_surveyOf(b) case final s? when s.photoCount > 0)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.gallery, color: ArkaTileColor.softBlue),
              title: '${s.photoCount} survey photos',
              subtitle: s.photoPaths.isEmpty ? 'Taken before Arka kept them' : 'By ${v.name(s.doneBy, nobody: 'the executive')}, ${OfficeTime.dayAndTime(s.doneAt, now: v.now)}',
              chevron: s.photoPaths.isNotEmpty,
              onTap: s.photoPaths.isEmpty ? null : () => showSurveyPhotos(context, s, name: lead.name),
            ),
        ],
      ]),
      ArkaLabel('Technical checks', action: canAsk ? 'Ask for one' : null, onAction: () => openSiteCheck(context, page)),
      ArkaGroup(margin: _margin(wide), children: [
        if (page.checks.isEmpty)
          const ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.build, color: ArkaTileColor.softGray),
            title: 'No technical check',
            subtitle: "For a roof or a request that needs an installer's eye before the quote",
          ),
        for (final c in page.checks)
          ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.build, color: c.isOpen ? ArkaTileColor.softOrange : ArkaTileColor.softGray),
            title: '${c.installerId == v.meId ? 'You' : v.name(c.installerId)}, ${OfficeTime.dayAndTime(c.checkAt, now: v.now)}',
            subtitle: [
              if (c.what.isNotEmpty) c.what.map((w) => LeadWords.of(LeadWords.checkWhat, w)).join(', '),
              if (c.status == 'asked') 'asked by ${v.name(c.askedBy)}',
              if (c.status == 'cancelled') 'cancelled',
              if (c.status == 'done') LeadWords.of(LeadWords.checkResults, c.result),
              if ((c.changes ?? '').isNotEmpty) c.changes!,
            ].join(' · '),
            trailing: c.isOpen && (v.works || c.installerId == v.meId)
                ? ArkaButton('Move', kind: ArkaButtonKind.tint, small: true, onPressed: () => moveSiteCheck(context, ref, page, c, reasonNeeded: c.installerId == v.meId))
                : null,
          ),
      ]),
    ]);
  }

  /// Whoever goes on the visit (or holds Every lead) records its survey, while it is open or met.
  bool _canSurvey(VisitBooking b) =>
      v.works && const ['pencilled', 'confirmed', 'met'].contains(b.status) && b.executiveId != null && (b.executiveId == v.meId || v.rights.seesAll);

  SurveyFacts? _surveyOf(VisitBooking b) => firstOr(v.page.surveys, (s) => s.bookingId == b.id) ?? (b.status == 'done' && v.page.surveys.length == 1 ? v.page.surveys.first : null);

  Widget _visitCell(BuildContext context, WidgetRef ref, VisitBooking b) {
    final canMove = v.works && b.isOpen && (v.rights.canAssign || b.executiveId == v.meId);
    final canConfirm = v.works && b.status == 'pencilled' && b.executiveId != null && (b.executiveId == v.meId || (!b.overCap && v.rights.canAssign));
    final who = b.executiveId == null ? 'no executive yet' : (b.executiveId == v.meId ? 'you' : v.name(b.executiveId));
    return ArkaCell(
      leading: ArkaTile(icon: LeadIcons.house, color: b.isOpen ? ArkaTileColor.blue : ArkaTileColor.softGray),
      title: '${OfficeTime.dayAndTime(b.visitAt, now: v.now)}, with $who',
      subtitle: [
        visitStatusWords(b, v),
        if (b.exactTime == null && b.isOpen) LeadWords.of(LeadWords.slots, b.slot).toLowerCase(),
        if (b.executiveId == null && b.isOpen) 'pick who goes by ${OfficeTime.dayAndTime(b.assignBy ?? b.visitAt, now: v.now)}',
      ].join(' · '),
      subtitleStyle: b.status == 'pencilled' ? ArkaType.subOrange : null,
      trailing: canConfirm || canMove
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              if (canConfirm) ArkaButton('Confirm', kind: ArkaButtonKind.tint, small: true, onPressed: () => confirmVisit(context, ref, v.page, b)),
              if (canConfirm && canMove) const SizedBox(width: 6),
              if (canMove) ArkaButton('Move', kind: ArkaButtonKind.gray, small: true, onPressed: () => openBookVisit(context, v.page, booking: b)),
            ])
          : null,
    );
  }
}
