import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Every text style of the design, named after its CSS class in design/css/arka-ui.css. Each one
/// carries the Inter family, so a style never falls back to the platform font (or to blocks in the
/// screenshot tests). Sizes, line heights, weights and letter spacing are the sheet's, to the pixel.
class ArkaType {
  ArkaType._();

  static const String family = 'Inter';

  /// Tabular figures, for numbers that line up (.num).
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle _s(
    double size,
    double line, {
    FontWeight weight = FontWeight.w400,
    Color color = ArkaColors.ink,
    double em = 0,
    List<FontFeature>? features,
  }) =>
      TextStyle(
        fontFamily: family,
        fontSize: size,
        height: line / size,
        leadingDistribution: TextLeadingDistribution.even,
        fontWeight: weight,
        color: color,
        letterSpacing: em * size,
        fontFeatures: features,
      );

  // ----- phone: text in cells and cards
  /// body: 15/20, -0.006em.
  static final TextStyle body = _s(15, 20, em: -0.006);

  /// .t: the title of a cell, 16/21 500, -0.01em.
  static final TextStyle title = _s(16, 21, weight: FontWeight.w500, em: -0.01);

  /// .t.b
  static final TextStyle titleBold = title.copyWith(fontWeight: FontWeight.w600);

  /// .t at 15px (its line stays 21), the denser cells on Home and Check in.
  static final TextStyle titleSmall = _s(15, 21, weight: FontWeight.w500, em: -0.01);

  /// .s: the line under a title, 13/18 ink2, with the board's letter spacing (body, -0.006em).
  static final TextStyle sub = _s(13, 18, color: ArkaColors.ink2, em: -0.006);

  /// .s.r, .s.o, .s.g: the same line in a status colour.
  static final TextStyle subRed = sub.copyWith(color: ArkaColors.late, fontWeight: FontWeight.w600);
  static final TextStyle subOrange = sub.copyWith(color: ArkaColors.cust, fontWeight: FontWeight.w600);
  static final TextStyle subGreen = sub.copyWith(color: ArkaColors.ok, fontWeight: FontWeight.w600);

  /// .v: the value on the right of a cell, 15/20 ink2.
  static final TextStyle value = _s(15, 20, color: ArkaColors.ink2);

  /// .v.k: the same, strong.
  static final TextStyle valueStrong = _s(15, 20, weight: FontWeight.w600);

  // ----- phone: headings and labels
  /// .ey: the eyebrow over a large title, 13/18 600 ink2, uppercase, .04em.
  static final TextStyle eyebrow = _s(13, 18, weight: FontWeight.w600, color: ArkaColors.ink2, em: 0.04);

  /// .lt h1: the large title, 32/38 700, -0.03em.
  static final TextStyle largeTitle = _s(32, 38, weight: FontWeight.w700, em: -0.03);

  /// .sh h2: a section title, 20/25 700, -0.022em.
  static final TextStyle sectionTitle = _s(20, 25, weight: FontWeight.w700, em: -0.022);

  /// .sh .a: the action beside a section title, 15 tint 500.
  static final TextStyle sectionAction = _s(15, 20, weight: FontWeight.w500, color: ArkaColors.tint);

  /// .lbl: the uppercase label over a group, 13/18 500 ink2, .04em.
  static final TextStyle label = _s(13, 18, weight: FontWeight.w500, color: ArkaColors.ink2, em: 0.04);

  /// .lbl .a: the action beside a label, tint 600, not uppercase.
  static final TextStyle labelAction = _s(13, 18, weight: FontWeight.w600, color: ArkaColors.tint);

  /// .cap, .small: 13/18 ink2, -0.006em (the body's spacing, which they inherit on the boards).
  static final TextStyle caption = _s(13, 18, color: ArkaColors.ink2, em: -0.006);
  static final TextStyle small = caption;

  /// .tiny: 12/16 ink2, -0.006em.
  static final TextStyle tiny = _s(12, 16, color: ArkaColors.ink2, em: -0.006);

  /// .nb .tt: the title in a nav bar, 17 600.
  static final TextStyle navTitle = _s(17, 22, weight: FontWeight.w600);

  /// .nb .bk: the back link, 17 500 tint.
  static final TextStyle navBack = _s(17, 22, weight: FontWeight.w500, color: ArkaColors.tint);

