import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/ui/arka_ui.dart' show ArkaTextArea;
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart' show MeetingWords;

/// Make a quote task: one per lead, for me or a named person (those who assign), due today by 7 pm unless
/// another time is set; an open quote task takes the new owner and time instead (task_add, kind quote).
/// Build 16 (solution, section 7): "The office" is a quote request to the quote desk in place of the old
/// office queue, with a note, the customer's budget, Urgent and who sends the finished quote; the database
/// sets its due time (quote_request_add).
class QuoteTaskSheet extends ConsumerStatefulWidget {
  const QuoteTaskSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<QuoteTaskSheet> createState() => _QuoteTaskSheetState();
}

class _QuoteTaskSheetState extends ConsumerState<QuoteTaskSheet> {
  /// 'me', 'office' (a quote request to the quote desk) or a staff id.
  String _who = 'me';
  bool _urgent = false;
  String _sendBy = 'asker';
  final _note = TextEditingController();
  final _budget = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    _budget.dispose();
    super.dispose();
  }
  String _when = 'today';
  DateTime? _at;
  bool _busy = false;
  String? _error;

  Future<void> _pick() async {
    final at = await pickDayAndTime(context, initial: _at);
    if (at == null || !mounted) return;
    setState(() {
      _when = 'picked';
      _at = at;
    });
  }

  DateTime? _dueWall(CrmSettings s) {
    final parts = s.quoteDueTime.split(':');
    final h = int.tryParse(parts[0]) ?? 19;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final today = OfficeTime.today();
    switch (_when) {
      case 'today':
        return null; // the database's own default: today by 7 pm (tomorrow when it has passed)
      case 'tomorrow':
        final d = OfficeTime.nextWorkingDay(today);
        return DateTime(d.year, d.month, d.day, h, m);
      default:
        return _at;
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    final settings = ref.read(crmSettingsProvider).valueOrNull ?? const CrmSettings();
    final due = _dueWall(settings);
    if (_who != 'office' && _when == 'picked' && (due == null || !OfficeTime.moment(due).isAfter(DateTime.now().toUtc()))) {
      setState(() => _error = 'Pick a time that has not passed.');
      return;
    }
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
      if (_who == 'office') {
        await repo.quoteRequestAdd(
          widget.page.lead.id,
          note: _note.text,
          budget: num.tryParse(_budget.text.replaceAll(RegExp(r'[^0-9.]'), '')),
          urgent: _urgent,
          sendBy: _sendBy,
        );
      } else {
        await repo.addQuoteTask(
          widget.page.lead.id,
          owner: _who == 'me' ? meId : _who,
          dueAt: due == null ? null : OfficeTime.moment(due),
        );
      }
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(_who == 'office' ? 'The quote request is on the quote desk.' : 'Quote task made.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rights = LeadRights(ref.watch(myRightsProvider).valueOrNull ?? const <String>{});
    final staff = ref.watch(leadStaffProvider).valueOrNull;
    final me = ref.watch(meProvider).valueOrNull;
    final open = firstOr(widget.page.tasks, (t) => t.kind == 'quote');
    final people = [
      for (final p in staff?.leadWorkers ?? const <StaffMember>[])
        if (p.id != me?.id) p,
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, 2),
                child: Text('Make a quote task', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(
                  '${widget.page.lead.name}, one quote per requirement line (${widget.page.activeLines.length} now)',
                  style: const TextStyle(fontSize: 13, color: ArkaColors.ink2),
                ),
              ),
              if (open != null && _who != 'office')
                Note(
                  icon: Icons.info_outline,
                  text: 'A quote task is already open, due ${OfficeTime.dayAndTime(open.dueAt)}. Saving gives it the owner and time picked here.',
                ),
              const SectionLabel('Who makes the quotes'),
              ChipWrap(children: [
                ArkaChip(label: 'Me', selected: _who == 'me', onTap: () => setState(() => _who = 'me')),
                ArkaChip(label: 'The office', selected: _who == 'office', onTap: () => setState(() => _who = 'office')),
                if (rights.canAssign)
                  for (final p in people) ArkaChip(label: p.name, selected: _who == p.id, onTap: () => setState(() => _who = p.id)),
              ]),
              if (_who == 'office') ...[
                const Caption('A quote request to the quote desk: whoever holds it makes the quote or gives it to someone who makes quotes.'),
                const SectionLabel('For the office'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    ArkaTextArea(hint: 'What the customer wants, anything special', controller: _note, lines: 2),
                    const SizedBox(height: 8),
                    ArkaTextArea(hint: 'The customer\'s budget, if he said (rupees)', controller: _budget, lines: 1),
                  ]),
                ),
                const SectionLabel('How soon'),
                ChipWrap(children: [
                  ArkaChip(label: 'As usual', selected: !_urgent, onTap: () => setState(() => _urgent = false)),
                  ArkaChip(label: 'Urgent', selected: _urgent, onTap: () => setState(() => _urgent = true)),
                ]),
                Caption(_urgent ? MeetingWords.requestUrgent : MeetingWords.requestDue),
                const SectionLabel('Who sends the finished quote'),
                ChipWrap(children: [
                  for (final e in MeetingWords.sendBy.entries)
                    ArkaChip(label: e.value, selected: _sendBy == e.key, onTap: () => setState(() => _sendBy = e.key)),
                ]),
              ] else ...[
                const SectionLabel('Quotes due'),
                ChipWrap(children: [
                  ArkaChip(label: 'Today by 7 pm', selected: _when == 'today', onTap: () => setState(() => _when = 'today')),
                  ArkaChip(label: 'Next working day by 7 pm', selected: _when == 'tomorrow', onTap: () => setState(() => _when = 'tomorrow')),
                  ArkaChip(label: 'Pick a day and time', selected: _when == 'picked', onTap: _pick),
                ]),
                if (_when == 'picked' && _at != null) ...[
                  const SizedBox(height: 10),
                  PickedField(icon: Icons.event_outlined, text: OfficeTime.dayAndTime(OfficeTime.moment(_at!)), onTap: _pick),
                ],
              ],
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: _who == 'office' ? 'Ask the office' : 'Make the quote task', busy: _busy, onPressed: _save),
      ]),
    );
  }
}
