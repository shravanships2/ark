import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_after_visit.dart' show LeadBrief;
import 'lead_cant_today.dart';
import 'lead_icons.dart';
import 'lead_progress.dart';
import 'lead_rating.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// What every part of the lead page needs: the page, the clock, the team, the signed-in person and what
/// they may do here.
class LeadView {
  const LeadView({required this.page, required this.now, required this.staff, required this.rights, required this.meId, required this.settings});

  final LeadPage page;
  final DateTime now;
  final StaffDirectory staff;
  final LeadRights rights;
  final String? meId;
  final CrmSettings settings;

  LeadRow get lead => page.lead;

  /// Works the lead (lead_list.access full): every action. Otherwise read only. A database before Build 14
  /// sends no access: then the rights decide.
  bool get works => lead.access != null ? lead.access == 'full' : (rights.canWork && !rights.onlySiteChecks);

  /// Watch mode: read only, with Remind, Help when asked and Give to someone else.
  bool get watching => lead.isWatched;

  /// View everything (read only, Build 15): every screen and record, and no button that changes anything,
  /// not even Remind.
  bool get viewOnly => lead.isViewOnly || (lead.access == null && rights.viewsAll && !rights.canWork);

  String name(String? id, {String nobody = 'Nobody yet'}) => id == null ? nobody : staff.nameOf(id, nobody: nobody);

  /// The person who owns the next action (or the lead), for Remind.
  String get ownerName => name(page.nextTask?.ownerId ?? lead.ownerId, nobody: lead.ownerName ?? 'the owner');

  /// The name of whoever holds [task]: the directory's, else the one lead_list sends (note 28).
  String? whoHas(LeadTask task) {
    final id = task.ownerId;
    if (id == null) return null;
    final known = staff.byId(id)?.name;
    if (known != null) return known;
    if (id == lead.ownerId && lead.ownerName != null) return lead.ownerName;
    return lead.nextOwnerName;
  }
}

/// The words of the lead's status for its tag: On track, whose late work and how late ("Aryan, 2 days
/// late"), Waiting on customer, No next action, Help asked, Nurture, Lost, Disqualified, Won.
({String text, ArkaStatus status}) leadStatusTag(LeadView v) {
  final lead = v.lead;
  switch (lead.status) {
    case 'won':
      return (text: 'Won', status: ArkaStatus.ok);
    case 'lost':
      return (text: 'Lost', status: ArkaStatus.late);
    case 'not_a_fit':
      return (text: 'Disqualified', status: ArkaStatus.wait);
    case 'later':
      return (text: lead.reviveOn == null ? 'Nurture' : 'Nurture until ${OfficeTime.date(lead.reviveOn!, now: v.now)}', status: ArkaStatus.wait);
  }
  if (lead.helpOpen || v.page.openHelp != null) return (text: 'Help asked', status: ArkaStatus.out);
  final next = v.page.nextTask;
  if (next == null) return (text: 'No next action', status: ArkaStatus.cust);
  final tag = nextStatusTag(next, who: v.whoHas(next), now: v.now);
  return (text: tag.text, status: ArkaStatus.values.byName(tag.status));
}

/// Whose the lead is, in a phrase: "with Aryan", or "with Anjali" while it is with the telecaller (note 25:
/// no "not given yet"; the header names what is missing instead).
String ownerWords(LeadView v) {
  final lead = v.lead;
  final id = lead.ownerId;
  if (id != null) return 'with ${lead.ownerName ?? v.name(id)}';
  final tele = lead.telecallerName ?? v.name(lead.telecallerId, nobody: '');
  return tele.isEmpty ? 'with nobody yet' : 'with $tele';
}

/// "Still to ask: the bill, the DISCOM and how they pay": what the header names as missing (note 25).
String? missingLine(LeadView v) {
  final keys = headerMissing(v.page);
  return keys.isEmpty ? null : 'Still to ask: ${missingWords(keys)}';
}

