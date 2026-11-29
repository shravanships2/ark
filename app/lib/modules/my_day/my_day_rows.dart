import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/ui/arka_ui.dart';
import '../people/people_photo.dart';
import 'my_day_models.dart';
import 'my_day_sections.dart';
import 'my_day_time.dart';

/// The rows of My Day, as the MyDay and MyDayExec boards draw them: the time on the left, the icon tile of
/// what to do, the title with the tag of its lead or job (note 12), the lead score, the payment and the
/// details under it, and one way to act on the right.

/// The icon and tile colour of a task, by what the person does (docs/build-14.md, 6.6): a call green, a
/// WhatsApp teal, a site visit blue (a house), an office meeting blue (a door), a quote indigo, money gold.
/// Late tasks are red, done ones gray.
(IconData, ArkaTileColor) taskLook(DayTask t, {bool late = false, bool done = false}) {
  final IconData icon = switch (t.doing) {
    'call' => ArkaIcons.call,
    'whatsapp' => ArkaIcons.whatsapp,
    'site_visit' => ArkaIcons.home,
    // the design's door for an office visit; ArkaIcons has no door yet
    'office_meeting' => LucideIcons.doorOpen,
    'quote' => ArkaIcons.quotes,
    _ => switch (t.kind) {
        'collection' || 'cheque_bounced' || 'refund' || 'collect_booking' => ArkaIcons.rupee,
        'help_request' => ArkaIcons.help,
        'document' || 'cancel_paperwork' => ArkaIcons.document,
        'fix' || 'service' => ArkaIcons.service,
        'stock_return' => ArkaIcons.truck,
        'find_number' => ArkaIcons.search,
        // Build 15: a problem found at a bank, the DISCOM or the portal (note 42), an outside wait to check on
        // its date (note 41), a customer's message passed on from the status card
        'issue' => ArkaIcons.problem,
        'check' => ArkaIcons.calendarCheck,
        'message' => LucideIcons.messageSquare,
        _ => ArkaIcons.myDay,
      },
  };
  if (done) return (icon, ArkaTileColor.gray);
  if (late) return (icon, ArkaTileColor.red);
  final color = switch (t.doing) {
    'call' => ArkaTileColor.green,
    'whatsapp' => ArkaTileColor.teal,
    'site_visit' || 'office_meeting' => ArkaTileColor.blue,
    'quote' => ArkaTileColor.indigo,
    _ => switch (t.kind) {
        'collection' || 'refund' => ArkaTileColor.yellow,
        'cheque_bounced' || 'issue' => ArkaTileColor.red,
        'document' => ArkaTileColor.purple,
        'job_step' || 'fix' || 'service' => ArkaTileColor.orange,
        // a check waits on an office or a bank: the blue of an outside party
        'check' => ArkaTileColor.blue,
        // a customer's own words, passed on: apart from the team's WhatsApp teal
        'message' => ArkaTileColor.pink,
        _ => ArkaTileColor.gray,
      },
  };
  return (icon, color);
}

/// A task due this soon says "Now" on its row (the boards' "Now · call within 5 min").
const Duration soonWindow = Duration(minutes: 15);

/// The 30 px tile of a My Day row (the boards' small .it).
class TaskTile extends StatelessWidget {
  const TaskTile({super.key, required this.icon, required this.color, this.label});

  final IconData icon;
  final ArkaTileColor color;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: SizedBox(width: 30, height: 30, child: FittedBox(child: ArkaTile(icon: icon, color: color))),
    );
  }
}

/// The time on the left of a row: "10:30" over "am", the weekday over the time within a week.
class DayTimeColumn extends StatelessWidget {
  const DayTimeColumn({super.key, required this.at, required this.now});

  final DateTime at;
  final DateTime now;

  static final TextStyle _top = ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600, fontFeatures: ArkaType.tabular);

  @override
  Widget build(BuildContext context) {
    final (top, full) = OfficeTime.column(at, now);
    // under a weekday the boards write a whole hour short: "Thu" over "7 pm"
    final bottom = full.replaceFirstMapped(RegExp(r'^(\d{1,2}):00 (am|pm)$'), (m) => '${m[1]} ${m[2]}');
    return SizedBox(
      width: 44,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(top, style: _top, maxLines: 1)),
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(bottom, style: ArkaType.sub, maxLines: 1)),
        ),
      ]),
    );
  }
}

