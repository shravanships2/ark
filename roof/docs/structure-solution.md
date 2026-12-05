# Roof Planner 5: the Structure solution (prefab kit, hot dip and ZAM)

Written 5 Dec 2026. Status: **SOLUTION ONLY, NO CODE.** Bharat said: "don't code yet provide me the best
solution for this prepare for everything ui or measurements or engine etc everthing smartly ... just leave
the code for now". Building starts when he says "build". The page he reads, with the drawings and a slider
he can move, is the artifact "Roof Planner Structures" (https://claude.ai/artifact/12s3wQ2eVUP9URrX5iZ8Wq).
This file is the same solution in the detail the builder needs. It builds on `blocks-solution.md`
(version 5.0.0, build 16).

## 1. What Bharat asked (5 Dec 2026)

After trying build 16 ("now it works better the panels and all"):

1. "the house face angle is removed like how do we make the house face like before".
2. "we can adjust the height of parapet but we can't adjust the height of a single parapet i want that too".
3. Work on the structure now. "simulate the real world": the most accurate shadow and sun path, and
   measurement wise "looking exactly like it will look if we go by these measurement in real house".
4. Start with the prefabricated kit ("our pre gi"), in two steel sets, hot dip and ZAM. He sent two PIs for
   the measurements. "don't focus on mid clamp". The cutting structure comes later.
5. His description: 3 kW is 4 columns, 2 rafters, 4 hat purlins, 1 rear bracing (ZAM), 2 side bracings (hot
   dip). Hot dip set: columns, rafters and side bracing hot dip, rear bracing ZAM, purlin galvalume. ZAM set:
   columns, rafters and rear bracing ZAM, side bracing hot dip, purlin galvalume. SS 304 nuts and bolts,
   "i guess 3 types".
6. Civil work: a 300 mm square block, 300 mm high, under the columns. Changeable in settings.
7. "in some cases wall is smaller and the columns is beside wall, the fronts columns, maybe the structure
   will overflow from the parapet right if the simulation is good??"
8. "if you have any questions ask me, any confusion don't hallucinate".

## 2. The two PIs

Party ST Green. Tables on each PI and the items, as sent.

| Item | Hot dip PI | ZAM PI |
|---|---|---|
| Tables | 2x5: 8, 2x4(B): 8, 2x3: 20 | 2x5: 10, 2x3: 20 |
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

### 2.1 Parts per table (worked out, exact)

Dividing each quantity by the tables on the same PI leaves one answer:

| Table | Panels | Columns | Rafters | Purlins | Side bracing | Rear bracing |
|---|---|---|---|---|---|---|
| 2x3 | 6 | 2 x 1800 + 2 x 2400 | 2 | 4 x 3630 | 2 | 1 x 2440 |
| 2x4(B) | 8 | 3 x 1800 + 3 x 2400 | 3 | 8 x 2470 (two in a line) | 3 | 2 (2500 or 2575, open) |
| 2x5 | 10 | 3 x 1800 + 3 x 2400 | 3 | 8 x 3050 (two in a line) | 3 | 2 x 2500 (ZAM PI) |

Check, hot dip: 8, 8, 20 tables give columns 88 + 88, purlins 64 (2470), 64 (3050), 80 (3630), rafters 88,
side bracing 88, rear bracing 52 (20 + 16 + 16). ZAM: 10, 20 tables give 70 + 70, 80, 80, 70, 70, 40. Both
PIs to the piece, and it matches his own words for 3 kW. This is the acceptance test of the material list
(section 9).

Open on the rear bracing: 2440 is the 2x3. The ZAM PI gives 2500 to the 2x5 (20 pcs for 10 tables). Then
2575 would be the 2x4(B) on the hot dip PI, which is odd (a shorter purlin half, a longer bracing), so it is
asked, not assumed.

### 2.2 Bolts (a reading, to be confirmed)

M10: 2 at each column top, 1 at each end of a bracing (side and rear), 2 where a purlin crosses a rafter.
M8: 4 per panel, 4 at each purlin joint. That gives 1336 M10 and 1312 M8 for the hot dip PI (ordered 1400
and 1350, 4.8% and 2.9% spare) and 1060 and 1040 for ZAM (ordered 1100 and 1100, 3.8% and 5.8% spare). It
fits both PIs but other counts could too. Ask for the count per joint. He mentioned a third bolt type: not
on the PI, perhaps the anchor bolt at the foot.

### 2.3 What follows from the lengths alone

Panel 580 W, 2278 x 1134, 20 between panels (the app default; to confirm for this kit).

- Up the slope: 2 x 2278 + 20 = 4576. The rafter is 4000. So the glass passes the rafter by 288 at each end
  if centred, and both columns bolt inside the rafter.
- Rise between the column tops is 600. Along the rafter the columns are at most 4000 apart, so
  sin(tilt) >= 600 / 4000: **tilt is at least 8.63 degrees.** With the columns A apart on the floor,
  tan(tilt) = 600 / A: 2000 gives 16.7, 2400 gives 14.0, 2800 gives 12.1, 3200 gives 10.6.
- The app today (Raised 6 x 8): low edge 1829, high edge 2438 at the edges of the glass, legs under the
  edges, tilt asin(609 / 4576) = 7.65 degrees. That is not this kit.
- Width: 3 panels are 3442, the purlin is 3630: 94 past the glass at each end if centred. 4 panels are
  4596, two purlins are 4940: 172 each end. 5 panels are 5750, two purlins are 6100: 175 each end.
- A rear bracing that runs from one back column to the next is longer than the gap it crosses. So the back
  columns of a 2x3 stand less than 2440 apart and its purlin passes each end column by more than 595; on the
  2x5 less than 2500 apart, more than 550 past.
- If the panels bolt through their own holes 1400 apart (a common pattern, not from the PI), the four
  purlins sit 3698 apart first to last, which leaves 151 of the 4000 rafter past each outer purlin. That
  the rafter length suits this is a hint, no more.

Example numbers used on the page until the kit is measured (rafter top level with the column tops, rafter
centred on the two columns, panels centred on the rafter, purlin 50 high, panel frame 35, block 300):

| A | Tilt | Low edge above roof | Top edge above roof | Glass past the front column | Depth on plan |
|---|---|---|---|---|---|
| 2000 | 16.7 | 1790 | 3139 | 1206 | 4383 |
| 2400 | 14.0 | 1894 | 3037 | 1032 | 4439 |
| 2800 | 12.1 | 1969 | 2963 | 848 | 4474 |
| 3200 | 10.6 | 2027 | 2905 | 658 | 4498 |
| 3600 | 9.5 | 2073 | 2860 | 465 | 4514 |

So the top edge is 400 to 700 higher than the app's 2438 (at least about 300 with the column standing on a
300 block), and the glass runs 0.5 to 1.2 m past the front columns. With the front blocks against a 150
wall of 900, at A = 2400: the glass passes the inside of the wall by 882, is 732 outside the house, 1177
above the wall top. His question 7: yes, and the app must show it.

