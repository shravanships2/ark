import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/contact.dart';
import '../../core/ui/arka_ui.dart';
import 'jobs_format.dart';
import 'jobs_models.dart';
import 'jobs_repository.dart';

// The pieces the Jobs boards draw that core/ui does not have yet, built in the same style (the same
// tokens, radii and type): the job header, step and stage cells, the Windows stage rows, money
// cells, the footer, slide to save, the date field, the numbered circle and the red filled button.

/// The text styles the Jobs boards use beyond ArkaType, in Inter like the rest.
class JobType {
  JobType._();

  /// The customer's name at the top of a phone page: 26/31 700, -0.028em.
  static final TextStyle name = ArkaType.largeTitle.copyWith(fontSize: 26, height: 31 / 26, letterSpacing: -0.028 * 26);

  /// The name on a Windows card and on Collect: 24/30 700, -0.025em.
  static final TextStyle nameWin = ArkaType.largeTitle.copyWith(fontSize: 24, height: 30 / 24, letterSpacing: -0.025 * 24);

  /// The stage's name on its page: 22/28 700, -0.025em.
  static final TextStyle stage = ArkaType.largeTitle.copyWith(fontSize: 22, height: 28 / 22, letterSpacing: -0.025 * 22);

  /// The amount received on Collect: 36/42 700, -0.03em, tabular.
  static final TextStyle amount = ArkaType.largeTitle.copyWith(fontSize: 36, height: 42 / 36, letterSpacing: -0.03 * 36, fontFeatures: ArkaType.tabular);

  /// A serial: 14 600, tabular, letter-spaced a little so the digits read.
  static final TextStyle serial = ArkaType.body.copyWith(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600, letterSpacing: 0.3, fontFeatures: ArkaType.tabular);

  /// The label on a money cell: 15 ink2.
  static final TextStyle moneyLabel = ArkaType.value;

  /// The words on the dark camera box: 13/18 on the dark green.
  static final TextStyle onDark = ArkaType.caption.copyWith(color: const Color(0xFFCFE3D1));

  /// A 14 px line in a Windows row (the stage steps, the cancel reasons).
  static final TextStyle win14 = ArkaType.winBody;
  static final TextStyle win14Bold = ArkaType.winBody.copyWith(fontWeight: FontWeight.w600);

  /// A step's title inside a stage's list: 15 500.
  static final TextStyle step = ArkaType.titleSmall;
  static final TextStyle stepBold = ArkaType.titleSmall.copyWith(fontWeight: FontWeight.w600);
}

/// The job's picture: the house-front survey photo becomes it (Module 3). Until the photos come from
/// Drive, a mint tile with the house mark, 64 px round 16 as the boards draw the photo.
class JobPhoto extends StatelessWidget {
  const JobPhoto({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(size / 4)),
      alignment: Alignment.center,
      child: Icon(ArkaIcons.home, size: size * 0.44, color: ArkaColors.tintDark),
    );
  }
}

/// The top of a phone job page: the photo, the name (26 bold) and one or two gray lines, padding
/// 4 20 16 as the Job board draws it.
class JobHeader extends StatelessWidget {
  const JobHeader({super.key, required this.name, required this.lines, this.photo = true, this.bottom = 16});

  final String name;
  final List<String> lines;
  final bool photo;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottom),
      child: Row(children: [
        if (photo) ...[const JobPhoto(), const SizedBox(width: 14)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(name, style: JobType.name, maxLines: 2),
            for (final l in lines)
              if (l.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(l, style: ArkaType.sub)),
          ]),
        ),
      ]),
    );
  }
}

/// One step as a cell: the round check on the left, an optional row above the title (DO and a tag),
/// the title (15 px, bold when it is the open one), a line under it, and something on the right (the
/// owner's button, a value, a chevron). [padLeft] 70 nests it under a stage; [background] is the
/// soft gold of the step now.
class StepCell extends StatelessWidget {
  const StepCell({
    super.key,
    required this.check,
    required this.title,
    this.line,
    this.lineStyle,
    this.above,
    this.below,
    this.trailing,
    this.value,
    this.chevron = false,
    this.onTap,
    this.bold = false,
    this.padLeft = 16,
    this.background = ArkaColors.card,
    this.minHeight = 60,
    this.top = true,
    this.onValueTap,
  });

