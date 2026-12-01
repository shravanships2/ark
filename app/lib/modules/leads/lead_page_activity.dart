import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'lead_icons.dart';
import 'lead_page_parts.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// The words of one line of the activity: its title, the line under it, the person's own words in the
/// grey box, whether the call log has it, and who did it.
class LineWords {
  const LineWords({required this.title, this.sub, this.quote, this.verified, required this.who, this.hand = false, this.faint = false});

  final String title;
  final String? sub;
  final String? quote;

  /// true: In the call log; false: Not verified; null: not a call.
  final bool? verified;
  final String who;

  /// A hand-off: the soft green row.
  final bool hand;

  /// A quiet line (the folded tries).
  final bool faint;
}

String _join(List<String?> parts, [String by = ' · ']) => parts.where((p) => p != null && p.trim().isNotEmpty).map((p) => p!.trim()).join(by);

/// Tag words in a phrase: "Comparing quotes, decides with family, load enhancement".
String _tagWords(List<String> tags) {
  final words = [for (final t in tags) LeadWords.of(LeadWords.tags, t)];
  if (words.isEmpty) return '';
  return [words.first, for (final w in words.skip(1)) w.isEmpty ? w : w[0].toLowerCase() + w.substring(1)].join(', ');
}

/// The headline of a call from what it answered: "decides by Friday", "wants solar for the summer bills".
String? _headline(Map<String, dynamic> answers, LeadView v) {
  final by = readDay(answers['decides_by']);
  if (by != null) return 'decides by ${OfficeTime.dayWord(by, now: v.now)}';
  final wants = readText(answers['wants']);
  if (wants != null && wants.trim().isNotEmpty) return 'wants ${lowerPhrase(wants, names: [v.lead.name])}';
  final pay = readText(answers['pay_way']);
  if (pay != null && pay != 'not_asked') return LeadWords.of(LeadWords.payWays, pay).toLowerCase();
  final bill = readNum(answers['monthly_bill']);
  if (bill != null) return 'bill ${rupees(bill)} a month';
  return null;
}