Units a year: the engine's direction factor is 0.984 at 7.65 degrees facing south and 0.994 to 1.002 at
11 to 17 degrees, so about 1% more.

## 3. The measuring sheet (asked of Bharat, not guessed)

The PI gives lengths, not hole places. Needed from the fabricator's drawing, or from one 2x3 and one 2x5
stood on a flat floor:

| | Measure | Decides |
|---|---|---|
| A | Front column to back column, centre to centre, on the floor | Tilt, depth |
| B, C | Floor to the top of the rafter at the front column and at the back column | Tilt exactly, every height |
| D | Low end of the rafter to the front column, along the rafter | Glass past the columns |
| E1 to E4 | Low end of the rafter to each purlin, along the rafter | Where the panels sit |
| F | Height of the hat purlin, width of its top | Glass above the rafter |
| G | Low edge of the panel to the first purlin; bolted through the panel holes or clamped | Where the glass starts |
| H | Side bracing: length, angle size, bolt on the column (height, which column), bolt on the rafter | Clearance under the table |
| J | Back column to back column, centre to centre: 2x3; 2x4(B) end to middle; 2x5 end to middle | Every block place |
| K | End of the purlin to the centre of the end column | Side clearance, tables side by side |
| L | Rear bracing: height of its top bolt and its bottom bolt; on three columns, which way the two run | Drawn true, clearance behind |
| M | Two purlins on the middle rafter: end to end or lapped, and by how much | Purlin line length |
| N | Column foot: base plate size and thickness, anchor bolts; or cast into the block and how deep | Height above the roof, civil work |

