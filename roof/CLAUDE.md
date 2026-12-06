# SuryaX: Solar Roof Planner, handover

> **Moved (7 Dec 2026).** SuryaX now lives in its own repository, **`shravanships2/suryax`**, with this
> folder's whole history. This folder is frozen at version 5.5.0: change nothing here. Builds and releases
> come from the new repository (Releases, "SuryaX (phone): latest test build"). SuryaX's tables and
> functions in Arka's database are made in this repository, under `supabase/migrations`, by Arka's rules.

Everything needed to continue this app from a new thread: what it is, who it is for, how the owner wants
the work done, where every part is, every feature, the rules of the engine, what is decided, what is open,
what comes next. Until version 5.4 the app was called **Roof Planner**; the folder, the branch, the
Android application id and the release tag keep that name.

**Read this file first. Update it with every build**: the version line, section 5 for a new or changed
feature, section 10 for a decision, sections 11 and 12 for what is open and what is next. The same text is
kept in the Claude project "STG" as `claude/roof-planner-handover.md`; write it there after each change here.
(`claude/roof-planner-app.md` in that project describes version 5.0 only.)

Version now: **5.5.0** (7 Dec 2026). Branch `roof-planner`, folder `roof/`. Next: the move to a repository
of its own, `shravanships2/suryax` (section 12, step 0), and the link to Arka's database (`docs/arka-link-solution.md`).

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

The app's name is **SuryaX: Solar Roof Planner** (7 Dec 2026). For now no screen of the app shows the name
(section 10, 7 Dec 00:20). It appears under the icon on the phone ("SuryaX"), in the one credit line on
page 1 of the design PDF ("SuryaX Solar Roof Planner, Developed by Shravan Chaudhary"), in share texts and
on the release. ST Green Energy stays the company in the app and on the document. App settings, at its
foot: "Version X, build N. Developed by Shravan Chaudhary." Copyright header on every file.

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
- He rejects work that looks machine made. He likes a glossy finish with real depth (the "Sunlit" look of
  the ST Green logo work) and word logos like the S7 logo.

## 3. Where everything is

