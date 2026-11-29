# The glossy 3D artwork (request R32): the app icon from the ST Green logo, and a set of small 3D
# pictures in the same finish. Run this file to write the SVG files:  python3 b_art3d.py <folder>
import math
import os
import sys

from lib import CAPS, CARD, FONT, GREEN, GROUND, INK, LINE, QUIET, WHITE

GOLD, FOREST, DEEP, MINT, PBLUE, CREAM = '#F9B233', '#2E7D32', '#1B5E20', '#C8E6C9', '#205495', '#FFFBED'


def lin(i, a, b, x2=1, y2=1):
    return (f'<linearGradient id="a3-{i}" x1="0" y1="0" x2="{x2}" y2="{y2}"><stop offset="0" stop-color="{a}"/>'
            f'<stop offset="1" stop-color="{b}"/></linearGradient>')


def rad(i, stops):
    s = ''.join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
    return f'<radialGradient id="a3-{i}" cx="0.35" cy="0.3" r="0.85">{s}</radialGradient>'


DEFS = ''.join([
    lin('green', '#86D38A', FOREST), lin('greenD', '#3E9B45', DEEP), lin('wedge', '#5FB365', '#2A7A30', 0.9, 1),
    rad('gold', [(0, '#FFE89A'), (0.55, GOLD), (1, '#E98A0C')]), lin('goldL', '#FFE08A', '#F09A16'),
    '<radialGradient id="a3-glow" cx="0.5" cy="0.5" r="0.5"><stop offset="0.45" stop-color="#F9B233" stop-opacity="0.34"/>'
    '<stop offset="1" stop-color="#F9B233" stop-opacity="0"/></radialGradient>',
    lin('blue', '#6EA8EE', '#1B4A92'), lin('blueL', '#C4DCFB', '#6CA0E2'), lin('cell', '#4F8EE0', '#143C84'),
    lin('silver', '#FFFFFF', '#D9E1EB', 0, 1), lin('steel', '#CBD5E2', '#8496AD'), lin('frame', '#FFFFFF', '#DCE4EE'),
    lin('red', '#FF9A82', '#D12A20'), lin('amber', '#FFCB66', '#C77700'), lin('fire', '#FF8A3D', '#DE3A1C', 0, 1),
    lin('ink', '#66756D', '#1E2B24'), lin('cream', '#FFFFFF', '#F3ECD8'), lin('creamD', '#EDE3C8', '#D5C8A6'),
    lin('mint', '#F1FAF1', '#BFE3C2', 0, 1), lin('sky', '#8DBBF3', '#2A62B8'),
    rad('ice', [(0, '#F4FBFF'), (0.5, '#A6D8F8'), (1, '#4C9EDD')]),
    '<filter id="a3-blur" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2.2"/></filter>',
    '<filter id="a3-blur2" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="9"/></filter>',
])


def sh(cx=48, cy=85, rx=24, ry=4.5, o=0.16):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#14201A" opacity="{o}" filter="url(#a3-blur)"/>'


def gl(cx, cy, rx, ry, rot=-30, o=0.45):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="#fff" opacity="{o}" transform="rotate({rot} {cx} {cy})"/>'


def rupee(cx, cy, s, color, sw):
    return (f'<path transform="translate({cx} {cy}) scale({s})" d="M-5 -7H5M-5 -3H5M-5 -7H-1C4 -7 4 1 -1 1H-5L3 8" fill="none" '
            f'stroke="{color}" stroke-width="{sw / s:.2f}" stroke-linecap="round" stroke-linejoin="round"/>')


def sparkle(x, y, s, color=GOLD):
    k = s * 0.28
    return (f'<path d="M{x} {y - s}C{x} {y - k} {x + k} {y} {x + s} {y}C{x + k} {y} {x} {y + k} {x} {y + s}'
            f'C{x} {y + k} {x - k} {y} {x - s} {y}C{x - k} {y} {x} {y - k} {x} {y - s}Z" fill="{color}"/>')


def star(cx, cy, r, color='#fff'):
    pts = []
    for i in range(10):
        a = math.radians(-90 + i * 36)
        rr = r if i % 2 == 0 else r * 0.45
        pts.append(f'{cx + rr * math.cos(a):.1f},{cy + rr * math.sin(a):.1f}')
    return f'<polygon points="{" ".join(pts)}" fill="{color}"/>'


def mark(shadow=True):
    # The ST Green roof: a green wedge, a glossy panel on its slope, the sun behind. Traced from the logo
    # sheet 11A. Local units: the wedge's base runs from x 10 to 190 at y 325.
    cells = ''
    for j in range(3):
        for i in range(4):
            cells += f'<rect x="{0.13 + i * 0.935:.3f}" y="{0.14 + j * 0.92:.3f}" width="0.86" height="0.8" rx="0.05" fill="url(#a3-cell)"/>'
    gloss = ('<polygon points="1.25,0.14 2.45,0.14 1.2,2.86 0.13,2.86 0.13,2.5" fill="#fff" opacity="0.2"/>'
             '<polygon points="3.1,0.14 3.5,0.14 2.25,2.86 1.85,2.86" fill="#fff" opacity="0.1"/>')
    s = '<ellipse cx="335" cy="333" rx="175" ry="11" fill="#14201A" opacity="0.2" filter="url(#a3-blur2)"/>' if shadow else ''
    return (s
            + '<circle cx="350" cy="75" r="118" fill="url(#a3-glow)"/><circle cx="350" cy="75" r="68" fill="url(#a3-gold)"/>'
            + '<ellipse cx="328" cy="48" rx="26" ry="15" fill="#fff" opacity="0.35" transform="rotate(-28 328 48)"/>'
            + '<polygon points="100,150 10,305 10,325 35,325" fill="#8ED092"/>'
            + '<polygon points="100,150 35,325 190,325" fill="url(#a3-wedge)"/>'
            + '<polygon points="190,310 483,278 483,293 190,325" fill="url(#a3-steel)"/>'
            + '<polygon points="100,150 393,118 483,278 190,310" fill="url(#a3-frame)"/>'
            + f'<g transform="matrix(73.25 -8 30 53.33 100 150)">{cells}{gloss}</g>')


