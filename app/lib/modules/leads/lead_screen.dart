import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The lead page: who and how they pay, the interest dots with their lines, the stage, the next step,
/// help, visits and technical checks, the customer's details, the requirement and quotes, the history,
/// and the actions (log a call, add a note, book or move a visit, ask for help, a technical check, the
/// requirement, give to an executive, Won, Later, Lost). Each action is one of the database's functions.
class LeadScreen extends ConsumerWidget {
  const LeadScreen({super.key, required this.leadId, this.callId});

  final String leadId;

  /// `call_records.id` from `/leads/<id>?call=<id>`: the call whose outcome sheet opens with the page
  /// (a notification, My Day's calls to log). Build 14 wires it into the page.
  final String? callId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(leadPageProvider(leadId));
    Future<void> refresh() async {
      ref.invalidate(leadPageProvider(leadId));
      try {
        await ref.read(leadPageProvider(leadId).future);
      } catch (_) {
        // the page shows the error itself
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lead'),
        actions: [
          IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: refresh),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: async.when(
          loading: () => const LoadingList(text: 'Opening the lead'),
          error: (e, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [Note(icon: Icons.wifi_off_rounded, text: LeadsRepository.explain(e), gold: true)],
          ),
          data: (page) => page == null
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [Note(icon: Icons.info_outline, text: 'This lead is not there, or it is not yours to see.', gold: true)],
                )
              : _LeadBody(page: page),
        ),
      ),
    );
  }
}

class _LeadBody extends ConsumerWidget {
  const _LeadBody({required this.page});

  final LeadPage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final lead = page.lead;
    final work = rights.canWork;

