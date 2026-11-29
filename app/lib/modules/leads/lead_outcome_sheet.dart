import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import '../../core/ui/arka_ui.dart';
import '../attendance/attendance_repository.dart';
import '../calls/call_tracker.dart';
import '../people/people_repository.dart' show myRightsProvider;
import 'book_visit_page.dart';
import 'close_lead.dart';
import 'lead_first_call.dart';
import 'lead_icons.dart';
import 'lead_next_sheet.dart';
import 'lead_rules.dart';
import 'lead_sheets.dart';
import 'lead_whatsapp.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';
import 'won_moment.dart';

/// A call to give its outcome: one Arka read from the phone's call log (verified, with its call record),
/// or one logged by hand (not verified), or a WhatsApp call (never verified).
class OutcomeCall {
  const OutcomeCall({this.callId, this.taskId, this.startedAt, this.seconds, this.answered, this.kind = 'call', this.afterCall = false});

  /// Back in Arka after dialling from the lead page or My Day.
  factory OutcomeCall.fromEnded(CallEnded c) =>
      OutcomeCall(callId: c.callId, taskId: c.taskId, startedAt: c.startedAt, seconds: c.seconds, answered: c.answered, afterCall: true);

  /// A call from the call log, opened by `/leads/<id>?call=<id>` (a notification, Calls to log).
  factory OutcomeCall.fromRecord(CallRecord r) =>
      OutcomeCall(callId: r.id, taskId: r.taskId, startedAt: r.startedAt, seconds: r.seconds, answered: r.answered, afterCall: true);

  /// Logged by hand from the Log sheet: `call` or `whatsapp_call`.
  const OutcomeCall.byHand({this.kind = 'call'})
      : callId = null,
        taskId = null,
        startedAt = null,
        seconds = null,
        answered = null,
        afterCall = false;

  final String? callId;
  final String? taskId;
  final DateTime? startedAt;
  final int? seconds;
  final bool? answered;

  /// `call` or `whatsapp_call`.
  final String kind;

  /// Opened by a call that just ended: the sheet cannot be closed without its outcome.
  final bool afterCall;

  bool get verified => callId != null;
}

/// What the sheet saved, for the page to finish: the message and the WhatsApp messages to send now.
class OutcomeSaved {
  const OutcomeSaved({required this.words, this.doNow = const [], this.won});
  final String words;
  final List<LeadMessage> doNow;

  /// Booked on this call: the Won moment follows.
  final WonMade? won;
}

/// How did the call go? One tap for the disposition; when Connected the picks, the person's own words and
/// the qualifying answers still missing; the next action the follow-up plan proposes (Save takes it, Change
/// picks another); and Do now, a saved WhatsApp message to send. Save calls lead_log once (p_call when
/// the call log has it, p_task for the task it answers). It cannot close without a disposition and a next
/// action, or a close: Won, Lost, Disqualified or Nurture.
class LeadOutcomeSheet extends ConsumerStatefulWidget {
  const LeadOutcomeSheet({super.key, required this.page, required this.call, this.task});

  final LeadPage page;
  final OutcomeCall call;

  /// The task the call was for, when it came from one.
  final LeadTask? task;

  @override
  ConsumerState<LeadOutcomeSheet> createState() => _LeadOutcomeSheetState();
}

class _LeadOutcomeSheetState extends ConsumerState<LeadOutcomeSheet> {
  String? _result;
  final Set<String> _tags = {};
  final _note = TextEditingController();
  final Map<String, Object?> _answers = {};
  final Map<String, TextEditingController> _typed = {};
  NextChoice? _choice;
  DateTime? _callBackAt;
  final Set<String> _doNow = {};

  // What the customer said after a connected call (note 24), and what each pick still needs: the day for
  // Call me later; Nurture until a day, or Lost with its reason, for Not interested.
  String? _said;
  DateTime? _laterAt;
  String _notClose = 'nurture';
  DateTime? _nurtureUntil;
  String? _lostReason;
  final _lostTyped = TextEditingController();
  bool _busy = false;
  String? _error;

  // Steps that went through, so a second Save does not repeat them.
  bool _visitBooked = false;
  bool _wonDone = false;
  WonMade? _won;

  // Build 16 (D2): the first call form, at a lead's first Connected call
  FirstCallAnswers? _first;