def disc(grad, glyph):
    return (sh(48, 86, 20, 4) + f'<circle cx="48" cy="46" r="30" fill="url(#a3-{grad})"/>'
            + '<circle cx="48" cy="46" r="29" fill="none" stroke="#fff" stroke-opacity="0.25" stroke-width="2"/>'
            + gl(37, 29, 10, 5, -30, 0.35) + glyph)


W75 = 'stroke="#fff" stroke-width="7.5" stroke-linecap="round" stroke-linejoin="round" fill="none"'
PHONE = (sh(48, 86, 18, 4) + '<rect x="30" y="12" width="36" height="70" rx="8" fill="url(#a3-ink)"/>'
         '<rect x="33.5" y="18" width="29" height="54" rx="4" fill="url(#a3-mint)"/>'
         '<rect x="43" y="14.3" width="10" height="2" rx="1" fill="#8FA0B6"/>')

ICONS = {
    'roof': ('The ST Green roof', '<g transform="translate(6 24) scale(0.168)">' + mark() + '</g>'),
    'sun': ('Sun', sh() + '<circle cx="48" cy="46" r="40" fill="url(#a3-glow)"/><circle cx="48" cy="46" r="24" fill="url(#a3-gold)"/>'
            + gl(40, 36, 9, 5.5)),
    'house': ('House with a solar roof', sh(52, 86, 32, 5)
              + '<circle cx="78" cy="18" r="16" fill="url(#a3-glow)"/><circle cx="78" cy="18" r="9.5" fill="url(#a3-gold)"/>'
              + '<polygon points="50,52 86,48.2 86,78 50,82" fill="url(#a3-creamD)"/><polygon points="21,52 50,52 50,82 21,82" fill="url(#a3-cream)"/>'
              + '<rect x="30" y="62" width="11" height="20" rx="2" fill="url(#a3-green)"/><circle cx="38.6" cy="72.5" r="1.2" fill="#F9B233"/>'
              + '<polygon points="60,58.5 73,57.1 73,68.6 60,70" fill="url(#a3-blueL)"/>'
              + '<polygon points="34,26 16,53 20,56 50,56" fill="#8ED092"/><polygon points="34,26 21,56 52,56" fill="url(#a3-wedge)"/>'
              + '<polygon points="50,52 88,48 90,51.5 52,56" fill="url(#a3-steel)"/>'
              + '<polygon points="34,26 72,22 88,48 50,52" fill="url(#a3-frame)"/>'
              + '<g transform="matrix(38 -4 16 26 34 26)">'
              + ''.join(f'<rect x="{0.07 + i * 0.31:.3f}" y="{0.09 + j * 0.44:.3f}" width="0.27" height="0.38" rx="0.02" fill="url(#a3-cell)"/>' for j in range(2) for i in range(3))
              + '<polygon points="0.3,0.09 0.62,0.09 0.36,0.91 0.07,0.91 0.07,0.7" fill="#fff" opacity="0.2"/></g>'),
    'flame': ('Hot', sh(48, 86, 18, 4)
              + '<path d="M50 10C52 24 70 32 70 54C70 69 60 82 48 82C36 82 26 70 26 56C26 46 31 40 35 32C37 39 41 41 44 37C47 32 47 20 50 10Z" fill="url(#a3-fire)"/>'
              + '<path d="M48 46C52 54 60 58 60 66C60 74 55 80 48 80C41 80 36 74 36 67C36 60 44 55 48 46Z" fill="url(#a3-goldL)"/>'
              + gl(34, 56, 3.5, 8, 18, 0.3)),
    'snow': ('Cold', sh() + '<circle cx="48" cy="46" r="26" fill="url(#a3-ice)"/>'
             + '<path d="M48 29V63M33.3 37.5L62.7 54.5M33.3 54.5L62.7 37.5M43.5 33L48 36.5L52.5 33M43.5 59L48 55.5L52.5 59" '
               'stroke="#fff" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>' + gl(38, 33, 8, 4.5)),
    'phone': ('Call', PHONE + '<circle cx="48" cy="45" r="11.5" fill="url(#a3-green)"/>'
              + '<path d="M43.5 40.5C43.5 46.5 47 50 53 50" stroke="#fff" stroke-width="4.2" stroke-linecap="round" fill="none"/>'
              + '<path d="M72 28a10 10 0 0 1 0 14M77 22a18 18 0 0 1 0 26" stroke="#2E7D32" stroke-width="3" stroke-linecap="round" fill="none"/>'),
    'chat': ('Message', sh()
             + '<path d="M26 18H70A12 12 0 0 1 82 30V52A12 12 0 0 1 70 64H42L26 78V64A12 12 0 0 1 14 52V30A12 12 0 0 1 26 18Z" fill="url(#a3-green)"/>'
             + ''.join(f'<circle cx="{x}" cy="41" r="4" fill="#fff"/>' for x in (36, 48, 60)) + gl(36, 25, 14, 3.5, -6, 0.3)),
    'calendar': ('Visit booked', sh() + '<rect x="16" y="20" width="64" height="60" rx="10" fill="url(#a3-silver)"/>'
                 + '<path d="M16 30A10 10 0 0 1 26 20H70A10 10 0 0 1 80 30V38H16Z" fill="url(#a3-green)"/>'
                 + '<rect x="29" y="13" width="6" height="14" rx="3" fill="url(#a3-steel)"/><rect x="61" y="13" width="6" height="14" rx="3" fill="url(#a3-steel)"/>'
                 + ''.join(f'<rect x="{x}" y="{y}" width="8" height="8" rx="2" fill="#D5DDE8"/>' for y in (46, 60) for x in (25, 38, 51, 64) if (x, y) != (51, 60))
                 + '<circle cx="55" cy="64" r="8" fill="url(#a3-gold)"/>'),
    'navigate': ('On the way', sh(48, 86, 18, 4) + '<path d="M48 12L78 80L48 66L18 80Z" fill="url(#a3-blue)"/>'
                 + '<path d="M48 12V66L18 80Z" fill="#fff" opacity="0.28"/>'),
    'pin': ('Reached', sh(48, 86, 12, 3.5, 0.22)
            + '<path d="M48 12C33 12 22 23 22 38C22 57 48 82 48 82C48 82 74 57 74 38C74 23 63 12 48 12Z" fill="url(#a3-green)"/>'
            + '<circle cx="48" cy="38" r="11" fill="url(#a3-silver)"/>' + gl(36, 25, 7, 3.5)),
    'door': ('Waiting at the door', sh(44, 86, 24, 4.5) + '<rect x="22" y="14" width="40" height="70" rx="4" fill="url(#a3-steel)"/>'
             + '<rect x="26" y="18" width="32" height="66" rx="2" fill="url(#a3-green)"/>'
             + '<rect x="30" y="23" width="24" height="21" rx="2" fill="#1B5E20" opacity="0.32"/><rect x="30" y="51" width="24" height="27" rx="2" fill="#1B5E20" opacity="0.32"/>'
             + '<circle cx="54" cy="47.5" r="2.3" fill="url(#a3-gold)"/>'
             + '<circle cx="71" cy="30" r="15" fill="url(#a3-steel)"/><circle cx="71" cy="30" r="11.5" fill="#fff"/>'
             + '<path d="M71 23V30L76 33" stroke="#14201A" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'),
    'code': ("The customer's code", PHONE + '<rect x="38" y="33" width="40" height="21" rx="9" fill="#14201A" opacity="0.14" filter="url(#a3-blur)"/>'
             + '<rect x="37" y="31" width="40" height="21" rx="9" fill="#fff" stroke="#C8E6C9" stroke-width="1.5"/>'
             + ''.join(f'<circle cx="{x}" cy="41.5" r="2.7" fill="#2E7D32"/>' for x in (45, 53, 61, 69))),
    'shield': ('Verified', sh() + '<path d="M48 10L76 20V44C76 62 64 75 48 83C32 75 20 62 20 44V20Z" fill="url(#a3-green)"/>'
               + '<path d="M48 10L76 20V44C76 62 64 75 48 83Z" fill="#1B5E20" opacity="0.22"/>'
               + f'<path d="M34 46L44 56L63 35" {W75}/>' + gl(34, 23, 8, 3.5, -20, 0.3)),
    'camera': ('Photos', sh() + '<rect x="34" y="20" width="24" height="14" rx="5" fill="url(#a3-ink)"/>'
               + '<rect x="12" y="28" width="72" height="48" rx="11" fill="url(#a3-ink)"/>'
               + '<circle cx="48" cy="52" r="18" fill="url(#a3-silver)"/><circle cx="48" cy="52" r="13" fill="url(#a3-blue)"/>'
               + '<circle cx="43" cy="47" r="4" fill="#fff" opacity="0.6"/><rect x="66" y="34" width="10" height="6" rx="2" fill="url(#a3-goldL)"/>'),
    'folder': ('Job file', sh(48, 86, 30, 4.5)
               + '<path d="M12 28A7 7 0 0 1 19 21H37A5 5 0 0 1 40.6 22.6L46 28H77A7 7 0 0 1 84 35V73A7 7 0 0 1 77 80H19A7 7 0 0 1 12 73Z" fill="url(#a3-greenD)"/>'
               + '<rect x="22" y="22" width="48" height="36" rx="4" fill="url(#a3-cream)" transform="rotate(-6 46 40)"/>'
               + '<rect x="26" y="26" width="48" height="34" rx="4" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
               + '<path d="M33 35H58M33 43H50" stroke="#B9C4D2" stroke-width="3" stroke-linecap="round"/>'
               + '<path d="M10 45A7 7 0 0 1 17 38H79A7 7 0 0 1 86 45.6L83.5 73.6A7 7 0 0 1 76.5 80H19.5A7 7 0 0 1 12.5 73.6Z" fill="url(#a3-green)"/>'
               + gl(30, 47, 13, 3.6, -8, 0.5)
               + '<rect x="22" y="58" width="26" height="6" rx="3" fill="#E9F6EA" opacity="0.85"/>'),
    'clipboard': ('Requirement', sh() + '<rect x="20" y="16" width="56" height="68" rx="9" fill="url(#a3-blue)"/>'
                  + '<rect x="26" y="24" width="44" height="54" rx="4" fill="url(#a3-silver)"/><rect x="36" y="10" width="24" height="14" rx="5" fill="url(#a3-steel)"/>'
                  + '<path d="M42 41H63M42 53H63M42 65H55" stroke="#B9C4D2" stroke-width="3.4" stroke-linecap="round"/>'
                  + ''.join(f'<circle cx="34.5" cy="{y}" r="2.7" fill="#2E7D32"/>' for y in (41, 53, 65))),
    'quote': ('Quote', sh() + '<path d="M24 20A8 8 0 0 1 32 12H58L74 28V76A8 8 0 0 1 66 84H32A8 8 0 0 1 24 76Z" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
              + '<path d="M58 12V22A6 6 0 0 0 64 28H74Z" fill="#C3CEDC"/>'
              + '<rect x="32" y="22" width="20" height="6" rx="3" fill="url(#a3-green)"/>'
              + '<path d="M34 40H62M34 50H54M34 60H46" stroke="#B9C4D2" stroke-width="3.4" stroke-linecap="round"/>'
              + '<circle cx="62" cy="66" r="14" fill="url(#a3-gold)"/>' + rupee(62, 66, 0.95, '#fff', 2.8)),
    'coin': ('Money', sh() + '<circle cx="48" cy="52" r="28" fill="#D9860F"/><circle cx="48" cy="46" r="28" fill="url(#a3-gold)"/>'
             + '<circle cx="48" cy="46" r="21.5" fill="none" stroke="#E98A0C" stroke-width="2" opacity="0.55"/>'
             + rupee(48, 46, 1.55, '#9A5A00', 3.8) + gl(37, 31, 9, 4.5, -28, 0.5)),
    'bank': ('Loan', sh(48, 87, 30, 4) + '<path d="M48 12L82 32H14Z" fill="url(#a3-green)"/><circle cx="48" cy="25" r="3.6" fill="url(#a3-gold)"/>'
             + '<rect x="14" y="32" width="68" height="7" rx="2" fill="url(#a3-steel)"/>'
             + ''.join(f'<rect x="{x}" y="41" width="11" height="28" rx="3" fill="url(#a3-silver)" stroke="#A9B7C9"/>' for x in (20, 35, 50, 65))
             + '<rect x="14" y="70" width="68" height="7" rx="2" fill="url(#a3-steel)"/><rect x="10" y="77" width="76" height="6" rx="2" fill="#8496AD"/>'),
    'helmet': ('Technical survey', sh() + '<path d="M20 58C20 38 32 24 48 24C64 24 76 38 76 58Z" fill="url(#a3-goldL)"/>'
               + '<path d="M43 26A4 4 0 0 1 53 26V58H43Z" fill="#F09A16" opacity="0.75"/><rect x="12" y="56" width="72" height="10" rx="5" fill="#E98A0C"/>'
               + gl(32, 40, 4.5, 10, 28, 0.4)),
    'trophy': ('Won', sh(48, 87, 20, 4)
               + '<path d="M30 24H20C20 38 26 44 34 44M66 24H76C76 38 70 44 62 44" stroke="#F09A16" stroke-width="5.5" fill="none" stroke-linecap="round"/>'
               + '<path d="M28 16H68V34C68 48 59 58 48 58C37 58 28 48 28 34Z" fill="url(#a3-goldL)"/><rect x="44" y="56" width="8" height="12" fill="#E98A0C"/>'
               + '<rect x="32" y="68" width="32" height="12" rx="4" fill="url(#a3-greenD)"/>' + star(48, 35, 9) + gl(35, 26, 3.5, 8, 12, 0.4)
               + sparkle(14, 14, 5) + sparkle(82, 60, 4)),
    'clock': ('Waiting', sh() + '<circle cx="48" cy="48" r="32" fill="url(#a3-steel)"/><circle cx="48" cy="48" r="26" fill="#fff"/>'
              + '<path d="M48 25V29M48 67V71M25 48H29M67 48H71" stroke="#B9C4D2" stroke-width="3" stroke-linecap="round"/>'
              + '<path d="M48 33V48L59 55" stroke="#14201A" stroke-width="4" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'
              + '<circle cx="48" cy="48" r="3.2" fill="#2E7D32"/>'),
    'bell': ('Notification', sh(48, 87, 18, 4) + '<circle cx="48" cy="13" r="4" fill="#F09A16"/>'
             + '<path d="M48 14C36 14 28 23 28 36V52L20 66H76L68 52V36C68 23 60 14 48 14Z" fill="url(#a3-goldL)"/>'
             + '<path d="M40 70A8 8 0 0 0 56 70Z" fill="#E98A0C"/>' + gl(37, 32, 3.5, 10, 14, 0.4)
             + '<circle cx="68" cy="22" r="9" fill="url(#a3-red)" stroke="#fff" stroke-width="2"/>'),
    'done': ('Fine', disc('green', f'<path d="M34 47L44 57L63 36" {W75}/>')),
    'note': ('With a note', disc('amber', f'<path d="M48 31V50" {W75}/><circle cx="48" cy="61.5" r="4.4" fill="#fff"/>')),
    'no': ('Will not work', disc('red', f'<path d="M37 35L59 57M59 35L37 57" {W75}/>')),
}