/// The missing line under the header, in amber.
class MissingLine extends StatelessWidget {
  const MissingLine(this.v, {super.key, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final words = missingLine(v);
    if (words == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(words, style: (wide ? ArkaType.winSub : ArkaType.sub).copyWith(color: ArkaColors.cust, fontWeight: FontWeight.w500)),
    );
  }
}

/// "AG1042 · Sikandra · 4 kW on-grid · since 29 Oct": the lead code first (Build 20, note 151).
String leadFacts(LeadView v) {
  final lead = v.lead;
  return [
    if ((lead.code ?? '').isNotEmpty) lead.code!,
    if ((lead.area ?? '').isNotEmpty) lead.area!,
    if (systemWords(v.page) != null) systemWords(v.page)!,
    if (lead.createdAt != null) 'since ${OfficeTime.date(OfficeTime.wall(lead.createdAt!), now: v.now)}',
  ].join(' · ');
}

/// How they pay, with the rupee, in its colour: green once known, amber while not decided.
class PayWayMark extends StatelessWidget {
  const PayWayMark(this.lead, {super.key});

  final LeadRow lead;

  @override
  Widget build(BuildContext context) {
    final color = switch (lead.payWay) {
      'own_funds' || 'bank_loan' => ArkaColors.tintDark,
      'not_decided' => ArkaColors.cust,
      _ => ArkaColors.ink3,
    };
    final bank = (lead.loanBank ?? '').trim();
    final words = lead.payWay == 'not_asked' ? 'Payment not asked yet' : LeadWords.of(LeadWords.payWays, lead.payWay) + (lead.payWay == 'bank_loan' && bank.isNotEmpty ? ', $bank' : '');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(ArkaIcons.rupee, size: 12, color: color),
      const SizedBox(width: 2),
      Text(words, style: ArkaType.sub.copyWith(color: color, fontWeight: FontWeight.w600)),
    ]);
  }
}

/// "with Aryan", with Aryan's small avatar (dark when it is me).
class OwnerMark extends StatelessWidget {
  const OwnerMark(this.v, {super.key});

  final LeadView v;

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final id = lead.ownerId;
    final name = id == null ? (lead.telecallerName ?? v.name(lead.telecallerId, nobody: '')) : (lead.ownerName ?? v.name(id));
    final words = ownerWords(v);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (name.isNotEmpty) ...[
        ArkaAvatar(name, size: ArkaAvatarSize.xs, color: (id ?? lead.telecallerId) == v.meId ? ArkaAvatarColor.dark : null),
        const SizedBox(width: 5),
      ],
      Text(words, style: ArkaType.sub),
    ]);
  }
}

Widget _dot() => Text('·', style: ArkaType.sub);

/// The phone header: the customer's avatar and name, the facts line, and how they pay, the lead score and
/// whose it is under the name.
class LeadHeader extends StatelessWidget {
  const LeadHeader(this.v, {super.key});

  final LeadView v;

  static final TextStyle nameStyle = ArkaType.largeTitle.copyWith(fontSize: 26, height: 31 / 26, letterSpacing: -0.028 * 26);

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final status = leadStatusTag(v);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
      child: Row(children: [
        if (lead.hasProgress)
          LeadRing(name: lead.name, size: 64, parts: ringOf(lastTalkAt: lead.lastTalkAt, stage: lead.stage, visitState: lead.visitState, quoteNo: lead.quoteNo, status: lead.status))
        else
          ArkaAvatar(lead.name, size: ArkaAvatarSize.lg, color: ArkaAvatarColor.yellow),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lead.name, style: nameStyle),
            Text(leadFacts(v), style: ArkaType.sub),
            LeadBrief(v.page),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              PayWayMark(lead),
              _dot(),
              LeadScoreMark(hasRating: lead.hasRating, rating: lead.rating, dots: lead.dotsGrey ? 0 : lead.dots, emptyWords: 'No talk yet'),
              _dot(),
              OwnerMark(v),
              if (!lead.isOpen) ArkaTag(status.text, status: status.status, small: true),
            ]),
            MissingLine(v),
          ]),
        ),
      ]),
    );
  }
}

