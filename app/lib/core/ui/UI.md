# The Arka design system, in Flutter

`import '../../core/ui/arka_ui.dart';` gives a screen every component, the type (`ArkaType`), the
icons (`ArkaIcons`) and the tokens (`ArkaColors`, `ArkaRadius`). Each component mirrors a class
family in `design/css/arka-ui.css` with the same sizes, radii, colours, weights, letter spacing and
line heights, so a screen built from them matches its board. Build a screen from these and nothing
else: no bare `Text` with a hand-made style, no Material `ListTile`, `Card`, `Chip`,
`NavigationBar` or `AppBar` look (Material widgets are fine underneath, styled by the theme).
App text is plain English in the design's wording, with no em or en dashes anywhere.

See `test/screenshots/goldens/components.png` (on the `shots/<branch>` branch after a Check run)
for every component once.

## Components and the CSS class each one mirrors

| Component | CSS | What it is |
| --- | --- | --- |
| `ArkaType.*` | body `.t .s .v .ey .lbl .cap .tiny .small .num` and the rest | Every text style, all in Inter. `ArkaType.tabular` for numbers that line up. `sub`, `caption` (`small`) and `tiny` carry the body's letter spacing, -0.006em, as on the boards. |
| `ArkaIcons.*`, `stageIcon(n)`, `stageNames` | the Lucide SVGs | The icons by meaning (`ArkaIcons.call`, `.visits`, `.money`, the 9 stage icons; Build 15 adds `.office`, a door, `.battery` and `.bellRing`, a ringing bell). `ArkaPanelIcon` draws stage 5. `ArkaAppIcon` is the app icon. |
| `ArkaPicture`, `ArkaGlyph`, `arkaPictureFor`, `ArkaLineIcons` | `design/new-look/art3d` | The 3D pictures (approved 25 Nov 2026): every icon place in the design system (tiles, quick actions, buttons that are not filled, round buttons that are not filled, the tab bar, the sidebar, notes, the search fields, inputs, icon buttons) draws the picture of its icon through `ArkaGlyph`; an icon with no picture stays a line. Arrows, ticks, the three dots, chips, tags and the glyph on a filled button stay lines. `ArkaPictureLook.quiet` for an unselected tab, `.disabled` for a disabled control. WhatsApp draws `assets/brand/whatsapp.png`, Bharat's file, as it is. `ArkaLineIcons` turns the pictures off below it; since 25 Nov (R39) nothing uses it, as the Jobs pages take the pictures too. |
| `ArkaFrame` | `.p` / `.win` | Which frame the screen is in: `ArkaFrame.isWide(context)` (the shell sets it; 900 px without a shell). |
| `ArkaPage` | `.p` | A phone page: the gray ground, the status bar's room, a scrolling list, room under the tab bar; `onRefresh` pulls to refresh; `navBar` for a pushed page. `ArkaPage.fill` takes a `body` that is not a list (the map of Last seen). |
| `ArkaLargeTitle` | `.lt .ey h1` | The eyebrow and the 32 px title at the top of a tab, with something on the right; `sub` is a quiet line under the title ("31 open, 5 due now"). |
| `ArkaEyebrow` | `.ey` | A small uppercase line (give `color: ArkaColors.tint` for the green one on a card). |
| `ArkaNavBar`, `ArkaIconButton` | `.nb .bk .tt .ra .ib` | The bar of a pushed page: Back with the previous page's name, the title, round icon buttons on the right. |
| `ArkaSectionHeader` | `.sh h2 .a` | A 20 px section title with an action on the right. |
| `ArkaLabel` | `.lbl` | The uppercase label over a group, with an action or a count on the right; `first: true` at the top of a page. |
| `ArkaCaption` | `.cap` | A gray line under a group. |
| `ArkaGap` | | Vertical room between pieces (12 by default). |
| `ArkaGroup`, `ArkaCell`, `ArkaTile`, `ArkaChevron`, `ArkaKeyValue` | `.g .c .it .m .t .s .v .chv .kv` | A white rounded group of cells. `inset` sets where the separator starts: `ArkaInset.icon` (62, the default), `.avatar` (70), `.none` (16). A cell has a tile or avatar, a title, a line under it (`subtitleStyle: ArkaType.subRed` for red), a value or `trailing`, `chevron`, `onTap`; `dense` is the 15 px, 54 high cell. `ArkaTileColor` has the ten tile colours and `soft`. |
| `ArkaCard` | `.card` | A white card with 16 px inside for anything that is not a list. |
| `ArkaWidgetGrid`, `ArkaWidget` | `.wg .w` | A row of three big numbers with words under them; `ArkaWidgetLook.red` or `.gold`. |
| `ArkaButton` | `.bt .f .tn .gy .wh .gd .pl .red .sm .bl .dis` | `ArkaButtonKind.filled` (the main action), `tint`, `gray`, `white`, `gold`, `plain`, `red`; `small`, `block`; a null `onPressed` draws it disabled. The words stay on one line and are never cut: in a narrow room they get a little smaller (Build 15). |
| `ArkaRoundButton` | `.cb` | A 40 px round button with an icon. |
| `ArkaActions` | `.acts` | Buttons stacked 10 px apart, or in `columns`. |
| `ArkaQuickActions`, `ArkaQuickAction` | `.qa` | The row of four white squares (Call, WhatsApp, ...). A null `onTap` draws a square disabled (the icon and word in the disabled gray), as ArkaButton does: give it only when the action can be done. |
| `ArkaChip`, `ArkaChips` | `.chip .on .sel .chips` | Round chips: plain, `on` (green), `selected` (mint with a ring); chips that wrap, or one row that scrolls sideways with `scroll: true` (the views of a list). |
| `ArkaTap` | (no class: the pointer) | A tap on something that is not a button or a cell (a chip, a tab, a link in words, a photo), with the hand pointer on Windows whenever it can be tapped (request R73, note 104). Never a bare `GestureDetector`: `test/no_bare_taps_test.dart` checks it. |
| `ArkaSegmented`, `ArkaSegment` | `.seg` | The gray segmented control with a white choice and counts; `compact` for a Windows header. |
| `ArkaSearchField`, `ArkaWinSearch` | `.sf`, `.search` | The phone search field and the Windows one. |
| `ArkaTag`, `ArkaDot` | `.tg .ok .late .out .cust .wait .gold .mint .sm .dt` | A status tag, always with words; `ArkaStatus` is the five colours plus gold and mint; `small`, `dot`. |
| `ArkaKind` | `.kd .do .chk .ak` | DO, CHECK, ASK. |
| `ArkaVerified` | `.vf .nv` | Verified or Not verified after a call. |
| `ArkaDots` | `.dots` | Interest, 0 to 5 dots. |
| `ArkaBadge` | `.badge` | A small red count. |
| `ArkaAvatar`, `initialsOf` | `.av .y .b .r .k .d .p .sm .xs .lg` | A round avatar with initials, or the profile photo from `photoUrl` (the initials show while it loads); `ArkaAvatar.me(name)` is the dark green one for the signed-in person; `ArkaAvatarColor.forName` keeps a person's colour; `diameter` for the 96 px one. In a screen use the People module's `PersonAvatar`, which finds the photo. |
| `ArkaStepper`, `ArkaStepperWide`, `ArkaStepIcon`, `ArkaStep` | `.stp .si .done .now .pend .late .bd .stw` | The 9 stages in a row (icons only) or with names; `ArkaStepState`; `ArkaStepSize.sm` 32, `.lg` 42, `.xl` 56. |
| `ArkaCheck` | `.ck .on .part .warn` | The round check on a step. |
| `ArkaProgress` | `.pr .segs` | A 6 px bar, or `ArkaProgress.segments` one per stage. |
| `ArkaLadder` | `.ladder` | The jobs won this month, 1 3 5 7 10. |
| `ArkaNote` | `.nt .gold .mint .blue .red` | A small coloured note with an icon; `strong` is a bold start; `picture` puts a 3D mark in place of the icon (a result said in words: `done`, `note`, `no`). |
| `ArkaMoment` | the moments of `design/new-look/leads` | A moment or an empty list (solution, section 14): one 3D picture (at most 120 px), a title and one line, centred, buttons under it. One on a screen at most: all calls done, My Day, the quote desk, Won. |
| `ArkaInput`, `ArkaForm`, `ArkaField`, `ArkaFieldText`, `ArkaTextArea`, `ArkaSwitch` | `.inp .frm .fld .ta`, the switch | A white text field; a card of fields with a label over each value; a text box; the green switch. `ArkaFieldText` takes `inputFormatters` (digits only, a length). Every Arka field sits in its own box and draws no line of its own: `arkaBareDecoration` turns off the theme's outline in every state, so focus shows only the cursor. A screen's own `TextField` inside an Arka box uses it too. |
| `ArkaSheet`, `showArkaSheet` | `.sheet .grab .scrim` | A bottom sheet on the gray ground with the grab handle, a centred title and line. |
| `ArkaWinPage` | `.main` | A Windows page: 22 26 30 inside, 16 px between the pieces. |
| `ArkaTop` | `.top h1 .sub` | The Windows page header with its controls on the right. |
| `ArkaCrumb` | | The way back on a Windows page opened from another ("Roles and Settings / Telecaller"). |
| `ArkaKpiRow`, `ArkaKpi` | `.kp .k .red .gold .green` | The row of KPI cards. |
| `ArkaWinCard`, `ArkaWinCardHeader`, `ArkaRows`, `ArkaRow` | `.wc .ph .row` | A white card with a header line and rows with a thin line between them. |
| `ArkaWinColumns` | | Cards side by side, 16 px apart, with flex shares. |
| `ArkaTable`, `ArkaTableColumn`, `ArkaTableRow`, `ArkaTableName`, `ArkaTableText` | `.tw .tbl th td .r .att .tiny .nm` | The white table with the gray heading row; `right` columns; `attention` rows on soft gold. |
| `ArkaBoardColumn`, `ArkaBoardCard` | `.col .colh .kc` | A board column on the gray ground with its cards; a card's `mark` sits beside its title (a lead's rating). |
| `ArkaSidebar`, `ArkaSideGroup`, `ArkaSideLink` | `.side .brand .grp .glbl .badge .me` | The Windows sidebar (the shell builds it). |
| `ArkaTabBar`, `ArkaTab` | `.tb` | The phone's five tabs (the shell builds it). |
| `BeingBuiltScreen`, `beingBuiltPages` | | The page for a route whose module is not built yet. |
| `ArkaMap`, `ArkaMapPin`, `ArkaMapStop`, `ArkaPin`, `ArkaPinBadge`, `ArkaPinLook`, `ArkaLiveTag` | design/new-look/live | Build 20: the map of Last seen and live location, from OpenStreetMap's map (flutter_map) with its credit in the corner: pins (the initials kept, the ring saying the state: live moving or not, last seen, silent, after check-out, fake GPS; always with its word in the label or the row), the dotted trail with its 10-minute dots, the live tail, the numbered stops, the office, the accuracy circle, and the Live tag. `pan: false` in a page that scrolls. Tests and screenshots draw a plain sketch in place of the tiles (`ArkaMap.tiles`). |

