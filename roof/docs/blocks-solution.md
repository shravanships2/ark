# Roof Planner 5: the Blocks solution

Written 2 Dec 2026. Status: **BUILT as version 5.0.0** (Bharat said "now build the app", 2 Dec 2026,
15:01). Builds 1 and 2 of section 4 are in it, and from build 3: tracing many buildings, copy, old plans
read, Report a problem. Not yet: the open data test, the Windows app on this engine. The page he reads, with the drawings,
is the artifact "Roof Planner Blocks" (https://claude.ai/artifact/7XNsBEfeaKe88qTB7yJk2S). This file is the
same solution in the detail the builder needs.

It replaces section 1r of `claude/roof-planner-next-version.md` (the two bugs, Levels, Google): all of that
is folded in here.

## 1. What Bharat asked (2 Dec 2026)

His words, sorted:

1. A phone app where he can put floor on floor, a room, a mumty or anything, at any height, in any shape,
   with an easy interface. Phone first, then Windows. His executive designs on site.
2. Measure in mm from now on, with a feet converter. A small margin of error.
3. Anything on the neighbour's house too: room, mumty, tank, parapet walls, even solar panels. Height of
   neighbours and of their things can be set.
4. The most realistic and accurate sun and shadow. Two daily questions: do the panels fit, and where does
   shade fall.
5. The system 200 to 300 mm from the wall, changed in Settings.
6. Too many neighbour houses had to be drawn one by one.
7. Moving panels is buggy and not responsive. The camera is stuck to a point, zooms by itself, and goes
   through the building. He wants zoom "like a photo", anywhere in the 3D world.
8. Better looking blocks and a better render.

His video (12 s, the Windows app's sun video, 21 Dec, customer with 3.08 kW and 5 panels): a small house
with a raised structure between four neighbours, all drawn as bare boxes. One real neighbour has panels,
all have parapets. None of that could be drawn.

## 2. The decisions

### 2.1 Everything is a block

- A block is an outline (starts as a rectangle, any shape, any angle), a height, and an optional parapet.
- A block stands on what is under it: the ground, a floor, a room, a mumty, the neighbour's roof. Its
  bottom is the top of that block, plus an optional lift. Moving the lower block moves everything on it.
- Every block has the same five moves: slide, stretch, raise, turn, change shape. Plus copy and delete.
- A house is blocks on blocks. Floors of different shapes and heights are the normal case.
- Panels are a block too: "Our system" is counted in kW; "Panels already there" only cast shade and go on
  any roof, the neighbour's included.
- A neighbour is a building like ours, built with the same tools.
- Four shapes under all the names: straight sided block (prism), round block, tilted sheet on legs, tree.
  A fifth, the flat zone (keep free, walkway), has no height.

Ready blocks in the Add tray:

| Group | Blocks |
|---|---|
| House | Floor, part floor, room, mumty, wall or parapet, chajja, balcony |
| On the roof | Duct (tattar), tank 500 to 2000 L, tank on a stand, AC, water heater, dish, tin shed, pots, keep free area, other thing |
| Around | Neighbour building, tree, pole or tower, hoarding |
| Solar | Our system, panels already there |

### 2.2 The phone screens

- The 3D view fills the screen. One green Add button. Four tabs: Build, Solar, Sun, Share.
- Right edge: Top, Fit, and a Turn pad for one thumb (hold and slide to turn and tilt).
- Add opens a sheet with the tray. The new block lands on the surface under the middle of the screen.
- A picked block shows stretch dots on its edges, a raise arrow, and a card: length, width, height, distance
  from two walls, parapet, each a number that opens the pad. Actions: Shape, Turn, Copy, Delete.
- Shape mode: corners become handles; tap an edge to add a corner; type any edge length; square snap on.
- The number pad has three units: mm, ft in, m. `12'6"` saves as 3,810 mm. It always saves mm.

The complicated house he described (terrace over the whole house, odd shaped part second floor, a room
on it, a lower odd shaped mumty against it):

1. Trace or type the ground outline. Tap "2 floors" or type the height.
2. Add, Part floor. It lands on the terrace. Drag its corners, type the wall lengths.
3. Add, Room. Drag it onto the second floor. It stands on it by itself.
4. Add, Mumty. Push it against the second floor, shape it, type a lower height.
5. Parapet where there is one: one switch, then the height.

### 2.3 Touch and move

- Tap picks. A drag that starts on the picked block moves it. Press and hold (350 ms) on any block lifts
  and moves it without picking first. A drag that starts anywhere else moves the view.
- During a drag only the mesh moves, every frame. The engine runs after the drop, in a worker. The screen
  never waits for it.
- Snaps to walls, to edges of other blocks and to the wall gap line. Live distance from two walls in mm.
  A short buzz on each snap.
- Dropped on another block it stands on it; dragged off it comes down.

### 2.4 The camera

Like Google Maps and the photo gallery. No fixed centre.

| Gesture | What it does |
|---|---|
| One finger | Slides the view |
| Pinch | Zooms on the spot between the fingers; that spot stays under them |
| Twist | Turns the view around that spot |
| Two fingers up or down | Tilts, straight down to eye level |
| Double tap | Comes closer to that spot |

Rules: the app never moves the camera by itself (only fingers, Fit, Top, and the first opening of a plan).
The camera cannot enter a block or go under the ground; near a surface the zoom slows and stops, so the
view never cuts through a building.

### 2.5 Millimetres and the real margin of error

Every size is an integer in mm. Feet show small under the mm (a setting). Old plans in feet are converted
on opening.

mm on the screen do not make a plan accurate; the measuring does:

| What | Measured with | Good to about |
|---|---|---|
| Walls of our roof | Steel tape or laser meter | 5 mm |
| Roof out of square | One diagonal: the app says what it expects, the executive types what he gets | 10 mm |
| Things on our roof | Tape from two walls | 10 mm |
| Gap to a neighbour | Laser meter, or traced from the map picture | 5 mm, or 300 mm and more when traced |
| Height of a neighbour | Counted floors, the phone's tilt tool, a laser meter with tilt | 300 to 500 mm, 1 in 20, about 1 in 100 |

(The laser meter figures are typical ones, to be checked on a site.)

On 21 Dec at 9 am in Agra the sun is 20.7 degrees up: a shadow is 2.64 times the height. A neighbour's
height wrong by 300 mm moves its shadow edge on our roof by about 800 mm.

So:
- Fit uses taped numbers only and answers in mm: "fits with 45 mm to spare", "short by 120 mm".
- Every number remembers how it was got: tape, laser, phone, floors, traced, typed, finger.
- A neighbour's shadow is drawn with a lighter doubt strip as wide as its height error. A panel in the
  strip is amber: measure that neighbour better or move the panel.
- Advice given to Bharat: a laser distance meter with a tilt reading for each executive.

### 2.6 Sun and shadow

- Sun position: the NOAA equations already in `engine/sun.js`, for the exact place, date and minute.
- True north from the map picture, not the phone compass (10 degrees of compass error moves a 9 am winter
  shadow about 450 mm per metre of height).
- Shade numbers come from geometry, not from the picture: for sample points on every panel, the line to
  the sun is tested against every block, every 5 minutes on 21 Dec and through the year.
- The picture uses the same sun vector.
- The sun is a disc of about 0.53 degrees: a shadow edge is soft by about 9 mm per metre of travel. The
  soft part counts as shade.
- The check stays: no shade on any panel on 21 Dec, 9 am to 3 pm (Settings).

Which neighbours count (Agra, whole year, 9 am to 3 pm): the longest shadow as a multiple of how much
taller the building is than the panels, by the direction the building lies in.

| Direction | E 90 | 110 | SE 130 | 150 | S 180 | 210 | SW 225 | 250 | W 270 |
|---|---|---|---|---|---|---|---|---|---|
| Multiple | 1.12 | 1.60 | 2.74 | 1.61 | 1.22 | 1.61 | 2.11 | 1.02 | 0.80 |

From 275 degrees through north to 85 degrees: never in those hours. The app draws this zone on the map so
the executive draws only the buildings inside it. A building outside it can still touch the light before
9 am or after 3 pm, and the yearly Sun score counts that.

### 2.7 Panels

- Gap from the wall: 300 mm by default, in Settings and per plan. From the inside face of the parapet to
  the edge of the panels. One value for automatic and hand placing.
- Panel sizes from the datasheet in mm (580 W: 2278 x 1134), with the real gap between panels.
- Panels on the top of any block of our house.
- Tables are free: drag one or the whole system, turn to any angle. Green fits, red does not, with the
  reason and the mm.
- Changing the kW always lays the panels again (the fix for the size that would not grow after a hand
  move).
- Structure choice stays: legs, rows, GI or hot dip. Leg heights in mm with feet beside.

### 2.8 Many neighbours, fast

1. Draw fewer: the zone of 2.6.
2. Trace several in one go on the map picture: corners, Next building, floors (G, G+1, G+2, G+3) or a
   typed height.
3. Copy a whole building with everything on it. Ready houses ("G+1 with mumty and parapet") to stretch.
4. Later, after a test on five Agra roofs: outlines from open data. Google Open Buildings v3 covers India
   with free footprints (CC BY 4.0 or ODbL). Google's Solar API (India announced 10 Sep 2026) adds roof
   and height data and is paid. Both are rough: a first sketch the executive corrects. Plain Google Maps
   pictures stay out (terms 3.2.3(c): no tracing).

### 2.9 The look

Soft sky light with a sharp sun shadow; a little shade in corners so blocks sit on each other; light
materials (plaster, concrete slab, brick parapet top, steel, black plastic tank, panel cells and frame);
our house warm, neighbours cool grey, the picked block outlined in gold; sky and light colour follow the
time of day; the map picture on the ground; quality chosen by the phone's speed. Told to Bharat: a clean
architect's model, not a photograph.

## 3. For the builder

### 3.1 What is kept and what is rebuilt

Kept: `engine/sun.js`, the structure rules (legs, tilt from legs, row gap for 21 Dec 9 to 3, leg rule),
the Sun score idea, the check list, sharing, the Android shell, the Arka look in `css/base.css`.

Rebuilt: the roof model (one roof polygon plus axis aligned rectangles becomes blocks), shade (rays
against prisms), panel layout (any top, free tables), the camera, touch handling, units (feet to mm).

### 3.2 Plan file, version 5 (sketch)

All lengths integer mm. One world frame for the whole site: origin at the front left corner of our ground
outline, x along the front wall, y to the back, z up. `site.north` is the compass bearing that the front wall faces, as `roof.faces` is today.

```
plan = {
  v: 5, customer, verify, picture,
  site: { lat, lon, north, wallGap: 300, floorHeight: 3050, parapet: 900 },
  blocks: [ {
    id, kind,                       // 'floor' | 'room' | 'mumty' | 'tank' | 'neighbour' | ...
    shape,                          // 'prism' | 'round' | 'sheet' | 'tree' | 'zone'
    owner,                          // 'ours' | 'n1' | 'n2' ... (which building it belongs to)
    on,                             // id of the block it stands on, or null for the ground
    lift,                           // mm above the top of `on` (a tank stand), usually 0
    outline: [[x, y], ...],         // world mm, prism and zone; round: { cx, cy, r }; sheet: { x, y, w, d, rot }
    h,                              // height mm; sheet: { lo, hi } edge heights; tree: { h, dia }
    parapet: { h, t, edges: [bool] } | null,
    chajja:  { out, edges: [bool] } | null,
    how: { outline: 'tape', h: 'phone', ... },   // tape | laser | phone | floors | traced | typed | finger
    err: { h: 300 }                 // mm of doubt, from `how`, can be typed
  } ],
  solar: {
    target: { kw | panels | 'all' }, panel: { w, h, t, watt, gap }, structure: { ... as today, in mm },
    mode: 'auto' | 'manual',
    tables: [ { id, on, x, y, rot, rows, cols, portrait, lo, hi } ]
  }
}
```

Moving a block applies the same move to every block that stands on it (walk the `on` tree). Dropping a
block on another sets `on`; z is always derived, never stored.

Converter from version 4 (feet): roof outline becomes a floor block; obstacles become blocks on it (a
thing "on a room" keeps that parent); neighbours and trees become buildings and trees; a manual layout
becomes tables where it maps, else the panels are laid again and the plan says so. ft x 304.8, rounded to
1 mm.

### 3.3 Engine

- Geometry kernel on polygons in mm: area, inset (for the wall gap, after the parapet thickness), union
  and difference for keep outs, point in polygon, segment tests. Prisms are polygon plus z0 and z1.
- Ray against a prism is analytic (clip the ray's plan projection against the polygon, then compare z):
  no triangle soup needed. A grid or a simple bounding box tree over blocks for speed.
- Shade: sample points per panel (start with 3 x 6), sun vectors precomputed for 21 Dec 9:00 to 15:00
  every 5 min and for the year set the Sun score uses today. Doubt strip: a second pass with neighbour
  heights plus `err.h`.
- Layout: usable area per top = outline inset by parapet thickness and wall gap, minus blocks standing on
  it grown by the item gap. Candidate table positions on a grid aligned to the chosen facing; score by
  shade; compact block for a target size, as today.
- Everything above runs in a Web Worker. The main thread posts the plan and gets results; a newer request
  cancels an older one.

### 3.4 Camera and touch

- Own controller, not OrbitControls. State: position, yaw, pitch.
- Pivot for every gesture: the scene point under the centroid of the fingers (raycast; the ground plane
  when nothing is hit).
- Pinch: dolly toward the pivot by the pinch ratio; twist: rotate about the vertical through the pivot;
  two finger vertical drag: pitch about the pivot, clamped from 5 degrees above level to straight down;
  one finger: translate so the grabbed point stays under the finger.
- Never inside: after each move push the camera out of any prism along the view ray and keep it at least
  200 mm above the surface below it. Stop the dolly 300 mm from the hit. Near plane from the distance to
  the nearest surface (50 mm to 1 m) so nothing is cut open.
- No automatic moves except Fit, Top, and the first opening.
- Pointer events, 8 px slop before a drag starts, 44 px handles, long press 350 ms.
- Snap: 10 mm steps zoomed in, 50 mm zoomed out; magnetic to edges, wall gap lines and centres within
  12 screen px. Haptic through a new bridge call `RoofNative.vibrate(ms)`.

### 3.5 Render

three.js as now. Standard materials with small textures made in code; edge lines; one sun light with a
2048 soft shadow map fitted to the site each time the sun moves; hemisphere sky light; dark gradient
skirts at wall bases instead of screen space AO; sky by sun height; three quality steps chosen from the
measured frame time.

### 3.6 Tests

- Engine: inset, ray against prism, stack heights, converter. Shade against hand worked cases: a 1 m pole
  in Agra on 21 Dec casts 2.64 m at 9:00, 1.22 m at 12:15, 2.07 m at 15:00 IST.
- Finger tests (Playwright, CDP touch) for every gesture and for the long press lift.
- Two fixtures built by the tests: the site from the video and the complicated house of 2.2.
- A "Report a problem" button in the app: shares the plan file, a picture and the last 50 touches, so a
  bug seen on a real phone can be replayed.

## 4. Build order

Each build is a test app on Bharat's phone. The next starts when he says the last one feels right.

1. **Block world.** Blocks, stacking, any shape and angle, parapets, things on neighbours, panels already
   there, the new camera, direct moving, the mm pad, the sun slider with drawn shadows, the new look.
   He tests: camera and moving on his own phone; builds the complicated house and the site from the video.
2. **Solar and numbers.** Panels on any top, the wall gap setting, free tables, exact shade numbers, Sun
   score, the doubt strip, the diagonal check, fit in mm, check list, share. He tests: one real roof
   against the tape.
3. **Speed.** The zone of neighbours that count, tracing many, copy, ready houses, old plans converted,
   Report a problem. Then the open data test on five roofs. He tests: minutes for a full site.
4. **Windows.** The same engine and screens in the Windows app (Electron), with mouse, a wider layout,
   PDF, video and WhatsApp. He tests: a phone plan opened on the office PC.

## 5. Told to Bharat plainly

- "Most accurate" is decided by the measuring, not by the software. The laser meter is the real fix.
- "Anything, anywhere" and "five minutes" pull against each other: a simple house stays five minutes, a
  house like his example takes fifteen to twenty.
- Speed cannot be felt on the emulator. Build 1 goes to his phone early.
- The signing key is still missing (docs/ACCOUNTS.md step 6): without it each new build needs an
  uninstall and the plans on that phone are lost.

## 6. Bharat's answers (2 Dec 2026, 15:01)

1. Wall gap: from the inside face of the wall. Built: 300 mm from the inside face of the parapet (or the
   roof edge when there is no parapet) to the edge of the panels, in Settings and per plan.
2. Phones: Xiaomi (Mi), Vivo, Oppo, Samsung, Realme. Built for mid range Android: drawing on demand, a
   Fast 3D setting, shade counted in a few tens of ms.
3. Laser meters: no, not for now. The phone's height tool stays, with the doubt check.
4. One floor: usually 10 to 11 ft, changeable; a neighbour's height can be typed by hand. Built: 3,200 mm
   (10' 6") in Settings, a floor height per building, and any height typed in mm, ft in or m.
   No parapet by default: a parapet is added only when turned on.
5. Feet: on the number pad, and on the cards when it fits without clutter. Built: feet small under the
   mm on the cards (Settings can keep them to the pad only).
6. Added: the duct (an opening in the roof with a kerb and a grill, tattar or tin cover, or open).
   Bharat, 16:11: the tattar and the duct are the same thing, it sits on the roof, and the columns of the
   structure may stand on it. Built: one block, Duct (tattar), flush with the roof (kerb 0, a kerb can be
   typed), cover Tattar (an iron grill) by default, or Tin sheet, or Open. On a tattar or a tin cover the
   legs may stand; an open duct keeps the legs and low tables off. Old plans: a tattar becomes a duct
   with a tattar cover, an open area becomes an open duct.
7. Asked: any object on top of any object (yes: a block stands on any block), and extra work on placing
   and moving panels (see the app doc, Solar).
8. Floors resize: drag the dots on the sides, type the length and width on the card, or use Shape to
   move, add or remove corners.

## 7. Figures and sources

Sun at Agra (27.18 N, 78.01 E), IST, from the equations in `engine/sun.js`:

| Day | 9:00 | 12:15 | 15:00 |
|---|---|---|---|
| 21 Dec | 20.7 up from 132, shadow 2.64 x | 39.4 up from 180, 1.22 x | 25.7 up from 222, 2.07 x |
| 21 Mar | 33.9 up from 110, 1.49 x | 63.0 up from 174, 0.51 x | 44.2 up from 241, 1.03 x |
| 21 Jun | 45.0 up from 83, 1.00 x | 86.1 up from 164, 0.07 x | 53.7 up from 273, 0.73 x |

- Google Open Buildings: https://sites.research.google/open-buildings/
- Google on the Solar API in India, 10 Sep 2026:
  https://blog.google/intl/en-in/company-news/5-new-ways-google-is-advancing-sustainable-innovation-in-india/
- Google Maps Platform terms (no tracing): https://cloud.google.com/maps-platform/terms
