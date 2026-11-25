import 'package:flutter/material.dart';

import '../../core/contact.dart' show openMaps;
import '../../core/ui/arka_ui.dart';
import '../leads/lead_visit_steps.dart' show visitStepIndex, visitStepNames;
import '../leads/leads_models.dart';
import '../leads/visit_moves.dart';
import 'my_day_models.dart';
import 'my_day_rows.dart' show DayTimeColumn;
import 'my_day_time.dart';

/// The next button of a visit's row by its step, or null once the visit is over (solution, section 11 B).
String? visitRowButton(VisitBooking b) => switch (b.step) {
      'confirm' => 'Call first',
      'leave' => 'Start the trip',
      'on_the_way' => 'I have reached',
      'reached' || 'waiting' => 'Start the meeting',
      'meeting' => 'End the meeting',
      _ => null,
    };

/// The line under a visit row's title: the area, the road from the office, then Leave by or what the step
/// says ("Kamla Nagar · 5.2 km · leave by 10:05").
String visitRowLine(VisitBooking b, {DateTime? leave, double? km}) {
  String at(DateTime t) => OfficeTime.clock(t);
  final step = switch (b.step) {
    'confirm' => leave == null ? 'call before you leave' : 'call, then leave by ${at(leave)}',
    'leave' => leave == null ? 'confirmed' : 'leave by ${at(leave)}',
    'on_the_way' => 'on the way since ${at(b.leftAt!)}',
    'reached' => 'reached at ${at(b.reachedAt!)}',
    'waiting' => 'customer not here, waiting',
    'meeting' => 'in the meeting since ${at(b.meetingStartedAt!)}',
    _ => b.status == 'couldnt_meet' ? 'not done' : 'done',
  };
  final area = (b.area ?? '').trim();
  final noPin = b.isOpen && b.leadLat == null && (b.step == 'confirm' || b.step == 'leave');
  return [if (area.isNotEmpty) area, if (km != null && b.isOpen) '${km.toStringAsFixed(1)} km', step, if (noPin) 'no location'].join(' · ');
}

/// Build 16 (F1, solution section 11 B): one row for the whole visit in My Day. The call before leaving and
/// the visit are one row that moves through its steps (Confirm, On the way, Reached, Meeting) with one
/// button for the next step; the tap opens the lead.
class VisitDayRow extends StatelessWidget {
  const VisitDayRow({
    super.key,
    required this.task,
    required this.visit,
    required this.now,
    this.leave,
    this.km,
    this.onTap,
    this.onStep,
    this.busy = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
  });

  final DayTask task;
  final VisitBooking visit;
  final DateTime now;

  /// When to leave, from the office to the site's pin; null without both pins.
  final DateTime? leave;

  /// The road from the office to the site, in km; null without both pins.
  final double? km;
  final VoidCallback? onTap;

  /// The next step's button; null hides it (someone else's day, or the visit is over).
  final VoidCallback? onStep;
  final bool busy;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final b = visit;
    final idx = visitStepIndex(b.step);
    final button = visitRowButton(b);
    final over = !b.isOpen;
    final name = b.leadName ?? task.leadName;
    final pin = !over && b.leadLat != null && b.leadLng != null;

    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DayTimeColumn(at: b.visitAt, now: now),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(name == null ? 'Site visit' : 'Site visit, $name', style: ArkaType.titleSmall),
                Padding(padding: const EdgeInsets.only(top: 2), child: Text(visitRowLine(b, leave: leave, km: km), style: ArkaType.sub)),
                if (!over)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: VisitStepChips(step: b.step),
                  ),
                if ((button != null && onStep != null) || pin) ...[
                  const SizedBox(height: 10),
                  Row(children: [
                    if (button != null && onStep != null)
                      Expanded(
                        child: ArkaButton(busy ? 'Saving' : button, kind: idx == 0 ? ArkaButtonKind.tint : ArkaButtonKind.filled, onPressed: busy ? null : onStep),
                      ),
                    // Open in Maps, the route to the site's pin (solution, section 16)
                    if (pin) ...[
                      if (button != null && onStep != null) const SizedBox(width: 8),
                      ArkaButton('Maps', kind: ArkaButtonKind.gray, icon: ArkaIcons.directions, onPressed: () => openMaps(lat: b.leadLat, lng: b.leadLng)),
                    ],
                  ]),
                ],
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The visit's four steps in a line, the current one outlined in ink, the done ones in green with a tick.
class VisitStepChips extends StatelessWidget {
  const VisitStepChips({super.key, required this.step});

  final String step;

  @override
  Widget build(BuildContext context) {
    final idx = visitStepIndex(step);
    Widget dash() => Container(width: 10, height: 1, margin: const EdgeInsets.symmetric(horizontal: 6), color: ArkaColors.ink3);
    Widget one(int i, String n) {
      final done = i < idx;
      final words = n == 'Confirm' && done ? 'Confirmed' : n;
      if (i == idx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(border: Border.all(color: ArkaColors.ink), borderRadius: BorderRadius.circular(12)),
          child: Text(words, style: ArkaType.tiny.copyWith(fontWeight: FontWeight.w700, color: ArkaColors.ink)),
        );
      }
      return Row(mainAxisSize: MainAxisSize.min, children: [
        if (done) ...[const Icon(ArkaIcons.check, size: 12, color: ArkaColors.ok), const SizedBox(width: 3)],
        Text(words, style: ArkaType.tiny.copyWith(fontWeight: done ? FontWeight.w600 : FontWeight.w500, color: done ? ArkaColors.ok : ArkaColors.ink3)),
      ]);
    }

    return Wrap(runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
      for (final (i, n) in visitStepNames.indexed) ...[
        if (i > 0) dash(),
        one(i, n),
      ],
    ]);
  }
}

/// Leave by for a visit row: from the office pin in the settings to the site's pin (null without both).
DateTime? visitLeaveBy(VisitBooking b, {double? officeLat, double? officeLng, required double Function(double, double, double, double) meters}) =>
    leaveBy(b.visitAt, officeLat: officeLat, officeLng: officeLng, siteLat: b.leadLat, siteLng: b.leadLng, meters: meters);

/// The road from the office to the site in km (1.3 times the straight line), as Leave by counts it.
double? visitRoadKm(VisitBooking b, {double? officeLat, double? officeLng, required double Function(double, double, double, double) meters}) =>
    officeLat == null || officeLng == null || b.leadLat == null || b.leadLng == null ? null : meters(officeLat, officeLng, b.leadLat!, b.leadLng!) * 1.3 / 1000;