/// The won job line: "Won · Job 1043 · Installation", opening the job when this person may.
class JobLine extends StatelessWidget {
  const JobLine(this.v, {super.key, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final jobs = v.page.jobs;
    final cells = [
      for (final j in jobs)
        ArkaCell(
          leading: const ArkaTile(icon: LeadIcons.won, color: ArkaTileColor.yellow),
          title: ['Won', 'Job ${j.jobNo}', if (j.state == 'cancelled') 'Cancelled' else j.stageName ?? LeadWords.plain(j.stage ?? 'booking')].join(' · '),
          subtitle: j.canOpen ? (v.lead.wonAt == null ? null : 'Won ${OfficeTime.dayAndTime(v.lead.wonAt!, now: v.now)}') : 'The job is with the job team',
          chevron: j.canOpen,
          onTap: j.canOpen ? () => context.go('/jobs/${j.id}') : null,
        ),
      if (jobs.isEmpty) const ArkaCell(leading: ArkaTile(icon: LeadIcons.won, color: ArkaTileColor.yellow), title: 'Won', subtitle: 'The job is with the job team'),
    ];
    return ArkaGroup(margin: wide ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 16), children: cells);
  }
}

/// The four squares under the header: Call, WhatsApp, Log, Visit; in watch mode Remind and Give to.
class LeadQuickActions extends StatelessWidget {
  const LeadQuickActions(this.v, {super.key});

  final LeadView v;

  @override
  Widget build(BuildContext context) {
    final page = v.page;
    final lead = v.lead;
    if (!v.works) {
      final watch = [
        if (lead.isOpen && !v.viewOnly) ArkaQuickAction(icon: LeadIcons.remind, label: 'Remind', onTap: () => remindLead(context, page, owner: v.ownerName)),
        if (v.rights.canAssign && lead.status != 'won') ArkaQuickAction(icon: ArkaIcons.addPerson, label: 'Give to', onTap: () => openAssign(context, page)),
        if (lead.mainPhone != null) ArkaQuickAction(icon: LeadIcons.copy, label: 'Number', onTap: () => showNumberToDial(context, phone: lead.mainPhone!, name: lead.name)),
      ];
      if (watch.isEmpty) return const SizedBox.shrink();
      return ArkaQuickActions(columns: watch.length, children: watch);
    }
    final open = firstOr(page.visits, (v) => v.isOpen);
    // a square never sits dead: what it cannot do yet, it says
    return ArkaQuickActions(children: [
      ArkaQuickAction(icon: ArkaIcons.call, label: 'Call', onTap: () => callLead(context, page)),
      ArkaQuickAction(
        icon: ArkaIcons.whatsapp,
        label: 'WhatsApp',
        onTap: () {
          if (lead.mainPhone == null) {
            leadToast(context, noNumberWords);
          } else {
            whatsappLead(context, page);
          }
        },
      ),
      ArkaQuickAction(icon: LeadIcons.log, label: 'Log', onTap: () => openLog(context, page)),
      ArkaQuickAction(
        icon: LeadIcons.bookVisit,
        label: 'Visit',
        onTap: () {
          if (lead.isClosed) {
            leadToast(context, closedVisitWords(lead));
          } else {
            openBookVisit(context, page, booking: open);
          }
        },
      ),
    ]);
  }
}

/// The colour of a "where it stands" dot.
Color standColor(String tone) => switch (tone) {
      'ok' => ArkaColors.ok,
      'cust' => ArkaColors.tileYellow,
      'out' => ArkaColors.out,
      'late' => ArkaColors.late,
      _ => ArkaColors.ink3,
    };

/// The colour of a "where it stands" value: amber when it waits on the customer, red when it is late.
Color standValueColor(String tone) => switch (tone) {
      'cust' => ArkaColors.cust,
      'late' => ArkaColors.late,
      _ => ArkaColors.ink,
    };

/// Last contact and Waiting on, under the next action.
class StandLines extends StatelessWidget {
  const StandLines(this.lines, {super.key, this.gap = 9});