  /// .tb a: a tab label, 10.5 500.
  static final TextStyle tab = _s(10.5, 13, weight: FontWeight.w500, color: ArkaColors.muted);

  // ----- numbers and widgets
  /// .w b: the number on a widget, 24/30 700, -0.025em, tabular.
  static final TextStyle widgetNumber = _s(24, 30, weight: FontWeight.w700, em: -0.025, features: tabular);

  /// .w span: the words under it, 12.5/16 ink2.
  static final TextStyle widgetLabel = _s(12.5, 16, color: ArkaColors.ink2);

  /// The big clock on Home's next visit, 34/40 700, -0.03em.
  static final TextStyle clock = _s(34, 40, weight: FontWeight.w700, em: -0.03, features: tabular);

  /// The name under it, 18/24 600.
  static final TextStyle cardName = _s(18, 24, weight: FontWeight.w600, em: -0.01);

  /// The person's name on the profile card, 20/26 700, -0.02em.
  static final TextStyle profileName = _s(20, 26, weight: FontWeight.w700, em: -0.02);

  // ----- controls
  /// .bt: 16 600, -0.01em.
  static final TextStyle button = _s(16, 20, weight: FontWeight.w600, em: -0.01);

  /// .bt.sm: 14 600.
  static final TextStyle buttonSmall = _s(14, 18, weight: FontWeight.w600, em: -0.01);

  /// .qa: 12 600 tint.
  static final TextStyle quickAction = _s(12, 15, weight: FontWeight.w600, color: ArkaColors.tint);

  /// .chip: 14 500.
  static final TextStyle chip = _s(14, 18, weight: FontWeight.w500);

  /// .seg button: 13 600.
  static final TextStyle segment = _s(13, 16, weight: FontWeight.w600);

  /// .seg i: the count after a segment's word, ink2 500.
  static final TextStyle segmentCount = _s(13, 16, weight: FontWeight.w500, color: ArkaColors.ink2);

  /// .sf: the phone search field, 16.
  static final TextStyle search = _s(16, 20, color: ArkaColors.ink);

  /// .inp: 16; .inp span: the placeholder.
  static final TextStyle input = _s(16, 20);
  static final TextStyle inputHint = _s(16, 20, color: ArkaColors.ink3);

  /// .fld label: 12.5/16 500 ink2; .fld .val: 16/22 500.
  static final TextStyle fieldLabel = _s(12.5, 16, weight: FontWeight.w500, color: ArkaColors.ink2);
  static final TextStyle fieldValue = _s(16, 22, weight: FontWeight.w500);
  static final TextStyle fieldUnit = _s(14, 22, color: ArkaColors.ink3);
  static final TextStyle fieldPlaceholder = _s(16, 22, color: ArkaColors.placeholder);

  /// .ta: a text box, 15/21.
  static final TextStyle textArea = _s(15, 21);

  /// .sheet title, 17 600, centred.
  static final TextStyle sheetTitle = _s(17, 22, weight: FontWeight.w600);

  // ----- status
  /// .tg: 12/16 600; .tg.sm: 11.
  static final TextStyle tag = _s(12, 16, weight: FontWeight.w600);
  static final TextStyle tagSmall = _s(11, 14, weight: FontWeight.w600);

  /// .kd: DO, CHECK, ASK: 10/14 700, .06em, white.
  static final TextStyle kind = _s(10, 14, weight: FontWeight.w700, color: Colors.white, em: 0.06);

  /// .vf, .nv: 12 600.
  static final TextStyle verified = _s(12, 16, weight: FontWeight.w600, color: ArkaColors.ok);
  static final TextStyle notVerified = _s(12, 16, weight: FontWeight.w600, color: ArkaColors.late);

  /// .nt: a note, 13/19.
  static final TextStyle note = _s(13, 19, color: ArkaColors.ink2);

  /// .av: initials, 14 600 (sm 12, xs 10, lg 22).
  static final TextStyle avatar = _s(14, 18, weight: FontWeight.w600);

  /// .stw span: the stage names under a wide stepper, 12/15 600 ink2 (.on ink 700).
  static final TextStyle stageName = _s(12, 15, weight: FontWeight.w600, color: ArkaColors.ink2);
  static final TextStyle stageNameOn = _s(12, 15, weight: FontWeight.w700);