`core/clock.dart` has `clockProvider`: read `ref.watch(clockProvider)()` instead of `DateTime.now()`
in a screen, so a screenshot can pin the time.

## A phone page

```dart
ArkaPage(
  onRefresh: _refresh,                       // optional
  children: [
    ArkaLargeTitle(eyebrow: OfficeTime.longDate(now), title: 'Hello, Aryan', trailing: ArkaAvatar.me(name)),
    ArkaGroup(children: [
      ArkaCell(leading: const ArkaTile(icon: ArkaIcons.camera), title: 'Checked in 9:04 am', subtitle: '...', chevron: true, onTap: ...),
    ]),
    const ArkaNote(icon: ArkaIcons.badgeCheck, kind: ArkaNoteKind.mint, strong: 'On time 15 days in a row.', text: 'Thank you.'),
    const ArkaGap(),
    ArkaCard(child: ...),
    const ArkaLabel('Settings'),
    ArkaGroup(children: [...]),
  ],
)
```

A pushed page gives `navBar: ArkaNavBar(title: 'Check in', back: 'Home')`. A tab page has no nav
bar; its large title scrolls with the content. Sections are separated by `ArkaLabel` (24 above, 8
below) or `ArkaSectionHeader`; cards and groups by `ArkaGap()` (12). The page's bottom room for
the tab bar is automatic.

