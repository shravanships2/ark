# New pictures for the parts of a solar system, drawn in the finish of the app's 3D set (request R45; the battery
# came with R46, the sales executive with R48):
# the panel, the inverter, the mounting structure, the solar cable, earthing with the lightning rod, and the
# protection box. They stay here until Bharat approves them; then they move into leads/gen/b_art3d.py and
# design/new-look/art3d/, like every picture of the set.
# No see-through strokes here (stroke-opacity): PDF viewers of the Poppler family then draw the gradient fills that
# follow faint. A see-through fill (opacity on a filled shape) is safe.
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), 'leads', 'gen'))

from b_art3d import HIDDEN_DEFS, gl, ic, lin, sh  # noqa: E402

QDEFS = ''.join([
    lin('soil', '#C4905A', '#774822', 0, 1), lin('copper', '#F8C594', '#B9621C'), lin('wire', '#FF8E78', '#C3261C'),
    lin('body', '#FFFFFF', '#DCE4ED', 0.35, 1), lin('glass', '#E3EFFC', '#A3C3EA'), lin('beam', '#F4F7FA', '#B5C2D1'),
    lin('beamD', '#AEBBCB', '#77889D'), lin('skin', '#FFDCBD', '#DFA176'),
])
ALL_DEFS = (HIDDEN_DEFS + '<svg width="0" height="0" style="position: absolute" aria-hidden="true"><defs>' + QDEFS + '</defs></svg>')


def grid(cols, rows, mx, my, gx, gy):
    w = (1 - 2 * mx - (cols - 1) * gx) / cols
    h = (1 - 2 * my - (rows - 1) * gy) / rows
    return ''.join(f'<rect x="{mx + i * (w + gx):.3f}" y="{my + j * (h + gy):.3f}" width="{w:.3f}" height="{h:.3f}" rx="0.014" fill="url(#a3-cell)"/>'
                   for j in range(rows) for i in range(cols))


def plug(x, y, rot, tip='silver'):
    # The end of a solar cable: an MC4 connector.
    return (f'<g transform="rotate({rot} {x} {y})"><rect x="{x - 7}" y="{y - 4.5}" width="14" height="9" rx="3" fill="url(#a3-ink)"/>'
            f'<rect x="{x + 6}" y="{y - 2.8}" width="5" height="5.6" rx="1.4" fill="url(#a3-{tip})"/></g>')


PANEL = ('Solar panel', sh(54, 88, 28, 4.5)
         + '<polygon points="38,80 78,75 78,80.5 38,85.5" fill="url(#a3-steel)"/>'
         + '<polygon points="24,22 64,17 78,75 38,80" fill="url(#a3-frame)"/>'
         + f'<g transform="matrix(40 -5 14 58 24 22)">{grid(3, 5, 0.06, 0.035, 0.035, 0.022)}'
         + '<polygon points="0.36,0.035 0.68,0.035 0.42,0.965 0.06,0.965 0.06,0.7" fill="#fff" opacity="0.2"/></g>')

INVERTER = ('Inverter', sh(48, 89, 24, 3.8)
            + '<path d="M38 72V84" stroke="#D8402F" stroke-width="4.6" stroke-linecap="round"/>'
            + '<path d="M48 72V86" stroke="#26332C" stroke-width="4.6" stroke-linecap="round"/>'
            + '<path d="M58 72V84" stroke="#2E7D32" stroke-width="4.6" stroke-linecap="round"/>'
            + '<rect x="20" y="10" width="56" height="66" rx="9" fill="url(#a3-body)" stroke="#C5D0DC" stroke-width="1"/>'
            + '<path d="M20 23V19a9 9 0 0 1 9-9h38a9 9 0 0 1 9 9v4z" fill="url(#a3-green)"/>'
            + '<rect x="28" y="29" width="40" height="19" rx="4" fill="url(#a3-ink)"/>'
            + '<path d="M34 38.5c3-7 6-7 9 0s6 7 9 0 6-7 9 0" fill="none" stroke="#8DE28F" stroke-width="2.2" stroke-linecap="round"/>'
            + '<circle cx="31.5" cy="56" r="2.7" fill="#3FB44A"/><circle cx="39.5" cy="56" r="2.7" fill="url(#a3-goldL)"/>'
            + ''.join(f'<rect x="{x}" y="59" width="3.2" height="11" rx="1.6" fill="#B9C6D4"/>' for x in (47, 53, 59, 65))
            + gl(31, 15.5, 8, 2.4, -6, 0.45))