  final ArkaCheckState check;
  final String title;
  final String? line;
  final TextStyle? lineStyle;
  final Widget? above;
  final Widget? below;
  final Widget? trailing;
  final String? value;
  final bool chevron;
  final VoidCallback? onTap;
  final bool bold;
  final double padLeft;
  final Color background;
  final double minHeight;

  /// Align the check to the top (the cell has more than a title and a line).
  final bool top;

  /// A tap on the value alone (a quantity to change).
  final VoidCallback? onValueTap;

  @override
  Widget build(BuildContext context) {
    final tall = above != null || below != null;
    return Material(
      color: background,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: EdgeInsets.fromLTRB(padLeft, 12, 16, tall ? 14 : 12),
            child: Row(crossAxisAlignment: tall && top ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
              Padding(padding: EdgeInsets.only(top: tall && top ? 2 : 0), child: ArkaCheck(state: check)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  if (above != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: above),
                  Text(title, style: bold ? JobType.stepBold : JobType.step),
                  if (line != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(line!, style: lineStyle ?? ArkaType.sub)),
                  if (below != null) Padding(padding: const EdgeInsets.only(top: 8), child: below),
                ]),
              ),
              if (value != null) ...[
                const SizedBox(width: 14),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onValueTap,
                  child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Text(value!, style: ArkaType.valueStrong.copyWith(fontFeatures: ArkaType.tabular))),
                ),
              ],
              if (trailing != null) ...[const SizedBox(width: 14), trailing!],
              if (chevron) ...[const SizedBox(width: 14), const ArkaChevron()],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A stage in the job's list of stages: the 42 px stage icon, "1 Booking" in bold, a line under it,
/// and a chevron or a tag; 72 high; soft gold when it is the stage now.
class StageCell extends StatelessWidget {
  const StageCell({super.key, required this.icon, required this.state, required this.title, this.line, this.trailing, this.chevron = true, this.onTap, this.now = false});

  final Widget icon;
  final ArkaStepState state;
  final String title;
  final String? line;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final background = now ? ArkaColors.attentionRow : ArkaColors.card;
    return ArkaCell(
      leading: ArkaStepIcon(icon: icon, state: state, size: ArkaStepSize.lg, ring: background),
      title: title,
      titleStyle: ArkaType.titleBold,
      subtitle: line,
      trailing: trailing,
      chevron: chevron && trailing == null,
      onTap: onTap,
      minHeight: 72,
      color: background,
    );
  }
}

/// .stg: a stage row on the Windows job page: the 42 px icon, the name (15 semibold) and a small line,
/// padding 13 16, 70 high; soft gold for the stage now, with a tag or button on the right.
class WinStageRow extends StatelessWidget {
  const WinStageRow({super.key, required this.icon, required this.state, required this.title, this.line, this.trailing, this.onTap, this.now = false});

  final Widget icon;
  final ArkaStepState state;
  final String title;
  final String? line;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool now;

  @override
  Widget build(BuildContext context) {
    final background = now ? ArkaColors.attentionRow : ArkaColors.card;
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 70),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        child: Row(children: [
          ArkaStepIcon(icon: icon, state: state, size: ArkaStepSize.lg, ring: background),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: ArkaType.winCardTitle),
              if (line != null) Text(line!, style: ArkaType.small),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      ),
    );
    return Material(color: background, child: onTap == null ? body : InkWell(onTap: onTap, child: body));
  }
}

/// .row.stp2: a step under a stage on the Windows job page: the check, the title (14) and a tiny line,
/// 72 px in from the left, 50 high, with a button on the right for the open one.
class WinStepRow extends StatelessWidget {
  const WinStepRow({super.key, required this.check, required this.title, this.line, this.trailing, this.onTap, this.background = ArkaColors.card, this.red = false});

  final ArkaCheckState check;
  final String title;
  final String? line;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color background;

  /// The line in red: a wait past its days, an issue past its date.
  final bool red;

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 50),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(72, 8, 16, 8),
        child: Row(children: [
          ArkaCheck(state: check),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: JobType.win14),
              if (line != null) Text(line!, style: red ? ArkaType.tiny.copyWith(color: ArkaColors.late, fontWeight: FontWeight.w600) : ArkaType.tiny),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      ),
    );
    return Material(color: background, child: onTap == null ? body : InkWell(onTap: onTap, child: body));
  }
}

