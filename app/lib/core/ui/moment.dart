import 'package:flutter/material.dart';

import 'picture.dart';
import 'type.dart';

/// A moment, or a list with nothing in it (docs/leads-visits-quotes.md, section 14): one picture of the 3D
/// set, centred, with a title and one line, and buttons under it when the moment has them. One on a screen
/// at most, and never larger than 120 px on the phone.
class ArkaMoment extends StatelessWidget {
  const ArkaMoment({
    super.key,
    required this.picture,
    required this.title,
    this.line,
    this.size = 88,
    this.big = false,
    this.children = const [],
    this.margin = const EdgeInsets.fromLTRB(24, 24, 24, 8),
  });

  /// A picture of the set (assets/art3d), such as house, quote or trophy.
  final String picture;
  final String title;
  final String? line;
  final double size;

  /// A moment that fills the screen (Won): the title in the large size.
  final bool big;
  final List<Widget> children;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
        ArkaPicture(picture, size: size.clamp(24, 120).toDouble()),
        SizedBox(height: big ? 18 : 12),
        Text(title, textAlign: TextAlign.center, style: big ? ArkaType.largeTitle : ArkaType.titleBold),
        if (line != null) ...[
          SizedBox(height: big ? 6 : 4),
          Text(line!, textAlign: TextAlign.center, style: big ? ArkaType.body.copyWith(color: ArkaType.sub.color) : ArkaType.sub),
        ],
        if (children.isNotEmpty) ...[const SizedBox(height: 16), ...children],
      ]),
    );
  }
}