  LeadRow get _lead => widget.page.lead;

  /// The task this call answers: the one it was dialled for, else the earliest open call task of mine.
  String? get _taskId {
    final given = widget.call.taskId ?? widget.task?.id;
    if (given != null) return given;
    final me = ref.read(meProvider).valueOrNull?.id;
    final calls = [for (final t in widget.page.tasks) if (t.isCall && (t.ownerId == me || t.coverId == me)) t]..sort((a, b) => a.dueAt.compareTo(b.dueAt));
    return calls.isEmpty ? null : calls.first.id;
  }

  bool get _needsNext => _lead.isOpen || _lead.isNurture;

  /// A typed No answer, Busy or Switched off (not in the call log) is kept as a note and moves no date
  /// (Build 18, solution section 21, rule 3): it asks for no next action.
  bool get _typedTry =>
      (ref.read(crmSettingsProvider).valueOrNull?.followUpRulesOn ?? true) && !widget.call.verified && LeadWords.unanswered.contains(_result);

  bool get _wantsNext => _needsNext && !_typedTry;

  @override
  void initState() {
    super.initState();
    if (_lead.wantsFirstCall) _first = FirstCallAnswers(_lead);
    final c = widget.call;
    final s = c.seconds;
    if (c.verified && c.answered == true && s != null) {
      final min = ref.read(crmSettingsProvider).valueOrNull?.minTalkSeconds ?? 20;
      _result = s >= min ? 'talked' : 'no_answer';
    } else if (c.verified && c.answered == false) {
      _result = 'no_answer';
    }
  }

