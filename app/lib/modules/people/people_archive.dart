import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/ui/arka_ui.dart';
import 'people_photo.dart';
import 'people_repository.dart';

/// "12 open leads and 30 open tasks", "1 open task", or null for none.
String? openWorkWords(int leads, int tasks) {
  String n(int count, String what) => count == 1 ? '1 open $what' : '$count open ${what}s';
  final parts = [if (leads > 0) n(leads, 'lead'), if (tasks > 0) n(tasks, 'task')];
  return parts.isEmpty ? null : parts.join(' and ');
}

/// The people to offer for a hand-over or a backup: the team without [person], those sharing a role with them
/// first, then by name.
List<Person> handOverChoices(Person person, List<Person> people) {
  final mine = person.roleIds.toSet();
  int shared(Person p) => p.roleIds.where(mine.contains).length;
  final list = teamOf(people, except: person.id);
  list.sort((a, b) {
    final s = shared(b).compareTo(shared(a));
    return s != 0 ? s : a.name.compareTo(b.name);
  });
  return list;
}

/// Archives a person (staff_archive): out of every list and picker, their name kept on the history, their open
/// leads and tasks handed to the person picked, the name typed to confirm. Pops with the words to show.
/// [typed] and [to] are the starting values (a screenshot).
class ArchiveSheet extends ConsumerStatefulWidget {
  const ArchiveSheet({super.key, required this.person, this.typed = '', this.to});

  final Person person;
  final String typed;
  final String? to;

  @override
  ConsumerState<ArchiveSheet> createState() => _ArchiveSheetState();
}

class _ArchiveSheetState extends ConsumerState<ArchiveSheet> {
  late final _name = TextEditingController(text: widget.typed);
  late String? _to = widget.to;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _matches => _name.text.trim().toLowerCase() == widget.person.name.trim().toLowerCase();

  Future<void> _go(List<Person> choices) async {
    final navigator = Navigator.of(context);
    final p = widget.person;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(peopleRepositoryProvider).archive(p.id, nameTyped: _name.text, toId: _to);
      final to = choices.where((c) => c.id == _to).map((c) => c.name).firstOrNull;
      navigator.pop(to == null ? '${p.name} archived.' : '${p.name} archived. The open leads and tasks went to $to.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = PeopleRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    final choices = handOverChoices(p, ref.watch(peopleProvider).valueOrNull ?? const <Person>[]);
    final work = ref.watch(openWorkProvider(p.id));
    final w = work.valueOrNull;
    final open = w == null ? null : openWorkWords(w.leads, w.tasks);
    final needsPick = open != null;
    final String workLine;
    if (w == null) {
      workLine = work.hasError ? 'Their open leads and tasks go to the person picked below.' : 'Counting their open leads and tasks.';
    } else {
      workLine = open == null ? '${p.name} has no open leads or tasks.' : '${p.name} has $open. They go to the person picked below.';
    }
    final canGo = _matches && (!needsPick || _to != null) && !_busy;
    const tick = Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Archive ${p.name}?',
        subtitle: 'Out of every list and picker. The name stays on the history, and they can be restored.',
        children: [
          ArkaNote(icon: needsPick ? ArkaIcons.handOver : ArkaIcons.info, kind: needsPick ? ArkaNoteKind.gold : ArkaNoteKind.plain, text: workLine),
          if (w == null || needsPick) ...[
            ArkaLabel('Who takes them', trailing: needsPick ? Text('Needed', style: ArkaType.label) : null),
            ArkaGroup(inset: ArkaInset.avatar, children: [
              for (final c in choices)
                ArkaCell(
                  leading: PersonAvatar(staffId: c.id, name: c.name),
                  title: c.name,
                  subtitle: c.roles.isEmpty ? 'No role yet' : c.roles.join(', '),
                  trailing: _to == c.id ? tick : null,
                  onTap: _busy ? null : () => setState(() => _to = _to == c.id ? null : c.id),
                ),
            ]),
          ],
          ArkaLabel('Type ${p.name} to confirm'),
          ArkaForm(children: [
            ArkaField(
              label: 'Name',
              child: ArkaFieldText(controller: _name, hint: p.name, textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() => _error = null)),
            ),
          ]),
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(_error!, style: ArkaType.subRed)),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            ArkaButton(_busy ? 'Archiving' : 'Archive ${p.name}', block: true, onPressed: canGo ? () => _go(choices) : null),
            ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}

/// Deletes a person who has no work at all (staff_delete), the name typed to confirm. Someone with history
/// cannot be deleted: the sheet says so and offers Archive instead. Pops with 'deleted' or 'archive'.
class DeleteSheet extends ConsumerStatefulWidget {
  const DeleteSheet({super.key, required this.person});