    final main = <Widget>[
      _Header(page: page, staff: staff, meId: meId),
      if (work) _QuickActions(page: page, meId: meId),
      if (!work && rights.onlySiteChecks)
        const Note(icon: Icons.info_outline, text: 'You see this lead for a technical check: the address and your check.'),
      if (!rights.onlySiteChecks) _InterestCard(lead: lead),
      _StageCard(lead: lead),
      ..._nextStep(context, ref, staff, rights, meId),
      ..._help(context, staff, work, meId),
      ..._visits(context, ref, staff, rights, meId),
      ..._checks(context, ref, staff, work, meId),
      ..._customer(context),
      if (!rights.onlySiteChecks) ..._requirement(context, staff, work),
      if (!rights.onlySiteChecks) ..._quotes(context, staff, work),
      ..._move(context, rights),
    ];
    final history = rights.onlySiteChecks ? const <Widget>[] : _history(staff);

    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 900) {
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          children: [...main, ...history],
        );
      }
      final side = box.maxWidth > 1400 ? (box.maxWidth - 1400) / 2 : 0.0;
      return Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 3,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 32), children: main),
          ),
          Expanded(
            flex: 2,
            child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 32), children: history),
          ),
        ]),
      );
    });
  }

  // ------------------------------------------------------------------ next step

  List<Widget> _nextStep(BuildContext context, WidgetRef ref, StaffDirectory staff, LeadRights rights, String? meId) {
    final lead = page.lead;
    final work = rights.canWork;
    return [
      const SectionLabel('Next step'),
      Group(children: [
        if (page.tasks.isEmpty)
          LeadCell(
            icon: Icons.event_busy_outlined,
            tile: lead.isOpen ? ArkaColors.goldSoft : ArkaColors.waitBg,
            iconColor: lead.isOpen ? ArkaColors.goldInk : ArkaColors.wait,
            title: lead.isOpen ? 'Nothing planned' : 'Nothing open',
            lines: [if (lead.isOpen) const SubLine('Log a call or add a note with the next step.')],
          ),
        for (final t in page.tasks) _taskCell(context, ref, t, staff, rights, meId, work),
      ]),
    ];
  }

  Widget _taskCell(BuildContext context, WidgetRef ref, LeadTask t, StaffDirectory staff, LeadRights rights, String? meId, bool work) {
    final lead = page.lead;
    final late = OfficeTime.late(t.dueAt);
    final (IconData icon, Color tile, Color fg) = switch (t.filterGroup ?? '') {
      'calls' => (Icons.call_outlined, ArkaColors.okBg, ArkaColors.ok),
      'visits' => (Icons.home_work_outlined, ArkaColors.outBg, ArkaColors.out),
      'quotes' => (Icons.request_quote_outlined, ArkaColors.mint, ArkaColors.tintDark),
      'money' => (Icons.currency_rupee, ArkaColors.goldSoft, ArkaColors.goldInk),
      _ => (Icons.task_alt, ArkaColors.waitBg, ArkaColors.wait),
    };
    final who = t.ownerId == null ? 'office queue, nobody yet' : (t.ownerId == meId ? 'you' : staff.nameOf(t.ownerId));
    final visit = t.refTable == 'survey_bookings' ? firstOr(page.visits, (v) => v.id == t.refId) : null;
    final check = t.refTable == 'site_checks' ? firstOr(page.checks, (c) => c.id == t.refId) : null;
    Widget? action;
    if (work && t.isCall) {
      action = RowAction('Log the call', onPressed: () => openCallOutcome(context, page, task: t));
    } else if (work && visit != null && visit.isOpen && (rights.canAssign || visit.executiveId == meId)) {
      action = RowAction(t.kind == 'assign_visit' ? 'Assign' : 'Change', onPressed: () => openBookVisit(context, page, booking: visit));
    } else if (check != null && check.isOpen && (work || check.installerId == meId)) {
      action = RowAction('Move', onPressed: () => moveSiteCheck(context, ref, page, check, reasonNeeded: check.installerId == meId));
    } else if (work && t.closesByHand) {
      action = RowAction('Close', onPressed: () => closeTaskByHand(context, ref, page, t));
    }
    return LeadCell(
      icon: icon,
      tile: tile,
      iconColor: fg,
      title: shortStep(t.title, lead.name),
      lines: [
        Text.rich(TextSpan(style: const TextStyle(fontSize: 13, height: 1.35, color: ArkaColors.ink2), children: [
          if (late != null) TextSpan(text: late, style: const TextStyle(color: ArkaColors.late, fontWeight: FontWeight.w600)) else TextSpan(text: OfficeTime.dayAndTime(t.dueAt)),
          TextSpan(text: ', $who'),
        ])),
        if ((t.reason ?? '').isNotEmpty) SubLine(t.reason!),
      ],
      trailing: action,
    );
  }

  // ------------------------------------------------------------------ help

  List<Widget> _help(BuildContext context, StaffDirectory staff, bool work, String? meId) {
    final lead = page.lead;
    final open = page.openHelp;
    final helper = lead.telecallerName ?? staff.nameOf(lead.telecallerId, nobody: 'Anjali');
    if (open != null) {
      return [
        const SectionLabel('Help'),
        Group(children: [
          LeadCell(
            icon: Icons.support_agent,
            tile: ArkaColors.outBg,
            iconColor: ArkaColors.out,
            title: '${staff.nameOf(open.toStaff)} is trying',
            lines: [
              SubLine('"${open.message}"', italic: true),
              if (open.asks.isNotEmpty) SubLine(open.asks.map((a) => LeadWords.of(LeadWords.helpAsks, a)).join(', ')),
              SubLine('Asked by ${staff.nameOf(open.fromStaff)}, ${OfficeTime.dayAndTime(open.createdAt)}. The calls of whoever asked wait while she tries.'),
            ],
          ),
        ]),
      ];
    }
    if (!work || !lead.isOpen) return const [];
    final mine = lead.telecallerId == meId;
    return [
      const SizedBox(height: 12),
      Group(children: [
        LeadCell(
          icon: Icons.support_agent,
          tile: ArkaColors.outBg,
          iconColor: ArkaColors.out,
          title: mine ? 'Ask someone to help' : 'Ask $helper to help',
          lines: [SubLine(mine ? 'Anyone in the team can be asked; the lead stays yours' : 'She tries from the office number; the lead stays yours')],
          trailing: chevron,
          onTap: () => openHelpAsk(context, page),
        ),
      ]),
    ];
  }

  // ------------------------------------------------------------------ visits and technical checks

  List<Widget> _visits(BuildContext context, WidgetRef ref, StaffDirectory staff, LeadRights rights, String? meId) {
    if (page.visits.isEmpty) return const [];
    return [
      const SectionLabel('Survey visit'),
      Group(children: [
        for (final v in page.visits.take(4))
          LeadCell(
            icon: Icons.home_work_outlined,
            tile: v.isOpen ? ArkaColors.outBg : ArkaColors.waitBg,
            iconColor: v.isOpen ? ArkaColors.out : ArkaColors.wait,
            title: v.executiveId == null ? 'Visit, no executive yet' : 'Visit with ${v.executiveId == meId ? 'you' : staff.nameOf(v.executiveId)}',
            lines: [
              SubLine('${OfficeTime.dayAndTime(v.visitAt)}, ${LeadWords.of(LeadWords.slots, v.slot).toLowerCase()}${v.exactTime == null ? ', time not fixed' : ''}'),
              SubLine(
                [
                  LeadWords.of(LeadWords.visitStatuses, v.status),
                  if (v.overCap && v.status == 'pencilled') 'over the comfortable number, the executive accepts it',
                  if (v.executiveId == null && v.isOpen && v.assignBy != null) 'assign by ${OfficeTime.dayAndTime(v.assignBy!)}',
                  if ((v.outcomeNote ?? '').isNotEmpty) v.outcomeNote!,
                ].join(', '),
                color: v.status == 'pencilled' ? ArkaColors.cust : ArkaColors.ink2,
              ),
            ],
            trailing: _visitActions(context, ref, v, rights, meId),
          ),
      ]),
    ];
  }

  Widget? _visitActions(BuildContext context, WidgetRef ref, VisitBooking v, LeadRights rights, String? meId) {
    if (!rights.canWork || !v.isOpen) return null;
    final canMove = rights.canAssign || v.executiveId == meId;
    final canConfirm = v.status == 'pencilled' && v.executiveId != null && (v.executiveId == meId || (!v.overCap && rights.canAssign));
    if (!canMove && !canConfirm) return null;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      if (canConfirm) RowAction('Confirm', onPressed: () => confirmVisit(context, ref, page, v)),
      if (canMove) RowAction('Change', onPressed: () => openBookVisit(context, page, booking: v)),
    ]);
  }

  List<Widget> _checks(BuildContext context, WidgetRef ref, StaffDirectory staff, bool work, String? meId) {
    final lead = page.lead;
    final canAsk = work && lead.isOpen;
    if (page.checks.isEmpty && !canAsk) return const [];
    return [
      const SectionLabel('Technical checks'),
      Group(children: [
        for (final c in page.checks)
          LeadCell(
            icon: Icons.engineering,
            tile: c.isOpen ? ArkaColors.custBg : ArkaColors.waitBg,
            iconColor: c.isOpen ? ArkaColors.cust : ArkaColors.wait,
            title: '${c.installerId == meId ? 'You' : staff.nameOf(c.installerId)}, ${OfficeTime.dayAndTime(c.checkAt)}',
            lines: [
              if (c.what.isNotEmpty) SubLine(c.what.map((w) => LeadWords.of(LeadWords.checkWhat, w)).join(', ')),
              if ((c.note ?? '').isNotEmpty) SubLine('"${c.note}"', italic: true),
              SubLine(
                c.status == 'asked'
                    ? 'Asked by ${staff.nameOf(c.askedBy)}'
                    : c.status == 'cancelled'
                        ? 'Cancelled'
                        : [
                            LeadWords.of(LeadWords.checkResults, c.result),
                            if ((c.changes ?? '').isNotEmpty) c.changes!,
                            if ((c.resultNote ?? '').isNotEmpty) c.resultNote!,
                          ].join(': '),
                color: c.result == 'not_feasible' ? ArkaColors.late : ArkaColors.ink2,
                bold: c.status == 'done',
              ),
            ],
            trailing: c.isOpen && (work || c.installerId == meId)
                ? RowAction('Move', onPressed: () => moveSiteCheck(context, ref, page, c, reasonNeeded: c.installerId == meId))
                : null,
          ),
        if (canAsk)
          LeadCell(
            icon: Icons.engineering,
            tile: ArkaColors.custBg,
            iconColor: ArkaColors.cust,
            title: 'Ask for a technical check',
            lines: const [SubLine("When the roof or the customer's request needs an installer's eye before the quote")],
            trailing: chevron,
            onTap: () => openSiteCheck(context, page),
          ),
      ]),
    ];
  }

  // ------------------------------------------------------------------ customer

  List<Widget> _customer(BuildContext context) {
    final lead = page.lead;
    final house = [
      if (lead.ownHouse == true) 'Own house',
      if (lead.ownHouse == false) 'Rented, not a fit for now',
      if (lead.floors != null) '${lead.floors} floors',
      if (lead.roofType != null) LeadWords.of(LeadWords.roofs, lead.roofType),
      if (lead.shadowFreeSqft != null) '${lead.shadowFreeSqft} sq ft shadow-free',
    ];
    final connection = [
      if (lead.phase != null) '${LeadWords.of(LeadWords.phases, lead.phase)} phase',
      if (lead.sanctionedKw != null) '${plainNumber(lead.sanctionedKw)} kW sanctioned',
      if ((lead.connectionType ?? '').isNotEmpty) lead.connectionType!,
      if ((lead.nameOnBill ?? '').isNotEmpty) 'bill in the name of ${lead.nameOnBill}',
      if (lead.namesMatch == false) 'names do not match',
    ];
    final bill = [
      if (lead.monthlyBill != null) 'Bill ${rupees(lead.monthlyBill)} a month',
      if (lead.monthlyUnits != null) 'about ${lead.monthlyUnits} units',
    ];
    final decides = [
      if (lead.decidesBy != null) 'decides by ${OfficeTime.date(lead.decidesBy!)}',
      if (lead.wantedBy != null) 'wants it by ${OfficeTime.date(lead.wantedBy!)}',
    ];
    final source = [
      LeadWords.of(LeadWords.sources, lead.source),
      if ((lead.campaign ?? '').isNotEmpty) lead.campaign!,
      if ((lead.ad ?? '').isNotEmpty) lead.ad!,
    ];
    return [
      const SectionLabel('Customer'),
      Group(children: [
        LeadCell(
          icon: Icons.place_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: (lead.address ?? '').isNotEmpty ? lead.address! : (lead.area ?? 'No address yet'),
          lines: [if (house.isNotEmpty) SubLine(house.join(', '))],
        ),
        for (var i = 0; i < lead.phones.length; i++)
          LeadCell(
            icon: Icons.call_outlined,
            tile: ArkaColors.waitBg,
            iconColor: ArkaColors.wait,
            title: showPhone(lead.phones[i]),
            lines: [SubLine(i == 0 ? 'Main number' : 'Another number')],
            trailing: _CopyButton(text: lead.phones[i]),
          ),
        if ((lead.secondContactPhone ?? '').isNotEmpty || (lead.secondContactName ?? '').isNotEmpty)
          LeadCell(
            icon: Icons.person_outline,
            tile: ArkaColors.waitBg,
            iconColor: ArkaColors.wait,
            title: lead.secondContactName ?? 'Second contact',
            lines: [SubLine(lead.secondContactPhone == null ? 'No number' : showPhone(lead.secondContactPhone!))],
            trailing: lead.secondContactPhone == null ? null : _CopyButton(text: lead.secondContactPhone!),
          ),
        LeadCell(
          icon: Icons.bolt_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: [lead.discom ?? 'DISCOM not asked yet', if ((lead.consumerNo ?? '').isNotEmpty) 'consumer ${lead.consumerNo}'].join(', '),
          lines: [if (connection.isNotEmpty) SubLine(connection.join(', '))],
        ),
        LeadCell(
          icon: Icons.receipt_long_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: bill.isEmpty ? 'Bill not asked yet' : bill.join(', '),
          lines: [
            if (lead.suggestedKw != null) SubLine('About ${plainNumber(lead.suggestedKw)} kW fits, from the units and the roof'),
            if (lead.fit != null) SubLine('Qualifying result: ${LeadWords.plain(lead.fit!)}'),
          ],
        ),
        LeadCell(
          icon: Icons.groups_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: (lead.decider ?? '').isNotEmpty ? 'Decides: ${lead.decider}' : 'Who decides: not asked yet',
          lines: [
            if (decides.isNotEmpty) SubLine(decides.join(', ')),
            if ((lead.wants ?? '').isNotEmpty) SubLine('Wants: ${lead.wants}'),
          ],
        ),
        LeadCell(
          icon: Icons.campaign_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: source.join(', '),
          lines: [
            if (lead.createdAt != null) SubLine('Came in ${OfficeTime.dayAndTime(lead.createdAt!)}'),
            if ((lead.referrerName ?? '').isNotEmpty) SubLine('Referred by ${lead.referrerName}'),
          ],
        ),
      ]),
    ];
  }

  // ------------------------------------------------------------------ requirement and quotes

  static const _how = {'call': 'on the call', 'visit': 'at the visit', 'whatsapp': 'from WhatsApp', 'office': 'in the office'};

  List<Widget> _requirement(BuildContext context, StaffDirectory staff, bool work) {
    final lead = page.lead;
    final canEdit = work && (lead.isOpen || lead.status == 'later');
    final lines = page.activeLines;
    return [
      LabelRow(
        'Requirement, one quote per line',
        action: canEdit ? 'Add a line' : null,
        onTap: () => openRequirement(context, page),
      ),
      Group(children: [
        if (lines.isEmpty)
          LeadCell(
            icon: Icons.list_alt_outlined,
            title: 'No requirement yet',
            lines: const [SubLine('Add a line when the customer says what they want, before or after the survey')],
            onTap: canEdit ? () => openRequirement(context, page) : null,
          ),
        for (final l in lines)
          LeadCell(
            icon: Icons.list_alt_outlined,
            title: l.name,
            lines: [
              if (l.summary.isNotEmpty) SubLine(l.summary),
              SubLine([
                '${staff.nameOf(l.updatedBy ?? l.madeBy)} ${_how[l.madeHow] ?? ''}'.trim(),
                if (l.updatedAt != null) OfficeTime.date(OfficeTime.wall(l.updatedAt!)),
                'version ${l.version}',
              ].join(', ')),
              Wrap(spacing: 6, runSpacing: 4, children: [
                Pill(LeadWords.of(LeadWords.basis, l.basis),
                    fg: l.basis == 'measured' ? ArkaColors.ok : ArkaColors.wait, bg: l.basis == 'measured' ? ArkaColors.okBg : ArkaColors.waitBg),
                for (final n in l.notInList) Pill('$n not in our list', fg: ArkaColors.cust, bg: ArkaColors.custBg),
              ]),
            ],
            trailing: canEdit ? chevron : null,
            onTap: canEdit ? () => openRequirement(context, page, line: l) : null,
          ),
      ]),
      if (lines.isNotEmpty) const Caption('Tap a line to see or change every field. Every version is kept; quotes use the latest.'),
    ];
  }

  List<Widget> _quotes(BuildContext context, StaffDirectory staff, bool work) {
    final lead = page.lead;
    final canTask = work && (lead.isOpen || lead.status == 'later');
    return [
      LabelRow('Quotes', action: canTask ? 'Make a quote task' : null, onTap: () => openQuoteTask(context, page)),
      Group(children: [
        if (page.quotes.isEmpty)
          const LeadCell(
            icon: Icons.request_quote_outlined,
            title: 'No quote yet',
            lines: [SubLine('Quotes are made in Quote Maker (sprint 3f). A quote task asks for one now.')],
          ),
        for (final q in page.quotes)
          LeadCell(
            icon: Icons.request_quote_outlined,
            tile: q.status == 'lost' ? ArkaColors.waitBg : ArkaColors.okBg,
            iconColor: q.status == 'lost' ? ArkaColors.wait : ArkaColors.ok,
            title: [
              q.label,
              if (q.systemKw != null) '${plainNumber(q.systemKw)} kW',
              if ((q.kit ?? '').isNotEmpty) q.kit!,
            ].join(', '),
            lines: [
              SubLine([
                if (q.isEstimate) 'Estimate, before survey',
                LeadWords.of(LeadWords.quoteStatuses, q.status),
                if (q.sentAt != null) 'sent ${OfficeTime.dayAndTime(q.sentAt!)} ${LeadWords.sentHow[q.sentHow] ?? ''}'.trim(),
                if (q.sentBy != null) 'by ${staff.nameOf(q.sentBy)}',
                if (q.netCost != null) '${rupees(q.netCost)} after the subsidy',
                if (q.discount > 0) 'discount ${rupees(q.discount)}',
              ].join(', ')),
              if (q.requirementChanged) const Pill('Requirement changed since this quote', fg: ArkaColors.cust, bg: ArkaColors.custBg),
            ],
            trailing: q.price == null ? null : Text(rupees(q.price), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
      ]),
    ];
  }

  // ------------------------------------------------------------------ move this lead

  List<Widget> _move(BuildContext context, LeadRights rights) {
    final lead = page.lead;
    if (lead.status == 'won' || page.jobs.isNotEmpty) {
      return [
        const SectionLabel('Job'),
        Group(children: [
          for (final j in page.jobs)
            LeadCell(
              icon: Icons.work_outline,
              tile: ArkaColors.goldSoft,
              iconColor: ArkaColors.goldInk,
              title: 'Job ${j.jobNo}',
              lines: [SubLine(j.state == 'cancelled' ? 'Cancelled' : (j.state == 'cancel_asked' ? 'Cancel asked' : LeadWords.plain(j.stage ?? 'booking')))],
              trailing: chevron,
              onTap: () => context.go('/jobs/${j.id}'),
            ),
          if (page.jobs.isEmpty) const LeadCell(icon: Icons.work_outline, title: 'Won', lines: [SubLine('The job is not yours to see.')]),
        ]),
      ];
    }
    if (!rights.canWork || lead.isClosed) return const [];
    return [
      const SectionLabel('Move this lead'),
      Group(children: [
        LeadCell(
          icon: Icons.currency_rupee,
          tile: ArkaColors.goldSoft,
          iconColor: ArkaColors.goldInk,
          title: 'Token received, make the job',
          titleColor: ArkaColors.tintDark,
          lines: const [SubLine('Price, how they pay, the token and its receipt')],
          trailing: chevron,
          onTap: () => openWon(context, page),
        ),
        LeadCell(
          icon: Icons.snooze_outlined,
          tile: ArkaColors.waitBg,
          iconColor: ArkaColors.wait,
          title: lead.status == 'later' ? 'Change the Later date' : 'Later, until a date',
          lines: const [SubLine('No calls until then; one call on the date')],
          trailing: chevron,
          onTap: () => openLater(context, page),
        ),
        LeadCell(
          icon: Icons.thumb_down_alt_outlined,
          tile: ArkaColors.lateBg,
          iconColor: ArkaColors.late,
          title: 'Lost, with a reason',
          titleColor: ArkaColors.late,
          lines: const [SubLine('From the list, or type it in. Not a fit is here too.')],
          trailing: chevron,
          onTap: () => openLost(context, page),
        ),
        if (rights.canAssign)
          LeadCell(
            icon: Icons.person_add_alt_outlined,
            tile: ArkaColors.custBg,
            iconColor: ArkaColors.cust,
            title: lead.ownerId == null ? 'Give to an executive' : 'Give to someone else',
            lines: const [SubLine('With the first task: a call to understand, the quote, or a visit')],
            trailing: chevron,
            onTap: () => openAssign(context, page),
          ),
      ]),
      const Caption('Only Anjali and Shravan assign leads. Help does not move a lead: it stays with whoever works it.'),
    ];
  }

  // ------------------------------------------------------------------ history

  List<Widget> _history(StaffDirectory staff) {
    final rows = <Widget>[];
    String? day;
    for (final t in page.timeline) {
      final d = OfficeTime.dayLabel(t.at);
      if (d != day) {
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(d, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.ink2)),
        ));
        day = d;
      }
      rows.add(_HistoryLine(line: t, staff: staff));
    }
    return [
      const LabelRow('History', note: 'Newest first'),
      Group(children: rows.isEmpty ? const [LeadCell(icon: Icons.history, title: 'Nothing yet')] : rows),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.page, required this.staff, required this.meId});

  final LeadPage page;
  final StaffDirectory staff;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    final lead = page.lead;
    final owner = lead.ownerId == null
        ? 'nobody works it yet'
        : (lead.ownerId == meId ? 'yours' : 'with ${lead.ownerName ?? staff.nameOf(lead.ownerId)}');
    final line = [
      if ((lead.area ?? '').isNotEmpty) lead.area!,
      owner,
      if (lead.telecallerId != null && lead.telecallerId != lead.ownerId)
        'telecaller ${lead.telecallerName ?? staff.nameOf(lead.telecallerId)}',
    ].join(' · ');
    final helpers = [for (final id in page.helperIds) if (id != lead.ownerId) staff.nameOf(id)];
    final standing = [
      lead.dotsGrey ? 'Not a fit' : lead.dotsWord,
      lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage),
      if (lead.status == 'later' && lead.reviveOn != null)
        'Later until ${OfficeTime.date(lead.reviveOn!)}'
      else
        LeadWords.of(LeadWords.statuses, lead.status),
    ].join(' · ');
    final phone = lead.mainPhone;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Initials(lead.name, size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lead.name, style: const TextStyle(fontSize: 26, height: 1.2, fontWeight: FontWeight.w700, letterSpacing: -0.6)),
            const SizedBox(height: 2),
            Text(line, style: const TextStyle(fontSize: 14, color: ArkaColors.ink2)),
            const SizedBox(height: 6),
            Row(children: [
              Dots(lead.dots, size: 8),
              const SizedBox(width: 8),
              Flexible(child: Text(standing, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 4),
            PayWayText(lead.payWay, bank: lead.loanBank, size: 14),
            if (phone != null)
              Row(children: [
                Text(showPhone(phone), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.3)),
                _CopyButton(text: phone),
              ]),
            if (helpers.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('Helping: ${helpers.join(', ')}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (lead.isHot) hotPill,
              if (lead.temperature == 'warm') const Pill('Warm', fg: ArkaColors.cust, bg: ArkaColors.custBg),
              if (lead.temperature == 'cold') const Pill('Cold', fg: ArkaColors.out, bg: ArkaColors.outBg),
              Pill(LeadWords.of(LeadWords.sources, lead.source), fg: ArkaColors.wait, bg: ArkaColors.waitBg),
              if (!lead.isOpen) statusPill(lead),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.page, required this.meId});

  final LeadPage page;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    final lead = page.lead;
    final canBook = !lead.isClosed && (firstOr(page.visits, (v) => v.isOpen) != null || !page.visits.any((v) => v.status == 'met'));
    final canHelp = lead.isOpen && page.openHelp == null;
    final movable = firstOr(page.visits, (v) => v.isOpen);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Row(children: [
        _Quick(icon: Icons.call_outlined, label: 'Log a call', onTap: () => openCallOutcome(context, page)),
        _Quick(icon: Icons.sticky_note_2_outlined, label: 'Add a note', onTap: () => openNote(context, page)),
        _Quick(
          icon: Icons.event_outlined,
          label: movable == null ? 'Book a visit' : 'Move the visit',
          onTap: canBook ? () => openBookVisit(context, page, booking: movable) : null,
        ),
        _Quick(icon: Icons.support_agent, label: 'Ask for help', onTap: canHelp ? () => openHelpAsk(context, page) : null),
      ]),
    );
  }
}