_b = 'fill="url(#a3-beam)" stroke="#9FAEC0" stroke-width="0.7"'
_d = 'fill="url(#a3-beamD)"'
STRUCTURE = ('Mounting structure', sh(48, 88, 34, 4)
             # the frame at the back
             + f'<rect x="71.5" y="13" width="6" height="62" {_d}/><rect x="41.5" y="45" width="6" height="30" {_d}/>'
             + f'<polygon points="40,47 76,11 79,14 43,50" {_d}/>'
             + f'<rect x="39" y="74" width="11" height="3" rx="1.5" {_d}/><rect x="69" y="74" width="11" height="3" rx="1.5" {_d}/>'
             # the panel it carries, as a ghost
             + '<polygon points="14,57 51,21 77,12 41,48" fill="url(#a3-blue)" opacity="0.34"/>'
             + '<polygon points="14,57 51,21 77,12 41,48" fill="none" stroke="#F3F7FC" stroke-width="1"/>'
             # the rails across
             + f'<polygon points="16,53 43,44 44,48 17,57" {_b}/><polygon points="31,38 58,29 59,33 32,42" {_b}/>'
             + f'<polygon points="47,22 74,13 75,17 48,26" {_b}/>'
             # the frame in front
             + '<path d="M21 82L47 50" stroke="#8496AD" stroke-width="3.2" stroke-linecap="round"/>'
             + f'<rect x="45.5" y="22" width="6.6" height="62" {_b}/><rect x="15.5" y="54" width="6.6" height="30" {_b}/>'
             + f'<polygon points="12.5,57 50,19.5 54.2,23.7 16.7,61.2" {_b}/>'
             + '<rect x="12.5" y="83" width="12.5" height="3.4" rx="1.7" fill="#8496AD"/><rect x="42.5" y="83" width="12.5" height="3.4" rx="1.7" fill="#8496AD"/>'
             + ''.join(f'<circle cx="{x}" cy="{y}" r="1.7" fill="url(#a3-goldL)"/>' for x, y in ((18.7, 57.5), (48.7, 25), (18.7, 80), (48.7, 80))))

CABLE = ('Solar cable', sh(46, 87, 30, 4.5)
         + '<ellipse cx="42" cy="44" rx="27" ry="25" fill="none" stroke="url(#a3-wire)" stroke-width="8.5"/>'
         + '<ellipse cx="42" cy="44" rx="17.5" ry="16" fill="none" stroke="url(#a3-ink)" stroke-width="8.5"/>'
         + '<path d="M18 36a27 25 0 0 1 19-16.5" fill="none" stroke="#FBC0B6" stroke-width="2.4" stroke-linecap="round"/>'
         + '<path d="M27.5 38a17.5 16 0 0 1 10-9" fill="none" stroke="#8F9A93" stroke-width="2.2" stroke-linecap="round"/>'
         + '<path d="M61 61C67 68 71 72 77 74" fill="none" stroke="url(#a3-wire)" stroke-width="6.2" stroke-linecap="round"/>' + plug(82, 75.5, 14)
         + '<path d="M58 50C65 52 70 51 76 50" fill="none" stroke="#2A3630" stroke-width="6.2" stroke-linecap="round"/>' + plug(82, 49.5, -6, 'goldL'))

EARTH = ('Earthing and the lightning rod', sh(48, 89, 30, 3.6)
         + '<path d="M73 5L61 23h9l-5 14 16-20h-9z" fill="url(#a3-goldL)"/>'
         + '<rect x="12" y="52" width="72" height="34" rx="9" fill="url(#a3-soil)"/>'
         + '<rect x="12" y="48" width="72" height="11" rx="5.5" fill="url(#a3-green)"/>'
         + '<path d="M35 69h26M40 75h16M44.5 81h7" stroke="#F6E7CF" stroke-width="3" stroke-linecap="round"/>'
         + '<path d="M48 9l4.2 9h-8.4z" fill="url(#a3-copper)"/><rect x="45" y="17" width="6" height="48" rx="1.5" fill="url(#a3-copper)"/>'
         + '<rect x="41.5" y="37" width="13" height="6.4" rx="2" fill="url(#a3-silver)" stroke="#A9B7C9" stroke-width="0.8"/>'
         + '<path d="M13 29C26 29 29 40.2 41.5 40.2" fill="none" stroke="#2E7D32" stroke-width="4.4" stroke-linecap="round"/>'
         + '<path d="M16 29.2C26 29.6 29 40.2 39 40.2" fill="none" stroke="#F9D548" stroke-width="4.4" stroke-dasharray="3.6 5"/>')

_cb = ''
for _i, _x in enumerate((29, 43, 57)):
    _cb += (f'<rect x="{_x}" y="29" width="10" height="24" rx="2.5" fill="#fff" stroke="#B9C6D4" stroke-width="0.9"/>'
            f'<rect x="{_x + 2.6}" y="33" width="4.8" height="9.5" rx="2" fill="url(#a3-ink)"/>'
            f'<circle cx="{_x + 5}" cy="48" r="1.6" fill="#3FB44A"/>')
