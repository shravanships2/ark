import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/tokens.dart';
import 'type.dart';

/// .main: a Windows page: the gray ground with 22 26 30 inside and 16 px between the pieces (the
/// ArkaTop header, KPI cards, white cards, tables, boards), scrolling as one.
class ArkaWinPage extends StatelessWidget {
  const ArkaWinPage({super.key, required this.children, this.onRefresh, this.controller, this.gap = 16});

  final List<Widget> children;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      controller: controller,
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(26, 22, 26, 30),
      children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
      ],
    );
    return Scaffold(
      backgroundColor: ArkaColors.bg,
      body: DefaultTextStyle(
        style: ArkaType.winBody,
        child: onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, color: ArkaColors.tint, child: list),
      ),
    );
  }
}

/// The way back on a Windows page that opens from another: the first page in the tint, then the
/// page itself ("Roles and Settings / Telecaller").
class ArkaCrumb extends StatelessWidget {
  const ArkaCrumb({super.key, required this.first, required this.firstPath, required this.name});

  final String first;
  final String firstPath;
  final String name;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => GoRouter.of(context).go(firstPath),
          child: Text(first, style: ArkaType.small.copyWith(color: ArkaColors.tint, fontWeight: FontWeight.w600)),
        ),
      ),
      Flexible(child: Text(' / $name', style: ArkaType.small, maxLines: 1, overflow: TextOverflow.ellipsis)),
    ]);
  }
}

/// .top: the page header: the title (26 bold) with a line under it on the left, and on the right
/// the page's controls (an ArkaSegmented compact, an ArkaWinSearch, small buttons), 12 px apart.
class ArkaTop extends StatelessWidget {
  const ArkaTop({super.key, required this.title, this.sub, this.actions = const []});

  final String title;
  final String? sub;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: ArkaType.winTitle),
      if (sub != null) Text(sub!, style: ArkaType.winSub),
    ]);
    if (actions.isEmpty) return titleBlock;
    final row = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
      for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 12), actions[i]],
    ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < 760) {
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          titleBlock,
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
        ]);
      }
      return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        row,
      ]);
    });
  }
}

/// The look of a KPI card (.kp .k): plain, red (soft red card, red number: our delay), gold (soft
/// gold: waiting on the customer), green (a green number: received).
enum ArkaKpiLook { plain, red, gold, green }

/// .kp: the row of KPI cards, 12 px apart, all the same height.
class ArkaKpiRow extends StatelessWidget {
  const ArkaKpiRow({super.key, required this.children, this.columns});

  final List<Widget> children;

  /// How many columns to lay out (5 on the boards); the children fill from the left.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final n = columns ?? children.length;
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < n; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: i < children.length ? children[i] : const SizedBox.shrink()),
        ],
      ]),
    );
  }
}

/// .kp .k: a KPI card: a label, a big number, a small line under it.
class ArkaKpi extends StatelessWidget {
  const ArkaKpi({super.key, required this.label, required this.number, this.small, this.look = ArkaKpiLook.plain, this.onTap});

  final String label;
  final String number;
  final String? small;
  final ArkaKpiLook look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = switch (look) {
      ArkaKpiLook.red => ArkaColors.lateBg,
      ArkaKpiLook.gold => ArkaColors.goldSoft,
      _ => ArkaColors.card,
    };
    final numberColor = switch (look) {
      ArkaKpiLook.red => ArkaColors.late,
      ArkaKpiLook.gold => ArkaColors.goldInk,
      ArkaKpiLook.green => ArkaColors.ok,
      ArkaKpiLook.plain => ArkaColors.ink,
    };
    final wordsColor = switch (look) {
      ArkaKpiLook.red => ArkaColors.onLateBg,
      ArkaKpiLook.gold => ArkaColors.onGoldSoft,
      _ => ArkaColors.ink2,
    };
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: ArkaType.kpiLabel.copyWith(color: wordsColor)),
        Padding(padding: const EdgeInsets.only(top: 2), child: Text(number, style: ArkaType.kpiNumber.copyWith(color: numberColor))),
        if (small != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(small!, style: ArkaType.kpiSmall.copyWith(color: wordsColor))),
      ]),
    );
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(ArkaRadius.widget),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// .wc: a white card with 16 px inside. With [title] it starts with the .ph header (15 semibold, and
/// [trailing] on the right: a count, a small line, a number) 10 px above the content.
class ArkaWinCard extends StatelessWidget {
  const ArkaWinCard({super.key, this.title, this.trailing, this.header, required this.children, this.padding = const EdgeInsets.all(16)});