/// How a line reads on the activity (the boards' wording), from the database's line and the rows it
/// points at.
LineWords lineWords(TimelineLine l, LeadView v, {TimelineLine? merged}) {
  final lead = v.lead;
  final page = v.page;
  final by = l.byStaff == null ? 'Arka' : v.name(l.byStaff, nobody: 'Someone');
  final answers = readMap(l.detail['answers']);
  switch (l.kind) {
    case 'call':
      final seconds = lineSeconds(l);
      final whatsapp = l.detail['whatsapp'] == true || l.detail['kind'] == 'whatsapp_call';
      if (l.result == 'missed') {
        return LineWords(title: 'Missed call from ${lead.firstName}', sub: 'Nobody answered; a call back is the next action', who: lead.firstName, verified: true);
      }
      if (l.result == 'talked') {
        final gap = firstCallGap(l, lead, page.timeline);
        final head = whatsapp ? 'WhatsApp call' : (gap != null ? 'First call' : 'Spoke');
        final time = seconds == null ? null : talkTime(seconds);
        final title0 = time == null ? (gap != null || whatsapp ? head : 'Connected') : (head == 'Spoke' ? 'Spoke $time' : '$head, $time');
        final headline = _headline(answers, v);
        // what the title or the worry already says is not repeated in the tags
        final worry = (readText(answers['worry']) ?? '').trim();
        final tags = [
          for (final t in l.tags)
            if (!(t == 'family_decides' && (headline ?? '').startsWith('decides')) &&
                !(worry.isNotEmpty && worry.toLowerCase().contains(LeadWords.of(LeadWords.tags, t).toLowerCase())))
              t,
        ];
        return LineWords(
          title: headline == null ? title0 : '$title0: $headline',
          sub: _join([gap, _tagWords(tags), if (worry.isNotEmpty) worryHeard(worry, names: [lead.name, lead.secondContactName ?? ''])], '; '),
          quote: l.note,
          verified: whatsapp ? null : l.verified == true,
          who: by,
        );
      }
      return LineWords(
        title: '${whatsapp ? 'WhatsApp call: ' : ''}${LeadWords.of(LeadWords.callResults, l.result)}',
        sub: _tagWords(l.tags),
        quote: l.note,
        verified: whatsapp ? null : l.verified == true,
        who: by,
      );
    case 'whatsapp':
      final sent = readTexts(l.detail['sent']);
      final received = readTexts(l.detail['received']);
      final fromCustomer = l.detail['from'] == 'customer';
      if (received.contains('bill_photo')) {
        return LineWords(
          title: 'Bill photo on WhatsApp',
          sub: _join([lead.discom, if (lead.sanctionedKw != null) '${plainNumber(lead.sanctionedKw)} kW sanctioned', if (lead.monthlyBill != null) '${rupees(lead.monthlyBill)} a month']),
          quote: l.note,
          who: fromCustomer ? lead.firstName : by,
        );
      }
      return LineWords(
        title: sent.isNotEmpty
            ? 'Sent on WhatsApp: ${[for (final s in sent) LeadWords.of(LeadWords.sentItems, s)].join(', ')}'
            : (fromCustomer ? '${lead.firstName} wrote on WhatsApp' : 'WhatsApp chat'),
        sub: _tagWords([for (final t in l.tags) if (t != 'replied_whatsapp') t]),
        quote: l.note,
        who: fromCustomer ? lead.firstName : by,
      );
    case 'survey':
      if (l.refTable == 'surveys') {
        final s = firstOr(page.surveys, (x) => x.id == l.refId) ?? page.survey;
        final result = s?.result ?? (l.summary.contains('Not feasible') ? 'not_feasible' : 'feasible');
        final kw = s?.recommendedKw;
        final title = switch (result) {
          'not_feasible' => 'Survey done: the roof cannot take it',
          'feasible_with_fixes' => kw == null ? 'Survey done: fits, with fixes' : 'Survey done: ${plainNumber(kw)} kW fits, with fixes',
          _ => kw == null ? 'Survey done: it fits' : 'Survey done: ${plainNumber(kw)} kW fits the roof',
        };
        final sqft = s?.shadowFreeSqft ?? lead.shadowFreeSqft?.toDouble();
        return LineWords(
          title: title,
          sub: _join([
            _join([lead.roofType == null ? null : LeadWords.of(LeadWords.roofsShort, lead.roofType), if (sqft != null) 'about ${plainNumber(sqft)} sq ft without shade'], ', '),
            if ((s?.photoCount ?? 0) > 0) '${s!.photoCount} photos',
          ]),
          quote: l.note,
          who: by,
        );
      }
      final booking = firstOr(page.visits, (b) => b.id == l.refId);
      final what = l.summary.startsWith('Visit booked')
          ? 'Survey booked'
          : l.summary.startsWith('Visit moved')
              ? 'Survey moved'
              : l.summary.startsWith('Visit confirmed')
                  ? 'Survey confirmed'
                  : l.summary.startsWith('Visit called off')
                      ? 'Survey called off'
                      : LeadWords.glossary(l.summary);
      return LineWords(
        title: what,
        sub: booking == null ? null : _join([OfficeTime.dayAndTime(booking.visitAt, now: v.now), if (booking.executiveId != null) 'with ${v.name(booking.executiveId)}']),
        quote: l.note,
        who: by,
      );
    case 'visit':
    case 'office_visit':
      final met = readText(l.detail['met']);
      final office = l.kind == 'office_visit';
      return LineWords(
        title: office
            ? (met == null ? 'Office visit' : 'Office visit: $met came')
            : (l.result == 'couldnt_meet' ? "Visit: couldn't meet" : (met == null ? 'Site visit' : 'Site visit: met $met')),
        sub: _tagWords(l.tags),
        quote: l.note,
        who: by,
      );
    case 'quote':
      final q = firstOr(page.quotes, (x) => x.id == l.refId);
      final line = q?.lineId == null ? null : firstOr(page.lines, (x) => x.id == q!.lineId);
      final type = line?.text('system_type');
      final size = q?.systemKw == null ? null : [('${plainNumber(q!.systemKw)} kW'), if (type != null) LeadWords.of(LeadWords.systemTypes, type).toLowerCase()].join(' ');
      final sent = q?.sentAt != null || l.summary.contains(' sent ');
      return LineWords(
        title: '${sent ? 'Quote sent' : 'Quote made'}${size == null ? '' : ': $size'}',
        sub: q == null
            ? LeadWords.glossary(l.summary)
            : _join([
                _join([q.label, LeadWords.sentHow[q.sentHow]], ' '),
                if (lead.payWay == 'own_funds' || lead.payWay == 'bank_loan') LeadWords.of(LeadWords.payWays, lead.payWay).toLowerCase(),
                if (q.validUntil != null) 'valid until ${OfficeTime.date(q.validUntil!, now: v.now)}',
              ]),
        quote: l.note,
        who: by,
      );
    case 'assigned':
      final to = readText(l.detail['to']);
      final booking = merged == null ? null : firstOr(page.visits, (b) => b.id == merged.refId);
      final whose = to == null ? 'Given to someone else' : "the lead is ${v.name(to)}'s";
      return LineWords(
        title: merged == null ? capital(whose) : 'Survey booked; $whose',
        sub: _join([
          if (booking != null) OfficeTime.dayAndTime(booking.visitAt, now: v.now),
          if ((l.note ?? '').trim().isNotEmpty) 'hand-off note: ${lowerPhrase(l.note!, names: [lead.name])}',
        ]),
        who: by,
        hand: true,
      );
    case 'created':
    case 'enquiry':
      final source = LeadWords.of(LeadWords.sourcesShort, l.kind == 'enquiry' ? (readText(l.detail['source']) ?? lead.lastSource ?? lead.source) : lead.source);
      final tele = lead.telecallerId == null ? null : v.name(lead.telecallerId, nobody: lead.telecallerName ?? '');
      final first = l.kind == 'created';
      return LineWords(
        title: first ? '$source enquiry${tele == null || tele.isEmpty ? '' : ', given to $tele'}' : 'Enquiry again, from ${source.toLowerCase()}',
        sub: _join([
          if (first) ...[lead.campaign, lead.ad],
          if (!first) l.note,
        ]),
        who: l.byStaff == null ? source : by,
      );
    case 'note':
      final answered = l.tags.contains('worry_answered');
      final next = (l.note ?? '').startsWith('Next action: ');
      return LineWords(
        title: answered ? 'Worry answered' : (next ? 'Next action changed' : (l.tags.isEmpty ? 'Note' : 'Note: ${_tagWords(l.tags).toLowerCase()}')),
        quote: next ? null : (answered ? lead.worry : l.note),
        sub: next ? l.note!.substring('Next action: '.length) : null,
        who: by,
      );
    case 'reminder':
      return LineWords(title: 'Reminder from $by', quote: l.note, who: by);
    case 'next_action':
      final from = readMoment(l.detail['from']);
      final to = readMoment(l.detail['to']);
      return LineWords(
        title: 'Next action moved',
        sub: _join([
          if (from != null && to != null) '${OfficeTime.dayAndTime(from, now: v.now)} to ${OfficeTime.dayAndTime(to, now: v.now)}' else LeadWords.glossary(l.summary),
          readText(l.detail['reason']),
        ]),
        who: by,
      );
    case 'details':
      final fields = {for (final f in readTexts(l.detail['fields'])) LeadWords.fieldWords[f] ?? f.replaceAll('_', ' ')};
      return LineWords(title: 'Details updated', sub: fields.isEmpty ? LeadWords.glossary(l.summary) : capital(fields.join(', ')), who: by);
    case 'stage':
      final to = readText(l.detail['to']);
      return LineWords(title: to == null ? LeadWords.glossary(l.summary) : 'Stage: ${LeadWords.of(LeadWords.stages, to)}', who: by);
    // Build 20 (section 25): the feedback call after a visit, and the CEO's decision on a disputed visit
    case 'feedback':
      final concern = concernWords[readText(l.detail['concern'])];
      return LineWords(
        title: switch (l.result) {
          'went_well' => 'Visit feedback: went well',
          'concern' => 'Visit feedback: concern, ${(concern ?? 'other').toLowerCase()}',
          'no_answer' => 'Visit feedback: no answer',
          'not_reached' => 'Visit feedback: not reached',
          'not_happened' => 'Visit marked as not done',
          _ => LeadWords.glossary(l.summary),
        },
        quote: l.note,
        who: by,
      );
    default:
      return LineWords(title: LeadWords.glossary(l.summary), quote: l.note, sub: _tagWords(l.tags), who: by);
  }
}

