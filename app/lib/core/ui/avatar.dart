import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'type.dart';

/// The colours of an avatar (.av, .av.y .b .r .k .d .p). [dark] (green with white letters) is the
/// signed-in person; the others are soft, one per person.
enum ArkaAvatarColor {
  green(ArkaColors.avatarBg, ArkaColors.tintDark),
  yellow(ArkaColors.avatarYellowBg, ArkaColors.avatarYellowFg),
  blue(ArkaColors.avatarBlueBg, ArkaColors.avatarBlueFg),
  red(ArkaColors.avatarRedBg, ArkaColors.avatarRedFg),
  gray(ArkaColors.avatarGrayBg, ArkaColors.avatarGrayFg),
  purple(ArkaColors.avatarPurpleBg, ArkaColors.avatarPurpleFg),
  dark(ArkaColors.tint, Colors.white);

  const ArkaAvatarColor(this.background, this.foreground);

  final Color background;
  final Color foreground;

  /// The same soft colour for the same name every time, so a person is easy to spot in a list.
  static ArkaAvatarColor forName(String name) {
    const soft = [green, yellow, blue, red, purple, gray];
    var h = 0;
    for (final c in name.trim().toLowerCase().codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return soft[h % soft.length];
  }
}

/// The sizes of an avatar: .av 40, .av.sm 32, .av.xs 24, .av.lg 64.
enum ArkaAvatarSize {
  xs(24, 10),
  sm(32, 12),
  md(40, 14),
  lg(64, 22);

  const ArkaAvatarSize(this.px, this.font);

  final double px;
  final double font;
}

/// The letters on an avatar: the first letters of the first two words (Kamlesh Tomar: KT), or the
/// first two letters of a single name (Aryan: AR), in capitals.
String initialsOf(String name) {
  final words = name.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '?';
  if (words.length == 1) {
    final w = words.first;
    return (w.length >= 2 ? w.substring(0, 2) : w).toUpperCase();
  }
  return (words[0][0] + words[1][0]).toUpperCase();
}

/// .av: a round avatar with the person's initials, or their profile photo when [photoUrl] is given
/// (the initials show while it loads and if it fails). Give [color] or let the name pick one; the
/// signed-in person is [ArkaAvatarColor.dark]. [diameter] overrides the size (96 on the profile).
class ArkaAvatar extends StatelessWidget {
  const ArkaAvatar(this.name, {super.key, this.size = ArkaAvatarSize.md, this.color, this.diameter, this.fontSize, this.photoUrl});

  const ArkaAvatar.me(this.name, {super.key, this.size = ArkaAvatarSize.md, this.diameter, this.fontSize, this.photoUrl})
      : color = ArkaAvatarColor.dark;

  final String name;
  final ArkaAvatarSize size;
  final ArkaAvatarColor? color;
  final double? diameter;
  final double? fontSize;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final c = color ?? ArkaAvatarColor.forName(name);
    final px = diameter ?? size.px;
    final font = fontSize ?? (diameter == null ? size.font : diameter! / 3);
    final letters = Container(
      width: px,
      height: px,
      decoration: BoxDecoration(color: c.background, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        initialsOf(name),
        style: ArkaType.avatar.copyWith(fontSize: font, height: 1, color: c.foreground),
      ),
    );
    final url = photoUrl;
    return Semantics(
      label: name,
      child: url == null
          ? letters
          : ClipOval(
              child: Image.network(
                url,
                width: px,
                height: px,
                fit: BoxFit.cover,
                frameBuilder: (context, child, frame, wasSync) => frame == null && !wasSync ? letters : child,
                errorBuilder: (context, error, stack) => letters,
              ),
            ),
    );
  }
}
