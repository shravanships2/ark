import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'icons.dart';
import 'type.dart';

/// The five status colours, always with words (.tg): ok green (On track), late red (our delay), out
/// blue (an outside party past its usual time), cust amber (waiting on the customer), wait gray
/// (waiting, in time). Plus gold (Hot, New) and mint.
enum ArkaStatus {
  ok(ArkaColors.okBg, ArkaColors.ok),
  late(ArkaColors.lateBg, ArkaColors.late),
  out(ArkaColors.outBg, ArkaColors.out),
  cust(ArkaColors.custBg, ArkaColors.cust),
  wait(ArkaColors.waitBg, ArkaColors.wait),
  gold(ArkaColors.gold, ArkaColors.ink),
  mint(ArkaColors.mint, ArkaColors.tintDark);

  const ArkaStatus(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// .tg: a status tag, 12/16 semibold on its soft colour, round. [small] is .tg.sm (11). [dot] puts
/// the 8 px dot (.dt) before the words, as the Board's filter chips do.
class ArkaTag extends StatelessWidget {
  const ArkaTag(this.text, {super.key, this.status = ArkaStatus.wait, this.small = false, this.dot = false, this.icon, this.wrap = false});

  final String text;
  final ArkaStatus status;
  final bool small;
  final bool dot;
  final IconData? icon;

  /// Lets the words run to a second line (a board card); otherwise a tag that does not fit ends
  /// in an ellipsis.
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final style = (small ? ArkaType.tagSmall : ArkaType.tag).copyWith(color: status.foreground);
    return Container(
      padding: small ? const EdgeInsets.fromLTRB(7, 1, 7, 1) : const EdgeInsets.fromLTRB(9, 3, 9, 3),
      decoration: BoxDecoration(color: status.background, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (dot) ...[ArkaDot(color: status.foreground), const SizedBox(width: 5)],
        if (icon != null) ...[Icon(icon, size: small ? 12 : 14, color: status.foreground), const SizedBox(width: 5)],
        Flexible(
          child: wrap
              ? Text(text, style: style.copyWith(height: 15 / style.fontSize!))
              : Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis, softWrap: false),
        ),
      ]),
    );
  }
}

/// .dt: an 8 px round dot in a colour.
class ArkaDot extends StatelessWidget {
  const ArkaDot({super.key, required this.color, this.size = 8});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
  }
}

/// What kind of step a task is (.kd): DO (someone acts, green), CHECK (waiting on an office, blue),
/// ASK (waiting on the customer, amber).
enum ArkaTaskKind {
  doIt('DO', ArkaColors.tint),
  check('CHECK', ArkaColors.out),
  ask('ASK', ArkaColors.cust);

  const ArkaTaskKind(this.word, this.color);

  final String word;
  final Color color;
}

/// .kd: the small white-on-colour word DO, CHECK or ASK.
class ArkaKind extends StatelessWidget {
  const ArkaKind(this.kind, {super.key});

  final ArkaTaskKind kind;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 2, 7, 2),
      decoration: BoxDecoration(color: kind.color, borderRadius: BorderRadius.circular(ArkaRadius.kind)),
      child: Text(kind.word, style: ArkaType.kind),
    );
  }
}

/// .vf / .nv: Verified (a tick, green) or Not verified (red) after a call result.
class ArkaVerified extends StatelessWidget {
  const ArkaVerified({super.key, required this.verified, this.text});

  final bool verified;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final style = verified ? ArkaType.verified : ArkaType.notVerified;
    // one line of text with the mark inside it: in a narrow place it wraps rather than spilling over
    return Text.rich(TextSpan(children: [
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(padding: const EdgeInsets.only(right: 3), child: Icon(verified ? ArkaIcons.badgeCheck : ArkaIcons.warning, size: 13, color: style.color)),
      ),
      TextSpan(text: text ?? (verified ? 'Verified' : 'Not verified'), style: style),
    ]));
  }
}

/// .dots: interest, 0 to 5 dots filled from the left, 9 px each, 4 px apart. [warm] fills them gold.
class ArkaDots extends StatelessWidget {
  const ArkaDots(this.count, {super.key, this.warm = false, this.size = 9});

  final int count;
  final bool warm;
  final double size;

  @override
  Widget build(BuildContext context) {
    final on = warm ? ArkaColors.gold : ArkaColors.tint;
    return Semantics(
      label: 'Interest $count of 5',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          ArkaDot(color: i < count ? on : ArkaColors.dotOff, size: size),
        ],
      ]),
    );
  }
}

/// .badge: a small red count (Needs attention 5).
class ArkaBadge extends StatelessWidget {
  const ArkaBadge(this.count, {super.key, this.color = ArkaColors.late});

  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(7, 1, 7, 1),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)),
      child: Text('$count', style: ArkaType.badge),
    );
  }
}