USE = {
    'roof': 'App icon, login', 'sun': 'Home greeting, Warm', 'house': 'All done, a job is ready', 'flame': 'Hot', 'snow': 'Cold',
    'phone': 'Call', 'chat': 'WhatsApp message', 'calendar': 'Visit booked', 'navigate': 'On the way', 'pin': 'Reached, the site',
    'door': 'The wait at the door', 'code': "The customer's code", 'shield': 'Verified', 'camera': 'Photos',
    'folder': 'Jobs tab, a job file', 'clipboard': 'Requirement, empty list', 'quote': 'Quote', 'coin': 'Booking amount', 'bank': 'Loan', 'helmet': 'Technical survey',
    'trophy': 'Won', 'clock': 'Waiting, Nurture', 'bell': 'Notifications', 'done': 'Fine', 'note': 'With a note', 'no': 'Will not work',
}

ICONS.update({
    'tasks': ('My Day', sh() + '<rect x="18" y="14" width="60" height="68" rx="10" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
              + ''.join(f'<circle cx="32" cy="{y}" r="6.5" fill="url(#a3-green)"/><path d="M28.8 {y}l2.4 2.4 4.2-4.6" stroke="#fff" stroke-width="2.2" '
                        f'stroke-linecap="round" stroke-linejoin="round" fill="none"/>' for y in (32, 48))
              + '<circle cx="32" cy="64" r="5.5" fill="#fff" stroke="#B9C4D2" stroke-width="2"/>'
              + '<path d="M45 32H66M45 48H66M45 64H58" stroke="#B9C4D2" stroke-width="4" stroke-linecap="round"/>'),
    'people': ('Leads', sh(48, 86, 30, 4.5) + '<circle cx="66" cy="34" r="11" fill="#9BD49F"/><path d="M46 80C46 62 55 54 66 54C77 54 86 62 86 80Z" fill="#9BD49F"/>'
               + '<circle cx="38" cy="34" r="14" fill="url(#a3-green)"/><path d="M10 82C10 62 23 53 38 53C53 53 66 62 66 82Z" fill="url(#a3-green)"/>'
               + gl(32, 27, 6, 3.5)),
    'grid': ('More', sh(48, 87, 26, 4)
             + ''.join(f'<rect x="{x}" y="{y}" width="28" height="28" rx="8" fill="url(#a3-{g})"/>'
                       for x, y, g in ((16, 14, 'green'), (52, 14, 'goldL'), (16, 50, 'blue'), (52, 50, 'steel')))
             + gl(26, 21, 6, 2.5, -20, 0.35) + gl(62, 21, 6, 2.5, -20, 0.35)),
    'missed': ('Missed call', PHONE + '<circle cx="48" cy="45" r="11.5" fill="url(#a3-red)"/>'
               + '<path d="M43.5 40.5L52.5 49.5M52.5 40.5L43.5 49.5" stroke="#fff" stroke-width="3.6" stroke-linecap="round"/>'),
    'search': ('Search', sh() + '<path d="M60 60L78 78" stroke="#3B4A42" stroke-width="10" stroke-linecap="round"/>'
               + '<circle cx="42" cy="42" r="27" fill="url(#a3-steel)"/><circle cx="42" cy="42" r="20" fill="url(#a3-blueL)"/>' + gl(35, 33, 7, 4)),
    'filter': ('Filters', sh(48, 87, 26, 4) + '<path d="M16 28H80M16 48H80M16 68H80" stroke="#C3CEDC" stroke-width="7" stroke-linecap="round"/>'
               + '<circle cx="34" cy="28" r="10" fill="url(#a3-green)"/><circle cx="62" cy="48" r="10" fill="url(#a3-goldL)"/><circle cx="42" cy="68" r="10" fill="url(#a3-blue)"/>'),
    'plus': ('Add', disc('green', f'<path d="M48 31V61M33 46H63" {W75}/>')),
    'user': ('A person', sh(48, 86, 28, 4.5) + '<circle cx="48" cy="33" r="16" fill="url(#a3-green)"/>'
             + '<path d="M16 84C16 62 31 53 48 53C65 53 80 62 80 84Z" fill="url(#a3-green)"/>' + gl(41, 25, 7, 3.5)),
    'bolt': ('Electricity', sh(48, 87, 16, 4) + '<polygon points="56,10 22,52 44,52 38,86 74,40 52,40" fill="url(#a3-goldL)"/>' + gl(40, 38, 3, 9, 38, 0.35)),
    'chart': ('Reports', sh(48, 87, 30, 4) + '<rect x="16" y="54" width="18" height="26" rx="5" fill="url(#a3-blue)"/>'
              + '<rect x="39" y="38" width="18" height="42" rx="5" fill="url(#a3-green)"/><rect x="62" y="20" width="18" height="60" rx="5" fill="url(#a3-goldL)"/>'),
    'target': ('Targets', sh() + '<circle cx="48" cy="46" r="30" fill="url(#a3-red)"/><circle cx="48" cy="46" r="21" fill="#fff"/>'
               + '<circle cx="48" cy="46" r="12" fill="url(#a3-red)"/><circle cx="48" cy="46" r="4" fill="#fff"/>' + gl(36, 28, 9, 4, -30, 0.3)),
    'pencil': ('Log', sh() + '<rect x="14" y="22" width="52" height="60" rx="9" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
               + '<path d="M24 40H50M24 52H44M24 64H38" stroke="#B9C4D2" stroke-width="3.6" stroke-linecap="round"/>'
               + '<g transform="rotate(38 62 46)"><rect x="56" y="10" width="13" height="10" rx="3" fill="url(#a3-red)"/>'
                 '<rect x="56" y="18" width="13" height="44" fill="url(#a3-goldL)"/><path d="M56 62H69L62.5 76Z" fill="#F3D9B1"/>'
                 '<path d="M60.3 71.2H64.7L62.5 76Z" fill="#1E2B24"/></g>'),
    'swap': ('Give to', sh(48, 88, 28, 3.5) + '<path d="M16 24H58V14L80 30L58 46V36H16Z" fill="url(#a3-green)"/>'
             + '<path d="M80 60H38V50L16 66L38 82V72H80Z" fill="url(#a3-blue)"/>'),
    'globe': ('Website', sh() + '<circle cx="48" cy="46" r="30" fill="url(#a3-sky)"/>'
              + '<g stroke="#fff" stroke-width="2.6" fill="none" opacity="0.85"><ellipse cx="48" cy="46" rx="13" ry="30"/><path d="M18 46H78M22.5 31H73.5M22.5 61H73.5"/></g>'
              + gl(37, 29, 9, 4.5)),
    'help': ('Help', disc('sky', f'<path d="M39 38C39 27 57 27 57 38.5C57 46 48 46 48 54" {W75}/><circle cx="48" cy="64.5" r="4.4" fill="#fff"/>')),
    'logout': ('Log out', sh(44, 86, 24, 4.5) + '<rect x="16" y="14" width="38" height="68" rx="7" fill="url(#a3-steel)"/>'
               + '<rect x="23" y="21" width="24" height="54" rx="3" fill="#F4F7FA"/><path d="M38 41H62V30L84 48L62 66V55H38Z" fill="url(#a3-red)"/>'),
    'download': ('Download', sh(48, 88, 26, 3.5) + '<path d="M18 60V72A8 8 0 0 0 26 80H70A8 8 0 0 0 78 72V60" stroke="#9AABC0" stroke-width="8" stroke-linecap="round" fill="none"/>'
                 + '<path d="M40 12H56V38H70L48 62L26 38H40Z" fill="url(#a3-green)"/>'),
    'image': ('A photo', sh() + '<rect x="12" y="18" width="72" height="60" rx="11" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
              + '<rect x="19" y="25" width="58" height="46" rx="6" fill="url(#a3-blueL)"/><circle cx="34" cy="38" r="6" fill="url(#a3-gold)"/>'
              + '<path d="M19 65L38 46L50 58L60 50L77 65A6 6 0 0 1 71 71H25A6 6 0 0 1 19 65Z" fill="url(#a3-green)"/>'),
    'offline': ('No network', sh() + '<path d="M30 68A17 17 0 0 1 28 34A22 22 0 0 1 70 36A16 16 0 0 1 68 68Z" fill="url(#a3-silver)" stroke="#C3CEDC" stroke-width="1.5"/>'
                + '<circle cx="66" cy="64" r="14" fill="url(#a3-red)" stroke="#fff" stroke-width="2.5"/><path d="M59 57L73 71" stroke="#fff" stroke-width="4.5" stroke-linecap="round"/>'),
    'error': ('Something went wrong', sh(48, 88, 30, 3.5)
              + '<path d="M48 12C51 12 53.5 13.5 55 16L84 68C87 74 83 82 76 82H20C13 82 9 74 12 68L41 16C42.5 13.5 45 12 48 12Z" fill="url(#a3-amber)"/>'
              + '<path d="M48 34V56" stroke="#fff" stroke-width="7.5" stroke-linecap="round"/><circle cx="48" cy="68" r="4.4" fill="#fff"/>'),
    'archive': ('Lost', sh() + '<rect x="16" y="36" width="64" height="46" rx="7" fill="url(#a3-steel)"/>'
                + '<rect x="11" y="20" width="74" height="20" rx="6" fill="url(#a3-silver)" stroke="#C3CEDC"/><rect x="37" y="50" width="22" height="7" rx="3.5" fill="#5B6B7C"/>'),
    'update': ('An update is ready', disc('sky', f'<path d="M48 62V33M35 45L48 32L61 45" {W75}/>')),
    'checkin': ('Check-in', sh() + '<rect x="41" y="10" width="14" height="16" rx="4" fill="url(#a3-steel)"/>'
                + '<rect x="20" y="20" width="56" height="62" rx="10" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
                + '<circle cx="48" cy="42" r="9" fill="url(#a3-blue)"/><path d="M32 66C32 56 39 52 48 52C57 52 64 56 64 66Z" fill="url(#a3-blue)"/>'
                + '<path d="M34 73H56" stroke="#B9C4D2" stroke-width="3.6" stroke-linecap="round"/>'
                + '<circle cx="70" cy="70" r="12" fill="url(#a3-green)" stroke="#fff" stroke-width="2.5"/>'
                + '<path d="M64.5 70.3l3.8 3.8 7-7.6" stroke="#fff" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'),
    'box': ('Inventory', sh(48, 87, 30, 4.5) + '<polygon points="48,16 82,30 48,44 14,30" fill="#EFD19A"/><polygon points="14,30 48,44 48,84 14,68" fill="#DDAE68"/>'
            + '<polygon points="48,44 82,30 82,68 48,84" fill="#C4904A"/><polygon points="27,24.6 35,21.4 69,35.4 61,38.6" fill="#F8E7BD"/>'),
    'gear': ('Settings', sh() + ''.join(f'<rect x="42" y="14" width="12" height="18" rx="3.5" fill="#9AABC0" transform="rotate({i * 45} 48 48)"/>' for i in range(8))
             + '<circle cx="48" cy="48" r="23" fill="url(#a3-steel)"/><circle cx="48" cy="48" r="9.5" fill="#F4F7FA"/>'),
    'scan': ('Scan a document', sh() + '<rect x="28" y="22" width="40" height="54" rx="6" fill="url(#a3-silver)" stroke="#D5DDE8"/>'
             + '<path d="M36 38H60M36 48H60M36 58H50" stroke="#B9C4D2" stroke-width="3.4" stroke-linecap="round"/>'
             + '<path d="M14 30V20A6 6 0 0 1 20 14H30M66 14H76A6 6 0 0 1 82 20V30M82 66V76A6 6 0 0 1 76 82H66M30 82H20A6 6 0 0 1 14 76V66" '
               'stroke="#2E7D32" stroke-width="5.5" stroke-linecap="round" fill="none"/>'),
})

