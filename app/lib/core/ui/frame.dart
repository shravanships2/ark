import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'icons.dart';
import 'picture.dart';
import 'tap.dart';
import 'type.dart';

/// Which frame a screen is in: the phone (tab bar, 390 wide boards) or Windows (sidebar, 1366 wide
/// boards). The shell sets it; without a shell (a test, a sheet) the window's width decides, with the
/// same 900 px breakpoint the shell uses.
class ArkaFrame extends InheritedWidget {
  const ArkaFrame({super.key, required this.wide, required super.child});

  final bool wide;

  static const double breakpoint = 900;

  static bool isWide(BuildContext context) {
    final frame = context.dependOnInheritedWidgetOfExactType<ArkaFrame>();
    if (frame != null) return frame.wide;
    return MediaQuery.sizeOf(context).width >= breakpoint;
  }

  @override
  bool updateShouldNotify(ArkaFrame old) => old.wide != wide;
}

/// A phone page: the light gray ground, the status bar's room at the top (the OS draws the bar), a
/// scrolling list of the design's pieces (ArkaLargeTitle, ArkaGroup, ArkaCard, ...) and room at the
/// bottom for the tab bar, which the content scrolls under. With [onRefresh] it pulls to refresh.
/// [navBar] puts an ArkaNavBar at the top instead of a large title in the list.
class ArkaPage extends StatelessWidget {
  const ArkaPage({
    super.key,
    required this.children,
    this.navBar,
    this.onRefresh,
    this.bottom = 24,
    this.controller,
    this.backgroundColor = ArkaColors.bg,
  }) : body = null;

  /// A page whose body is not a list (the map of Last seen, Build 20): [body] fills the room under the bar and
  /// does not scroll as a whole.
  const ArkaPage.fill({super.key, required Widget this.body, this.navBar, this.backgroundColor = ArkaColors.bg})
      : children = const [],
        onRefresh = null,
        bottom = 0,
        controller = null;

  final List<Widget> children;
  final Widget? body;
  final ArkaNavBar? navBar;
  final Future<void> Function()? onRefresh;

  /// Room under the last piece, added to whatever the tab bar and the home indicator take.
  final double bottom;
  final ScrollController? controller;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: navBar,
      body: SafeArea(
        top: navBar == null,
        bottom: false,
        child: body ?? Builder(builder: (context) {
          final list = ListView(
            controller: controller,
            physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + bottom),
            children: children,
          );
          if (onRefresh == null) return list;
          return RefreshIndicator(onRefresh: onRefresh!, color: ArkaColors.tint, child: list);
        }),
      ),
    );
  }
}

/// .lt: the eyebrow and the large title at the top of a tab, with something on the right (the
/// person's avatar on Home). Padding 6 20 14; the title is 32/38 bold.
class ArkaLargeTitle extends StatelessWidget {
  const ArkaLargeTitle({super.key, required this.title, this.eyebrow, this.trailing, this.sub});

  final String title;
  final String? eyebrow;
  final Widget? trailing;

  /// A quiet line under the title ("31 open, 5 due now"), as the new boards draw it.
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (eyebrow != null) ArkaEyebrow(eyebrow!),
            Text(title, style: ArkaType.largeTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub!, style: ArkaType.sub, maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ]),
    );
  }
}

/// .ey: a small uppercase line, 13/18 600 ink2 (pass [color] for the green one on a card).
class ArkaEyebrow extends StatelessWidget {
  const ArkaEyebrow(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Text(text.toUpperCase(), style: color == null ? ArkaType.eyebrow : ArkaType.eyebrow.copyWith(color: color));
  }
}

/// .nb: the bar at the top of a pushed page: Back with the previous page's name, the title in the
/// middle, actions on the right. 48 high under the status bar. Use it as ArkaPage's [navBar].
class ArkaNavBar extends StatelessWidget implements PreferredSizeWidget {
  const ArkaNavBar({super.key, this.title, this.back, this.onBack, this.actions = const []});

  /// The title in the middle; empty for none (the Job page has none).
  final String? title;

  /// The word after the chevron: where Back goes ("Home", "Jobs"). Null hides Back.
  final String? back;
  final VoidCallback? onBack;

  /// ArkaIconButtons, on the right.
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(48);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.bg,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 48,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: back == null
                      ? const SizedBox.shrink()
                      : InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: onBack ?? () => Navigator.of(context).maybePop(),
                          child: SizedBox(
                            height: 44,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(ArkaIcons.back, size: 24, color: ArkaColors.tint),
                                const SizedBox(width: 2),
                                // a long word beside a long title ends in an ellipsis rather than spilling over
                                Flexible(child: Text(back!, style: ArkaType.navBack, maxLines: 1, overflow: TextOverflow.ellipsis)),
                              ]),
                            ),
                          ),
                        ),
                ),
              ),
              if (title != null) Text(title!, style: ArkaType.navTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  // actions wider than their half (a small phone, a big font) get smaller rather than spilling over
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 2), actions[i]],
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// .ib: a round 40 px icon button in the tint, for a nav bar's right side.
class ArkaIconButton extends StatelessWidget {
  const ArkaIconButton({super.key, required this.icon, required this.onPressed, this.label, this.size = 22, this.color = ArkaColors.tint});

  final IconData icon;
  final VoidCallback? onPressed;

  /// For screen readers.
  final String? label;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox(width: 40, height: 40, child: Center(child: ArkaGlyph(icon, size: size, color: color))),
      ),
    );
  }
}

/// .sh: a section title (20/25 bold) with an optional action on the right, padding 26 20 10.
class ArkaSectionHeader extends StatelessWidget {
  const ArkaSectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(title, style: ArkaType.sectionTitle)),
        if (action != null)
          ArkaTap(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Text(action!, style: ArkaType.sectionAction),
          ),
      ]),
    );
  }
}

/// .lbl: the uppercase label over a group (13/18 500 ink2), with an optional action or count on the
/// right, padding 24 20 8. Pass [first] for the one at the top of a page (padding 8 instead of 24).
class ArkaLabel extends StatelessWidget {
  const ArkaLabel(this.text, {super.key, this.action, this.onAction, this.trailing, this.color, this.first = false});

  final String text;

  /// A green action on the right ("See all").
  final String? action;
  final VoidCallback? onAction;

  /// Anything else on the right (a count, a tag).
  final Widget? trailing;

  /// The label in a colour: red for Late, blue for Help requests.
  final Color? color;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final style = color == null ? ArkaType.label : ArkaType.label.copyWith(color: color);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, first ? 8 : 24, 20, 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Expanded(child: Text(text.toUpperCase(), style: style)),
        if (action != null)
          ArkaTap(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Text(action!, style: ArkaType.labelAction),
          ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

/// .cap: a short gray line under a group, padding 8 20 0.
class ArkaCaption extends StatelessWidget {
  const ArkaCaption(this.text, {super.key, this.center = false});

  final String text;
  final bool center;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Text(text, style: ArkaType.caption, textAlign: center ? TextAlign.center : TextAlign.start),
    );
  }
}

/// Vertical room between pieces, in the design's steps: 12 between groups and cards on a page.
class ArkaGap extends StatelessWidget {
  // ignore: use_key_in_widget_constructors
  const ArkaGap([this.height = 12]);

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
