import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'icons.dart';
import 'tap.dart';
import 'type.dart';

/// Where a stage stands (.si): next (gray), done (mint with a small green tick), now (soft gold with
/// a gold ring and a small clock), pend (white with a gray ring: still to do, skipped ahead), late
/// (soft red with a red ring and a red mark).
enum ArkaStepState { next, done, now, pend, late }

/// The sizes of a stage icon: .si 32, .si.lg 42, .si.xl 56.
enum ArkaStepSize {
  sm(32, 16, 17),
  lg(42, 20, 20),
  xl(56, 26, 20);

  const ArkaStepSize(this.px, this.icon, this.badge);

  final double px;
  final double icon;
  final double badge;
}

/// One stage of a stepper: its icon (an Icon, or stageIcon(n)), its state and, for the wide stepper,
/// its name.
class ArkaStep {
  const ArkaStep({required this.icon, this.state = ArkaStepState.next, this.label});

  final Widget icon;
  final ArkaStepState state;
  final String? label;
}

/// .si: a round stage icon with its state's colours, rings and the small badge at the corner.
class ArkaStepIcon extends StatelessWidget {
  const ArkaStepIcon({super.key, required this.icon, this.state = ArkaStepState.next, this.size = ArkaStepSize.sm, this.ring = ArkaColors.card});

  final Widget icon;
  final ArkaStepState state;
  final ArkaStepSize size;

  /// The colour of the 3 px gap ring: the card the stepper sits on.
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (state) {
      ArkaStepState.next => (ArkaColors.stepBg, ArkaColors.stepFg),
      ArkaStepState.done => (ArkaColors.mint, ArkaColors.tint),
      ArkaStepState.now => (ArkaColors.goldSoft, ArkaColors.ink),
      ArkaStepState.pend => (ArkaColors.card, ArkaColors.stepFg),
      ArkaStepState.late => (ArkaColors.lateBg, ArkaColors.late),
    };
    final outer = switch (state) {
      ArkaStepState.now => ArkaColors.gold,
      ArkaStepState.late => ArkaColors.stepLateRing,
      _ => null,
    };
    final badge = switch (state) {
      ArkaStepState.done => _Badge(size: size.badge, color: ArkaColors.tint, child: const Icon(ArkaIcons.check, size: 11, color: Colors.white)),
      ArkaStepState.now => _Badge(size: size.badge, color: ArkaColors.gold, child: const Icon(ArkaIcons.clock, size: 11, color: ArkaColors.ink)),
      ArkaStepState.late => _Badge(
          size: size.badge,
          color: ArkaColors.late,
          child: Text('!', style: ArkaType.avatar.copyWith(fontSize: 11, height: 1, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      _ => null,
    };
    return SizedBox(
      width: size.px,
      height: size.px,
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: size.px,
          height: size.px,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            border: state == ArkaStepState.pend ? Border.all(color: ArkaColors.stepPendRing, width: 1.5) : null,
            boxShadow: [
              if (outer != null) BoxShadow(color: outer, spreadRadius: 5),
              BoxShadow(color: ring, spreadRadius: 3),
            ],
          ),
          alignment: Alignment.center,
          child: IconTheme(data: IconThemeData(color: fg, size: size.icon), child: icon),
        ),
        if (badge != null) Positioned(right: -5, bottom: -5, child: badge),
      ]),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.size, required this.color, required this.child});

  final double size;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
      alignment: Alignment.center,
      child: child,
    );
  }
}

/// .stp: the 9 stages in a row with room between them and a thin line behind, as on the job page.
class ArkaStepper extends StatelessWidget {
  const ArkaStepper({super.key, required this.steps, this.size = ArkaStepSize.sm, this.ring = ArkaColors.card});

  final List<ArkaStep> steps;
  final ArkaStepSize size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Stack(alignment: Alignment.center, children: [
        const Positioned(left: 18, right: 18, child: SizedBox(height: 2, child: ColoredBox(color: ArkaColors.stepLine))),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          // on a small phone the icons shrink to fit rather than spilling over
          for (final s in steps) Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: ArkaStepIcon(icon: s.icon, state: s.state, size: size, ring: ring))),
        ]),
      ]),
    );
  }
}

/// .stw: the wide stepper with the stage names under the icons (the loan track on a job, the stages
/// on Windows). Every step takes the same width.
class ArkaStepperWide extends StatelessWidget {
  const ArkaStepperWide({super.key, required this.steps, this.size = ArkaStepSize.lg, this.ring = ArkaColors.card});

  final List<ArkaStep> steps;
  final ArkaStepSize size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final side = box.maxWidth * 0.055;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Stack(children: [
          Positioned(left: side, right: side, top: size.px / 2 - 1, child: const SizedBox(height: 2, child: ColoredBox(color: ArkaColors.stepLine))),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final s in steps)
              Expanded(
                child: Column(children: [
                  ArkaStepIcon(icon: s.icon, state: s.state, size: size, ring: ring),
                  if (s.label != null) ...[
                    const SizedBox(height: 9),
                    Text(
                      s.label!,
                      textAlign: TextAlign.center,
                      style: s.state == ArkaStepState.now ? ArkaType.stageNameOn : ArkaType.stageName,
                    ),
                  ],
                ]),
              ),
          ]),
        ]),
      );
    });
  }
}

