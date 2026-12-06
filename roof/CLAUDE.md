# Roof Planner: handover

Everything needed to continue this app from a new thread: what it is, who it is for, how the owner wants
the work done, where every part is, every feature, the rules of the engine, what is decided, what is open,
what comes next.

**Read this file first. Update it with every build**: the version line, section 5 for a new or changed
feature, section 10 for a decision, sections 11 and 12 for what is open and what is next. The same text is
kept in the Claude project "STG" as `claude/roof-planner-handover.md`; write it there after each change here.
(`claude/roof-planner-app.md` in that project describes version 5.0 only.)

Version now: **5.3.0** (6 Dec 2026). Branch `roof-planner`, folder `roof/`.

## 1. What it is

A phone app (Android) for ST Green Energy, a rooftop solar installer in Agra. The site executive stands on
the customer's roof, builds the house and everything around it as blocks in 3D with sizes in millimetres,
lets the app place the panels on the company's prefabricated structure, sees the sun and the shade worked
out from the geometry, and shares a design document (PDF) from the phone.

The goals behind it, in the owner's words: the business should run on systems, not on people; and the
customer experience must beat SolarSquare at every stage. For this app that means:

1. A semi-trained employee makes a correct plan in 5 to 10 minutes, on the phone, with no network.
2. The model looks like what will be built: the real steel, real heights, real shadows.
3. The app says before anyone promises a size whether it fits, with the reason and the mm.
4. The customer gets a design document better than SolarSquare's: every view, to scale, with shade shown.

Credit line in the app and on documents: "Developed by Shravan Chaudhary". Copyright header on every file.

## 2. The owner and how he wants the work done

Bharat Tyagi, founder. He tests every build on his phone and sends feedback in plain, fast messages.

- Reply in the language of his message. Concise, structured, practical. Tables and short lists.
- **Never an em dash or an en dash** anywhere: replies, app text, code comments, docs, commit messages.
- Challenge his ideas honestly. Ask when something is unclear. "Don't hallucinate": a number that is not
  measured or given is marked as an assumption and listed under open points.
- Staff are semi-trained: everything must work on a phone, with few taps, in simple words.
- **App headings and labels are professional terms** (he rejected "Panels we fit"). No cute or filler lines.
- Never make the 3D working window smaller. Keep the screens simple.
- All measuring in mm, with feet shown beside. Structure widths in mm in every document.
- Units a year and savings always carry an asterisk and a clear estimate note.
- Leg counts of site-cut structures are not shown (not accurate). Kit columns are exact and are shown.
- He wants the solution written and agreed before large changes, then "build the app".
- The site assessment form is **not** part of the app: he prints his own format as a book.

## 3. Where everything is

| What | Where |
|---|---|
| Source | GitHub `shravanships2/ark`, branch `roof-planner`, folder `roof/`. Arka (`app/`, `supabase/`, `tool/`, `main`) is another product in the same repository: never touch it. |
| Build | `.github/workflows/roof.yml`, runs on every push that changes `roof/`: engine tests, finger tests, Android build, release, emulator pictures. `ROOF_VERSION` in that file is the version. A commit message with `[skip ci]` builds nothing. |
| Test build | Releases page, **Roof Planner (phone): latest test build** (tag `roof-test-latest`), file `roof-planner-android.apk`. |
| Emulator pictures | Branch `shots/roof`, from the screens listed in `roof/tools/screens.txt`. |
| Design docs | `roof/docs/blocks-solution.md` (version 5.0), `roof/docs/structure-solution.md` (5.1: kit, Draw, fit, document design). The Claude project holds copies as `claude/roof-planner-blocks-solution.md` and `claude/roof-planner-structure-solution.md` (the second as of 5.1.1; the file here is the newer one). |
| Page for the owner | Claude artifact "Roof Planner Structures", https://claude.ai/artifact/12s3wQ2eVUP9URrX5iZ8Wq |
| Supplier drawings | ASK Solar Structures: side view 1800-2400 (5 Dec 2026), 2Px4 top view, 2Px5 top view; two purchase invoices (hot dip, ZAM). Their numbers are in `www/js/engine/kit.js`. |

Rules of the repository: keys and passwords never in code, docs or chat (they are repository secrets).
English only, plain and short.

### Working on it

```
node roof/tools/serve.mjs            # http://localhost:8770/ in Chrome, phone view
node --test roof/test/*.test.js      # engine tests (81)
node roof/test/ui/fingers.cjs        # finger tests in a phone-size Chrome, about 6 minutes
node roof/test/ui/fingers.cjs kit more   # chosen flows only: blocks panels kit more camera rest picture late
```

