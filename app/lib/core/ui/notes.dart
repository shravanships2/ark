import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'picture.dart';
import 'type.dart';

/// The colours of a note (.nt): plain white, gold (a warning), mint (thanks, good news), blue
/// (information from outside), red (a problem).
enum ArkaNoteKind {
  plain(ArkaColors.card, ArkaColors.ink2),
  gold(ArkaColors.goldSoft, ArkaColors.onGoldSoft),
  mint(ArkaColors.mint, ArkaColors.onMint),
  blue(ArkaColors.outBg, ArkaColors.onOutBg),
  red(ArkaColors.lateBg, ArkaColors.onLateBg);

  const ArkaNoteKind(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// .nt: a small coloured note with an icon and a line or two of 13 px text. [strong] is a bold start
/// ("On time 15 days in a row." Thank you.). 12 px above it, 16 px from the page's edge; pass
/// [margin] zero inside a card.
class ArkaNote extends StatelessWidget {
  const ArkaNote({
    super.key,
    required this.icon,
    required this.text,
    this.strong,
    this.kind = ArkaNoteKind.plain,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
    this.picture,
  });

  final IconData icon;
  final String text;
  final String? strong;
  final ArkaNoteKind kind;
  final EdgeInsets margin;

  /// A picture of the 3D set in place of the icon: a result said in words (done, note, no), section 14.
  final String? picture;

  @override
  Widget build(BuildContext context) {
    final style = ArkaType.note.copyWith(color: kind.foreground);
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: kind.background, borderRadius: BorderRadius.circular(ArkaRadius.panel)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 0.5),
          child: picture != null ? ArkaPicture(picture!, size: 20) : ArkaGlyph(icon, size: 16, color: kind.foreground, pictureSize: 20),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              if (strong != null) TextSpan(text: '$strong ', style: style.copyWith(fontWeight: FontWeight.w600)),
              TextSpan(text: text),
            ]),
            style: style,
          ),
        ),
      ]),
    );
  }
}