USE.update({
    'tasks': 'My Day tab', 'people': 'Leads tab', 'grid': 'More tab', 'missed': 'Missed call', 'search': 'Search, no results',
    'filter': 'Filters', 'plus': 'Add', 'user': 'Profile, a person', 'bolt': 'DISCOM, electricity', 'chart': 'Reports', 'target': 'Targets',
    'pencil': 'Log, edit', 'swap': 'Give to', 'globe': 'Website, language', 'help': 'Help', 'logout': 'Log out',
    'download': 'Export, download', 'image': 'A photo', 'offline': 'No network', 'error': 'Something went wrong', 'archive': 'Lost',
    'update': 'An update is ready', 'checkin': 'Attendance check-in', 'box': 'Inventory', 'gear': 'Settings', 'scan': 'Scan a document',
})

HIDDEN_DEFS = f'<svg width="0" height="0" style="position: absolute" aria-hidden="true"><defs>{DEFS}</defs></svg>'


def ic(name, size=72, extra=''):
    label, body = ICONS[name]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="{size}" height="{size}" role="img" aria-label="{label}" '
            f'style="flex: none; {extra}">{body}</svg>')


def file_svg(name):
    label, body = ICONS[name]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="96" height="96" role="img" aria-label="{label}">'
            f'<defs>{DEFS}</defs>{body}</svg>\n')