/// The task the day's tries counted on, in words ("follow-up").
String _countedOn(List<TimelineLine> lines, LeadView v) {
  for (final l in lines) {
    if (l.refTable == 'tasks') {
      final t = firstOr(v.page.tasks, (t) => t.id == l.refId);
      if (t != null) return LeadWords.taskKinds[t.kind] ?? 'next action';
    }
  }
  return v.lead.stage == 'new' ? 'first call' : 'follow-up';
}

/// One row of the activity (.hl): the tile, the words, and who and when on the right.
class ActivityRow extends StatelessWidget {
  const ActivityRow({super.key, required this.words, required this.tile, required this.at, this.wide = false});

  final LineWords words;
  final LeadTile tile;
  final DateTime at;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final w = words;
    final subStyle = leadSub;
    return Container(
      color: w.hand ? ArkaColors.mint2 : null,
      // a folded line has no who column: its words may use 4 more at the right ("counted on the
      // follow-up" stays on one line, as on the board)
      padding: EdgeInsets.fromLTRB(16, w.faint ? 9 : 11, w.faint ? 12 : 16, w.faint ? 9 : 11),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        tile.build(),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.title, style: w.faint ? ArkaType.body.copyWith(fontSize: 14, color: ArkaColors.wait, fontWeight: FontWeight.w500) : ArkaType.body.copyWith(fontWeight: FontWeight.w500)),
            if ((w.sub ?? '').isNotEmpty || w.verified != null)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text.rich(
                  TextSpan(children: [
                    if ((w.sub ?? '').isNotEmpty) TextSpan(text: w.sub),
                    if ((w.sub ?? '').isNotEmpty && w.verified != null) const TextSpan(text: ' '),
                    if (w.verified != null)
                      WidgetSpan(alignment: PlaceholderAlignment.middle, child: ArkaVerified(verified: w.verified!, text: w.verified! ? 'In the call log' : 'Not verified')),
                  ]),
                  style: subStyle,
                ),
              ),
            if ((w.quote ?? '').trim().isNotEmpty)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                decoration: BoxDecoration(color: ArkaColors.bg, borderRadius: BorderRadius.circular(10)),
                child: Text('"${w.quote!.trim()}"', style: leadSub.copyWith(color: ArkaColors.ink)),
              ),
          ]),
        ),
        if (!w.faint) ...[
          // 10, not the sheet's 12: Flutter sets a line a pixel or two wider than the browser, and the
          // boards' titles fill their column to the pixel
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(w.who, style: leadTiny.copyWith(color: ArkaColors.ink2, fontWeight: FontWeight.w600)),
            Text(OfficeTime.clock(OfficeTime.wall(at)), style: leadTiny.copyWith(color: ArkaColors.ink3)),
          ]),
        ],
      ]),
    );
  }
}

