import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'type.dart';

/// .sheet: what a bottom sheet holds: the grab handle, a centred title and line, then groups and
/// buttons (16 px from the edge, as on a page). Build it as showArkaSheet's content.
class ArkaSheet extends StatelessWidget {
  const ArkaSheet({super.key, this.title, this.subtitle, required this.children, this.scrollable = true});

  final String? title;
  final String? subtitle;
  final List<Widget> children;

  /// Scrolls when taller than the screen (forms); off for a short list of choices.
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final column = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Center(
        child: Container(
          width: 36,
          height: 5,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: ArkaColors.grab, borderRadius: BorderRadius.circular(3)),
        ),
      ),
      if (title != null) Text(title!, style: ArkaType.sheetTitle, textAlign: TextAlign.center),
      if (subtitle != null) Text(subtitle!, style: ArkaType.sub, textAlign: TextAlign.center),
      ...children,
      SizedBox(height: 30 + bottom),
    ]);
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: scrollable ? SingleChildScrollView(child: column) : column,
    );
  }
}

/// Opens an ArkaSheet from the bottom on the gray ground, round at the top, as tall as it needs,
/// over a dark scrim. Returns what the sheet pops with.
Future<T?> showArkaSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: ArkaColors.bg,
    barrierColor: ArkaColors.scrim,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(ArkaRadius.sheet))),
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: builder,
  );
}