# The app icon since 29 Nov 2026 (requests R66 to R68, note 92): a bold white letter A shaped like a roof, on a
# green tile, with no sun. The 1024 px tile is the part a launcher shows; an adaptive icon's 108 dp canvas shows
# only its middle 72 dp, so the foreground and the monochrome layer draw the same A at two thirds, centred.
A_PATH = 'M300 760L512 290L724 760'
A_DEFS = ('<linearGradient id="ai-tile" x1="{x0}" y1="{x0}" x2="{x1}" y2="{x1}" gradientUnits="userSpaceOnUse">'
          '<stop offset="0" stop-color="#4CAF50"/><stop offset="1" stop-color="#1B5E20"/></linearGradient>'
          '<radialGradient id="ai-hi" cx="{hx}" cy="{hy}" r="{hr}" gradientUnits="userSpaceOnUse">'
          '<stop offset="0" stop-color="#fff" stop-opacity="0.28"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
          '<filter id="ai-blur" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>')


def a_defs(x0=0, x1=1024):
    w = x1 - x0
    return A_DEFS.format(x0=x0, x1=x1, hx=x0 + 0.25 * w, hy=x0 + 0.15 * w, hr=0.75 * w)


def a_glyph(color='#fff', shadow=True):
    s = '<ellipse cx="512" cy="800" rx="260" ry="20" fill="#000" opacity="0.25" filter="url(#ai-blur)"/>' if shadow else ''
    return s + f'<path d="{A_PATH}" stroke="{color}" stroke-width="120" stroke-linecap="round" stroke-linejoin="round" fill="none"/>'