A, B, C, D, J, K, N decide fit and shade. The rest decide the look and the material list.

Short questions: what (B) means in 2x4(B); which rear bracing on which table; is there a ZAM 2x4; are 1800
and 2400 the only prefab columns; which panel goes on this kit; is the third bolt the anchor bolt.

## 4. Small things first: direction and one wall's parapet

### 4.1 House faces

Not removed. Build tab with nothing picked, first tile "House faces": eight directions, phone compass, type
the degrees; a north-up map picture sets it too. A new plan has `site.faces = null` and works with 180 until
set. It is too far from where he looks (the house card, beside Parapet). To build:

- A Faces cell on the House card (kind house), opening `B.direction`.
- The north arrow (`#north`) becomes a button opening the same sheet.
- New plan asks for it as the last step (may be skipped, the tile then stays gold).
- The front wall carries a label in the 3D view when the Build tab is open: "Front · S 190°".
- A fourth way: from a shadow (section 8).

Asked back: whether he meant something else, for example typing the angle of a slanted wall.

### 4.2 Each wall its own parapet

Today `b.par = { h, t }`, one height for all walls of a block. New:

```
par: { h, t, hs: [h per edge or null], ts: [t per edge or null] }   // null: the block's h or t; 0: no parapet on that wall
```

- `world()`: `w.par.edges[i] = { h, t }` for each edge of the outline. `w.inner` (the roof inside the walls)
  is the outline inset per edge by that edge's thickness (0 where there is no wall).
- Scene: one box per wall with its own height; where two walls of different height meet, the taller one
  runs through the corner.
- Shade: one caster quad pair per wall with its own height.
- Fit: each wall's own height decides whether steel and glass may pass over it (section 6).
- Screens: House card, Parapet: "All walls" on top, then one row per wall (height, None). Thickness chips
  115, 150, 230, or per wall. In Shape mode a tap on a wall's number offers Length and Parapet on this wall.
- Old plans: `hs` absent, every wall takes `h`.

## 5. The kit model

Structure stops being `front` and `back` heights. A table names a kit, a steel set and a size; everything
else is derived.

### 5.1 Data

```
KITS['prefab-1800-2400'] = {
  label: 'Prefab 6 x 8', rows: 2, portrait: true,
  frame: {                         // one column pair with its rafter; all mm; letters of the measuring sheet
    colFront: 1800, colBack: 2400, rafter: 4000,
    A: null,                       // front column to back column on the floor
    B: null, C: null,              // floor to rafter top at the front and at the back column
    D: null,                       // rafter low end to the front column, along the rafter
    E: [null, null, null, null],   // rafter low end to each purlin
    F: { h: null, top: null },     // hat purlin
    G: null,                       // panel low edge to the first purlin
    side: { len: null, sec: null, col: 'back', colAt: null, rafterAt: null },   // H
  },
  sizes: {
    '2x3':  { cols: 3, frames: 2, J: null, K: null, purlin: [3630],       rear: [{ len: 2440 }] },
    '2x4B': { cols: 4, frames: 3, J: null, K: null, purlin: [2470, 2470], rear: [{ len: null }, { len: null }] },
    '2x5':  { cols: 5, frames: 3, J: null, K: null, purlin: [3050, 3050], rear: [{ len: 2500 }, { len: 2500 }] },
  },
  rear: { top: null, bottom: null, pattern: null },   // L
  lap: null,                                           // M
  foot: { type: null, plate: [null, null, null], depth: null },   // N
  sets: {
    hdg: { label: 'Hot dip', sizes: ['2x3', '2x4B', '2x5'],
           column: { sec: 'U150x60x2', finish: 'hdg' }, rafter: { sec: 'C75x40x15x2', finish: 'hdg' },
           side: { finish: 'hdg' }, rear: { sec: 'C75x40x15x1.6', finish: 'zam' }, purlin: { sec: 'HAT', finish: 'gal' } },
    zam: { label: 'ZAM', sizes: ['2x3', '2x5'],
           column: { sec: 'U160x60x2', finish: 'zam' }, rafter: { sec: 'C75x40x15x1.6', finish: 'zam' },
           side: { finish: 'hdg' }, rear: { sec: 'C75x40x15x1.6', finish: 'zam' }, purlin: { sec: 'HAT', finish: 'gal' } },
  },
  bolts: { m10: { colTop: 2, braceEnd: 1, purlinOnRafter: 2 }, m8: { panel: 4, purlinJoint: 4 } },   // to confirm
}
```