  final List<StandLine> lines;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < lines.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        Row(children: [
          ArkaDot(color: standColor(lines[i].tone)),
          const SizedBox(width: 10),
          // the label on one line, the value on the right with what room is left
          Text(lines[i].label, style: leadSub, softWrap: false),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              lines[i].value,
              textAlign: TextAlign.right,
              style: ArkaType.valueStrong.copyWith(fontSize: 14, height: 19 / 14, color: standValueColor(lines[i].tone)),
            ),
          ),
        ]),
      ],
    ]);
  }
}

/// The second button on the next action card (Build 19, solution section 24).
const String cantTodayWords = "Can't today";

/// The next action card, first on the page: the type's tile, when and what, the step in a few words, whose
/// (only when not yours), the step's button and Can't today, then where it stands. A closed lead shows how it
/// closed instead.
class NextActionCard extends StatelessWidget {
  const NextActionCard(this.v, {super.key, this.wide = false});

  final LeadView v;

  /// The Windows card (small buttons, the tiny line).
  final bool wide;

  static final TextStyle whenStyle = ArkaType.sectionTitle.copyWith(fontSize: 22, height: 28 / 22, letterSpacing: -0.02 * 22);

  @override
  Widget build(BuildContext context) {
    final page = v.page;
    final lead = v.lead;
    final task = page.nextTask;
    final stands = whereItStands(page, now: v.now, name: (id) => v.name(id));

    Widget top;
    if (task != null && (lead.isOpen || lead.isNurture)) {
      final tag = dueTag(task.dueAt, now: v.now);
      final owner = v.name(task.ownerId, nobody: 'the office queue');
      final cover = task.coverId == null ? null : v.name(task.coverId);
      final action = task.actionKey;
      final quote = task.kind == 'quote' || action == 'quote';
      final primary = switch (action) {
        'whatsapp' => ArkaButton('WhatsApp now', icon: ArkaIcons.whatsapp, small: wide, onPressed: () => whatsappLead(context, page)),
        // the task says make the quote, and so does its button (note 32)
        'quote' => ArkaButton(quoteButtonWords(page, task), icon: ArkaIcons.quotes, small: wide, onPressed: () => openMakeQuote(context, page, task: task, revise: task.isRevise ? currentQuote(page) : null)),
        _ => ArkaButton('Call now', icon: ArkaIcons.call, small: wide, onPressed: lead.mainPhone == null ? null : () => callLead(context, page, task: task.isCall ? task : null)),
      };
      // Build 19 (solution, section 24): the step's own button and Can't today; nothing else to pick
      final buttons = v.works
          ? [primary, ArkaButton(cantTodayWords, icon: ArkaIcons.clock, kind: ArkaButtonKind.tint, small: wide, onPressed: () => openCantToday(context, page, task))]
          : [if (lead.isOpen && !v.viewOnly) ArkaButton('Remind $owner', icon: LeadIcons.remind, kind: ArkaButtonKind.tint, small: wide, onPressed: () => remindLead(context, page, owner: owner))];
      final mine = task.ownerId != null && task.ownerId == v.meId;
      final whose = nextWhoseShort(task, owner: owner, cover: cover, mine: mine);
      top = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: ArkaEyebrow('Next action', color: ArkaColors.tint)),
          ArkaTag(tag.text, status: ArkaStatus.values.byName(tag.status)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          LeadTile.action(action).build(large: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nextWhen(task.dueAt, now: v.now), style: whenStyle),
              // "Call Pooja", and under it the step in a few words ("Follow-up 2 of 4 after the quote")
              Text(nextActionShort(task, lead), style: wide ? ArkaType.rowName : ArkaType.titleBold.copyWith(fontSize: 15, height: 20 / 15)),
              // where the quote stands (note 32): "Requirement saved, quote to send"
              if (quote)
                Text(quoteProgressWords(page, task), style: leadSub.copyWith(color: ArkaColors.tintDark, fontWeight: FontWeight.w600))
              else if (nextPurpose(task) != null)
                Text(nextPurpose(task)!, style: leadSub),
              if (wide && whose != null) Text(whose, style: ArkaType.tiny),
            ]),
          ),
        ]),
        if (!wide && whose != null) ...[
          const SizedBox(height: 8),
          Row(children: [
            if (task.ownerId != null && !mine) ...[
              ArkaAvatar(owner, size: ArkaAvatarSize.xs),
              const SizedBox(width: 6),
            ],
            Expanded(child: Text(whose, style: ArkaType.sub)),
          ]),
        ],
        if (buttons.isNotEmpty) ...[
          const SizedBox(height: 14),
          if (wide)
            Wrap(spacing: 8, runSpacing: 8, children: buttons)
          else
            // the quote's words are long: one button over the other, so neither is cut
            ArkaActions(columns: buttons.length == 1 || quote ? 1 : 2, children: buttons),
        ],
      ]);
    } else if (lead.isOpen) {
      top = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: ArkaEyebrow('Next action', color: ArkaColors.tint)),
          const ArkaTag('None', status: ArkaStatus.cust),
        ]),
        const SizedBox(height: 10),
        Text('Nothing planned', style: whenStyle),
        Text('Every lead has one next action. Set it, or close the lead.', style: ArkaType.sub),
        if (v.works) ...[
          const SizedBox(height: 14),
          ArkaButton('Set the next action', icon: ArkaIcons.visits, block: !wide, small: wide, onPressed: () => changeNextAction(context, page)),
        ],
      ]);
    } else {
      final (String title, String line, String type) = switch (lead.status) {
        'later' => (
            lead.reviveOn == null ? 'Nurture' : 'Nurture until ${OfficeTime.date(lead.reviveOn!, now: v.now)}',
            (lead.closeReason ?? '').isEmpty ? 'No calls until then. One call is due that day.' : '${lead.closeReason}. One call is due that day.',
            'nurture',
          ),
        'lost' => ('Lost', [lead.closeReason ?? 'No reason given', if ((lead.competitor ?? '').isNotEmpty) 'went with ${lead.competitor}'].join(', '), 'lost'),
        'not_a_fit' => ('Disqualified', lead.closeReason ?? 'No reason given', 'disqualified'),
        _ => ('Won', lead.wonAt == null ? 'The job is made' : 'Won ${OfficeTime.dayAndTime(lead.wonAt!, now: v.now)}', 'won'),
      };
      top = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArkaEyebrow(lead.status == 'won' ? 'Won' : 'Closed', color: ArkaColors.tint),
        const SizedBox(height: 10),
        Row(children: [
          LeadTile.action(type).build(large: true),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: whenStyle),
              Text(line, style: ArkaType.sub),
            ]),
          ),
        ]),
        if (v.works && lead.isNurture) ...[
          const SizedBox(height: 14),
          ArkaActions(columns: 2, children: [
            ArkaButton('Call now', icon: ArkaIcons.call, small: wide, onPressed: lead.mainPhone == null ? null : () => callLead(context, page)),
            ArkaButton('Change', icon: ArkaIcons.visits, kind: ArkaButtonKind.tint, small: wide, onPressed: () => openLater(context, page)),
          ]),
        ],
        if (v.rights.canReopen && (lead.status == 'lost' || lead.status == 'not_a_fit')) ...[
          const SizedBox(height: 14),
          ArkaButton('Open it again', kind: ArkaButtonKind.tint, small: wide, block: !wide, onPressed: () => reopenLead(context, page)),
        ],
      ]);
    }

    final standsBox = stands.isEmpty
        ? null
        : Container(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep2))),
            padding: EdgeInsets.fromLTRB(wide ? 0 : 16, 12, wide ? 0 : 16, wide ? 0 : 14),
            margin: EdgeInsets.only(top: wide ? 14 : 0),
            child: StandLines(stands, gap: wide ? 8 : 9),
          );

    if (wide) {
      return ArkaWinCard(children: [top, if (standsBox != null) standsBox]);
    }
    return ArkaCard(
      padding: EdgeInsets.zero,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, standsBox == null ? 14 : 14), child: top),
        if (standsBox != null) standsBox,
      ]),
    );
  }
}

