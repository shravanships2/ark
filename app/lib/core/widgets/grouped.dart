import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A white rounded group of rows, as on every Arka screen.
class Group extends StatelessWidget {
  const Group({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.card)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, indent: 62, color: ArkaColors.sep2),
          children[i],
        ],
      ]),
    );
  }
}

/// One row: a coloured icon tile, a title, a line under it and something on the right.
class Cell extends StatelessWidget {
  const Cell({super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.tile = ArkaColors.mint, this.iconColor = ArkaColors.tintDark, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color tile;
  final Color iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: tile, borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, color: ArkaColors.ink)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!, style: const TextStyle(fontSize: 13, color: ArkaColors.ink2)),
                ),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}

/// A small coloured note, used for thanks (mint) and plain warnings (gold).
class Note extends StatelessWidget {
  const Note({super.key, required this.icon, required this.text, this.gold = false});

  final IconData icon;
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final fg = gold ? const Color(0xFF5C3B00) : const Color(0xFF1E4D22);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: gold ? ArkaColors.goldSoft : ArkaColors.mint, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 16, color: fg),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: TextStyle(fontSize: 13, height: 1.45, color: fg))),
      ]),
    );
  }
}

/// The uppercase label above a group.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
      child: Text(text.toUpperCase(),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: ArkaColors.ink2, letterSpacing: 0.5)),
    );
  }
}