Sheets: `showArkaSheet(context, builder: (sheet) => ArkaSheet(title: ..., subtitle: ..., children: [
const ArkaGap(14), ArkaGroup(children: [...]), Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
child: ArkaButton('Cancel', kind: ArkaButtonKind.white, block: true, onPressed: () => Navigator.pop(sheet)))]))`.

## A Windows page

Check `ArkaFrame.isWide(context)` at the top of `build` and return the Windows layout:

```dart
ArkaWinPage(children: [
  ArkaTop(title: 'Jobs', sub: '16 running · Friday, 30 October', actions: [
    ArkaSegmented<View>(compact: true, items: [...], selected: view, onSelect: ...),
    const ArkaWinSearch(hint: 'Name, phone, job number or serial'),
    ArkaButton('Export to Excel', icon: ArkaIcons.exportExcel, kind: ArkaButtonKind.tint, small: true, onPressed: ...),
  ]),
  ArkaKpiRow(columns: 5, children: [ArkaKpi(label: 'Running jobs', number: '16'), ArkaKpi(label: 'We are late', number: '3', small: 'on our side', look: ArkaKpiLook.red), ...]),
  ArkaChips(padding: EdgeInsets.zero, children: [ArkaChip('Stage: all', trailing: ArkaIcons.chevronDown, onTap: ...)]),
  ArkaTable(columns: [ArkaTableColumn('Customer', flex: 1.6), ..., ArkaTableColumn('Days here', right: true, width: 90)], rows: [
    ArkaTableRow([ArkaTableName('Geeta Devi', line: '2 kW · DVVNL · loan'), ArkaTableText('1 Booking'), ..., ArkaTag('We are 1 day late', status: ArkaStatus.late, small: true)]),
  ]),
  Text('"Waiting for" names the thing and the date it started.', style: ArkaType.tiny),
])
```