The kit sits in Settings (a Kit screen, owner's lock) and is copied into each plan when the plan is made, so
an old plan keeps the kit it was drawn with. A kit with a null it needs cannot be chosen: the app says which
letter is missing. No silent defaults.

```
plan.solar.structure = { kind: 'prefab', kit: 'prefab-1800-2400', set: 'hdg' | 'zam', civil: { l: 300, w: 300, h: 300 } }
table = { id, ours, on, cx, cy, az, size: '2x3' | '2x4B' | '2x5', set, skip: [slots], civil: { h } | null }
```

The old shapes (`front`, `back`, `kind: 'raised' | 'low'`, rows, cols) stay for old plans and for "Panels
already there" on a neighbour, and are what the cutting structure will grow from.

### 5.2 Derived geometry

One frame in its own plane: s on the floor from the front column towards the back, z up from the top of the
block (or the floor the column stands on).

```
tilt  = atan((C - B) / A)
u = (cos tilt, sin tilt), n = (-sin tilt, cos tilt)
R0    = (0, B)                                 rafter top over the front column
rafter top from R0 - D u to R0 + (4000 - D) u, 75 deep below it
purlin i centre = R0 + (E[i] - D) u, top at + F.h n
glass underside starts at R0 + (E[0] - D - G) u + F.h n, runs 4576 along u; the panel frame adds 35 along n
low edge height  = block h + that point's z;  top edge height = block h + z of the far corner of the frame
```

Across the table: frames at the J positions about the middle; the purlin line centred unless K says
otherwise; the glass centred on the purlin line. Column foot points, in the table's own frame, are fixed by
the kit: front and back column of each frame. Nothing steps aside.

Every member becomes an oriented box (or its true section) with two end points: columns, rafters, purlins
(each piece), side bracing per frame, rear bracing per bay, base plates, civil blocks.

### 5.3 Choosing tables for a panel count

Slots: 2x3 six, 2x4B eight, 2x5 ten. For N panels: all mixes of the sizes the steel set has, up to 6 tables,
with total slots >= N and fewer than one smallest table to spare. Each mix is laid out by the present search
(sunniest roof, the present direction rules); keep the best by: no shade on 21 Dec in the check hours, then
fewest empty slots, then fewest tables, then the more compact. Empty slots go to the shadier end. The table
card lets the executive change one table's size; "Place all again" re-runs the choice.

| Panels | Hot dip | ZAM |
|---|---|---|
| 5 or 6 | 2x3 | 2x3 |
| 7 or 8 | 2x4B | 2x5 with empty places |
| 9 or 10 | 2x5 | 2x5 |
| 11 or 12 | 2x3 + 2x3 | 2x3 + 2x3 |
| 13 or 14 | 2x3 + 2x4B | 2x3 + 2x5 with empty places |
| 15 or 16 | 2x4B + 2x4B, or 2x3 + 2x5 | 2x3 + 2x5 |
| 17 or 18 | 2x4B + 2x5 | 2x3 x 3 |
| 19 or 20 | 2x5 + 2x5 | 2x5 + 2x5 |

### 5.4 Civil blocks

300 x 300 x 300 by default: Settings, per plan, and height per table (150 to 600). One under every column,
the column centred on it. A block lifts its column by its height when the foot is a plate on top; when the
column is cast in (N), by block height less the cast depth. All columns of a table stand on one level: a
prefab table cannot have a leg on the mumty and a leg on the roof (that is the cutting structure). On a
covered duct (tattar) the column stands without a block, the material list marks "special footing" (how he
fixes it is asked).

## 6. Fit, checked on the steel

In this order; the first failure is the message, with the part, the wall or thing, and the mm.

1. On one flat roof. Every block fully on the slab inside the inner face of the walls, at least
   `blockGap` (0) from them. "Front left block is 40 mm on wall 1."
2. No block on a tank, an AC, pots, a keep free area, an open duct, the edge of anything.
3. No steel through anything: columns, rear bracing (the plane between back columns), side bracing (in each
   frame), rafters, purlins against every block above the roof, `steelClear` 50.
4. Things under the table: `clearance` 150 below the lowest steel above them at that spot (purlin and rafter
   undersides, not the glass).
5. Walls, per wall with its own height. Take the outermost steel or glass towards that wall and its lowest
   point over the wall's thickness. If that point is at least `clearance` above the wall top: it may pass
   over. Otherwise it must keep `wallGap` 300 from the inside face.
6. Outside the house: where glass or steel passes the outer face. Never into or over another building's
   block (hard). On an open side up to `overhangMax` (asked; default 600), shown as an amber note with the
   mm, not a failure.
7. Our other tables: no member or glass crossing; purlin ends of two tables side by side may not meet
   (their gap comes from K). Shade of one table on another is the layout's job and the Sun tab's warning.

A failed drop offers "Move it to fit": the nearest place within 600 mm where all seven pass. While
dragging: the front blocks snap against a wall (block gap 0), the glass edge snaps to the wall gap line and
to the outer face of a low wall. The live line under the 3D view reads "Fits. Glass 732 outside wall 1,
1,177 above it".

The old raised-table behaviours that do not apply to a prefab table: legs stepping aside, lifting over a
room, legs on a room's roof.

## 7. Drawing

- Members at true size from their sections: channel columns, lipped C rafters and rear bracing, hat
  purlins, angle side bracing; base plates; concrete blocks with a small chamfer. One merged mesh per table.
- Three steel finishes: hot dip (matt grey), ZAM (lighter, satin), galvalume (bright). Bolts are not drawn.
- Fast quality or far away: plain boxes of the same outer size.
- Steel view: a third round button under Fit and Top. Glass 25% see-through, blocks numbered (F1, F2, B1,
  B2, by frame from the left seen from the front), for the picked table the block centres dimensioned from
  two walls and the low and top edge heights.

## 8. Sun and shadow

The sun position is already the NOAA formulas (`engine/sun.js`) for place and minute; its error is far
below the measuring. Where the error sits today, largest first, and the fix:

| Input | Today | Moves | Fix |
|---|---|---|---|
| House direction | phone compass, up to 10 degrees | a 9 am December shadow by about 460 mm per metre of height | north-up map picture; direction from a shadow, about 1 degree |
| Neighbour height | counted floors, 500 of doubt | its shadow edge by about 1.3 m at 9 am in December | measure; laser meter later |
| The table | 7.65 degrees, top at 2438 | top edge 400 to 700 too low | the kit |
| Parapet | one height | shade near a high wall | each wall its own height |

To build:

- **Direction from a shadow.** A straight rod held upright (the phone as a level), the tip of its shadow
  marked; two tape lengths from the foot to the tip, along wall 1 and square to it. The shadow points away
  from the sun: bearing of the shadow = sun azimuth + 180 at that minute and place; the angle of the shadow
  to wall 1 comes from the two lengths; `site.faces` follows. 10 mm of tape error on a 1 m shadow is 0.6
  degrees. Needs sun and a shadow of 500 mm or more; the tool says so otherwise.
- **Shadow check.** The reverse: the app picks a tall corner on our roof (the mumty), says where its shadow
  tip falls now from two walls; the executive types what he measures. Within 100 mm: the check list line
  "Shadow matches" is ticked and stored with the time. Otherwise it names the likely cause (direction, the
  height of that block).
- **Place of the site** from the phone's GPS or the map picture, stored on the plan (`site.lat`, `site.lon`
  exist; only Settings fills them today).