def svg1024(body, size=1024, defs='', label='Arka app icon: a white letter A shaped like a roof, on green', style=''):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="{size}" height="{size}" role="img" '
            f'aria-label="{label}" style="flex: none; display: block{style}"><defs>{defs}</defs>{body}</svg>')


def app_icon(size=1024, inline=False, radius=230, plate=True):
    """The whole icon on its tile: the legacy launcher icon, the Windows icon and the boards."""
    tile = (f'<clipPath id="ai-clip"><rect width="1024" height="1024" rx="{radius}"/></clipPath>'
            if radius else '')
    clip = ' clip-path="url(#ai-clip)"' if radius else ''
    body = (f'<g{clip}><rect width="1024" height="1024" fill="url(#ai-tile)"/><rect width="1024" height="1024" fill="url(#ai-hi)"/></g>'
            if plate else '') + a_glyph()
    return svg1024(body, size, a_defs() + tile)


THIRDS = 'translate(512 512) scale(0.6667) translate(-512 -512)'


def app_icon_foreground():
    return svg1024(f'<g transform="{THIRDS}">{a_glyph()}</g>', defs=a_defs(), label='Arka app icon, the foreground')


def app_icon_background():
    # the gradient runs across the part a launcher shows, the middle two thirds of the canvas
    return svg1024('<rect width="1024" height="1024" fill="url(#ai-tile)"/><rect width="1024" height="1024" fill="url(#ai-hi)"/>',
                   defs=a_defs(171, 853), label='Arka app icon, the background')


