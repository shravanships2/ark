import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import '../people/people_repository.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';

/// Make a quote task: one per lead, for me, a named person (those who assign) or the office queue, due
/// today by 7 pm unless another time is set. An open quote task takes the new owner and time instead.
/// Calls task_add with kind quote. Quote Maker itself arrives in sprint 3f.
class QuoteTaskSheet extends ConsumerStatefulWidget {
  const QuoteTaskSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<QuoteTaskSheet> createState() => _QuoteTaskSheetState();
}

class _QuoteTaskSheetState extends ConsumerState<QuoteTaskSheet> {
  /// 'me', 'queue' or a staff id.
  String _who = 'me';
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
    if (_when == 'picked' && (due == null || !OfficeTime.moment(due).isAfter(DateTime.now().toUtc()))) {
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
      await repo.addQuoteTask(
        widget.page.lead.id,
        owner: _who == 'queue' ? null : (_who == 'me' ? meId : _who),
        queue: _who == 'queue',
        dueAt: due == null ? null : OfficeTime.moment(due),
      );
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(const SnackBar(content: Text('Quote task made.')));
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
              if (open != null)
                Note(
                  icon: Icons.info_outline,
                  text: 'A quote task is already open, due ${OfficeTime.dayAndTime(open.dueAt)}. Saving gives it the owner and time picked here.',
                ),
              const SectionLabel('Who makes the quotes'),
              ChipWrap(children: [
                ArkaChip(label: 'Me', selected: _who == 'me', onTap: () => setState(() => _who = 'me')),
                ArkaChip(label: 'Office queue', selected: _who == 'queue', onTap: () => setState(() => _who = 'queue')),
                if (rights.canAssign)
                  for (final p in people) ArkaChip(label: p.name, selected: _who == p.id, onTap: () => setState(() => _who = p.id)),
              ]),
              const Caption('Office queue: anyone in the office takes it. Quote Maker opens it once that module arrives.'),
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
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(label: 'Make the quote task', busy: _busy, onPressed: _save),
      ]),
    );
  }
}