/// A round check (.ck): open, done (green tick), part (gold clock: in progress) or warn (amber mark:
/// a problem).
enum ArkaCheckState { open, done, part, warn }

/// .ck: the 26 px round check on a step.
class ArkaCheck extends StatelessWidget {
  const ArkaCheck({super.key, this.state = ArkaCheckState.open, this.onTap, this.size = 26});

  final ArkaCheckState state;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color border, Widget? child) = switch (state) {
      ArkaCheckState.open => (ArkaColors.card, ArkaColors.checkBorder, null),
      ArkaCheckState.done => (ArkaColors.tint, ArkaColors.tint, const Icon(ArkaIcons.check, size: 14, color: Colors.white)),
      ArkaCheckState.part => (ArkaColors.goldSoft, ArkaColors.gold, const Icon(ArkaIcons.clock, size: 14, color: ArkaColors.goldInk)),
      ArkaCheckState.warn => (ArkaColors.custBg, ArkaColors.tileYellow, const Icon(ArkaIcons.warning, size: 14, color: ArkaColors.cust)),
    };
    return ArkaTap(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle, border: Border.all(color: border, width: 1.8)),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

/// .pr: a 6 px progress bar, green on gray; or, with [segments], one segment per stage: done green,
/// the one now gold, the rest gray (the customer's page).
class ArkaProgress extends StatelessWidget {
  const ArkaProgress({super.key, required this.value}) : segments = null, done = 0, now = -1;

  const ArkaProgress.segments({super.key, required int count, required this.done, this.now = -1})
      : segments = count,
        value = 0;

  /// 0 to 1.
  final double value;
  final int? segments;
  final int done;
  final int now;

  @override
  Widget build(BuildContext context) {
    if (segments != null) {
      return Row(children: [
        for (var i = 0; i < segments!; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(
            child: Container(
              height: 6,
              decoration: BoxDecoration(
                color: i < done ? ArkaColors.tint : (i == now ? ArkaColors.gold : ArkaColors.control),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ]);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 6,
        child: Stack(children: [
          const Positioned.fill(child: ColoredBox(color: ArkaColors.control)),
          FractionallySizedBox(
            widthFactor: value.clamp(0, 1).toDouble(),
            child: Container(decoration: BoxDecoration(color: ArkaColors.tint, borderRadius: BorderRadius.circular(3))),
          ),
        ]),
      ),
    );
  }
}

/// .ladder: the steps of jobs won this month (1, 3, 5, 7, 10), the ones reached in green, the next
/// one in gold, the line filled up to where the count stands.
class ArkaLadder extends StatelessWidget {
  const ArkaLadder({super.key, this.rungs = const [1, 3, 5, 7, 10], required this.count});

  final List<int> rungs;
  final int count;

  double get _fill {
    if (rungs.length < 2) return 0;
    var last = -1;
    for (var i = 0; i < rungs.length; i++) {
      if (count >= rungs[i]) last = i;
    }
    if (last < 0) return 0;
    if (last == rungs.length - 1) return 1;
    final part = (count - rungs[last]) / (rungs[last + 1] - rungs[last]);
    return (last + part) / (rungs.length - 1);
  }

  @override
  Widget build(BuildContext context) {
    final nextIndex = rungs.indexWhere((r) => count < r);
    return LayoutBuilder(builder: (context, box) {
      final lineWidth = box.maxWidth - 28;
      return Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 0),
        child: Stack(children: [
          Positioned(
            left: 14,
            top: 13,
            width: lineWidth,
            height: 3,
            child: DecoratedBox(decoration: BoxDecoration(color: ArkaColors.ladderLine, borderRadius: BorderRadius.circular(2))),
          ),
          Positioned(
            left: 14,
            top: 13,
            width: lineWidth * _fill,
            height: 3,
            child: DecoratedBox(decoration: BoxDecoration(color: ArkaColors.tint, borderRadius: BorderRadius.circular(2))),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < rungs.length; i++)
              _Rung(value: rungs[i], done: count >= rungs[i], next: i == nextIndex),
          ]),
        ]),
      );
    });
  }
}

class _Rung extends StatelessWidget {
  const _Rung({required this.value, required this.done, required this.next});

  final int value;
  final bool done;
  final bool next;

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: done ? ArkaColors.tint : (next ? ArkaColors.goldSoft : ArkaColors.card),
          shape: BoxShape.circle,
          border: done ? null : Border.all(color: next ? ArkaColors.gold : ArkaColors.dotOff, width: 2),
        ),
        alignment: Alignment.center,
        child: Text('$value', style: ArkaType.rung.copyWith(color: done ? Colors.white : (next ? ArkaColors.ink : ArkaColors.ink2))),
      ),
      const SizedBox(height: 6),
      Text(done ? 'done' : (next ? 'next' : ''), style: next ? ArkaType.rungLabelOn : ArkaType.rungLabel),
    ]);
  }
}
