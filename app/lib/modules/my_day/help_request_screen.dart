import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_time.dart';
import 'my_day_widgets.dart';

/// A help request (Ask Anjali to help), for the person asked: what the owner asked, the calls so far, and
/// how it ended, with the next step (help_close). The lead stays with the owner unless she keeps it or gives
/// it to another executive.
class HelpRequestScreen extends ConsumerWidget {
  const HelpRequestScreen({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> refresh() async {
      ref.invalidate(helpRequestProvider(requestId));
      try {
        await ref.read(helpRequestProvider(requestId).future);
      } catch (_) {
        // the screen shows the error itself
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Help request'),
        actions: [IconButton(tooltip: 'Refresh', icon: const Icon(Icons.refresh), onPressed: refresh)],
      ),
      body: RefreshIndicator(
        onRefresh: refresh,
        child: ref.watch(helpRequestProvider(requestId)).when(
              loading: () => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [ListMessage(icon: Icons.support_agent, text: 'Opening the help request')],
              ),
              error: (e, _) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [Note(icon: Icons.wifi_off_rounded, text: MyDayRepository.explain(e), gold: true)],
              ),
              data: (v) => _HelpBody(view: v),
            ),
      ),
    );
  }
}

/// How the helper's try ended, as the spec lists it.
enum _Pick { back, office, laterOrLost, notYet, notReachable, done }

class _HelpBody extends ConsumerStatefulWidget {
  const _HelpBody({required this.view});

  final HelpView view;

  @override
  ConsumerState<_HelpBody> createState() => _HelpBodyState();
}

class _HelpBodyState extends ConsumerState<_HelpBody> {
  final _note = TextEditingController();
  _Pick? _pick;
  bool _keep = true;
  String? _to;
  bool _later = true;
  DateTime? _until;
  DateTime? _next;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _choose(_Pick p) => setState(() {
        _pick = p;
        _error = null;
      });

  Future<void> _pickNext() async {
    final picked = await pickOfficeDateTime(context,
        initial: _next ?? OfficeTime.daysLater(DateTime.now(), 1, 11, 0), help: 'The next call, which day');
    if (picked != null && mounted) setState(() => _next = picked);
  }

  Future<void> _pickUntil() async {
    final picked = await pickOfficeDate(context,
        initial: _until ?? OfficeTime.dayOf(DateTime.now()).add(const Duration(days: 7)), help: 'Call again on');
    if (picked != null && mounted) setState(() => _until = picked);
  }