/// The day over its lines (.dayh): "TODAY", "SAT 31 OCT".
class ActivityDayHeader extends StatelessWidget {
  const ActivityDayHeader(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ArkaColors.card,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Text(label.toUpperCase(), style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w600, color: ArkaColors.ink3, letterSpacing: 0.05 * 12)),
    );
  }
}

const Map<ActivityFilter, String> activityFilters = {
  ActivityFilter.key: 'Key events',
  ActivityFilter.calls: 'Calls',
  ActivityFilter.visits: 'Visits',
  ActivityFilter.changes: 'Changes',
};

/// The Activity tab: the filter chips, then the lines by day in a white group (key events: tries folded
/// into one line a day, a missed call from the customer always on its own), Show everything, and the
/// caption. On Windows the chips sit inside the white card.
class ActivityTab extends StatelessWidget {
  const ActivityTab({super.key, required this.v, required this.filter, required this.onFilter, this.wide = false});

  final LeadView v;
  final ActivityFilter filter;
  final ValueChanged<ActivityFilter> onFilter;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final view = buildActivity(v.page.timeline, filter);
    final rows = <Widget>[];
    for (final day in view.days) {
      rows.add(ActivityDayHeader(OfficeTime.dayLabel(OfficeTime.moment(day.day), now: v.now)));
      var first = true;
      for (final item in day.items) {
        final row = switch (item) {
          ActivityFold(:final lines) => ActivityRow(
              words: LineWords(title: foldTitle(lines), sub: '${foldTimes(lines)} · counted on the ${_countedOn(lines, v)}', who: '', faint: true),
              tile: const LeadTile(LeadIcons.callMissed, ArkaTileColor.softGray),
              at: item.at,
              wide: wide,
            ),
          ActivityLine(:final line, :final merged) => ActivityRow(words: lineWords(line, v, merged: merged), tile: LeadTile.line(line), at: line.at, wide: wide),
          ActivityVisit(:final lines) => lines.length == 1
              ? ActivityRow(words: lineWords(lines.first, v), tile: LeadTile.line(lines.first), at: lines.first.at, wide: wide)
              : VisitFoldRow(lines: lines, v: v, wide: wide),
        };
        rows.add(first ? row : _separated(row));
        first = false;
      }
    }
    if (view.days.isEmpty) {
      rows.add(Padding(
        padding: const EdgeInsets.all(16),
        child: Text(filter == ActivityFilter.key ? 'Nothing yet. Calls, visits and quotes show here as they happen.' : 'Nothing of this sort yet.', style: ArkaType.sub),
      ));
    }
    if (filter != ActivityFilter.everything && view.hidden > 0) {
      rows.add(_ShowMore(
        title: 'Show everything: ${view.hidden} more',
        line: filter == ActivityFilter.key ? 'Field changes, reminders and every try' : 'Every line, of every sort',
        onTap: () => onFilter(ActivityFilter.everything),
      ));
    } else if (filter == ActivityFilter.everything) {
      rows.add(_ShowMore(title: 'Key events only', line: 'Calls that connected, visits, quotes, hand-offs and money', onTap: () => onFilter(ActivityFilter.key)));
    }