  final String? title;
  final Widget? trailing;

  /// A whole header of your own (an avatar with a name) instead of [title].
  final Widget? header;
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(color: ArkaColors.card, borderRadius: BorderRadius.circular(ArkaRadius.widget), border: Border.all(color: ArkaColors.sep)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (header != null || title != null) ArkaWinCardHeader(title: title, trailing: trailing, child: header),
        ...children,
      ]),
    );
  }
}

/// .ph: the header line inside a white card.
class ArkaWinCardHeader extends StatelessWidget {
  const ArkaWinCardHeader({super.key, this.title, this.trailing, this.child, this.bottom = 10});

  final String? title;
  final Widget? trailing;
  final Widget? child;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Row(children: [
        Expanded(child: child ?? Text(title ?? '', style: ArkaType.winCardTitle)),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ]),
    );
  }
}

/// The lines of a card, with a thin line between them (.row + .row).
class ArkaRows extends StatelessWidget {
  const ArkaRows({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < children.length; i++)
        if (i == 0)
          children[i]
        else
          DecoratedBox(
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: ArkaColors.sep2))),
            child: children[i],
          ),
    ]);
  }
}

/// .row: one line of a card: a tile or avatar, a name (14 semibold) with a small line under it, and
/// on the right a tag, a value or buttons. 12 px apart, 11 px above and below.
class ArkaRow extends StatelessWidget {
  const ArkaRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.subtitleWidget,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.symmetric(vertical: 11),
    this.minHeight = 58,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? subtitleWidget;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: padding,
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title, style: ArkaType.rowName),
              if (subtitleWidget != null) subtitleWidget!,
              if (subtitleWidget == null && subtitle != null) Text(subtitle!, style: ArkaType.small),
            ]),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      ),
    );
    if (onTap == null) return body;
    return InkWell(onTap: onTap, child: body);
  }
}

/// One column of an ArkaTable: its heading, how wide (a [flex] share, or a fixed [width]) and
/// whether its cells sit on the right (.r: numbers, money).
class ArkaTableColumn {
  const ArkaTableColumn(this.label, {this.flex = 1, this.width, this.right = false});

  final String label;
  final double flex;
  final double? width;
  final bool right;
}

/// One row of an ArkaTable: a widget per column (ArkaTableText, ArkaTableName, an ArkaTag).
/// [attention] gives it the soft gold ground (.att).
class ArkaTableRow {
  const ArkaTableRow(this.cells, {this.attention = false});

  final List<Widget> cells;
  final bool attention;
}

/// .tw .tbl: a white table with a gray heading row and a thin line between rows.
class ArkaTable extends StatelessWidget {
  const ArkaTable({super.key, required this.columns, required this.rows});

  final List<ArkaTableColumn> columns;
  final List<ArkaTableRow> rows;

