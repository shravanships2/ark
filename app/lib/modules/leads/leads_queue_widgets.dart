import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_progress.dart';
import 'lead_rating.dart';
import 'leads_queue_models.dart';
import 'leads_queue_words.dart';

/// An office visit (the customer at our office): a door, as section 6.6 of the contract draws it. ArkaIcons
/// has no door yet; this belongs there (reported to the base).
const IconData officeVisitIcon = LucideIcons.doorOpen;

/// Takes the theme's outline off focused text fields below it. The design system's fields (ArkaSearchField,
/// ArkaFieldText, ArkaInput, ArkaTextArea) draw their own box and set only `border`, so the theme's
/// `focusedBorder` would draw a green outline around the words while typing.
class PlainFields extends StatelessWidget {
  const PlainFields({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
      ),
      child: child,
    );
  }
}

/// The status colour of the words on the right of a row.
ArkaStatus statusOfTone(DueTone tone) => switch (tone) {
      DueTone.late || DueTone.lost => ArkaStatus.late,
      DueTone.soon || DueTone.customer => ArkaStatus.cust,
      DueTone.help => ArkaStatus.out,
      DueTone.won => ArkaStatus.ok,
      DueTone.paused || DueTone.plain => ArkaStatus.wait,
    };

/// The icon tile of a lead's next action, as the LeadQueue boards draw it: a first call on a person with a
/// plus (red once late, orange before), calls green, WhatsApp teal, the survey a blue house, assigning it a
/// blue calendar, an office visit a blue door, a quote indigo, help asked purple.
(IconData, ArkaTileColor) queueTileOf(QueueLead l, DateTime now) {
  if (l.status == 'won') return (ArkaIcons.badgeCheck, ArkaTileColor.green);
  if (l.isClosed) return (ArkaIcons.close, ArkaTileColor.gray);
  if (!l.hasNext && l.nextKind == null) return l.isNurture ? (ArkaIcons.later, ArkaTileColor.gray) : (ArkaIcons.warning, ArkaTileColor.red);
  switch (l.nextKind) {
    case 'first_call':
      return (ArkaIcons.addPerson, l.isLateAt(now) ? ArkaTileColor.red : ArkaTileColor.orange);
    case 'assign_visit':
      return (ArkaIcons.calendarCheck, ArkaTileColor.blue);
  }
  return switch (l.what) {
    'call' => (ArkaIcons.call, ArkaTileColor.green),
    'whatsapp' => (ArkaIcons.whatsapp, ArkaTileColor.teal),
    'visit' => (ArkaIcons.home, ArkaTileColor.blue),
    'meeting' => (officeVisitIcon, ArkaTileColor.blue),
    'quote' => (ArkaIcons.quotes, ArkaTileColor.indigo),
    'help' => (ArkaIcons.team, ArkaTileColor.purple),
    _ => (ArkaIcons.myDay, ArkaTileColor.gray),
  };
}

class QueueTile extends StatelessWidget {
  const QueueTile({super.key, required this.lead, required this.now});

  final QueueLead lead;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    // Build 16 (E1): the lead's ring of 4 parts once the database sends Progress
    if (lead.visitState != null) {
      return LeadRing(name: lead.name, size: 44, parts: ringOf(lastTalkAt: lead.lastTalkAt, stage: lead.stage, visitState: lead.visitState, quoteNo: lead.quoteNo, status: lead.status));
    }
    final (icon, color) = queueTileOf(lead, now);
    return ArkaTile(icon: icon, color: color);
  }
}

/// How they will pay, with the rupee mark, in its colour: green once known, amber while undecided, gray
/// before it is asked.
class QueuePay extends StatelessWidget {
  const QueuePay(this.payWay, {super.key, this.size = 13});

  final String payWay;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = switch (payWay) {
      'own_funds' || 'bank_loan' => ArkaColors.tintDark,
      'not_decided' => ArkaColors.cust,
      _ => ArkaColors.ink3,
    };
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(ArkaIcons.rupee, size: 12, color: color),
      const SizedBox(width: 2),
      Flexible(child: Text(payWords(payWay), style: ArkaType.sub.copyWith(fontSize: size, color: color, fontWeight: FontWeight.w600))),
    ]);
  }
}

/// The words on the right of a row: a tag or a strong time over a small line.
class QueueDue extends StatelessWidget {
  const QueueDue(this.words, {super.key});