    final chips = [
      for (final e in activityFilters.entries)
        wide
            ? CardChip(e.value, on: filter == e.key, onTap: () => onFilter(e.key))
            : ArkaChip(e.value, state: filter == e.key ? ArkaChipState.on : ArkaChipState.plain, onTap: () => onFilter(e.key)),
    ];

    if (wide) {
      return Container(
        decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.widget)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 4), child: Wrap(spacing: 8, runSpacing: 8, children: chips)),
          ...rows,
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ArkaChips(children: chips),
      const ArkaGap(12),
      Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
      ),
      if (filter == ActivityFilter.key)
        const ArkaCaption('Key events only: calls that connected, visits, quotes, hand-offs and money. Tries fold into one line a day; a missed call from the customer always shows on its own.'),
    ]);
  }

  /// The thin line between two rows, from after the tile.
  static Widget _separated(Widget row) => Stack(children: [
        row,
        const Positioned(top: 0, left: 58, right: 0, height: 1, child: ColoredBox(color: ArkaColors.sep2)),
      ]);
}

/// Build 16: a visit as one line, its steps folded inside; a tap shows them.
class VisitFoldRow extends StatefulWidget {
  const VisitFoldRow({super.key, required this.lines, required this.v, this.wide = false});

  final List<TimelineLine> lines;
  final LeadView v;
  final bool wide;

  @override
  State<VisitFoldRow> createState() => _VisitFoldRowState();
}

class _VisitFoldRowState extends State<VisitFoldRow> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final lines = widget.lines;
    final steps = lines.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        onTap: () => setState(() => _open = !_open),
        child: ActivityRow(
          words: LineWords(title: visitFoldTitle(lines), sub: '$steps steps · ${_open ? 'tap to fold' : 'tap to see them'}', who: ''),
          tile: LeadTile.line(lines.first),
          at: lines.first.at,
          wide: widget.wide,
        ),
      ),
      if (_open)
        for (final l in lines.reversed)
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: ActivityRow(words: lineWords(l, widget.v), tile: LeadTile.line(l), at: l.at, wide: widget.wide),
          ),
    ]);
  }
}

class _ShowMore extends StatelessWidget {
  const _ShowMore({required this.title, required this.line, required this.onTap});

  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ArkaCell(
      minHeight: 52,
      title: title,
      titleStyle: ArkaType.titleSmall.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600),
      subtitle: line,
      chevron: true,
      onTap: onTap,
    );
  }
}