/// The stage names under the stepper, on two lines as the board sets them.
const Map<String, String> _stageLines = {
  'new': 'New',
  'contacted': 'Contacted',
  'survey_booked': 'Survey\nbooked',
  'survey_done': 'Survey\ndone',
  'quote_sent': 'Quote\nsent',
  'won': 'Won',
};

ArkaStepState _stageState(LeadRow lead, int i) {
  final pos = lead.stagePosition;
  if (lead.status == 'won') return ArkaStepState.done;
  if (i + 1 < pos) return ArkaStepState.done;
  if (i + 1 == pos) {
    if (lead.status == 'lost' || lead.status == 'not_a_fit') return ArkaStepState.late;
    if (lead.isNurture) return ArkaStepState.pend;
    return ArkaStepState.now;
  }
  return ArkaStepState.next;
}

/// The small wrench on the Survey done circle while a technical check is open (note 26): no words, the
/// stage labels stay short.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(color: ArkaColors.tileOrange, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
      alignment: Alignment.center,
      child: const Icon(LeadIcons.wrench, size: 9, color: Colors.white),
    );
  }
}

/// The stepper with the stage names under it; [checkOpen] puts the wrench on Survey done.
class LeadStepper extends StatelessWidget {
  const LeadStepper(this.lead, {super.key, this.checkOpen = false});