/// Rows of a Windows card or table with the thin line between them, each row its own widget (a
/// stage row with its step rows under it).
class WinRows extends StatelessWidget {
  const WinRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ArkaRows(children: children);
}

/// A money line in a group: the label in gray on the left, the amount in bold, and a tag.
class MoneyCell extends StatelessWidget {
  const MoneyCell({super.key, required this.label, required this.amount, this.tag, this.onTap, this.minHeight = 48});

  final String label;
  final String amount;
  final Widget? tag;
  final VoidCallback? onTap;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(children: [
          Expanded(child: Text(label, style: JobType.moneyLabel)),
          const SizedBox(width: 12),
          Text(amount, style: ArkaType.valueStrong.copyWith(fontFeatures: ArkaType.tabular)),
          if (tag != null) ...[const SizedBox(width: 10), tag!],
        ]),
      ),
    );
    return Material(color: ArkaColors.card, child: onTap == null ? body : InkWell(onTap: onTap, child: body));
  }
}

/// .kv as the Collect board sets it: a 150 px label, the amount on the right, 42 high; [color] for
/// the next payment in amber.
class AccountRow extends StatelessWidget {
  const AccountRow({super.key, required this.label, required this.amount, this.strong = false, this.color});

  final String label;
  final String amount;
  final bool strong;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final labelStyle = ArkaType.value.copyWith(color: color ?? ArkaColors.ink2);
    final valueStyle = (strong ? ArkaType.valueStrong : ArkaType.value.copyWith(color: ArkaColors.ink)).copyWith(color: color, fontFeatures: ArkaType.tabular);
    return Container(
      color: ArkaColors.card,
      constraints: const BoxConstraints(minHeight: 42),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(children: [
        SizedBox(width: 150, child: Text(label, style: labelStyle)),
        const SizedBox(width: 12),
        Expanded(child: Text(amount, style: valueStyle, textAlign: TextAlign.right)),
      ]),
    );
  }
}

/// A row of a group with a value the person types, on the right: the label (15) and the field.
class InputCell extends StatelessWidget {
  const InputCell({super.key, required this.label, required this.controller, this.hint, this.keyboardType, this.onChanged, this.autofocus = false});

  final String label;
  final TextEditingController controller;
  final String? hint;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ArkaColors.card,
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        Text(label, style: ArkaType.body),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            onChanged: onChanged,
            autofocus: autofocus,
            textAlign: TextAlign.right,
            style: ArkaType.valueStrong.copyWith(fontFeatures: ArkaType.tabular),
            cursorColor: ArkaColors.tint,
            decoration: InputDecoration(
              isCollapsed: true,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              hintText: hint,
              hintStyle: ArkaType.value.copyWith(color: ArkaColors.placeholder),
            ),
          ),
        ),
      ]),
    );
  }
}

/// A row of a group that opens a picker: the label on the left, the value on the right, a chevron.
class PickCell extends StatelessWidget {
  const PickCell({super.key, required this.label, required this.value, this.onTap, this.placeholder = false});

  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    return ArkaCell(
      title: label,
      titleStyle: ArkaType.body,
      trailing: Text(value, style: placeholder ? ArkaType.value.copyWith(color: ArkaColors.placeholder) : ArkaType.valueStrong.copyWith(fontFeatures: ArkaType.tabular)),
      chevron: onTap != null,
      onTap: onTap,
      minHeight: 50,
    );
  }
}

/// .dtf: the white date field on Collect: a 30 px soft tile, the date in bold, "Change" in green.
class DateField extends StatelessWidget {
  const DateField({super.key, required this.text, this.icon = ArkaIcons.visits, this.action = 'Change', this.onTap});

  final String text;
  final IconData icon;
  final String action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ArkaColors.card,
      borderRadius: BorderRadius.circular(ArkaRadius.panel),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
          child: Row(children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: ArkaColors.mint, borderRadius: BorderRadius.circular(8)),
              child: Icon(icon, size: 16, color: ArkaColors.tintDark),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: ArkaType.titleBold.copyWith(fontFeatures: ArkaType.tabular), maxLines: 2, overflow: TextOverflow.ellipsis)),
            if (onTap != null) ...[const SizedBox(width: 12), Text(action, style: ArkaType.labelAction)],
          ]),
        ),
      ),
    );
  }
}