/// The payment in the line under a name: "₹ Bank loan" in green, "₹ Not decided" in amber.
List<InlineSpan> paymentSpans(String? payWay) {
  final words = payWay == null ? null : payWayWords[payWay];
  if (words == null) return const [];
  final color = switch (payWay) {
    'own_funds' || 'bank_loan' => ArkaColors.tintDark,
    'not_decided' => ArkaColors.cust,
    _ => ArkaColors.ink3,
  };
  return [
    WidgetSpan(alignment: PlaceholderAlignment.middle, child: Icon(ArkaIcons.rupee, size: 12, color: color)),
    TextSpan(text: words, style: ArkaType.sub.copyWith(color: color, fontWeight: FontWeight.w600)),
  ];
}

/// The lead score in the line under a name.
InlineSpan scoreSpan(int dots) => WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Semantics(label: 'Lead score $dots of 5', child: ArkaDots(dots)),
    );

/// The line under a row's title: the tag, the lead score, the payment and the details, a dot between each.
Widget metaLine({String? tag, bool jobTag = false, int? dots, String? payWay, List<String> details = const []}) {
  final spans = <InlineSpan>[];
  void dot() {
    if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
  }

  if (tag != null) {
    spans.add(WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.only(right: 2),
        child: ArkaTag(tag, status: jobTag ? ArkaStatus.wait : ArkaStatus.mint, small: true),
      ),
    ));
  }
  if (dots != null) {
    if (spans.isNotEmpty) spans.add(const TextSpan(text: ' '));
    spans.add(scoreSpan(dots));
  }
  final pay = paymentSpans(payWay);
  if (pay.isNotEmpty) {
    dot();
    spans.addAll(pay);
  }
  if (details.isNotEmpty) {
    dot();
    spans.add(TextSpan(text: details.join(' · ')));
  }
  return Text.rich(TextSpan(children: spans), style: ArkaType.sub);
}

/// One task on My Day.
class DayTaskRow extends StatelessWidget {
  const DayTaskRow({
    super.key,
    required this.task,
    required this.section,
    required this.now,
    this.job,
    this.ownerName,
    this.onTap,
    this.onDone,
    this.onCall,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    this.color = ArkaColors.card,
    this.savedOnPhone = false,
  });

  final DayTask task;
  final DaySection section;
  final DateTime now;
  final JobFacts? job;

  /// Done on this phone with no network: it waits in the outbox and goes when the network returns.
  final bool savedOnPhone;

  /// Whose task it is, when this person only helps on it.
  final String? ownerName;
  final VoidCallback? onTap;

  /// Shown as a Done button when the task closes from My Day.
  final VoidCallback? onDone;