  Future<void> _save(String ownerName) async {
    final r = widget.view.request;
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final pick = _pick;
    String outcome;
    String done;
    if (pick == _Pick.back) {
      if (note == null || _next == null) {
        setState(() => _error = "Write what the customer said and pick $ownerName's next call.");
        return;
      }
      outcome = 'back_to_owner';
      done = 'back to $ownerName, call ${OfficeTime.when(_next!, DateTime.now())}';
    } else if (pick == _Pick.office) {
      if (!_keep && _to == null) {
        setState(() => _error = 'Pick who takes the lead.');
        return;
      }
      outcome = _keep ? 'taken' : 'reassigned';
      done = _keep ? 'the lead is yours now' : 'the lead is given to ${widget.view.names[_to] ?? 'them'}';
    } else if (pick == _Pick.laterOrLost) {
      if (_later && _until == null) {
        setState(() => _error = 'Pick the day to call again.');
        return;
      }
      outcome = _later ? 'later' : 'lost';
      done = _later ? 'Later until ${OfficeTime.date(OfficeTime.at(_until!, 12, 0))}' : 'Lost';
    } else if (pick == _Pick.notReachable) {
      outcome = 'not_reachable';
      done = 'Not reachable, Later for 30 days';
    } else if (pick == _Pick.done) {
      outcome = 'done';
      done = 'Done';
    } else {
      return;
    }
    final repo = ref.read(myDayRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.closeHelp(
        r.id,
        outcome: outcome,
        note: note,
        nextAt: pick == _Pick.back ? _next : null,
        to: pick == _Pick.office && !_keep ? _to : null,
        until: pick == _Pick.laterOrLost && _later ? _until : null,
      );
      container.invalidate(helpRequestProvider(r.id));
      container.invalidate(myDayProvider);
      messenger.showSnackBar(SnackBar(content: Text('Saved: $done.')));
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/my-day');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = MyDayRepository.explain(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final r = v.request;
    final lead = v.lead;
    final now = DateTime.now();
    final from = v.names[r.fromStaff] ?? 'The owner';
    final ownerId = lead?.ownerId;
    final owner = ownerId == null ? from : (v.names[ownerId] ?? from);
    final helper = v.names[r.toStaff] ?? 'the helper';
    final me = ref.watch(meProvider).valueOrNull;
    final rights = ref.watch(myRightsProvider).valueOrNull ?? const <String>{};
    final canAnswer = r.isOpen && (me?.id == r.toStaff || rights.contains('leads.assign'));
    final phone = lead == null || lead.phones.isEmpty ? null : lead.phones.first;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: wideListPadding(context, bottom: 40),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(children: [
            Initials(from, size: 48),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(lead?.name ?? 'Help request',
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: ArkaColors.ink)),
                  ),
                  if (lead?.dots != null) ...[const SizedBox(width: 10), Dots(lead!.dots!)],
                ]),
                const SizedBox(height: 2),
                Text('From $from, ${OfficeTime.when(r.createdAt, now)} · the lead stays with $owner',
                    style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
              ]),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('What $from asked', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
            if (r.asks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final a in r.asks) Pill(askWords[a] ?? humanize(a), fg: ArkaColors.out, bg: ArkaColors.outBg),
                ]),
              ),
            if (r.message.isNotEmpty) Quote(r.message),
            if (lead != null && (lead.area != null || lead.payWay != null))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text.rich(
                  TextSpan(children: [
                    if (lead.area != null) TextSpan(text: lead.area),
                    if (lead.area != null && lead.payWay != null) const TextSpan(text: '  ·  '),
                    ...leadMarks(payWay: lead.payWay),
                  ]),
                  style: const TextStyle(fontSize: 13, color: ArkaColors.ink2),
                ),
              ),
          ]),
        ),
        if (v.calls.isNotEmpty) ...[
          DayLabel('Calls so far', count: v.calls.length),
          Group(children: [
            for (final c in v.calls)
              Cell(
                icon: Icons.call_outlined,
                tile: c.result == 'talked' ? ArkaColors.okBg : ArkaColors.waitBg,
                iconColor: c.result == 'talked' ? ArkaColors.ok : ArkaColors.wait,
                title: '${OfficeTime.whenCapital(c.at, now)}: ${callResultWords[c.result] ?? 'Call'}',
                subtitle: _callLine(c, v.names),
              ),
          ]),
        ],
        if (lead != null) ...[
          const SizedBox(height: 16),
          Group(children: [
            if (phone != null)
              Cell(
                icon: Icons.phone_outlined,
                title: _phoneText(phone),
                subtitle: 'Copy it to call from the office number',
                trailing: const Icon(Icons.content_copy, size: 18, color: ArkaColors.tint),
                onTap: () => _copy(phone),
              ),
            Cell(
              icon: Icons.person_outline,
              title: 'Open the lead',
              subtitle: 'The calls, the notes and the outcome sheet',
              trailing: const Icon(Icons.chevron_right, color: Color(0xFFC7C7CC)),
              onTap: () => context.push('/leads/${lead.id}'),
            ),
          ]),
        ],
        if (!r.isOpen)
          _Closed(request: r, names: v.names, now: now)
        else if (!canAnswer)
          Note(icon: Icons.info_outline, text: 'Only $helper answers this request.')
        else
          ..._answer(lead, owner, now),
      ],
    );
  }

  List<Widget> _answer(SiteLead? lead, String owner, DateTime now) {
    final options = lead == null
        ? [(_Pick.done, 'Done', 'What was asked is done')]
        : [
            (_Pick.back, 'Reached, back to $owner', 'You set the next call; $owner gets it with your note'),
            (_Pick.office, 'Reached, wants the office or someone else', 'You keep the lead or give it to another executive'),
            (_Pick.laterOrLost, 'Reached, decides later or not interested', 'Later until a date, or Lost with the reason'),
            (_Pick.notYet, 'Not reached yet', 'Try again: at most 2 tries a day, at different times, for up to 3 days'),
            (_Pick.notReachable, 'Not reached after 3 days', 'Not reachable: Later with a call-back in 30 days, yours to nurture'),
          ];
    final pick = _pick;
    final next = _next;
    final until = _until;
    return [
      const DayLabel('What happened'),
      Group(children: [
        for (final (value, title, line) in options)
          _Option(title: title, subtitle: line, selected: pick == value, onTap: () => _choose(value)),
      ]),
      if (pick == _Pick.back) ...[
        const DayLabel('What the customer said'),
        NoteBox(controller: _note, hint: 'In his words: still interested, takes the call at 5 pm', lines: 3),
        DayLabel("$owner's next step"),
        WhenField(
          text: next == null ? 'Pick the day and time of the call' : '${OfficeTime.whenCapital(next, now)}, a call',
          onTap: _pickNext,
        ),
        const SizedBox(height: 10),
        ChipWrap(children: [
          for (final (label, days) in const [('Tomorrow 11:00 am', 1), ('In 3 days', 3), ('Next week', 7)])
            PickChip(
              label: label,
              selected: next != null && next == OfficeTime.daysLater(now, days, 11, 0),
              onTap: () => setState(() => _next = OfficeTime.daysLater(now, days, 11, 0)),
            ),
        ]),
      ],
      if (pick == _Pick.office) ...[
        const SizedBox(height: 12),
        ChipWrap(children: [
          PickChip(label: 'I keep it', selected: _keep, onTap: () => setState(() => _keep = true)),
          PickChip(label: 'Give it to another executive', selected: !_keep, onTap: () => setState(() => _keep = false)),
        ]),
        if (!_keep) ...[
          const DayLabel('Who takes it'),
          ref.watch(executivesProvider).when(
                loading: () => const Caption('Looking for the executives'),
                error: (e, _) => Caption(MyDayRepository.explain(e)),
                data: (people) => ChipWrap(children: [
                  for (final p in people)
                    if (p.id != lead?.ownerId)
                      PickChip(label: p.name, selected: _to == p.id, onTap: () => setState(() => _to = p.id)),
                ]),
              ),
        ],
        const DayLabel('The reason'),
        NoteBox(controller: _note, hint: 'He wants the office to handle it', lines: 2),
      ],
      if (pick == _Pick.laterOrLost) ...[
        const SizedBox(height: 12),
        ChipWrap(children: [
          PickChip(label: 'Decides later', selected: _later, onTap: () => setState(() => _later = true)),
          PickChip(label: 'Not interested', selected: !_later, onTap: () => setState(() => _later = false)),
        ]),
        if (_later) ...[
          const DayLabel('Call again on'),
          WhenField(
            text: until == null ? 'Pick the day' : OfficeTime.date(OfficeTime.at(until, 12, 0)),
            icon: Icons.event_repeat_outlined,
            onTap: _pickUntil,
          ),
          const SizedBox(height: 10),
          ChipWrap(children: [
            for (final (label, days) in const [('In 1 week', 7), ('In 2 weeks', 14), ('In 1 month', 30)])
              PickChip(
                label: label,
                selected: until != null && until == OfficeTime.dayOf(now).add(Duration(days: days)),
                onTap: () => setState(() => _until = OfficeTime.dayOf(now).add(Duration(days: days))),
              ),
          ]),
        ],
        DayLabel(_later ? 'What he said' : 'Why, in his words'),
        NoteBox(controller: _note, hint: _later ? 'After Diwali, the family will decide' : 'Went with another installer', lines: 2),
      ],
      if (pick == _Pick.notYet) ...[
        const Note(
          icon: Icons.info_outline,
          text: 'Log your call on the lead page with what happened. The request stays open on your My Day until '
              'you reach the customer or close it as Not reachable.',
        ),
        if (lead != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: FilledButton(onPressed: () => context.push('/leads/${lead.id}'), child: const Text('Open the lead')),
          ),
      ],
      if (pick == _Pick.notReachable || pick == _Pick.done) ...[
        const DayLabel('Note'),
        NoteBox(controller: _note, hint: pick == _Pick.done ? 'What you did' : 'Tried 6 times over 3 days', lines: 2),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Text(_error!, style: const TextStyle(fontSize: 13, color: ArkaColors.late, fontWeight: FontWeight.w600)),
        ),
      if (pick != null && pick != _Pick.notYet)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: FilledButton(
            onPressed: _busy ? null : () => _save(owner),
            child: Text(_busy ? 'Saving' : _saveLabel(pick, owner, now), maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      if (pick == _Pick.back) Caption('$owner gets a push with your note, and the call on My Day.'),
    ];
  }

  String _saveLabel(_Pick pick, String owner, DateTime now) {
    final next = _next;
    final until = _until;
    return switch (pick) {
      _Pick.back => next == null ? 'Save, back to $owner' : 'Save, back to $owner, call ${OfficeTime.when(next, now)}',
      _Pick.office => _keep ? 'Save, I keep the lead' : 'Save, give the lead',
      _Pick.laterOrLost => _later
          ? (until == null ? 'Save, Later' : 'Save, Later until ${OfficeTime.date(OfficeTime.at(until, 12, 0))}')
          : 'Save, Lost',
      _Pick.notReachable => 'Save, Not reachable',
      _Pick.done => 'Save, done',
      _Pick.notYet => 'Open the lead',
    };
  }

  Future<void> _copy(String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: phone));
    messenger.showSnackBar(SnackBar(content: Text('Copied ${_phoneText(phone)}.')));
  }
}