`index.html?demo=1` opens the sample site. More on the link (see `www/js/main.js`): `&tab=solar`,
`&sel=t:1`, `&sel=b:mumty`, `&view=top`, `&kw=6`, `&example=tight` (a guide example in place of the sample),
`&sheet=doc|details|guide|guide-tight|fits|sets|kit|panels|structure|panel|settings|add`, `&steel=1`,
`&draw=1`, `&shape=1`, `&score=1`.

Push with `git push origin roof-planner`. Then the release has the APK within about 10 minutes. With the
`gh` tool in Claude's cloud session the GraphQL calls are blocked: use REST, for example
`gh api repos/shravanships2/ark/releases/tags/roof-test-latest` and download the asset with
`gh api -H "Accept: application/octet-stream" repos/shravanships2/ark/releases/assets/<id>`.

## 4. Versions

| Version | What |
|---|---|
| 1 to 3.7 | Windows app (Electron), 2D roof and items, PDF, video. Not in this folder. Its plan files are still read (`www/js/v4/`). |
| 4 | First phone app with a map picture. |
| 5.0.0, build 16 | **Blocks**: everything is a block standing on a block, sizes in mm, free camera, shade from rays. |
| 5.1.0, build 18 | The prefabricated kit with real steel, panel models by size, Fit check, Draw any shape, parapet per wall, chajja, house facing in three places. |
| 5.1.1, build 19 | Professional labels on all new screens, Sets (combination picked by hand), plain card for existing panels. |
| 5.2.0 | Sets joined by their purlins (6 kW as two 3 kW sets on one table), tree shapes and leaves, mobile tower and overhead tank with partial shade, the design document (11 pages, preview, PDF), project details, the guide with five worked examples, this file. |
| 5.3.0 | The best view worked out by the app (opening a plan, Fit, Play, every 3D picture of the document); the document's pictures no longer follow the screen; a worker figure for scale (document and Steel view); better 3D models; empty places in the middle of a set by default (Settings, Panel layout). |

## 5. The app, feature by feature

Four tabs under the 3D view: **Build, Solar, Sun, Share**. A tap picks a block or table and its card
replaces the tray. Hold to lift and move. Undo and redo in the top bar. Every change is saved on the phone.

### Home and New plan
- List of plans. Menu: How to use, Import a plan file, Settings, Open the sample site, Check this phone.
- New plan: house size (or "Start with a custom outline", or from a map picture), floors, house facing.

### Build
- **Add**: House (Floor, Part floor, Room, Mumty, Wall, Chajja, Balcony), On the roof (Duct, Tank, Tank on
  a stand, AC, Water heater, Dish, Tin shed, Pots, Keep free, Other thing), Around (Neighbour, Neighbour
  with mumty, Tree, Mobile tower, Pole, Overhead tank, Hoarding), Solar (Our panels, Existing panels).
- A block's card: Length, Width (or Shape for an outline that is not a rectangle), Height (floors or mm),
  distance from two walls, Lift, Parapet, Chajja, Draw, Copy, Delete. Typed values are marked measured.
- **Parapet**: one height for all walls, or per wall, or none on a wall.
- **Chajja** on any building: projection, thickness, drop below roof level, all walls or chosen walls.
- **House facing**: on the house card, on the north arrow (tap it), on New plan. Compass or degrees.
- **Draw**: an outline wall by wall. Pick a direction, enter the length. Slanted: tap where the wall ends.
  Close calculates the last wall. Where the shape is not square the app asks for the last wall and one
  diagonal; an angle is never asked. Calculated values are gold. (`draw.js`, `engine/shapefit.js`)
- **Tree** (5.2): Height, Crown width, Trunk (where the leaves begin), Shape (Round, Tall and narrow,
  Wide and spreading, Palm), Leaves (Dense: stops 85% of the direct sun; Thin: 45%).
- **Mobile tower** (5.2): Height, Base, Top, Type (Lattice on four legs: a thin net of shadow counted as
  25% shade; Single pole: full narrow shadow). Antennas at the top count 60%.
- **Overhead tank** (5.2): a big tank on legs beside the roof.
- Measuring with the phone: heights by camera and tilt, compass (`tools.js`). Map picture and tracing
  (`picture.js`).

### Solar
- System size chips (2 to 10 kW, Maximum, or a number of panels). Numbers: panels, kW, units a year*, sun score.
- **Panel**: models grouped by size. Custom size possible.
- **Structure**: Prefab kit (Material: Hot dip or ZAM; civil block size) or a site-cut structure (raised, low).
- **Sets**: how the system is made from the kit's sets. Automatic, or any listed combination, joined into
  one table or as separate tables.
- **Auto layout**, **Add table**, **Fit check** (every set and two of each joined, per facing: fits with
  the margin in mm, or does not fit with the reason, or fits with an overhang in mm).