  /// .ladder .rung b: 12 700; span: 11/14 500 ink2 (.next ink 700).
  static final TextStyle rung = _s(12, 14, weight: FontWeight.w700, color: ArkaColors.ink2);
  static final TextStyle rungLabel = _s(11, 14, weight: FontWeight.w500, color: ArkaColors.ink2);
  static final TextStyle rungLabelOn = _s(11, 14, weight: FontWeight.w700);

  // ----- Windows
  /// .win: 14/20.
  static final TextStyle winBody = _s(14, 20);

  /// .top h1: 26/32 700, -0.025em.
  static final TextStyle winTitle = _s(26, 32, weight: FontWeight.w700, em: -0.025);

  /// .top .sub: 13 ink2.
  static final TextStyle winSub = _s(13, 20, color: ArkaColors.ink2);

  /// .search: the Windows search, 14.
  static final TextStyle winSearch = _s(14, 20);

  /// .kp .k span: 12.5 on a 20 line; b: 26/32 700 -0.025em tabular; small: 12 on 20.
  static final TextStyle kpiLabel = _s(12.5, 20, color: ArkaColors.ink2);
  static final TextStyle kpiNumber = _s(26, 32, weight: FontWeight.w700, em: -0.025, features: tabular);
  static final TextStyle kpiSmall = _s(12, 20, color: ArkaColors.ink2);

  /// .wc h2: 15/20 600.
  static final TextStyle winCardTitle = _s(15, 20, weight: FontWeight.w600);

  /// .tbl: 13.5/18; th: 12 600 ink2; .tiny inside: 12 ink2; the name: 600.
  static final TextStyle table = _s(13.5, 18);
  static final TextStyle tableHead = _s(12, 16, weight: FontWeight.w600, color: ArkaColors.ink2);
  static final TextStyle tableName = _s(13.5, 18, weight: FontWeight.w600);
  static final TextStyle tableTiny = _s(12, 16, color: ArkaColors.ink2);

  /// .row: a name 14 600 and its line 12 ink2 (as the Money board sets them).
  static final TextStyle rowName = _s(14, 20, weight: FontWeight.w600);
  static final TextStyle rowText = _s(13, 18);

  /// .colh: 13 600; its count: ink2 500. .kc b: 13.5 600; .kc .s: 12 ink2.
  static final TextStyle columnTitle = _s(13, 18, weight: FontWeight.w600);
  static final TextStyle columnCount = _s(13, 18, weight: FontWeight.w500, color: ArkaColors.ink2);
  static final TextStyle boardCardTitle = _s(13.5, 18, weight: FontWeight.w600);
  static final TextStyle boardCardSub = _s(12, 16, color: ArkaColors.ink2);

  /// .brand b: 15 700 -0.01em; .brand span: 12 ink2, both on the Windows 20 px line.
  static final TextStyle brand = _s(15, 20, weight: FontWeight.w700, em: -0.01);
  static final TextStyle brandSub = _s(12, 20, color: ArkaColors.ink2);

  /// .glbl: 11/16 600 ink3 uppercase .06em.
  static final TextStyle groupLabel = _s(11, 16, weight: FontWeight.w600, color: ArkaColors.ink3, em: 0.06);

  /// .side a: 14 500 (.on 600).
  static final TextStyle sideLink = _s(14, 20, weight: FontWeight.w500);
  static final TextStyle sideLinkOn = _s(14, 20, weight: FontWeight.w600);

  /// .side .badge: 11/16 700 white.
  static final TextStyle badge = _s(11, 16, weight: FontWeight.w700, color: Colors.white);

  /// .me: the name, 13 600 on the Windows 20 px line.
  static final TextStyle meName = _s(13, 20, weight: FontWeight.w600);

  /// The Material text theme built from the same styles, so anything that reads the theme (dialogs,
  /// snack bars, menus) is in Inter too.
  static TextTheme get textTheme => TextTheme(
        displayLarge: largeTitle,
        displayMedium: winTitle,
        displaySmall: kpiNumber,
        headlineLarge: largeTitle,
        headlineMedium: winTitle,
        headlineSmall: sectionTitle,
        titleLarge: sectionTitle,
        titleMedium: navTitle,
        titleSmall: title,
        bodyLarge: _s(16, 22),
        bodyMedium: body,
        bodySmall: caption,
        labelLarge: button,
        labelMedium: label,
        labelSmall: groupLabel,
      );
}