| What | Where |
|---|---|
| Source | GitHub `shravanships2/ark`, branch `roof-planner`, folder `roof/`. Arka (`app/`, `supabase/`, `tool/`, `main`) is another product in the same repository: never touch it. |
| Build | `.github/workflows/roof.yml` (workflow "Roof Planner"), runs on every push that changes `roof/`: engine tests, finger tests, Android build, release, emulator pictures. `ROOF_VERSION` in that file is the version. A commit message with `[skip ci]` builds nothing. |
| Test build | Releases page, **SuryaX (phone): latest test build** (tag `roof-test-latest`), file `suryax-android.apk`. Before 5.4: "Roof Planner (phone)", `roof-planner-android.apk`. |
| Emulator pictures | Branch `shots/roof`, from the screens listed in `roof/tools/screens.txt`. |
| Design docs | `roof/docs/arka-link-solution.md` (7 Dec 2026, not built: SuryaX on Arka's database, the ST Green ID from the lead, plans kept in Arka and in a folder on the phone, the Order (PO), the repository of its own), `roof/docs/blocks-solution.md` (version 5.0), `roof/docs/structure-solution.md` (5.1: kit, Draw, fit, document design). The Claude project holds copies as `claude/roof-planner-blocks-solution.md` and `claude/roof-planner-structure-solution.md` (the second as of 5.1.1; the file here is the newer one). |
| Page for the owner | Claude artifact "Roof Planner Structures", https://claude.ai/artifact/12s3wQ2eVUP9URrX5iZ8Wq |
| Design canvas of the PDF | Claude artifact "Design PDF: proposed new layout", https://claude.ai/artifact/Vhdf3bQL9jNR6vyBQ98AFe: the 11 pages as proposed on 6 and 7 Dec, and the SuryaX logo concepts that were dropped on 7 Dec. The app now makes these pages itself. |
| Design files | `roof/design/`: the ST Green logo, S7 Sketch Stack (`stg-logo.svg`; `stg-logo-with-line.svg` with the SOLAR ENERGY line; `stg-logo-white.svg` for dark), taken from the Claude canvas "ST Green Logo Concepts", https://claude.ai/artifact/4CEmQVaz98UVBvcevFZk7H, board `SunlitS7`. The app icon: `app-icon.py` draws it (every Android size, the 128 px copy in `www/img/`, and the SVG copies `app-icon.svg`, `app-icon-foreground.svg`, `app-icon-background.svg`). The app's own copy of the logo is `www/img/stg-logo.svg`. |
| Supplier drawings | ASK Solar Structures: side view 1800-2400 (5 Dec 2026), 2Px4 top view, 2Px5 top view; two purchase invoices (hot dip, ZAM). Their numbers are in `www/js/engine/kit.js`. |

Rules of the repository: keys and passwords never in code, docs or chat (they are repository secrets).
English only, plain and short.

### Working on it

```
node roof/tools/serve.mjs            # http://localhost:8770/ in Chrome, phone view
node --test roof/test/*.test.js      # engine tests (81)
node roof/test/ui/fingers.cjs        # finger tests in a phone-size Chrome, about 8 minutes
node roof/test/ui/fingers.cjs kit more   # chosen flows only: blocks panels kit more camera rest picture late
```

In Claude's cloud session playwright is installed in `/opt/node-tools/node_modules`: run the finger tests
with `NODE_PATH=/opt/node-tools/node_modules` in front.

`index.html?demo=1` opens the sample site. More on the link (see `www/js/main.js`): `&tab=solar`,
`&sel=t:1`, `&sel=b:mumty`, `&view=top`, `&kw=6`, `&example=tight` (a guide example in place of the sample),
`&sheet=doc|details|guide|guide-tight|fits|sets|kit|panels|structure|panel|add`,
`&sheet=settings` (App settings; or `settings-company`, `settings-pdf`, `settings-equip`, `settings-place`,
`settings-build`, `settings-sun`, `settings-phone` for one part), `&steel=1`, `&draw=1`, `&shape=1`, `&score=1`.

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
| 5.4.0 | The name **SuryaX: Solar Roof Planner** (under the icon, on the PDF's credit, the release; not on the app's screens). The app icon redrawn in the Sunlit finish. The ST Green logo on Home and at the head of every PDF page. The design PDF reworked: page 2 with every row of SolarSquare's page and numbered additional notes, true plan top views, "Structure layout plan", plain signature boxes, the credit on page 1 only, no tag line, nothing repeated on every page. Settings in six parts; the approval page in the PDF, as a separate PDF or left out; the additional notes edited as a list. Top is a flat plan. Floors to G+5. 6 kW of 600 W and up on one 5 kW set. Empty places in the middle of the front row by default. |
| 5.5.0 | **App settings** apart from the plan: on Home only, in seven parts, Company first, with the company's own logo (a picture from the phone); a plan holds only its Project details (the Share tab and the plan menu have no settings). Page 2 of the PDF as SolarSquare's page: boxed tables with their row names (ST Green Id in place of SolarSquare Id), the charges under "In Rupees/-", "Additional Note" with SolarSquare's points 1, 3 and 5 word for word as the default, the cable table. The 5.4 icon approved. |

## 5. The app, feature by feature

Four tabs under the 3D view: **Build, Solar, Sun, Share**. A tap picks a block or table and its card
replaces the tray. Hold to lift and move. Undo and redo in the top bar. Every change is saved on the phone.

### Home and New plan
- The company's logo at the top (5.4: no app name; 5.5: the logo of App settings, Company, else the ST
  Green logo). List of plans. Menu: How to use, Import a plan file, **App settings**, Open the sample site,
  Check this phone.
- New plan: house size (or "Start with a custom outline", or from a map picture), floors **G to G+5**
  (5.4), house facing.

### Build
- **Add**: House (Floor, Part floor, Room, Mumty, Wall, Chajja, Balcony), On the roof (Duct, Tank, Tank on
  a stand, AC, Water heater, Dish, Tin shed, Pots, Keep free, Other thing), Around (Neighbour, Neighbour
  with mumty, Tree, Mobile tower, Pole, Overhead tank, Hoarding), Solar (Our panels, Existing panels).
- A block's card: Length, Width (or Shape for an outline that is not a rectangle), Height (floors G to G+5
  or mm), distance from two walls, Lift, Parapet, Chajja, Draw, Copy, Delete. Typed values are marked measured.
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
- **Trace** (Build tab): tap the corners of a building in a flat plan of the house with 6 m of ground all
  round (5.4), or on the map picture when there is one.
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
- Round buttons on the view: **Fit** (the best view, see below), **Top**, **Steel** (panels see-through,
  with a worker standing under the panels for scale).