  /// Shown as the round call button on a call to make, on a phone.
  final VoidCallback? onCall;
  final EdgeInsets padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final done = t.isDone || section == DaySection.done;
    final late = !done && t.isOpen && t.dueAt.isBefore(now) && t.waitsOn == null;
    final jobNo = t.jobNo ?? job?.jobNo;
    // Build 19 (solution, section 23): a lead task is titled with the customer, the action under it
    final byLead = leadTitled(t);
    final title = byLead ? t.leadName!.trim() : rowTitle(t, jobNo: jobNo);
    final (icon, tile) = taskLook(t, late: late, done: done);
    final details = done
        ? [if (byLead) rowTitle(t), t.outcome ?? 'Done']
        : (byLead ? leadRowDetails(t) : rowDetails(t, title: title, area: job?.area, stage: job?.stageLabel));
    final status = _status(t, late: late, done: done);
    final helping = t.isHelper && ownerName != null && !done;
    return Material(
      color: color,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: padding,
            child: Row(children: [
              DayTimeColumn(at: done ? (t.doneAt ?? t.dueAt) : t.dueAt, now: now),
              const SizedBox(width: 10),
              TaskTile(icon: icon, color: tile, label: kindWord(t.kind)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: ArkaType.titleSmall),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: metaLine(
                      tag: byLead ? null : sourceTag(t, jobNo: jobNo),
                      jobTag: t.isJob,
                      dots: done || byLead ? null : t.dots,
                      payWay: done || byLead ? null : t.payWay,
                      details: details,
                    ),
                  ),
                  if (helping)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text('You help $ownerName on this', style: ArkaType.sub.copyWith(color: ArkaColors.out, fontWeight: FontWeight.w600)),
                    ),
                  if (status != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(status.$1, style: status.$2)),
                ]),
              ),
              ..._trailing(t, late: late, done: done),
            ]),
          ),
        ),
      ),
    );
  }

  (String, TextStyle)? _status(DayTask t, {required bool late, required bool done}) {
    if (done) return null;
    if (savedOnPhone) return ('Done on this phone, waiting to send', ArkaType.subOrange);
    if (t.waitsOn != null) return ('Waiting on our side: back when the quote or the check is done', ArkaType.sub);
    // Build 18: late counts from the day it was due, whatever day it was moved to; Build 19: in a word (the
    // date is on the task when it opens)
    if (late) return (OfficeTime.lateShort(t.dueDay.isBefore(t.dueAt) ? t.dueDay : t.dueAt, now), ArkaType.subRed);
    // due in the next few minutes: the Now of the boards, whichever group the task is in
    if (t.dueAt.difference(now) <= soonWindow) {
      final soon = OfficeTime.dueIn(t.dueAt, now);
      return (soon == 'now' ? 'Now' : 'Now · due $soon', ArkaType.subOrange);
    }
    if (OfficeTime.dayDiff(now, t.dueAt) > 1) return ('By ${OfficeTime.dateTime(t.dueAt)}', ArkaType.sub);
    return null;
  }

  List<Widget> _trailing(DayTask t, {required bool late, required bool done}) {
    Widget? w;
    if (done) {
      w = const ArkaCheck(state: ArkaCheckState.done);
    } else if (savedOnPhone) {
      w = const ArkaCheck(state: ArkaCheckState.part);
    } else if (onCall != null) {
      final first = (t.leadName ?? '').trim().split(RegExp(r'\s+')).first;
      // a call back waits for the time the customer gave: its button stays soft until then
      final urgent = late || t.kind != 'call_back' || t.dueAt.difference(now) <= soonWindow;
      w = ArkaRoundButton(
        icon: ArkaIcons.call,
        kind: urgent ? ArkaRoundKind.filled : ArkaRoundKind.soft,
        label: first.isEmpty ? 'Call' : 'Call $first',
        onPressed: onCall,
      );
    } else if (onDone != null) {
      w = ArkaButton('Done', kind: ArkaButtonKind.tint, small: true, onPressed: onDone);
    } else if (t.kind == 'assign_visit' && onTap != null) {
      w = ArkaButton('Assign', kind: ArkaButtonKind.tint, small: true, onPressed: onTap);
    } else if (onTap != null) {
      w = const ArkaChevron();
    }
    return w == null ? const [] : [const SizedBox(width: 10), w];
  }
}

/// A job task the person cannot open (on a watched day): one line, what, whose and which job; it opens
/// nothing.
class DayOneLineRow extends StatelessWidget {
  const DayOneLineRow({super.key, required this.task, required this.now, this.ownerName, this.jobNo, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12)});

  final DayTask task;
  final DateTime now;
  final String? ownerName;
  final String? jobNo;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final (icon, _) = taskLook(t, done: t.isDone);
    final tag = sourceTag(t, jobNo: jobNo);
    final words = [rowTitle(t, jobNo: jobNo), if (ownerName != null) ownerName!].join(' · ');
    return Semantics(
      label: oneLine(t, ownerName: ownerName, jobNo: jobNo),
      excludeSemantics: true,
      child: Container(
        color: ArkaColors.card,
        constraints: const BoxConstraints(minHeight: 54),
        padding: padding,
        child: Row(children: [
          DayTimeColumn(at: t.isDone ? (t.doneAt ?? t.dueAt) : t.dueAt, now: now),
          const SizedBox(width: 10),
          TaskTile(icon: icon, color: ArkaTileColor.gray, label: kindWord(t.kind)),
          const SizedBox(width: 10),
          // the job first, so it never falls off the end of the line
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                if (tag != null)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(padding: const EdgeInsets.only(right: 6), child: ArkaTag(tag, status: ArkaStatus.wait, small: true)),
                  ),
                TextSpan(text: words),
              ]),
              style: ArkaType.sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ]),
      ),
    );
  }
}