DBBOX = ('Protection box', sh(48, 89, 26, 3.8)
         + '<path d="M36 74V85" stroke="#D8402F" stroke-width="4.6" stroke-linecap="round"/>'
         + '<path d="M48 74V86.5" stroke="#26332C" stroke-width="4.6" stroke-linecap="round"/>'
         + '<path d="M60 74V85" stroke="#2E7D32" stroke-width="4.6" stroke-linecap="round"/>'
         + '<rect x="16" y="14" width="64" height="62" rx="10" fill="url(#a3-body)" stroke="#C5D0DC" stroke-width="1"/>'
         + '<rect x="23" y="24" width="50" height="34" rx="6" fill="url(#a3-glass)" stroke="#8FB0D6" stroke-width="1"/>' + _cb
         + '<polygon points="27,24 40,24 30,58 23,58 23,34" fill="#fff" opacity="0.3"/>'
         + '<rect x="28" y="64" width="24" height="5" rx="2.5" fill="#B9C6D4"/><circle cx="66" cy="66.5" r="3.1" fill="url(#a3-goldL)"/>'
         + gl(28, 19.5, 8, 2.2, -6, 0.55))

_lv = ''.join(f'<rect x="28" y="{y}" width="40" height="8.5" rx="3" fill="{c}"/>'
               for y, c in ((27, '#56655C'), (39.5, 'url(#a3-green)'), (52, 'url(#a3-green)'), (64.5, 'url(#a3-green)')))
BATTERY = ('Battery', sh(48, 89, 26, 3.8)
           + '<rect x="29" y="9" width="12" height="9" rx="2.6" fill="#D8402F"/><rect x="55" y="9" width="12" height="9" rx="2.6" fill="url(#a3-steel)"/>'
           + '<rect x="18" y="15" width="60" height="64" rx="10" fill="url(#a3-ink)"/>'
           + '<rect x="18" y="15" width="60" height="64" rx="10" fill="#fff" opacity="0.14"/>'
           + '<rect x="19.5" y="16.5" width="57" height="61" rx="8.6" fill="url(#a3-ink)"/>' + _lv
           + '<path d="M72 30l-5 8h4l-2.5 7 7-9.5h-4z" fill="url(#a3-goldL)"/>' + gl(31, 21.5, 9, 2.4, -6, 0.3))

# The sales executive: a person in the company's green jacket, a white shirt and a gold tie (request R48).
EXECUTIVE = ('Sales executive', sh(48, 88.5, 29, 4)
             + '<path d="M13 87C13 67 27 57 48 57C69 57 83 67 83 87Z" fill="url(#a3-green)"/>'
             + '<polygon points="36.5,57.6 59.5,57.6 48,79" fill="url(#a3-silver)"/>'
             + '<polygon points="36.5,57.6 48,79 39.5,75.5 31,62" fill="url(#a3-greenD)"/>'
             + '<polygon points="59.5,57.6 48,79 56.5,75.5 65,62" fill="url(#a3-greenD)"/>'
             + '<rect x="42.5" y="46" width="11" height="12.5" rx="4" fill="#D2935F"/>'
             + '<polygon points="40.5,56 48,61.5 43.6,65" fill="#fff"/><polygon points="55.5,56 48,61.5 52.4,65" fill="#fff"/>'
             + '<polygon points="45.4,60.5 50.6,60.5 49.7,64.6 46.3,64.6" fill="url(#a3-goldL)"/>'
             + '<polygon points="46.3,64.6 49.7,64.6 51.4,74 48,78.6 44.6,74" fill="url(#a3-goldL)"/>'
             + '<circle cx="48" cy="34" r="15.5" fill="url(#a3-skin)"/>'
             + '<path d="M32.5 35.4C31 22.6 38.2 15 48.6 15C58.8 15 65.4 21.8 63.6 34.6C63 29.8 61.6 26.8 58.8 24.6'
             'C53.2 27.8 43.4 28.6 36.2 26.6C34.2 28.8 33 31.6 32.5 35.4Z" fill="url(#a3-ink)"/>'
             + '<rect x="59.5" y="70.5" width="9.5" height="6.4" rx="1.7" fill="#fff"/><rect x="61.2" y="72.6" width="6.1" height="1.5" rx="0.75" fill="url(#a3-goldL)"/>'
             + gl(42.5, 20.2, 6.2, 2.3, -18, 0.3))

PARTS = {'executive': EXECUTIVE, 'battery': BATTERY, 'panel': PANEL, 'inverter': INVERTER, 'structure': STRUCTURE, 'cable': CABLE, 'earth': EARTH, 'dbbox': DBBOX}


def pic(name, size=72, extra=''):
    if name not in PARTS:
        return ic(name, size, extra)
    label, body = PARTS[name]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="{size}" height="{size}" role="img" aria-label="{label}" '
            f'style="flex: none; {extra}">{body}</svg>')


def file_svg(name):
    label, body = PARTS[name]
    from b_art3d import DEFS
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="96" height="96" role="img" aria-label="{label}">'
            f'<defs>{DEFS}{QDEFS}</defs>{body}</svg>\n')


if __name__ == '__main__':
    out = sys.argv[1] if len(sys.argv) > 1 else '.'
    os.makedirs(out, exist_ok=True)
    for n in PARTS:
        open(os.path.join(out, n + '.svg'), 'w', encoding='utf-8').write(file_svg(n))
    print('wrote', ', '.join(PARTS))
