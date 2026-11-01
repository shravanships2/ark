import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import '../attendance/attendance_repository.dart';
import 'lead_actions.dart';
import 'lead_widgets.dart';
import 'leads_models.dart';
import 'leads_repository.dart';
import 'leads_time.dart';
import 'leads_words.dart';

/// Add a note: anyone on the lead, at any time, in their own words. The picks are tags on the note (Not
/// answering, Price and Comparing count in the interest dots). A note is only a note and a next step;
/// asking Anjali for help is its own button on the lead page. Calls lead_add_note.
class NoteSheet extends ConsumerStatefulWidget {
  const NoteSheet({super.key, required this.page});

  final LeadPage page;

  @override
  ConsumerState<NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends ConsumerState<NoteSheet> {
  final _note = TextEditingController();
  final Set<String> _tags = {};
  DateTime? _next;
  String _pick = 'none';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Map<String, DateTime?> get _quick {
    final today = OfficeTime.today();
    final next = OfficeTime.nextWorkingDay(today);
    final nextLabel = OfficeTime.daysBetween(today, next) == 1 ? 'Tomorrow 11 am' : '${OfficeTime.date(next)} 11 am';
    return {
      nextLabel: DateTime(next.year, next.month, next.day, 11),
      'In 3 days': DateTime(today.year, today.month, today.day + 3, 11),
      'Next week': DateTime(today.year, today.month, today.day + 7, 11),
    };
  }

  Future<void> _pickTime() async {
    final at = await pickDayAndTime(context, initial: _next);
    if (at == null || !mounted) return;
    setState(() {
      _next = at;
      _pick = 'picked';
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final note = _note.text.trim();
    if (note.isEmpty && _tags.isEmpty) {
      setState(() => _error = 'Write what happened, or pick a tag.');
      return;
    }
    if (_next != null && !OfficeTime.moment(_next!).isAfter(DateTime.now().toUtc())) {
      setState(() => _error = 'That next step time has passed. Pick a later time.');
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
      await repo.addNote(widget.page.lead.id, note, tags: _tags.toList(), nextAt: _next == null ? null : OfficeTime.moment(_next!));
      refreshAfterAction(container, widget.page.lead.id);
      navigator.pop(true);
      messenger.showSnackBar(SnackBar(content: Text(_next == null ? 'Note saved.' : 'Note saved, next step ${OfficeTime.dayAndTime(OfficeTime.moment(_next!))}.')));
    } catch (e) {
      if (mounted) setState(() => _error = LeadsRepository.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider).valueOrNull;
    final quick = _quick;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Flexible(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Row(children: [
                  const Expanded(child: Text('Add a note', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
                  Text('${me?.name ?? ''}, ${OfficeTime.dayAndTime(DateTime.now())}', style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(widget.page.lead.name, style: const TextStyle(fontSize: 14, color: ArkaColors.ink2)),
              ),
              FormBox(controller: _note, hint: 'What happened, in your own words', lines: 4, autofocus: true),
              SomeOf(
                options: {for (final t in LeadWords.noteTags) t: LeadWords.tags[t]!},
                values: _tags,
                onChanged: (v) => setState(() => _tags
                  ..clear()
                  ..addAll(v)),
              ),
              const Caption('The picks are tags on the note: Not answering, Price and Comparing count in the interest dots; the rest only save typing.'),
              const SectionLabel('Next step'),
              ChipWrap(children: [
                for (final e in quick.entries)
                  ArkaChip(
                    label: e.key,
                    selected: _pick == e.key,
                    onTap: () => setState(() {
                      _pick = e.key;
                      _next = e.value;
                    }),
                  ),
                ArkaChip(label: 'Pick a day and time', selected: _pick == 'picked', onTap: _pickTime),
                ArkaChip(
                  label: 'No next step',
                  selected: _pick == 'none',
                  onTap: () => setState(() {
                    _pick = 'none';
                    _next = null;
                  }),
                ),
              ]),
              if (_next != null) ...[
                const SizedBox(height: 10),
                PickedField(icon: Icons.event_outlined, text: OfficeTime.dayAndTime(OfficeTime.moment(_next!)), onTap: _pickTime),
              ],
              const Caption("A note is a note and a next step. To get Anjali's help, use Ask Anjali to help on the lead page."),
              if (_error != null) Note(icon: Icons.info_outline, text: _error!, gold: true),
              const SizedBox(height: 8),
            ]),
          ),
        ),
        ActionBar(
          label: _next == null ? 'Save' : 'Save, next step ${OfficeTime.dayAndTime(OfficeTime.moment(_next!))}',
          busy: _busy,
          onPressed: _save,
        ),
      ]),
    );
  }
}
