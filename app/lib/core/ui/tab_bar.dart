import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'picture.dart';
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
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(
        color: ArkaColors.tabBar,
        border: Border(top: BorderSide(color: ArkaColors.tabBorder)),
      ),
      padding: EdgeInsets.only(top: 8, bottom: bottom),
      child: SizedBox(
        height: 42,
        child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == index,
                label: tabs[i].label,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onTap(i),
                  // the label's line sits a little under the 42 (as the board's 20 px line box does);
                  // the room under it belongs to the home indicator, so nothing is covered
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: 50, // 2 px to spare: the label never touches the edge (Build 16)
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
