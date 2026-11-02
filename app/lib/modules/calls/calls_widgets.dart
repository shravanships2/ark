import 'package:flutter/material.dart';

import '../../core/ui/arka_ui.dart';
import 'calls_models.dart';

/// "2 calls to log": one row on My Day opening the list of conversations waiting for their outcome.
class CallsToLogCell extends StatelessWidget {
  const CallsToLogCell({super.key, required this.calls, required this.onTap});

  final List<CallToLog> calls;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ArkaCell(
      leading: const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.orange),
      title: callsToLogWords(calls.length),
      titleStyle: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600),
      subtitle: callsToLogLine(calls),
      chevron: true,
      onTap: onTap,
    );
  }
}

/// One conversation waiting for its outcome, as the CallNotice board draws it: "Ritu Agrawal · 6 min",
/// "11:40 am · you called", and Add.
class CallToLogRow extends StatelessWidget {
  const CallToLogRow({super.key, required this.call, required this.now, required this.onAdd, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 12)});

  final CallToLog call;
  final DateTime now;
  final VoidCallback onAdd;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      child: InkWell(
        onTap: onAdd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: padding,
            child: Row(children: [
              const ArkaTile(icon: ArkaIcons.call, color: ArkaTileColor.green),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(callTitle(call), style: ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600)),
                  Padding(padding: const EdgeInsets.only(top: 2), child: Text(callLine(call, now), style: ArkaType.sub)),
                ]),
              ),
              const SizedBox(width: 14),
              ArkaButton('Add', kind: ArkaButtonKind.tint, small: true, onPressed: onAdd),
            ]),
          ),
        ),
      ),
    );
  }
}
