import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import 'book_visit_page.dart';
import 'help_ask_page.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// How did the call go? Every call ends here with its result, what was said, and a next step (SCHEMA.md,
/// Things to know 1). Call again is lead_log_call with p_next_at. Any other next step is its own action and
/// goes first (survey_book or survey_move, help_ask, a quote task, lead_mark_later, lead_mark_lost), then
/// lead_log_call without p_next_at. The call closes the task it came from (p_task). It returns 'requirement'
/// when the requirement form should open next.
class CallOutcomeSheet extends ConsumerStatefulWidget {
  const CallOutcomeSheet({super.key, required this.page, this.task});

  final LeadPage page;

  /// The call task this call answers, when it was opened from one.
  final LeadTask? task;

  @override
  ConsumerState<CallOutcomeSheet> createState() => _CallOutcomeSheetState();
}

class _CallOutcomeSheetState extends ConsumerState<CallOutcomeSheet> {
  static const _soon = {
    'In 10 min': Duration(minutes: 10),
    'In 30 min': Duration(minutes: 30),
    'In 1 hour': Duration(hours: 1),
    'In 3 hours': Duration(hours: 3),
  };

  String? _result;
  final _note = TextEditingController();
  final Set<String> _tags = {};
  String? _payWay;
  String? _taskId;

  bool _again = false;
  String? _againPick;
  DateTime? _againAt;
  bool _quote = false;
  bool _quoteQueue = false;
  bool _visit = false;
  bool _help = false;
  bool _later = false;
  DateTime? _laterUntil;
  String? _laterPick;
  bool _lost = false;
  String? _lostReason;
  final _lostTyped = TextEditingController();
  bool _requirement = false;

  // Steps that already went through, so a second Save does not repeat them.
  bool _visitDone = false;
  bool _helpDone = false;
  bool _payDone = false;
  bool _quoteDone = false;
  bool _closeDone = false;

  bool _busy = false;
  String? _error;

  LeadRow get _lead => widget.page.lead;
  List<LeadTask> get _callTasks => [for (final t in widget.page.tasks) if (t.isCall) t];
  VisitBooking? get _movable => firstOr(widget.page.visits, (v) => v.isOpen);
  bool get _visitMet => widget.page.visits.any((v) => v.status == 'met');

  /// Open leads, and Later leads on or after their call-back date (the call brings them back), need a next step.
  bool get _needsNext {
    if (_lead.isOpen) return true;
    final revive = _lead.reviveOn;
    return _lead.status == 'later' && revive != null && !revive.isAfter(OfficeTime.today());
  }

  bool get _remainingTask => widget.page.tasks.any((t) => t.id != _taskId);

  bool get _hasNextStep =>
      _again || _quote || _visit || _visitDone || _help || _helpDone || _later || _lost || _remainingTask;