  final LeadRow lead;
  final bool checkOpen;

  @override
  Widget build(BuildContext context) {
    final order = LeadWords.stageOrder;
    final pos = lead.stagePosition;
    Widget icon(int i) {
      final step = ArkaStepIcon(icon: leadStageIcon(order[i]), state: _stageState(lead, i));
      if (!checkOpen || order[i] != 'survey_done') return step;
      return Stack(clipBehavior: Clip.none, children: [
        step,
        const Positioned(top: -6, right: -6, child: CheckMark()),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // as ArkaStepper draws it: the thin line behind, the stages spread across
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Stack(alignment: Alignment.center, children: [
          const Positioned(left: 18, right: 18, child: SizedBox(height: 2, child: ColoredBox(color: ArkaColors.stepLine))),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < order.length; i++) icon(i)]),
        ]),
      ),
      const SizedBox(height: 10),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < order.length; i++)
          Expanded(
            // a word wider than its column ("Contacted") stays whole, centred under its step
            child: SizedBox(
              height: 28,
              child: OverflowBox(
                minWidth: 0,
                maxWidth: double.infinity,
                alignment: Alignment.topCenter,
                child: Text(
                  _stageLines[order[i]]!,
                  textAlign: TextAlign.center,
                  softWrap: false,
                  style: ArkaType.rungLabel.copyWith(
                    color: i + 1 == pos && lead.status != 'won' ? ArkaColors.ink : ArkaColors.ink2,
                    fontWeight: i + 1 == pos && lead.status != 'won' ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
      ]),
    ]);
  }
}

/// The stage card: where the lead stands of the six stages, its status, and (while open) the win
/// checklist's count with what to do next.
class StageCard extends StatelessWidget {
  const StageCard(this.v, {super.key, this.wide = false});

  final LeadView v;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final lead = v.lead;
    final tag = leadStatusTag(v);
    final title = '${lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage)} · stage ${lead.stagePosition} of 6';
    final items = winChecklist(v.page, now: v.now);
    final done = items.where((i) => i.done).length;
    final nextItem = firstOr(items, (i) => !i.done);
    final showWin = !wide && (lead.isOpen || lead.isNurture);
    // Build 16 (E1): Progress, one line per fact, in place of the stage line
    final progress = lead.hasProgress ? progressLines(v.page, now: v.now, name: (id) => v.name(id, nobody: 'nobody yet')) : null;
    final body = <Widget>[
      if (progress != null)
        ProgressLines(progress, eyebrow: false)
      else
        LeadStepper(lead, checkOpen: lead.isOpen && (v.page.openCheck != null || lead.checkId != null)),
      if (showWin) ...[
        const SizedBox(height: 14),
        Material(
          color: ArkaColors.goldSoft,
          borderRadius: BorderRadius.circular(ArkaRadius.panel),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openWinChecklist(context, v),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const ArkaTile(icon: LeadIcons.win, color: ArkaTileColor.yellow),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('To win: $done of ${items.length} done', style: ArkaType.title.copyWith(fontSize: 15, fontWeight: FontWeight.w600)),
                    Text(nextItem == null ? 'Everything is in. Ask for the booking amount.' : 'Next: ${nextItem.next}', style: ArkaType.sub.copyWith(color: ArkaColors.onGoldSoft)),
                  ]),
                ),
                const Icon(ArkaIcons.chevron, size: 18, color: ArkaColors.goldChevron),
              ]),
            ),
          ),
        ),
      ],
    ];
    if (wide) {
      return ArkaWinCard(title: progress == null ? title : 'Progress', trailing: ArkaTag(tag.text, status: tag.status), children: body);
    }
    return ArkaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: progress == null ? Text(title, style: ArkaType.titleBold) : const ArkaEyebrow('Progress')),
          ArkaTag(tag.text, status: tag.status),
        ]),
        SizedBox(height: progress == null ? 14 : 4),
        ...body,
      ]),
    );
  }
}