  final DueWords words;

  @override
  Widget build(BuildContext context) {
    final tag = words.tag;
    final top = tag != null
        ? ArkaTag(tag, status: statusOfTone(words.tone))
        : Text(words.strong ?? '', style: ArkaType.sub.copyWith(color: ArkaColors.ink, fontWeight: FontWeight.w600, height: 20 / 13), textAlign: TextAlign.right);
    return Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
      top,
      if (words.line != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(words.line!, style: ArkaType.sub, textAlign: TextAlign.right)),
    ]);
  }
}

String _join(List<String?> parts) => [for (final p in parts) if (p != null && p.trim().isNotEmpty) p.trim()].join(' · ');

/// What the customer wants, for the Windows table: "3 kW · bank loan".
String wantsWords(QueueLead l) {
  final kw = l.suggestedKw;
  return _join([
    if (kw != null && kw > 0) '${kw == kw.roundToDouble() ? kw.round() : kw} kW',
    if (l.payWay != 'not_asked') payWords(l.payWay).toLowerCase(),
  ]);
}

/// The last real conversation, for the table's column: "Today 11:40 am", "Yesterday", "Mon", "12 Nov".
String lastContactCell(DateTime at, DateTime now) {
  final d = officeDaysBetween(at, now);
  if (d == 0) return 'Today ${officeClock(at)}';
  if (d == 1) return 'Yesterday';
  final day = dayWord(at, now);
  return '${day[0].toUpperCase()}${day.substring(1)}';
}

/// The counts above the Windows list (the LeadsWindows board): our move and late, our move today, on the
/// customer, another day; open leads the person works.
({int late, int today, int customer, int later}) whoseMoveCounts(Iterable<QueueLead> leads, DateTime now) {
  var late = 0, today = 0, customer = 0, later = 0;
  for (final l in leads) {
    if (!isWorked(l) || !l.isOpen) continue;
    final tone = dueWords(l, now).tone;
    final at = l.nextAt;
    if (tone == DueTone.customer || tone == DueTone.help) {
      customer++;
    } else if (tone == DueTone.late) {
      late++;
    } else if (at != null && officeDaysBetween(now, at) == 0) {
      today++;
    } else if (at != null) {
      later++;
    }
  }
  return (late: late, today: today, customer: customer, later: later);
}

/// The count strip with its bar, in place of number tiles (the look's rule: one summary strip).
class WhoseMoveStrip extends StatelessWidget {
  const WhoseMoveStrip({super.key, required this.late, required this.today, required this.customer, required this.later, this.onTap});

