/* SuryaX Solar Roof Planner. Copyright (c) 2026 Shravan Chaudhary. All rights reserved.
   Developed by Shravan Chaudhary for ST Green Energy, Agra. Proprietary software:
   not for copying or redistribution without his written permission (see LICENSE.txt). */
/* Builds the scene from a plan: walls, rooms, items, neighbours and trees as solid blocks,
   the roofs panels can go on (main roof, upper floors, mumty), and every possible panel spot
   laid out in rows facing the sun. Heights (z) are in feet above the main roof floor.

   The main roof outline comes from "walking the walls": staff start at the front-left corner and
   walk clockwise, writing each wall's length and whether they turned right (outer corner) or left
   (inner corner). Any shape with straight walls works: L, U, E, T, notches, school blocks. A wall
   marked "slanted" is worked out from the rest (one or two of them). */
(function (root) {
  const RP = root.RP || (root.RP = {});
  const G = RP.geom, SUN = RP.sun, PL = RP.plan;
  const MM = 304.8;
  const PANEL_GAP = 20 / MM; // 20 mm between modules
  const UNDER_CLEAR = 0.5; // an item under the panels keeps 6 inches below them
  const rad = SUN.rad, deg = SUN.deg;

  const norm360 = (b) => ((b % 360) + 360) % 360;
  const angDiff = (a, b) => ((((a - b) % 360) + 540) % 360) - 180;
  const num = (v) => typeof v === 'number' && isFinite(v);
  const pos = (v) => num(v) && v > 0;
  const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
  const TOL = 0.5; // half a foot: tape differences below this are noise

  /* Horizontal unit vector (roof frame) pointing towards compass bearing beta. */
  function bearingVec(beta, aFaces) {
    const t = rad(beta - aFaces);
    return [Math.sin(t), -Math.cos(t)];
  }

  function sideBearings(aFaces) {
    return { A: norm360(aFaces), B: norm360(aFaces + 90), C: norm360(aFaces + 180), D: norm360(aFaces + 270) };
  }

  /* Compass bearing of a direction given in the roof frame. */
  const bearingOf = (v, aFaces) => norm360(aFaces + deg(Math.atan2(v[0], -v[1])));

  const SIDES = ['A', 'B', 'C', 'D'];
  // nominal wall directions while walking clockwise (screen frame, y down): 0 right, 1 down, 2 left, 3 up
  const DIRV = [[1, 0], [0, 1], [-1, 0], [0, -1]];
  const FACES = ['front', 'right', 'back', 'left']; // which way a wall with that direction faces (out of the house)

  /* Point at distance r0 from P0 and r1 from P1, on one side of the line P0 -> P1
     (side +1 is towards +y when the line runs along +x). Null if the lengths cannot meet. */
  function triPoint(P0, r0, P1, r1, side) {
    const dx = P1[0] - P0[0], dy = P1[1] - P0[1], d = Math.hypot(dx, dy);
    if (!(d > 1e-9) || r0 + r1 < d - 0.05 || Math.abs(r0 - r1) > d + 0.05) return null;
    const a = (r0 * r0 - r1 * r1 + d * d) / (2 * d);
    const h = Math.sqrt(Math.max(0, r0 * r0 - a * a));
    const ex = dx / d, ey = dy / d;
    return [P0[0] + a * ex - side * h * ey, P0[1] + a * ey + side * h * ex];
  }

  /* Do two segments cross (not just touch at an end)? */
  function segsCross(a, b, c, d) {
    const o = (p, q, r) => (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0]);
    const o1 = o(a, b, c), o2 = o(a, b, d), o3 = o(c, d, a), o4 = o(c, d, b);
    return o1 * o2 < -1e-9 && o3 * o4 < -1e-9;
  }
  function selfCrossing(poly) {
    const n = poly.length;
    for (let i = 0; i < n; i++)
      for (let j = i + 2; j < n; j++) {
        if (i === 0 && j === n - 1) continue;
        if (segsCross(poly[i], poly[(i + 1) % n], poly[j], poly[(j + 1) % n])) return true;
      }
    return false;
  }

  /* Clean copy of the typed walls: lengths as numbers or null, turns R/L, slanted flags, and the
     direction of a slanted wall when it was drawn (angle in degrees, 0 = right, 90 = down). */
  function wallsOf(roof) {
    const list = Array.isArray(roof.walls) ? roof.walls : [];
    return list.map((w) => ({ len: pos(w && w.len) ? w.len : null, turn: w && w.turn === 'L' ? 'L' : 'R', slanted: !!(w && w.slanted), angle: w && num(w.angle) ? w.angle : null, m: w && w.m === false ? false : true }));
  }
  const unit = (ang) => [Math.cos(rad(ang)), Math.sin(rad(ang))];
  const nearestAxis = (v) => (Math.abs(v[0]) >= Math.abs(v[1]) ? (v[0] >= 0 ? 0 : 2) : v[1] >= 0 ? 1 : 3);

  /* The outline from the walk. Returns { poly, walls, W, H, area, computed, gap, dirs, ... } or
     { error, walk } when the walls cannot make a roof (walk: the open path, for the sketch).
     One rule for every wall: a measured length is kept; a square wall stays square to the house
     (from the turns, or as drawn); a length or angle that only comes from the drawing moves as
     little as needed to close the walk; an empty wall or a slanted wall that was only ticked is
     worked out from the rest. What cannot be closed is reported as a gap. */
  function outline(roof) {
    const ws = wallsOf(roof);
    const n = ws.length;
    if (n < 3) return { need: true, error: 'Type or draw the walls of the main roof in step 2: round the roof clockwise from the front-left corner, one line per wall.' };
    // nominal directions from the turns
    const dirs = [0];
    for (let i = 1; i < n; i++) dirs.push((dirs[i - 1] + (ws[i - 1].turn === 'R' ? 1 : 3)) % 4);
    const rights = ws.filter((w) => w.turn === 'R').length, lefts = n - rights;
    const drawn = ws.some((w) => w.angle != null);
    const dv = ws.map((w, i) => (w.angle != null ? unit(w.angle) : DIRV[dirs[i]]));
    const typed = ws.map((w) => (w.len == null ? 10 : w.len));
    const walkPts = (lens) => { const p = [[0, 0]]; for (let i = 0; i < n; i++) p.push([p[i][0] + dv[i][0] * lens[i], p[i][1] + dv[i][1] * lens[i]]); return p; };
    const bad = (error) => ({ error, walk: walkPts(typed), dirs });
    if (!drawn && rights - lefts !== 4) return bad('The turns do not add up: walking clockwise round a roof you turn right 4 times more than left (a rectangle is 4 rights; each notch adds a left and a right). Check the right/left marks' + (rights - lefts === -4 ? ' (this walk goes anticlockwise).' : '.'));
    const words = (i) => 'wall ' + (i + 1);
    // what has to be worked out from the rest: empty square walls (one unknown each) and slanted
    // walls with no drawn angle or no length (two unknowns each); the walk closes with 2 equations
    const blanks = [], free = [];
    ws.forEach((w, i) => { if (!w.slanted) { if (w.len == null) blanks.push(i); } else if (w.angle == null || w.len == null) free.push(i); });
    if (free.length === 0) {
      if (blanks.length > 2) return bad('Leave at most two walls empty. Type ' + blanks.slice(2).map(words).join(' and ') + '.');
      if (blanks.length === 2) {
        const [i, j] = blanks, a = dv[i], b = dv[j];
        if (Math.abs(a[0] * b[1] - a[1] * b[0]) < 1e-6) return bad(words(i) + ' and ' + words(j) + ' run the same way, so only one of them can be left empty. Type one of them.');
      }
    } else if (free.length === 1) {
      const sIdx = free[0];
      if (blanks.length > 1 || (blanks.length === 1 && ws[sIdx].len == null))
        return bad('With a slanted wall worked out, every other wall needs its length (one may be empty when the slanted wall is measured). Type ' + words(blanks[0]) + '.');
    } else if (free.length === 2) {
      if (blanks.length || free.some((i) => ws[i].len == null)) return bad('With two slanted walls worked out, type the length of every wall (or draw the outline, which gives their angles).');
    } else return bad('At most two slanted walls can be worked out. Draw the outline instead: a drawn wall keeps its angle, so any number of slanted walls is fine.');
    const fit = fitWalk(ws, dv);
    const vec = fit.vec;
    const computed = {}, corrected = [];
    for (let i = 0; i < n; i++) {
      const L = Math.hypot(vec[i][0], vec[i][1]);
      const s = fit.spec[i];
      if (s.kind === 'len' || s.kind === 'vec') {
        if (L <= 0.05) return bad(words(i) + (ws[i].slanted ? ' (slanted)' : '') + ' comes out as nothing: the other walls already close the roof that way. Check the lengths and the turns.');
        if (ws[i].len == null || Math.abs(L - ws[i].len) > 0.01) computed[i] = L;
      }
      if (s.kind === 'len' && (vec[i][0] * dv[i][0] + vec[i][1] * dv[i][1]) < 0) return bad(words(i) + ' comes out as nothing: the other walls already close the roof that way. Check the lengths and the turns.');
      if ((s.kind === 'ang' || s.kind === 'vec') && ws[i].angle != null) {
        const a = deg(Math.atan2(vec[i][1], vec[i][0]));
        if (Math.abs(angDiff(a, ws[i].angle)) > 0.5) corrected.push(i);
      }
    }
    const gap = fit.gap;
    // corners from the start; the last corner snaps back to the start (tape error on the last wall)
    const pts = [[0, 0]];
    for (let i = 0; i < n - 1; i++) pts.push([pts[i][0] + vec[i][0], pts[i][1] + vec[i][1]]);
    if (G.area(pts) <= 1e-6) return bad('The outline comes out inside-out or flat. Walk clockwise: the front wall first from the left corner, right turns at the outer corners.');
    if (selfCrossing(pts)) return bad('The outline crosses itself. Check the right/left marks and the lengths against the sketch.');
    const bb = G.bbox(pts);
    for (const p of pts) { p[0] -= bb[0]; p[1] -= bb[1]; }
    const walls = pts.map((p0, i) => {
      const p1 = pts[(i + 1) % n];
      const len = Math.hypot(p1[0] - p0[0], p1[1] - p0[1]);
      const t = [(p1[0] - p0[0]) / (len || 1), (p1[1] - p0[1]) / (len || 1)];
      const dir = ws[i].slanted || ws[i].angle != null ? nearestAxis(t) : dirs[i];
      return { i, p0, p1, len, t, n: G.edgeNormal(p0, p1), dir, nominal: dirs[i], slanted: ws[i].slanted, drawn: ws[i].angle != null, measured: ws[i].m && ws[i].len != null, faces: FACES[dir], typed: ws[i].len, k: i + 1, angle: deg(Math.atan2(t[1], t[0])) };
    });
    const slanted = walls.filter((w) => w.slanted).map((w) => w.i);
    // corners where the walk does not turn: two walls in one straight line (a corner added on the
    // drawing and not moved yet, or a joint the measurer marked). Reported, never removed here.
    const inline = [];
    for (let i = 0; i < n; i++) if (Math.abs(angDiff(walls[(i + n - 1) % n].angle, walls[i].angle)) < 1) inline.push(i);
    return { poly: pts, walls, n, W: bb[2] - bb[0], H: bb[3] - bb[1], area: G.area(pts), computed, corrected, gap, dirs, slanted, inline, kind: n === 4 && !slanted.length ? 'rect' : 'poly', rights, lefts };
  }

  /* Closes the walk with the smallest change to what is least certain. Each wall is one of:
     fixed (square, measured), len (square, length to find: empty, or from the drawing),
     ang (slanted, measured: its angle to find, drawn angle as a hint), vec (slanted, length to
     find too). Weights: a measured value is not a variable; a drawn value pulls with weight 1
     (feet); an unknown only with a trace, so it follows the closure. The closure itself is a
     heavy penalty, and whatever it cannot absorb is returned as the gap. Gauss-Newton; the
     problem is tiny (at most 2 unknowns per wall) and nearly linear. */
  function fitWalk(ws, dv) {
    const TINY = 1e-4, W = 1e4;
    const vars = [];
    const spec = ws.map((w, i) => {
      const u = dv[i], hasLen = w.len != null, measured = hasLen && w.m, hint = w.angle != null;
      if (!w.slanted) {
        if (measured) return { kind: 'fixed', u, L: w.len };
        const idx = vars.length;
        vars.push({ x0: hasLen ? w.len : 10, w: hasLen ? 1 : TINY });
        return { kind: 'len', u, idx };
      }
      if (measured) {
        const idx = vars.length;
        vars.push({ x0: Math.atan2(u[1], u[0]), w: (hint ? 1 : TINY) * w.len * w.len, ang: true });
        return { kind: 'ang', idx, L: w.len };
      }
      const idx = vars.length, L0 = hasLen ? w.len : 10, wt = hint && hasLen ? 1 : TINY;
      vars.push({ x0: u[0] * L0, w: wt }, { x0: u[1] * L0, w: wt });
      return { kind: 'vec', idx };
    });
    let x = vars.map((v) => v.x0);
    const m = x.length;
    const vecOf = (s) => (s.kind === 'fixed' ? [s.u[0] * s.L, s.u[1] * s.L] : s.kind === 'len' ? [s.u[0] * x[s.idx], s.u[1] * x[s.idx]] : s.kind === 'ang' ? [s.L * Math.cos(x[s.idx]), s.L * Math.sin(x[s.idx])] : [x[s.idx], x[s.idx + 1]]);
    const closure = () => { const R = [0, 0]; for (const s of spec) { const v = vecOf(s); R[0] += v[0]; R[1] += v[1]; } return R; };
    for (let it = 0; it < 40 && m; it++) {
      const R = closure();
      const J0 = new Array(m).fill(0), J1 = new Array(m).fill(0);
      for (const s of spec) {
        if (s.kind === 'len') { J0[s.idx] += s.u[0]; J1[s.idx] += s.u[1]; }
        else if (s.kind === 'ang') { J0[s.idx] += -s.L * Math.sin(x[s.idx]); J1[s.idx] += s.L * Math.cos(x[s.idx]); }
        else if (s.kind === 'vec') { J0[s.idx] += 1; J1[s.idx + 1] += 1; }
      }
      // exact closure first (KKT: priors as the cost, the closure as the constraint); when the
      // unknowns cannot close the walk (singular), the heavy penalty closes what it can
      let d = null;
      {
        const A = [], b = [];
        for (let i = 0; i < m + 2; i++) A.push(new Array(m + 2).fill(0));
        for (let i = 0; i < m; i++) { A[i][i] = vars[i].w; A[i][m] = J0[i]; A[i][m + 1] = J1[i]; A[m][i] = J0[i]; A[m + 1][i] = J1[i]; b.push(-vars[i].w * (x[i] - vars[i].x0)); }
        b.push(-R[0], -R[1]);
        const sol = gauss(A, b);
        if (sol && sol.every((v) => isFinite(v))) d = sol.slice(0, m);
      }
      if (!d) {
        const A = [], b = [];
        for (let i = 0; i < m; i++) {
          A.push(new Array(m).fill(0));
          for (let j = 0; j < m; j++) A[i][j] = W * (J0[i] * J0[j] + J1[i] * J1[j]);
          A[i][i] += vars[i].w;
          b.push(-(W * (J0[i] * R[0] + J1[i] * R[1]) + vars[i].w * (x[i] - vars[i].x0)));
        }
        d = gauss(A, b);
      }
      if (!d) break;
      let big = 0;
      for (let i = 0; i < m; i++) {
        let di = d[i];
        if (vars[i].ang) di = clamp(di, -0.6, 0.6); // an angle moves at most about 35 degrees a step
        x[i] += di;
        big = Math.max(big, Math.abs(di));
      }
      if (big < 1e-9) break;
    }
    x = x.map((v, i) => (vars[i].ang ? v : Math.round(v * 1e9) / 1e9));
    const vec = spec.map(vecOf);
    const R = closure();
    return { vec, spec, gap: Math.hypot(R[0], R[1]) };
  }
  function gauss(A, b) {
    const n = b.length, M = A.map((r, i) => r.concat([b[i]]));
    for (let c = 0; c < n; c++) {
      let p = c;
      for (let r = c + 1; r < n; r++) if (Math.abs(M[r][c]) > Math.abs(M[p][c])) p = r;
      if (Math.abs(M[p][c]) < 1e-14) return null;
      [M[c], M[p]] = [M[p], M[c]];
      for (let r = 0; r < n; r++) {
        if (r === c) continue;
        const f = M[r][c] / M[c][c];
        if (!f) continue;
        for (let k = c; k <= n; k++) M[r][k] -= f * M[c][k];
      }
    }
    return M.map((r, i) => r[n] / r[i]);
  }

  /* Walls from a drawn outline (roof frame points, clockwise or not): lengths to the nearest
     quarter foot, right/left turns, and the angle of every wall that is not square to the house.
     The front is the first point's wall; the caller orders the points so wall 1 is the front. */
  function wallsFromPoints(points, step) {
    let pts = points.map((p) => [p[0], p[1]]);
    if (G.area(pts) < 0) pts.reverse();
    const n = pts.length;
    const out = [];
    const st = step > 0 ? step : 0.25; // lengths to the nearest quarter foot unless told finer
    const ang = (i) => { const a = pts[i], b = pts[(i + 1) % n]; return deg(Math.atan2(b[1] - a[1], b[0] - a[0])); };
    const square = (a) => { const r = ((a % 90) + 90) % 90; return r < 4 || r > 86; };
    for (let i = 0; i < n; i++) {
      const a = pts[i], b = pts[(i + 1) % n];
      const len = Math.round(Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / st) * st * 1e4) / 1e4;
      const A = ang(i), nextA = ang((i + 1) % n);
      const turnDeg = ((nextA - A) % 360 + 540) % 360 - 180; // + = right (clockwise on screen)
      const sl = !square(A);
      out.push({ len, turn: turnDeg >= 0 ? 'R' : 'L', slanted: sl, angle: sl ? Math.round(A * 100) / 100 : Math.round(A / 90) * 90, m: false });
    }
    return out;
  }

  /* The main gate: on one wall of the roof (wall 1, the front, unless chosen), a distance from the
     corner where that wall starts (the middle when empty). Drawn on the top view, the sketch, the
     3D house and the PDF so everyone sees which way the house faces the road. */
  function gateOf(roof, shape) {
    if (!shape || !shape.walls || !shape.walls.length || roof.noGate) return null;
    const n = shape.walls.length;
    const wi = num(roof.gateWall) ? Math.max(0, Math.min(n - 1, Math.round(roof.gateWall))) : 0;
    const w = shape.walls[wi];
    const width = Math.min(4, w.len * 0.8);
    let at = num(roof.gateAt) && roof.gateAt >= 0 ? roof.gateAt : w.len / 2;
    at = Math.max(width / 2, Math.min(w.len - width / 2, at));
    const p = [w.p0[0] + w.t[0] * at, w.p0[1] + w.t[1] * at];
    return { wall: wi, k: wi + 1, at, p, t: w.t, n: w.n, width, typed: num(roof.gateAt) };
  }

  /* Older plans read the compass with the phone along a side wall pointing to the front. The
     reading now means facing the front along the house axis (the drawing's up direction). */
  function readingToFacing(reading, shape, wallIdx) {
    const w = shape.walls[wallIdx] || shape.walls[1];
    const v = [w.p0[0] - w.p1[0], w.p0[1] - w.p1[1]];
    return norm360(reading - deg(Math.atan2(v[0], -v[1])));
  }

  /* The wall most to the left (its line is where "from the left" starts) and the front wall. */
  function defaultRefs(shape) {
    const lefts = shape.walls.filter((w) => w.dir === 3);
    let L = lefts[0] || shape.walls[0];
    for (const w of lefts) if (Math.min(w.p0[0], w.p1[0]) < Math.min(L.p0[0], L.p1[0]) - 1e-6 || (Math.abs(Math.min(w.p0[0], w.p1[0]) - Math.min(L.p0[0], L.p1[0])) < 1e-6 && w.len > L.len)) L = w;
    return { rx: L.i, ry: 0 };
  }

  /* Compass bearing each wall faces (out of the house). */
  function wallBearings(shape, aFaces) {
    return shape.walls.map((w) => bearingOf(w.n, aFaces));
  }

  /* Which way the panels face: the wall direction closest to south (short notch walls count
     together with the others facing the same way), exact south, or a typed direction. */
  function facingAzimuth(plan, shape, aFaces) {
    if (!num(aFaces)) return null;
    const P = plan.panels;
    if (P.facing === 'south') return 180;
    if (P.facing === 'custom') return norm360(num(P.facingDeg) ? P.facingDeg : 180);
    let best = null;
    if (shape && shape.walls) {
      const total = {};
      for (const w of shape.walls) { const b = Math.round(bearingOf(w.n, aFaces)) % 360; total[b] = (total[b] || 0) + w.len; }
      const most = Math.max(...Object.values(total));
      for (const k of Object.keys(total)) {
        if (total[k] < 0.2 * most) continue;
        const b = Number(k);
        if (best == null || Math.abs(angDiff(b, 180)) < Math.abs(angDiff(best, 180)) - 1e-9) best = b;
      }
      // keep the exact bearing of that wall direction
      for (const w of shape.walls) { const b = bearingOf(w.n, aFaces); if (Math.round(b) % 360 === best) return b; }
    } else for (let k = 0; k < 4; k++) { const b = norm360(aFaces + 90 * k); if (best == null || Math.abs(angDiff(b, 180)) < Math.abs(angDiff(best, 180)) - 1e-9) best = b; }
    return best;
  }

  /* Structure: legs (front x back) or tilt in degrees, single / double / triple rows. */
  function structure(P) {
    const portrait = P.orient !== 'landscape';
    const Lft = (P.lenMm || 2278) / MM, Wft = (P.widMm || 1134) / MM;
    const slope = portrait ? Lft : Wft, cross = portrait ? Wft : Lft;
    const high = clamp(P.high | 0 || 1, 1, 4);
    const Slen = high * slope + (high - 1) * PANEL_GAP;
    const front = num(P.front) ? Math.max(0, P.front) : P.mount === 'low' ? 1 : 6;
    let tiltDeg, back, tooSteep = false;
    if (P.tiltMode === 'degrees') {
      tiltDeg = clamp(num(P.tilt) ? P.tilt : 15, 0, 60);
      back = front + Slen * Math.sin(rad(tiltDeg));
    } else {
      back = num(P.back) ? P.back : front + 2;
      const d = back - front;
      if (d <= 0) tiltDeg = 0;
      else if (d >= Slen * Math.sin(rad(60))) { tiltDeg = 60; tooSteep = true; }
      else tiltDeg = deg(Math.asin(d / Slen));
      back = front + Slen * Math.sin(rad(tiltDeg));
    }
    const t = rad(tiltDeg);
    return { portrait, slope, cross, high, Slen, tiltDeg, tilt: t, front, back, depth: Slen * Math.cos(t), rise: Slen * Math.sin(t), tooSteep };
  }

  /* Neighbour house (30 ft deep block along our wall) or tree (circle), placed off one wall:
     "gap" out from the outside of our parapet, "along" from the corner where that wall starts. */
  function aroundShape(n, shape, pt) {
    // free: a block put anywhere by hand (the phone app). A house by its top-left corner and its
    // size in the roof frame, a tree by its middle. "out" is the side of our roof it stands on.
    if (n.free) {
      const bb = G.bbox(shape.poly), cx = (bb[0] + bb[2]) / 2, cy = (bb[1] + bb[3]) / 2;
      const away = (px, py) => { const dx = px - cx, dy = py - cy; return Math.abs(dx) * (bb[3] - bb[1]) >= Math.abs(dy) * (bb[2] - bb[0]) ? [Math.sign(dx) || 1, 0] : [0, Math.sign(dy) || 1]; };
      if (n.kind === 'building') {
        if (![n.x, n.y, n.l, n.w].every(num) || n.l <= 0 || n.w <= 0) return null;
        const out = away(n.x + n.l / 2, n.y + n.w / 2);
        const near = out[0] > 0 ? [n.x, n.y, n.x, n.y + n.w] : out[0] < 0 ? [n.x + n.l, n.y, n.x + n.l, n.y + n.w] : out[1] > 0 ? [n.x, n.y, n.x + n.l, n.y] : [n.x, n.y + n.w, n.x + n.l, n.y + n.w];
        return { poly: G.ccw(G.rect(n.x, n.y, n.l, n.w)), near, out, t: [Math.abs(out[1]), Math.abs(out[0])], free: true };
      }
      if (![n.x, n.y, n.dia].every(num) || n.dia <= 0) return null;
      const out = away(n.x, n.y);
      return { poly: G.circle(n.x, n.y, n.dia / 2, 20), center: [n.x, n.y], r: n.dia / 2, out, t: [Math.abs(out[1]), Math.abs(out[0])], free: true };
    }
    const wl = shape.walls[n.wall];
    if (!wl) return null;
    const g = n.gap || 0, al = n.along || 0, off = pt + g;
    const at = (s, out) => [wl.p0[0] + wl.t[0] * s + wl.n[0] * out, wl.p0[1] + wl.t[1] * s + wl.n[1] * out];
    if (n.kind === 'building') {
      const depth = 30, len = n.len;
      if (!num(len) || len <= 0) return null;
      const s0 = at(al, off), s1 = at(al + len, off);
      return { poly: G.ccw([s0, s1, at(al + len, off + depth), at(al, off + depth)]), near: [s0[0], s0[1], s1[0], s1[1]], out: wl.n, t: wl.t };
    }
    if (!num(n.dia) || n.dia <= 0) return null;
    const c = at(al, off);
    return { poly: G.circle(c[0], c[1], n.dia / 2, 20), center: c, r: n.dia / 2, out: wl.n, t: wl.t };
  }

  /* Top of a neighbour house or tree, in feet above our main roof floor. */
  function aroundHeight(n, roof, S) {
    // measured on site: how far its top is above our roof floor (the phone's height tool, or a tape)
    if (num(n.topAbove)) return n.topAbove;
    const fh = S.floorHeight || 10;
    if (!num(roof.floors)) return null;
    if (n.kind === 'building') {
      if (!num(n.floors)) return null;
      return (n.floors - roof.floors) * fh + (S.neighbourParapet == null ? 3 : S.neighbourParapet);
    }
    if (!num(n.height)) return null;
    return n.height - roof.floors * fh;
  }

  /* Cross-section [uMin, uMax] of a convex polygon (u,v coords) at v. */
  function section(poly, v) {
    let lo = Infinity, hi = -Infinity;
    for (let i = 0; i < poly.length; i++) {
      const A = poly[i], B = poly[(i + 1) % poly.length];
      if ((A[1] <= v && B[1] >= v) || (A[1] >= v && B[1] <= v)) {
        if (Math.abs(B[1] - A[1]) < 1e-12) {
          lo = Math.min(lo, A[0], B[0]);
          hi = Math.max(hi, A[0], B[0]);
        } else {
          const t = (v - A[1]) / (B[1] - A[1]);
          const u = A[0] + t * (B[0] - A[0]);
          if (u < lo) lo = u;
          if (u > hi) hi = u;
        }
      }
    }
    return lo <= hi ? [lo, hi] : null;
  }

  /* u-range where a column of panels across the band [vHigh, vLow] would come within r of the
     wall P->Q (the wall plus r all round, cut to the band). Null when the wall is clear of the band. */
  function wallReach(P, Q, r, vHigh, vLow) {
    const parts = [];
    const nx = Q[1] - P[1], ny = -(Q[0] - P[0]), nl = Math.hypot(nx, ny) || 1;
    const ox = (nx / nl) * r, oy = (ny / nl) * r;
    let rect = [[P[0] + ox, P[1] + oy], [Q[0] + ox, Q[1] + oy], [Q[0] - ox, Q[1] - oy], [P[0] - ox, P[1] - oy]];
    rect = G.clipHalf(rect, 0, -1, -vHigh);
    if (rect.length) rect = G.clipHalf(rect, 0, 1, vLow);
    if (rect.length >= 3) {
      let lo = Infinity, hi = -Infinity, v0 = Infinity, v1 = -Infinity;
      for (const p of rect) { if (p[0] < lo) lo = p[0]; if (p[0] > hi) hi = p[0]; if (p[1] < v0) v0 = p[1]; if (p[1] > v1) v1 = p[1]; }
      if (v1 - v0 > 1e-7) parts.push([lo, hi]); // just touching the band is fine
    }
    for (const Cc of [P, Q]) {
      const dv = Cc[1] < vHigh ? vHigh - Cc[1] : Cc[1] > vLow ? Cc[1] - vLow : 0;
      if (dv >= r) continue;
      const hw = Math.sqrt(r * r - dv * dv);
      parts.push([Cc[0] - hw, Cc[0] + hw]);
    }
    if (!parts.length) return null;
    return [Math.min(...parts.map((p) => p[0])), Math.max(...parts.map((p) => p[1]))];
  }

  function autoRowGap(rise, phi, loc, S) {
    let g = 0;
    for (let h = S.checkFrom; h <= S.checkTo + 1e-9; h += 0.25) {
      const p = SUN.at(loc, 2026, 12, 21, h);
      if (p.el <= 0.5) continue;
      const c = Math.cos(rad(p.az - phi));
      if (c <= 0) continue;
      g = Math.max(g, (rise * c) / Math.tan(rad(p.el)));
    }
    return Math.ceil(g * 10 - 1e-9) / 10;
  }

  /* How many panels fit in a length when structures hold at most m panels with a gap between them. */
  function pack(len, w, m, tableGap) {
    const g = PANEL_GAP;
    m = m && m > 0 ? m : Infinity;
    const G2 = Math.max(g, num(tableGap) ? tableGap : 2);
    const width = (n) => n * w + (n - 1) * g + (Math.max(1, Math.ceil(n / m)) - 1) * (G2 - g);
    let n = 0;
    while (n < 400 && width(n + 1) <= len + 1e-9) n++;
    if (!n) return null;
    const offs = [];
    for (let i = 0; i < n; i++) offs.push({ off: i * (w + g) + Math.floor(i / m) * (G2 - g), table: Math.floor(i / m) });
    return { n, total: width(n), offs };
  }

  const TYPES = () => PL.OBSTACLE_TYPES;
  const typeOf = (o) => TYPES()[o.type] || TYPES().other;
  /* Where each pot of a pots item stands (its middle, in the roof frame): row after row. */
  function potSpots(ob) {
    const L = ob.pots, out = [];
    if (!L) return out;
    for (let r = 0, left = L.n; r < L.rows; r++) {
      const inRow = Math.min(L.per, left);
      left -= inRow;
      for (let k = 0; k < inRow; k++) {
        const a = L.d / 2 + k * (L.d + L.gap), b = L.d / 2 + r * (L.d + L.gap);
        out.push(L.turned ? [ob.x + b, ob.y + a] : [ob.x + a, ob.y + b]);
      }
    }
    return out;
  }

  function complete(o) {
    const t = typeOf(o);
    return num(o.x) && num(o.y) && num(o.l) && o.l > 0 && (t.round || (num(o.w) && o.w > 0)) && (t.cut || num(o.h));
  }

  /* Where an item's top-left corner is in the roof frame, from the two numbers typed for it, and back.
     On the main roof the numbers are distances from two walls (rx: a left- or right-facing wall,
     straight across; ry: a front- or back-facing wall, straight down). On a room: from its left and
     top walls. host: { walls, rx, ry } or { ox, oy }. */
  function wallLine(w, axis) {
    // x at a given y (axis 'x') or y at a given x (axis 'y') on the wall's line
    const dx = w.p1[0] - w.p0[0], dy = w.p1[1] - w.p0[1];
    if (axis === 'x') return Math.abs(dy) < 1e-9 ? null : { c: w.p0[0], k: dx / dy, y0: w.p0[1] }; // x = c + k (y - y0)
    return Math.abs(dx) < 1e-9 ? null : { c: w.p0[1], k: dy / dx, x0: w.p0[0] }; // y = c + k (x - x0)
  }
  function refsOf(host, o) {
    const wx = host.walls[num(o.rx) && host.walls[o.rx] ? o.rx : host.rx] || host.walls[host.rx];
    const wy = host.walls[num(o.ry) && host.walls[o.ry] ? o.ry : host.ry] || host.walls[host.ry];
    return { wx: wx && (wx.dir === 1 || wx.dir === 3) ? wx : host.walls[host.rx], wy: wy && (wy.dir === 0 || wy.dir === 2) ? wy : host.walls[host.ry] };
  }
  function placeOn(host, o, lx, ly, l, w) {
    if (!host.walls) return [host.ox + lx, host.oy + ly];
    const { wx, wy } = refsOf(host, o);
    const LX = wallLine(wx, 'x'), LY = wallLine(wy, 'y');
    // gx = ax + bx*gy ; gy = ay + by*gx
    const sx = wx.dir === 3 ? 1 : -1, sy = wy.dir === 0 ? 1 : -1;
    const ax = (LX ? LX.c - LX.k * LX.y0 : wx.p0[0]) + sx * lx - (sx < 0 ? l : 0), bx = LX ? LX.k : 0;
    const ay = (LY ? LY.c - LY.k * LY.x0 : wy.p0[1]) + sy * ly - (sy < 0 ? w : 0), by = LY ? LY.k : 0;
    const gx = (ax + bx * ay) / (1 - bx * by);
    return [gx, ay + by * gx];
  }
  function localOn(host, o, gx, gy, l, w) {
    if (!host.walls) return [gx - host.ox, gy - host.oy];
    const { wx, wy } = refsOf(host, o);
    const LX = wallLine(wx, 'x'), LY = wallLine(wy, 'y');
    const xw = LX ? LX.c + LX.k * (gy - LX.y0) : wx.p0[0];
    const yw = LY ? LY.c + LY.k * (gx - LY.x0) : wy.p0[1];
    return [wx.dir === 3 ? gx - xw : xw - gx - l, wy.dir === 0 ? gy - yw : yw - gy - w];
  }
  /* Words for where an item's numbers are measured from. */
  function posWords(host, o) {
    if (!host || !host.walls) return { x: 'from left', y: 'from top' };
    const { wx, wy } = refsOf(host, o);
    return { x: 'from wall ' + (wx.i + 1), y: 'from wall ' + (wy.i + 1) };
  }

  function fmt(ft) {
    return RP.units ? RP.units.fmtLen(ft) : ft.toFixed(2) + ' ft';
  }

  /* A room drawn with its own outline (shape: points from its top-left corner) or a plain box. */
  function itemShape(o) {
    const t = typeOf(o);
    if (t.round || !(t.block || t.cut) || !Array.isArray(o.shape) || o.shape.length < 3) return null;
    const pts = o.shape.filter((p) => Array.isArray(p) && num(p[0]) && num(p[1]));
    return pts.length >= 3 ? pts : null;
  }
  function itemPoly(o, gx, gy) {
    const t = typeOf(o);
    const w = t.round ? o.l : o.w;
    const sh = itemShape(o);
    if (sh) return G.ccw(sh.map((p) => [gx + p[0], gy + p[1]]));
    return G.ccw(t.round ? G.circle(gx + o.l / 2, gy + o.l / 2, o.l / 2, 20) : G.rect(gx, gy, o.l, w));
  }

  /* Checks on the walls: a walk that does not close, a measured slanted wall that disagrees, sharp corners. */
  function shapeIssues(roof, shape, issues) {
    if (shape.gap > TOL) {
      const s = shape.slanted.length === 1 ? 'Wall ' + (shape.slanted[0] + 1) + ' measured ' + fmt(shape.walls[shape.slanted[0]].typed) + ' but the other walls make it ' + fmt(shape.walls[shape.slanted[0]].len) + '.' : 'The walk does not close: the last corner misses the first by ' + fmt(shape.gap) + '.';
      issues.push({ level: 'warn', text: s + ' A tape mistake somewhere: check each wall against the sketch in step 2. Drawn with the last wall adjusted for now.' });
    }
    const m = G.minAngle(shape.poly);
    if (m < 40) issues.push({ level: 'warn', text: 'One corner of the roof comes out very sharp (' + Math.round(m) + '°). Check the lengths in step 2 against the sketch.' });
  }

  function build(plan, S) {
    S = S || PL.DEFAULT_SETTINGS;
    const roof = plan.roof, P = plan.panels;
    const sc = { ok: false, issues: [], prisms: [], obstacles: [], around: [], slots: [], rows: [], surfaces: [], tables: [], blockers: [] };
    const shape = outline(roof);
    sc.shape = shape;
    if (shape.error) {
      sc.issues.push({ level: 'need', text: shape.error });
      return sc;
    }
    const a = shape.W, b = shape.H;
    const pt = num(roof.parapetThick) ? roof.parapetThick : 0.75;
    const ph = num(roof.parapet) ? roof.parapet : 0;
    const fh = S.floorHeight || 10;
    const outer = pt > 0 ? G.grow(shape.poly, pt) : shape.poly.slice();
    Object.assign(sc, { a, b, pt, ph, roofPoly: shape.poly, outerPoly: outer, roofArea: shape.area, floorHeight: fh, houseH: num(roof.floors) ? roof.floors * fh : null });
    sc.gate = gateOf(roof, shape);
    const loc = { lat: plan.site.lat, lon: plan.site.lon, tz: S.tz };
    sc.loc = loc;
    shapeIssues(roof, shape, sc.issues);

    // Parapet: one wall block along each wall of the roof, between the inside and outside outlines.
    if (ph > 0 && pt > 0) {
      const ip = shape.poly, nn = ip.length;
      for (let i = 0; i < nn; i++) {
        const j = (i + 1) % nn;
        sc.prisms.push({ kind: 'parapet', poly: G.ccw([ip[i], ip[j], outer[j], outer[i]]), z0: 0, z1: ph });
      }
    }

    // Items: rooms (blocks) and things. Positions are from two walls of the roof they stand on.
    const byId = new Map(plan.obstacles.map((o, i) => [o.id, { o, i }]));
    const refs = defaultRefs(shape);
    const MAIN = { id: 'main', z: 0, w: a, h: b, label: 'main roof', walls: shape.walls, rx: refs.rx, ry: refs.ry, poly: shape.poly };
    sc.refs = refs;
    const jl = num(P.joinLegs) && P.joinLegs > 0 ? P.joinLegs : 1;
    sc.joinLegs = jl;
    function hostOf(o, depth) {
      if (!o.on || o.on === 'main' || depth > 8) return MAIN;
      const e = byId.get(o.on);
      if (!e || e.o === o || !typeOf(e.o).block || !complete(e.o)) return MAIN;
      const hh = hostOf(e.o, depth + 1);
      const at = placeOn(hh, e.o, e.o.x, e.o.y, e.o.l, e.o.w);
      return { id: e.o.id, ox: at[0], oy: at[1], z: hh.z + e.o.h, w: e.o.l, h: e.o.w, label: (e.i + 1) + '. ' + typeOf(e.o).short.toLowerCase(), poly: itemPoly(e.o, at[0], at[1]) };
    }

    plan.obstacles.forEach((o0, i) => {
      const t = typeOf(o0);
      // pots: the area they take follows from how many, the rows and the pot size
      const pl = t.pots ? PL.potsLayout(o0) : null;
      const o = pl ? Object.assign({}, o0, { l: pl.l, w: pl.w }) : o0;
      const name = (i + 1) + ' (' + t.short.toLowerCase() + ')';
      if (!complete(o)) {
        sc.issues.push({ level: 'need', text: 'Item ' + name + ': fill position and size.' });
        return;
      }
      const host = hostOf(o, 0);
      const w = t.round ? o.l : o.w;
      const [gx, gy] = placeOn(host, o, o.x, o.y, o.l, w);
      const poly = itemPoly(o, gx, gy);
      const shaped = !!itemShape(o);
      const h = t.cut ? 0 : o.h;
      const chajja = t.block && num(o.chajja) && o.chajja > 0 ? o.chajja : 0;
      const words = posWords(host.walls ? host : null, o);
      // a shed: its roof (tin sheet or bamboo mat, a tin sheet on a tattar when ticked) on posts
      const shed = t.shed ? { kind: t.shed, tin: t.shed === 'tin' || !!o.tin, closed: !!o.closed, thick: t.shed === 'tin' ? 0.25 : o.tin ? 0.45 : 0.35 } : null;
      const ob = {
        id: o.id, idx: i, type: o.type, T: t, label: (i + 1) + '. ' + t.short, x: gx, y: gy, lx: o.x, ly: o.y, l: o.l, w, h,
        z0: host.z, z1: host.z + h, round: !!t.round, poly, host: host.id, hostLabel: host.label,
        hbox: host.walls ? { walls: host.walls, rx: host.rx, ry: host.ry, words } : { ox: host.ox, oy: host.oy, w: host.w, h: host.h, words },
        block: !!t.block, parapet: t.block ? (num(o.parapet) ? o.parapet : t.parapet || 0) : 0, typical: !!o.typical,
        // panels: its own structure on its roof; join: the structure of the roof it stands on continues over it
        join: !!(t.block && o.join), panels: !!(t.block && o.panels && !o.join),
        joinLegs: jl, chajja, shaped, shed, pots: pl ? Object.assign({ turned: !!o.turned }, pl) : null,
        // the chajja (sunshade slab) sticks out past the walls at roof level: nothing can stand under it
        reach: chajja > 0 ? (shaped ? G.grow(poly, chajja) : G.rect(gx - chajja, gy - chajja, o.l + 2 * chajja, w + 2 * chajja)) : null,
      };
      sc.obstacles.push(ob);
      const cx = gx + o.l / 2, cy = gy + w / 2;
      const outside = poly.some((p) => !G.inPoly(host.poly, p[0] + (cx - p[0]) * 0.02 + Math.sign(cx - p[0]) * 0.2, p[1] + (cy - p[1]) * 0.02 + Math.sign(cy - p[1]) * 0.2));
      if (outside)
        sc.issues.push({ level: 'warn', text: 'Item ' + name + ' goes outside the ' + host.label + '. Check "' + words.x + '" and "' + words.y + '".' });
      if (o.typical) sc.issues.push({ level: 'warn', text: 'Item ' + name + ' still has a typical size, not measured. Type the measured numbers in step 3.' });
      // shadows are cast by convex blocks, so a drawn room with inner corners is cut into triangles
      // an open shed throws the shadow of its roof only (light passes under it); closed sides make it a block
      if (pl && h > 0) for (const c of potSpots(ob)) sc.prisms.push({ kind: 'obstacle', ref: o.id, poly: G.ccw(G.circle(c[0], c[1], pl.d * 0.52, 12)), z0: ob.z0, z1: ob.z1 });
      else if (shed && h > 0) for (const piece of G.triangulate(poly)) sc.prisms.push({ kind: 'shed', ref: o.id, poly: G.ccw(piece), z0: shed.closed ? ob.z0 : Math.max(ob.z0, ob.z1 - shed.thick), z1: ob.z1 });
      else if (!t.cut && h > 0) for (const piece of G.triangulate(poly)) sc.prisms.push({ kind: t.block ? 'block' : 'obstacle', ref: o.id, poly: G.ccw(piece), z0: ob.z0, z1: ob.z1 });
      if (ob.reach) for (const piece of G.triangulate(G.ccw(ob.reach))) sc.prisms.push({ kind: 'chajja', ref: o.id, poly: G.ccw(piece), z0: ob.z1 - 0.35, z1: ob.z1 });
      if (ob.block && ob.parapet > 0) {
        const q = Math.min(pt, o.l / 4, w / 4);
        if (shaped) {
          const innerP = G.grow(poly, -q);
          for (let i = 0; i < poly.length; i++) sc.prisms.push({ kind: 'parapet', ref: o.id, poly: G.ccw([poly[i], poly[(i + 1) % poly.length], innerP[(i + 1) % poly.length], innerP[i]]), z0: ob.z1, z1: ob.z1 + ob.parapet });
        } else
          for (const r of [G.rect(gx, gy, o.l, q), G.rect(gx + o.l - q, gy, q, w), G.rect(gx, gy + w - q, o.l, q), G.rect(gx, gy, q, w)])
            sc.prisms.push({ kind: 'parapet', ref: o.id, poly: G.ccw(r), z0: ob.z1, z1: ob.z1 + ob.parapet });
      }
    });

    let needFloors = false;
    plan.around.forEach((n, i) => {
      const isTree = n.kind === 'tree';
      // its height: floors (a house) or feet from the ground (a tree), or measured above our roof
      const hasTop = num(n.topAbove) || num(isTree ? n.height : n.floors);
      const ok = hasTop && (n.free
        ? (isTree ? [n.x, n.y, n.dia] : [n.x, n.y, n.l, n.w]).every(num)
        : (isTree ? [n.gap, n.along, n.dia] : [n.gap, n.along, n.len]).every(num));
      const geo = ok ? aroundShape(n, shape, pt) : null;
      if (!geo) {
        sc.issues.push({
          level: 'need',
          text: (isTree ? 'Tree ' : 'Neighbour house ') + (i + 1) + (n.free
            ? ': set its size and its height.'
            : ': fill all boxes (' + (isTree ? 'gap, from corner, width, height' : 'gap, from corner, length, floors') + ')' + (shape.walls[n.wall] ? '.' : ' and pick the wall it is along.')),
        });
        return;
      }
      const top = aroundHeight(n, roof, S);
      if (top == null) needFloors = true;
      sc.around.push(Object.assign({ id: n.id, idx: i, kind: n.kind, wall: n.wall, top, src: n }, geo));
      if (top != null && top > 0) {
        const z0 = isTree ? Math.max(0, top - n.dia) : 0;
        sc.prisms.push({ kind: n.kind, ref: n.id, poly: G.ccw(geo.poly), z0, z1: top });
      }
      // a house put by hand must stand beside our roof, not on it
      if (n.free && !isTree) {
        const c = G.clipRect(shape.poly, n.x, n.y, n.x + n.l, n.y + n.w);
        if (c.length >= 3 && Math.abs(G.area(c)) > 1) sc.issues.push({ level: 'warn', text: 'Neighbour house ' + (i + 1) + ' stands on our roof. Move it off the roof.' });
      }
      const wl = n.free ? null : shape.walls[n.wall];
      if (!isTree && wl && (n.along < -0.5 || n.along + n.len > wl.len + pt + 0.5) && n.len <= 4 * wl.len)
        sc.issues.push({ level: 'info', text: 'Neighbour house ' + (i + 1) + ' runs past the end of our wall ' + (n.wall + 1) + ' (' + fmt(wl.len) + '). Fine if it really does.' });
    });
    if (needFloors && !num(roof.floors))
      sc.issues.push({ level: 'need', text: 'Enter the number of floors of this house. Needed to work out neighbour and tree heights.' });
    for (const pr of sc.prisms) pr.bb = G.bbox(pr.poly);

    // Roofs panels can go on: the main roof, and any room or upper floor marked "panels on its roof".
    sc.surfaces.push({ id: 'main', label: 'Main roof', poly: shape.poly, z: 0, wall: 0, panels: P.onMain !== false });
    for (const ob of sc.obstacles)
      if (ob.block) sc.surfaces.push({ id: ob.id, label: ob.label, poly: ob.poly, z: ob.z1, wall: ob.parapet > 0 ? Math.min(pt, ob.l / 4, ob.w / 4) : 0, panels: ob.panels });

    if (!num(roof.aFaces)) {
      sc.issues.push({ level: 'need', text: 'Enter "House faces" in step 2 (stand on the roof, face the gate side of the house, read the phone compass). Needed for the sun and the panel direction.' });
      sc.ok = true;
      sc.noBearing = true;
      return sc;
    }
    // The compass is read standing on the roof facing the gate side, so the reading is the
    // direction the gate's wall faces. Wall 1 is the front, where the gate usually is; when the
    // gate is on another wall (a corner plot), the whole house turns so that wall faces the reading.
    sc.reading = norm360(roof.aFaces);
    sc.readingWall = sc.gate ? sc.gate.wall : 0;
    const gw = sc.gate ? shape.walls[sc.gate.wall] : null;
    sc.aFaces = gw && sc.gate.wall !== 0 ? norm360(sc.reading - deg(Math.atan2(gw.n[0], -gw.n[1]))) : sc.reading;
    sc.sides = wallBearings(shape, sc.aFaces);

    const phi = facingAzimuth(plan, shape, sc.aFaces);
    const f = bearingVec(phi, sc.aFaces);
    const u = [f[1], -f[0]];
    const st = structure(P);
    let rowGap = num(P.rowGap) ? P.rowGap : autoRowGap(st.rise, phi, loc, S);
    // low frames: nobody walks under them, so the automatic gap between rows is at least the
    // walking gap for cleaning (Settings); a typed row gap is kept as typed
    const walk = num(S.walkGap) ? S.walkGap : 2;
    if (P.mount === 'low' && !num(P.rowGap) && rowGap < walk - 1e-9) {
      rowGap = walk;
      sc.walkGapUsed = walk;
      sc.issues.push({ level: 'info', text: 'Low frames: rows kept ' + fmt(walk) + ' apart so someone can walk between them to clean (Settings › Calculations › Walking gap). A typed row gap in step 5 › More options overrides it.' });
    }
    Object.assign(sc, st, { phi, f, u, rowGap, rowGapAuto: !num(P.rowGap), pitch: st.depth + rowGap, zLow: st.front });
    if (st.tooSteep) sc.issues.push({ level: 'warn', text: 'Back legs are too high for this panel length. Tilt is capped at 60°.' });
    const normal = [f[0] * Math.sin(st.tilt), f[1] * Math.sin(st.tilt), Math.cos(st.tilt)];
    sc.normal = normal;

    const e = num(P.edgeGap) ? P.edgeGap : 1;
    const og = num(P.obsGap) ? P.obsGap : 1.5;
    const toUV = (p) => [p[0] * u[0] + p[1] * u[1], p[0] * f[0] + p[1] * f[1]];
    const pt3 = (uu, vv, z) => [uu * u[0] + vv * f[0], uu * u[1] + vv * f[1], z];

    if (!sc.surfaces.some((s) => s.panels))
      sc.issues.push({ level: 'warn', text: 'No roof is marked for panels. Tick "Panels can go on this roof" in step 2, or set panels on a room.' });

    // Rooms the roof structure continues over: they do not block that roof's rows, whatever stands on them does.
    const itemsOn = (id, depth) => {
      const out = [];
      if (depth > 8) return out;
      for (const ob of sc.obstacles) if (ob.host === id) { out.push(ob); if (ob.block) out.push(...itemsOn(ob.id, depth + 1)); }
      return out;
    };
    // Panels pushed towards one wall along each row, and rows packed from the sunny side or the back.
    const pushDir = { A: [0, -1], B: [1, 0], C: [0, 1], D: [-1, 0] }[P.push] || null;
    const pushSign = pushDir ? pushDir[0] * u[0] + pushDir[1] * u[1] : 0;
    const fromBack = P.rowsFrom === 'back';
    sc.raised = [];

    for (const s of sc.surfaces) {
      const joined = sc.obstacles.filter((ob) => ob.join && ob.host === s.id);
      // An item lower than the panels' lower edge stays under them (6 inches clear). One taller than
      // the lower edge but lower than the upper edge (a tank on a stand, a water heater) can stay
      // under the part of a structure that is high enough over it, worked out row by row and for a
      // moved structure. Taller ones, rooms, open areas and keep-free areas keep their area free.
      for (const ob of sc.obstacles) if (ob.host === s.id) {
        ob.blocks = !ob.join && (ob.T.cut || ob.block || ob.h > st.back - UNDER_CLEAR);
        ob.under = !ob.join && !ob.blocks && ob.h > st.front - UNDER_CLEAR;
      }
      if (!s.panels) {
        for (const R of joined)
          sc.issues.push({ level: 'warn', text: 'Item ' + R.label + ': the roof structure is set to continue over it, but there are no panels on the roof it stands on. ' + (s.id === 'main' ? 'Tick "Panels can go on this roof" in step 2.' : 'Set panels on that room too.') });
        continue;
      }
      const polyUV = G.ccw(s.poly).map(toUV);
      const margin = s.wall + e;
      const blockers = [];
      const grown = (ob, g) => {
        if (ob.round) return [G.ccw(G.circle(ob.x + ob.l / 2, ob.y + ob.l / 2, ob.l / 2 + g, 20))];
        const out = ob.chajja + g;
        if (ob.shaped) return G.triangulate(G.ccw(G.grow(ob.poly, out))).map((piece) => G.ccw(piece));
        return [G.ccw(G.rect(ob.x - out, ob.y - out, ob.l + 2 * out, ob.w + 2 * out))];
      };
      // blockRoom: for each blocker, the room it is when a structure moved by hand may be raised
      // over it instead (a room with no structure of its own), or what stands on a room (onRoom)
      const blockRoom = [];
      const addBlock = (ob, g, tag) => { const ps = grown(ob, g); blockers.push(...ps); for (const _ of ps) blockRoom.push(tag || null); };
      const under = [];
      const autoRooms = [];
      for (const ob of sc.obstacles) {
        if (ob.host !== s.id) continue;
        const auto = ob.block && !ob.join && !ob.panels;
        if (auto) autoRooms.push(ob);
        if (ob.blocks) addBlock(ob, ob.T.keep ? 0 : ob.T.cut ? e : og, auto ? { room: ob.id } : null);
        else if (ob.under) for (const poly of grown(ob, og)) under.push({ id: ob.id, h: ob.h, uv: poly.map(toUV) });
      }
      for (const R of joined)
        for (const ob of itemsOn(R.id, 0)) if (ob.block || ob.T.cut || ob.h > R.joinLegs - 0.5) addBlock(ob, ob.T.keep ? 0 : ob.T.cut ? e : og, { onRoom: R.id });
      // what stands on each room (a tank on the mumty): checked by its height when a moved
      // structure passes over that room
      const roomItems = {};
      for (const R of joined.concat(autoRooms))
        roomItems[R.id] = itemsOn(R.id, 0).map((ob) => ({ id: ob.id, top: ob.z1 - s.z, uv: grown(ob, ob.T.keep ? 0 : ob.T.cut ? e : og).map((poly) => poly.map(toUV)) }));
      s.blockers = blockers;
      sc.blockers.push(...blockers);
      const blockUV = blockers.map((poly) => poly.map(toUV));
      s.polyUV = polyUV;
      s.blockUV = blockUV;
      s.blockRoom = blockRoom;
      s.underUV = under;
      s.roomItems = roomItems;
      s.margin = margin;
      // a system dragged by hand may come this close to the parapet (never closer than the layout)
      s.moveGap = Math.min(e, num(S.moveWallGap) && S.moveWallGap >= 0 ? S.moveWallGap : 0.5);
      s.moveMargin = s.wall + s.moveGap;
      let vmin = Infinity, vmax = -Infinity, umin = Infinity, umax = -Infinity;
      for (const p of polyUV) { vmin = Math.min(vmin, p[1]); vmax = Math.max(vmax, p[1]); umin = Math.min(umin, p[0]); umax = Math.max(umax, p[0]); }
      vmin += margin; vmax -= margin;
      if (vmax - vmin < st.depth) {
        sc.issues.push({ level: 'warn', text: s.label + ' is too small for panels after keeping the gap from the walls.' });
        continue;
      }
      const zLow = s.z + st.front;
      // where a stretch of panels starts in its free length: centred, or pushed to one wall
      const segStart = (iv, pk) => (pushSign > 0.3 ? iv[1] - pk.total : pushSign < -0.3 ? iv[0] : iv[0] + (iv[1] - iv[0] - pk.total) / 2);

      // Free stretches of a band: the roof between vHigh and vLow, minus the margin from every wall
      // (so notches and inner corners are kept clear too) and minus the items. Works for any shape.
      const band = (vLow, vHigh) => {
        const forb = [];
        const nn = polyUV.length;
        for (let i = 0; i < nn; i++) {
          const iv = wallReach(polyUV[i], polyUV[(i + 1) % nn], margin, vHigh, vLow);
          if (iv) forb.push(iv);
        }
        const tanB = Math.tan(st.tilt);
        for (const it of blockUV.map((uv) => ({ uv, h: null })).concat(under)) {
          let c = G.clipHalf(it.uv, 0, -1, -vHigh);
          if (c.length) c = G.clipHalf(c, 0, 1, vLow);
          if (c.length < 3) continue;
          let lo = Infinity, hi = -Infinity, v0 = Infinity, v1 = -Infinity;
          for (const p of c) { lo = Math.min(lo, p[0]); hi = Math.max(hi, p[0]); v0 = Math.min(v0, p[1]); v1 = Math.max(v1, p[1]); }
          if (v1 - v0 < 1e-6 || hi - lo < 1e-6) continue;
          // the panels are lowest over the item where it reaches furthest towards the lower edge
          if (it.h != null && it.h + UNDER_CLEAR <= st.front + (vLow - v1) * tanB + 1e-9) continue;
          forb.push([lo, hi]);
        }
        forb.sort((x, y) => x[0] - y[0]);
        const free = [];
        let cur = umin - 1;
        const vMid = (vLow + vHigh) / 2;
        for (const c of forb.concat([[umax + 1, umax + 2]])) {
          if (c[0] > cur && c[0] - cur >= st.cross && G.inPoly(polyUV, (cur + c[0]) / 2, vMid)) free.push([cur, c[0]]);
          if (c[1] > cur) cur = c[1];
        }
        return free.map((iv) => ({ iv, pk: pack(iv[1] - iv[0], st.cross, P.tableMax, P.tableGap) })).filter((x) => x.pk);
      };
      // Row positions on a 3-inch grid from the sunny edge back; pick the set of rows (at least one
      // row pitch apart) that holds the most panels, preferring rows nearer the sunny edge on ties.
      const STEP = 0.25;
      const K = Math.max(0, Math.floor((vmax - vmin - st.depth) / STEP + 1e-9));
      const bands = [], cnt = [];
      // 3-inch grid of row positions, anchored at the sunny edge (or at the back edge when rows start from the back)
      const vAt = (k) => (fromBack ? vmin + st.depth + (K - k) * STEP : vmax - k * STEP);
      for (let k = 0; k <= K; k++) {
        const vv = vAt(k);
        const segs = band(vv, vv - st.depth);
        bands.push(segs);
        cnt.push(segs.reduce((n, x) => n + x.pk.n, 0));
      }
      // Structures that cross a room joined to this roof (the mumty) are raised to clear it (and its
      // chajja). A raised row throws a longer shadow, so the row behind it is spaced for its extra height.
      const tanT = Math.tan(st.tilt);
      const roomOf = (R) => ({ R, hR: R.z1 - s.z, clear: Math.max(R.joinLegs, R.parapet > 0 ? R.parapet + 0.25 : 0), uv: (R.reach || R.poly).map(toUV) });
      const jrooms = joined.map(roomOf);
      const arooms = jrooms.concat(autoRooms.map(roomOf));
      const raiseFor = (u0, u1, vLow, list) => {
        let need = st.front;
        const hits = [];
        for (const x of list || jrooms) {
          const c = G.clipRect(x.uv, u0, vLow - st.depth, u1, vLow);
          if (c.length < 3 || Math.abs(G.area(c)) < 0.05) continue;
          let vf = -Infinity;
          for (const q of c) vf = Math.max(vf, q[1]);
          need = Math.max(need, x.hR + x.clear - (vLow - vf) * tanT);
          hits.push({ x, vf });
        }
        return { need, hits };
      };
      const gapMemo = {};
      const gapFor = (dz) => {
        if (!(dz > 1e-6) || !sc.rowGapAuto) return sc.rowGap;
        const key = dz.toFixed(2);
        if (gapMemo[key] == null) gapMemo[key] = autoRowGap(st.rise + dz, phi, loc, S);
        return gapMemo[key];
      };
      const jumps = [];
      for (let k = 0; k <= K; k++) {
        let dz = 0;
        if (jrooms.length) for (const { iv, pk } of bands[k]) { const a0 = segStart(iv, pk); dz = Math.max(dz, raiseFor(a0, a0 + pk.total, vAt(k)).need - st.front); }
        jumps.push(Math.max(1, Math.ceil((st.depth + gapFor(dz)) / STEP - 1e-9)));
      }
      const picks = [];
      if (!fromBack) {
        // F[k]: most panels with the front-most row at k; Sx[k]: most panels using positions k and behind
        const F = new Array(K + 1).fill(0), Sx = new Array(K + 2).fill(0);
        const SA = (k) => (k > K ? 0 : Sx[k]);
        for (let k = K; k >= 0; k--) {
          F[k] = cnt[k] ? cnt[k] + SA(k + jumps[k]) : 0;
          Sx[k] = Math.max(F[k], SA(k + 1));
        }
        for (let k = 0; k <= K; ) {
          if (cnt[k] && F[k] >= SA(k + 1)) { picks.push(k); k += jumps[k]; }
          else k++;
        }
      } else {
        // same count, but rows packed against the back edge on ties. E[j]: most panels with the back-most row at j.
        const E = new Array(K + 1).fill(0);
        for (let j = 0; j <= K; j++) {
          if (!cnt[j]) continue;
          let m = 0;
          for (let i = 0; i < j; i++) if (i + jumps[i] <= j && E[i] > m) m = E[i];
          E[j] = cnt[j] + m;
        }
        let target = E.reduce((a2, b2) => Math.max(a2, b2), 0), limit = K, behind = null;
        while (target > 0) {
          let pick = -1;
          for (let x = limit; x >= 0; x--) {
            if (!cnt[x] || E[x] !== target || (behind != null && x + jumps[x] > behind)) continue;
            pick = x;
            break;
          }
          if (pick < 0) break;
          picks.push(pick);
          target -= cnt[pick];
          behind = pick;
          limit = pick - 1;
        }
        picks.reverse();
      }
      let r = 0;
      for (const k of picks) {
        const vLow = vAt(k), vHigh = vLow - st.depth;
        const segs = bands[k];
        const row = { surf: s.id, r, vLow, vHigh, segments: [] };
        segs.forEach(({ iv, pk }, segIdx) => {
          const start = segStart(iv, pk);
          const mid = (pk.n - 1) / 2;
          row.segments.push({ u0: start, u1: start + pk.total, n: pk.n });
          const tables = {};
          pk.offs.forEach((pos2, c) => {
            const u0 = start + pos2.off, u1 = u0 + st.cross;
            const tid = s.id + '|' + r + '.' + segIdx + '.' + pos2.table;
            if (!tables[tid]) tables[tid] = { id: tid, surf: s.id, row: r, z: s.z, u0, u1, vLow, vHigh, front: st.front, back: st.back, front0: st.front, back0: st.back };
            tables[tid].u1 = u1;
            for (let k2 = 0; k2 < st.high; k2++) {
              const sA = k2 * (st.slope + PANEL_GAP), sB = sA + st.slope;
              const at = (uu, sl) => pt3(uu, vLow - sl * Math.cos(st.tilt), zLow + sl * Math.sin(st.tilt));
              const c0 = at(u0, sA), c1 = at(u1, sA), c2 = at(u1, sB), c3 = at(u0, sB);
              sc.slots.push({
                id: s.id + '|' + r + '.' + segIdx + '.' + c + '.' + k2,
                surf: s.id, row: r, seg: segIdx, col: c, k: k2, table: tid, u0, u1,
                centerRank: Math.abs(c - mid),
                corners: [c0, c1, c2, c3],
                z0: [c0[2], c1[2], c2[2], c3[2]],
                foot: [c0, c1, c2, c3].map((p) => [p[0], p[1]]),
                o: c0,
                e1: [c1[0] - c0[0], c1[1] - c0[1], c1[2] - c0[2]],
                e2: [c3[0] - c0[0], c3[1] - c0[1], c3[2] - c0[2]],
                n: normal,
                center: [(c0[0] + c2[0]) / 2, (c0[1] + c2[1]) / 2],
              });
            }
          });
          sc.tables.push(...Object.values(tables));
        });
        sc.rows.push(row);
        r++;
      }

      // One structure over this roof and a room joined to it (the mumty): a structure (table) that
      // crosses the room is raised just enough that its lowest legs on the room are the bare minimum
      // asked for (1 ft unless changed); its legs on this roof get only as long as that needs.
      // Structures that do not cross the room keep their normal legs.
      s.joined = joined.map((R) => ({ id: R.id, poly: R.poly, reach: R.reach, z: R.z1 }));
      // every room a structure may stand on: joined ones, and any room a structure was moved over
      s.rooms = joined.concat(autoRooms).map((R) => ({ id: R.id, poly: R.poly, reach: R.reach, z: R.z1 }));
      s.raiseFor = raiseFor;
      s.arooms = arooms;
      s.raise = () => {
        sc.raised = sc.raised.filter((x) => x.surf !== s.id);
        for (const t of sc.tables) {
          if (t.surf !== s.id) continue;
          // back to the plain structure first, so a structure that was moved away from the room comes down
          for (const sl of sc.slots) if (sl.table === t.id) sl.corners.forEach((c, i) => { c[2] = sl.z0[i]; });
          t.front = t.front0;
          t.back = t.back0;
          t.over = undefined;
          // a structure moved by hand over a room is raised over it, like "Roof structure continues over it"
          const list = t.shift ? arooms : jrooms;
          if (!list.length) continue;
          const { need, hits } = raiseFor(t.u0, t.u1, t.vLow, list);
          if (!hits.length) continue;
          const dz = need - st.front;
          if (dz > 1e-6) {
            for (const sl of sc.slots) if (sl.table === t.id) for (const c of sl.corners) c[2] += dz;
            t.front += dz;
            t.back += dz;
          }
          t.over = hits.map(({ x, vf }) => ({ id: x.R.id, short: x.R.T.short, label: x.R.label, poly: x.R.reach || x.R.poly, height: x.hR, minLeg: need + (t.vLow - vf) * tanT - x.hR }));
          sc.raised.push({ surf: s.id, table: t.id, front: t.front, back: t.back, rooms: t.over });
        }
      };
      s.raise();
    }

    sc.sig = sc.slots.map((s) => s.id + ':' + s.center[0].toFixed(2) + ',' + s.center[1].toFixed(2)).join('|');

    /* A structure slid by hand on the drawing: every slot of the table moves by (du, dv) in the row
       frame (u along the row, v across it, towards the sunny edge), and the table is raised or
       lowered again for the rooms it now crosses. The grid itself does not move: the shift is kept
       with the layout and dropped with it when the roof or the items change. */
    const dxy = (du, dv) => [du * u[0] + dv * f[0], du * u[1] + dv * f[1]];
    sc.shiftTable = (tid, du, dv) => {
      const t = sc.tables.find((x) => x.id === tid);
      if (!t || !(num(du) && num(dv))) return false;
      const d = dxy(du, dv);
      for (const sl of sc.slots) {
        if (sl.table !== tid) continue;
        for (const c of sl.corners) { c[0] += d[0]; c[1] += d[1]; }
        sl.foot = sl.corners.map((c) => [c[0], c[1]]);
        sl.center = [(sl.corners[0][0] + sl.corners[2][0]) / 2, (sl.corners[0][1] + sl.corners[2][1]) / 2];
        sl.u0 += du; sl.u1 += du;
        sl.moved = true;
      }
      t.u0 += du; t.u1 += du; t.vLow += dv; t.vHigh += dv;
      t.shift = [(t.shift ? t.shift[0] : 0) + du, (t.shift ? t.shift[1] : 0) + dv];
      const sf = sc.surfaces.find((x) => x.id === t.surf);
      if (sf && sf.raise) sf.raise();
      return true;
    };
    /* Would a rectangle (in the row frame) sit on the roof of table t: inside it with the gap from
       the walls, clear of the items (and their gaps and chajjas), not over the placed panels of
       another structure? selIds: the placed panels; without it every slot of the other tables counts. */
    const dSeg = (p, a, b) => {
      const vx = b[0] - a[0], vy = b[1] - a[1], L2 = vx * vx + vy * vy || 1e-12;
      const tt = Math.max(0, Math.min(1, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / L2));
      return Math.hypot(p[0] - a[0] - tt * vx, p[1] - a[1] - tt * vy);
    };
    const fitsRect = (t, u0, u1, vh, vl, selIds, ignore) => {
      const sf = sc.surfaces.find((x) => x.id === t.surf);
      if (!sf || !sf.polyUV) return { ok: false, why: 'This structure cannot be moved.' };
      const poly = sf.polyUV, nn = poly.length, m = (sf.moveMargin != null ? sf.moveMargin : sf.margin) - 1e-6;
      const corners = [[u0, vh], [u1, vh], [u1, vl], [u0, vl]];
      for (const c of corners) {
        if (!G.inPoly(poly, c[0], c[1])) return { ok: false, why: 'That takes the structure outside the roof.' };
        for (let i = 0; i < nn; i++) if (dSeg(c, poly[i], poly[(i + 1) % nn]) < m) return { ok: false, why: 'Too close to the wall: keep ' + fmt(sf.moveGap != null ? sf.moveGap : sf.margin - sf.wall) + ' from the parapet.' };
      }
      for (let i = 0; i < nn; i++)
        for (let k = 0; k < 4; k++) if (segsCross(corners[k], corners[(k + 1) % 4], poly[i], poly[(i + 1) % nn])) return { ok: false, why: 'That takes the structure across a wall.' };
      // a room with no structure of its own does not stop a moved structure: it is raised over it,
      // with its legs on the room (like "Roof structure continues over it"); what stands on the room
      // is checked by its height below
      for (let i = 0; i < sf.blockUV.length; i++) {
        if (sf.blockRoom && sf.blockRoom[i]) continue;
        const c = G.clipRect(sf.blockUV[i], u0, vh, u1, vl);
        if (c.length >= 3 && Math.abs(G.area(c)) > 0.05) return { ok: false, why: 'That puts the structure over an item (or inside its gap).' };
      }
      const rz = sf.raiseFor ? sf.raiseFor(u0, u1, vl, sf.arooms) : { need: sc.front, hits: [] };
      const frontH = Math.max(t.front0 != null ? t.front0 : sc.front, rz.need), tanB = Math.tan(sc.tilt);
      for (const hit of rz.hits)
        for (const it of (sf.roomItems && sf.roomItems[hit.x.R.id]) || [])
          for (const uvp of it.uv) {
            const c = G.clipRect(uvp, u0, vh, u1, vl);
            if (c.length < 3 || Math.abs(G.area(c)) <= 0.05) continue;
            const v1 = Math.max(...c.map((q) => q[1]));
            if (it.top + UNDER_CLEAR > frontH + (vl - v1) * tanB + 1e-9) return { ok: false, why: 'That puts the panels too low over something on the ' + hit.x.R.T.short.toLowerCase() + '.' };
          }
      for (const it of sf.underUV || []) {
        const c = G.clipRect(it.uv, u0, vh, u1, vl);
        if (c.length < 3 || Math.abs(G.area(c)) <= 0.05) continue;
        const v1 = Math.max(...c.map((q) => q[1]));
        if (it.h + UNDER_CLEAR > frontH + (vl - v1) * tanB + 1e-9) return { ok: false, why: 'That puts the panels too low over an item: the structure can pass over it only where it stands 6 inches higher.' };
      }
      for (const sl of sc.slots) {
        if (sl.table === t.id || sl.surf !== t.surf || (ignore && ignore.has(sl.table))) continue;
        if (selIds && !selIds.has(sl.id)) continue;
        const o = sc.tables.find((x) => x.id === sl.table);
        if (!o) continue;
        if (u0 < sl.u1 - 1e-6 && u1 > sl.u0 + 1e-6 && vh < o.vLow - 1e-6 && vl > o.vHigh + 1e-6) return { ok: false, why: 'That overlaps another structure.' };
      }
      return { ok: true };
    };
    /* Would the structure (the placed panels of table tid) fit after a further move of (du, dv)? */
    sc.fitsTable = (tid, du, dv, selIds) => {
      const t = sc.tables.find((x) => x.id === tid);
      if (!t) return { ok: false, why: 'This structure cannot be moved.' };
      const mine = sc.slots.filter((sl) => sl.table === tid && (!selIds || selIds.has(sl.id)));
      const list = mine.length ? mine : sc.slots.filter((sl) => sl.table === tid);
      if (!list.length) return { ok: false, why: 'Nothing to move.' };
      const u0 = Math.min(...list.map((sl) => sl.u0)) + du, u1 = Math.max(...list.map((sl) => sl.u1)) + du;
      return fitsRect(t, u0, u1, t.vHigh + dv, t.vLow + dv, selIds);
    };
    /* Would the whole system (the placed panels of these structures, moved together) fit after a
       further move of (du, dv)? Each structure is checked on its roof; they do not collide with
       each other since they keep their places relative to one another. */
    sc.fitsGroup = (tids, du, dv, selIds) => {
      const group = new Set(tids);
      for (const tid of tids) {
        const t = sc.tables.find((x) => x.id === tid);
        if (!t) return { ok: false, why: 'This structure cannot be moved.' };
        const list = sc.slots.filter((sl) => sl.table === tid && (!selIds || selIds.has(sl.id)));
        if (!list.length) continue;
        const r = fitsRect(t, Math.min(...list.map((sl) => sl.u0)) + du, Math.max(...list.map((sl) => sl.u1)) + du, t.vHigh + dv, t.vLow + dv, selIds, group);
        if (!r.ok) return r;
      }
      return { ok: true };
    };
    const L = plan.layout || {};
    const shifts = L.shift && L.sig === sc.sig ? L.shift : null;
    if (shifts) {
      const selIds = new Set(Array.isArray(L.selected) ? L.selected : []);
      const moved = [];
      for (const tid of Object.keys(shifts)) {
        const d = shifts[tid];
        if (Array.isArray(d) && num(d[0]) && num(d[1]) && (d[0] || d[1]) && sc.shiftTable(tid, d[0], d[1])) moved.push(tid);
      }
      if (moved.length) {
        // free spots that no longer make sense are not offered: a moved table's free ends that now
        // sit outside the roof or over an item, and any free spot under a moved structure
        const placed = sc.slots.filter((sl) => selIds.has(sl.id) && moved.includes(sl.table));
        sc.slots = sc.slots.filter((sl) => {
          if (selIds.has(sl.id)) return true;
          const t = sc.tables.find((x) => x.id === sl.table);
          if (!t) return true;
          if (moved.includes(sl.table) && !fitsRect(t, sl.u0, sl.u1, t.vHigh, t.vLow, selIds).ok) return false;
          for (const ps of placed) {
            if (ps.table === sl.table || ps.surf !== sl.surf) continue;
            const pt = sc.tables.find((x) => x.id === ps.table);
            if (pt && sl.u0 < ps.u1 - 1e-6 && sl.u1 > ps.u0 + 1e-6 && t.vHigh < pt.vLow - 1e-6 && t.vLow > pt.vHigh + 1e-6) return false;
          }
          return true;
        });
      }
    }

    if (!sc.slots.length && sc.surfaces.some((s) => s.panels))
      sc.issues.push({ level: 'warn', text: 'No panel fits. Check the roof size, the gaps, or the items on the roof.' });
    const off = angDiff(phi, 180);
    if (Math.abs(off) > 30)
      sc.issues.push({ level: 'info', text: 'Panels face ' + Math.round(phi) + '° (' + SUN.compass(phi) + '), ' + Math.round(Math.abs(off)) + '° away from south. Try "Exact south" in step 5 to compare.' });
    sc.ok = true;
    return sc;
  }

  /* Plain words for the facing direction: "10° east of south". */
  function facingWords(phi) {
    const d = Math.round(angDiff(phi, 180));
    if (d === 0) return 'exactly south';
    return Math.abs(d) + '° ' + (d < 0 ? 'east' : 'west') + ' of south';
  }

  RP.model = { build, potSpots, structure, bearingVec, sideBearings, bearingOf, outline, wallsOf, wallsFromPoints, itemShape, itemPoly, gateOf, defaultRefs, readingToFacing, wallBearings, posWords, placeOn, localOn, refsOf, facingAzimuth, facingWords, autoRowGap, section, wallReach, pack, angDiff, norm360, complete, typeOf, PANEL_GAP, SIDES, FACES, DIRV };
  if (typeof module !== 'undefined' && module.exports) module.exports = RP.model;
})(typeof globalThis !== 'undefined' ? globalThis : this);
