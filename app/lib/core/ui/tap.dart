import 'package:flutter/material.dart';

/// A tap on something that is not a button or a cell: a chip, a tab, a link in words, a photo, a step. Buttons and
/// cells show the hand pointer on Windows by themselves; a bare tap does not, so the pointer stayed an arrow on these
/// (request R73, note 104). ArkaTap is the bare tap with the hand pointer whenever it can be tapped.
class ArkaTap extends StatelessWidget {
  const ArkaTap({super.key, required this.child, this.onTap, this.onLongPress, this.behavior});

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final HitTestBehavior? behavior;

  @override
  Widget build(BuildContext context) {
    final tap = GestureDetector(behavior: behavior, onTap: onTap, onLongPress: onLongPress, child: child);
    return onTap == null && onLongPress == null ? tap : MouseRegion(cursor: SystemMouseCursors.click, child: tap);
  }
}
