import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'leads_models.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Build 16 (E1, docs/leads-visits-quotes.md, section 3): Progress in place of the stage line. Each fact
/// stands alone (Contact, Site visit, the technical survey when asked, Quote, Booking), so a quote sent
/// before the visit says so and the visit keeps its own answer. The lead's picture is a ring of 4 parts
/// around the initials, each lit by its own fact. The same rules as `lead_progress` in the database, read
/// from what the lead page already holds.

/// The ring's four parts: Contact, Site visit, Quote, Booking.
typedef RingParts = ({bool contact, bool visit, bool quote, bool booking});

/// A lead's ring from lead_list: reached (a real talk), the visit done, a quote out, won.
RingParts ringOf({required DateTime? lastTalkAt, required String stage, required String? visitState, required String? quoteNo, required String status}) => (
      contact: lastTalkAt != null || stage != 'new',
      visit: visitState == 'done',
      quote: quoteNo != null,
      booking: status == 'won',
    );

/// The ring of 4 parts around the initials (the boards' ring4): lit parts green, the rest the track.
class LeadRing extends StatelessWidget {
  const LeadRing({super.key, required this.name, required this.parts, this.size = 44});

  final String name;
  final RingParts parts;
  final double size;

  static String initials(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return '?';
    if (words.length == 1) return words.first.substring(0, 1).toUpperCase();
    return (words.first.substring(0, 1) + words.last.substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final lit = [parts.contact, parts.visit, parts.quote, parts.booking];
    final done = [for (final (i, n) in const ['Contact', 'Site visit', 'Quote', 'Booking'].indexed) if (lit[i]) n];
    return Semantics(
      label: 'Done: ${done.isEmpty ? 'nothing yet' : done.join(', ')}',
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(lit, stroke: size >= 56 ? 6 : 4),
          child: Center(
            child: Text(initials(name), style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.lit, {required this.stroke});

  final List<bool> lit;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    const gap = 0.12;
    for (var i = 0; i < 4; i++) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = lit[i] ? ArkaColors.ok : ArkaColors.sep;
      canvas.drawArc(rect, -math.pi / 2 + i * math.pi / 2 + gap / 2, math.pi / 2 - gap, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.stroke != stroke || !_same(old.lit, lit);

  static bool _same(List<bool> a, List<bool> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
}

/// How a Progress line stands: done (a tick), booked or in hand (the calendar), open (a dashed circle).
enum ProgressMark { done, booked, open }

/// One line of the Progress card.
class ProgressLine {
  const ProgressLine(this.mark, this.name, this.text, {this.tag});

  final ProgressMark mark;
  final String name;
  final String text;
  final String? tag;
}

/// The Progress lines of a lead, from the lead page: Contact, Site visit, the technical survey (only when
/// one was asked), Quote, Booking. [name] gives a person's name from their id.
List<ProgressLine> progressLines(LeadPage page, {required DateTime now, required String Function(String? id) name}) {
  final lead = page.lead;
  String day(DateTime at) => OfficeTime.date(OfficeTime.wall(at), now: now);

  // Contact: the first Connected call or WhatsApp call
  final talks = [for (final t in page.timeline) if ((t.kind == 'call' || t.kind == 'whatsapp_call') && t.result == 'talked') t]..sort((a, b) => a.at.compareTo(b.at));
  final tries = page.timeline.where((t) => t.kind == 'call' || t.kind == 'whatsapp_call').length;
  final contact = talks.isNotEmpty
      ? ProgressLine(ProgressMark.done, 'Contact', 'Connected ${day(talks.first.at)}, ${name(talks.first.byStaff)}')
      : ProgressLine(ProgressMark.open, 'Contact', tries == 0 ? 'Not reached yet' : 'Not reached, ${tries == 1 ? '1 try' : '$tries tries'}');

  // Site visit: its own answer
  final open = [for (final b in page.visits) if (b.status == 'pencilled' || b.status == 'confirmed') b]..sort((a, b) => a.visitAt.compareTo(b.visitAt));
  final met = [for (final b in page.visits) if (b.status == 'met' || b.status == 'done') b]..sort((a, b) => a.visitAt.compareTo(b.visitAt));
  final survey = page.surveys.isEmpty ? null : page.surveys.reduce((a, b) => a.doneAt.isBefore(b.doneAt) ? a : b);
  final ProgressLine visit;
  if (met.isNotEmpty || survey != null) {
    final at = survey?.doneAt ?? met.first.visitAt;
    final by = met.isNotEmpty ? met.first.executiveId : survey?.doneBy;
    // the latest meeting without photos says so (solution, section 15)
    final latest = page.surveys.isEmpty ? null : page.surveys.reduce((a, b) => a.doneAt.isAfter(b.doneAt) ? a : b);
    visit = ProgressLine(ProgressMark.done, 'Site visit',
        'Done ${day(at)}, ${name(by)}${latest?.noPhotosReason == null ? '' : ', no photos, customer did not allow'}');
  } else if (open.isNotEmpty) {
    final b = open.first;
    visit = ProgressLine(ProgressMark.booked, 'Site visit', 'Booked ${OfficeTime.dayAndTime(b.visitAt, now: now)}${b.executiveId == null ? ', nobody yet' : ', ${name(b.executiveId)}'}',
        tag: b.status == 'confirmed' ? 'Confirmed' : 'Tentative');
  } else {
    final missed = [for (final b in page.visits) if (b.status == 'couldnt_meet') b]..sort((a, b) => b.visitAt.compareTo(a.visitAt));
    final cancelled = page.visits.every((b) => b.status == 'cancelled');
    visit = missed.isNotEmpty && (page.visits.where((b) => b.status != 'cancelled').toList()..sort((a, b) => b.visitAt.compareTo(a.visitAt))).first.status == 'couldnt_meet'
        ? ProgressLine(ProgressMark.open, 'Site visit', 'The customer was not there, ${day(missed.first.visitAt)}')
        : ProgressLine(ProgressMark.open, 'Site visit', cancelled && page.visits.isNotEmpty ? 'Not booked (the last one was called off)' : 'Not booked');
  }

  // The technical survey, only when one was asked
  final checks = [for (final c in page.checks) if (c.status != 'cancelled') c]..sort((a, b) => b.checkAt.compareTo(a.checkAt));
  final check = checks.isEmpty ? null : checks.first;
  final checkLine = check == null
      ? null
      : (check.status == 'done'
          ? ProgressLine(ProgressMark.done, 'Technical survey', 'Done ${day(check.doneAt ?? check.checkAt)}: ${LeadWords.of(LeadWords.checkResults, check.result).toLowerCase()}')
          : ProgressLine(ProgressMark.booked, 'Technical survey', 'Asked of ${name(check.installerId)}, ${OfficeTime.dayAndTime(check.checkAt, now: now)}'));

  // Quote
  final out = [for (final q in page.quotes) if (q.status == 'sent' || q.status == 'booked') q]..sort((a, b) => b.version.compareTo(a.version));
  final task = [for (final t in page.tasks) if (t.kind == 'quote' && t.status == 'open') t]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
  final ProgressLine quote;
  if (out.isNotEmpty) {
    final q = out.first;
    final amount = q.price == null ? null : q.price! - q.discount;
    quote = ProgressLine(ProgressMark.done, 'Quote', [
      'Sent ${q.quoteNo ?? 'quote ${q.version}'}${amount == null ? '' : ', ${rupees(amount)}'}',
      if (lead.quoteBeforeVisit && visit.mark != ProgressMark.done) 'before the visit',
      if (q.validUntil != null) 'valid until ${OfficeTime.date(q.validUntil!, now: now)}',
    ].join(' · '));
  } else if (task.isNotEmpty) {
    quote = ProgressLine(ProgressMark.booked, 'Quote', 'To make, ${name(task.first.ownerId)}, by ${OfficeTime.dayAndTime(task.first.dueAt, now: now)}');
  } else {
    quote = const ProgressLine(ProgressMark.open, 'Quote', 'Not asked yet');
  }

  // Booking
  final booking = lead.status == 'won'
      ? ProgressLine(ProgressMark.done, 'Booking', lead.wonAt == null ? 'Won' : 'Won ${day(lead.wonAt!)}')
      : ProgressLine(ProgressMark.open, 'Booking', lead.decidesBy == null ? 'Open' : 'Open · decides by ${OfficeTime.date(lead.decidesBy!, now: now)}');

  return [contact, visit, if (checkLine != null) checkLine, quote, booking];
}

/// The Progress lines as a card's body: the eyebrow, then one row per fact.
class ProgressLines extends StatelessWidget {
  const ProgressLines(this.lines, {super.key, this.eyebrow = true});

  final List<ProgressLine> lines;

  /// Whether the card's own heading ("Progress") is drawn here.
  final bool eyebrow;

  @override
  Widget build(BuildContext context) {
    Widget mark(ProgressMark m) => switch (m) {
          ProgressMark.done => Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(color: ArkaColors.ok, shape: BoxShape.circle),
              child: const Icon(ArkaIcons.check, size: 14, color: Colors.white),
            ),
          ProgressMark.booked => const ArkaPicture('calendar', size: 24),
          ProgressMark.open => Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ArkaColors.ink3, width: 1.6)),
            ),
        };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (eyebrow) const ArkaEyebrow('Progress'),
      for (final (i, l) in lines.indexed)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(border: i == lines.length - 1 ? null : const Border(bottom: BorderSide(color: ArkaColors.sep2))),
          child: Row(children: [
            SizedBox(width: 26, child: Center(child: mark(l.mark))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l.name, style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600)),
                Text(l.text, style: ArkaType.sub),
              ]),
            ),
            if (l.tag != null) ArkaTag(l.tag!, status: l.tag == 'Confirmed' ? ArkaStatus.ok : ArkaStatus.wait, small: true),
          ]),
        ),
    ]);
  }
}
