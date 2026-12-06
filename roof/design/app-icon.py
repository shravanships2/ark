# The app icon, the Roof Planner house redrawn in the Sunlit finish: a glossy sun, glass panels with
# aluminium frames, warm walls lit from the sun's side, soft contact shadows, a dotted sun path.
import math, subprocess, sys
C30, S30 = math.cos(math.radians(30)), math.sin(math.radians(30))

DEFS = '''<defs>
<linearGradient id="tile" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3A8F3F"/><stop offset="0.55" stop-color="#236B28"/><stop offset="1" stop-color="#174D1B"/></linearGradient>
<radialGradient id="sheen" cx="0.18" cy="0.08" r="0.95"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.20"/><stop offset="0.55" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient>
<radialGradient id="warm" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#FFD873" stop-opacity="0.50"/><stop offset="0.45" stop-color="#F9B233" stop-opacity="0.22"/><stop offset="1" stop-color="#F9B233" stop-opacity="0"/></radialGradient>
<radialGradient id="sun" cx="0.35" cy="0.3" r="0.85"><stop offset="0" stop-color="#FFEDAA"/><stop offset="0.5" stop-color="#FBBA3C"/><stop offset="1" stop-color="#E88A0B"/></radialGradient>
<linearGradient id="wallR" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF6E2"/><stop offset="1" stop-color="#F3E3C0"/></linearGradient>
<linearGradient id="wallL" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E9D6AE"/><stop offset="1" stop-color="#D6BF90"/></linearGradient>
<linearGradient id="roof" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F7EBCF"/><stop offset="1" stop-color="#EBDAB3"/></linearGradient>
<linearGradient id="cope" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FFFBF0"/><stop offset="1" stop-color="#FFF4DC"/></linearGradient>
<linearGradient id="glassW" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#7FA9EA"/><stop offset="1" stop-color="#244C9C"/></linearGradient>
<linearGradient id="door" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A87A4D"/><stop offset="1" stop-color="#7D5634"/></linearGradient>
<linearGradient id="c1" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4C86E0"/><stop offset="1" stop-color="#16327C"/></linearGradient>
<linearGradient id="c2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#86ABEB"/><stop offset="0.5" stop-color="#3A68C4"/><stop offset="1" stop-color="#1B3C8E"/></linearGradient>
<linearGradient id="c3" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3769CC"/><stop offset="0.55" stop-color="#6F97DF"/><stop offset="1" stop-color="#234A9E"/></linearGradient>
<linearGradient id="frame" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#D9E3F0"/></linearGradient>
<linearGradient id="plate" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4FA853"/><stop offset="1" stop-color="#2F8034"/></linearGradient>
<filter id="b6" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="6"/></filter>
<filter id="b3" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.6"/></filter>
<filter id="b2" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="1.4"/></filter>
</defs>'''

def iso(ox, oy, k):
    return lambda x, y, z: (ox + (x - y) * C30 * k, oy + (x + y) * S30 * k - z * k)

def poly(P, pts, fill, extra=''):
    return '<path d="M%sZ" fill="%s" %s/>' % ('L'.join('%.2f %.2f' % P(*q) for q in pts), fill, extra)

def line(P, a, b, stroke, w, extra=''):
    p, q = P(*a), P(*b)
    return '<path d="M%.2f %.2fL%.2f %.2f" stroke="%s" stroke-width="%.2f" stroke-linecap="round" fill="none" %s/>' % (p[0], p[1], q[0], q[1], stroke, w, extra)

def sun(cx, cy, r):
    return ('<circle cx="%g" cy="%g" r="%g" fill="url(#warm)"/>' % (cx, cy, r * 2.3)
            + '<circle cx="%g" cy="%g" r="%g" fill="url(#sun)"/>' % (cx, cy, r)
            + '<ellipse cx="%g" cy="%g" rx="%g" ry="%g" fill="#FFFFFF" opacity="0.5" transform="rotate(-30 %g %g)"/>' % (cx - r * 0.32, cy - r * 0.4, r * 0.36, r * 0.22, cx - r * 0.32, cy - r * 0.4))

