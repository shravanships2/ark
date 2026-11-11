import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_icons.dart';
import 'lead_page_parts.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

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

/// The Quotes tab: the requirement lines, the open quote tasks, and the quotes with how long each holds,
/// with Re-quote when one has run out or the requirement changed since.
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
            title: l.name,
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
        const ArkaLabel('Quote to make'),
        ArkaGroup(margin: _margin(wide), children: [
          for (final t in tasks)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.softBlue),
              title: shortStep(t.title, lead.name),
              subtitle: [
                OfficeTime.late(t.dueAt, now: v.now) ?? 'Due ${OfficeTime.dayAndTime(t.dueAt, now: v.now)}',
                t.ownerId == null ? 'office queue' : v.name(t.ownerId),
              ].join(' · '),
              subtitleStyle: OfficeTime.late(t.dueAt, now: v.now) == null ? null : ArkaType.subRed,
              trailing: v.works ? ArkaButton('Close', kind: ArkaButtonKind.tint, small: true, onPressed: () => closeTaskByHand(context, ref, page, t)) : null,
            ),
        ]),
      ],
      ArkaLabel('Quotes', action: canEdit ? 'Make a quote task' : null, onAction: () => openQuoteTask(context, page)),
      ArkaGroup(margin: _margin(wide), children: [
        if (page.quotes.isEmpty)
          const ArkaCell(
            leading: ArkaTile(icon: ArkaIcons.quotes, color: ArkaTileColor.softGray),
            title: 'No quote yet',
            subtitle: 'Quotes are made in Quote Maker. A quote task asks for one now.',
          ),
        for (final q in page.quotes) _quoteCell(context, q, canEdit),
      ]),
      ArkaCaption('A quote holds for ${v.settings.quoteValidDays} days from the day it is sent. Re-quote makes a quote task.'),
    ]);
  }

  Widget _quoteCell(BuildContext context, QuoteRow q, bool canEdit) {
    final valid = quoteValidity(q, now: v.now);
    final line = q.lineId == null ? null : firstOr(v.page.lines, (l) => l.id == q.lineId);
    final type = line?.text('system_type');
    final expired = valid?.status == ArkaStatus.late;
    final requote = canEdit && (expired || q.requirementChanged);
    return ArkaCell(
      leading: ArkaTile(icon: ArkaIcons.quotes, color: q.status == 'lost' ? ArkaTileColor.softGray : ArkaTileColor.indigo),
      title: [
        q.label,
        if (q.systemKw != null) [('${plainNumber(q.systemKw)} kW'), if (type != null) LeadWords.of(LeadWords.systemTypes, type).toLowerCase()].join(' '),
      ].join(' · '),
      subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          [
            if (q.isEstimate) 'Estimate, before survey',
            if (q.sentAt != null) 'Sent ${OfficeTime.dayAndTime(q.sentAt!, now: v.now)} ${LeadWords.sentHow[q.sentHow] ?? ''}'.trim() else LeadWords.of(LeadWords.quoteStatuses, q.status),
            if (q.price != null) rupees(q.price! - q.discount),
            if (q.status == 'booked') 'booked',
            if (q.status == 'lost') 'lost',
          ].join(' · '),
          style: ArkaType.sub,
        ),
        if (valid != null || q.requirementChanged)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(spacing: 6, runSpacing: 4, children: [
              if (valid != null) ArkaTag(valid.text, status: valid.status, small: true),
              if (q.requirementChanged) const ArkaTag('Requirement changed since', status: ArkaStatus.cust, small: true),
            ]),
          ),
      ]),
      trailing: requote ? ArkaButton('Re-quote', kind: ArkaButtonKind.tint, small: true, onPressed: () => openQuoteTask(context, v.page)) : null,
    );
  }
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
        for (final b in page.visits) _visitCell(context, ref, b),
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
