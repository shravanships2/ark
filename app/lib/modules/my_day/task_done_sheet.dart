import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/offline.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/grouped.dart';
import 'my_day_models.dart';
import 'my_day_repository.dart';
import 'my_day_time.dart';
import 'my_day_widgets.dart';

/// How the Done sheet ended: saved in the database, or saved on this phone to send when the network returns.
enum DoneSaved { sent, onPhone }

/// Done, with what happened: the sheet that closes a task from My Day (task_done). Only for the tasks that
/// do not close through their own action (canMarkDone). With no network the Done waits on the phone
/// (the outbox, kind `task_done`) and goes by itself when the network returns (note 47).
Future<void> showDoneSheet(BuildContext context, DayTask task) async {
  // Taken before any wait: the list may change while the sheet is open.
  final container = ProviderScope.containerOf(context, listen: false);
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showModalBottomSheet<DoneSaved>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: ArkaColors.bg,
    builder: (sheet) => _DoneSheet(task: task),
  );
  if (saved == null) return;
  if (saved == DoneSaved.sent) container.invalidate(myDayProvider);
  messenger.showSnackBar(SnackBar(
    content: Text(saved == DoneSaved.sent ? 'Done: ${task.title}' : 'Saved on this phone: ${task.title}. It goes when the network returns.'),
  ));
}

/// Quick picks for the outcome, by kind. Typed words go with them.
List<String> donePicks(String kind) => switch (kind) {
      'quote' => const ['Not needed'],
      'visit' => const ['Visited', 'Not needed'],
      'document' => const ['Customer sent it again', 'Not needed'],
      'fix' => const ['Fixed', 'Not needed'],
      'cancel_paperwork' => const ['Closed on the portal', 'Closed at the DISCOM office'],
      'stock_return' => const ['Stock returned'],
      'cheque_bounced' => const ['Told the customer', 'New date set'],
      'message' => const ['Called the customer back', 'Answered on WhatsApp', 'Not needed'],
      _ => const ['Done'],
    };

class _DoneSheet extends ConsumerStatefulWidget {
  const _DoneSheet({required this.task});

  final DayTask task;

  @override
  ConsumerState<_DoneSheet> createState() => _DoneSheetState();
}

class _DoneSheetState extends ConsumerState<_DoneSheet> {
  final _words = TextEditingController();
  String? _pick;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  String get _outcome => [if (_pick != null) _pick!, if (_words.text.trim().isNotEmpty) _words.text.trim()].join('. ');

  Future<void> _save() async {
    final outcome = _outcome;
    if (outcome.isEmpty) {
      setState(() => _error = 'Pick or write what happened.');
      return;
    }
    final repo = ref.read(myDayRepositoryProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    final outbox = ref.read(outboxProvider);
    try {
      await repo.taskDone(widget.task.id, outcome);
      if (!mounted) return;
      Navigator.pop(context, DoneSaved.sent);
    } catch (e) {
      if (isOfflineError(e)) {
        // no network: the Done waits on the phone and goes by itself when the network returns
        await outbox.add(taskDoneKind, {'task_id': widget.task.id, 'outcome': outcome, 'title': widget.task.title});
        if (!mounted) return;
        Navigator.pop(context, DoneSaved.onPhone);
        return;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = MyDayRepository.explain(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final now = DateTime.now();
    final about = [
      if (t.name != null) t.name!,
      if (t.leadArea != null) t.leadArea!,
      'due ${OfficeTime.when(t.dueAt, now)}',
    ].join(' · ');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: myDayMaxWidth),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: ArkaColors.tint, borderRadius: BorderRadius.circular(5)),
                    child: Text(kindWord(t.kind).toUpperCase(),
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: Colors.white)),
                  ),
                  const SizedBox(height: 8),
                  Text(t.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: ArkaColors.ink)),
                  const SizedBox(height: 4),
                  Text(about, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ]),
              ),
              if (t.reason != null) Note(icon: Icons.info_outline, text: t.reason!),
              if (t.kind == 'quote')
                const Note(
                  icon: Icons.request_quote_outlined,
                  text: 'A quote task closes by itself when the quote is sent from the lead. Close it here only when no quote is needed.',
                  gold: true,
                ),
              const DayLabel('What happened'),
              ChipWrap(children: [
                for (final p in donePicks(t.kind))
                  PickChip(label: p, selected: _pick == p, onTap: () => setState(() => _pick = _pick == p ? null : p)),
              ]),
              const SizedBox(height: 10),
              NoteBox(controller: _words, hint: 'In your words', lines: 2, onChanged: (_) => setState(() {})),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                  child: Text(_error!, style: const TextStyle(fontSize: 13, color: ArkaColors.late, fontWeight: FontWeight.w600)),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: FilledButton(
                  onPressed: _busy ? null : _save,
                  child: Text(_busy ? 'Saving' : (_outcome.isEmpty ? 'Save as done' : 'Save: $_outcome'),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