def table(P, x0, x1, y0, y1, zb, zf, f, k, cols=4):
    # a table of panels facing +x: high edge at x0 (back), low edge at x1 (front); f: the roof floor
    s = ''
    zat = lambda x: zb + (zf - zb) * (x - x0) / (x1 - x0)
    # its shadow on the roof: the sun is to the upper right, so the shadow falls to the lower left
    sh = [(x0 - 0.35, y0 + 0.55, f), (x1 - 0.6, y0 + 0.55, f), (x1 - 0.6, y1 + 0.55, f), (x0 - 0.35, y1 + 0.55, f)]
    s += poly(P, sh, '#7A6236', 'opacity="0.30" filter="url(#b2)"')
    # legs
    for (x, y) in ((x0 + 0.25, y0 + 0.3), (x0 + 0.25, y1 - 0.3), (x1 - 0.3, y0 + 0.3), (x1 - 0.3, y1 - 0.3)):
        s += line(P, (x, y, f), (x, y, zat(x) - 0.05), '#46505F', 0.16 * k)
    # the green steel under the glass, then the frame and the cells
    s += poly(P, [(x0, y1, zat(x0)), (x1, y1, zat(x1)), (x1, y1, zat(x1) - 0.14), (x0, y1, zat(x0) - 0.14)], '#2E7D32')
    s += poly(P, [(x1, y0, zat(x1)), (x1, y1, zat(x1)), (x1, y1, zat(x1) - 0.14), (x1, y0, zat(x1) - 0.14)], '#3E9443')
    s += poly(P, [(x0, y0, zat(x0)), (x1, y0, zat(x1)), (x1, y1, zat(x1)), (x0, y1, zat(x0))], 'url(#frame)')
    m, g = 0.1, 0.07
    rows = 2
    ch = (x1 - x0 - 2 * m - (rows - 1) * g) / rows; cw = (y1 - y0 - 2 * m - (cols - 1) * g) / cols
    fills = ['c2', 'c1', 'c3', 'c1', 'c1', 'c3', 'c1', 'c2', 'c3', 'c2']
    for r in range(rows):
        for c in range(cols):
            xa = x0 + m + r * (ch + g); ya = y0 + m + c * (cw + g)
            s += poly(P, [(xa, ya, zat(xa)), (xa + ch, ya, zat(xa + ch)), (xa + ch, ya + cw, zat(xa + ch)), (xa, ya + cw, zat(xa))], 'url(#%s)' % fills[(r * cols + c) % len(fills)])
            mid = xa + ch / 2
            s += line(P, (mid, ya + 0.04, zat(mid)), (mid, ya + cw - 0.04, zat(mid)), '#C9DBF7', 0.035 * k, 'stroke-opacity="0.55"')
    # a gloss across the glass
    s += poly(P, [(x0 + 0.05, y0 + 0.05, zat(x0)), (x0 + 0.05, y0 + 1.2, zat(x0)), (x1 - 0.05, y0 + 0.45, zat(x1)), (x1 - 0.05, y0 + 0.05, zat(x1))], '#FFFFFF', 'opacity="0.13"')
    return s