/// The 26 px gray circle with a number, for the places a cheque goes next.
class NumberCircle extends StatelessWidget {
  const NumberCircle(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: const BoxDecoration(color: ArkaColors.control, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text('$number', style: ArkaType.rung),
    );
  }
}

/// .ft: the bar fixed at the bottom of a phone page (Collect, Dispatch, the scanner): a line of words
/// and the buttons, on the translucent light ground with a hairline on top, above the tab bar.
class JobFooter extends StatelessWidget {
  const JobFooter({super.key, this.line, required this.child});

  final String? line;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: const BoxDecoration(color: ArkaColors.tabBar, border: Border(top: BorderSide(color: ArkaColors.tabBorder))),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (line != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(line!, style: ArkaType.sub, textAlign: TextAlign.center)),
        child,
      ]),
    );
  }
}

/// A phone page with a nav bar, a scrolling list and a JobFooter that stays at the bottom.
class FooterPage extends StatelessWidget {
  const FooterPage({super.key, required this.navBar, required this.children, required this.footer, this.onRefresh});

  final ArkaNavBar navBar;
  final List<Widget> children;
  final Widget footer;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: children,
    );
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      appBar: navBar,
      body: Column(children: [
        Expanded(child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, color: ArkaColors.tint, child: list)),
        footer,
      ]),
    );
  }
}

/// .slide: slide to save. A 56 px mint pill with a green knob; drag the knob to the right (or tap it
/// on a PC) and the action runs once. [enabled] false draws it gray and does nothing.
class SlideToSave extends StatefulWidget {
  const SlideToSave({super.key, required this.label, required this.onSlide, this.enabled = true, this.busy = false});

  final String label;
  final VoidCallback onSlide;
  final bool enabled;
  final bool busy;

  @override
  State<SlideToSave> createState() => _SlideToSaveState();
}

class _SlideToSaveState extends State<SlideToSave> {
  double _x = 0;

  @override
  Widget build(BuildContext context) {
    final on = widget.enabled && !widget.busy;
    return LayoutBuilder(builder: (context, box) {
      final travel = box.maxWidth - 8 - 48;
      return Container(
        height: 56,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: on ? ArkaColors.mint : ArkaColors.grayButton, borderRadius: BorderRadius.circular(28)),
        child: Stack(children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.only(left: 48),
              child: Center(
                child: Text(
                  widget.busy ? 'Saving' : widget.label,
                  style: ArkaType.body.copyWith(fontWeight: FontWeight.w600, color: on ? ArkaColors.tintDark : ArkaColors.disabledText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          Positioned(
            left: _x,
            top: 0,
            child: GestureDetector(
              onHorizontalDragUpdate: !on ? null : (d) => setState(() => _x = (_x + d.delta.dx).clamp(0, travel)),
              onHorizontalDragEnd: !on
                  ? null
                  : (_) {
                      if (_x >= travel * 0.8) {
                        setState(() => _x = travel);
                        widget.onSlide();
                      } else {
                        setState(() => _x = 0);
                      }
                    },
              onTap: !on ? null : widget.onSlide,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: on ? ArkaColors.tint : ArkaColors.disabledText,
                  shape: BoxShape.circle,
                  boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 6, offset: Offset(0, 2))],
                ),
                child: const Icon(ArkaIcons.chevron, size: 22, color: Colors.white),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

/// A small red filled button (the owner's "Cancel the job and save the refund"): the design's red on
/// white words, with ArkaButton's small metrics.
class RedButton extends StatelessWidget {
  const RedButton(this.label, {super.key, required this.onPressed, this.small = true, this.block = false});

  final String label;
  final VoidCallback? onPressed;
  final bool small;
  final bool block;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final radius = BorderRadius.circular(small ? 17 : ArkaRadius.button);
    return Material(
      color: enabled ? ArkaColors.late : ArkaColors.grayButton,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        borderRadius: radius,
        child: Container(
          height: small ? 34 : 50,
          width: block ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: small ? 14 : 18),
          alignment: Alignment.center,
          child: Text(label, style: (small ? ArkaType.buttonSmall : ArkaType.button).copyWith(color: enabled ? Colors.white : ArkaColors.disabledText)),
        ),
      ),
    );
  }
}

/// "Jobs / Kavita Rawat" at the top of a Windows page: the first word opens the list.
class WinCrumb extends StatelessWidget {
  const WinCrumb({super.key, required this.first, required this.firstPath, required this.name});

  final String first;
  final String firstPath;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => context.go(firstPath),
        child: Text(first, style: ArkaType.small.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
      ),
      Text(' / $name', style: ArkaType.small),
    ]);
  }
}

/// A phone-shaped page shown in the Windows frame: the same pieces in a 600 px column on the left.
class WinNarrow extends StatelessWidget {
  const WinNarrow({super.key, required this.title, this.sub, this.crumb, required this.children, this.actions = const [], this.onRefresh});

