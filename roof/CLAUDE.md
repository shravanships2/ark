# Roof Planner: handover

Everything needed to continue this app from a new thread: what it is, who it is for, how the owner wants
the work done, where every part is, every feature, the rules of the engine, what is decided, what is open,
what comes next.

**Read this file first. Update it with every build**: the version line, section 5 for a new or changed
feature, section 10 for a decision, sections 11 and 12 for what is open and what is next. The same text is
kept in the Claude project "STG" as `claude/roof-planner-handover.md`; write it there after each change here.
(`claude/roof-planner-app.md` in that project describes version 5.0 only.)

Version now: **5.2.0** (5 Dec 2026). Branch `roof-planner`, folder `roof/`.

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
node --test roof/test/*.test.js      # engine tests (80)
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
- Round buttons on the view: Fit, Top, **Steel** (panels see-through).

### Sun
- Day and time slider with play, shadows in the 3D view, sun score colours per panel, the shade zone.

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
walls 150, side clearance of the steel 50); Yield and shade (1,500 units per kW per year, shade check 9 to
3 on 21 December); App (feet with mm, eye height, 3D quality).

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
Empty places are taken from the end with less sun, a whole column at a time.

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
8. Side view (two 3D views and one frame to scale with every height, a 1.7 m person)
9. Structure colour coding (steel by colour, sections and lengths)
10. Sun and shade (21 December at 9, 12 and 3; sun score; units*; design checks)
11. Notes and approval (two signatures)

How: each page is drawn on one canvas (1,240 × 1,754), 3D pictures by `scene.shot()` at a size of their
own with the camera placed by `doc.js` (a pose that no building blocks), drawings in 2D. Each page is kept
as a JPEG. The preview (`RP.doc.open()`) shows them all; **Share PDF** joins them with a writer of our own
(`RP.doc.pdf`, one JPEG a page) and hands the file to Android's share sheet. No library. About 1.5 MB.
Capacity, structure and overhang are taken from the design; the rest from Project details and Settings.

## 8. Files

| File | What |
|---|---|
| `www/index.html`, `css/` | The one page and its styles (the Arka look: Inter, green `#2E7D32`, gold `#F9B233`). |
| `www/js/engine/` | `units`, `geo`, `sun`, `kit`, `shapefit`, `plan` (blocks, kinds, trees, towers, settings), `solar` (tables, fit), `shade`, `layout` (auto layout, `fitsHere`), `report` (evaluate, issues, message). |
| `www/js/scene.js`, `camera.js` | The 3D site (three.js in `vendor/`), the free camera. |
| `www/js/app.js`, `edit.js` | State, undo, flow; fingers on the view. |
| `www/js/build.js`, `solarui.js`, `sunui.js`, `share.js` | The four tabs and the cards. |
| `www/js/draw.js`, `kitui.js`, `doc.js`, `guide.js` | Draw; Settings for panels and kit; the design document; the guide. |
| `www/js/picture.js`, `tools.js`, `ui.js`, `store.js`, `main.js`, `v4/` | Map picture, measuring, sheets and number pad, storage, start-up and demo links, old plan reader. |
| `android/` | A small Android app showing `www/` with camera, file picker, sharing (`RoofNative.shareFile`). No libraries. |
| `test/blocks.test.js`, `test/v4.test.js`, `test/ui/fingers.cjs` | Engine tests; old engine; finger tests by flow. |

## 9. Words to use on the screen

Fit check, margin, set, joined, Panel models, Equipment, Clearances, overhang, Auto layout, Remove panels,
Rotate 180°, Existing panels, House facing, Per wall, Projection, Column positions, Design PDF, Project
details. Not: what fits, play, table size, panels we fit, glass, place again, leave out, their panels.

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

## 12. Not built yet, in the order planned

**Next build first (Bharat, 5 Dec 23:02, after testing 5.2.0):**

- The PDF's 3D pictures follow the view left on the screen (where he stopped the camera or the day).
  They must ignore the screen state and always take the best angle by themselves: a fixed best pose per
  page, the sun at a fixed good hour, never the last camera or the playing day.
- The person in the PDF (side view, 3D views) must look like a real person, as in SolarSquare's document,
  not a grey block.
- Better 3D models of everything: house, mumty, parapet, tanks, trees, neighbours, panels, steel.

1. Site pack for the team: marking sheet at a larger scale, material list (the count already equals the invoices).
2. A person for scale in the 3D view; the way past check (600 mm); the green margin patch in the top view.
3. Typing a side or a diagonal later in Shape, with the solver.
4. Sun extras: direction from a shadow, shadow check, sun path.
5. The cutting (site-cut) structure in full: free lengths, legs on different levels.
6. A logo picture and Hindi on the document. Windows version.

## 13. Traps met

- The finger tests take minutes: run one copy at a time; wait for the demo to be open before reading state.
- A joined table key is not in `kit.sizes`: always go through `K.sizeOf`.
- `scene.shot()` changes the renderer size: it restores it itself; do not call it while a drag is on.
- The 3D camera can be inside or behind a building: `doc.js` tries other poses (`clearView`).
- Old plans keep the kit they were made with (`plan.solar.kit`); Settings changes reach them only by
  "Apply to this plan".
- In the Claude project a doc can be replaced only after its present text was seen in the session.