def house(ox, oy, k, plate=True):
    P = iso(ox, oy, k)
    a, b, h, p, t = 8.6, 6.4, 3.3, 0.55, 0.32
    f = h            # the roof floor
    s = ''
    if plate:
        # the ground plate and the house's soft shadow on it (to the lower left, away from the sun)
        e = 1.0
        s += poly(P, [(-e, -e, 0), (a + e, -e, 0), (a + e, b + e, 0), (-e, b + e, 0)], '#14401A', 'opacity="0.45" filter="url(#b6)" transform="translate(0 %g)"' % (0.25 * k))
        s += poly(P, [(-e, -e, 0), (a + e, -e, 0), (a + e, b + e, 0), (-e, b + e, 0)], 'url(#plate)')
        s += poly(P, [(-e, b + e, 0), (a + e, b + e, 0), (a + e, b + e, -0.28), (-e, b + e, -0.28)], '#246B29')
        s += poly(P, [(a + e, -e, 0), (a + e, b + e, 0), (a + e, b + e, -0.28), (a + e, -e, -0.28)], '#2B7A30')
        s += poly(P, [(0.2, 0.6, 0), (a - 0.6, 0.6, 0), (a - 0.6, b + 1.6, 0), (0.2, b + 1.6, 0)], '#103A15', 'opacity="0.28" filter="url(#b6)"')
    # the walls: the left one in shade, the right one in the sun
    s += poly(P, [(0, b, 0), (a, b, 0), (a, b, h + p), (0, b, h + p)], 'url(#wallL)')
    s += poly(P, [(a, 0, 0), (a, b, 0), (a, b, h + p), (a, 0, h + p)], 'url(#wallR)')
    # a band at the roof slab
    s += poly(P, [(0, b, h - 0.25), (a, b, h - 0.25), (a, b, h), (0, b, h)], '#FFFFFF', 'opacity="0.35"')
    s += poly(P, [(a, 0, h - 0.25), (a, b, h - 0.25), (a, b, h), (a, 0, h)], '#FFFFFF', 'opacity="0.55"')
    # windows on the left wall, a window and the door on the right wall
    for x0 in (1.2, 4.0):
        s += poly(P, [(x0, b, 0.95), (x0 + 1.7, b, 0.95), (x0 + 1.7, b, 2.35), (x0, b, 2.35)], '#C4AD80')
        s += poly(P, [(x0 + 0.12, b, 1.05), (x0 + 1.58, b, 1.05), (x0 + 1.58, b, 2.25), (x0 + 0.12, b, 2.25)], 'url(#glassW)')
        s += poly(P, [(x0 + 0.12, b, 1.65), (x0 + 0.75, b, 2.25), (x0 + 0.12, b, 2.25)], '#FFFFFF', 'opacity="0.28"')
    s += poly(P, [(a, 0.9, 0.95), (a, 2.6, 0.95), (a, 2.6, 2.35), (a, 0.9, 2.35)], '#D9C49A')
    s += poly(P, [(a, 1.02, 1.05), (a, 2.48, 1.05), (a, 2.48, 2.25), (a, 1.02, 2.25)], 'url(#glassW)')
    s += poly(P, [(a, 1.02, 1.7), (a, 1.6, 2.25), (a, 1.02, 2.25)], '#FFFFFF', 'opacity="0.3"')
    s += poly(P, [(a, 3.9, 0), (a, 5.25, 0), (a, 5.25, 2.3), (a, 3.9, 2.3)], '#CDB68A')
    s += poly(P, [(a, 4.0, 0), (a, 5.15, 0), (a, 5.15, 2.2), (a, 4.0, 2.2)], 'url(#door)')
    # the parapet top, the roof floor inside it and the two inside faces we see
    s += poly(P, [(0, 0, h + p), (a, 0, h + p), (a, b, h + p), (0, b, h + p)], 'url(#cope)')
    s += poly(P, [(t, t, f), (a - t, t, f), (a - t, b - t, f), (t, b - t, f)], 'url(#roof)')
    s += poly(P, [(t, t, f), (a - t, t, f), (a - t, t, h + p), (t, t, h + p)], '#E3D0A8')
    s += poly(P, [(t, t, f), (t, b - t, f), (t, b - t, h + p), (t, t, h + p)], '#EEDDB9')
    # the mumty at the back corner, with its door
    mx0, mx1, my0, my1, mh = 0.75, 3.15, 0.75, 3.0, 2.35
    s += poly(P, [(mx1 - 0.3, my1 + 0.4, f), (mx1 + 0.5, my1 + 0.4, f), (mx1 + 0.5, my0 + 0.2, f)], '#7A6236', 'opacity="0.0"')
    s += poly(P, [(mx0 - 0.25, my1, f), (mx1 - 0.25, my1, f), (mx1 - 0.25, my1 + 1.1, f), (mx0 - 0.25, my1 + 1.1, f)], '#7A6236', 'opacity="0.22" filter="url(#b2)"')
    s += poly(P, [(mx0, my1, f), (mx1, my1, f), (mx1, my1, f + mh), (mx0, my1, f + mh)], 'url(#wallL)')
    s += poly(P, [(mx1, my0, f), (mx1, my1, f), (mx1, my1, f + mh), (mx1, my0, f + mh)], 'url(#wallR)')
    s += poly(P, [(mx1, 1.45, f), (mx1, 2.45, f), (mx1, 2.45, f + 1.85), (mx1, 1.45, f + 1.85)], 'url(#door)')
    s += poly(P, [(mx0 - 0.12, my0 - 0.12, f + mh), (mx1 + 0.12, my0 - 0.12, f + mh), (mx1 + 0.12, my1 + 0.12, f + mh), (mx0 - 0.12, my1 + 0.12, f + mh)], 'url(#cope)')
    s += poly(P, [(mx0 - 0.12, my1 + 0.12, f + mh), (mx1 + 0.12, my1 + 0.12, f + mh), (mx1 + 0.12, my1 + 0.12, f + mh - 0.16), (mx0 - 0.12, my1 + 0.12, f + mh - 0.16)], '#E5D1A6')
    s += poly(P, [(mx1 + 0.12, my0 - 0.12, f + mh), (mx1 + 0.12, my1 + 0.12, f + mh), (mx1 + 0.12, my1 + 0.12, f + mh - 0.16), (mx1 + 0.12, my0 - 0.12, f + mh - 0.16)], '#F6E8CA')
    # two tables of panels, the second a step forward
    s += table(P, 3.9, 6.6, 0.75, 3.05, f + 1.55, f + 0.95, f, k)
    s += table(P, 5.2, 7.95, 3.3, 5.65, f + 1.55, f + 0.95, f, k)
    return s, P