  final int late;
  final int today;
  final int customer;
  final int later;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    final parts = [
      ('late', late, 'our move, late', ArkaColors.late),
      ('today', today, 'our move today', ArkaColors.tint),
      ('customer', customer, 'on the customer', ArkaColors.cust),
      ('later', later, 'another day', ArkaColors.ink3),
    ];
    final total = late + today + customer + later;
    return ArkaWinCard(children: [
      if (total > 0)
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: Row(children: [
              for (final p in parts)
                if (p.$2 > 0) Expanded(flex: p.$2, child: Container(color: p.$4)),
            ]),
          ),
        ),
      const SizedBox(height: 12),
      Row(children: [
        for (final p in parts)
          Expanded(
            child: InkWell(
              onTap: onTap == null ? null : () => onTap!(p.$1),
              child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                Text('${p.$2}', style: ArkaType.widgetNumber.copyWith(color: p.$1 == 'late' && p.$2 > 0 ? ArkaColors.late : ArkaColors.ink)),
                const SizedBox(width: 6),
                Flexible(child: Text(p.$3, style: ArkaType.widgetLabel, maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

/// The colour of the words on the right of a row, by their tone.
Color dueToneColor(DueTone tone) => switch (tone) {
      DueTone.late => ArkaColors.late,
      DueTone.help || DueTone.customer => ArkaColors.cust,
      DueTone.paused || DueTone.lost => ArkaColors.ink3,
      DueTone.won => ArkaColors.ok,
      DueTone.plain || DueTone.soon => ArkaColors.ink,
    };

/// The next action split for the row: the action in bold, then its context ("Call back", "she asked for
/// 10:30").
(String, String?) actionParts(String line) {
  final i = line.indexOf(' · ');
  return i < 0 ? (line, null) : (line.substring(0, i), line.substring(i + 3));
}

/// One lead on a phone queue, in two lines as the LeadsQueue board draws it: the ring, the name with its
/// rating and when on the right; then the next action in bold with its context, and how they pay on the
/// right where it is known.
class QueueRow extends StatelessWidget {
  const QueueRow({super.key, required this.lead, required this.now, this.owner, this.onTap});

  final QueueLead lead;
  final DateTime now;

  /// Whose lead it is, for a row that is someone else's (Team).
  final String? owner;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final due = dueWords(lead, now);
    final (action, context_) = actionParts(actionLine(lead, owner: owner));
    final pay = lead.payWay == 'not_asked' || lead.isClosed ? null : payWords(lead.payWay);
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(children: [
              QueueTile(lead: lead, now: now),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Row(children: [
                        Flexible(child: Text(lead.name, style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        // Build 16: the rating beside the name; nothing for a lead nobody has talked to yet
                        if (lead.hasRating && LeadScoreMark.shows(hasRating: true, rating: lead.rating)) ...[
                          const SizedBox(width: 8),
                          LeadScoreMark(hasRating: true, rating: lead.rating, dots: lead.score, size: 16),
                        ],
                      ]),
                    ),
                    const SizedBox(width: 8),
                    Text(due.tag ?? due.strong ?? '',
                        style: ArkaType.sub.copyWith(color: dueToneColor(due.tone), fontWeight: FontWeight.w600, height: 20 / 13), textAlign: TextAlign.right),
                  ]),
                  const SizedBox(height: 2),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Text.rich(
                        TextSpan(children: [
                          TextSpan(text: action, style: ArkaType.sub.copyWith(color: ArkaColors.ink, fontWeight: FontWeight.w600)),
                          if (context_ != null) TextSpan(text: ' · $context_'),
                        ]),
                        style: ArkaType.sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (pay != null) ...[
                      const SizedBox(width: 8),
                      Text(pay, style: ArkaType.sub.copyWith(color: lead.payWay == 'not_decided' ? ArkaColors.cust : ArkaColors.ink3)),
                    ],
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The Up next card on top of Due now (the LeadsQueue board, approved 24 Nov): the most urgent lead with
/// what is due and how late, where it came from, and the screen's one green button, Call, with WhatsApp.
class UpNextCard extends StatelessWidget {
  const UpNextCard({super.key, required this.lead, required this.now, this.onOpen, this.onCall, this.onWhatsApp});

  final QueueLead lead;
  final DateTime now;
  final VoidCallback? onOpen;

  /// Null hides the button (read only, or no number).
  final VoidCallback? onCall;
  final VoidCallback? onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final due = dueWords(lead, now);
    final when = due.tag ?? due.strong;
    final first = lead.name.trim().split(RegExp(r'\s+')).first;
    final place = placeLine(lead, now);
    return ArkaCard(
      onTap: onOpen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ArkaEyebrow(when == null ? 'Up next' : 'Up next · $when', color: due.tone == DueTone.late ? ArkaColors.late : ArkaColors.tint),
        const SizedBox(height: 10),
        Row(children: [
          QueueTile(lead: lead, now: now),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(lead.name, style: ArkaType.cardName, maxLines: 1, overflow: TextOverflow.ellipsis)),
                if (lead.hasRating && LeadScoreMark.shows(hasRating: true, rating: lead.rating)) ...[
                  const SizedBox(width: 8),
                  LeadScoreMark(hasRating: true, rating: lead.rating, dots: lead.score, size: 16),
                ],
              ]),
              Text(actionLine(lead), style: ArkaType.sub, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (place.isNotEmpty) Text(place, style: ArkaType.sub.copyWith(color: ArkaColors.ink3), maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
          ),
        ]),
        if (onCall != null || onWhatsApp != null) ...[
          const SizedBox(height: 14),
          Row(children: [
            if (onCall != null) Expanded(child: ArkaButton('Call $first', icon: ArkaIcons.call, onPressed: onCall)),
            if (onCall != null && onWhatsApp != null) const SizedBox(width: 10),
            if (onWhatsApp != null) Expanded(child: ArkaButton('WhatsApp', kind: ArkaButtonKind.white, icon: ArkaIcons.whatsapp, onPressed: onWhatsApp)),
          ]),
        ],
      ]),
    );
  }
}

/// .chip with a count after the words (.chip span: 0.7 opacity, 500), as the queue chips have.
class QueueChip extends StatelessWidget {
  const QueueChip(this.label, {super.key, this.count, this.on = false, this.onTap});

  final String label;
  final int? count;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = on ? Colors.white : ArkaColors.ink;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        // the chosen view is dark ink, as the new boards draw it
        color: on ? ArkaColors.ink : ArkaColors.card,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: ArkaType.chip.copyWith(color: fg, fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
              if (count != null) ...[
                const SizedBox(width: 6),
                Text('$count', style: ArkaType.chip.copyWith(color: fg.withValues(alpha: 0.7), fontWeight: FontWeight.w500)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The words on the right of a group label ("Late first"): not uppercase.
class LabelHint extends StatelessWidget {
  const LabelHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: ArkaType.label.copyWith(letterSpacing: 0));
}

/// The calls waiting for an outcome, as one mint row with Add (LeadQueueExec board).
class CallsToLogRow extends StatelessWidget {
  const CallsToLogRow({super.key, required this.calls, required this.onAdd});

  final List<CallToLog> calls;
  final ValueChanged<CallToLog> onAdd;

  @override
  Widget build(BuildContext context) {
    final first = calls.first;
    final n = calls.length;
    final at = first.startedAt;
    final line = [
      first.leadName ?? spacedDigits(first.phone ?? ''),
      [talkWords(first.seconds), if (at != null) 'at ${officeClock(at)}'].join(' '),
    ].join(' · ');
    return ArkaGroup(
      inset: ArkaInset.avatar,
      children: [
        ArkaCell(
          color: ArkaColors.mint,
          leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.green),
          title: n == 1 ? '1 call to log' : '$n calls to log',
          titleStyle: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600),
          subtitle: n > 1 ? '$line, and ${n - 1} more' : line,
          subtitleStyle: ArkaType.sub.copyWith(color: ArkaColors.onMint),
          trailing: ArkaButton('Add', small: true, onPressed: () => onAdd(first)),
          onTap: () => onAdd(first),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ Windows

/// A filter chip that opens a short menu: "Stage: all", "Owner: Aryan".
class QueueMenuChip extends StatelessWidget {
  const QueueMenuChip({super.key, required this.label, required this.value, required this.options, required this.onPick, this.allWords = 'all'});

  final String label;
  final String value;
  final List<(String, String)> options;
  final ValueChanged<String> onPick;
  final String allWords;

  @override
  Widget build(BuildContext context) {
    var words = allWords;
    for (final o in options) {
      if (o.$1 == value) words = o.$2;
    }
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onPick,
      itemBuilder: (context) => [
        PopupMenuItem<String>(value: '', child: Text('$label: $allWords', style: ArkaType.winBody)),
        for (final o in options) PopupMenuItem<String>(value: o.$1, child: Text(o.$2, style: ArkaType.winBody)),
      ],
      child: ArkaChip('$label: $words', state: value.isEmpty ? ArkaChipState.plain : ArkaChipState.selected, trailing: ArkaIcons.chevronDown),
    );
  }
}

/// The queues as a table (.tw .tbl): the lead with its score (and its quote under the name), how they
/// pay, the stage, the next action, when, whose and the status; with [selected] a box per row for Give to.
class QueueTable extends StatelessWidget {
  const QueueTable({
    super.key,
    required this.leads,
    required this.now,
    required this.onOpen,
    this.meId,
    this.selected,
    this.onSelect,
  });

  final List<QueueLead> leads;
  final DateTime now;
  final ValueChanged<QueueLead> onOpen;
  final String? meId;

  /// The ids ticked for Give to; null hides the boxes (no leads.assign).
  final Set<String>? selected;
  final void Function(QueueLead lead, bool on)? onSelect;

  @override
  Widget build(BuildContext context) {
    final picking = selected != null;
    Widget tap(QueueLead l, Widget child) => MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onOpen(l), child: child),
        );
    return ArkaTable(
      // the LeadsWindows board: Lead, Rating, Stage, Whose move, Due, Wants, Last contact
      columns: [
        if (picking) const ArkaTableColumn('', width: 50),
        const ArkaTableColumn('Lead', flex: 1.8),
        const ArkaTableColumn('Rating', width: 92),
        const ArkaTableColumn('Stage', width: 116),
        const ArkaTableColumn('Whose move', flex: 2.2),
        const ArkaTableColumn('Due', flex: 1.2),
        const ArkaTableColumn('Wants', flex: 1.3),
        const ArkaTableColumn('Last contact', width: 120),
      ],
      rows: [
        for (final l in leads)
          ArkaTableRow(
            attention: _attention(l),
            [
              if (picking)
                SizedBox(
                  width: 20,
                  height: 20,
                  child: Checkbox(
                    value: selected!.contains(l.id),
                    onChanged: (v) => onSelect?.call(l, v ?? false),
                    activeColor: ArkaColors.tint,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    side: const BorderSide(color: ArkaColors.checkBorder, width: 1.5),
                  ),
                ),
              tap(
                l,
                Row(children: [
                  QueueTile(lead: l, now: now),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(l.name, style: ArkaType.tableName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(_join([l.area, sourceShort(l.source)]), style: ArkaType.tableTiny, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ]),
              ),
              tap(
                l,
                LeadScoreMark.shows(hasRating: l.hasRating, rating: l.rating)
                    ? LeadScoreMark(hasRating: l.hasRating, rating: l.rating, dots: l.score, size: 16)
                    : Text(l.hasRating ? 'New' : '', style: ArkaType.tableTiny),
              ),
              tap(l, ArkaTableText(stageWords(l.stage))),
              tap(l, ArkaTableText(_join([_owner(l), actionLine(l)]))),
              tap(l, Builder(builder: (context) {
                final tone = dueWords(l, now).tone;
                final strong = tone == DueTone.late || tone == DueTone.customer || tone == DueTone.help;
                return Text(dueCellWords(l, now), style: ArkaType.table.copyWith(color: dueToneColor(tone), fontWeight: strong ? FontWeight.w600 : FontWeight.w400));
              })),
              tap(l, ArkaTableText(wantsWords(l))),
              tap(l, Text(l.lastTalkAt == null ? 'No contact yet' : lastContactCell(l.lastTalkAt!, now), style: ArkaType.tableTiny)),
            ],
          ),
      ],
    );
  }

  bool _attention(QueueLead l) =>
      l.nextKind == 'help_request' || (l.nextKind == 'first_call' && !l.isLateAt(now) && l.nextAt != null && l.nextAt!.difference(now).inMinutes <= 60);

  String _owner(QueueLead l) {
    if (l.workerId != null && l.workerId == meId) return 'You';
    return l.workerName ?? 'Nobody yet';
  }
}

/// The Pipeline view: a column per open stage with its count and a card per lead. A lead moves on by what
/// happened (a connected call, a booked visit, the survey, a sent quote), never by dragging a card.
class QueuePipeline extends StatelessWidget {
  const QueuePipeline({super.key, required this.leads, required this.now, required this.onOpen, this.meId});

  final List<QueueLead> leads;
  final DateTime now;
  final ValueChanged<QueueLead> onOpen;
  final String? meId;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < queueStageOrder.length; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: Builder(builder: (context) {
            final stage = queueStageOrder[i];
            final here = [for (final l in leads) if (l.isOpen && l.stage == stage) l]..sort((a, b) => compareQueue(a, b, now));
            return ArkaBoardColumn(
              title: '${i + 1} ${stageWords(stage)}',
              count: here.length,
              children: [
                for (final l in here)
                  ArkaBoardCard(
                    title: l.name,
                    mark: l.hasRating && LeadScoreMark.shows(hasRating: true, rating: l.rating) ? LeadScoreMark(hasRating: true, rating: l.rating, dots: l.score, size: 16) : null,
                    line: [l.area, payWords(l.payWay)].whereType<String>().join(' · '),
                    tag: Builder(builder: (context) {
                      final s = statusWordsOf(l, now);
                      return ArkaTag(s.words, status: s.tone == DueTone.plain ? ArkaStatus.ok : statusOfTone(s.tone), small: true, wrap: true);
                    }),
                    note: [actionLine(l), dueCellWords(l, now), if (l.workerName != null && l.workerId != meId) l.workerName!].join(' · '),
                    onTap: () => onOpen(l),
                  ),
                if (here.isEmpty)
                  Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 4), child: Text('None here', style: ArkaType.boardCardSub)),
              ],
            );
          }),
        ),
      ],
    ]);
  }
}

// ------------------------------------------------------------------ Give to (Windows, several leads at once)

/// What Give to asks: who, the first task and a note.
class GiveToChoice {
  const GiveToChoice({required this.to, required this.toName, this.firstTask = 'understand_call', this.note});

  final String to;
  final String toName;
  final String? firstTask;
  final String? note;
}

/// The Give to dialog for the ticked leads: the people who work leads with their open leads, the first
/// task and a note. Returns the choice, or null when cancelled.
Future<GiveToChoice?> showGiveTo(BuildContext context, {required List<QueueLead> leads, required List<QueueStaff> people, required Map<String, int> openByOwner}) {
  return showDialog<GiveToChoice>(
    context: context,
    barrierColor: ArkaColors.scrim,
    builder: (context) => _GiveToDialog(leads: leads, people: people, openByOwner: openByOwner),
  );
}

class _GiveToDialog extends StatefulWidget {
  const _GiveToDialog({required this.leads, required this.people, required this.openByOwner});

  final List<QueueLead> leads;
  final List<QueueStaff> people;
  final Map<String, int> openByOwner;

  @override
  State<_GiveToDialog> createState() => _GiveToDialogState();
}

class _GiveToDialogState extends State<_GiveToDialog> {
  String? _to;
  String? _firstTask = 'understand_call';
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.leads.length;
    final names = [for (final l in widget.leads.take(3)) l.name];
    final more = n > 3 ? ', and ${n - 3} more' : '';
    final who = [for (final p in widget.people) if (p.id == _to) p].firstOrNull;
    return PlainFields(child: _dialog(context, n, names, more, who));
  }

  Widget _dialog(BuildContext context, int n, List<String> names, String more, QueueStaff? who) {
    return Dialog(
      backgroundColor: ArkaColors.bg,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(ArkaRadius.widget)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 640),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(n == 1 ? 'Give ${widget.leads.first.name} to' : 'Give $n leads to', style: ArkaType.sectionTitle),
            const SizedBox(height: 4),
            Text('${names.join(', ')}$more', style: ArkaType.sub),
            const SizedBox(height: 14),
            Text('WHO', style: ArkaType.label),
            const SizedBox(height: 8),
            ArkaWinCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              children: [
                ArkaRows(children: [
                  for (final p in widget.people)
                    ArkaRow(
                      leading: ArkaAvatar(p.name, size: ArkaAvatarSize.sm),
                      title: p.name,
                      subtitle: _openWords(widget.openByOwner[p.id] ?? 0),
                      trailing: p.id == _to ? const Icon(ArkaIcons.check, size: 18, color: ArkaColors.tint) : null,
                      onTap: () => setState(() => _to = p.id),
                    ),
                ]),
              ],
            ),
            const SizedBox(height: 14),
            Text('FIRST TASK', style: ArkaType.label),
            const SizedBox(height: 8),
            ArkaChips(padding: EdgeInsets.zero, children: [
              for (final e in assignFirstTasks.entries)
                ArkaChip(e.value, state: e.key == _firstTask ? ArkaChipState.selected : ArkaChipState.plain, onTap: () => setState(() => _firstTask = e.key)),
            ]),
            const SizedBox(height: 14),
            Text(who == null ? 'NOTE' : 'NOTE FOR ${who.name.toUpperCase()}', style: ArkaType.label),
            const SizedBox(height: 8),
            ArkaTextArea(hint: 'What they should know before the first call', controller: _note, lines: 2),
            const SizedBox(height: 8),
            Text('The first task is due within the hour of office time. They get a notification now.', style: ArkaType.tiny),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: ArkaButton('Cancel', kind: ArkaButtonKind.white, onPressed: () => Navigator.pop(context))),
              const SizedBox(width: 10),
              Expanded(
                child: ArkaButton(
                  who == null ? 'Pick who' : 'Give to ${who.name}',
                  onPressed: who == null
                      ? null
                      : () => Navigator.pop(
                            context,
                            GiveToChoice(to: who.id, toName: who.name, firstTask: _firstTask, note: _note.text.trim().isEmpty ? null : _note.text.trim()),
                          ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  static String _openWords(int n) => n == 1 ? '1 open lead' : '$n open leads';
}