/// One row of the win checklist: the round check, what it is, how it stands (amber until done).
class WinRow extends StatelessWidget {
  const WinRow({super.key, required this.item, this.trailing, this.wide = false, this.onTap});

  final WinItem item;
  final Widget? trailing;
  final bool wide;

  /// The worry's row on Windows: asks, then marks it answered.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final lineStyle = wide ? leadTiny : leadSub;
    final row = Padding(
      padding: EdgeInsets.symmetric(vertical: wide ? 7 : 10, horizontal: wide ? 0 : 16),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ArkaCheck(state: item.done ? ArkaCheckState.done : ArkaCheckState.open),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title, style: wide ? ArkaType.rowName : ArkaType.titleBold.copyWith(fontSize: 15)),
            Text(item.line, style: item.done ? lineStyle : lineStyle.copyWith(color: ArkaColors.cust)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 10), trailing!],
      ]),
    );
    if (onTap == null) return row;
    return MouseRegion(cursor: SystemMouseCursors.click, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: row));
  }
}

/// The win checklist on Windows: a card with the five rows.
class WinChecklistCard extends StatelessWidget {
  const WinChecklistCard(this.v, {super.key});

  final LeadView v;

  @override
  Widget build(BuildContext context) {
    final items = winChecklist(v.page, now: v.now);
    final done = items.where((i) => i.done).length;
    return ArkaWinCard(
      title: 'To win',
      trailing: ArkaTag('$done of ${items.length}', status: done == items.length ? ArkaStatus.ok : ArkaStatus.gold),
      children: [
        for (final i in items) WinRow(item: i, wide: true, onTap: _canAnswer(v, i) ? () => confirmWorryAnswered(context, v.page) : null),
      ],
    );
  }
}

/// The worry's line can be ticked by hand (the other lines tick from what is on the lead).
bool _canAnswer(LeadView v, WinItem i) => !i.done && i.title == 'Main worry answered' && v.works && (v.lead.worry ?? '').trim().isNotEmpty;

/// The win checklist on the phone, from the stage card.
Future<void> openWinChecklist(BuildContext context, LeadView v) {
  final items = winChecklist(v.page, now: v.now);
  final done = items.where((i) => i.done).length;
  return showLeadSheet<void>(
    context,
    builder: (sheet) => LeadSheetBody(children: [
      LeadSheetTitle(title: 'To win: $done of ${items.length} done', line: 'What ${v.lead.firstName} needs before the booking amount'),
      const ArkaGap(14),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.symmetric(vertical: 4),
        decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
        child: Column(children: [
          for (final i in items)
            WinRow(
              item: i,
              trailing: !_canAnswer(v, i)
                  ? null
                  : ArkaButton('Answered', kind: ArkaButtonKind.tint, small: true, onPressed: () {
                      Navigator.pop(sheet);
                      markWorryAnswered(context, v.page);
                    }),
            ),
        ]),
      ),
      const ArkaCaption('Ticked from what is on the lead: the answers, the requirement, the quote and the calls.'),
    ]),
  );
}