  @override
  Widget build(BuildContext context) {
    final widths = <int, TableColumnWidth>{
      for (var i = 0; i < columns.length; i++) i: columns[i].width != null ? FixedColumnWidth(columns[i].width!) : FlexColumnWidth(columns[i].flex),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(ArkaRadius.widget),
      child: ColoredBox(
        color: ArkaColors.card,
        child: Table(
          columnWidths: widths,
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(
              decoration: const BoxDecoration(color: ArkaColors.tableHead, border: Border(bottom: BorderSide(color: ArkaColors.sep))),
              children: [
                for (final c in columns)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                    child: Text(c.label, style: ArkaType.tableHead, textAlign: c.right ? TextAlign.right : TextAlign.left, maxLines: 1, softWrap: false),
                  ),
              ],
            ),
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: BoxDecoration(
                  color: rows[r].attention ? ArkaColors.attentionRow : null,
                  border: r == rows.length - 1 ? null : const Border(bottom: BorderSide(color: ArkaColors.sep2)),
                ),
                children: [
                  for (var c = 0; c < columns.length; c++)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: DefaultTextStyle(
                        style: ArkaType.table,
                        textAlign: columns[c].right ? TextAlign.right : TextAlign.left,
                        child: Align(
                          alignment: columns[c].right ? Alignment.centerRight : Alignment.centerLeft,
                          child: c < rows[r].cells.length ? rows[r].cells[c] : const SizedBox.shrink(),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// A name over a tiny line in a table cell (Geeta Devi / 2 kW · DVVNL · loan).
class ArkaTableName extends StatelessWidget {
  const ArkaTableName(this.name, {super.key, this.line, this.onTap});

  final String name;
  final String? line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(name, style: ArkaType.tableName),
      if (line != null) Text(line!, style: ArkaType.tableTiny),
    ]);
    if (onTap == null) return text;
    return InkWell(onTap: onTap, child: text);
  }
}

/// Words in a table cell: plain 13.5, [tiny] 12 gray, [bold] 600, [tabular] for numbers.
class ArkaTableText extends StatelessWidget {
  const ArkaTableText(this.text, {super.key, this.tiny = false, this.bold = false, this.tabular = false});

  final String text;
  final bool tiny;
  final bool bold;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    var style = tiny ? ArkaType.tableTiny : (bold ? ArkaType.tableName : ArkaType.table);
    if (tabular) style = style.copyWith(fontFeatures: ArkaType.tabular);
    return Text(text, style: style, textAlign: DefaultTextStyle.of(context).textAlign);
  }
}

/// .col: a column of a board, on the gray ground, with its title and count (.colh) and the cards
/// (ArkaBoardCard) 8 px apart.
class ArkaBoardColumn extends StatelessWidget {
  const ArkaBoardColumn({super.key, required this.title, this.count, required this.children});

  final String title;
  final int? count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: ArkaColors.column, borderRadius: BorderRadius.circular(ArkaRadius.panel)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 4),
          child: Row(children: [
            Expanded(child: Text(title, style: ArkaType.columnTitle)),
            if (count != null) Text('$count', style: ArkaType.columnCount),
          ]),
        ),
        for (var i = 0; i < children.length; i++) ...[const SizedBox(height: 8), children[i]],
      ]),
    );
  }
}

/// .kc: a card on a board column: a name, a small line, a tag, a line of who and what.
class ArkaBoardCard extends StatelessWidget {
  const ArkaBoardCard({super.key, required this.title, this.line, this.tag, this.note, this.onTap, this.mark});

  final String title;
  final String? line;
  final Widget? tag;
  final String? note;
  final VoidCallback? onTap;

  /// A small mark beside the title, such as a lead's rating (Build 16).
  final Widget? mark;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (mark == null)
          Text(title, style: ArkaType.boardCardTitle)
        else
          Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(title, style: ArkaType.boardCardTitle), mark!]),
        if (line != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(line!, style: ArkaType.boardCardSub)),
        if (tag != null) Padding(padding: const EdgeInsets.only(top: 5), child: tag),
        if (note != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(note!, style: ArkaType.boardCardSub)),
      ]),
    );
    return Material(
      color: ArkaColors.card,
      borderRadius: BorderRadius.circular(ArkaRadius.boardCard),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? body : InkWell(onTap: onTap, child: body),
    );
  }
}

/// Two or more cards side by side on a Windows page, 16 px apart; give each a [flex] share.
class ArkaWinColumns extends StatelessWidget {
  const ArkaWinColumns({super.key, required this.children, this.flex = const []});

  final List<Widget> children;
  final List<int> flex;

  @override
  Widget build(BuildContext context) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: 16),
        Expanded(flex: i < flex.length ? flex[i] : 1, child: children[i]),
      ],
    ]);
  }
}