  final Person person;

  @override
  ConsumerState<DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends ConsumerState<DeleteSheet> {
  final _name = TextEditingController();
  bool _busy = false;
  bool _history = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _matches => _name.text.trim().toLowerCase() == widget.person.name.trim().toLowerCase();

  Future<void> _go() async {
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(peopleRepositoryProvider).delete(widget.person.id, nameTyped: _name.text);
      navigator.pop('deleted');
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.message == 'has_history') {
          _history = true;
        } else {
          _error = PeopleRepository.explain(e);
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = PeopleRepository.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ArkaSheet(
        title: 'Delete ${p.name}?',
        subtitle: 'Only for someone added by mistake, with no work at all. Anyone with work on record is archived instead.',
        children: [
          if (_history)
            ArkaNote(
              icon: ArkaIcons.info,
              kind: ArkaNoteKind.gold,
              strong: '${p.name} has work on record.',
              text: 'The name stays on the history, so archive instead: out of every list and picker, and restored any time.',
            )
          else ...[
            ArkaLabel('Type ${p.name} to confirm'),
            ArkaForm(children: [
              ArkaField(
                label: 'Name',
                child: ArkaFieldText(controller: _name, hint: p.name, textCapitalization: TextCapitalization.words, onChanged: (_) => setState(() => _error = null)),
              ),
            ]),
          ],
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(20, 12, 20, 0), child: Text(_error!, style: ArkaType.subRed)),
          ArkaActions(padding: const EdgeInsets.fromLTRB(16, 20, 16, 0), children: [
            if (_history)
              ArkaButton('Archive ${p.name} instead', block: true, onPressed: () => Navigator.pop(context, 'archive'))
            else
              ArkaButton(_busy ? 'Deleting' : 'Delete ${p.name}', kind: ArkaButtonKind.red, block: true, onPressed: _matches && !_busy ? _go : null),
            ArkaButton('Not now', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ],
      ),
    );
  }
}

/// Picks the backup for leave cover. Pops with the person's id, '' for no backup, or nothing when cancelled.
class BackupSheet extends StatelessWidget {
  const BackupSheet({super.key, required this.name, required this.current, required this.choices});

  /// The person being covered ("Aryan"), or "them" for someone new.
  final String name;
  final String? current;
  final List<Person> choices;

  @override
  Widget build(BuildContext context) {
    const tick = Icon(ArkaIcons.check, color: ArkaColors.tint, size: 20);
    return ArkaSheet(
      title: 'Backup for $name',
      subtitle: 'Takes the calls and WhatsApp follow-ups due that day when $name has not checked in an hour after the office opens.',
      children: [
        const ArkaGap(14),
        ArkaGroup(inset: ArkaInset.avatar, children: [
          ArkaCell(
            leading: const ArkaTile(icon: ArkaIcons.close, color: ArkaTileColor.softGray),
            title: 'No backup',
            subtitle: 'The calls wait for them',
            trailing: current == null ? tick : null,
            onTap: () => Navigator.pop(context, ''),
          ),
          for (final c in choices)
            ArkaCell(
              leading: PersonAvatar(staffId: c.id, name: c.name),
              title: c.name,
              subtitle: c.roles.isEmpty ? 'No role yet' : c.roles.join(', '),
              trailing: current == c.id ? tick : null,
              onTap: () => Navigator.pop(context, c.id),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
        ),
      ],
    );
  }
}
