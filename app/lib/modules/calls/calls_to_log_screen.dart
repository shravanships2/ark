import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/clock.dart';
import '../../core/data/live.dart';
import '../../core/ui/arka_ui.dart';
import 'calls_models.dart';
import 'calls_repository.dart';
import 'calls_widgets.dart';

/// Calls to log (the CallNotice board): your conversations with leads that wait for what happened, newest
/// first (my_calls_to_log). Add opens the lead with that call's outcome sheet. Live: a call logged on any
/// phone or PC leaves the list.
class CallsToLogScreen extends ConsumerWidget {
  const CallsToLogScreen({super.key});

  static const String caption = 'Conversations with a lead\'s number that have no outcome yet. Unanswered and short calls '
      'only count as tries. Not logged by evening, the call still shows in the history, with no outcome.';

  Future<void> _refresh(WidgetRef ref) async {
    ref.read(liveHubProvider).resync();
    await Future<void>.delayed(const Duration(milliseconds: 450));
    try {
      await ref.read(callsToLogProvider.future);
    } catch (_) {
      // the page shows the error itself
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final calls = ref.watch(callsToLogProvider);
    void add(CallToLog c) => context.push(c.route);
    final wide = ArkaFrame.isWide(context);

    final Widget list = calls.when(
      loading: () => _one(wide, const ArkaCell(leading: ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.softGray), title: 'Looking at your calls', dense: true)),
      error: (e, _) => _one(
        wide,
        ArkaCell(
          leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
          title: 'The calls could not load',
          subtitle: CallsRepository.explain(e),
          dense: true,
        ),
      ),
      data: (list) {
        if (list.isEmpty) {
          return _one(
            wide,
            const ArkaCell(
              leading: ArkaTile(icon: ArkaIcons.check, color: ArkaTileColor.soft),
              title: 'No calls to log',
              subtitle: 'A conversation with a lead shows here until what happened is saved.',
            ),
          );
        }
        final rows = [
          for (final c in list)
            CallToLogRow(call: c, now: now, onAdd: () => add(c), padding: wide ? const EdgeInsets.symmetric(vertical: 11) : const EdgeInsets.symmetric(horizontal: 16, vertical: 12)),
        ];
        return wide ? ArkaWinCard(children: [ArkaRows(children: rows)]) : ArkaGroup(inset: ArkaInset.icon, children: rows);
      },
    );
    final count = calls.valueOrNull?.length;
    final countWords = count == null ? null : (count == 1 ? '1 call' : '$count calls');

    if (wide) {
      return ArkaWinPage(onRefresh: () => _refresh(ref), children: [
        const ArkaCrumb(first: 'My Day', firstPath: '/my-day', name: 'Calls to log'),
        ArkaTop(
          title: 'Calls to log',
          sub: count == null ? 'Your calls with leads waiting for what happened' : '${callsToLogWords(count)}, newest first',
          actions: [ArkaButton('Refresh', icon: ArkaIcons.refresh, kind: ArkaButtonKind.tint, small: true, onPressed: () => _refresh(ref))],
        ),
        list,
        Text(caption, style: ArkaType.tiny),
      ]);
    }
    return ArkaPage(
      onRefresh: () => _refresh(ref),
      navBar: const ArkaNavBar(title: 'Calls to log', back: 'My Day'),
      children: [
        ArkaLabel('Newest first', first: true, trailing: countWords == null ? null : Text(countWords, style: ArkaType.sub.copyWith(fontWeight: FontWeight.w500))),
        list,
        const ArkaCaption(caption),
      ],
    );
  }

  Widget _one(bool wide, Widget cell) => wide ? ArkaWinCard(children: [cell]) : ArkaGroup(children: [cell]);
}