def app_icon_monochrome():
    return svg1024(f'<g transform="{THIRDS}">{a_glyph("#000", shadow=False)}</g>', label='Arka app icon, one colour')


def silhouette(size, color='#fff', cut='#14201A'):
    """The notification mark: the letter A alone, as the status bar wants it."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 96 96" width="{size}" height="{size}" role="img" '
            f'aria-label="Notification mark" style="flex: none"><path d="M23 80L48 18L73 80" stroke="{color}" stroke-width="15" '
            f'stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>')


def write_svgs(folder):
    os.makedirs(folder, exist_ok=True)
    for name in ICONS:
        open(os.path.join(folder, name + '.svg'), 'w', encoding='utf-8').write(file_svg(name))
    for name, svg in (('app-icon', app_icon()), ('app-icon-foreground', app_icon_foreground()),
                      ('app-icon-background', app_icon_background()), ('app-icon-monochrome', app_icon_monochrome()),
                      ('notification', silhouette(96, '#fff', '#000'))):
        open(os.path.join(folder, name + '.svg'), 'w', encoding='utf-8').write(svg + '\n')


# ---------------------------------------------------------------- the boards

def tile(name):
    return f'''<div style="width: 108px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 2px">
{ic(name, 72)}
<p style="margin: 2px 0 0; font-size: 12.5px; line-height: 16px; font-weight: 600">{name}</p>
<p style="margin: 0; font-size: 11.5px; line-height: 15px; color: {QUIET}">{USE[name]}</p>
</div>'''


def moment(where, name, title, sub, badge=None):
    over = f'<span style="position: absolute; right: -6px; bottom: -2px; display: flex">{ic(badge, 44)}</span>' if badge else ''
    return f'''<div style="{CARD}; flex: 1 1 0; min-width: 0; padding: 18px 16px 20px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px">
<p style="margin: 0 0 4px; {CAPS}; color: {QUIET}">{where}</p>
<span style="position: relative; display: flex">{ic(name, 120)}{over}</span>
<p style="margin: 4px 0 0; font-size: 15px; line-height: 22px; font-weight: 600">{title}</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{sub}</p>
</div>'''


def lead_row(name, ini, icon, word, due, what, last=False):
    border = '' if last else 'border-bottom: 1px solid #EEF0EC; '
    return f'''<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {border}">
<span style="width: 40px; height: 40px; border-radius: 50%; border: 1px solid {LINE}; display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 600; flex: none">{ini}</span>
<div style="flex: 1; min-width: 0"><p style="margin: 0; display: flex; align-items: center; gap: 6px; font-size: 15px; line-height: 20px; font-weight: 600">{name}<span style="display: flex; align-items: center; gap: 2px; font-size: 12.5px; font-weight: 600; color: #48524B">{ic(icon, 20)}{word}</span></p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{what}</p></div>
<span style="font-size: 13px; line-height: 18px; font-weight: 600; white-space: nowrap">{due}</span>
</div>'''


def result(name, text, last=False):
    border = '' if last else 'border-bottom: 1px solid #EEF0EC; '
    return (f'<div style="display: flex; align-items: center; gap: 10px; padding: 10px 0; {border}">{ic(name, 30)}'
            f'<p style="margin: 0; font-size: 14px; line-height: 20px">{text}</p></div>')


def art3d(measure=False):
    h = 'min-height: 100px' if measure else 'height: 1560px'
    order = list(ICONS)
    grid = '\n'.join(tile(n) for n in order)
    moments = '\n'.join([
        moment('Home, in the morning', 'sun', 'Good morning, Aryan', '4 calls and 2 visits today'),
        moment('My Day, all done', 'house', 'All done for today', 'Tomorrow starts with 3 follow-ups', 'done'),
        moment('Won', 'trophy', 'Booked: Ritu Agrawal', '4 kW on-grid. The job is ready'),
        moment('The meeting starts', 'shield', 'Verified', 'The code matched at the site, 11:02 am'),
        moment('The wait at the door', 'door', 'Waiting at the door', '12:40 left. Call or WhatsApp'),
    ])
    rows = (lead_row('Ritu Agrawal', 'RA', 'flame', 'Hot', 'Today 11:30 am', '<b style="font-weight: 600; color: #14201A">Follow-up call</b> · 1 of 4 after the quote')
            + lead_row('Neha Rastogi', 'NR', 'sun', 'Warm', '10:30 am', '<b style="font-weight: 600; color: #14201A">Call back</b> · she asked for 10:30')
            + lead_row('Deepak Verma', 'DV', 'snow', 'Cold', 'Thu', '<b style="font-weight: 600; color: #14201A">WhatsApp, then call</b> · try 4 of 6', True))
    results = (result('done', '<b style="font-weight: 600">Loan looks fine.</b> Registry and bill in one name, under 55')
               + result('note', '<b style="font-weight: 600">Loan possible, with a note.</b> 55 or more: a co-applicant may be needed')
               + result('no', '<b style="font-weight: 600">Loan will not work.</b> No registry and no ITR', True))
    return f'''<div id="root" style="width: 1200px; {h}; box-sizing: border-box; padding: 40px; background: {GROUND}; font-family: {FONT}; color: {INK}; display: flex; flex-direction: column; gap: 20px">
{HIDDEN_DEFS}
<div style="{CARD}; padding: 20px 24px 24px">
<p style="margin: 0 0 16px; {CAPS}; color: {QUIET}">The set: {len(ICONS)} pictures in the finish of the ST Green logo</p>
<div style="display: flex; flex-wrap: wrap; gap: 20px 12px">
{grid}
</div>
</div>
<div style="display: flex; gap: 16px">
{moments}
</div>
<div style="display: flex; gap: 16px">
<div style="{CARD}; flex: 1 1 0; min-width: 0; padding: 16px 20px 6px">
<p style="margin: 0 0 2px; {CAPS}; color: {QUIET}">The rating on a lead's row</p>
{rows}
</div>
<div style="{CARD}; flex: 1 1 0; min-width: 0; padding: 16px 20px 6px">
<p style="margin: 0 0 2px; {CAPS}; color: {QUIET}">A result in words</p>
{results}
</div>
</div>
</div>'''


def app_icon_board(measure=False):
    h = 'min-height: 100px' if measure else 'height: 520px'

    def cap(t):
        return f'<p style="margin: 10px 0 0; {CAPS}; color: {QUIET}; white-space: nowrap">{t}</p>'
    big = f'<div style="border-radius: 63px; box-shadow: 0 18px 40px rgba(20, 32, 26, 0.14), 0 2px 6px rgba(20, 32, 26, 0.08); display: flex">{app_icon(280, True, 230)}</div>'
    rnd = f'<div style="width: 96px; height: 96px; border-radius: 50%; overflow: hidden; box-shadow: 0 4px 12px rgba(20, 32, 26, 0.14); display: flex">{app_icon(96, True, 0)}</div>'
    sq = f'<div style="width: 96px; height: 96px; border-radius: 28px; overflow: hidden; box-shadow: 0 4px 12px rgba(20, 32, 26, 0.14); display: flex">{app_icon(96, True, 0)}</div>'
    small = ''.join(f'<div style="border-radius: {max(3, s // 5)}px; overflow: hidden; display: flex; box-shadow: 0 1px 3px rgba(20, 32, 26, 0.18)">{app_icon(s, True, 0)}</div>' for s in (48, 32, 24, 16))
    note = f'<div style="height: 44px; padding: 0 14px; border-radius: 12px; background: {INK}; display: flex; align-items: center; gap: 10px; color: #fff; font-size: 13px">{silhouette(26, "#fff", INK)}Arka · New lead: Komal Sinha</div>'
    login = f'''<div style="{CARD}; width: 270px; box-sizing: border-box; padding: 28px 22px; display: flex; flex-direction: column; align-items: center; gap: 6px">
<div style="border-radius: 18px; overflow: hidden; display: flex; box-shadow: 0 4px 12px rgba(20, 32, 26, 0.12)">{app_icon(72, True, 0)}</div>
<p style="margin: 10px 0 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.01em">Arka</p>
<p style="margin: 0 0 14px; font-size: 13px; line-height: 18px; color: {QUIET}">ST Green Energy</p>
<span style="width: 100%; height: 44px; border: 1px solid {LINE}; border-radius: 12px; box-sizing: border-box; display: flex; align-items: center; padding: 0 14px; font-size: 14px; color: {QUIET}">Phone number</span>
<span style="width: 100%; height: 48px; border-radius: 12px; background: {GREEN}; color: #fff; display: flex; align-items: center; justify-content: center; font-size: 15px; font-weight: 600; margin-top: 6px">Sign in</span>
</div>'''
    return f'''<div id="root" style="width: 1200px; {h}; box-sizing: border-box; padding: 48px; background: {GROUND}; font-family: {FONT}; color: {INK}; display: flex; align-items: center; gap: 44px">
{HIDDEN_DEFS}
<div style="display: flex; flex-direction: column; align-items: center">{big}{cap('The app icon')}</div>
<div style="display: flex; flex-direction: column; gap: 28px">
<div style="display: flex; align-items: flex-end; gap: 26px">
<div style="display: flex; flex-direction: column; align-items: center">{rnd}{cap('Android, round')}</div>
<div style="display: flex; flex-direction: column; align-items: center">{sq}{cap('Android, square')}</div>
<div style="display: flex; flex-direction: column; align-items: flex-start"><div style="display: flex; align-items: flex-end; gap: 12px">{small}</div>{cap('Windows: 48, 32, 24, 16')}</div>
</div>
<div style="display: flex; flex-direction: column; align-items: flex-start">{note}{cap('A notification')}</div>
</div>
<div style="display: flex; flex-direction: column; align-items: center; margin-left: auto">{login}{cap('Sign in')}</div>
</div>'''


BOARDS = [
    ('AppIcon', 'The app icon', 1200, 520, app_icon_board, True),
    ('Art3D', 'The pictures: the full set', 1200, 1560, art3d, True),
]

if __name__ == '__main__':
    write_svgs(sys.argv[1] if len(sys.argv) > 1 else 'art3d')
    print('wrote', len(ICONS) + 3, 'files')