- **Sun path** in the 3D view: the arc of the chosen day over the site with hour marks and the sun on it,
  the December and June arcs faint.
- **Finer steps**: the 21 Dec check every 5 minutes; columns and rafters added to the casters.
- Shade numbers stay from rays, never from the picture.

Sun at Agra (27.18 N, 78.01 E), IST, 21 Dec: 9:00 20.7 up from 132; highest 39.4 at 12:15; 15:00 25.7 up
from 222. 21 Jun highest 86.3.

## 9. What goes out

- **Marking sheet** (Share): a picture for the mason. Top view: walls numbered, every block a numbered
  square, its centre from two walls in mm, block size, both diagonals of the table to check square, the
  glass outline dashed with the mm it passes any wall. Below it the side view with block top level, column
  lengths (front 1800, back 2400), low and top edge heights. Hindi labels asked.
- **Material list** (Share): per table and in total, as a picture and as text for WhatsApp: columns by
  length and section, rafters, purlins by length, side bracing, rear bracing by length, bolts (once
  confirmed), base plates, civil blocks and their concrete in cubic metres, panels.
  **Acceptance test:** given 8 x 2x5, 8 x 2x4B, 20 x 2x3 in hot dip the list equals the hot dip PI; given
  10 x 2x5, 20 x 2x3 in ZAM it equals the ZAM PI (structural items exactly; bolts within the spare).