class _Quick extends StatelessWidget {
  const _Quick({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: ArkaColors.card,
          borderRadius: BorderRadius.circular(ArkaRadius.button),
          child: InkWell(
            borderRadius: BorderRadius.circular(ArkaRadius.button),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Column(children: [
                Icon(icon, size: 22, color: on ? ArkaColors.tint : ArkaColors.ink3),
                const SizedBox(height: 4),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: on ? ArkaColors.tintDark : ArkaColors.ink3)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _InterestCard extends StatelessWidget {
  const _InterestCard({required this.lead});

  final LeadRow lead;

  @override
  Widget build(BuildContext context) {
    final adds = lead.dotsAdds.length;
    final takes = lead.dotsTakes.length;
    final sum = adds - takes;
    final pill = switch (lead.dots) {
      >= 4 => const (ArkaColors.ok, ArkaColors.okBg),
      3 => const (ArkaColors.tintDark, ArkaColors.mint),
      2 => const (ArkaColors.cust, ArkaColors.custBg),
      _ => const (ArkaColors.wait, ArkaColors.waitBg),
    };
    return LeadCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('Interest', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
          Dots(lead.dots, size: 9),
          const Spacer(),
          Pill(lead.dotsGrey ? 'Not a fit' : lead.dotsWord, fg: pill.$1, bg: pill.$2),
        ]),
        if (lead.dotsGrey)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: SubLine('Not a fit (rented, a roof that cannot take the panels, or outside the area): 0 dots, whatever else is true.'),
          )
        else ...[
          if (adds > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.ink2), children: [
                const TextSpan(text: 'Adds a dot each: ', style: TextStyle(fontWeight: FontWeight.w600, color: ArkaColors.tintDark)),
                TextSpan(text: lead.dotsAdds.join(' · ')),
              ])),
            ),
          if (takes > 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text.rich(TextSpan(style: const TextStyle(fontSize: 13, height: 1.4, color: ArkaColors.cust), children: [
                const TextSpan(text: 'Takes one away: ', style: TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: lead.dotsTakes.join(' · ')),
              ])),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: SubLine(
              adds == 0 && takes == 0
                  ? 'Nothing counted yet. Only what happened counts.'
                  : '$adds ${adds == 1 ? 'adds' : 'add'}, $takes ${takes == 1 ? 'takes' : 'take'} away: ${lead.dots}'
                      '${sum > 5 ? ', the most it shows' : sum < 0 ? ', the least it shows' : ''}',
              color: ArkaColors.ink3,
            ),
          ),
        ],
      ]),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({required this.lead});

  final LeadRow lead;

  @override
  Widget build(BuildContext context) {
    final pos = lead.stagePosition;
    final won = lead.status == 'won';
    final closing = switch (lead.status) {
      'later' => 'Later until ${lead.reviveOn == null ? 'a date' : OfficeTime.date(lead.reviveOn!)}'
          '${(lead.closeReason ?? '').isNotEmpty ? ': ${lead.closeReason}' : ''}. No calls until then; the call is due that day at 11 am.',
      'lost' => 'Lost: ${lead.closeReason ?? 'no reason given'}'
          '${(lead.competitor ?? '').isNotEmpty ? '. Went with ${lead.competitor}${lead.competitorPrice != null ? ' at ${rupees(lead.competitorPrice)}' : ''}' : ''}.',
      'not_a_fit' => 'Not a fit: ${lead.closeReason ?? 'no reason given'}.',
      'won' => lead.wonAt == null ? 'Won.' : 'Won ${OfficeTime.dayAndTime(lead.wonAt!)}.',
      _ => null,
    };
    return LeadCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('${lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage)} · stage $pos of 6',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
          statusPill(lead),
        ]),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < LeadWords.stageOrder.length; i++)
            Expanded(child: _StageDot(label: LeadWords.stages[LeadWords.stageOrder[i]]!, done: won || i + 1 < pos, now: !won && i + 1 == pos)),
        ]),
        if (closing != null) Padding(padding: const EdgeInsets.only(top: 12), child: SubLine(closing)),
      ]),
    );
  }
}

