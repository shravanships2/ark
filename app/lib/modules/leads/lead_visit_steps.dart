import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/data/photos.dart';
import '../../core/location.dart';
import '../../core/ui/arka_ui.dart';
import 'lead_actions.dart';
import 'lead_page_parts.dart';
import 'lead_sheets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

/// Build 16 (F1, docs/leads-visits-quotes.md, section 4): the site visit step by step, as the lead page's
/// first card on the day of the visit: confirm before leaving, Start the trip, I have reached, the meeting
/// (with a photo at the site while the customer's code is off) and its end, with what to do when it does not
/// go to plan: no answer, another time, not reachable, running late, cannot go, the customer not here.

/// The visit this person moves on today: an open visit of the lead, theirs (or anyone's for whoever gives
/// leads out), on today's office day or already started.
VisitBooking? visitToday(LeadView v) {
  final today = OfficeTime.todayOf(v.now);
  final open = [
    for (final b in v.page.visits)
      if (b.isOpen && (b.executiveId == v.meId || v.rights.canAssign) && (b.leftAt != null || OfficeTime.daysBetween(today, OfficeTime.todayOf(b.visitAt)) == 0)) b,
  ]..sort((a, b) => a.visitAt.compareTo(b.visitAt));
  return open.firstOrNull;
}

/// The steps in one line, as the boards draw them.
const visitStepNames = ['Confirm', 'On the way', 'Reached', 'Meeting'];

int visitStepIndex(String step) => switch (step) { 'confirm' || 'leave' => 0, 'on_the_way' => 1, 'reached' || 'waiting' => 2, 'meeting' => 3, _ => 4 };

/// "6 of 15 min" while the customer is not here; null before the wait or once it is over.
int waitedMinutes(VisitBooking b, DateTime now) => b.waitStartedAt == null ? 0 : now.toUtc().difference(b.waitStartedAt!.toUtc()).inMinutes;

class VisitStepsCard extends ConsumerStatefulWidget {
  const VisitStepsCard(this.v, this.visit, {super.key, this.waitMinutes = 15});

  final LeadView v;
  final VisitBooking visit;
  final int waitMinutes;

  @override
  ConsumerState<VisitStepsCard> createState() => _VisitStepsCardState();
}

class _VisitStepsCardState extends ConsumerState<VisitStepsCard> {
  bool _busy = false;
  String? _error;
  Timer? _tick;

  VisitBooking get _b => widget.visit;
  LeadRow get _lead => widget.v.lead;

