import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'avatar.dart';
import 'icons.dart';
import 'picture.dart';
import 'status.dart';
import 'type.dart';

/// One link of the Windows sidebar: its icon, its words, where it goes, and a red count if it has
/// one (Needs attention 5).
class ArkaSideLink {
  const ArkaSideLink({required this.icon, required this.label, required this.path, this.badge});

  final IconData icon;
  final String label;
  final String path;
  final int? badge;
}

/// One group of the sidebar (Work, Money, Operations, Team, Settings) with its links.
class ArkaSideGroup {
  const ArkaSideGroup(this.label, this.links);

  final String label;
  final List<ArkaSideLink> links;
}

/// .side: the Windows sidebar, 232 wide: the brand block (the app icon, Arka, ST Green Energy), the
/// groups of links with the one for the current page on a soft green, and the signed-in person at
/// the bottom (.me). The link whose path the current location starts with is the one on; the
/// longest match wins, so /more/people lights People, not the profile.
class ArkaSidebar extends StatelessWidget {
  const ArkaSidebar({
    super.key,
    required this.groups,
    required this.location,
    required this.onGo,
    this.name,
    this.photoUrl,
    this.role,
    this.onMe,
    this.appName = 'Arka',
    this.company = 'ST Green Energy',
  });

  final List<ArkaSideGroup> groups;
  final String location;
  final ValueChanged<String> onGo;

  /// The signed-in person, for the block at the bottom.
  final String? name;

  /// The signed-in person's profile photo, when they have one.
  final String? photoUrl;
  final String? role;
  final VoidCallback? onMe;
  final String appName;
  final String company;

  String? get _onPath {
    String? best;
    for (final g in groups) {
      for (final l in g.links) {
        final match = location == l.path || location.startsWith('${l.path}/');
        if (match && (best == null || l.path.length > best.length)) best = l.path;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final on = _onPath;
    return Container(
      width: 232,
      decoration: const BoxDecoration(
        color: ArkaColors.sidebar,
        border: Border(right: BorderSide(color: ArkaColors.sidebarLine)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Row(children: [
            const ArkaAppIcon(size: 36),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(appName, style: ArkaType.brand),
                Text(company, style: ArkaType.brandSub),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var g = 0; g < groups.length; g++) ...[
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                  child: Text(groups[g].label.toUpperCase(), style: ArkaType.groupLabel),
                ),
                for (var i = 0; i < groups[g].links.length; i++) ...[
                  const SizedBox(height: 2),
                  _Link(link: groups[g].links[i], on: groups[g].links[i].path == on, onGo: onGo),
                ],
              ],
            ]),
          ),
        ),
        if (name != null)
          Container(
            margin: const EdgeInsets.only(top: 14),
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sidebarLine))),
            child: InkWell(
              onTap: onMe,
              borderRadius: BorderRadius.circular(9),
              child: Row(children: [
                ArkaAvatar.me(name!, size: ArkaAvatarSize.sm, photoUrl: photoUrl),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(name!, style: ArkaType.meName, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (role != null) Text(role!, style: ArkaType.tiny, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ]),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.link, required this.on, required this.onGo});

  final ArkaSideLink link;
  final bool on;
  final ValueChanged<String> onGo;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: on ? ArkaColors.sidebarOn : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onGo(link.path),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            ArkaGlyph(link.icon, size: 18, color: ArkaColors.tint, pictureSize: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(link.label, style: on ? ArkaType.sideLinkOn : ArkaType.sideLink, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (link.badge != null && link.badge! > 0) ArkaBadge(link.badge!),
          ]),
        ),
      ),
    );
  }
}
