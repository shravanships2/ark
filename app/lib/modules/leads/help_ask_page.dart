import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../../core/widgets/marks.dart';
import '../attendance/attendance_repository.dart';
import 'lead_actions.dart';
import 'lead_rating.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Ask Anjali to help: what happened, in his words, and what he wants her to do. The lead stays his; his
/// calls on it pause while she tries. One open request per lead. Calls help_ask (p_to defaults to the
/// lead's telecaller; anyone can be asked). Returns true once sent.
class HelpAskPage extends ConsumerStatefulWidget {
  const HelpAskPage({super.key, required this.page, this.message});

  final LeadPage page;

  /// What was said on the call, when it comes from the outcome sheet.
  final String? message;

  @override
  ConsumerState<HelpAskPage> createState() => _HelpAskPageState();
}

class _HelpAskPageState extends ConsumerState<HelpAskPage> {
  late final _message = TextEditingController(text: widget.message ?? '');
  final Set<String> _asks = {'try_office_number'};
  String? _to;
  bool _busy = false;
  String? _error;

  static const _noAnswer = ['no_answer', 'busy', 'switched_off'];

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send(String? to) async {
    if (_busy) return;
    final message = _message.text.trim();
    if (message.isEmpty) {
      setState(() => _error = 'Write what happened, so she knows where things stand.');
      return;
    }
    if (to == null) {
      setState(() => _error = 'Pick who to ask.');
      return;
    }
    final repo = ref.read(leadsRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await repo.askHelp(widget.page.lead.id, message, asks: _asks.toList(), to: to);
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Help request sent. The lead stays yours.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.page.lead;
    final staff = ref.watch(leadStaffProvider).valueOrNull ?? StaffDirectory(const []);
    final meId = ref.watch(meProvider).valueOrNull?.id;
    final calls = widget.page.calls;
    final recent = calls.take(5).toList();

    // How long the customer has not answered: the calls since the last one that was answered.
    var tries = 0;
    for (final c in calls) {
      if (!_noAnswer.contains(c.result)) break;
      tries++;
    }
    final since = tries > 0 ? calls[tries - 1].at : null;

    final choices = [
      for (final p in staff.leadWorkers)
        if (p.id != meId) p,
    ];
    bool offered(String? id) => id != null && choices.any((p) => p.id == id);
    // The telecaller by default (Anjali), as help_ask does; anyone else who works leads can be asked.
    final to = offered(_to)
        ? _to
        : offered(lead.telecallerId)
            ? lead.telecallerId
            : (choices.isEmpty ? (lead.telecallerId != meId ? lead.telecallerId : null) : choices.first.id);
    final toName = to == null ? 'them' : staff.nameOf(to, nobody: lead.telecallerName ?? 'Anjali');
    final stage = lead.stageLabel ?? LeadWords.of(LeadWords.stages, lead.stage);

    return Scaffold(
      appBar: AppBar(title: Text('Ask $toName to help')),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        FormWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Row(children: [
                Flexible(child: Text(lead.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5))),
                const SizedBox(width: 10),
                if (lead.hasRating)
                  LeadScoreMark(hasRating: true, rating: lead.rating, dots: lead.dots, emptyWords: 'No talk yet')
                else
                  Dots(lead.dots, size: 8),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
              child: Text(
                [if ((lead.area ?? '').isNotEmpty) lead.area!, stage, lead.ownerId == meId ? 'yours' : 'with ${lead.ownerName ?? staff.nameOf(lead.ownerId)}'].join(' · '),
                style: const TextStyle(fontSize: 14, color: ArkaColors.ink2),
              ),
            ),
            LeadCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      since != null ? 'No answer since ${OfficeTime.dayLabel(since)}' : (recent.isEmpty ? 'No calls yet' : 'Calls so far'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (tries > 0) Pill('$tries ${tries == 1 ? 'try' : 'tries'}', fg: ArkaColors.late, bg: ArkaColors.lateBg),
                ]),
                for (final c in recent)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep))),
                    margin: const EdgeInsets.only(top: 6),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(
                        width: 104,
                        child: Text(OfficeTime.when(c.at), style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                      ),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(LeadWords.of(LeadWords.callResults, c.result), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                          if ((c.note ?? '').isNotEmpty) SubLine('"${c.note}"', italic: true),
                          SubLine('${staff.nameOf(c.byStaff, nobody: 'Someone')}${c.verified == false ? ', not verified' : ''}', color: ArkaColors.ink3),
                        ]),
                      ),
                    ]),
                  ),
              ]),
            ),
            const SectionLabel('What happened, in your words'),
            FormBox(controller: _message, hint: 'On Tuesday he liked the quote; not answering since Wednesday', lines: 3, autofocus: widget.message == null),
            SectionLabel('What should $toName do?'),
            SomeOf(
              options: LeadWords.helpAsks,
              values: _asks,
              onChanged: (v) => setState(() => _asks
                ..clear()
                ..addAll(v)),
            ),
            if (choices.isNotEmpty) ...[
              const SectionLabel('Who'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownButtonFormField<String>(
                  value: to,
                  isExpanded: true,
                  items: [
                    for (final p in choices)
                      DropdownMenuItem(value: p.id, child: Text(p.id == lead.telecallerId ? '${p.name}, the telecaller' : p.name)),
                  ],
                  onChanged: (v) => setState(() => _to = v),
                ),
              ),
            ],
            const SectionLabel('While she tries'),
            const Group(children: [
              Cell(
                icon: Icons.lock_outline,
                title: 'The lead stays yours',
                subtitle: 'It moves only if she reaches them and takes it, with the reason, or if they cannot be reached for 3 days',
              ),
              Cell(
                icon: Icons.pause_circle_outline,
                title: 'Your calls on this lead pause',
                subtitle: 'My Day shows she is trying, so the customer is not called by two people the same day',
              ),
              Cell(
                icon: Icons.notifications_none,
                title: 'You get a push with her note',
                subtitle: 'When she reaches them, or when she closes it',
              ),
            ]),
            if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
          ]),
        ),
      ]),
      bottomNavigationBar: ActionBar(label: 'Send to $toName', busy: _busy, onPressed: () => _send(to)),
    );
  }
}
