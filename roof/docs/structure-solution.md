# Roof Planner 5: the Structure solution, issue 2

Prefab kit measured from the dealer's drawings, Draw any shape, fit in a tight place, the design document.

Written 5 Dec 2026, evening. Status: **sections 1 to 9 and 12 are BUILT in version 5.1.0, reworded in 5.1.1 (see section 17)** (Bharat, 5 Dec
17:56: "now build the app"); section 17 says what is in and what is not. The papers (design document, site
form, site pack: sections 10 and 11) and the sun extras are the next builds. The page he reads, with the drawings and a side view
he can move, is the artifact "Roof Planner Structures" (https://claude.ai/artifact/12s3wQ2eVUP9URrX5iZ8Wq).
This file is the same solution in the detail the builder needs. It builds on `blocks-solution.md`
(version 5.0.0, build 16) and replaces issue 1 of this file (5 Dec, noon).

What changed since issue 1: the measuring sheet is answered almost whole by the dealer's drawings, so the
kit is numbers and not nulls; glass past a wall is shown and warned, never allowed by a rule; (B) is
dropped; no prefab column on a duct; three new parts: Draw, the fit tools, the design document with the
site form.

## 1. What Bharat said

5 Dec 12:37, after trying build 16:

1. "the house face angle is removed like how do we make the house face like before".
2. "we can't adjust the height of a single parapet i want that too".
3. Structure: "simulate the real world", the most accurate shadow and sun path, "looking exactly like it
   will look if we go by these measurement in real house". Prefab kit first, hot dip and ZAM, from two PIs.
   "don't focus on mid clamp". Cutting structure later.
4. Hot dip set: columns, rafters, side bracing hot dip; rear bracing ZAM; purlin galvalume. ZAM set:
   columns, rafters, rear bracing ZAM; side bracing hot dip; purlin galvalume. SS 304 nuts and bolts.
5. Civil block 300 x 300 x 300, changeable.
6. "any confusion don't hallucinate".

5 Dec 16:54, with five PDFs (three ASK Solar Structures drawings, SolarSquare's 3D design document, his
coordinator's paper site form and sketch):

7. Overflow: "im not saying to pass mandatory i was just saying if a column was near the wall then in real
   it would pass the wall right i was saying in our simulation it will be like that ... im not saying that
   ill do that on purpose."
8. "b is nothing just like saying it's a different set, 2440 bracing goes on 3k.w, 2575 goes on 4k.w and
   2500 goes on 5k.w".
9. Drawing: "the house is not in the square or rectangle ... make the block in any shape like the house
   outline or parameter in any shape by drawing like trapezium or anything ... or even mumty ... simple
   solution for this not compliated please work on the ui to make it fast and easy to use and also
   efficient and flexible."
10. "3. prefab no we won't do that". Read as point 3 of issue 1's decisions (a column on the tattar): no
    prefab column on a duct. Stated back to him as a reading.
11. SolarSquare's PDF: "see what we can use from this ... what we can also show in terms of measurement and
    for my employee to see if the system will fit in a tight place and how the system will look exactly
    also export this pdf after the design like solar square".
12. ASK's PDFs: "see the measurements from there too don't print all the marketing gimmick just the main
    things".
13. "in the side view documents it says 0.6mm thickness of purlin but it's actually 0.9mm".

5 Dec 17:56, the go-ahead and the answers:

14. "chajja can be on any roof or mumty or neighbour or could be on any side or sides".
15. The panels they fit: Waaree TOPCon 580, 585, 605, 615, 620, 630; Adani 615, 620, 625, 630; Premier 600,
    620; Avaada 720; Reliance 710 HJT; Waaree NDCR 705 HJT; Waaree 710, 720 DCR. "find the common size ...
    we can choose which panels to put on the structure find their dimensions make a common thing ... if the
    dimensions are same".
16. ASK's 2x3 top view: "can't do right now but for future keep it". "the ask solar can have minor mistake
    ... so you update the measurements or maybe i can ... from the easy settings, also work on settings too
    make them easy and configurable if we buy something in future."
17. The ZAM column on the same holes: yes. The foot: "chemical anchoring". The rear bracing bolt heights:
    "idk calculate it".
18. "see about solar square learn what they are doing best ... if the design is good then keep in ours too."
19. "now build the app. and we can draw simple shapes fast right??" (Yes: a rectangle stays two numbers.)

## 2. The two PIs

| Item | Hot dip PI | ZAM PI |
|---|---|---|
| Tables | 2x5: 8, 2x4: 8, 2x3: 20 | 2x5: 10, 2x3: 20 |
| Column 1800, channel | 150x60x2, 88 pcs | 160x60x2, 70 pcs |
| Column 2400, channel | 150x60x2, 88 pcs | 160x60x2, 70 pcs |
| Purlin 2470, HAT GaL | 64 | none (24 under Extra) |
| Purlin 3050, HAT GaL | 64 | 80 |
| Purlin 3630, HAT GaL | 80 | 80 (24 more under Extra) |
| Rafter 4000 | C 75x40x15x2 HDGI, 88 | C 75x40x15x1.6 ZAM, 70 |
| Side bracing angle | 88 | 70 |
| Rear bracing 2440, C 75x40x15x1.6 ZAM | 20 | 20 |
| Rear bracing 2500, same | 16 | 20 |
| Rear bracing 2575, same | 16 | none |
| M10x20 SS 304 | 1400 sets | 1100 sets |
| M8x20 SS 304 | 1350 sets | 1100 sets |
| Extra (ZAM PI only) | | Blank 6400 C 75x40x15x2 ZAM 50, base plate electroplated 65, mid clamp GI 1000 (ignored, as told) |

Parts per table, exact for both PIs with his bracing answer:

| Table | Panels | Columns | Rafters | Purlins | Side bracing | Rear bracing |
|---|---|---|---|---|---|---|
| 2x3 | 6 | 2 x 1800 + 2 x 2400 | 2 | 4 x 3630 | 2 | 1 x 2440 |
| 2x4 | 8 | 3 x 1800 + 3 x 2400 | 3 | 8 x 2470 (two in a line) | 3 | 2 x 2575 |
| 2x5 | 10 | 3 x 1800 + 3 x 2400 | 3 | 8 x 3050 (two in a line) | 3 | 2 x 2500 |

Check: hot dip 8, 8, 20 tables give columns 88 + 88, purlins 64, 64, 80, rafters 88, side bracing 88, rear
bracing 20 (2440), 16 (2500), 16 (2575). ZAM 10, 20 tables give 70 + 70, 80, 80, 70, 70, rear 20 and 20.
Both PIs to the piece. This is the acceptance test of the material list.

Bolts, a reading still to confirm: M10: 2 at each column top, 1 at each end of a bracing, 2 where a purlin
crosses a rafter. M8: 4 per panel, 4 at each purlin joint. Gives 1336 and 1312 for hot dip (ordered 1400 and
1350) and 1060 and 1040 for ZAM (ordered 1100 and 1100).

## 3. The kit, from ASK Solar Structures' drawings

Three sheets: "2P side view 1800-2400 mm" (5 Dec 2026), "2Px4 top view" (13 Aug 2026), "2Px5 HAT RCC" top
view (19 Oct 2026). Read two ways: the printed dimensions, and the vector lines of the PDF (pdfplumber). The
side view is drawn true to one scale (8.718 mm per unit): its rafter, both columns and the column spacing
agree with their printed sizes within 2 mm. The top views are not to one scale (about 4% between the two
directions), so only their printed dimensions and the extents of their dimension lines are used.

Where each number comes from: P printed on the drawing, M measured from the drawing's lines, B from Bharat,
D derived, PI from the PIs.

### 3.1 One frame (a front column, a back column, a rafter)

| Letter (issue 1) | What | Value | From |
|---|---|---|---|
| | Columns | 1800 and 2400, C 150x60x15x2 (ZAM PI: 160x60x2) | P, PI |
| A | Front column to back column on the floor | 2732 | P |
| | The same along the rafter | 2800 | P |
| B, C | Rafter top above the column top, at the column | about 15 (drawn 14 front, 22 back); use 15 | M |
| | Tilt | atan(600 / 2732) = 12.39 degrees. Printed 13. The drawn rafter is 12.57 | D, P, M |
| | Rafter | 4000, C 75x40x15x2 (ZAM 1.6), bolted to the side of each column top | P, PI |
| D | Rafter low end to the front column, along the rafter | 600 (and 600 past the back column) | P |
| E1 to E4 | Purlin centres from the rafter low end | 100, 1500, 2500, 3900 (drawn 97.5, 1497.5, 2502.5, 3902.5) | M |
| F | Hat purlin "70HAT-40x20x06" | 70 high, 40 top, 20 flanges, 6 lips; 0.9 thick (sheet prints 0.6) | P, B |
| G | Panels on the purlins | each row centred on its purlin pair; pairs are 1400 apart, the panel's hole pitch | M |
| | Panel as drawn | 2382 long, 35 thick, 1134 wide, 25 between panels sideways | M, P |
| H | Side bracing | angle 32x32x3; back column 700 below its top, to the rafter 700 before that column; about 877 hole to hole | M |
| N | Foot | base plate flat 200x200x5 on the block; anchor bolts not shown | P |

### 3.2 Across the table

| | 2x3 | 2x4 | 2x5 |
|---|---|---|---|
| Frames | 2 | 3 | 3 |
| J: column to column | 2180 (derived) | 2320 + 2320 (P) | 2250 + 2250 (P) |
| Purlins in a line | 1 x 3630 | 2 x 2470 lapped 150 on the middle rafter | 2 x 3050 lapped 150 |
| M: purlin line | 3630 | 4790 | 5950 |
| K: purlin end to the end column | 725 (derived) | 75 (P) | 725 (P) |
| Glass, wide (panels 1134, 25 apart) | 3452 | 4611 | 5770 |
| Purlin past the glass, each end | 89 | 89.5 | 90 |
| Glass past the end column centre | 636 | minus 14.5 (column outside the glass) | 635 |
| Blocks cover (300 blocks) | 2480 x 3032 | 4940 x 3032 | 4800 x 3032 |
| Diagonal of one bay, column centres | 3495 | 3584 | 3539 |
| L: rear bracing | 1 x 2440 | 2 x 2575 | 2 x 2500 |
| Rise of the rear bracing, column to column | about 1096 | about 1117 | about 1090 |

The 2x3 top view was not sent. Its column gap is derived two ways that agree: purlin 3630 less K 725 at each
end, as on the 2x5, gives 2180; the 2440 bracing at the rise of the other two (1090 to 1117) gives 2169 to
2183. Both 2180 and 725 carry `derived: true` in the kit until ASK's sheet confirms them.

### 3.4 The panels, by size (makers' sheets, looked up 5 Dec 2026)

| Size L x W x T | Panels | Across on 2x3, 2x4, 2x5 |
|---|---|---|
| 2382 x 1134 x 35 (Adani 30) | Waaree G12R 605, 615, 620, 630; Adani 615, 620, 625, 630; Premier 600, 620 | 3, 4, 5 |
| 2384 x 1303 x 35 | Avaada 720; Reliance 710 HJT (size by the G12 132 cell format, to confirm); Waaree 705 HJT; Waaree 710, 720 DCR | 2, 3, 4 |
| 2278 x 1134 x 35 | Waaree 144 cell 580, 585 | 3, 4, 5 |

The first is the common size: ten of the seventeen watt ratings they named, and the panel ASK draws. All
three have mounting holes 1400 apart, the pitch of the kit's purlin pairs. Panels across a table =
floor((purlin line + 25) / (panel width + 25)). The list is data (`kit.PANELS`, then Settings, Panels we
fit); a plan stores the panel it uses (id, watt, L, W, T).

Two things the drawings show that the PI could not:

- The 2x4's end columns stand at the edge of the glass (K 75), so its blocks need 4940 between walls while
  its glass is 4611. A 2x5 needs less room for its blocks (4800) than a 2x4.
- ASK draws a 2382 panel. With a 2278 panel on the same holes the rows sit 122 apart, not 18. The app takes
  either, and the 1303 wide ones (section 3.4).

### 3.3 Derived numbers (block 300, plate 5)

One frame in its own plane: s on the floor from the front column centre towards the back, z up from the
roof. t = atan((2400 - 1800) / A), u = (cos t, sin t), n = (-sin t, cos t).

```
base   = block h + plate t
R0     = (0, base + 1800 + seat)            rafter top over the front column, seat = 15
at(a, m) = R0 + (a - D) u + m n             a along the rafter from its low end, m above the rafter top
rafter: at(0, 0) to at(4000, 0), 75 deep below
purlin i: centre at(E[i], 0), top at m = 70
row r centre: c0 = (E[0] + E[1]) / 2 = 800, c1 = (E[2] + E[3]) / 2 = 3200
glass of row r: from a = c - PL / 2 to c + PL / 2, underside at m = 70, top at m = 70 + 35
low edge  = at(c0 - PL / 2, 70)             its z is the low edge height, minus its s is glass past the front column
top edge  = at(c1 + PL / 2, 105)            its z is the top edge height, its s minus A is glass past the back column
row gap   = c1 - c0 - PL
```

| Panel length PL | Rows apart | Glass on the rafter | Low edge | Top edge | Past front column | Past back column | Depth on plan |
|---|---|---|---|---|---|---|---|
| 2382 | 18 | -391 to 4391 | 1976 | 3036 | 990 | 956 | 4678 |
| 2278 | 122 | -339 to 4339 | 1987 | 3025 | 940 | 905 | 4577 |

"Past the column" is the furthest point of the glass: at the low end the top corner of the panel frame, at
the high end its bottom corner (issue 2 first gave 983 and 948, the other corners). Over a wall in front
the lowest thing is the rafter, not the glass: with the front blocks against a 130 thick, 700 high wall the
rafter underside is 1,282 above the wall top and the glass ends 710 outside the house.

Rafter underside above the roof: 1918 at its low end, 2047 at the front column, 2347 at mid length. Rafter
top at its high end 2849. So a person walks under the whole table.

The app today (Raised 6 x 8): 7.65 degrees, glass from 1829 to 2438, legs under the glass edges. Against the
kit: tilt 4.7 degrees too flat, top edge about 600 too low, and the glass really runs about 1 m past the
columns at both ends. Units a year change by about 1% (direction factor 0.984 at 7.65, about 0.995 at 12.4).

## 4. The kit as data

Structure stops being `front` and `back` heights. A table names a kit, a steel set and a size; everything
else is derived. The kit sits in Settings (a Kit screen behind the owner's lock) and is copied into each
plan when the plan is made, so an old plan keeps the kit it was drawn with.

```
KITS['prefab-1800-2400'] = {
  label: 'Prefab 6 x 8', rows: 2, portrait: true, source: 'ASK Solar Structures, 5 Dec 2026',
  frame: {
    colFront: 1800, colBack: 2400, rafter: 4000, rafterDeep: 75,
    A: 2732, D: 600, seat: 15,
    E: [100, 1500, 2500, 3900],
    hat: { h: 70, top: 40, flange: 20, lip: 6, t: 0.9 },
    rowsOn: 'purlin pairs',                       // each row centred on its pair
    side: { sec: 'L32x32x3', col: 'back', colDown: 700, rafterBack: 700 },
    plate: [200, 200, 5],
  },
  panelGapX: 25,
  lap: 150,
  sizes: {
    '2x3': { cols: 3, J: [2180],       K: 725, purlin: [3630],       rear: 2440, derived: ['J', 'K'] },
    '2x4': { cols: 4, J: [2320, 2320], K: 75,  purlin: [2470, 2470], rear: 2575 },
    '2x5': { cols: 5, J: [2250, 2250], K: 725, purlin: [3050, 3050], rear: 2500 },
  },
  rear: { top: null, bottom: null },              // bolt heights on the back columns: look only, open
  foot: { anchors: null },                        // open; material list only
  sets: {
    hdg: { label: 'Hot dip', sizes: ['2x3', '2x4', '2x5'],
           column: { sec: 'C150x60x15x2', finish: 'hdg' }, rafter: { sec: 'C75x40x15x2', finish: 'hdg' },
           side: { finish: 'hdg' }, rear: { sec: 'C75x40x15x1.6', finish: 'zam' }, purlin: { finish: 'gal' } },
    zam: { label: 'ZAM', sizes: ['2x3', '2x5'],
           column: { sec: 'C160x60x2', finish: 'zam' }, rafter: { sec: 'C75x40x15x1.6', finish: 'zam' },
           side: { finish: 'hdg' }, rear: { sec: 'C75x40x15x1.6', finish: 'zam' }, purlin: { finish: 'gal' } },
  },
  bolts: { m10: { colTop: 2, braceEnd: 1, purlinOnRafter: 2 }, m8: { panel: 4, purlinJoint: 4 } },   // to confirm
}

plan.solar.structure = { kind: 'prefab', kit: 'prefab-1800-2400', set: 'hdg' | 'zam', civil: { l: 300, w: 300, h: 300 } }
table = { id, ours, on, cx, cy, az, size: '2x3' | '2x4' | '2x5', set, skip: [slots], civil: { h } | null }
```

A value marked derived shows a small "to confirm" mark on the Kit screen. A null that only changes the look
or the list (rear bolt heights, anchors) does not stop the kit from being used; the rear bracing is then
drawn from 300 above the plate on one back column to 300 below the top of the next.

The old shapes (`front`, `back`, `kind: 'raised' | 'low'`, rows, cols) stay for old plans and for "Panels
already there" on a neighbour, and are what the cutting structure will grow from.

Across the table: frames at the J positions about the table's middle; the purlin line centred on the
frames (K each end); the glass centred on the purlin line. Column foot points are fixed by the kit. Nothing
steps aside. Every member becomes an oriented box or its true section with two end points: columns,
rafters, each purlin piece, side bracing per frame, rear bracing per bay, base plates, civil blocks.

### 4.1 Tables for a panel count

Slots: 2x3 six, 2x4 eight, 2x5 ten. For N panels: all mixes of the sizes the steel set has, up to 6 tables,
with total slots at least N and less than one smallest table to spare. Each mix is laid out by the present
search; keep the best by: no shade on 21 Dec in the check hours, then fewest empty slots, then fewest tables,
then the more compact. Empty slots go to the shadier end. The table card lets the executive change one
table's size; "Place all again" runs the choice again.

| Panels | Hot dip | ZAM |
|---|---|---|
| 5 or 6 | 2x3 | 2x3 |
| 7 or 8 | 2x4 | 2x5 with empty places |
| 9 or 10 | 2x5 | 2x5 |
| 11 or 12 | 2x3 + 2x3 | 2x3 + 2x3 |
| 13 or 14 | 2x3 + 2x4 | 2x3 + 2x5 with empty places |
| 15 or 16 | 2x4 + 2x4, or 2x3 + 2x5 | 2x3 + 2x5 |
| 17 or 18 | 2x4 + 2x5 | 2x3 x 3 |
| 19 or 20 | 2x5 + 2x5 | 2x5 + 2x5 |

### 4.2 Civil blocks

300 x 300 x 300 by default: Settings, per plan, and height per table (150 to 600). One under every column,
the column centred on it, the 200 plate on top. A block lifts its column by its height plus the plate. All
columns of a table stand on one level. **A prefab block may not stand on a duct, covered or open, or on a
mumty roof with a column elsewhere:** that is the cutting structure.

## 5. Fit, checked on the steel

In this order; the first failure is the message, with the part, the wall or thing, and the mm.

1. On one flat roof. Every block fully on the slab inside the inner face of the walls, at least `blockGap`
   (0) from them. "Front left block is 40 mm on wall 1."
2. No block on a tank, an AC, pots, a keep free area, a duct, the edge of anything.
3. No steel through anything: columns, rear bracing, side bracing, rafters, purlins against every block
   above the roof, `steelClear` 50.
4. Things under the table: `clearance` 150 below the lowest steel above them at that spot (purlin and
   rafter undersides, not the glass).
5. Walls, each with its own height. Take the outermost steel or glass towards that wall and its lowest
   point over the wall's thickness. At least `clearance` 150 above the wall top: it passes over. Less: the
   glass must keep `wallGap` 300 from the inside face.
6. Outside the house. Glass or steel past the outer face of a wall, where there is no other building:
   **allowed by the geometry, never by a rule, and always told**: amber on the table, the mm in the fit
   line ("Glass 710 mm outside wall 1, 1,282 mm above it"), and the line "Overhang: 710 past wall 1" on the
   design document's summary. Into or over another building's block: red, a failure.
7. Our other tables: no member or glass crossing; purlin ends of two tables side by side may not meet.

The app's own layout ("Place all") never puts glass past the house line. Only a hand move can, and then it
is amber. There is no `overhangMax` setting.

A failed drop offers "Move it to fit": the nearest place within 600 mm where all seven pass. While dragging:
the front blocks snap against a wall (block gap 0), the glass edge snaps to the wall gap line and to the
house line.

The old raised-table behaviours that do not apply to a prefab table: legs stepping aside, lifting over a
room, legs on a room's roof.

### 5.1 Will it fit in a tight place

- **What fits here** (Solar tab, before any table is placed, and from the table card). One list: every size
  the steel set has, for the facing chosen (south by default; chips for east, west and "along the house").
  Each line: Fits with the play in mm, or No with the one reason and the mm ("its blocks need 4,940 across,
  the roof has 4,120"). A tap on a line that fits puts the table at the middle of its largest pocket.
- **How.** For one size and facing: test the table centre on a 50 mm grid over the roof inside the walls
  with checks 1 to 5 and 7 (6 only marks). The centres that pass, joined, are the pockets. Play of a pocket
  = its extent along and across the table's own axes. About 22,000 centres on a 4.4 x 12.8 m roof, each a
  few rectangle tests: well under a second. Where nothing passes, the reason is the check that fails at
  the centre that passes most checks, with its smallest shortfall.
- **Play** drawn as a green patch (the pocket) in the top view, with "play 100 x 250" (the patch: not built yet).
- **Gaps while moving.** The picked table shows four gaps in mm, to the nearest wall or thing each way, for
  the blocks and for the glass; red when a check is broken.
- **A person for scale.** A plain 1700 figure in the 3D view and the side view, switchable, placed beside
  the picked table.
- **Way past.** Where less than 600 is left between a block and a wall or thing, the strip is hatched and
  the check list gets "No way past table 1 on the west side".

### 5.2 Trial on the coordinator's paper roof

His sketch, as read (to be confirmed with him; mm): roof 4380 (east to west) x 12810 (north to south),
parapet 130 thick 700 high; mumty 1710 x 6490, 2300 high, in one corner; a second mumty 1250 x 1370, 2280
high; a chajja 230 x 1520 at 2050; a duct 1200 x 1720, 550 high, on the long wall; two AC units.

Result, by the app's own checks (`layout.fitsHere`, a test in `blocks.test.js`): a 2x3 facing south fits
in exactly one pocket, between the duct and the second mumty, with play 100 east to west and 250 north to
south. A 2x4 and a 2x5 cannot face south: their blocks need 4940 and 4800 and the roof has 4120 between its
walls. Facing east a 2x3 fits only with glass 710 outside the house, and the list says so.

## 6. Draw any shape

One tool for the house outline, a floor, a mumty, a neighbour, a keep free area. It opens in the top view on
the full drawing window. Boxes typed as L x B x H stay as they are; Draw is the second way in ("Box" or
"Draw") and "Draw again" in Shape mode.

### 6.1 The screen

Bottom sheet, the drawing above it never made smaller than today's sheet leaves it:

- A display line: "Wall 4, going up", the number being typed, the unit.
- A pad of four arrows (up, down, left, right on the screen; the view is locked north-up or wall-1-down
  while drawing) with a "Tap" key in the middle.
- The number pad with a unit key (mm, or ft and in) and backspace.
- Slanted, Close shape; Undo in the top bar.

### 6.2 The flow

1. **Start.** A tap on a corner or wall of something already there starts from that point (the present
   snap). A tap in the open asks two numbers, from wall A and from wall B. The house outline starts at its
   own first corner.
2. **Square walls.** Arrow, number, next arrow. The next arrow commits the wall; the pad stays open. The
   wall grows on the drawing as the digits are typed.
3. **Slanted walls.** "Slanted" or the Tap key, then a tap roughly where the wall ends, then its length
   (may be left empty). Both its end corners are marked not square.
4. **Close shape.** Joins the last corner to the first and shows what the last wall comes to, in gold, for
   the tape to confirm.
5. **Undo** removes the last wall. A tap on any wall's number opens its length again.

### 6.3 From a rough drawing to exact corners

A tape cannot measure an angle, so the app never asks for one. It keeps what was typed:

```
block.meas = { len: [{ a, b, L, diag? }], square: [corner indexes] }    // a, b corner indexes; diag: a diagonal
```

- **All corners square** (only arrows used): no solver. Closure check: sum of the walls going right less
  those going left, and up less down. Both within 30 mm: the difference is put on the last wall. More:
  "Walls 1 and 3 differ by 450. Check one, or type a diagonal."
- **Any slanted wall:** corner 0 fixed at (0, 0), wall 1 along +x, so 2n - 3 unknowns for n corners.
  Measurements: each typed length (sigma 10 mm), each typed diagonal (15 mm), each square corner as the
  cosine of its angle (0.004), and the rough drawing as a very weak pull (3000 mm) that only picks the side
  a corner falls on. Levenberg-Marquardt, numeric Jacobian, Gauss elimination. Trial code in appendix A.
- **Too few numbers** (lengths + diagonals + square corners less than 2n - 3): the app asks for exactly one
  more: "Measure corner 1 to corner 3", choosing the diagonal across the first corner that is not square.
  Four sides and one diagonal fix any four sided roof; each further corner needs one more number.
- **Numbers that disagree** (any length missing by more than 15 mm, or a square corner off by more than
  0.5 degrees after the solve): the walls are named with their mm.
- A wall not measured is worked out and shown in gold. One diagonal of the house outline is added to the
  check list ("Diagonal 1 to 3 should read 13,538") even when all corners were taken as square.
- The result is the block's outline as today. Shape mode shows typed numbers in black and worked out ones
  in gold, and accepts a new side or diagonal at any time.

Trial results (appendix A), each from an outline jittered 300 to 500 mm:

| Case | Typed | Result |
|---|---|---|
| Rectangle 4380 x 12810 | 4 sides, corners square | exact in 3 steps; diagonal to check 13538 |
| The same, out of square | 4 sides, diagonal 13480 | corners 90.8 and 89.2 degrees, far wall 180 to one side, 4 steps |
| Trapezium | 3 walls, 2 square corners | slanted wall 4123, 3 steps |
| Any quadrilateral | 4 sides, 1 diagonal, each up to 10 mm off | worst corner 20 mm from the true one, 4 steps |
| L shape | 5 of 6 walls, corners square | missing wall 9000, 4 steps |
| Typing slip, 4830 for 4380 | 4 sides | caught by the closure check; the solver alone leaves 16 mm misses and 0.9 degree corners |

### 6.4 Faster entry everywhere

- **Next key on the pad.** One flow for a box: length, width, height, from wall A, from wall B. The pad
  stays open and the title says which number is being asked. A tank goes in with five numbers.
- **Around the roof by side**, as the coordinator's paper has it: pick a side of the house, then kind
  (building, tree, tank, pole, wall), height, distance from our wall, length along it (default: the whole
  wall). The neighbour block is placed for him.
- **One unit at a time.** The pad shows the unit in force; everything is stored in mm. The paper mixes mm
  and feet on one page; the app cannot.
- Round things stay round blocks. A curved wall is drawn as a few short walls.

## 7. Walls and direction (from issue 1, unchanged)

**House faces** is not removed: Build tab with nothing picked, first tile; `B.direction` sheet with eight
directions, the phone compass, typed degrees; a north-up map picture sets it too. It is too far from where
he looks. To build: a Faces cell on the House card; the north arrow becomes a button for the same sheet;
New plan asks for it as the last step; the front wall carries "Front · S 190°" in the 3D view while the
Build tab is open.

**Each wall its own parapet.** Today `b.par = { h, t }`. New:

```
par: { h, t, hs: [h per edge or null], ts: [t per edge or null] }   // null: the block's h or t; 0: no parapet on that wall
```

`world()` gives `w.par.edges[i] = { h, t }`; the roof inside the walls is the outline inset per edge by that
edge's thickness. Scene: one box per wall, the taller runs through a corner. Shade: one caster per wall. Fit:
check 5 per wall. Screens: House card, Parapet: "All walls", then one row per wall (height, None); in Shape
mode a tap on a wall's number offers Length and Parapet on this wall. Old plans: `hs` absent.

## 8. Drawing the steel

- Members at true size from their sections: lipped channel columns and rafters, hat purlins, angle side
  bracing, C rear bracing, base plates, concrete blocks. One merged mesh per table.
- Three finishes: hot dip (matt grey), ZAM (lighter, satin), galvalume (bright). Bolts are not drawn.
- Fast quality or far away: plain boxes of the same outer size.
- **Steel view:** a third round button with Fit and Top. Glass 25% see-through, blocks numbered (F1, F2,
  B1, B2 by frame from the left seen from the front), for the picked table the block centres from two
  walls, the low and top edge heights, the person.

## 9. Sun and shadow (from issue 1, unchanged)

The sun position is the NOAA formulas (`engine/sun.js`) for place and minute. The error sits in the inputs:

| Input | Today | Moves | Fix |
|---|---|---|---|
| House direction | phone compass, up to 10 degrees | a 9 am December shadow about 460 mm per metre of height | map picture; direction from a shadow, about 1 degree |
| Neighbour height | counted floors, 500 of doubt | its shadow edge about 1.3 m at 9 am in December | measure it |
| The table | 7.65 degrees, top at 2438 | top edge 600 too low | the kit |
| Parapet | one height | shade near a high wall | each wall its own |

- **Direction from a shadow.** A rod held upright, the tip of its shadow marked, two tape lengths from the
  foot to the tip (along wall 1 and square to it). Bearing of the shadow = sun azimuth + 180 at that minute
  and place; `site.faces` follows. 10 mm of tape error on a 1 m shadow is 0.6 degrees.
- **Shadow check.** The app says where the shadow tip of a tall corner falls now, from two walls; the
  executive types what he measures. Within 100 mm: "Shadow matches" on the check list, with the time.
- **Place of the site** from the phone's GPS or the map picture.
- **Sun path** in the 3D view: the day's arc with hour marks, December and June faint.
- The 21 Dec check every 5 minutes; columns and rafters added to the casters. Shade numbers stay from rays.

Sun at Agra (27.18 N, 78.01 E), IST, 21 Dec: 9:00 20.7 up from 132; highest 39.4 at 12:15; 15:00 25.7 up
from 222. 21 Jun highest 86.3.

## 10. The design document

### 10.1 What SolarSquare's file is (14 pages)

Pages 1 to 3 and 14 are marketing. The ten working pages, and ours:

| Their page | Shows | Ours |
|---|---|---|
| Project details | client, ID, kWp, structure type, inverter place, payment, excess cable, "Overhang Possibility", offering, charges, a table of DC, AC, LA, earthing and conduit lengths | the same facts plus panel, steel set, tilt, both edge heights; charges stay in the quotation |
| Top view | a render from above, a callout with panel count, table and height, a compass | the same, every table named |
| Isometric views | two 3D renders with a human figure | the same, with our real steel and blocks |
| Roof dimension | the outline with four side lengths | every wall, each wall's parapet, each thing with L x B x H |
| Shadow object height and distance | neighbours with one height each | each with its height above our roof and its distance |
| TSM view | columns with distances from the walls and one diagonal | every block numbered, from two walls, all bay diagonals |
| Additional images, Side view | front and side with people | side and front to scale with heights, tilt, headroom |
| Structure colour coding | members in colours | members in colours with names and lengths |
| Notes | "no shadow loss", what the client must move | shade shown: 21 Dec at 9, 12, 3 and the Sun score per panel; what the customer must do; signatures |

What theirs does not have and ours does: drawings to one scale with a scale bar; shade as a picture and a
number, not a sentence; an approval page.

### 10.2 Our pages (A4 upright)

| # | Page | Content | From |
|---|---|---|---|
| 1 | Summary | customer, site, date, kW, panels and make, inverter, structure ("Prefab, hot dip, 1 table 2x3"), tilt, low and top edge, "Overhang: none" or the mm, one 3D picture | plan, site form |
| 2 | Top view | north arrow, tables named, panel count, scale bar | top camera |
| 3 | 3D views | two sides, the person | two fixed camera poses |
| 4 | Roof sizes | walls numbered with lengths, each parapet, each thing L x B x H, the check diagonal | world |
| 5 | Around the roof | each shadow object: height above our roof, distance, side | neighbour blocks |
| 6 | Sun and shade | 21 Dec at 9:00, 12:00, 15:00; Sun score on every panel; units a year marked as an estimate | shade engine |
| 7 | Structure plan | blocks numbered, centres from two walls, bay diagonals, members coloured with a key of names and lengths | kit geometry |
| 8 | Side and front | heights, tilt, headroom, gaps to walls, the person; the kit's own side view for this table | kit geometry |
| 9 | Equipment and cables | inverter place, earthing, arrester, DC, AC, earthing, LA cable and conduit lengths | site form |
| 10 | Notes and approval | what the customer must do before we come; notes; two signatures with date | site form |

**Site pack**, for the team, not the customer: the marking sheet (page 7 at a larger scale with block size
and the glass outline dashed) and the material list (columns by length and section, rafters, purlins by
length, bracings by length, bolts once confirmed, plates, blocks and their concrete, panels). Acceptance
test of the list: 8 x 2x5, 8 x 2x4, 20 x 2x3 in hot dip equals the hot dip PI; 10 x 2x5, 20 x 2x3 in ZAM
equals the ZAM PI (structural items exactly; bolts within the spare).

From ASK's sheets into ours: their side view (column lengths, 2732, tilt), top view (purlin lengths, column
gaps, lap) and section table are the content of pages 7 and 8, drawn for the tables on this roof.

### 10.3 Making the PDF on the phone

- Each page is drawn by the app on a canvas, 1654 x 2339 (A4 at 200 dpi): the header (logo, customer, date,
  page n of N) and footer as on today's shared pictures; 3D pictures taken from the present renderer at
  fixed camera poses; sizes and labels drawn in 2D over them with the same projection, so they are sharp.
- Each canvas is saved as JPEG (quality 0.85) and the pages are joined by our own writer: one image per
  page, `DCTDecode`. Trial in appendix B: 27 lines, the file passes `qpdf --check` and opens in pypdf,
  pdfplumber and poppler. About 0.3 MB a page.
- No library. Checked: jsPDF (MIT, 4.2.1 at the time of writing) is the usual choice for web apps but does
  not shape Indic scripts by itself, so Hindi would come out broken; Android's `PdfDocument` exists but
  needs native plugin code. Drawing the page as a picture avoids both: the phone's own text drawing joins
  Hindi letters correctly.
- Share screen: "Design document", ticks per page, English or Hindi, "Also for the team" (marking sheet,
  material list), "Make the PDF". A line says what is still missing for a full document (signature, cable
  lengths, direction not set). The file goes out by the present share path.

## 11. The site form

The coordinator fills a printed two page form today. Page 2 (the sketch) is the plan itself. Page 1 becomes
a Site form on the plan, opened from the customer sheet and from Share:

```
plan.site.form = {
  floors, roofType, slab,                        // 'G+1', 'RCC', slab thickness in mm
  module: { make, wp, count }, inverter: { make, kw, place },
  cable: { dc, ac, earth, la, conduit },         // metres
  battery, dg, nearbyPlant,                      // yes or no
  notes, customerMust: [lines],
  doneBy, doneAt, sign: { staff: png, customer: png, at }
}
```

Structure type, structure height and overhang are not typed: they come from the design. Signatures are
drawn with a finger on a plain pad and stored as small pictures. Everything prints on pages 1, 9 and 10.

Both samples he sent are SolarSquare's own papers (their printed form, their customer's design file). The
format is learned from; nothing of theirs is copied, and their customers' details are not kept in this
project.

## 12. Screens

- **Solar, Structure:** Prefab kit | Cutting (later). Steel: Hot dip | ZAM, one line saying what each is
  made of. Civil block: length, width, height. A read-only line from the kit: tilt, glass from low edge to
  top edge above the roof.
- **Solar, What fits here:** the list of section 5.1, facing chips, "Put the 2x3 there".
- **Table card:** "Table 1 · 2x3 · Hot dip", panels and kW, the fit line with the play, size chips, Faces,
  Block to wall (two walls), Block height, Turn, Leave out panels, Columns (the blocks with their
  distances), Copy, Delete.
- **Round buttons:** Fit, Top, Steel.
- **Build:** Draw beside Box on every add; Around the roof by side; House card with Faces and Parapet wall
  by wall.
- **Share:** Design document, with the site pack.
- **Customer sheet:** Site form.
- **Settings:** Kit (the numbers of section 3 with the side view), civil block, `clearance`, `wallGap`,
  `blockGap`, `steelClear`, walkway 600.

## 13. Maths and libraries

| Need | How | State |
|---|---|---|
| Kit geometry | the formulas of section 3.3 | built: `engine/kit.js` |
| Shape from the tape | closure check; Levenberg-Marquardt on sides, diagonals and known directions | built: `engine/shapefit.js` |
| Fit and play | the checks on a 50 mm grid, per size and facing | built: `layout.fitsHere`; the paper roof is a test |
| Count against the PI | parts per table times tables | built: `kit.bom`, equals both PIs (the list on the screen comes with the papers) |
| Sun and shade | NOAA formulas, rays from every panel | in build 16; real steel added to the casters |
| 3D | the present engine; members from their sections | in build 16 |
| PDF | canvas pages as JPEG, own writer | trial, valid file |

No new library. Everything runs on the phone with no network.

## 14. What is told to him plainly

- Prefab means fixed: on the paper roof one size fits, in one pocket. The app will say no more often than a
  welder would. That is why the cutting structure comes next.
- A document like SolarSquare's is not the goal: theirs states "no shadow loss", ours shows it.
- The design document should be signed before material leaves the store.
- No strength or wind check. The app draws and counts; it does not certify.
- Most accurate depends on direction and neighbour heights more than on the software.

## 15. Open points

Answered on 5 Dec 17:56: the panel (any of theirs, section 3.4), the ZAM column (same holes), the foot
(chemical anchors), the rear bracing (worked out: top bolt 200 below the column top, it falls about 980 to
the next column; two bracings meet high on the middle column).

1. ASK's 2x3 top view, to confirm column gap 2180 and K 725 ("for future keep it"). One number in Settings.
2. Chemical anchors a base plate: taken as 4. Material list only.
3. The 1303 wide panels on purlins cut for 1134 wide ones: 2, 3 and 4 across. If longer purlins are bought
   for them, their length goes into Settings, Structure kit, and the count follows.
4. Waaree 605 to 630 taken as the 2382 long G12R panel (ASK draws 2382). The 2465 long 156 cell panel of
   the same watts is refused by the kit (rows would overlap).
5. Bolts per joint (section 2). Material list only.
6. The paper roof of section 5.2 as read from the sketch.

## 16. Build order and tests

1. **Draw, walls and direction** (needs nothing from him). The Draw tool with the closure check and the
   solver; the Next key; Around the roof by side; each wall its own parapet; Faces on the house card, the
   north arrow and New plan. Tests: the six cases of section 6.3 as engine tests; old plans unchanged; a
   low front wall and a high back wall cast the right shade; finger tests for arrow, number, Close, Undo.
2. **The prefab kit and the fit tools** (needs the panel answer). Kit screen and data, both sets, three
   sizes, civil blocks, derived geometry, the seven checks, What fits here, play, gaps, the person, way
   past, true steel, Steel view. Tests: the numbers of section 3.3 from the formulas; the paper roof gives
   one pocket for the 2x3 and none for the others; a 2x3 with its front blocks against a 700 wall is amber
   with "710 outside"; against a 2200 wall it must stand back; a block on a tank fails with the mm and
   "Move it to fit" finds the place. He tests one 2x3 on a real roof against the tape: block places, top
   edge.
3. **The papers.** Site form, signatures, the design document, the site pack. Tests: the PI acceptance
   test; the PDF passes `qpdf --check` in CI; a Hindi page is compared by eye once. He tests the document
   on one real customer and the list against a real issue from the store.
4. **Sun extras.** Direction from a shadow, shadow check, sun path, 5 minute steps. Test: a stick at a
   known bearing returns that bearing from the engine's own sun. He tests the shadow check on a sunny roof.
5. Later: the cutting structure (free lengths, legs on different levels, stepping aside), then Windows.

## 17. What version 5.1.0 holds (built 5 Dec 2026)

Engine (`www/js/engine/`): `kit.js` (the panels by size, the kit and its sizes, `geom`, `members`, `bom`,
`mixes`), `shapefit.js` (`solve`, `walk`), `plan.js` (settings version 6 with `panels`, `kit`,
`structure.kind 'prefab'`; `parOf` wall by wall; chajjas as `W.extra`, `W.all`), `solar.js` (a table with
`size` is a kit table: `kitLegs`, `checkKit`, `lowOver`, `fits`, `fitText`, `sizesOf`), `layout.js`
(`placeKit`: mixes of sizes, tables packed to a side so the next one finds room, never past the house line;
`fitsHere`), `shade.js` (a caster per wall and per chajja), `geo.js` (`insetEdges`, `clipHalf`). 26 engine
tests.

Screens: Solar (panel by size, Prefab kit with steel set and civil block, What fits, the kit table card with
its fit line, block distances, columns list for the mason), the scene (real steel, walls of their own
height, chajja slabs, Steel view), Build (House faces on the house card and the north arrow, Parapet wall
by wall, Chajja on any walls of any building, Draw), `draw.js` (arrows and pad on the tray, slanted walls
by a tap, Close, the questions it asks), New plan (direction chips, "Start and draw the outline"),
`kitui.js` (Settings: Panels we fit, Structure kit, table sizes, anchors), Settings rows for the structure
and civil block of a new plan. Finger tests: the panels flow on the kit, and a `kit` flow of 20 checks.

A plan made before 5.1 keeps its cut structure (raised or low) and opens as it was; its Structure sheet
offers the kit. Settings kept from before move the structure of a new plan to the kit once.

**5.1.1 (5 Dec 2026, night), after Bharat's "use proper terms and headings, no AI slop lines":** every
label of the new screens was reworded, so the labels quoted in sections 1 to 16 above are the 5.1.0 ones.
The table of old and new labels is in `claude/roof-planner-5.1-kit-build.md` (project doc). In short:
What fits is **Fit check**, play is **margin**, a table size is a **set**, Panels we fit is **Panel
models**, glass outside a wall is **overhang**, Place again is **Auto layout**, Leave out panels is
**Remove panels**, Panels already there is **Existing panels**. Also new in 5.1.1: `plan.solar.sets` (Solar,
**Sets**: the combination of sets picked by hand, tried first by `placeKit`; a new size, panel or material
clears it); a table can leave more than one column of places empty (3 panels on a 3 kW set); the card of
Existing panels is plain (columns, rows, two heights, facing; shade only).

**5.2.0 (5 Dec 2026):** the design document of section 10 is built (`www/js/doc.js`: eleven pages, preview,
PDF by our own writer, Project details in place of the site form, which Bharat keeps on paper), sets joined
by their purlins (`K.sizeOf('2x3+2x3')`, `K.options`), tree shapes and towers with partial shade, the guide
with worked examples. `roof/CLAUDE.md` is the handover and the place to look first.

Not built yet, in this order: the site pack (marking sheet, material list; the site form is dropped);
the person for scale and the way past check (5.1); typing a side or a diagonal later in Shape with the
solver; direction from a shadow, shadow check, sun path, 5 minute steps, steel in the shade casters
(section 9); the cutting structure.

## Appendix A. Shape from the tape, trial code

The first trial, kept for the record. The app's own version is `www/js/engine/shapefit.js`: the same fit,
with the walls drawn by arrows held to their directions (`rel`) in place of square corners.

```js
function solve(rough, meas, opt) {
  const n = rough.length, o = Object.assign({ sLen: 10, sDiag: 15, sSq: 0.004, sDraw: 3000 }, opt || {});
  const pack = (P) => [P[1][0]].concat(...P.slice(2).map((p) => [p[0], p[1]]));
  const unpack = (v) => { const P = [[0, 0], [v[0], 0]]; for (let i = 2; i < n; i++) P.push([v[1 + (i - 2) * 2], v[2 + (i - 2) * 2]]); return P; };
  const a0 = Math.atan2(rough[1][1] - rough[0][1], rough[1][0] - rough[0][0]), ca = Math.cos(-a0), sa = Math.sin(-a0);
  const R = rough.map((p) => { const x = p[0] - rough[0][0], y = p[1] - rough[0][1]; return [x * ca - y * sa, x * sa + y * ca]; });
  const res = (v) => {
    const P = unpack(v), r = [];
    for (const m of meas.len) r.push((Math.hypot(P[m.b][0] - P[m.a][0], P[m.b][1] - P[m.a][1]) - m.L) / (m.diag ? o.sDiag : o.sLen));
    for (const i of meas.square) {
      const p = P[(i + n - 1) % n], q = P[i], t = P[(i + 1) % n], ux = p[0] - q[0], uy = p[1] - q[1], wx = t[0] - q[0], wy = t[1] - q[1];
      r.push((ux * wx + uy * wy) / (Math.hypot(ux, uy) * Math.hypot(wx, wy)) / o.sSq);
    }
    const v0 = pack(R); for (let i = 0; i < v.length; i++) r.push((v[i] - v0[i]) / o.sDraw);
    return r;
  };
  let v = pack(R), lam = 1e-3, r = res(v), cost = r.reduce((a, b) => a + b * b, 0), it = 0;
  for (; it < 200; it++) {
    const m = v.length, J = [];
    for (let j = 0; j < m; j++) { const h = 1e-3 * Math.max(1, Math.abs(v[j]) * 1e-3), w = v.slice(); w[j] += h; const r2 = res(w); J.push(r2.map((x, k) => (x - r[k]) / h)); }
    const A = [], g = [];
    for (let i = 0; i < m; i++) { A.push([]); g.push(-J[i].reduce((a, x, k) => a + x * r[k], 0)); for (let j = 0; j < m; j++) A[i].push(J[i].reduce((a, x, k) => a + x * J[j][k], 0)); }
    let done = false;
    for (let tries = 0; tries < 12; tries++) {
      const M = A.map((row, i) => row.map((x, j) => x + (i === j ? lam * (A[i][i] + 1e-9) : 0))), b = g.slice();
      for (let i = 0; i < m; i++) {
        let p = i; for (let k = i + 1; k < m; k++) if (Math.abs(M[k][i]) > Math.abs(M[p][i])) p = k;
        [M[i], M[p]] = [M[p], M[i]]; [b[i], b[p]] = [b[p], b[i]];
        for (let k = i + 1; k < m; k++) { const f = M[k][i] / M[i][i]; for (let j = i; j < m; j++) M[k][j] -= f * M[i][j]; b[k] -= f * b[i]; }
      }
      const d = new Array(m); for (let i = m - 1; i >= 0; i--) { let sum = b[i]; for (let j = i + 1; j < m; j++) sum -= M[i][j] * d[j]; d[i] = sum / M[i][i]; }
      const w = v.map((x, i) => x + d[i]), r2 = res(w), c2 = r2.reduce((a, x) => a + x * x, 0);
      if (c2 < cost) { const step = Math.max(...d.map(Math.abs)); v = w; r = r2; done = cost - c2 < 1e-12 || step < 1e-4; cost = c2; lam = Math.max(lam / 5, 1e-9); break; }
      lam *= 5; if (tries === 11) done = true;
    }
    if (done) break;
  }
  const P = unpack(v), miss = meas.len.map((m) => Math.hypot(P[m.b][0] - P[m.a][0], P[m.b][1] - P[m.a][1]) - m.L);
  return { P, miss, it, free: 2 * n - 3, known: meas.len.length + meas.square.length };
}
```

`rough`: corners as tapped, mm. `meas.len`: `{ a, b, L, diag }` with corner indexes; `meas.square`: indexes
of the corners taken as square. Returns the corners, the miss of every length, the steps taken.

## Appendix B. The PDF writer, trial code

Not app code. Node buffers here; on the phone the same with `Uint8Array` and a `Blob`.

```js
function jpegSize(b) { let i = 2; while (i < b.length) { if (b[i] !== 0xff) throw new Error('bad jpeg'); const m = b[i + 1], len = b.readUInt16BE(i + 2); if (m >= 0xc0 && m <= 0xc2) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)]; i += 2 + len; } throw new Error('no size'); }
function pdf(jpegs, title) {
  const W = 595.28, H = 841.89, parts = [], offs = [];
  let pos = 0;
  const put = (x) => { const b = Buffer.isBuffer(x) ? x : Buffer.from(x, 'latin1'); parts.push(b); pos += b.length; };
  const obj = (n, body, stream) => { offs[n] = pos; put(n + ' 0 obj\n' + body + '\n'); if (stream) { put('stream\n'); put(stream); put('\nendstream\n'); } put('endobj\n'); };
  put('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n');
  const n = jpegs.length, kids = jpegs.map((_, i) => (3 + i * 3) + ' 0 R').join(' ');
  obj(1, '<< /Type /Catalog /Pages 2 0 R >>');
  obj(2, '<< /Type /Pages /Count ' + n + ' /Kids [' + kids + '] >>');
  jpegs.forEach((j, i) => {
    const [w, h] = jpegSize(j), p = 3 + i * 3, content = 'q ' + W + ' 0 0 ' + H + ' 0 0 cm /Im0 Do Q';
    obj(p, '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ' + W + ' ' + H + '] /Resources << /XObject << /Im0 ' + (p + 1) + ' 0 R >> >> /Contents ' + (p + 2) + ' 0 R >>');
    obj(p + 1, '<< /Type /XObject /Subtype /Image /Width ' + w + ' /Height ' + h + ' /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length ' + j.length + ' >>', j);
    obj(p + 2, '<< /Length ' + content.length + ' >>', content);
  });
  const info = 3 + n * 3; obj(info, '<< /Title (' + title + ') /Producer (ST Green Roof Planner) >>');
  const xref = pos, count = info + 1;
  put('xref\n0 ' + count + '\n0000000000 65535 f \n'); for (let i = 1; i < count; i++) put(String(offs[i]).padStart(10, '0') + ' 00000 n \n');
  put('trailer\n<< /Size ' + count + ' /Root 1 0 R /Info ' + info + ' 0 R >>\nstartxref\n' + xref + '\n%%EOF\n');
  return Buffer.concat(parts);
}
```

The title must be plain ASCII without brackets, or be escaped, before it goes into the Info object.
