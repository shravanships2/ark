# Last seen as a map, and live location (requests R88 and R89, 1 Dec 2026; docs/attendance-leave-and-live.md, section 2).
# Two levels on one page: the trail (a position every 10 minutes, for those who see attendance) and live (the CEO only,
# with the switch Live location on, while his map is open). The map drawn here is a stand-in of our own: the app
# draws OpenStreetMap's map in its place, with its credit line.
from lib import *
from b_leads_win import w_btn, w_toggle, H1
from b_quotemaker import switch

CHEV = '#9AA39C'
M_GROUND = '#EBEEE6'
M_ROAD = '#FFFFFF'
M_CASE = '#D9DED4'
M_MAIN = '#FFF6DC'
M_MAIN_CASE = '#E6D7A8'
M_WATER = '#CFE4F3'
M_PARK = '#D8EAD0'
M_LABEL = '#7C877F'

# ---- the stand-in map: a sketch of Agra in its own units (about 12 m to a unit) ----------------------------------

ROADS = {
    'nh19': [(-40, 110), (140, 160), (290, 198), (400, 250), (470, 292), (540, 345), (640, 400), (740, 438), (860, 470), (1040, 520)],
    'mg': [(440, -30), (462, 150), (470, 292), (500, 380), (492, 470), (480, 560), (510, 700), (530, 830)],
    'shastri': [(40, 300), (150, 250), (230, 215), (290, 198)],
    'bypass': [(470, 292), (540, 262), (610, 240), (680, 236), (748, 250)],
    'dayal': [(462, 150), (520, 120), (600, 110), (692, 84)],
    'knlink': [(600, 110), (610, 240), (575, 295), (540, 345)],
    'bodla': [(290, 198), (310, 330), (350, 450), (360, 520), (372, 660), (380, 830)],
    'shahganj': [(360, 520), (492, 470)],
    'fatehabad': [(480, 560), (640, 585), (790, 600), (1040, 650)],
    'trans': [(740, 438), (800, 340), (860, 250), (900, 120), (930, -30)],
    'west': [(150, 250), (170, 380), (220, 500), (360, 520)],
}
MAIN = ('nh19',)
RIVER = [(700, -40), (690, 90), (750, 180), (752, 250), (720, 340), (735, 430), (800, 500), (880, 560), (910, 660), (990, 760), (1070, 830)]
PARKS = [(285, 140, 42, 28), (430, 350, 26, 20), (545, 52, 70, 26), (805, 556, 40, 22), (96, 330, 28, 18), (700, 640, 36, 24)]
PLACES = [('Shastripuram', 144, 208), ('Sikandra', 392, 178), ('Dayal Bagh', 540, 42), ('Kamla Nagar', 672, 210),
          ('Sanjay Place', 604, 372), ('Shahganj', 296, 560), ('Trans Yamuna', 880, 330), ('Taj Ganj', 800, 632)]
OFFICE = (150, 250)


def _curve(pts):
    """Catmull-Rom through the points, as cubic segments: [(p1, c1, c2, p2), ...]."""
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[i - 1] if i > 0 else pts[i]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[i + 2] if i + 2 < len(pts) else pts[i + 1]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        out.append((p1, c1, c2, p2))
    return out


def _d(segs, f=lambda p: p):
    a = f(segs[0][0])
    d = f'M{a[0]:.1f} {a[1]:.1f}'
    for _, c1, c2, p2 in segs:
        c1, c2, p2 = f(c1), f(c2), f(p2)
        d += f'C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {p2[0]:.1f} {p2[1]:.1f}'
    return d