def path_dots(P, k, sx, sy):
    # the sun's path: dots in an arc from the left of the house up to the sun, brighter near the sun
    out = ''
    x0, y0 = P(-0.6, 4.2, 4.2)
    cx, cy = (x0 + sx) / 2, min(y0, sy) - 0.55 * abs(sx - x0) * 0.42
    n = 17
    for i in range(n):
        t = i / (n - 1)
        x = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t ** 2 * (sx - 0.95 * k)
        y = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t ** 2 * (sy + 0.1 * k)
        out += '<circle cx="%.2f" cy="%.2f" r="%.2f" fill="#FFF1C9" opacity="%.2f"/>' % (x, y, 0.15 * k + 0.05 * k * t, 0.42 + 0.5 * t)
    return out

SUN = (8.6, -2.2, 8.1, 1.85)   # where the sun stands (plan x, y, height) and its radius, in house units

def scene(ox, oy, k):
    body, P = house(ox, oy, k)
    sx, sy = P(*SUN[:3])
    return path_dots(P, k, sx, sy) + sun(sx, sy, SUN[3] * k) + body

def extent(glow=1.25):
    # the drawing's box at k = 1 round the origin: the plate, the mumty, the path and the sun with some glow
    P = iso(0, 0, 1)
    pts = [P(x, y, z) for x in (-1.0, 9.6) for y in (-1.0, 7.4) for z in (-0.28, 0)]
    pts += [P(0.63, 0.63, 5.65), P(-0.6, 4.2, 4.2)]
    sx, sy = P(*SUN[:3]); r = SUN[3] * glow
    pts += [(sx - r, sy - r), (sx + r, sy + r)]
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    # the top of the path's arc
    x0, y0 = P(-0.6, 4.2, 4.2); cy = min(y0, sy) - 0.55 * abs(sx - x0) * 0.42
    ys.append((y0 + 2 * cy + sy) / 4)
    return min(xs), min(ys), max(xs), max(ys)

def fit(cx, cy, w, h):
    # (ox, oy, k) that put the drawing's box in the middle of a w by h area centred on cx, cy
    x0, y0, x1, y1 = extent()
    k = min(w / (x1 - x0), h / (y1 - y0))
    return cx - k * (x0 + x1) / 2, cy - k * (y0 + y1) / 2, k

def fit_round(cx, cy, r):
    # the same inside a circle (the middle of an adaptive icon, which a launcher may cut round)
    x0, y0, x1, y1 = extent()
    k = r / ((((x1 - x0) / 2) ** 2 + ((y1 - y0) / 2) ** 2) ** 0.5)
    return cx - k * (x0 + x1) / 2, cy - k * (y0 + y1) / 2, k

def svg(w, h, body):
    return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %g %g" width="%g" height="%g">%s%s</svg>' % (w, h, w, h, DEFS, body)

def tile(size, rx):
    return '<rect width="%g" height="%g" rx="%g" fill="url(#tile)"/><rect width="%g" height="%g" rx="%g" fill="url(#sheen)"/>' % (size, size, rx, size, size, rx)

if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '.'
    # the full icon on a 512 tile (legacy icons, the PDF credit): the house fills more of it
    ox, oy, k = fit(256, 262, 430, 400)
    open(out + '/full.svg', 'w').write(svg(512, 512, tile(512, 112) + scene(ox, oy, k)))
    # adaptive icon: background and foreground, 432 each; the drawing kept in the middle 288
    open(out + '/bg.svg', 'w').write(svg(432, 432, '<rect width="432" height="432" fill="url(#tile)"/><rect width="432" height="432" fill="url(#sheen)"/>'))
    ox, oy, k = fit_round(216, 218, 158)
    open(out + '/fg.svg', 'w').write(svg(432, 432, scene(ox, oy, k)))
    print('full k', round(fit(256, 262, 430, 400)[2], 2), 'fg k', round(k, 2))
    for n, w in (('full', 1024), ('bg', 432), ('fg', 432)):
        subprocess.run(['rsvg-convert', '-w', str(w), '%s/%s.svg' % (out, n), '-o', '%s/%s.png' % (out, n)], check=True)