- A kit table's card: Set (places) or Sets for a joined table, Height low and high, Faces, Blocks to wall
  (two walls, typed), Civil block height, **Column positions** (every civil block from two walls, column
  spacing, the check diagonal), Remove panels, Move all, Rotate 180°, Copy, Delete, Auto layout.
- **Existing panels** (a neighbour's): Columns, Rows, Low edge, High edge, Faces, Remove panels, Copy,
  Delete. Shade only, no structure.
- Round buttons on the view: **Fit** (the best view, see below), Top, **Steel** (panels see-through, with a
  worker standing under the panels for scale).
- **Best view** (5.3, `views.js`): opening a plan and Fit put the camera where the app works out it is best:
  from the side the panels face, turned about 35° to the side that shows more of the house front, about
  45° down (the document's pictures about 50°). A building, tree or tower in the line of sight moves it to
  the next angle, then higher. The roof with a storey of wall and the panels fill the screen (`CAM.frame`).

### The 3D models (5.3)
- Panels as half-cut mono modules (6 × 24 cells, backsheet lines, busbars) with an aluminium frame on all
  four sides; houses with a plinth, a band at each floor slab and at the roof slab, a coping on the
  parapet; a mumty with its door (on the wall facing the roof) and a projecting slab; moulded tanks with a
  dome, ribs and a lid; an AC with its fan grille; neighbours each in a quiet colour of their own; trees
  with leaf clumps on the crown shape, palms with fronds; a pole with a cross arm and insulators.
  Drawing only: the engine and the shade use the measured shapes.

### Sun
- Day and time slider with play, shadows in the 3D view, sun score colours per panel, the shade zone.
- **Play** (5.3) first glides the camera to the best view, a little higher (about 53° down), so the
  shadows on the roof show; a finger on the view takes over at any time.

### Share
- **Design PDF** (5.2): the design document, section 7. Preview of every page, then Share PDF.
- **Project details** (5.2): Project ID, Inverter location, Payment type, Excess cable, Offering type,
  additional charges (extra cable cost, inverter location charge, convenience fee), cable and conduit
  lengths (DC, AC, LA, Earthing, Conduit), notes, what the customer will arrange. Kept on the plan as `plan.doc`.
- Picture of the view, Message with the numbers (WhatsApp), Plan file, Check list, Customer, Settings,
  Report a problem.

### How to use (5.2, `guide.js`)
- The work in five steps, and five worked examples. Each example shows the sketch as made on paper at the
  site, the taps in the app, and "Open this example" (a plan built by code, id `example-<id>`).
- Examples: a simple roof 3 kW; a tight roof and Fit check (the coordinator's paper roof, 4,380 × 12,810);
  a roof that is not a rectangle (Draw); neighbours, a tree and a mobile tower; 6 kW as two sets joined.

### Settings
User; Building defaults (floor height 3,200, parapet 900 × 150); Documents (**Company on documents**:
name, line beside the name, phones, website, standard notes); Equipment (**Panel models**, **Structure
kit**, Default structure, Civil block); Clearances (wall gap 300, around objects 300, above objects and
walls 150, side clearance of the steel 50); **Panel layout** (5.3: **Empty places on a set**: Middle of
the back row (default), Middle of the front row, End with less sun); Yield and shade (1,500 units per kW
per year, shade check 9 to 3 on 21 December); App (feet with mm, eye height, 3D quality).

## 6. The engine (`www/js/engine/`, no screen code, tested by `test/blocks.test.js`)

Lengths in mm. Plan frame: the house front (wall 1) lies on y = 0 and faces `site.faces` (compass degrees).

### The plan (one JSON, stored on the phone, shared as a file)
```
plan = { v: 5, id, site: { customer, mobile, address, faces, executive, notes },
  blocks: [{ id, kind, on (parent id), pts | cx, cy, d, h | floors, lift, par, ch, m (measured flags),
             form, leaves, trunk, top }],
  tables: [{ id, ours, on, cx, cy, az, size ('2x3' or '2x3+2x3'), skip: [places], civil } | cut: rows, cols, front, back],
  solar: { target: { kw } | { panels } | null, panel, watt, L, W, T, structure: { kind, set, civil }, kit, sets, mode },
  doc: { id, inverter, payment, excess, offering, chCable, chInverter, chFee, dc, ac, la, earth, conduit, notes, must },
  view: { day, time } }
```
`plan.world()` stacks the blocks (`W.list`, `W.house`, `W.by`), `solar.build()` makes the tables with their
fit, `report.evaluate()` gives `res` (tables, count, kWp, issues), `report.shadeOf()` adds the shade and units.

### The kit (`kit.js`), from the supplier's drawings
- One frame: front column 1,800, back column 2,400, standing 2,732 apart; rafter 4,000 (600 past the front
  column); purlin centres at 100, 1,500, 2,500, 3,900 on the rafter; hat purlin 70 high; base plate
  200 × 200 × 5 on a civil block 300 × 300 × 300; tilt 12.39°.
- Sets: **3 kW** (`2x3`): 2 frames 2,180 apart (calculated, not confirmed), purlin 3,630, rear bracing 2,440.
  **4 kW** (`2x4`): 3 frames 2,320 apart, purlins 2 × 2,470, bracing 2,575. **5 kW** (`2x5`): 3 frames 2,250
  apart, purlins 2 × 3,050, bracing 2,500. Purlins lap 150. Hot dip has all three, ZAM has 3 and 5 kW.
- Places = 2 rows × floor((purlin line + 25) / (panel width + 25)): 6, 8, 10 for 1,134 wide panels;
  4, 6, 8 for 1,303 wide.
- With a 2,382 panel on 300 blocks: panels 1,976 to 3,036 above the roof, overhang 990 past the front
  columns and 956 past the back ones. With a 2,278 panel: 1,987 to 3,025, 940 and 905.
- `bom()` reproduces both invoices to the piece (a test).

### Joined sets (5.2)
Bharat, 5 Dec: "for 6 we will joint ... the purlin of 3 kWs ... 150 mm goes in joining ... 3 holes on both
sides of purlin." A table key `'2x3+2x3'` is sets joined end to end: purlins lapped by `kit.lap` (150) at
the joint, so the columns either side of a joint stand lead + lead minus lap apart (lead: purlin past the end
column: 725 for the 3 and 5 kW sets, 75 for the 4 kW). 3 + 3: columns 2,180, **1,300**, 2,180, purlin line
7,110, 12 places. 4 + 4: the two sets share the frame at the joint (5 frames, 2,320 apart). 5 + 5: 2,250,
2,250, 1,300, 2,250, 2,250. No rear bracing across a joint. Only sets whose end overhangs match are joined
(3 + 4 is not offered joined). `K.sizeOf(kit, key)` resolves a single or a joined key.

### Which sets for a system (`K.options`, used by Automatic and the Sets sheet)
1. System asked in kW: sets whose names add up to it come first (3 → 3 kW; 6 → 3 + 3; 8 → 4 + 4, ZAM
   5 + 3; 10 → 5 + 5), joined into one table before separate tables. Places not needed stay empty: 3 kW
   with a 600 W or bigger panel is 5 panels on 6 places.
2. Otherwise, or if those do not fit: fewest empty places, then fewest sets.
3. If the joined table does not fit the roof the next choice is tried (separate tables).
`plan.solar.sets` holds a combination picked by hand; a new size, panel or material clears it.

### Empty places (5.3, `layout.emptyPlaces`)
Bharat, 6 Dec: "if some panels is like less like in 3 kW site put the hole in middle by default not side".
When a set has more places than panels (5 panels of 600 W and up on the 3 kW set), the places left empty
are, by default, in the **middle of the back (high) row** of each set: 5 on `2x3` leaves slot 4 empty;
10 on `2x3+2x3` leaves 7 and 10, one per set (the sets take turns; `layout.setsOf` splits a joined table
where the purlins lap or where two sets share a frame, and treats it as one set when a panel crosses the
joint). Two empty places on one 3 kW set: the whole middle column. A place in shade on 21 December in the
check hours stays empty before the middle one (a panel there would lose units). Settings, Panel layout,
**Empty places on a set**: Middle of the back row (default), Middle of the front row, End with less sun
(the 5.2 rule: whole columns from the end with less sun). Slot numbers: `i = row * cols + column`, row 0
the front (low) row. Changing the setting places the panels again when the plan is on Auto layout.

### Fit of a kit table (`solar.checkKit`)
Every civil block on the slab inside the walls; no block on a tank, duct, kept free area; things under the
table need 150 below the lowest steel; a wall is passed over only with 150 clearance, else the panels keep
300 from it; nothing in the bracing strips; never over a neighbour's building. **Overhang past the house is
allowed by the geometry, never hidden**: the table is amber and the mm are said. Auto layout never places
a table with an overhang.

### Shade (`shade.js`)
Rays from six points of every panel to the sun, 21 December every 10 minutes in the check hours and 12
months for the year. Casters: blocks, each parapet wall, chajjas, other panels, trees, towers. A caster
may stop a share of the sun (`op`): tree crown 0.85 dense or 0.45 thin (sliced to its shape), lattice tower
0.25, antennas 0.6. One tree or tower counts once per ray. "In shade on 21 December" means half the sun
or more is stopped. Units a year = kWp × 1,500 × a factor for tilt and facing × (1 minus the shade loss),
per table.

## 7. The design document (`www/js/doc.js`)

Modelled on SolarSquare's 3D design document in what it shows, in our own design. A4 upright, 11 pages:

1. Design summary (3D picture, customer, key numbers, structure)
2. **Project details** (the same rows as theirs: customer, project ID, capacity, structure type, inverter
   location, payment type, excess cable, overhang, offering type; additional charges; cable lengths; notes)
3. Top view with north and the table list
4. 3D views from two sides
5. Roof dimensions (every wall, parapet, each item numbered with size and distance from walls)
6. Shadow objects (3D, plan, table: height above our roof, gap, side)
7. Structure plan (their "TSM view": columns named, column spacing, distance to two walls, the diagonal)
8. Side view (two 3D views and one frame to scale with every height, a worker 1,700 mm tall under the panels)
9. Structure colour coding (steel by colour, sections and lengths)
10. Sun and shade (21 December at 9, 12 and 3; sun score; units*; design checks)
11. Notes and approval (two signatures)

How: each page is drawn on one canvas (1,240 × 1,754), 3D pictures by `scene.shot()` at a size of their
own, drawings in 2D. Each page is kept as a JPEG. The preview (`RP.doc.open()`) shows them all; **Share
PDF** joins them with a writer of our own (`RP.doc.pdf`, one JPEG a page) and hands the file to Android's
share sheet. No library. About 1.6 MB. Capacity, structure and overhang are taken from the design; the rest
from Project details and Settings.

**3D pictures never follow the screen (5.3).** While the document is built the scene is drawn clean (no
sun colours, no see-through panels, no zone, nothing picked), every 3D picture is lit by the sun of
21 December at noon (the sun page: 9 am, 12 noon, 3 pm) and seen from an angle `views.js` works out:
`VW.best` tries angles from the front of the panels and keeps the first that sees them all, else the one
that sees most; `CAM.frame` places the camera so the house and panels fill the picture with a 5% margin.
The second 3D view is from the other side (`avoid` the first angle). The side views look at one table
(named From the front, From the side, or From the front, at an angle when taller neighbours block the
side). The whole-site picture fits the corners of every block (`VW.sitePoints`), not an empty box. Pictures
are drawn at twice their size and made smaller (smooth edges); the shadow map is 4,096 while the document
is built. A finger test builds the document twice with the camera, the time and the Steel view changed in
between and checks the pictures are the same.

**The worker (5.3).** A site worker 1,700 mm to the top of the helmet (yellow helmet, blue jacket with two
light bands, dark trousers, boots): in 3D (`scene.js`, `SC.setPerson`) on the roof beside the first table
in the 3D views (or under the low edge of the panels when the table fills the roof), under the panels
between two frames in the side views, the colour coding and the app's Steel view (`VW.personSpot`); and
drawn to scale under the panels in the side drawing, behind the frame, with its 1,700 dimension.

## 8. Files

| File | What |
|---|---|
| `www/index.html`, `css/` | The one page and its styles (the Arka look: Inter, green `#2E7D32`, gold `#F9B233`). |
| `www/js/engine/` | `units`, `geo`, `sun`, `kit`, `shapefit`, `plan` (blocks, kinds, trees, towers, settings), `solar` (tables, fit), `shade`, `layout` (auto layout, `fitsHere`), `report` (evaluate, issues, message). |
| `www/js/scene.js`, `camera.js`, `views.js` | The 3D site (three.js in `vendor/`), the free camera (`CAM.frame`: a box or points fill the view exactly; `CAM.go`), the best view and the worker's place. |
| `www/js/app.js`, `edit.js` | State, undo, flow; fingers on the view. |
| `www/js/build.js`, `solarui.js`, `sunui.js`, `share.js` | The four tabs and the cards. |
| `www/js/draw.js`, `kitui.js`, `doc.js`, `guide.js` | Draw; Settings for panels and kit; the design document; the guide. |
| `www/js/picture.js`, `tools.js`, `ui.js`, `store.js`, `main.js`, `v4/` | Map picture, measuring, sheets and number pad, storage, start-up and demo links, old plan reader. |
| `android/` | A small Android app showing `www/` with camera, file picker, sharing (`RoofNative.shareFile`). No libraries. |
| `test/blocks.test.js`, `test/v4.test.js`, `test/ui/fingers.cjs` | Engine tests; old engine; finger tests by flow. |

## 9. Words to use on the screen

Fit check, margin, set, joined, Panel models, Equipment, Clearances, overhang, Auto layout, Remove panels,
Rotate 180°, Existing panels, House facing, Per wall, Projection, Column positions, Design PDF, Project
details, Panel layout, Empty places on a set. Not: what fits, play, table size, panels we fit, glass, place
again, leave out, their panels.

## 10. Decisions

| Date | Decision |
|---|---|
| 2 Dec 2026 | Blocks model, mm everywhere, phone first then Windows. |
| 5 Dec | Prefab kit first; cutting structure later. Hot dip and ZAM sets. Civil block 300 cube, changeable. |
| 5 Dec | Overhang past a wall is shown as it would be in real life, never done on purpose, never hidden. |
| 5 Dec | No prefab column on a duct. |
| 5 Dec | Purlin is 0.9 mm (the drawing prints 0.6). Foot: chemical anchors. ZAM column on the same holes. |
| 5 Dec | Professional labels, no filler lines. Existing panels kept plain. |
| 5 Dec | 3 kW with 600 W and up is 5 panels. 6 kW is two 3 kW sets joined by the purlins; separate tables stay an option. |
| 5 Dec | Design document like SolarSquare's with every view and the same project details; preview before export. |
| 5 Dec | No site assessment form in the app. |
| 5 Dec | Guide inside the app with several worked examples from the paper sketch to the model. |
| 5 Dec | Trees with real shapes; towers; each with its kind of shadow. |
| 6 Dec | The document's pictures take the best angle by themselves, never the screen's camera or time. The view takes the best angle by default (open, Fit, Play). |
| 6 Dec | A worker figure like SolarSquare's (helmet, jacket) shows the scale, in the document and the Steel view. |
| 6 Dec | Empty places in the middle of a set by default, not at the side. Back row, per set, shade first: assumptions to confirm (section 11). |
| 6 Dec, 22:00 | Bharat: empty places in the middle of the **front** row by default; a place in winter shade stays empty first (kept). |
| 6 Dec, 22:00 | Bharat: "6 kW can be set on 5 kW structure right? if the panels are 600 W": 6 kW with panels of 600 W and up goes on one 5 kW set (10 places), not two 3 kW sets joined. |
| 6 Dec, 22:15 | The 6 kW rule in full: 600 W and up is 10 panels on one 5 kW set; below 600 W is 11 panels on the 6 kW structure (two 3 kW sets joined, 12 places). The count is already kW × 1,000 / watt rounded up (`solar.panelsWanted`). |
| 6 Dec, 22:15 | Design PDF: the Notes and approval page goes (10 pages). "Solar Done Right" on the first page only. The structure plan page is headed "TSM view" as SolarSquare does. The credit moves off every page to the first and the last page, in better words. The top views become a true plan but must keep their look ("don't make it ugly it looks good right now"). |
| 6 Dec, 22:15 | The app will be renamed with a Sanskrit name or one from the stories of the Hindu gods, to sell it to others later. The company on the app and on the document stays ST Green Energy as now. |
| 6 Dec, 22:41 | The Notes and approval page stays after all, as the last page, with a Settings choice: in the PDF, as a separate PDF, or left out. The customer's signature is also taken in the site book he prints himself (hand-drawn map, signature). |
| 6 Dec, 22:41 | Not "TSM view": a proper professional heading. Taken as "Structure layout plan" (Claude's words, to confirm). |
| 6 Dec, 22:41 | The Top button of the app: "keep whatever is better for the app". Decided by Claude: Top shows a flat plan (orthographic); tilting the view goes back to 3D. |
| 6 Dec, 22:41 | He rejected the six names and the three credit designs proposed at 22:15. A second round of both is proposed (section 11). |
| 6 Dec, 22:41 | Later, not now: accounts, organisations and a database; "Prepared by" on the document will be the person logged in. |
| 6 Dec, 23:19 | The two signature boxes of the Notes and approval page are named as on SolarSquare's site form ("dev done by or something like that and client signature"). Taken as "Design done by" and "Client signature". Not "For ST Green Energy" with Shravan under it: "i developed the app i won't be always making the design". The developer is the credit only; the person who made the design is the plan's executive. |
| 6 Dec, 23:19 | "don't clutter the pdf pages with repeated info": a detail is printed once, not on every page. The cuts are listed in section 12 (Claude's list, to confirm). |

## 11. Open points and assumptions (confirm with Bharat)

1. 3 kW set: columns 2,180 apart is calculated (ASK's 2x3 top view not received).
2. Joint of two sets: lap taken as 150 (his "I guess"), so 1,300 between the sets' columns. To measure once.
3. 8 kW taken as 4 + 4 (ZAM 5 + 3), 10 kW as 5 + 5. He only stated 6 kW.
4. Chemical anchors per base plate: 4.
5. Panel sizes are from web datasheets. Waaree 605 to 630 taken as 2,382 long (a 2,465 version exists and
   does not fit the kit). Reliance 710 HJT size not confirmed.
6. Lattice tower shade 25%, antennas 60%: assumptions. Tree 85% and 45% follow published measurements.
7. The default panel of a new plan is Waaree 580 W.
8. Company lines on the document: ST Green Energy, Solar Done Right, 97626 69501 · 97626 69702,
   stgreenenergy.in. No logo picture yet (the logo is not final).
9. Standard notes on the document are empty: his terms are not known.
10. Empty places: the front row and shade first are confirmed (6 Dec, 22:00). Open: 6 kW with 11 panels of
    580 W on two joined 3 kW sets puts its one empty place in the middle of one set; he has not said.
11. 3D models (5.3) are drawn for the eye only: floor bands, plinth, coping, mumty door, tank ribs, tree
    clumps, palm fronds, pole cross arm. The engine and the shade use the measured shapes as before.
12. 6 kW on one 5 kW set: 10 × 600 W = 6.0 kW, 10 × 620 W = 6.2 kW, only with panels 1,134 wide. 3 frames
    instead of 4, no empty place, purlin line 5,950 instead of 7,110. To ask ASK once: 10 of the 2,382 long
    panels on this set. Bharat has said 6 kW only: other sizes keep their sets (8 kW as 4 + 4, 10 kW as 5 + 5).
13. The new name of the app is not chosen. Rejected (round 1): Mihira, Vishwakarma, Chhaya, Sanjaya, Dhruva,
    Akshaya (he gave no reason; they read like people's first names). Proposed in round 2, none a common
    first name: Vyuha (Claude's pick: the formations of the Mahabharata; vyuha is an array, and the app
    plans the panel array), Pushpak, Syamantak, Meru, Shanku, Khaga, Tvashta, Trinetra. Not Arka (ARKA 360
    is a solar design software), not Aruna (ARUN is the ministry's rooftop solar app), not Konark (Konark
    Energy and Konark Group are in solar). Trade mark register, Play Store and domain are not checked.
    Until he picks, the app stays Roof Planner.
14. The credit is not chosen. Rejected (round 1): a title block, a signature line, a small mark. Proposed in
    round 2, bigger and as a brand: 1, a deep green band at the foot of the first and the last page
    ("Designed on <APP> · Rooftop solar design software" left, "Created by Shravan Chaudhary" right);
    2, the name as one unit on white ("<APP> by Shravan Chaudhary") under a gold rule; 3, a round design
    seal with the same words. After 23:19 (no repeated details) the canvas shows the credit full size on
    page 1 and as one slim line on the last page ("Designed on <APP>" left, "Created by Shravan Chaudhary"
    right, on a pale green strip). The slim line is Claude's reading: a second full band under the
    signature boxes repeats page 1 and reads as if the developer were a party to the approval. He asked
    earlier for "visible on the front and last page", so the full band comes back if he says so.
15. The setting for the Notes and approval page: its place (Settings, Documents) and its three choices
    ("Last page of the PDF", "Separate PDF", "Not included") are Claude's words, to confirm. Default: last
    page of the PDF.
16. The box name "Design done by" is Claude's wording of SolarSquare's "DEV Done By" (what DEV stands for at
    SolarSquare is not known here). The other candidate is "Site survey done by". "Client signature" is his
    word. The boxes carry no printed names: the executive's name is on page 1 ("Prepared by"), the
    customer's in the footer.
17. The list of repeated details to cut (section 12) is Claude's, from the 5.3.0 sample PDF. He has seen
    four pages of it on the canvas (1, 7, 10, 11), not pages 2, 3 and 4. Also proposed and not asked: rows
    with no value on Project details ("To be confirmed", charges of ₹0, cable lengths of 0) are left out,
    because an untouched ₹0 reads as a promise of no extra charge.

## 12. Not built yet, in the order planned

**Next build first (Bharat, 6 Dec 22:00 to 23:19, after testing 5.3.0; he said note, do not code yet):**

The proposed layout of the document is drawn on the Claude design canvas "Design PDF: proposed new layout",
https://claude.ai/artifact/Vhdf3bQL9jNR6vyBQ98AFe (page 1, an inside page, Sun and shade, the Notes and approval
page, three credits of round 2). Build the document only after he has chosen there.

- Notes and approval page (6 Dec 23:19): two boxes side by side, each with its name in a strip at the
  top, empty space to sign and a "Date" line: "Design done by" and "Client signature". No printed names in
  the boxes. Notes and the customer's list at the top, the approval sentence and the boxes at the foot.
- No repeated details (6 Dec 23:19). Rule: page 1 is the summary, every other page prints only what page 1
  does not show.
  - Footer (`frame()`): page 1 has the website and the phones on the left and the page number on the
    right. Pages 2 to 11 have the customer's name on the left and the page number on the right. No
    website, phones or plan number on pages 2 to 11. The separate approval sheet adds the plan number
    after the customer's name.
  - Page 2, Project details: the rows Customer name, Project ID and Structure type go (all on page 1).
    "Project capacity" becomes "Panel" with the make and model only (the size and the count are on page 1).
  - Page 3, Top view: the table under the picture is printed only when the plan has more than one table
    (with one table it repeats the tiles of page 1).
  - Page 4, 3D views: not the picture of page 1 again. Two other angles (the second view of today and
    one more).
  - Page 10, Sun and shade: the row "System size" goes. Sun score and estimated generation stay here with
    the full note; page 1 keeps its tiles with the asterisk and the estimate note (standing rule: units
    never without the note).
  - The credit: full size on page 1, one slim line on the last page (open point 14).

- Empty places: default `emptyAt: 'front'` (middle of the front row); Settings keeps the three choices.
- `K.options`: a 6 kW system with panels of 600 W and up tries one 5 kW set (`2x5`, 10 places) first,
  then 3 + 3 joined, then separate tables. Hot dip and ZAM both have the 5 kW set.
- The document's top views (page 3 and the three on the sun page) as a **true plan**: an orthographic
  camera looking straight down. Reason: the perspective top picture draws high things further from the
  middle. Measured on the sample (3 kW, 620 W): the glass low edge is 110 inside the inner face of the
  front parapet and 2,010 above the roof; from the camera 24.8 m above the roof it is drawn about 500
  further out, the parapet top (900 high) about 220, so the glass looks as if it reaches the outer edge of
  the parapet. The structure plan and the 3D model are right.
  The picture must look as it does now (same model, colours and shadows); only the lean goes.
- Design PDF, 11 pages as now, with the Notes and approval page last. A new setting (Settings, Documents,
  "Notes and approval page"): Last page of the PDF (default), Separate PDF (its own file, to print and
  sign), Not included (10 pages). The tag line (`COMPANY.tag`) in the header of page 1 only; page 7 headed
  "Structure layout plan"; the line "Made with Roof Planner. Developed by Shravan Chaudhary." out of
  `frame()`, the chosen credit on the first and the last page (the last page is Sun and shade when the
  approval page is not included). "Prepared by" stays the plan's executive until accounts exist.
- The Top button: an orthographic camera while the view looks straight down, the perspective camera again
  as soon as it is tilted. Fingers (pan, pinch, pick, drag) must work the same in both: to test.
- The new name of the app, once chosen: the label under the icon, the title in the app, the credit, the
  file names of the release and this file. The Android application id stays (a new id would install as a
  second app). ST Green Energy stays the company in the app and on the document.

1. Site pack for the team: marking sheet at a larger scale, material list (the count already equals the invoices).
2. The way past check (600 mm); the green margin patch in the top view. (The worker for scale is in 5.3.)
3. Typing a side or a diagonal later in Shape, with the solver.
4. Sun extras: direction from a shadow, shadow check, sun path.
5. The cutting (site-cut) structure in full: free lengths, legs on different levels.
6. A logo picture and Hindi on the document. Windows version.
7. Accounts, organisations and a database (to sell the app to other installers); "Prepared by" on the
   document is then the person logged in.

## 13. Traps met

- The finger tests take minutes: run one copy at a time; wait for the demo to be open before reading state.
- A joined table key is not in `kit.sizes`: always go through `K.sizeOf`.
- `scene.shot()` changes the renderer size: it restores it itself; do not call it while a drag is on.
- The 3D camera can be inside or behind a building: `views.js` checks the line of sight to every panel
  and tries the next angle (`VW.best`); `CAM.go(pose, { keepOut: false })` keeps a framed pose exact.
- The document builds a clean scene and puts the app's back after (`D.build`, `A.rebuild()`); a page that
  rebuilds the scene for itself (colour coding) must build it clean again, not with the app's state.
- A slab band drawn as a solid over a roof fights with the roof's top face (stripes): bands are rings.
- A crown or frond that takes shadows shows stripes on itself: leaves cast shadows but take none.
- `mesh(geo, [a, b])` draws only the groups 0 and 1: a box needs one material, not a list.
- The blocks finger flow puts the camera on the 5.2 street view first: its drags are planned on that view
  (from the best view of 5.3 a table can stand between the camera and the mumty).
- Old plans keep the kit they were made with (`plan.solar.kit`); Settings changes reach them only by
  "Apply to this plan".
- In the Claude project a doc can be replaced only after its present text was seen in the session.