/// Who made the call and what they wrote, or null when neither is known.
String? _callLine(CallLine c, Map<String, String> names) {
  final parts = [if (c.byStaff != null && names[c.byStaff] != null) names[c.byStaff]!, if (c.note != null) c.note!];
  return parts.isEmpty ? null : parts.join(', ');
}

/// 9837010006 as "98370 10006".
String _phoneText(String p) => p.length == 10 ? '${p.substring(0, 5)} ${p.substring(5)}' : p;

/// One choice in a list, with a round check on the left.
class _Option extends StatelessWidget {
  const _Option({required this.title, required this.subtitle, required this.selected, required this.onTap});

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? ArkaColors.tint : Colors.white,
                border: Border.all(color: selected ? ArkaColors.tint : const Color(0xFFC7C7CC), width: 1.8),
              ),
              child: selected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A request that is closed: how and when.
class _Closed extends StatelessWidget {
  const _Closed({required this.request, required this.names, required this.now});

  final HelpAsk request;
  final Map<String, String> names;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final by = r.closedBy == null ? null : names[r.closedBy];
    final when = r.closedAt == null ? '' : ' ${OfficeTime.when(r.closedAt!, now)}';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const DayLabel('How it ended'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(helpOutcomeWords[r.outcome] ?? 'Closed',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text('Closed$when${by == null ? '' : ' by $by'}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
          ),
          if (r.outcomeNote != null) Quote(r.outcomeNote!),
        ]),
      ),
    ]);
  }
}