- The WhatsApp message and the check list name the structure: "Prefab, hot dip, 1 table 2x3".

## 10. Screens

- **Solar, Structure:** Prefab kit | Cutting (later). Steel: Hot dip | ZAM, with one line saying what each
  is made of. Tables the app may use: 2x3, 2x4 (B), 2x5 (only what the set has). Civil block: length,
  width, height. A read-only line from the kit: tilt, glass from low edge to top edge above the roof.
- **Table card:** "Table 1 · 2x3 · Hot dip", panels and kW, the fit line, size chips, Faces, Block to wall
  (two walls), Block height, Turn, Leave out panels, Columns (the list of blocks with their distances),
  Copy, Delete.
- **Steel view** button; **Share:** Marking sheet, Material list.
- **Settings:** Kit (the measuring sheet as a form, with the side view and its letters), civil block,
  over-the-wall rules (`clearance`, `overhangMax`, `blockGap`), as numbers with the same pad.
- **House card:** Faces, Parapet wall by wall.

## 11. Decisions asked, with the default

1. Glass past the outside of a wall: 0 where a neighbour's building touches that wall; up to 600 on an
   open side, amber.
2. A block touching the wall: allowed (0).
3. A column on the tattar: no block, marked special footing.
4. Empty places on a table: allowed, at the shadier end.
5. Gap between two tables side by side: as small as the purlin ends allow (from K).
6. Marking sheet in Hindi too: English first.

Told to him plainly: most accurate depends on direction and neighbour heights more than on the software;
glass outside the house line is a wind and neighbour question; prefab means the app will say "does not fit
here" more often; no strength or wind check.

## 12. Build order and tests

1. **Walls and direction** (needs nothing from him): each wall its own parapet; Faces on the house card,
   the north arrow, New plan; direction from a shadow; place from the phone. Tests: old plans unchanged;
   a low front wall and a high back wall cast the right shade; the shadow maths against the engine's own
   sun (a stick at a known bearing returns that bearing).
2. **The prefab kit** (needs the measuring sheet): Kit screen and data, both sets, three sizes, civil
   blocks, derived geometry, the seven fit checks, table choice, true steel, Steel view. Tests: the numbers
   of section 2.3 from the formulas; a 2x3 against a 900 wall passes over it, against a 2200 wall keeps 300;
   a block on a tank fails with the mm and "Move it to fit" finds the place; finger tests for size chips
   and dragging against a wall. He tests one 2x3 on a real roof against the tape: block places, top edge.
3. **Site work**: marking sheet, material list (the PI acceptance test), sun path, shadow check, 5 minute
   steps. He tests the list against a real issue from the store.
4. Later: the cutting structure (free lengths, legs on different levels, stepping aside), then Windows.