  @override
  void dispose() {
    _first?.dispose();
    _note.dispose();
    _lostTyped.dispose();
    for (final c in _typed.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String key) => _typed.putIfAbsent(key, TextEditingController.new);

  NextProposal? _proposal() {
    final r = _result;
    if (r == null || !_wantsNext) return null;
    final said = r == 'talked' ? _said : null;
    return ref.watch(leadProposalProvider((lead: _lead.id, result: r, task: _taskId, said: said))).valueOrNull;
  }

  NextChoice? _effective(NextProposal? p) {
    if (_choice != null) return _choice;
    if (_result == 'call_back') {
      final at = _callBackAt;
      return at == null ? null : NextChoice(type: 'call', at: at, ownerId: p?.ownerId, reason: 'Customer asked to be called then');
    }
    final said = _said;
    if (_result == 'talked' && said != null) {
      final now = ref.read(clockProvider)();
      final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
      return saidChoice(
        said,
        proposal: p,
        now: now,
        followUp: settings.followUp,
        callAt: _laterAt,
        close: _notClose,
        until: _nurtureUntil,
        reason: _notClose == 'lost' ? _lostWords : null,
      );
    }
    return p == null ? null : NextChoice.fromProposal(p);
  }

  /// The reason a Lost after Not interested gives: a pick, or typed.
  String? get _lostWords {
    final typed = _lostTyped.text.trim();
    return typed.isNotEmpty ? typed : _lostReason;
  }

  void _setResult(String r) {
    setState(() {
      _result = r;
      _choice = null;
      _error = null;
      if (r != 'talked') _said = null;
    });
  }

  void _setSaid(String said) {
    setState(() {
      _said = _said == said ? null : said;
      _choice = null;
      _error = null;
    });
  }

  Future<void> _pickLater() async {
    final now = ref.read(clockProvider)();
    final at = await pickMoment(context, now: now, initial: _laterAt);
    if (at != null && mounted) setState(() => _laterAt = at);
  }

  Future<void> _pickUntil() async {
    final now = ref.read(clockProvider)();
    final today = OfficeTime.todayOf(now);
    final d = await pickDate(context, now: now, initial: _nurtureUntil, first: DateTime(today.year, today.month, today.day + 1));
    if (d != null && mounted) setState(() => _nurtureUntil = d);
  }

  Map<String, dynamic> _answerValues() {
    final out = <String, dynamic>{};
    for (final e in _answers.entries) {
      if (e.value != null) out[e.key] = e.value;
    }
    for (final e in _typed.entries) {
      final t = e.value.text.trim();
      if (t.isEmpty) continue;
      out[e.key] = switch (e.key) {
        'monthly_bill' || 'sanctioned_kw' => num.tryParse(t.replaceAll(',', '').replaceAll('₹', '')),
        _ => t,
      };
    }
    out.removeWhere((k, v) => v == null);
    return out;
  }

  Future<void> _change(NextProposal? p) async {
    final now = ref.read(clockProvider)();
    final current = _effective(p);
    final picked = await openNextActionSheet(
      context,
      page: widget.page,
      initial: current,
      proposal: _result == 'call_back' ? null : p,
      nowLine: current == null
          ? 'Pick what happens next'
          : 'Proposed: ${nextLine(type: current.type, at: current.at, until: current.until, label: p?.label?.toLowerCase(), now: now)}',
      allowClose: true,
    );
    if (picked != null && mounted) setState(() => _choice = picked);
  }

  Future<void> _pickCallBack() async {
    final now = ref.read(clockProvider)();
    final at = await pickMoment(context, now: now, initial: _callBackAt);
    if (at != null && mounted) setState(() => _callBackAt = at);
  }

  Future<void> _save(NextProposal? proposal) async {
    if (_busy) return;
    final now = ref.read(clockProvider)();
    final choice = _effective(proposal);
    String? problem;
    if (_result == null) {
      problem = 'Pick how the call went.';
    } else if (_wantsNext && _result == 'talked' && _said == null && _choice == null) {
      problem = 'Pick what ${_lead.firstName} said.';
    } else if (_wantsNext) {
      if (choice == null) {
        problem = switch (_said) {
          _ when _result == 'call_back' => 'Pick when to call back.',
          'call_later' => 'Pick when to call back.',
          'ready_to_book' => 'Pick the day to collect the booking.',
          'thinking' => 'Pick the day ${_lead.firstName} will decide.',
          _ => 'Pick the next action.',
        };
      } else {
        problem = nextProblem(choice, now: now, proposal: _result == 'call_back' ? null : proposal);
      }
    }
    final first = _result == 'talked' ? _first : null;
    if (problem == null && first != null && first.missing.isNotEmpty && !(choice?.closes ?? false)) {
      problem = 'Still a must: ${[for (final k in first.missing) LeadWords.of(LeadWords.firstCallMusts, k)].join(', ')}.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // A visit or Won goes through its own page first; the log then carries no next action.
      if (_wantsNext && choice?.type == 'site_visit' && !_visitBooked) {
        final booked = await navigator.push<bool>(MaterialPageRoute(builder: (_) => BookVisitPage(page: widget.page)));
        if (booked != true) return;
        _visitBooked = true;
      }
      if (_wantsNext && choice?.type == 'won' && !_wonDone) {
        final made = await navigator.push<WonMade>(MaterialPageRoute(builder: (_) => WonPage(page: widget.page)));
        if (made == null) return;
        _wonDone = true;
        _won = made;
      }
      final next = _wantsNext && choice != null ? nextPayload(choice, proposal) : null;
      final note = _note.text.trim();
      final answers = _result == 'talked' && first == null ? _answerValues() : const <String, dynamic>{};
      if (first != null) {
        // the first call ends through its form: the answers, then the Connected call with its ending
        await repo.firstCall(_lead.id, {...first.values}, end: {
          'kind': widget.call.kind,
          if (note.isNotEmpty) 'note': note,
          'tags': _tags.toList(),
          if (_said != null) 'said': _said,
          if (next != null) 'next': next,
          if (_taskId != null) 'task': _taskId,
          if (widget.call.callId != null) 'call': widget.call.callId,
        });
      } else {
        await repo.log(
          _lead.id,
          kind: widget.call.kind,
          result: _result,
          note: note.isEmpty ? null : note,
          tags: _result == 'talked' ? _tags.toList() : const [],
          details: {
            if (_result == 'talked' && _said != null) 'said': _said,
            if (answers.isNotEmpty) 'answers': answers,
          },
          next: next,
          task: _taskId,
          call: widget.call.callId,
        );
      }
      container.invalidate(leadPageProvider(_lead.id));
      container.invalidate(leadListProvider);
      final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
      final doNow = [for (final m in doNowMessages(widget.page, settings)) if (_doNow.contains(m.key)) m];
      final when = choice == null || choice.at == null ? '' : ' Next: ${LeadWords.of(LeadWords.actionVerbs, choice.type).toLowerCase()}, ${OfficeTime.dayAndTime(choice.at!, now: now)}.';
      navigator.pop(OutcomeSaved(words: 'Call saved.$when', doNow: doNow, won: _won));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(clockProvider)();
    final lead = _lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final settings = ref.watch(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final call = widget.call;
    // Build 19 (solution, section 24): the plan sets the next step; only leads.all changes it
    final canChange = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{}).seesAll;
    // a call from the call log shorter than the minimum talk time is a try, never Connected (too_short)
    final short = call.verified && (call.seconds ?? 0) < settings.minTalkSeconds;
    final proposal = _proposal();
    final picked = _result == 'talked' ? _said : null;
    final loading = _result != null && _wantsNext && _result != 'call_back' && picked == null && proposal == null && _choice == null;
    final choice = _effective(proposal);
    final talked = _result == 'talked';
    final first = talked ? _first : null;
    final missing = talked && first == null ? askOnceAnswers(lead) : const <String>[];
    // a visit that was not done: the visit pick says Book the visit again (solution, section 4)
    final missed = talked ? missedVisit(widget.page.visits) : null;
    // nothing to send someone who is not interested
    final doNow = talked && _said != 'not_interested' ? doNowMessages(widget.page, settings) : const <LeadMessage>[];

    final started = call.startedAt;
    final ended = started?.add(Duration(seconds: call.seconds ?? 0));
    final line = [
      lead.name,
      if (ended != null) 'ended ${OfficeTime.clock(OfficeTime.wall(ended))}',
      if ((call.seconds ?? 0) > 0) talkTime(call.seconds!),
      if (!call.verified && call.kind == 'call') 'logged by hand',
    ].join(' · ');

    final sheet = LeadSheetBody(children: [
      LeadSheetTitle(
        title: call.kind == 'whatsapp_call' ? 'How did the WhatsApp call go?' : 'How did the call go?',
        line: line,
        trailing: call.kind == 'whatsapp_call'
            ? null
            : ArkaVerified(verified: call.verified, text: call.verified ? 'In the call log' : 'Not verified'),
      ),
      const ArkaGap(14),
      ArkaChips(children: [
        for (final r in LeadWords.pickableResults)
          if (!(short && r == 'talked')) pickChip(LeadWords.callResults[r]!, on: _result == r, onTap: () => _setResult(r)),
      ]),
      if (first != null)
        FirstCallForm(
          lead: lead,
          answers: first,
          save: (changed) => ref.read(leadsRepositoryProvider).firstCall(lead.id, changed),
          maxAge: settings.loanMaxAge,
          wide: ArkaFrame.isWide(context),
        ),
      if (talked) ...[
        // one quick pick first: what the customer said decides the next follow-up (note 24)
        ArkaLabel('What ${lead.firstName} said'),
        ArkaGroup(children: [
          for (final k in LeadWords.saidPicks)
            ArkaCell(
              leading: ArkaCheck(state: _said == k ? ArkaCheckState.done : ArkaCheckState.open),
              title: k == 'wants_visit' && missed != null ? 'Book the visit again' : LeadWords.said[k]!,
              titleStyle: ArkaType.titleSmall,
              subtitle: k == 'wants_visit' && missed != null
                  ? 'The visit of ${OfficeTime.shortDay(missed.visitAt)} was not done: ${missedVisitWords(missed)}'
                  : LeadWords.saidLines[k],
              dense: true,
              onTap: () => _setSaid(k),
            ),
        ]),
        const ArkaLabel('Talked about'),
        ArkaChips(children: [
          for (final t in [...LeadWords.connectedPicks, if (lead.stagePosition < 5) 'asked_quote_or_visit'])
            pickChip(LeadWords.of(LeadWords.tags, t), on: _tags.contains(t), onTap: () => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t))),
        ]),
      ],
      if (_result != null && !LeadWords.unanswered.contains(_result)) ...[
        if (!talked) ArkaLabel('In your words'),
        Padding(
          padding: EdgeInsets.fromLTRB(16, talked ? 10 : 0, 16, 0),
          child: ArkaTextArea(hint: talked ? 'What was said, if the picks do not cover it' : 'Anything to add', controller: _note, lines: 3),
        ),
        if (talked) const ArkaCaption("Picks are quicker than typing; the words are optional and become the call's note."),
      ],
      if (missing.isNotEmpty) ...[
        const ArkaLabel('Still to ask, for the rating'),
        ArkaForm(children: [for (final k in missing) _answerField(k, now)]),
        const ArkaCaption('One tap each. With these the rating fills by itself; anything left is asked on the next call.'),
      ],
      if (_result != null && _wantsNext) ...[
        const ArkaLabel('Next follow-up'),
        if (saidNeedsDay(picked, proposal) && _choice == null) ...[
          ArkaChips(children: [
            for (final q in picked == 'ready_to_book' ? _bookingTimes(now, settings) : quickTimes(now: now, time: settings.followUp))
              pickChip(q.label, on: _laterAt != null && q.at.difference(_laterAt!).inMinutes.abs() < 1, onTap: () => setState(() => _laterAt = q.at)),
            pickChip('Pick a day', on: false, onTap: _pickLater),
          ]),
          DueField(
            text: _laterAt != null
                ? '${picked == 'ready_to_book' ? 'Collect the booking' : 'Call'}, ${OfficeTime.dayAndTime(_laterAt!, now: now)}'
                : switch (picked) {
                    'ready_to_book' => 'The day to collect the booking, within ${settings.collectBookingDays} days',
                    'thinking' => 'The day ${lead.firstName} will decide',
                    _ => 'The day ${lead.firstName} asked for',
                  },
            onTap: _pickLater,
          ),
          if (canChange) Center(child: ArkaButton('Another next action', kind: ArkaButtonKind.plain, onPressed: () => _change(proposal))),
        ] else if (picked == 'not_interested' && _choice == null) ...[
          ArkaChips(children: [
            pickChip('Nurture for later', on: _notClose == 'nurture', onTap: () => setState(() => _notClose = 'nurture')),
            pickChip('Lost', on: _notClose == 'lost', onTap: () => setState(() => _notClose = 'lost')),
          ]),
          if (_notClose == 'nurture') ...[
            const ArkaGap(10),
            ArkaChips(children: [
              for (final m in _nurtureTimes(now))
                pickChip(m.label, on: choice?.until == m.day, onTap: () => setState(() => _nurtureUntil = m.day)),
              pickChip('Pick a date', on: false, onTap: _pickUntil),
            ]),
            DueField(text: 'Until ${OfficeTime.date(choice?.until ?? _nurtureTimes(now).last.day, now: now)}', onTap: _pickUntil),
          ] else ...[
            const ArkaGap(10),
            ArkaChips(children: [
              for (final r in LeadWords.lostReasons) pickChip(r, on: _lostReason == r && _lostTyped.text.trim().isEmpty, onTap: () => setState(() => _lostReason = r)),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: ArkaTextArea(hint: 'Or the reason in your words', controller: _lostTyped, lines: 2, onChanged: (_) => setState(() {})),
            ),
          ],
        ] else if (_result == 'call_back' && _choice == null) ...[
          ArkaChips(children: [
            for (final q in _callBackTimes(now, settings))
              pickChip(q.label, on: _callBackAt != null && q.at.difference(_callBackAt!).inMinutes.abs() < 1, onTap: () => setState(() => _callBackAt = q.at)),
            pickChip('Pick a time', on: false, onTap: _pickCallBack),
          ]),
          DueField(text: _callBackAt == null ? 'When ${lead.firstName} asked to be called' : OfficeTime.dayAndTime(_callBackAt!, now: now), onTap: _pickCallBack),
          if (canChange) Center(child: ArkaButton('Another next action', kind: ArkaButtonKind.plain, onPressed: () => _change(proposal))),
        ] else if (talked && picked == null && _choice == null)
          // the pick comes first: a Connected call no longer jumps to a visit by itself (note 24)
          ArkaGroup(children: [
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.info, color: ArkaTileColor.softGray),
              title: 'Pick what ${lead.firstName} said first',
              titleStyle: ArkaType.titleSmall,
              subtitle: 'The next follow-up follows from it',
              trailing: canChange ? LeadLink('Change', onTap: () => _change(proposal)) : null,
            ),
          ])
        else
          ArkaGroup(children: [
            ArkaCell(
              leading: LeadTile.action(choice?.type ?? 'call').build(),
              title: loading ? 'Working out the next action' : (choice == null ? 'Pick the next action' : _choiceTitle(choice, now)),
              titleStyle: ArkaType.titleBold,
              subtitle: loading || choice == null ? null : _choiceLine(choice, proposal, staff),
              trailing: canChange ? LeadLink('Change', onTap: () => _change(proposal)) : null,
            ),
          ]),
        ArkaCaption(_choice != null
            ? 'Your choice. Change again, or go back to what the plan proposed.'
            : switch (picked) {
                'wants_visit' => 'Save opens the booking: the day, the slot and who goes.',
                'ready_to_book' => 'Closed only by Won, with the booking amount and its receipt. Note the place in the words above.',
                'wants_quote' => 'The quote is next.',
                'thinking' => proposal != null && proposalFitsSaid('thinking', proposal) && _laterAt == null
                    ? 'The call on the day ${lead.firstName} decides.'
                    : 'Ask the day ${lead.firstName} will decide, and call that day. More than 30 days away goes to Nurture.',
                'family_money' => 'Waiting on family or money shows as a risk on the lead.',
                'comparing' => 'Comparing other installers shows as a risk on the lead.',
                'call_later' => 'The day ${lead.firstName} asked for. Nothing goes to ${lead.firstName} by itself.',
                'not_interested' => 'Nurture brings the lead back that day with one call. Lost keeps the history, and the lead can open again.',
                null when talked => 'Where ${lead.firstName} stands decides the next follow-up.',
                _ when short => 'Shorter than ${settings.minTalkSeconds} seconds: a try, not a talk. Arka plans the next one.',
                _ => (proposal?.why ?? '').isNotEmpty && !talked ? '${proposal!.why}.' : 'Arka plans the next step from how the call went.',
              }),
      ],
      if (_typedTry && _needsNext)
        const ArkaNote(
          icon: ArkaIcons.info,
          kind: ArkaNoteKind.gold,
          text: 'This call is not in the call log, so it is kept as a note and the follow-up stays where it is. Call from Arka on the phone and the try counts.',
        ),
      if (doNow.isNotEmpty) ...[
        const ArkaLabel('Do now'),
        ArkaGroup(children: [
          for (final m in doNow)
            ArkaCell(
              leading: const ArkaTile(icon: ArkaIcons.whatsapp, color: ArkaTileColor.teal),
              title: m.label,
              subtitle: 'On WhatsApp, from the saved messages',
              trailing: ArkaSwitch(value: _doNow.contains(m.key), onChanged: (on) => setState(() => on ? _doNow.add(m.key) : _doNow.remove(m.key))),
            ),
        ]),
      ],
      if (_error != null) ArkaNote(icon: ArkaIcons.info, kind: ArkaNoteKind.gold, text: _error!),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: ArkaButton(_busy ? 'Saving' : _saveLabel(choice), block: true, onPressed: _busy ? null : () => _save(proposal)),
      ),
    ]);

    if (!call.afterCall) return sheet;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _error = 'Pick how the call went and the next action, then Save. The call waits for its outcome.');
      },
      child: sheet,
    );
  }

  /// Collect the booking: tomorrow and the next days at the follow-up time, within the days in Settings.
  List<({String label, DateTime at})> _bookingTimes(DateTime now, CrmSettings settings) {
    final today = OfficeTime.todayOf(now);
    final t = settings.followUp;
    return [
      for (var d = 1; d <= settings.collectBookingDays; d++)
        if (DateTime(today.year, today.month, today.day + d).weekday != DateTime.sunday)
          (
            label: '${d == 1 ? 'Tomorrow' : OfficeTime.dayWord(DateTime(today.year, today.month, today.day + d), now: now).substring(0, 3)}, '
                '${OfficeTime.clockShort(DateTime(2000, 1, 1, t.hour, t.minute))}',
            at: OfficeTime.at(DateTime(today.year, today.month, today.day + d), t.hour, t.minute),
          ),
    ];
  }

  String _saveLabel(NextChoice? c) {
    if (c?.type == 'site_visit' && !_visitBooked) return 'Save, book the visit next';
    if (c?.type == 'won' && !_wonDone) return 'Save, make the job next';
    return 'Save';
  }

  /// "Call on Fri 6 Nov, 11:00 am".
  String _choiceTitle(NextChoice c, DateTime now) => switch (c.type) {
        'site_visit' => 'Book the site visit',
        'nurture' => c.until == null ? 'Nurture' : 'Nurture until ${OfficeTime.date(c.until!, now: now)}',
        'lost' => 'Lost: ${c.reason ?? ''}',
        'disqualified' => 'Disqualified: ${c.reason ?? ''}',
        'won' => 'Won: make the job',
        _ => '${LeadWords.of(LeadWords.actionVerbs, c.type)} on ${c.at == null ? 'a time to pick' : OfficeTime.dayAndTime(c.at!, now: now)}',
      };

  /// "Follow-up 2 of 4 after the quote · Aryan".
  String _choiceLine(NextChoice c, NextProposal? p, StaffDirectory staff) {
    final owner = c.ownerId == null ? (p?.ownerName) : staff.nameOf(c.ownerId, nobody: p?.ownerName ?? '');
    final label = _choice == null ? (p?.label ?? (p == null ? null : cadenceLabel(p.cadence, p.step, p.of))) : c.reason;
    return [
      if (label != null && label.isNotEmpty) capital(label),
      if (c.timed && owner != null && owner.isNotEmpty) owner,
    ].join(' · ');
  }

  /// Nurture for a month, two or three, as the Next action sheet offers it.
  List<({String label, DateTime day})> _nurtureTimes(DateTime now) {
    final today = OfficeTime.todayOf(now);
    return [
      (label: 'A month', day: DateTime(today.year, today.month + 1, today.day)),
      (label: '2 months', day: DateTime(today.year, today.month + 2, today.day)),
      (label: '3 months', day: DateTime(today.year, today.month + 3, today.day)),
    ];
  }

  List<({String label, DateTime at})> _callBackTimes(DateTime now, CrmSettings settings) {
    final today = OfficeTime.todayOf(now);
    final wall = OfficeTime.wall(now);
    return [
      (label: 'In 1 hour', at: now.add(const Duration(hours: 1))),
      if (wall.hour < 17) (label: 'Today, 5 pm', at: OfficeTime.at(today, 17, 0)),
      quickTimes(now: now, time: settings.followUp).first,
    ];
  }

  Widget _answerField(String key, DateTime now) {
    final label = LeadWords.answerLabels[key] ?? LeadWords.plain(key);
    Widget chips(Map<Object, String> options) => Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in options.entries)
              pickChip(e.value, on: _answers[key] == e.key, onTap: () => setState(() => _answers[key] = _answers[key] == e.key ? null : e.key)),
          ]),
        );
    switch (key) {
      case 'own_house':
        return ArkaField(label: label, child: chips(const {true: 'Own house', false: 'Rented'}));
      case 'discom':
        return ArkaField(label: label, child: chips({for (final d in LeadWords.discoms) d: d}));
      case 'pay_way':
        return ArkaField(label: label, child: chips(const {'own_funds': 'Own funds', 'bank_loan': 'Bank loan', 'not_decided': 'Not decided'}));
      case 'roof_type':
        return ArkaField(label: label, child: chips(LeadWords.roofs));
      case 'decides_by':
        final today = OfficeTime.todayOf(now);
        final picked = _answers[key];
        return ArkaField(
          label: label,
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in decidesChoices(today).entries)
              pickChip(d.key, on: picked == OfficeTime.dayKey(d.value), onTap: () => setState(() => _answers[key] = OfficeTime.dayKey(d.value))),
            pickChip(picked is String && picked.length == 10 ? OfficeTime.date(DateTime.parse(picked), now: now) : 'Pick a date', on: false, onTap: () async {
              final d = await pickDate(context, now: now);
              if (d != null && mounted) setState(() => _answers[key] = OfficeTime.dayKey(d));
            }),
          ]),
        );
      case 'monthly_bill':
        return ArkaField(label: '$label, in ₹', child: ArkaFieldText(controller: _controller(key), hint: 'About 3,000', keyboardType: TextInputType.number));
      case 'sanctioned_kw':
        return ArkaField(label: '$label, in kW', child: ArkaFieldText(controller: _controller(key), hint: 'From the bill', keyboardType: const TextInputType.numberWithOptions(decimal: true)));
      default:
        return ArkaField(label: label, child: ArkaFieldText(controller: _controller(key), hint: key == 'worry' ? 'What worries them most' : 'In their words'));
    }
  }
}