class _StageDot extends StatelessWidget {
  const _StageDot({required this.label, required this.done, required this.now});

  final String label;
  final bool done;
  final bool now;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? ArkaColors.tint : (now ? ArkaColors.gold : ArkaColors.card),
          border: done || now ? null : Border.all(color: ArkaColors.sep, width: 2),
        ),
        child: done ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
      ),
      const SizedBox(height: 6),
      Text(label,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, height: 1.25, fontWeight: now ? FontWeight.w700 : FontWeight.w500, color: now ? ArkaColors.ink : ArkaColors.ink2)),
    ]);
  }
}

class _HistoryLine extends StatelessWidget {
  const _HistoryLine({required this.line, required this.staff});

  final TimelineLine line;
  final StaffDirectory staff;

  @override
  Widget build(BuildContext context) {
    final t = line;
    final (IconData icon, Color tile, Color fg) = switch (t.kind) {
      'call' => (Icons.call_outlined, t.result == 'talked' ? ArkaColors.okBg : ArkaColors.waitBg, t.result == 'talked' ? ArkaColors.ok : ArkaColors.wait),
      'note' => (Icons.sticky_note_2_outlined, ArkaColors.mint, ArkaColors.tintDark),
      'visit' || 'survey' => (Icons.home_work_outlined, ArkaColors.outBg, ArkaColors.out),
      'site_check' => (Icons.engineering, ArkaColors.custBg, ArkaColors.cust),
      'requirement' => (Icons.list_alt_outlined, ArkaColors.mint, ArkaColors.tintDark),
      'quote' => (Icons.request_quote_outlined, ArkaColors.okBg, ArkaColors.ok),
      'stage' => (Icons.flag_outlined, ArkaColors.goldSoft, ArkaColors.goldInk),
      'status' => (Icons.swap_horiz, ArkaColors.waitBg, ArkaColors.wait),
      'assigned' => (Icons.person_add_alt_outlined, ArkaColors.custBg, ArkaColors.cust),
      'help' => (Icons.support_agent, ArkaColors.outBg, ArkaColors.out),
      'won' => (Icons.emoji_events_outlined, ArkaColors.goldSoft, ArkaColors.goldInk),
      'created' => (Icons.fiber_new_outlined, ArkaColors.goldSoft, ArkaColors.goldInk),
      'task' => (Icons.task_alt, ArkaColors.okBg, ArkaColors.ok),
      _ => (Icons.edit_outlined, ArkaColors.waitBg, ArkaColors.wait),
    };
    final picks = [
      for (final tag in t.tags) LeadWords.of(LeadWords.tags, tag),
      if (t.kind == 'call' && t.verified == false) 'not verified',
    ];
    final who = t.byStaff == null ? 'Arka' : staff.nameOf(t.byStaff, nobody: 'Someone');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(color: tile, borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 16, color: fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.summary, style: const TextStyle(fontSize: 14.5, height: 1.3)),
            if (picks.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: SubLine(picks.join(', '))),
            if ((t.note ?? '').isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 3), child: SubLine('"${t.note}"', italic: true, color: ArkaColors.ink)),
            if (t.nextStepAt != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: SubLine('Next step: ${OfficeTime.dayAndTime(t.nextStepAt!)}', color: ArkaColors.tintDark),
              ),
          ]),
        ),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(who, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          Text(OfficeTime.clock(OfficeTime.wall(t.at)), style: const TextStyle(fontSize: 12, color: ArkaColors.ink2)),
        ]),
      ]),
    );
  }
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Copy the number',
      icon: const Icon(Icons.content_copy, size: 18, color: ArkaColors.tint),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: text));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${showPhone(text)} copied.')));
        }
      },
    );
  }
}