  @override
  void initState() {
    super.initState();
    final given = widget.task;
    _taskId = given != null && _callTasks.any((t) => t.id == given.id) ? given.id : null;
    if (_taskId == null) {
      final me = ref.read(meProvider).valueOrNull?.id;
      _taskId = firstOr(_callTasks, (t) => t.ownerId == me)?.id;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _lostTyped.dispose();
    super.dispose();
  }

  void _setResult(String? r) {
    setState(() {
      _result = r;
      final nothingTicked = !(_again || _quote || _visit || _help || _later || _lost);
      if (nothingTicked && (r == 'no_answer' || r == 'busy' || r == 'switched_off')) {
        _again = true;
        _againPick = 'In 1 hour';
      }
      if (nothingTicked && r == 'call_back') _again = true;
    });
  }

  /// Ticks one next step; Lost stands alone, and Later does not go with another call, a visit or help.
  void _tick(String step) {
    setState(() {
      switch (step) {
        case 'again':
          _again = !_again;
          if (_again) _later = _lost = false;
        case 'quote':
          _quote = !_quote;
          if (_quote) _lost = false;
        case 'visit':
          _visit = !_visit;
          if (_visit) _later = _lost = false;
        case 'help':
          _help = !_help;
          if (_help) _later = _lost = false;
        case 'later':
          _later = !_later;
          if (_later) _again = _visit = _help = _lost = false;
        case 'lost':
          _lost = !_lost;
          if (_lost) _again = _visit = _help = _later = _quote = _requirement = false;
        case 'requirement':
          _requirement = !_requirement;
          if (_requirement) _lost = false;
      }
    });
  }

  DateTime? _againWall() {
    final p = _againPick;
    if (p == null) return null;
    final d = _soon[p];
    return d != null ? OfficeTime.now().add(d) : _againAt;
  }

  String? get _lostText {
    if (_lostReason == null) return null;
    if (_lostReason == '_typed') {
      final t = _lostTyped.text.trim();
      return t.isEmpty ? null : t;
    }
    return _lostReason;
  }

  String get _saveLabel {
    if (_visit && !_visitDone) return 'Save, book the visit next';
    if (_help && !_helpDone) return 'Save, ask for help next';
    if (_requirement) return 'Save, fill in the requirement next';
    return 'Save';
  }

  Future<void> _pickAgain() async {
    final at = await pickDayAndTime(context, initial: _againAt);
    if (at == null || !mounted) return;
    setState(() {
      _againPick = 'picked';
      _againAt = at;
    });
  }

  Future<void> _pickLater() async {
    final today = OfficeTime.today();
    final day = await pickDay(context, initial: _laterUntil ?? DateTime(today.year, today.month, today.day + 7), first: DateTime(today.year, today.month, today.day + 1));
    if (day == null || !mounted) return;
    setState(() {
      _laterPick = 'picked';
      _laterUntil = day;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    String? problem;
    final again = _again ? _againWall() : null;
    if (_result == null) {
      problem = 'Pick how the call went.';
    } else if (_needsNext && !_hasNextStep) {
      problem = 'Pick what happens next. Every call ends with a next step, or with Later or Lost.';
    } else if (_again && again == null) {
      problem = 'Pick when to call again.';
    } else if (again != null && !OfficeTime.moment(again).isAfter(DateTime.now().toUtc())) {
      problem = 'That call-again time has passed. Pick a later time.';
    } else if (_later && _laterUntil == null) {
      problem = 'Pick the date for Later.';
    } else if (_lost && _lostText == null) {
      problem = 'Give the reason it is lost.';
    }
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    final lead = _lead;
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final meId = ref.read(meProvider).valueOrNull?.id;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // 1. The steps that open their own page: the visit, then the help request.
      if (_visit && !_visitDone) {
        final booked = await navigator.push<bool>(MaterialPageRoute(builder: (_) => BookVisitPage(page: widget.page, booking: _movable)));
        if (booked != true) return;
        _visitDone = true;
      }
      if (_help && !_helpDone) {
        final sent = await navigator.push<bool>(MaterialPageRoute(builder: (_) => HelpAskPage(page: widget.page, message: note)));
        if (sent != true) return;
        _helpDone = true;
      }
      // 2. How they pay, the quote task, then Later or Lost.
      if (_payWay != null && _payWay != lead.payWay && !_payDone) {
        await repo.update(lead.id, {'pay_way': _payWay});
        _payDone = true;
      }
      if (_quote && !_quoteDone) {
        await repo.addQuoteTask(lead.id, owner: _quoteQueue ? null : meId, queue: _quoteQueue);
        _quoteDone = true;
      }
      if (_later && !_closeDone) {
        await repo.markLater(lead.id, _laterUntil!, reason: note);
        _closeDone = true;
      }
      if (_lost && !_closeDone) {
        await repo.markLost(lead.id, _lostText!, note: note);
        _closeDone = true;
      }
      // 3. The call itself, closing the task it came from; Call again is its next step.
      await repo.logCall(
        lead.id,
        _result!,
        note: note,
        tags: _tags.toList(),
        nextAt: again == null ? null : OfficeTime.moment(again),
        task: _taskId,
      );
      refreshAfterAction(container, lead.id);
      navigator.pop(_requirement ? 'requirement' : 'saved');
      messenger.showSnackBar(const SnackBar(content: Text('Call saved.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
      if (_visitDone || _helpDone || _payDone || _quoteDone || _closeDone) refreshAfterAction(container, lead.id);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = _lead;
    final helper = lead.telecallerName ?? 'Anjali';
    final me = ref.watch(meProvider).valueOrNull;
    final today = OfficeTime.today();
    final next = OfficeTime.nextWorkingDay(today);
    final nextLabel = OfficeTime.daysBetween(today, next) == 1 ? 'Tomorrow 11 am' : '${DateFormat('EEE').format(next)} 11 am';
    final again = _againWall();
    final payKnown = lead.payWay == 'own_funds' || lead.payWay == 'bank_loan';
    final canHelp = widget.page.openHelp == null && !_helpDone;
    final helpWho = lead.telecallerId == me?.id ? 'someone' : helper;
    final canVisit = _movable != null || !_visitMet;
    final remaining = [for (final t in widget.page.tasks) if (t.id != _taskId) t];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 2),
                child: Text('How did the call go?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  [lead.name, if (lead.mainPhone != null) showPhone(lead.mainPhone!), 'typed by hand until the call log is connected'].join(', '),
                  style: const TextStyle(fontSize: 13, color: ArkaColors.ink2),
                ),
              ),
              if (!_needsNext)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Note(
                    icon: Icons.info_outline,
                    text: lead.status == 'later'
                        ? 'This lead is Later until ${OfficeTime.date(lead.reviveOn ?? today)}. The call is kept on its history.'
                        : 'This lead is ${LeadWords.of(LeadWords.statuses, lead.status)}. The call is kept on its history only.',
                  ),
                ),
              OneOf<String>(options: LeadWords.callResults, value: _result, onChanged: _setResult),
              const SectionLabel('What they said'),
              FormBox(controller: _note, hint: 'In your own words', lines: 3),
              SomeOf(
                options: {for (final t in LeadWords.callTags) t: LeadWords.tags[t]!},
                values: _tags,
                onChanged: (v) => setState(() => _tags
                  ..clear()
                  ..addAll(v)),
              ),
              if (!payKnown) ...[
                const SectionLabel('How they will pay'),
                OneOf<String>(
                  options: const {'own_funds': 'Own funds', 'bank_loan': 'Bank loan', 'not_decided': 'Not decided'},
                  value: _payWay ?? (lead.payWay == 'not_decided' ? 'not_decided' : null),
                  onChanged: (v) => setState(() => _payWay = v),
                ),
                const Caption('Shown until it is known. It shows under the name on every list.'),
              ],
              if (_callTasks.isNotEmpty) ...[
                const SectionLabel('This call is for'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: DropdownButtonFormField<String>(
                    value: _taskId ?? '',
                    isExpanded: true,
                    items: [
                      for (final t in _callTasks)
                        DropdownMenuItem(
                          value: t.id,
                          child: Text('${shortStep(t.title, lead.name)}, ${OfficeTime.late(t.dueAt) ?? OfficeTime.when(t.dueAt)}',
                              overflow: TextOverflow.ellipsis),
                        ),
                      const DropdownMenuItem(value: '', child: Text('A call of its own, no task')),
                    ],
                    onChanged: (v) => setState(() => _taskId = v == null || v.isEmpty ? null : v),
                  ),
                ),
                const Caption('The task closes with this result.'),
              ],
              if (_needsNext) ...[
                const SectionLabel('What happens next, one or more'),
                Group(children: [
                  _Step(
                    title: 'Call again',
                    subtitle: _again && again != null ? OfficeTime.dayAndTime(OfficeTime.moment(again)) : 'In 10 or 30 min, an hour, tomorrow, or pick a day',
                    on: _again,
                    onTap: () => _tick('again'),
                    child: ChipWrap(children: [
                      for (final p in _soon.keys)
                        ArkaChip(label: p, selected: _againPick == p, onTap: () => setState(() => _againPick = p)),
                      ArkaChip(
                        label: nextLabel,
                        selected: _againPick == 'next',
                        onTap: () => setState(() {
                          _againPick = 'next';
                          _againAt = DateTime(next.year, next.month, next.day, 11);
                        }),
                      ),
                      ArkaChip(label: 'Pick a day and time', selected: _againPick == 'picked', onTap: _pickAgain),
                    ]),
                  ),
                  _Step(
                    title: 'Make a quote task',
                    subtitle: _quoteQueue ? 'For the office queue, today by 7 pm' : 'For you, today by 7 pm',
                    on: _quote,
                    onTap: () => _tick('quote'),
                    child: ChipWrap(children: [
                      ArkaChip(label: 'I make it', selected: !_quoteQueue, onTap: () => setState(() => _quoteQueue = false)),
                      ArkaChip(label: 'Office queue', selected: _quoteQueue, onTap: () => setState(() => _quoteQueue = true)),
                    ]),
                  ),
                  if (canVisit)
                    _Step(
                      title: _movable == null ? 'Book a visit' : 'Move the visit',
                      subtitle: _visitDone ? 'Done' : 'The booking page opens when you save',
                      on: _visit || _visitDone,
                      onTap: _visitDone ? null : () => _tick('visit'),
                    ),
                  _Step(
                    title: 'Fill in the requirement',
                    subtitle: 'The form opens after the call is saved',
                    on: _requirement,
                    onTap: () => _tick('requirement'),
                  ),
                  if (canHelp || _helpDone)
                    _Step(
                      title: 'Ask $helpWho to help',
                      subtitle: _helpDone ? 'Sent' : 'The help page opens when you save; the lead stays yours',
                      on: _help || _helpDone,
                      onTap: _helpDone ? null : () => _tick('help'),
                    ),
                  _Step(
                    title: 'Later, until a date',
                    subtitle: _later && _laterUntil != null ? 'Until ${OfficeTime.date(_laterUntil!)}' : 'No calls until then',
                    on: _later,
                    onTap: () => _tick('later'),
                    child: ChipWrap(children: [
                      for (final e in const {'week': 'In a week', 'fortnight': 'In 2 weeks', 'month': 'In a month'}.entries)
                        ArkaChip(
                          label: e.value,
                          selected: _laterPick == e.key,
                          onTap: () => setState(() {
                            _laterPick = e.key;
                            final days = e.key == 'week' ? 7 : (e.key == 'fortnight' ? 14 : 30);
                            _laterUntil = DateTime(today.year, today.month, today.day + days);
                          }),
                        ),
                      ArkaChip(label: 'Pick a date', selected: _laterPick == 'picked', onTap: _pickLater),
                    ]),
                  ),
                  _Step(
                    title: 'Lost, with a reason',
                    subtitle: _lostText ?? 'From the list, or type it in',
                    on: _lost,
                    onTap: () => _tick('lost'),
                    danger: true,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      OneOf<String>(
                        options: {for (final r in LeadWords.lostReasons) r: r, '_typed': 'Type it in'},
                        value: _lostReason,
                        onChanged: (v) => setState(() => _lostReason = v),
                      ),
                      if (_lostReason == '_typed') ...[
                        const SizedBox(height: 10),
                        FormBox(controller: _lostTyped, hint: 'The reason', onChanged: (_) => setState(() {})),
                      ],
                    ]),
                  ),
                ]),
                if (!_again && !_quote && !_visit && !_help && !_later && !_lost && remaining.isNotEmpty)
                  Caption('Already planned: ${shortStep(remaining.first.title, lead.name)}, ${OfficeTime.dayAndTime(remaining.first.dueAt)}. '
                      'That is enough as the next step.'),
                const Caption('This sheet cannot close empty: every call ends with a next step, or with Later, Lost or Won.'),
              ],
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: _saveLabel, busy: _busy, onPressed: _save),
      ]),
    );
  }
}

/// One next step on the outcome sheet: a tick, its words, and its own picks once ticked.
class _Step extends StatelessWidget {
  const _Step({required this.title, required this.on, required this.onTap, this.subtitle, this.child, this.danger = false});

  final String title;
  final String? subtitle;
  final bool on;
  final VoidCallback? onTap;
  final Widget? child;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? ArkaColors.late : ArkaColors.tint;
    return Material(
      color: on ? const Color(0xFFF2F8F2) : ArkaColors.card,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(children: [
              Icon(on ? Icons.check_circle : Icons.radio_button_unchecked, size: 22, color: on ? color : ArkaColors.ink3),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title,
                      style: TextStyle(fontSize: 15, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: danger ? ArkaColors.late : ArkaColors.ink)),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                    ),
                ]),
              ),
            ]),
          ),
        ),
        if (on && child != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: child),
      ]),
    );
  }
}
