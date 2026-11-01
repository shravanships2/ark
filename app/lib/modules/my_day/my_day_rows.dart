import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/marks.dart';
import 'my_day_models.dart';
import 'my_day_sections.dart';
import 'my_day_time.dart';
import 'my_day_widgets.dart';

const Color _chevron = Color(0xFFC7C7CC);

/// One task on My Day: the time, the kind, what to do and for whom, and a quick way to act.
class TaskRow extends StatelessWidget {
  const TaskRow({
    super.key,
    required this.task,
    required this.section,
    required this.now,
    this.job,
    this.ownerName,
    this.onTap,
    this.onDone,
  });

  final DayTask task;
  final DaySection section;
  final DateTime now;
  final JobFacts? job;

  /// Whose task it is, when this person only helps on it.
  final String? ownerName;
  final VoidCallback? onTap;

  /// Shown as a Done button when the task closes from My Day.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final done = section == DaySection.done;
    final late = section == DaySection.late;
    final details = detailParts(t, area: job?.area, stage: job?.stageLabel);
    final marks = leadMarks(dots: t.dots, payWay: t.payWay);
    final meta = <InlineSpan>[
      ...marks,
      if (marks.isNotEmpty && details.isNotEmpty) const TextSpan(text: '  ·  '),
      TextSpan(text: details.join(' · ')),
    ];
    final String? status;
    final Color statusColor;
    if (done) {
      status = t.outcome == null ? 'Done' : 'Done: ${t.outcome}';
      statusColor = ArkaColors.ink2;
    } else if (late) {
      status = 'Was due ${OfficeTime.when(t.dueAt, now)}, ${OfficeTime.lateBy(t.dueAt, now)}';
      statusColor = ArkaColors.late;
    } else if (section == DaySection.now) {
      status = 'Due ${OfficeTime.dueIn(t.dueAt, now)}';
      statusColor = ArkaColors.cust;
    } else if (section == DaySection.later && OfficeTime.dayDiff(now, t.dueAt) > 0) {
      status = 'By ${OfficeTime.dateTime(t.dueAt)}';
      statusColor = ArkaColors.ink2;
    } else {
      status = null;
      statusColor = ArkaColors.ink2;
    }
    final helping = t.isHelper && ownerName != null && !done;
    final Widget trailing = onDone != null
        ? Padding(padding: const EdgeInsets.only(left: 8), child: SmallButton(label: 'Done', onPressed: onDone))
        : done
            ? const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Icon(Icons.check_circle, color: ArkaColors.tint, size: 24),
              )
            : (onTap == null ? const SizedBox.shrink() : const Icon(Icons.chevron_right, color: _chevron));
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          TimeColumn(at: done ? (t.doneAt ?? t.dueAt) : t.dueAt, now: now, late: late),
          KindTile(kind: t.kind, group: t.filterGroup, late: late, done: done),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.title,
                  style: TextStyle(
                    fontSize: 15,
                    color: done ? ArkaColors.ink2 : ArkaColors.ink,
                    fontWeight: done ? FontWeight.w400 : FontWeight.w500,
                  )),
              if (marks.isNotEmpty || details.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text.rich(TextSpan(children: meta), style: const TextStyle(fontSize: 13, height: 1.35, color: ArkaColors.ink2)),
                ),
              if (helping)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text('You help $ownerName on this',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ArkaColors.out)),
                ),
              if (status != null)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(status, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: statusColor)),
                ),
            ]),
          ),
          Padding(padding: const EdgeInsets.only(top: 4), child: trailing),
        ]),
      ),
    );
  }
}

/// A help request on the helper's My Day: who asks, what they want done, in their words.
class HelpRow extends StatelessWidget {
  const HelpRow({super.key, required this.task, required this.now, this.request, this.fromName, this.onTap});

  final DayTask task;
  final DateTime now;
  final HelpAsk? request;
  final String? fromName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final from = fromName ?? 'the owner';
    final asked = r?.createdAt ?? task.dueAt;
    final fresh = now.difference(asked) < const Duration(hours: 1);
    final marks = leadMarks(payWay: task.payWay);
    final said = r?.message ?? task.reason;
    return InkWell(
      onTap: onTap,
      child: Container(
        color: const Color(0xFFF4F8FE),
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Initials(from, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(task.name ?? task.title,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
                ),
                if (task.dots != null) ...[const SizedBox(width: 8), Dots(task.dots!, size: 6)],
                const Spacer(),
                Pill(fresh ? 'New, ${OfficeTime.clock(asked)}' : OfficeTime.when(asked, now),
                    fg: ArkaColors.out, bg: ArkaColors.outBg),
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'From $from'),
                    if (task.leadArea != null) TextSpan(text: ' · ${task.leadArea}'),
                    if (marks.isNotEmpty) const TextSpan(text: '  ·  '),
                    ...marks,
                  ]),
                  style: const TextStyle(fontSize: 13, height: 1.35, color: ArkaColors.ink2),
                ),
              ),
              if (r != null && r.asks.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final a in r.asks) Pill(askWords[a] ?? humanize(a), fg: ArkaColors.out, bg: ArkaColors.outBg),
                  ]),
                ),
              if (said != null && said.isNotEmpty) Quote(said),
            ]),
          ),
          const Padding(padding: EdgeInsets.only(top: 4, left: 4), child: Icon(Icons.chevron_right, color: _chevron)),
        ]),
      ),
    );
  }
}

/// A call that waits while a helper tries: "Anjali is trying", on the owner's My Day.
class TryingRow extends StatelessWidget {
  const TryingRow({super.key, required this.task, required this.now, this.request, this.helperName, this.onTap});

  final DayTask task;
  final DateTime now;
  final HelpAsk? request;
  final String? helperName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final who = helperName ?? 'The helper';
    final asked = request == null ? null : 'You asked ${OfficeTime.when(request!.createdAt, now)}';
    final line = [
      if (asked != null) asked,
      'your calls on this lead wait while $who tries',
    ].join(' · ');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Initials(who, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(task.name ?? task.title, style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
                ),
                if (task.dots != null) ...[const SizedBox(width: 8), Dots(task.dots!, size: 6)],
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text('${task.title}, due ${OfficeTime.when(task.dueAt, now)}',
                    style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(line, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 2, left: 8),
            child: Pill('Paused', fg: ArkaColors.wait, bg: ArkaColors.waitBg),
          ),
        ]),
      ),
    );
  }
}