  final String title;
  final String? sub;
  final WinCrumb? crumb;
  final List<Widget> children;
  final List<Widget> actions;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    return ArkaWinPage(
      onRefresh: onRefresh,
      gap: 8,
      children: [
        if (crumb != null) crumb!,
        ArkaTop(title: title, sub: sub, actions: actions),
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 600), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
        ),
      ],
    );
  }
}

/// A refresh button for a Windows header.
class RefreshButton extends StatelessWidget {
  const RefreshButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ArkaIconButton(icon: ArkaIcons.refresh, label: 'Refresh', size: 18, onPressed: onPressed);
}

/// "Looking at the jobs": one calm cell while a list loads.
class LoadingCell extends StatelessWidget {
  const LoadingCell(this.words, {super.key, this.icon = ArkaIcons.jobs});

  final String words;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ArkaGroup(children: [
      ArkaCell(leading: ArkaTile(icon: icon, color: ArkaTileColor.soft), title: words, dense: true, minHeight: 56),
    ]);
  }
}

/// A list or page that could not load, with the database's reason in plain words.
class ErrorCell extends StatelessWidget {
  const ErrorCell({super.key, required this.title, required this.error, this.onRetry});

  final String title;
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return ArkaGroup(children: [
      ArkaCell(
        leading: const ArkaTile(icon: ArkaIcons.offline, color: ArkaTileColor.softGray),
        title: title,
        subtitle: JobsRepository.explain(error),
        trailing: onRetry == null ? null : ArkaButton('Try again', kind: ArkaButtonKind.tint, small: true, onPressed: onRetry),
      ),
    ]);
  }
}

/// The reason the database refused, under a form: a red note.
class ProblemNote extends StatelessWidget {
  const ProblemNote(this.words, {super.key, this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final String? words;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    if (words == null) return const SizedBox.shrink();
    return ArkaNote(icon: ArkaIcons.warning, kind: ArkaNoteKind.red, text: words!, margin: margin);
  }
}

/// Calls the customer: the phone's dialer with the number typed in (nothing is dialled until the
/// green button there); where there is no dialer (a PC) the number is copied instead.
Future<void> dialOrCopy(BuildContext context, String phone, {String? who}) async {
  final opened = await openDialer(phone);
  if (!opened && context.mounted) await copyNumber(context, phone, who: who);
}

/// WhatsApp on the customer's chat; where WhatsApp cannot open, the number is copied instead.
Future<void> whatsappOrCopy(BuildContext context, String phone, {String? who}) async {
  final opened = await openWhatsApp(phone);
  if (!opened && context.mounted) await copyNumber(context, phone, who: who);
}

/// A phone number copied, for a device that cannot dial it.
Future<void> copyNumber(BuildContext context, String phone, {String? who}) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: phone));
  final spaced = phone.length == 10 ? '${phone.substring(0, 5)} ${phone.substring(5)}' : phone;
  messenger.showSnackBar(SnackBar(content: Text('${who == null ? '' : '$who, '}$spaced copied. Dial it from the phone app.')));
}

/// Copies words to the clipboard and says so.
Future<void> copyWords(BuildContext context, String text, String done) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: text));
  messenger.showSnackBar(SnackBar(content: Text(done)));
}