  @override
  void initState() {
    super.initState();
    // the clocks (on the way, the wait, the meeting) move once a minute
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      refreshAfterAction(container, _lead.id);
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  LeadsRepository get _repo => ref.read(leadsRepositoryProvider);

  Future<(double, double)?> _here() async {
    final p = await currentPosition();
    return (p.latitude, p.longitude);
  }

  Future<void> _startMeeting() => _run(() async {
        final jpeg = await pickPhoto(camera: true);
        if (jpeg == null) throw StateError('A photo at the site starts the meeting while the code is off.');
        final stored = await uploadPhoto(bucket: 'lead-files', path: '${_lead.id}/visit/${_b.id}-${DateTime.now().millisecondsSinceEpoch}.jpg', jpeg: jpeg);
        await _repo.visitStartWithoutCode(_b.id, _b.codeState == 'off' || _b.codeState == null ? 'code_off' : 'not_arrived', stored.path);
      });

  Future<void> _late() async {
    final pick = await pickWords(context, title: 'Running late by', options: const ['10 min', '20 min', '30 min', '45 min', '60 min']);
    final minutes = int.tryParse((pick ?? '').replaceAll(RegExp(r'[^0-9]'), ''));
    if (minutes == null || !mounted) return;
    await _run(() => _repo.visitLate(_b.id, minutes));
  }

  Future<void> _cannotGo() async {
    final people = [for (final p in widget.v.staff.people) if (p.active && p.isExecutive && p.id != _b.executiveId) p];
    final to = await pickPerson(context, title: 'Give the visit to', people: people);
    if (to == null || !mounted) return;
    final why = await pickWords(context, title: 'Why you cannot go', options: const ['On leave', 'Another visit ran over', 'The vehicle broke down']);
    if (why == null || why.trim().isEmpty || !mounted) return;
    await _run(() => _repo.visitHandOver(_b.id, to.id, why));
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final b = _b;
    final step = b.step;
    final at = OfficeTime.clock(OfficeTime.wall(b.visitAt));
    final first = _lead.firstName;
    String since(DateTime t) => OfficeTime.clock(OfficeTime.wall(t));
    final idx = visitStepIndex(step);

    Widget main(String label, VoidCallback onPressed, {IconData? icon}) =>
        ArkaButton(_busy ? 'Saving' : label, icon: icon, onPressed: _busy ? null : onPressed);
    Widget plain(String label, VoidCallback onPressed) =>
        ArkaButton(label, kind: ArkaButtonKind.gray, small: true, onPressed: _busy ? null : onPressed);

    final (String line, List<Widget> actions) = switch (step) {
      'confirm' => (
          b.confirmTries == 0 ? 'Call $first before you leave.' : 'No answer ${b.confirmTries == 1 ? 'once' : '${b.confirmTries} times'}. Try again, or go anyway.',
          [
            main('Call $first', () => callLead(context, widget.v.page), icon: ArkaIcons.call),
            const ArkaGap(10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              plain('Confirmed, leaving now', () => _run(() => _repo.visitConfirm(b.id, 'confirmed'))),
              plain('No answer', () => _run(() => _repo.visitConfirm(b.id, 'no_answer'))),
              if (b.confirmTries > 0) plain('Go anyway', () => _run(() => _repo.visitConfirm(b.id, 'go_anyway'))),
              plain('Another time', () => openBookVisit(context, widget.v.page, booking: b)),
              if (b.confirmTries > 0) plain('Not reachable', () => _run(() => _repo.visitConfirm(b.id, 'not_reachable'))),
            ]),
          ],
        ),
      'leave' => (
          b.lateMinutes == null ? 'Confirmed. Start the trip when you leave.' : 'Running ${b.lateMinutes} min late; $first knows.',
          [
            main('Start the trip', () => _run(() async {
                  final p = await _here();
                  await _repo.visitLeave(b.id, lat: p?.$1, lng: p?.$2);
                }), icon: ArkaIcons.directions),
            const ArkaGap(10),
            Wrap(spacing: 8, runSpacing: 8, children: [plain('Running late', _late), plain('Cannot go', _cannotGo)]),
          ],
        ),
      'on_the_way' => (
          'On the way since ${since(b.leftAt!)}.${b.lateMinutes == null ? '' : ' Running ${b.lateMinutes} min late.'}',
          [
            main('I have reached', () => _run(() async {
                  final p = await _here();
                  await _repo.visitReach(b.id, lat: p?.$1, lng: p?.$2);
                }), icon: ArkaIcons.place),
            const ArkaGap(10),
            plain('Running late', _late),
          ],
        ),
      'reached' => (
          'Reached ${since(b.reachedAt!)}${b.reachedDistanceM == null ? ', the site\'s pin is set from here' : ', ${b.reachedDistanceM} m from the pin'}.',
          [
            main('Start the meeting', _startMeeting, icon: ArkaIcons.camera),
            const ArkaGap(6),
            const ArkaCaption('Until the customer\'s code is switched on, a photo at the site starts the meeting. It shows as Not verified.'),
            const ArkaGap(10),
            plain('Customer not here', () => _run(() => _repo.visitWait(b.id))),
          ],
        ),
      'waiting' => (
          'Waiting since ${since(b.waitStartedAt!)}, ${waitedMinutes(b, now).clamp(0, widget.waitMinutes)} of ${widget.waitMinutes} min. Call and send a WhatsApp meanwhile.',
          [
            main('Customer came', _startMeeting, icon: ArkaIcons.camera),
            const ArkaGap(10),
            plain(waitedMinutes(b, now) >= widget.waitMinutes ? 'Leave: not there' : 'Leave after ${widget.waitMinutes} min',
                () => _run(() => _repo.visitEnd(b.id, 'not_there'))),
          ],
        ),
      'meeting' => (
          'In the meeting since ${since(b.meetingStartedAt!)}, ${now.toUtc().difference(b.meetingStartedAt!.toUtc()).inMinutes} min · ${b.verified == true ? 'Verified' : 'Not verified'}.',
          [main('End the meeting', () => _run(() => _repo.visitEnd(b.id, 'met')))],
        ),
      _ => ('', const <Widget>[]),
    };

    return ArkaCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: ArkaEyebrow('Site visit · $at')),
          if (b.status == 'confirmed') const ArkaTag('Confirmed', status: ArkaStatus.ok, small: true) else const ArkaTag('Tentative', status: ArkaStatus.wait, small: true),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final (i, n) in visitStepNames.indexed)
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (i < idx) ...[const Icon(ArkaIcons.check, size: 12, color: ArkaColors.ok), const SizedBox(width: 2)],
              Text(n,
                  style: ArkaType.tiny.copyWith(
                      fontWeight: i == idx ? FontWeight.w700 : FontWeight.w500, color: i < idx ? ArkaColors.ok : (i == idx ? ArkaColors.ink : ArkaColors.ink3))),
            ]),
        ]),
        const SizedBox(height: 10),
        Text(line, style: ArkaType.body.copyWith(fontSize: 15)),
        const SizedBox(height: 12),
        ...actions,
        if (_error != null) ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.gold, text: _error!, margin: const EdgeInsets.only(top: 10)),
      ]),
    );
  }
}
