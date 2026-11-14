import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/clock.dart';
import '../../core/data/offline.dart';
import '../../core/ui/arka_ui.dart';
import 'my_day_repository.dart';
import 'my_day_time.dart';

/// Field work without a network on My Day and Home (note 47): the line that says the day is this phone's
/// copy, and the mark of what waits on the phone to be sent, with its list.

/// "Saved on this phone, 10:42 am": when the copy shown was saved (office time).
String savedLine(DateTime at) => 'Saved on this phone, ${OfficeTime.clock(at)}';

/// "2 waiting to send".
String waitingWords(int n) => n == 1 ? '1 waiting to send' : '$n waiting to send';

/// What a waiting item is, in a few words: its own title, else its kind.
String waitingTitle(OutboxItem item) {
  final title = item.payload['title'];
  if (title is String && title.trim().isNotEmpty) return title.trim();
  return switch (item.kind) {
    taskDoneKind => 'A task done',
    'job_step_done' => 'A step done',
    _ => 'Saved on this phone',
  };
}

/// What kind of action a waiting item is.
String waitingKind(OutboxItem item) => switch (item.kind) {
      taskDoneKind => 'Task done',
      'job_step_done' => 'Step done',
      _ => 'Action',
    };

/// The gold note at the top of a day shown from the phone's copy: when it was saved, and that work done now
/// waits on the phone.
class SavedCopyNote extends StatelessWidget {
  const SavedCopyNote({super.key, required this.savedAt, this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final DateTime savedAt;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return ArkaNote(
      icon: ArkaIcons.offline,
      kind: ArkaNoteKind.gold,
      strong: '${savedLine(savedAt)}.',
      text: 'No network now. What you mark done waits on this phone and goes by itself when the network returns.',
      margin: margin,
    );
  }
}

/// The "2 waiting to send" cell: what was saved on this phone and not sent yet; a refusal says so in red.
/// A tap opens the list.
class WaitingCell extends ConsumerWidget {
  const WaitingCell({super.key, required this.items, this.wide = false});

  final List<OutboxItem> items;
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refused = items.where((i) => i.refused).length;
    final waiting = items.length - refused;
    final title = waiting > 0 ? waitingWords(waiting) : (refused == 1 ? '1 not sent' : '$refused not sent');
    final line = refused > 0
        ? (refused == 1 ? '1 was not taken: open to see why' : '$refused were not taken: open to see why')
        : 'Saved on this phone. They go by themselves when the network returns.';
    void open() => showWaitingSheet(context);
    final tile = ArkaTile(icon: LucideIcons.uploadCloud, color: refused > 0 ? ArkaTileColor.softRed : ArkaTileColor.softGold);
    if (wide) {
      return ArkaRow(
        leading: tile,
        title: title,
        subtitleWidget: Text(line, style: refused > 0 ? ArkaType.subRed : ArkaType.sub),
        trailing: const ArkaChevron(),
        onTap: open,
      );
    }
    return ArkaGroup(children: [
      ArkaCell(
        leading: tile,
        title: title,
        subtitle: line,
        subtitleStyle: refused > 0 ? ArkaType.subRed : null,
        dense: true,
        chevron: true,
        onTap: open,
      ),
    ]);
  }
}

/// The list of what waits on this phone: each item with when it was saved and how often it was tried; a
/// refused one with the reason and Remove (the person redoes it). Send now tries at once.
Future<void> showWaitingSheet(BuildContext context) {
  return showArkaSheet<void>(context, builder: (sheet) => const _WaitingSheet());
}

class _WaitingSheet extends ConsumerWidget {
  const _WaitingSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(outboxWaitingProvider);
    final now = ref.watch(clockProvider)();
    final box = ref.read(outboxProvider);
    final waiting = items.where((i) => !i.refused).length;
    return ArkaSheet(
      title: waiting > 0 ? waitingWords(waiting) : 'Nothing waiting',
      subtitle: 'Saved on this phone with no network; sent in order when it returns.',
      children: [
        const ArkaGap(14),
        if (items.isEmpty)
          const ArkaGroup(children: [
            ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.badgeCheck, color: ArkaTileColor.soft),
              title: 'Everything is sent',
              dense: true,
            ),
          ])
        else
          ArkaGroup(children: [
            for (final i in items)
              ArkaCell(
                leading: ArkaTile(
                  icon: i.refused ? ArkaIcons.problem : LucideIcons.uploadCloud,
                  color: i.refused ? ArkaTileColor.softRed : ArkaTileColor.softGold,
                ),
                title: waitingTitle(i),
                subtitle: i.refused
                    ? 'Not taken: ${MyDayRepository.explain(i.error!)}'
                    : [
                        waitingKind(i),
                        'saved ${OfficeTime.when(i.createdAt, now)}',
                        if (i.attempts > 0) i.attempts == 1 ? 'tried once' : 'tried ${i.attempts} times',
                      ].join(' · '),
                subtitleStyle: i.refused ? ArkaType.subRed : null,
                trailing: i.refused
                    ? ArkaButton('Remove', kind: ArkaButtonKind.tint, small: true, onPressed: () => box.dismiss(i.id))
                    : null,
              ),
          ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: ArkaActions(children: [
            if (waiting > 0) ArkaButton('Send now', icon: ArkaIcons.send, block: true, onPressed: () => box.flush()),
            ArkaButton('Close', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(context)),
          ]),
        ),
      ],
    );
  }
}