class Map:
    """A window on the sketch: w by h pixels, centred on (cx, cy), s pixels to a unit."""
    n = 0

    def __init__(self, w, h, cx, cy, s, k=1.0):
        self.w, self.h, self.cx, self.cy, self.s, self.k = w, h, cx, cy, s, k
        Map.n += 1
        self.id = f'lm{Map.n}'

    def pt(self, x, y):
        return ((x - self.cx) * self.s + self.w / 2, (y - self.cy) * self.s + self.h / 2)

    def base(self):
        s, k = self.s, self.k
        vb = f'{self.cx - self.w / 2 / s:.1f} {self.cy - self.h / 2 / s:.1f} {self.w / s:.1f} {self.h / s:.1f}'

        def u(px):   # a width in screen pixels, in the sketch's units
            return f'{px * k / s:.2f}'
        out = [f'<svg viewBox="{vb}" width="{self.w}" height="{self.h}" aria-hidden="true" style="position: absolute; left: 0; top: 0; display: block">',
               f'<defs><pattern id="{self.id}" width="46" height="36" patternUnits="userSpaceOnUse" patternTransform="rotate(-13)">'
               f'<path d="M0 0H46M0 0V36" stroke="{M_ROAD}" stroke-width="{u(1.5)}" fill="none"/></pattern></defs>',
               f'<rect x="-200" y="-200" width="1500" height="1300" fill="{M_GROUND}"/>',
               f'<rect x="-200" y="-200" width="1500" height="1300" fill="url(#{self.id})"/>']
        for x, y, rx, ry in PARKS:
            out.append(f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{M_PARK}"/>')
        out.append(f'<path d="{_d(_curve(RIVER))}" fill="none" stroke="{M_WATER}" stroke-width="44" stroke-linecap="round"/>')
        for casing in (True, False):
            for name, pts in ROADS.items():
                main = name in MAIN
                wpx = (7 if main else 4.5) + (2 if casing else 0)
                col = (M_MAIN_CASE if main else M_CASE) if casing else (M_MAIN if main else M_ROAD)
                out.append(f'<path d="{_d(_curve(pts))}" fill="none" stroke="{col}" stroke-width="{u(wpx)}" stroke-linecap="round" stroke-linejoin="round"/>')
        out.append('</svg>')
        return '\n'.join(out)

    def places(self, skip=()):
        out = []
        for name, x, y in PLACES:
            px, py = self.pt(x, y)
            if name in skip or not (28 < px < self.w - 28 and 12 < py < self.h - 12):
                continue
            out.append(f'<span style="position: absolute; left: {px:.0f}px; top: {py:.0f}px; transform: translate(-50%, -50%); font-size: 10.5px; '
                       f'line-height: 14px; font-weight: 600; letter-spacing: 0.07em; text-transform: uppercase; color: {M_LABEL}; white-space: nowrap; '
                       f'text-shadow: 0 0 3px {M_GROUND}, 0 0 3px {M_GROUND}, 0 0 3px {M_GROUND}">{name}</span>')
        px, py = self.pt(708, 300)
        if 20 < px < self.w - 20 and 12 < py < self.h - 12:
            out.append(f'<span style="position: absolute; left: {px:.0f}px; top: {py:.0f}px; transform: translate(-50%, -50%) rotate(74deg); font-size: 10.5px; '
                       f'font-style: italic; letter-spacing: 0.08em; color: #6F9DBE; white-space: nowrap">Yamuna</span>')
        return '\n'.join(out)

    def credit(self, bottom=6):
        return (f'<span style="position: absolute; right: 6px; bottom: {bottom}px; padding: 1px 6px; border-radius: 4px; background: rgba(255, 255, 255, 0.82); '
                f'font-size: 10px; line-height: 14px; color: {QUIET}">© OpenStreetMap</span>')

    def lines(self, trail=None, tail=None):
        """The day's trail between its 10-minute points (dotted: the road between two points is not known) and the live tail."""
        out = [f'<svg width="{self.w}" height="{self.h}" aria-hidden="true" style="position: absolute; left: 0; top: 0; display: block; overflow: visible">']
        if trail:
            pts = ' '.join(f'{a:.1f},{b:.1f}' for a, b in (self.pt(x, y) for x, y in trail))
            out.append(f'<polyline points="{pts}" fill="none" stroke="{GREEN}" stroke-opacity="0.62" stroke-width="2.6" stroke-dasharray="0.1 7" stroke-linecap="round"/>')
        if tail:
            out.append(f'<path d="{tail}" fill="none" stroke="{WHITE}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>')
            out.append(f'<path d="{tail}" fill="none" stroke="{GREEN}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>')
        out.append('</svg>')
        return '\n'.join(out)

    def dot(self, x, y):
        px, py = self.pt(x, y)
        return (f'<span style="position: absolute; left: {px:.1f}px; top: {py:.1f}px; transform: translate(-50%, -50%); width: 9px; height: 9px; box-sizing: border-box; '
                f'border-radius: 50%; background: {WHITE}; border: 2.2px solid {GREEN}"></span>')

    def stop(self, x, y, n):
        px, py = self.pt(x, y)
        return (f'<span style="position: absolute; left: {px:.1f}px; top: {py:.1f}px; transform: translate(-50%, -50%); width: 22px; height: 22px; box-sizing: border-box; '
                f'border-radius: 50%; background: {INK}; border: 2px solid {WHITE}; color: {WHITE}; font-size: 11px; line-height: 18px; font-weight: 700; '
                f'text-align: center; box-shadow: 0 1px 3px rgba(20, 32, 26, 0.3); {NUM}">{n}</span>')

    def office(self, label=True):
        from b_art3d import ic
        px, py = self.pt(*OFFICE)
        lab = (f'<span style="position: absolute; left: 50%; top: 30px; transform: translateX(-50%); font-size: 11px; line-height: 14px; font-weight: 600; '
               f'color: {MID}; white-space: nowrap; text-shadow: 0 0 3px {M_GROUND}, 0 0 3px {M_GROUND}">Office</span>') if label else ''
        return (f'<span style="position: absolute; left: {px:.1f}px; top: {py:.1f}px; transform: translate(-50%, -50%); width: 34px; height: 34px; '
                f'display: flex; align-items: center; justify-content: center">{ic("house", 34)}{lab}</span>')

    def pin(self, x, y, ini, state, size=38, acc=0, head=None, label=None, lcolor=INK, below=True, side=False):
        px, py = self.pt(x, y)
        ring = {'live': GREEN, 'still': GREEN, 'trail': GREEN, 'silent': RED, 'out': SLA, 'fake': AMB}[state]
        halo = ''
        if acc:
            dash = 'dashed' if state in ('silent', 'fake') else 'solid'
            rgb = {'silent': '217, 48, 37', 'fake': '199, 119, 0'}.get(state, '31, 107, 58')
            halo = (f'<span style="position: absolute; left: 50%; top: 50%; width: {acc * 2}px; height: {acc * 2}px; transform: translate(-50%, -50%); '
                    f'border-radius: 50%; background: rgba({rgb}, 0.13); border: 1.5px {dash} rgba({rgb}, 0.45); box-sizing: border-box"></span>')
        arrow = ''
        if head is not None:
            r = size / 2 + 7
            arrow = (f'<span style="position: absolute; left: 50%; top: 50%; width: 0; height: 0; transform: translate(-50%, -50%) rotate({head}deg) translateY(-{r}px); '
                     f'border-left: 6px solid transparent; border-right: 6px solid transparent; border-bottom: 9px solid {GREEN}"></span>')
        lab = ''
        if label:
            pos = f'top: {size + 5}px' if below else f'bottom: {size + 5}px'
            place = (f'left: {size + 7}px; top: 50%; transform: translateY(-50%)' if side
                     else f'left: 50%; {pos}; transform: translateX(-50%)')
            lab = (f'<span style="position: absolute; {place}; padding: 2px 8px; border-radius: 9px; background: {WHITE}; '
                   f'box-shadow: 0 1px 4px rgba(20, 32, 26, 0.22); font-size: 11.5px; line-height: 16px; font-weight: 600; color: {lcolor}; white-space: nowrap; {NUM}">{label}</span>')
        return (f'<span style="position: absolute; left: {px:.1f}px; top: {py:.1f}px; transform: translate(-50%, -50%); width: {size}px; height: {size}px">'
                f'{halo}{arrow}{disc(ini, state, size, True)}{lab}</span>')


def disc(ini, state, size=36, on_map=False):
    """A person on the map and in the lists: the initials, with the ring that says the state."""
    fs = {28: 11, 32: 12, 36: 12, 38: 13, 40: 13, 44: 14, 52: 17}[size]
    ring = {'live': GREEN, 'still': GREEN, 'trail': GREEN, 'silent': RED, 'out': SLA, 'fake': AMB}[state]
    if state in ('live', 'still'):
        bg, fg, bd = GREEN, WHITE, f'2.5px solid {WHITE}'
    elif state == 'out':
        bg, fg, bd = SLA, WHITE, f'2.5px solid {WHITE}'
    else:
        bg, fg, bd = WHITE, (OK_T if state == 'trail' else MID), f'2.5px solid {ring}'
    sh = 'box-shadow: 0 2px 6px rgba(20, 32, 26, 0.32); ' if on_map else ''
    pos = 'position: absolute; left: 0; top: 0; ' if on_map else ''
    return (f'<span aria-hidden="true" style="{pos}width: {size}px; height: {size}px; box-sizing: border-box; border-radius: 50%; flex: none; background: {bg}; '
            f'border: {bd}; {sh}color: {fg}; font-size: {fs}px; font-weight: 700; display: flex; align-items: center; justify-content: center">{ini}</span>')


def live_tag(text='Live'):
    return (f'<span style="display: inline-flex; align-items: center; gap: 6px; height: 28px; padding: 0 12px 0 10px; border-radius: 14px; background: {WHITE}; '
            f'box-shadow: 0 1px 4px rgba(20, 32, 26, 0.2); font-size: 12.5px; font-weight: 600; color: {OK_T}; flex: none">'
            f'<span style="width: 8px; height: 8px; border-radius: 50%; background: {OK}; box-shadow: 0 0 0 3px rgba(46, 139, 78, 0.22)"></span>{text}</span>')


# ---- the sample day (Tuesday, 1 December, 3:42 pm) ---------------------------------------------------------------

ARYAN_TRAIL = [(150, 250), (230, 215), (400, 250), (540, 262), (610, 240), (575, 295), (540, 345), (470, 292), (462, 150), (520, 120), (600, 110)]
ARYAN_POINTS = [(230, 215), (400, 250), (540, 262), (575, 295), (470, 292), (462, 150), (600, 110)]   # the 10-minute points on the road
ARYAN_STOPS = [(150, 250), (610, 240), (540, 345), (520, 120)]
ARYAN_NOW = (603.8, 159.4)
PANKAJ = (500, 380)
GAURAV = (290, 198)
GAURAV_TRAIL = [(150, 250), (170, 380), (220, 500), (360, 520), (350, 450), (310, 330), (290, 198)]
STOP_ROWS = [(1, 'Office, Shastripuram', '10:02 to 10:42 am', '40 min'),
             (2, 'Rakesh Sharma, Kamla Nagar', '11:20 am to 12:40 pm', '1 h 20 min'),
             (3, 'Sanjay Place', '12:55 to 1:30 pm', '35 min'),
             (4, 'Mukesh Jain, Dayal Bagh', '1:55 to 3:35 pm', '1 h 40 min')]


def aryan_tail(m):
    seg = _curve(ROADS['dayal'])[1]          # Dayal Bagh Road, from his last stop to the turn
    a, c1, c2, b = (m.pt(*p) for p in seg)
    n = m.pt(*ARYAN_NOW)
    return (f'M{a[0]:.1f} {a[1]:.1f}C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {b[0]:.1f} {b[1]:.1f}L{n[0]:.1f} {n[1]:.1f}')


def aryan_layers(m, live=True, stops=True, last_label=None):
    out = [m.lines(ARYAN_TRAIL, aryan_tail(m) if live else None)]
    out += [m.dot(x, y) for x, y in ARYAN_POINTS[:-1]]
    if live:
        out.append(m.dot(*ARYAN_POINTS[-1]))
    if stops:
        out += [m.stop(x, y, i + 1) for i, (x, y) in enumerate(ARYAN_STOPS) if (x, y) != OFFICE]
    return '\n'.join(out)


def figures(items, pad='14px 16px', margin='0', fs=22):
    cells = []
    for i, (n, label, color) in enumerate(items):
        pl = '' if i == 0 else f'; padding-left: 16px; border-left: 1px solid {HAIR}'
        cells.append(f'<div style="display: flex; flex-direction: column; gap: 2px{pl}"><span style="font-size: {fs}px; line-height: 26px; font-weight: 700; '
                     f'color: {color}; {NUM}; white-space: nowrap">{n}</span><span style="font-size: 12px; line-height: 16px; color: {QUIET}">{label}</span></div>')
    return (f'<section style="margin: {margin}; padding: {pad}; background: {WHITE}; border: 1px solid {LINE}; border-radius: 14px; display: grid; '
            f'grid-template-columns: repeat({len(items)}, minmax(0, 1fr)); flex: none">' + ''.join(cells) + '</section>')


def stop_row(n, name, times, stay, dense=False):
    mh = 52 if dense else 58
    return (f'<div style="min-height: {mh}px; display: flex; align-items: center; gap: 12px; padding: 6px 14px; box-sizing: border-box">'
            f'<span style="width: 22px; height: 22px; border-radius: 50%; background: {INK}; color: {WHITE}; font-size: 11px; line-height: 22px; font-weight: 700; '
            f'text-align: center; flex: none; {NUM}">{n}</span>'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px">'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{name}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {NUM}; {ELL}">{times}</span></span>'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}; flex: none; {NUM}">{stay}</span></div>')


def who_row(ini, state, name, sub, right, rcolor, sel=False, sub_color=QUIET):
    bg = f'; background: {TINT}' if sel else ''
    return (f'<a href="#" style="min-height: 60px; display: flex; align-items: center; gap: 12px; padding: 8px 16px; box-sizing: border-box; text-decoration: none; '
            f'color: inherit{bg}">{disc(ini, state, 36)}'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{name}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {sub_color}; {NUM}; {ELL}">{sub}</span></span>'
            f'<span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {rcolor}; flex: none; {NUM}; white-space: nowrap">{right}</span></a>')


PEOPLE = [('AR', 'live', 'Aryan', 'Kamla Nagar · 22 km/h', '4 s', OK_T),
          ('PK', 'still', 'Pankaj', 'Sanjay Place · here 25 min', '9 s', OK_T),
          ('GV', 'silent', 'Gaurav', 'Sikandra · location off', 'Silent 3:10 pm', RED_T)]


def people_rows(sel=None):
    rows = []
    for i, (ini, state, name, sub, right, rc) in enumerate(PEOPLE):
        bd = f' style="border-bottom: 1px solid {HAIR}"' if i < len(PEOPLE) - 1 else ''
        rows.append(f'<li{bd}>{who_row(ini, state, name, sub, right, rc, sel == name)}</li>')
    return '<ul style="list-style: none; margin: 0; padding: 0">' + ''.join(rows) + '</ul>'


def all_pins(m, labels=True, side=False):
    out = [m.office()]
    out.append(m.pin(*GAURAV, 'GV', 'silent', label='Gaurav · Silent' if labels else None, lcolor=RED_T, below=False))
    out.append(m.pin(*PANKAJ, 'PK', 'still', label='Pankaj · 9 s' if labels else None))
    out.append(m.pin(*ARYAN_NOW, 'AR', 'live', head=176, label='Aryan · 4 s' if labels else None, below=False, side=side))
    return '\n'.join(out)


# ---- the boards --------------------------------------------------------------------------------------------------

def live_map(measure=False):
    """Last seen, Map, as the CEO sees it with Live location on."""
    mh = 736
    m = Map(390, mh, 372, 430, 0.62)
    sheet = f'''<section aria-label="Office phones" style="position: absolute; left: 0; right: 0; bottom: 0; background: {WHITE}; border-radius: 20px 20px 0 0; box-shadow: 0 -6px 24px rgba(20, 32, 26, 0.12); padding: 8px 0 10px">
<span aria-hidden="true" style="display: block; width: 36px; height: 4px; border-radius: 2px; background: #D5DAD3; margin: 0 auto 4px"></span>
{people_rows()}
</section>'''
    body = f'''{top_bar('More', '#', 'Last seen', right=False)}
{segmented(['List', 'Map'], 'Map', 38, 13, '0 20px 12px')}
<div style="position: relative; flex: 1; min-height: {mh}px; overflow: hidden">
{m.base()}
{m.places()}
{all_pins(m)}
<span style="position: absolute; left: 12px; top: 12px">{live_tag()}</span>
{m.credit(218)}
{sheet}
</div>'''
    return phone(844, body, None, measure)


def live_person(measure=False):
    """One person, live: where he is now, and his day."""
    mh = 318
    m = Map(390, mh, 545, 226, 1.2, 1.4)
    body = f'''{top_bar('Map', '#', 'Aryan', right=False)}
<div style="position: relative; height: {mh}px; flex: none; overflow: hidden">
{m.base()}
{m.places(skip=('Dayal Bagh',))}
{aryan_layers(m)}
{m.pin(*ARYAN_NOW, 'AR', 'live', 44, acc=36, head=176)}
<span style="position: absolute; left: 12px; top: 12px">{live_tag()}</span>
{m.credit()}
</div>
<main style="padding: 16px 20px 20px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px; min-width: 0">
<h1 style="margin: 0; font-size: 20px; line-height: 26px; font-weight: 700; letter-spacing: -0.01em">Near Kamla Nagar</h1>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {NUM}">4 s ago · on the way from Dayal Bagh</span>
</div>
</div>
{figures([('22 km/h', 'speed', INK), ('8 m', 'accuracy', INK), ('62%', 'battery', INK)])}
<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 10px">
{btn('Call', 'primary', 48, 'phone')}
{btn('Open in Maps', 'outline', 48, 'navigate')}
</div>
{group_label('Today', '4 stops', MID, '6px 0 0')}
{list_card([stop_row(*r) for r in STOP_ROWS])}
</main>'''
    return phone(881, body, None, measure)


def live_silent(measure=False):
    """A phone that went quiet: the last position, since when, and why when the phone could tell."""
    mh = 268
    m = Map(390, mh, 300, 232, 1.5, 1.5)
    trail = m.lines(GAURAV_TRAIL[3:])
    dots = '\n'.join(m.dot(x, y) for x, y in GAURAV_TRAIL[4:-1])
    body = f'''{top_bar('Map', '#', 'Gaurav', right=False)}
<div style="position: relative; height: {mh}px; flex: none; overflow: hidden">
{m.base()}
{m.places()}
{trail}
{dots}
{m.pin(*GAURAV, 'GV', 'silent', 44, acc=30)}
{m.credit()}
</div>
<main style="padding: 16px 20px 20px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="margin: 0; font-size: 20px; line-height: 26px; font-weight: 700; letter-spacing: -0.01em; color: {RED_T}">Silent since 3:10 pm</h1>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {NUM}">Last position: Sikandra, 32 min ago</span>
</div>
{notice('Location was turned off on the phone', 'red', 'pin')}
{figures([('3:10 pm', 'last position', INK), ('12 m', 'accuracy', INK), ('41%', 'battery then', INK)])}
<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 10px">
{btn('Call', 'primary', 48, 'phone')}
{btn('Open in Maps', 'outline', 48, 'navigate')}
</div>
</main>'''
    return phone(605, body, None, measure)


def trail_day(measure=False):
    """The trail, as the manager and the telecaller see it: the day's stops and a position every 10 minutes. No live."""
    mw, mh = 350, 236
    m = Map(mw, mh, 385, 214, 0.6, 0.9)
    last = m.pt(600, 110)
    last_pin = m.pin(600, 110, 'AR', 'trail', 32, label='3:40 pm')
    body = f'''{top_bar('Last seen', '#', 'Aryan', right=False)}
<main style="padding: 4px 20px 20px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px; min-width: 0">
<h1 style="margin: 0; font-size: 20px; line-height: 26px; font-weight: 700; letter-spacing: -0.01em">Last seen 3:40 pm</h1>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}">Near Dayal Bagh · Tuesday, 1 December</span>
</div>
{pill('In', 'green')}
</div>
<div style="position: relative; height: {mh}px; flex: none; overflow: hidden; border-radius: 16px; border: 1px solid {LINE}">
{m.base()}
{m.places(skip=('Dayal Bagh', 'Kamla Nagar', 'Shastripuram', 'Sanjay Place'))}
{aryan_layers(m, live=False)}
{m.office(label=False)}
{last_pin}
{m.credit()}
</div>
{group_label('Stops', 4, MID, '6px 0 0')}
{list_card([stop_row(*r) for r in STOP_ROWS])}
</main>'''
    return phone(655, body, None, measure)


def set_row(label, right, sub=None):
    s = f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">{sub}</span>' if sub else ''
    return (f'<div style="min-height: 52px; display: flex; align-items: center; gap: 14px; padding: 6px 14px; box-sizing: border-box">'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column"><span style="font-size: 15px; line-height: 22px; font-weight: 500">{label}</span>{s}</span>'
            f'{right}</div>')


def phone_row(ini, name, sub, tag, kind):
    return (f'<a href="#" style="min-height: 58px; display: flex; align-items: center; gap: 12px; padding: 6px 14px; box-sizing: border-box; text-decoration: none; color: inherit">'
            f'{avatar(ini, 36)}<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px">'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{name}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">{sub}</span></span>{pill(tag, kind)}{icon("next", 18, 2, CHEV)}</a>')


def live_settings(measure=False):
    """His Settings: the one switch, the trail's number, and the check of each office phone."""
    val = (f'<span style="display: flex; align-items: center; gap: 6px; font-size: 14px; line-height: 20px; color: {MID}; flex: none; {NUM}">10 min'
           f'{icon("next", 18, 2, CHEV)}</span>')
    body = f'''{top_bar('Settings', '#', 'Location', right=False)}
<main style="padding: 4px 20px 24px; display: flex; flex-direction: column; gap: 8px; flex: none">
{group_label('Live', None, MID)}
{list_card([set_row('Live location', switch(True))])}
{group_label('Trail', None, MID, '10px 0 0')}
{list_card([set_row('A position every', val)])}
{group_label('Office phones', 3, MID, '10px 0 0')}
{list_card([phone_row('AR', 'Aryan', 'Checked today, 10:02 am', 'Ready', 'green'),
            phone_row('PK', 'Pankaj', 'Checked today, 9:58 am', 'Ready', 'green'),
            phone_row('GV', 'Gaurav', 'Battery setting is restricted', 'Fix', 'amber')])}
</main>'''
    return phone(474, body, None, measure)


def pin_tile(state, ini, title, line, acc=0, head=None, badge=''):
    m = Map(226, 112, 548, 262, 1.5, 1.4)
    px, py = m.pt(548, 262)
    b = (f'<span style="position: absolute; left: {px + 10:.0f}px; top: {py - 26:.0f}px; width: 18px; height: 18px; border-radius: 50%; background: {AMB}; color: {WHITE}; '
         f'font-size: 12px; line-height: 18px; font-weight: 700; text-align: center; box-shadow: 0 1px 3px rgba(20, 32, 26, 0.3)">!</span>') if badge else ''
    return (f'<li style="display: flex; flex-direction: column; gap: 10px; padding: 12px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 16px">'
            f'<div style="position: relative; height: 112px; border-radius: 10px; overflow: hidden">{m.base()}{m.pin(548, 262, ini, state, 40, acc=acc, head=head)}{b}</div>'
            f'<div style="display: flex; flex-direction: column; gap: 2px; padding: 0 2px 2px"><span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{line}</span></div></li>')


def live_pins(measure=False):
    """The pin and what its ring says."""
    tiles = [pin_tile('live', 'AR', 'Live, moving', 'A position every 5 s. The arrow is the way he is going.', 28, 60),
             pin_tile('still', 'PK', 'Live, not moving', 'A position every 30 s.', 22),
             pin_tile('trail', 'AR', 'Last seen', 'The trail: at most 10 min old. What the manager and the telecaller see.'),
             pin_tile('silent', 'GV', 'Silent', 'Nothing for 20 min. The reason, when the phone told it.', 30),
             pin_tile('out', 'AR', 'After check-out', 'Office phones report at any hour. Only the CEO sees this.'),
             pin_tile('fake', 'GV', 'Fake GPS', 'Android marked the position as made up by an app.', 24, None, '!')]
    return (f'<div id="root" style="width: 780px; box-sizing: border-box; padding: 24px; background: {GROUND}; color: {INK}; font-family: {FONT}; display: flex; '
            f'flex-direction: column; gap: 16px">\n{defs3d()}\n'
            f'<div style="display: flex; flex-direction: column; gap: 2px"><h1 style="{H1}">The pin</h1>'
            f'<span style="font-size: 13px; line-height: 18px; color: {QUIET}">A person keeps the initials. The ring says the state, always with its word.</span></div>'
            f'<ul style="list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px">' + ''.join(tiles) + '</ul></div>')


def live_windows():
    """Last seen, Map, on the PC, as the CEO sees it with Live location on."""
    mw, mh = 682, 820
    m = Map(mw, mh, 426, 345, 0.97, 1.15)
    head = f'''<header style="display: flex; align-items: flex-end; justify-content: space-between; gap: 16px; flex-wrap: wrap">
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="{H1}">Last seen</h1>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {QUIET}; {NUM}">3 office phones · Tuesday, 1 December, 3:42 pm</p>
</div>
<div style="display: flex; align-items: center; gap: 12px">{live_tag()}{w_toggle(['List', 'Map'], 'Map')}</div>
</header>'''
    left = f'''<div style="display: flex; flex-direction: column; gap: 16px; min-width: 0">
<section aria-label="Office phones" style="{CARD}; overflow: hidden">{people_rows('Aryan')}</section>
<section aria-label="Aryan" style="{CARD}; padding: 16px; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px">
<h2 style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 700; letter-spacing: -0.01em">Near Kamla Nagar</h2>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {NUM}">Aryan · 4 s ago</span>
</div>
{figures([('22 km/h', 'speed', INK), ('8 m', 'accuracy', INK), ('62%', 'battery', INK)], '12px 14px', fs=20)}
<div style="display: flex; gap: 8px">{w_btn('Call', 'primary', 'phone')}{w_btn('Open in Maps', 'outline', 'navigate')}</div>
{group_label('Today', '4 stops', MID, '4px 0 0')}
<div style="margin: 0 -6px">{''.join(stop_row(*r, dense=True).replace('padding: 6px 14px', 'padding: 6px') for r in STOP_ROWS)}</div>
</section>
</div>'''
    right = f'''<section aria-label="Map" style="position: relative; height: {mh}px; border-radius: 16px; border: 1px solid {LINE}; overflow: hidden">
{m.base()}
{m.places()}
{aryan_layers(m)}
{all_pins(m, side=True)}
{m.credit()}
</section>'''
    main = head + f'\n<div style="display: grid; grid-template-columns: 380px minmax(0, 1fr); gap: 16px; align-items: start">\n{left}\n{right}\n</div>'
    return windows(963, 'Last seen', main)


BOARDS = [
    ('LiveMap', 'Last seen as a map, live, on the phone, proposed', 390, 844, live_map, False),
    ('LivePerson', 'One person live, on the phone, proposed', 390, 881, live_person, True),
    ('LiveSilent', 'A silent phone, on the phone, proposed', 390, 605, live_silent, True),
    ('TrailDay', 'The trail as the manager and the telecaller see it, proposed', 390, 655, trail_day, True),
    ('LiveSettings', 'Settings, Location, proposed', 390, 474, live_settings, True),
    ('LivePins', 'The pin and its states, proposed', 780, 560, live_pins, True),
    ('LiveWindows', 'Last seen as a map, live, on Windows, proposed', 1366, 963, live_windows, False),
]