/// A help request on the helper's My Day: who asks, what they want done, in their words (the MyDay board).
class HelpRow extends StatelessWidget {
  const HelpRow({
    super.key,
    required this.task,
    required this.now,
    this.request,
    this.fromName,
    this.fromId,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final DayTask task;
  final DateTime now;
  final HelpAsk? request;
  final String? fromName;
  final String? fromId;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// The help row's soft blue, between the card's white and the blue of an outside party.
  static final Color ground = Color.lerp(ArkaColors.card, ArkaColors.outBg, 0.55)!;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final from = fromName ?? 'the owner';
    final asked = r?.createdAt ?? task.dueAt;
    final fresh = now.difference(asked) < const Duration(hours: 1);
    final said = r?.message ?? task.reason;
    final line = <InlineSpan>[
      TextSpan(text: 'From $from'),
      if (task.leadArea != null) TextSpan(text: ' · ${task.leadArea}'),
      if (task.payWay != null && payWayWords[task.payWay] != null) ...[const TextSpan(text: ' · '), ...paymentSpans(task.payWay)],
    ];
    return Material(
      color: ground,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PersonAvatar(staffId: fromId, name: from, size: ArkaAvatarSize.sm),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Row(children: [
                      Flexible(child: Text(task.name ?? task.title, style: ArkaType.titleBold, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      if (task.dots != null) ...[const SizedBox(width: 6), ArkaDots(task.dots!)],
                    ]),
                  ),
                  const SizedBox(width: 6),
                  // "New · 9:56" as the board writes it: within the hour the am or pm goes without saying
                  ArkaTag(
                    fresh ? 'New · ${OfficeTime.clock(asked).replaceFirst(RegExp(r' (am|pm)$'), '')}' : OfficeTime.when(asked, now),
                    status: fresh ? ArkaStatus.out : ArkaStatus.wait,
                    small: true,
                  ),
                ]),
                Padding(padding: const EdgeInsets.only(top: 2), child: Text.rich(TextSpan(children: line), style: ArkaType.sub)),
                if (r != null && r.asks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final a in r.asks) ArkaTag(askWords[a] ?? humanize(a), status: ArkaStatus.out, small: true),
                    ]),
                  ),
                if (said != null && said.isNotEmpty)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                    child: Text('"$said"', style: ArkaType.sub.copyWith(color: ArkaColors.ink)),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A call that waits while a helper tries: "Anjali is trying", on the owner's My Day (the MyDayExec board).
class TryingRow extends StatelessWidget {
  const TryingRow({
    super.key,
    required this.task,
    required this.now,
    this.request,
    this.helperName,
    this.helperId,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final DayTask task;
  final DateTime now;
  final HelpAsk? request;
  final String? helperName;
  final String? helperId;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final who = helperName ?? 'The helper';
    final line = [
      if (request != null) 'You asked ${OfficeTime.when(request!.createdAt, now)}',
      'your calls on this lead wait while $who tries',
    ].join(' · ');
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(children: [
            PersonAvatar(staffId: helperId, name: who, size: ArkaAvatarSize.sm),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Flexible(child: Text(task.name ?? task.title, style: ArkaType.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (task.dots != null) ...[const SizedBox(width: 6), ArkaDots(task.dots!)],
                ]),
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(line, style: ArkaType.sub)),
              ]),
            ),
            const SizedBox(width: 10),
            const ArkaTag('Paused', status: ArkaStatus.wait, small: true),
          ]),
        ),
      ),
    );
  }
}