/// A date in India, from the platform's date picker. [initial] and the result are office dates.
Future<DateTime?> pickOfficeDate(BuildContext context, {DateTime? initial, DateTime? first, DateTime? last, DateTime? now}) async {
  final today = now == null ? Ist.today() : Ist.dayOf(now);
  final start = first ?? today.subtract(const Duration(days: 365));
  final end = last ?? today.add(const Duration(days: 365));
  var at = initial ?? today;
  if (at.isBefore(start)) at = start;
  if (at.isAfter(end)) at = end;
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(at.year, at.month, at.day),
    firstDate: DateTime(start.year, start.month, start.day),
    lastDate: DateTime(end.year, end.month, end.day),
  );
  return picked == null ? null : DateTime.utc(picked.year, picked.month, picked.day);
}

/// A date and a time in India; returns the moment.
Future<DateTime?> pickOfficeMoment(BuildContext context, {DateTime? initial, DateTime? now}) async {
  final base = now ?? DateTime.now().toUtc();
  final wall = Ist.of(initial ?? base.add(const Duration(hours: 1)));
  final day = await pickOfficeDate(context, initial: Ist.dateOf(wall), first: Ist.dayOf(base), now: base);
  if (day == null || !context.mounted) return null;
  final time = await showTimePicker(context: context, initialTime: TimeOfDay(hour: wall.hour, minute: wall.minute));
  if (time == null) return null;
  return Ist.moment(day, time.hour, time.minute);
}

/// The money tag of a payment step: Paid 2 Oct, Not paid yet, Promised, Due. [paidOn] is the day the
/// money came in, from its collection.
ArkaTag paymentTag(PaymentStep p, {required DateTime now, required bool small, DateTime? paidOn}) {
  switch (p.status) {
    case 'verified':
      final when = paidOn == null ? '' : ' ${momentShort(paidOn, now: now)}';
      return ArkaTag(p.fromBank ? 'Received$when' : 'Paid$when', status: ArkaStatus.ok, small: small);
    case 'collected':
    case 'cheque_clearing':
      return ArkaTag(p.status == 'collected' ? 'To verify' : 'Cheque clearing', status: ArkaStatus.out, small: small);
    case 'on_hold':
      return ArkaTag('On hold', status: ArkaStatus.cust, small: small);
    case 'not_due':
      return ArkaTag('Not due yet', status: ArkaStatus.wait, small: small);
    case 'promised':
      return ArkaTag('Promised ${momentBrief(p.collectAt ?? now, now: now)}', status: ArkaStatus.cust, small: small);
    case 'collection_set':
      final at = p.collectAt;
      final late = at != null && at.isBefore(now);
      return ArkaTag(at == null ? 'Date set' : '${late ? 'Was due' : 'Set for'} ${momentBrief(at, now: now)}', status: late ? ArkaStatus.late : ArkaStatus.wait, small: small);
  }
  if (p.paidInFull) return ArkaTag('Paid', status: ArkaStatus.ok, small: small);
  return ArkaTag(p.fromBank ? 'Not paid yet' : 'Due', status: p.fromBank ? ArkaStatus.wait : ArkaStatus.late, small: small);
}

/// Where a collection is, as a tag: cash, UPI and bank money are collected then verified; a cheque is
/// with the executive, at the office, deposited, then cleared or bounced.
ArkaTag collectionTag(Collection col, String holder, {bool small = true}) {
  if (col.isReversal) return ArkaTag('Reversal', status: ArkaStatus.wait, small: small);
  if (col.isReversed) return ArkaTag('Reversed', status: ArkaStatus.late, small: small);
  if (col.isRefund) return ArkaTag('Refund', status: ArkaStatus.out, small: small);
  final (String words, ArkaStatus status) = switch (col.state) {
    'collected' => ('To verify', ArkaStatus.cust),
    'verified' => ('Verified', ArkaStatus.ok),
    'with_executive' => ('With $holder', ArkaStatus.wait),
    'at_office' => ('At the office', ArkaStatus.wait),
    'deposited' => ('Deposited, clearing', ArkaStatus.out),
    'cleared' => ('Cleared', ArkaStatus.ok),
    'bounced' => ('Bounced', ArkaStatus.late),
    _ => (col.state, ArkaStatus.wait),
  };
  return ArkaTag(words, status: status, small: small);
}
