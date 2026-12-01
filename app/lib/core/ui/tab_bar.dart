import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'picture.dart';
import 'tap.dart';
import 'type.dart';

/// One of the five tabs at the bottom of the phone.
class ArkaTab {
  const ArkaTab({required this.icon, required this.label, required this.path});

  final IconData icon;
  final String label;
  final String path;
}

/// .tb: the phone's tab bar: five icons with a word under each, the current one in green, on a
/// translucent light ground with a hairline on top. 50 high plus the home indicator's room; the
/// page's content scrolls under it.
class ArkaTabBar extends StatelessWidget {
  const ArkaTabBar({super.key, required this.tabs, required this.index, required this.onTap});

  final List<ArkaTab> tabs;
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    // The label's line hangs a little under the 42 px row, into the room a gesture bar or a home indicator
    // leaves (Build 16). A phone with three navigation buttons leaves no room, and a large phone font hangs
    // further (note 91): the row grows by what hangs, and the label keeps at least 6 px under it. Where the
    // room is there, the label still sits in it, so those phones look as before.
    final inset = MediaQuery.paddingOf(context).bottom;
    final label = MediaQuery.textScalerOf(context).scale(ArkaType.tab.fontSize!) * ArkaType.tab.height!;
    final hang = math.max(0.0, 32.5 + label - 42); // the glyph and its gap are 32.5 high in either look
    final bottom = math.max(inset - hang, 6.0);
    return Container(
      decoration: const BoxDecoration(
        color: ArkaColors.tabBar,
        border: Border(top: BorderSide(color: ArkaColors.tabBorder)),
      ),
      padding: EdgeInsets.only(top: 8, bottom: bottom),
      child: SizedBox(
        height: 42 + hang,
        child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: tabs[i].label,
                child: ArkaTap(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  // the glyph, its gap and the label, top aligned; the row is tall enough for all three
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: math.max(50, 44 + hang), // 2 px to spare: the label never touches the edge
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ArkaGlyph(
                        tabs[i].icon,
                        size: 25,
                        color: i == index ? ArkaColors.tint : ArkaColors.muted,
                        pictureSize: 28,
                        look: i == index ? ArkaPictureLook.normal : ArkaPictureLook.quiet,
                      ),
                      // a picture is 3 px taller than the line icon, so the gap under it is 3 px less
                      SizedBox(height: !ArkaLineIcons.of(context) && arkaPictureFor(tabs[i].icon) != null ? 4.5 : 7.5),
                      Text(
                        tabs[i].label,
                        style: i == index ? ArkaType.tab.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600) : ArkaType.tab,
                        maxLines: 1,
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
