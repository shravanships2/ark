import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A small rounded label: a stage, a status, a count.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.fg = ArkaColors.tintDark, this.bg = ArkaColors.mint});

  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// Interest, 0 to 5 dots, filled from the left.
class Dots extends StatelessWidget {
  const Dots(this.count, {super.key, this.size = 7});

  final int count;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < 5; i++)
        Container(
          width: size,
          height: size,
          margin: EdgeInsets.only(right: i < 4 ? size * 0.45 : 0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < count ? ArkaColors.tint : const Color(0xFFD9D9DE),
          ),
        ),
    ]);
  }
}

/// A round badge with someone's initials, for owners and helpers.
class Initials extends StatelessWidget {
  const Initials(this.name, {super.key, this.size = 28});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final words = name.replaceAll(RegExp(r'\(.*?\)'), '').trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final letters = words.isEmpty ? '?' : words.take(2).map((w) => w[0].toUpperCase()).join();
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: ArkaColors.mint,
      child: Text(letters, style: TextStyle(fontSize: size * 0.4, fontWeight: FontWeight.w600, color: ArkaColors.tintDark)),
    );
  }
}