Two cards side by side: `ArkaWinColumns(flex: const [3, 2], children: [ArkaWinCard(...), ArkaWinCard(...)])`.
Rows inside a card: `ArkaWinCard(title: 'Pending from banks', trailing: Text('₹2,97,000', style: ArkaType.winCardTitle), children: [ArkaRows(children: [ArkaRow(leading: ..., title: ..., subtitle: ..., trailing: ...)])])`.
A board: a `Row` of `Expanded(child: ArkaBoardColumn(title: '1 Booking', count: 2, children: [ArkaBoardCard(...)]))`.

The shell (`app/shell.dart`) draws the frames: the tab bar under a phone page and the sidebar beside
a Windows page, so a screen never draws them itself. The breakpoint is 900 px.

## The loop: seeing your screen against its board

1. Add a test in `test/screenshots/<module>_shots_test.dart`, starting with `@Tags(['screenshots'])`
   and `library;` (copy `home_shots_test.dart`). Render the screen inside the shell so the frame is in
   the picture: `shoot(tester, 'jobs_phone', const AppShell(location: '/jobs', child: JobsListScreen()),
   height: 1560, overrides: [...demoOverrides(), jobListProvider.overrideWith((ref) async => demoJobs)])`.
   A phone picture is 390 wide at 2x with the status bar's 44 px and the home indicator's 34 px, like
   the boards; `size: windows` gives 1366 by 900 at 1x; `height` makes it taller for a long page.
2. Commit on your `check/...` branch and run `bash tool/ci_check.sh` from the repository's root. It
   pushes, waits for the Check workflow (about 5 minutes), prints the analyzer's errors and warnings and
   the test results, and brings the pictures back into `ci/shots/`.
3. Compare: `python3 tool/compare.py design/boards/Jobs.png ci/shots/jobs_phone.png /tmp/cmp.png` puts
   the board on the left and your picture on the right at the same width. Look at structure,
   hierarchy, spacing, type sizes, colours and wording; iterate until they match. Icon drawing may
   differ a little (the glyphs come from a font); layout may not.

## The fakes

`test/screenshots/fakes.dart` holds fixed demo values with the boards' names: `demoNow` (Friday
30 October 2026, 9:41 am office time), `demoAryan` and `demoShravan`, their rights, `demoToday`
(checked in 9:04), `demoTeam`, `demoMonth`, `demoPeople`, `demoMyDay` (10 to do, 1 late),
`demoWon`, `demoPasswordRequests`. `demoOverrides()` replaces every provider a screen may read for
the signed-in person, attendance, My Day, People and the Needs attention count; pass `me:
demoShravan` for the owner's view. Add your module's own provider overrides after it. Put values
other modules could reuse in fakes.dart, not in your test.

## The Build 15 polish list (contract 5.6)

- Fields: no green outline around the text when focused (`ArkaFieldText`, `ArkaInput`, `ArkaTextArea`,
  `ArkaSearchField`, `ArkaWinSearch`), through `arkaBareDecoration`; `ArkaFieldText` takes `inputFormatters`.
- `ArkaIcons.office` (a door), `ArkaIcons.battery`, `ArkaIcons.bellRing` (a ringing bell).
- `ArkaQuickAction` has a disabled look: a null `onTap`.
- `sub`, `caption` and `tiny` use the board's letter spacing (-0.006em).
- `ArkaButton` never cuts its words: they are laid out on one line at their own width and scaled down only when
  the room is short (a `FittedBox`), never ended with an ellipsis.

`test/screenshots/app_platform_shots_test.dart` draws them on one page (`platform_polish_phone`, with the
field focused, and `platform_polish_search_phone`).

## The new look's tokens (Build 16, B2)

Applied 25 Nov 2026 from the approved new look (`design/new-look/`): ground `#F4F5F2` (`ArkaColors.bg`), ink
`#14201A`, quiet text `#5E6A62` (`ink2`), one green `#1F6B3A` (`tint`) for the main button and links, hairline
`#E2E5DF` (`sep`). Every other colour is a status and comes with words: late `ok`/`late`/`out`/`cust`/`wait`
carry the text colours of the look (`#1B6B38`, `#B42318`, `#1E4FA8`, `#8A5300`, `#48524B`) on their soft grounds.
Cards and groups are white with a hairline, corners 16 (`ArkaRadius.card`), no shadow. Inter stays the font.
Jobs take the same look and the 3D pictures (R39), with the label that they show sample data.