- **Top** (5.4): a **flat plan**, straight down with no perspective (an orthographic camera), the front
  of the house at the foot, the house with 3.5 m of ground all round (`A.topBox`). One finger slides it
  (the point under the finger stays under it), a pinch zooms, a tap picks, a picked block moves as in 3D
  (the finger tests check these). Two fingers up tilt it and the 3D view is back. Tilting the 3D view all
  the way up also gives the flat plan.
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
- **Design PDF** (5.2): the design document, section 7. Preview of every page, then Share PDF. With the
  setting "Separate PDF" the approval sheet follows the pages in the preview with its own button,
  **Share the approval sheet** (file `<customer>-approval-sheet.pdf`).
- **Project details** (5.2; 5.5: "This customer only"): ST Green ID (the lead code in Arka, typed until
  the link to Arka is built), Inverter location, Payment type, Excess cable consumption, Offering type,
  additional charges (extra cable cost, inverter location charge, convenience fees), cable and conduit
  lengths (DC, AC, LA, Earthing, Conduit), notes, what the customer will arrange. Kept on the plan as
  `plan.doc`. Also on the plan menu (top right).
- Picture of the view, Message with the numbers (WhatsApp), Plan file, Check list, Customer, Report a
  problem. No settings of the app inside a plan (5.5).

### How to use (5.2, `guide.js`)
- The work in five steps, and five worked examples. Each example shows the sketch as made on paper at the
  site, the taps in the app, and "Open this example" (a plan built by code, id `example-<id>`).
- Examples: a simple roof 3 kW; a tight roof and Fit check (the coordinator's paper roof, 4,380 × 12,810);
  a roof that is not a rectangle (Draw); neighbours, a tree and a mobile tower; 6 kW as two sets joined
  (5.4: with the 580 W panel, 11 panels on 12 places, the empty place in the middle of the front row; the
  steps say that 600 W and up goes on one 5 kW set).

### App settings (5.4: in parts; 5.5: on Home only, seven parts)
One set for every plan on this phone, never part of a customer's plan (Bharat, 7 Dec 03:43: "keep the
app settings separate from the plan settings"). Opened only from Home, Menu, **App settings**. At the top
**Your name** ("Printed as Prepared by on the design PDF of your new plans"), then seven rows, each opening
its own sheet over the list (Back returns to the list), and at the foot the version and "Developed by
Shravan Chaudhary". `RP.share.settings(part)` opens one part directly.

| Part | What is in it |
|---|---|
| **Company** | **Logo** (Change logo: a picture from the phone, made a PNG of at most 900 × 360 and kept in the settings; Use the ST Green logo goes back), company name, phone numbers, website. The logo heads every PDF page and Home; the phones and website print at the foot of page 1. |
| **Design PDF** | **Additional notes** (the company's standing points, numbered under Additional Note on page 2: one box a point, Add a point, remove with x, Save; empty boxes are dropped and spaces tidied); **Notes and approval page**: Last page of the PDF (default), Separate PDF (its own PDF, to print and sign), Not included (10 pages; the plan's notes and what the customer will arrange then print on page 2). |
| **Panels and structure** | Panel models (makes, wattages, sizes; the default panel), Structure kit, Default structure, Civil block. |
| **Placing the panels** | **Empty places on a set**: Middle of the front row (default), Middle of the back row, End with less sun; Wall gap 300, Clearance around objects 300, Clearance above objects and walls 150, Side clearance of the steel 50. |
| **Buildings** | Floor height 3,200 (used for G to G+5), parapet 900 × 150. |
| **Sun and generation** | Units per kW per year (1,500), shade check hours on 21 December (9 to 3). |
| **This phone** | Feet with mm, eye height, 3D quality. |

Saved settings are moved to new defaults by `loadSettings` in `app.js` (settings version 7: empty places
from the back row to the front row, the old Standard notes become the points, the tag line field is gone;
version 8: a list of points still exactly as drafted for 5.4 is dropped, so the 5.5 default shows).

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
A new plan takes "Your name" of Settings as its executive; the sample plan has none of its own.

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
The number of panels is kW × 1,000 / watt rounded up (`solar.panelsWanted`). Then:
1. **One set whose places equal the panels exactly** comes first (5.4). This is Bharat's 6 kW rule:
   600 W and up is 10 panels on one 5 kW set (`2x5`, no place empty). Below 600 W, 6 kW is 11 panels and
   no single set holds 11, so rule 2 gives two 3 kW sets joined (12 places). Hot dip and ZAM both have
   the 5 kW set.
2. System asked in kW: sets whose names add up to it (3 → 3 kW; 6 → 3 + 3; 8 → 4 + 4, ZAM 5 + 3;
   10 → 5 + 5), joined into one table before separate tables. Places not needed stay empty: 3 kW with a
   600 W or bigger panel is 5 panels on 6 places.
3. Otherwise, or if those do not fit: fewest empty places, then fewest sets.
4. If the first choice does not fit the roof the next one is tried (for 6 kW of 620 W on a narrow roof:
   two separate 3 kW tables).
`plan.solar.sets` holds a combination picked by hand; a new size, panel or material clears it.

### Empty places (5.3, default changed in 5.4; `layout.emptyPlaces`)
When a set has more places than panels (5 panels of 600 W and up on the 3 kW set; 11 panels below 600 W
on two joined 3 kW sets), the places left empty are, by default, in the **middle of the front (low) row**
of each set (Bharat, 6 Dec 22:00): 5 on `2x3` leaves slot 1 empty; 11 on `2x3+2x3` leaves slot 1 (the
sets take turns, the first set first; `layout.setsOf` splits a joined table where the purlins lap or
where two sets share a frame, and treats it as one set when a panel crosses the joint). Two empty places
on one 3 kW set: the whole middle column. A place in shade on 21 December in the check hours stays empty
before the middle one (a panel there would lose units). Settings, Placing the panels, **Empty places on a
set**: Middle of the front row (default), Middle of the back row (the 5.3 default: slot 4 on `2x3`, slot 7
for 11 on `2x3+2x3`), End with less sun (the 5.2 rule: whole columns from the end with less sun). Slot
numbers: `i = row * cols + column`, row 0 the front (low) row. Changing the setting places the panels
again when the plan is on Auto layout.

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

Modelled on SolarSquare's 3D design document in what it shows, in our own design. A4 upright, 11 pages
(10 when the approval page is left out or made a separate PDF):

1. **Design summary**: 3D picture, customer, address, the ST Green ID (when typed), date, Prepared by
   (the plan's executive), six tiles (system size, panels, tilt and facing, sun score, units a year*, panel height),
   structure, the estimate note. Above the footer rule the **one credit line** of the document: on the
   left the app's icon (36 px), "SuryaX" and "Solar Roof Planner"; on the right "Developed by Shravan
   Chaudhary".
2. **Project details**, as SolarSquare's page (5.5: "the table like them exactly"): tables boxed in black
   with the names in bold. Client Name, ST Green Id, Project Capacity (kWp only: the panels are on page
   1), Structure Type, Inverter Location, Payment Type, Excess Cable Consumption, Overhang Possibility
   ("Not Overhang", or the mm past which wall), Offering Type; then Additional Charges with "In Rupees/-"
   (Extra Cable Cost, Inverter Location Charge, Convenience fees, Total Additional Charges in bold), plain
   numbers, zeros too; **Additional Note**, the company's standing points of App settings, numbered (by
   default SolarSquare's points 1, 3 and 5 word for word); the cable table DC, AC, LA, Earthing, Conduit.
   A detail nobody typed prints "To be confirmed" in grey. With the approval page left out or separate,
   the plan's Notes and "Before installation, the customer will arrange" print here, so they are never lost.
3. **Top view**: a **true plan** (`SC.shot(w, h, setup, plan)` with an orthographic camera looking straight
   down, the front of the house at the foot), north, a scale bar. The list of tables only with more than one
   table. Why: the perspective picture of 5.3.0 drew high things further out, so the panels looked as if
   they reached over the wall.
4. **3D views** from two more sides (the other side; from behind the panels), not the picture of page 1.
5. **Roof dimensions** (every wall, parapet, each item numbered with size and distance from walls).
6. **Shadow objects** (3D, plan, table: height above our roof, gap, side).
7. **Structure layout plan** (SolarSquare's "TSM view": columns named, column spacing, distance to two
   walls, the diagonal).
8. **Side view** (two 3D views and one frame to scale with every height, a worker 1,700 mm tall under the
   panels).
9. **Structure colour coding** (steel by colour, sections and lengths).
10. **Sun and shade** (true plans of 21 December at 9, 12 and 3; sun score; units* with the full note;
    design checks).
11. **Notes and approval**: the plan's notes, what the customer will arrange, and two plain boxes to sign
    with the name in bold under each, "Design done by" and "Client signature" (as on SolarSquare's site
    form). No names or credit printed in them.

Every page: the company's logo (the S7 ST Green logo, or the one of App settings, Company) at the head left, the page title at the right, a green rule. At the
foot: page 1 the website and the phones, the other pages the customer's name; "Page n of N" on the right.
The tag line "Solar Done Right" is printed nowhere. The separate approval sheet has the customer, the
project ID and the date at its foot. The PDF names "SuryaX Solar Roof Planner" as its producer.

How: each page is drawn on one canvas (1,240 × 1,754), 3D pictures by `scene.shot()` at a size of their
own, drawings in 2D. Each page is kept as a JPEG. The preview (`RP.doc.open()`) shows them all; **Share
PDF** joins them with a writer of our own (`RP.doc.pdf`, one JPEG a page) and hands the file to Android's
share sheet. No library. About 1.6 MB. Capacity, structure and overhang are taken from the design; the rest
from Project details and Settings. Each page object carries `marks` (logo drawn, credit drawn) for the tests.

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
| `www/img/` | `stg-logo.svg` (Home and every PDF page, unless App settings, Company holds another logo), `app-icon.png` (128 px, the PDF's credit). |
| `www/js/engine/` | `units`, `geo`, `sun`, `kit`, `shapefit`, `plan` (blocks, kinds, trees, towers, settings), `solar` (tables, fit), `shade`, `layout` (auto layout, `fitsHere`), `report` (evaluate, issues, message). |
| `www/js/scene.js`, `camera.js`, `views.js` | The 3D site (three.js in `vendor/`), the free camera (`CAM.frame`: a box or points fill the view exactly; `CAM.go`; the flat plan through `SC.setFlat`), the best view and the worker's place. |
| `www/js/app.js`, `edit.js` | State, undo, flow, settings and their migration; fingers on the view. |
| `www/js/build.js`, `solarui.js`, `sunui.js`, `share.js` | The four tabs and the cards; App settings in parts (`share.js`). |
| `www/js/draw.js`, `kitui.js`, `doc.js`, `guide.js` | Draw; App settings for panels and kit; the design document, Project details, the Company sheet with the logo, additional notes; the guide. |
| `docs/arka-link-solution.md` | The plan for SuryaX on Arka's database and the Order (PO), not built. |
| `www/js/picture.js`, `tools.js`, `ui.js`, `store.js`, `main.js`, `v4/` | Map picture and Trace, measuring, sheets and number pad, storage, start-up and demo links, old plan reader. |
| `android/` | A small Android app showing `www/` with camera, file picker, sharing (`RoofNative.shareFile`). No libraries. Label under the icon: "SuryaX". Application id `in.stgreenenergy.roofplanner` (kept: a new id would install as a second app). |
| `design/` | The ST Green logo files and the app icon's drawing (`app-icon.py`). |
| `test/blocks.test.js`, `test/v4.test.js`, `test/ui/fingers.cjs` | Engine tests; old engine; finger tests by flow. |

## 9. Words to use on the screen

Fit check, margin, set, joined, Panel models, Equipment, Clearances, overhang, Auto layout, Remove panels,
Rotate 180°, Existing panels, House facing, Per wall, Projection, Column positions, Design PDF, Project
details, Empty places on a set, Panels and structure, Placing the panels, Additional notes, Notes and
approval page, Structure layout plan, Design done by, Client signature, Share the approval sheet, App
settings, Company, ST Green ID. On page 2 SolarSquare's own row names (Client Name, Overhang Possibility,
Additional Note and the rest). For the Arka link: Requirement, Quote, Roof design, Order (printed as the
PO), Order specification, Order revision, Job. Not: what fits, play, table size, panels we fit, glass,
place again, leave out, their panels, TSM view, Settings inside a plan.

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
| 6 Dec | Empty places in the middle of a set by default, not at the side. Back row, per set, shade first: assumptions to confirm (changed at 22:00: front row). |
| 6 Dec, 22:00 | Bharat: empty places in the middle of the **front** row by default; a place in winter shade stays empty first (kept). |
| 6 Dec, 22:00 | Bharat: "6 kW can be set on 5 kW structure right? if the panels are 600 W": 6 kW with panels of 600 W and up goes on one 5 kW set (10 places), not two 3 kW sets joined. |
| 6 Dec, 22:15 | The 6 kW rule in full: 600 W and up is 10 panels on one 5 kW set; below 600 W is 11 panels on the 6 kW structure (two 3 kW sets joined, 12 places). |
| 6 Dec, 22:15 | Design PDF: the Notes and approval page goes (10 pages). "Solar Done Right" on the first page only. The structure plan page is headed "TSM view" as SolarSquare does. The credit moves off every page to the first and the last page. (Changed later: the approval page stays with a setting, 22:41; not "TSM view", 22:41; the credit on page 1 only and no tag line, 23:43.) The top views become a true plan but must keep their look ("don't make it ugly it looks good right now"). |
| 6 Dec, 22:15 | The app will be renamed with a Sanskrit name or one from the stories of the Hindu gods, to sell it to others later. The company on the app and on the document stays ST Green Energy. |
| 6 Dec, 22:41 | The Notes and approval page stays, as the last page, with a Settings choice: in the PDF, as a separate PDF, or left out. The customer's signature is also taken in the site book he prints himself. |
| 6 Dec, 22:41 | Not "TSM view": a proper professional heading. Taken as "Structure layout plan" (Claude's words, to confirm). |
| 6 Dec, 22:41 | The Top button of the app: "keep whatever is better for the app". Decided by Claude: Top shows a flat plan (orthographic); tilting the view goes back to 3D. |
| 6 Dec, 22:41 | He rejected the six names and the three credit designs proposed at 22:15. A second round of both was proposed. |
| 6 Dec, 22:41 | Later, not now: accounts, organisations and a database; "Prepared by" on the document will be the person logged in. |
| 6 Dec, 23:19 | The two signature boxes are named as on SolarSquare's site form: "Design done by" and "Client signature". Not "For ST Green Energy" with Shravan under it: "i developed the app i won't be always making the design". The developer is the credit only; the person who made the design is the plan's executive. |
| 6 Dec, 23:19 | "don't clutter the pdf pages with repeated info": a detail is printed once, not on every page. |
| 6 Dec, 23:43 | The credit: "only on front page and minimal". No credit on the last page. |
| 6 Dec, 23:43 | The app's name: "suryax: solar roof planer", written as **SuryaX: Solar Roof Planner**. |
| 6 Dec, 23:43 | "put the st green logo properly in the app bro our latest new logo design": the S7 Sketch Stack logo in the app and on the document, in place of the gold dot and the name in letters. |
| 6 Dec, 23:43 | "remove solar done right line from first page too": the tag line is printed nowhere. |
| 6 Dec, 23:43 | "this time let me see the whole pdf": all 11 pages were built by a test copy and sent to him as a PDF and on the canvas, before the build. |
| 7 Dec, 00:05 | Page 2: "keep it like solar square all the things they like the list and also the additional points too". Every row of SolarSquare's Project details page, in their order. Payment type stays. This page is the exception to "no repeated info". |
| 7 Dec, 00:05 | Last page: "keep it like solar square the signature boxes": two plain boxes with the name under each. |
| 7 Dec, 00:05 | "on the list page of the app remove suryax from there we'll design that later": Home carries the ST Green logo and no app name. |
| 7 Dec, 00:05 | He rejected the first SuryaX logo (the X as a roof under the sun): "redesign from scratch a new concept of logo in sunlit style". Round 2 had three concepts (dropped at 00:20, see open point 16). |
| 7 Dec, 00:20 | "just improvise our roof planer icon whatever the icon was for the roof planer app improvise that with sunlit style": the app icon is the Roof Planner icon (a house with panels and the sun's path) redrawn in the Sunlit finish. The SuryaX logo concepts of rounds 1 and 2 are dropped. |
| 7 Dec, 00:20 | "keep the name suryax: solar roof planer and don't put the name in the app for now": no screen of the app shows the name. Claude's reading, to confirm: the label under the icon on the phone is "SuryaX" (Android needs one), and the credit line of page 1 keeps the name (decided 6 Dec 23:43). |
| 7 Dec, 00:20 | "make option till g+5": floors G to G+5 everywhere a number of floors is picked. |
| 7 Dec, 00:20 | "for additional notes i can put them through settings the points and the list for now keep this one": the additional notes are edited in Settings as a list of points; the five drafted points are the defaults for now. |
| 7 Dec, 00:20 | "make the settings organized so that it doesn't make confusion": Settings in six parts, each on its own sheet. |
| 7 Dec, 00:20 | "now build the app": version 5.4.0 with every item agreed from 6 Dec 22:00 on. |
| 7 Dec, 03:43 | "the company details ... it should be in the app settings ... like logo and details ... the settings of pdf and all should be in the app settings not while designing the client plan", "keep the app settings separate from the plan settings": App settings on Home only, with Company (and its logo) as a part; a plan holds only its Project details. |
| 7 Dec, 03:43 | "for additional note keep point no.1 from solar square, point 3 and point 5 for now exact word to word and no blanks and all just like them and the table like them exactly": the three points word for word as the default; page 2's tables as theirs. The additional notes are changed in App settings, not per lead. |
| 7 Dec, 03:43 | "keep this logo you made right now 5.4 logo": the 5.4 app icon is approved. |
| 7 Dec, 03:43 | "for st green id it will fetch from the lead page of crm app arka from it's database", "this plan will be attached in our arka crm", "the app saves the plans on the phone too along with database", exported videos only on the phone in a chosen folder that a reinstall finds again, the PO's final details kept in one place with a proper term, "make a github repo for this app and use the arka database". Answered with a solution, not built: `docs/arka-link-solution.md`. The paper format (like SolarSquare's site assessment form) comes later. |

## 11. Open points and assumptions (confirm with Bharat)

1. 3 kW set: columns 2,180 apart is calculated (ASK's 2x3 top view not received).
2. Joint of two sets: lap taken as 150 (his "I guess"), so 1,300 between the sets' columns. To measure once.
3. 8 kW taken as 4 + 4 (ZAM 5 + 3), 10 kW as 5 + 5. He only stated 6 kW.
4. Chemical anchors per base plate: 4.
5. Panel sizes are from web datasheets. Waaree 605 to 630 taken as 2,382 long (a 2,465 version exists and
   does not fit the kit). Reliance 710 HJT size not confirmed.
6. Lattice tower shade 25%, antennas 60%: assumptions. Tree 85% and 45% follow published measurements.
7. The default panel of a new plan is Waaree 580 W.
8. Company lines on the document: 97626 69501 · 97626 69702 and stgreenenergy.in on page 1 only. The logo is
   the S7 Sketch Stack (he calls it "our latest new logo design"; he has not named a final logo, so it may
   change).
9. **The additional notes are SolarSquare's points 1, 3 and 5, word for word** (his choice, 7 Dec 03:43;
   the five drafts of 5.4 are gone). Two of them name a "Design Approval Payment" and a "payment milestone
   following Design Approval": if ST Green has no such payment stage, the words promise one. "16-20
   meters will be added in the Budgets for each floor beyond G+2" is SolarSquare's budget rule. Changed in
   App settings, Design PDF, Additional notes.
10. "Offering type" on page 2 is SolarSquare's product line (theirs reads a product name): what ST Green
    writes there is not known. It prints "To be confirmed" until typed in Project details.
11. Empty places: 6 kW with 11 panels of 580 W on two joined 3 kW sets puts its one empty place in the
    middle of the front row of the first set (slot 1). He has not said which set.
12. 6 kW on one 5 kW set: 10 × 600 W = 6.0 kW, 10 × 620 W = 6.2 kW, only with panels 1,134 wide. 3 frames
    instead of 4, no empty place, purlin line 5,950 instead of 7,110. To ask ASK once: 10 of the 2,382 long
    panels on this set. Other sizes keep their sets (8 kW as 4 + 4, 10 kW as 5 + 5). The rule in the code is
    general (one set with exactly the panels comes first); today it changes only 6 kW.
13. 3D models (5.3) are drawn for the eye only. The engine and the shade use the measured shapes as before.
14. The app's name is **SuryaX: Solar Roof Planner** (the capital X and the spelling Planner are Claude's
    reading of "suryax: solar roof planer"). Two quick web searches found no solar software named SuryaX.
    Near names in solar: Suryatech (AHAsolar's app for rooftop solar work), SuryaLogix (solar monitoring),
    SolarX (a startup challenge of the International Solar Alliance). Trade mark register, Play Store and
    domains are not checked. Rejected before: Mihira, Vishwakarma, Chhaya, Sanjaya, Dhruva, Akshaya (round 1);
    Vyuha, Pushpak, Syamantak, Meru, Shanku, Khaga, Tvashta, Trinetra (round 2). Not Arka, Aruna or Konark
    (taken in solar).
15. **The label under the icon is "SuryaX"** (Claude's choice: Android needs a label, and the full name is
    too long for it). He has not objected; another label (for example "ST Green") is one line in
    `AndroidManifest.xml`.
16. **The app icon is approved** (7 Dec 03:43, "keep this logo you made right now 5.4 logo"). It is the
    5.3 icon (cream house with a mumty, two panel tables, the sun on a dotted gold path, on a green plate
    and a deep green tile) redrawn with gloss, shading and depth. The PDF's credit carries it at 36 px. Logo concepts dropped before it: round 1, an X made of sun
    rays over a roof with panels; round 2 (on the PDF canvas), A Plan sheet, B Roof block, C Words and sun.
17. The credit line of page 1 carries the app's name and icon (Claude's choice: without the name the line
    reads as if Shravan had made the customer's design, which he does not want). Credit designs rejected
    before: a title block, a signature line, a small mark (round 1); a deep green band, a name lockup, a
    design seal (round 2); any credit on the last page.
18. The approval page setting's place (Settings, Design PDF) and its three choices ("Last page of the
    PDF", "Separate PDF", "Not included") are Claude's words. Default: last page of the PDF.
19. "Design done by" is Claude's wording of SolarSquare's "DEV Done By" (what DEV stands for there is not
    known); the other candidate is "Site survey done by". "Client signature" is his word.
20. The list of repeated details cut from the pages is Claude's (footers, the table of page 3 with one
    table, the picture of page 4, the System size row of page 10). He has seen the sample PDF and did not
    object.
21. The flat plan shows the house with 3.5 m of ground all round (Top) and 6 m (Trace): Claude's numbers.
22. Home will be designed later (he said so on 7 Dec 00:05). Splash and About are not drawn.
23. The ST Green ID is typed by hand in Project details until the Arka link is built. Left empty, page 2
    prints "To be confirmed" and page 1 shows none (5.4 printed the plan's own number, `STG-` and the plan
    id, which is not an ST Green ID).
24. A logo of App settings, Company is any PNG or JPG; it is drawn at most 84 px tall and 520 px wide at
    the head of a page. An SVG may fail to load on some phones: use PNG or JPG.
25. Page 2 drops the panel count and model from Project Capacity (kWp only, as SolarSquare), since page 1
    carries them ("no repeated info").

## 12. Not built yet, in the order planned

Waiting for Bharat first: Offering type (open point 10); his yes, or changes, to the Arka link
(`docs/arka-link-solution.md`, section 9: ten decisions); a photo of today's paper PO.

0. **A repository of its own** (asked 7 Dec 03:43). Claude's session could not create one ("Resource not
   accessible by integration"), so he makes it: an empty private repository `suryax` on the
   `shravanships2` account, the Claude GitHub app given access to it, and the two secrets
   `ARKA_KEYSTORE_BASE64` and `ARKA_KEY_PASSWORD` (the same values as in `ark`, from the password manager:
   another key makes every phone uninstall SuryaX, which today deletes its plans). Then a session moves
   the code with its history: `git subtree split --prefix=roof roof-planner` into the new repository's
   `main` at its root, the workflow moved to `.github/workflows/suryax.yml` with the paths without `roof/`,
   the release tag `test-latest`, no release while the signing secret is missing, and the handover and
   README paths changed. The `roof/` folder of `ark` then gets a note that it is frozen. The database
   changes stay in `ark` (`supabase/migrations`), because the database is Arka's.
A to D. **The Arka link** (`docs/arka-link-solution.md`, section 8): A, Arka's database (roof plans and
   versions, the leads lookup, the company settings); B, SuryaX 6.0 (login, New plan from a lead, saving to
   Arka with an outbox, the chosen folder found again after a reinstall); C, the Roof design card in
   Arka; D, the Order (PO) and its revisions. Each after his yes; A, C and D by Arka's rules.
1. Site pack for the team: marking sheet at a larger scale, material list (the count already equals the invoices).
2. The way past check (600 mm); the green margin patch in the top view.
3. Typing a side or a diagonal later in Shape, with the solver.
4. Sun extras: direction from a shadow, shadow check, sun path.
5. The cutting (site-cut) structure in full: free lengths, legs on different levels.
6. Hindi on the document. Windows version.
7. Accounts, organisations and a database (to sell the app to other installers); "Prepared by" on the
   document is then the person logged in. For ST Green this comes with the Arka link (steps A and B).
8. The Home screen, a splash and About with the app's own look, once he designs them.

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
- In `scene.js` the name `flat` is the function that makes a flat slab: the flat plan's state is `flatV`.
- In the flat plan every pick and every screen sum must go through `SC.view()` (the camera in use), never
  the perspective camera directly.
- The flat plan shows only its box: a 3D view shows the ground past the box by itself, a plan straight
  down does not. Top and Trace add a ring of ground on purpose (`A.fitBox({ around })`).
- Saved settings keep the defaults of the day they were saved: a new default needs a step in
  `loadSettings` (`app.js`) and a higher `SETTINGS.version` (`engine/plan.js`).
- A function given straight as a click handler gets the click event as its first argument:
  `onclick: H.settings` opened nothing once `H.settings` took a part name. Write `onclick: () => H.settings()`.
- In Claude's cloud session playwright is in `/opt/node-tools/node_modules` (set `NODE_PATH`).
- The pictures of the PDF are loaded once and kept (`loadArt` in `doc.js`); a logo changed in App
  settings is a new source, so the cache is keyed by the source, not only by the name.
- Plans live in the WebView's IndexedDB: uninstalling SuryaX or Clear data deletes every plan on the
  phone. Until the Arka link (step B), a plan that matters is shared as a plan file.
- The session's GitHub access reaches only the repositories attached to it and cannot create one.
