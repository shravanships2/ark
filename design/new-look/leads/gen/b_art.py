# The small drawings (solution, section 14): one style, used only at empty lists and at moments.
# Run this file to write the SVG files:  python3 b_art.py <folder>
import math
import os
import sys

from lib import AMB, CAPS, CARD, FONT, GREEN, GROUND, INK, OK, OK_T, QUIET, RED, TINT, WHITE

SOFT = '#B8C0B9'  # light lines inside a drawing


def svg(label, body, size=120):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="{size}" height="{size}" fill="none" '
            f'stroke="{INK}" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" role="img" aria-label="{label}">\n'
            f'<circle cx="60" cy="62" r="44" fill="{TINT}" stroke="none"/>\n{body}\n</svg>')


def sun(cx, cy, r=7):
    rays = []
    for i in range(8):
        a = math.radians(i * 45)
        x1, y1 = cx + (r + 4) * math.cos(a), cy + (r + 4) * math.sin(a)
        x2, y2 = cx + (r + 7.5) * math.cos(a), cy + (r + 7.5) * math.sin(a)
        rays.append(f'M{x1:.1f} {y1:.1f}L{x2:.1f} {y2:.1f}')
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{WHITE}" stroke="{GREEN}"/>\n'
            f'<path d="{"".join(rays)}" stroke="{GREEN}"/>')


def sparkle(x, y, s):
    k = s * 0.28
    return (f'<path d="M{x} {y - s}C{x} {y - k} {x + k} {y} {x + s} {y}C{x + k} {y} {x} {y + k} {x} {y + s}'
            f'C{x} {y + k} {x - k} {y} {x - s} {y}C{x - k} {y} {x} {y - k} {x} {y - s}Z" fill="{GREEN}" stroke="none"/>')


def check_badge(cx, cy, r=11):
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{GREEN}" stroke="{WHITE}"/>\n'
            f'<path d="M{cx - 4.6} {cy + 0.3}l3.2 3.2 6-6.6" stroke="{WHITE}"/>')


def house():
    # A flat roof, as in Agra, with a panel on its stand.
    return (f'<path d="M24 94H96"/>\n'
            f'<rect x="38" y="58" width="44" height="36" rx="2" fill="{WHITE}"/>\n'
            f'<path d="M34 58H86"/>\n'
            f'<rect x="55" y="74" width="11" height="20" rx="1" fill="{TINT}"/>\n'
            f'<rect x="43" y="66" width="8" height="8" rx="1"/>\n<rect x="70" y="66" width="8" height="8" rx="1"/>\n'
            f'<path d="M72 46.5V58"/>\n'
            f'<path d="M42 50L78 36V44L42 58Z" fill="{WHITE}"/>\n'
            f'<path d="M54 45.3V53.3M66 40.7V48.7"/>')


ART = {
    'all-done': ('The day is done: a house with a solar panel, the sun and a tick',
                 house() + '\n' + sun(92, 30) + '\n' + check_badge(92, 86)),
    'empty-list': ('Nothing here: an empty list under the sun',
                   f'<rect x="36" y="34" width="44" height="58" rx="6" fill="{WHITE}"/>\n'
                   f'<rect x="48" y="28" width="20" height="11" rx="4" fill="{WHITE}"/>\n'
                   f'<path d="M44 54H72M44 64H72M44 74H60" stroke="{SOFT}"/>\n' + sun(90, 36, 6)),
    'won': ('Won: the house with its panel, the sun and sparkles',
            house() + '\n' + sun(92, 30) + '\n' + sparkle(26, 44, 6) + '\n' + sparkle(100, 62, 4.5) + '\n'
            + sparkle(34, 28, 3.5) + '\n'
            + f'<path d="M86 93l-2.5 9 5.5-3M98 93l2.5 9-5.5-3" stroke="{GREEN}"/>\n'
            + f'<circle cx="92" cy="86" r="10" fill="{GREEN}" stroke="{WHITE}"/>\n' + sparkle(92, 86, 5).replace(GREEN, WHITE)),
    'verified': ('Verified: a phone showing a code, with a tick',
                 f'<rect x="42" y="26" width="36" height="66" rx="7" fill="{WHITE}"/>\n<path d="M56 33H64"/>\n'
                 f'<rect x="48" y="44" width="24" height="14" rx="5" stroke="{GREEN}"/>\n'
                 + ''.join(f'<circle cx="{x}" cy="51" r="1.6" fill="{GREEN}" stroke="none"/>' for x in (53.5, 58, 62.5, 67))
                 + f'\n<path d="M50 68H70M50 76H62" stroke="{SOFT}"/>\n' + check_badge(82, 84)),
    'wait-at-door': ('Waiting at the door: a closed door and a clock',
                     f'<path d="M24 94H96"/>\n<rect x="38" y="30" width="34" height="64" rx="2" fill="{WHITE}"/>\n'
                     f'<rect x="44" y="38" width="19" height="20" rx="1.5"/>\n<rect x="44" y="64" width="19" height="22" rx="1.5"/>\n'
                     f'<circle cx="67.5" cy="61" r="1.7" fill="{INK}" stroke="none"/>\n'
                     f'<circle cx="88" cy="42" r="13" fill="{WHITE}" stroke="{GREEN}"/>\n'
                     f'<path d="M88 34V42L93 45" stroke="{GREEN}"/>'),
}


def mark(kind, size=24):
    fill = {'ok': OK, 'note': AMB, 'no': RED}[kind]
    inner = {'ok': 'M7.4 12.3l3.1 3.1 6.1-6.6', 'note': 'M12 6.8v6.4M12 16.9v.2', 'no': 'M8.6 8.6l6.8 6.8M15.4 8.6l-6.8 6.8'}[kind]
    label = {'ok': 'Fine', 'note': 'With a note', 'no': 'Will not work'}[kind]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="{size}" height="{size}" fill="none" role="img" '
            f'aria-label="{label}" style="flex: none"><circle cx="12" cy="12" r="11" fill="{fill}"/>'
            f'<path d="{inner}" stroke="{WHITE}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>')


def write_svgs(folder):
    os.makedirs(folder, exist_ok=True)
    for name, (label, body) in ART.items():
        open(os.path.join(folder, name + '.svg'), 'w', encoding='utf-8').write(svg(label, body) + '\n')
    for kind in ('ok', 'note', 'no'):
        open(os.path.join(folder, 'mark-' + kind + '.svg'), 'w', encoding='utf-8').write(mark(kind).replace(' style="flex: none"', '') + '\n')


def art_card(where, name, title, sub):
    label, body = ART[name]
    return f'''<div style="{CARD}; flex: 1 1 0; min-width: 0; padding: 18px 16px 20px; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px">
<p style="margin: 0 0 6px; {CAPS}; color: {QUIET}">{where}</p>
{svg(label, body)}
<p style="margin: 6px 0 0; font-size: 15px; line-height: 22px; font-weight: 600">{title}</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{sub}</p>
</div>'''


def result_row(kind, text, last=False):
    border = '' if last else f'border-bottom: 1px solid #EEF0EC; '
    return (f'<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {border}">{mark(kind)}'
            f'<p style="margin: 0; font-size: 14px; line-height: 20px">{text}</p></div>')


def art_sheet(measure=False):
    h = 'min-height: 560px' if measure else 'height: 560px'
    row1 = '\n'.join([
        art_card('My Day, all done', 'all-done', 'All done for today', 'Tomorrow starts with 3 follow-ups'),
        art_card('An empty list', 'empty-list', 'No calls due right now', 'A new lead shows here the moment it comes in'),
        art_card('Won', 'won', 'Booked: Ritu Agrawal', '4 kW on-grid. The job is ready'),
        art_card('The meeting starts', 'verified', 'Verified', 'The code matched at the site, 11:02 am'),
        art_card('The wait at the door', 'wait-at-door', 'Waiting at the door', '12:40 left. Call or WhatsApp'),
    ])
    results = (result_row('ok', '<b style="font-weight: 600">Loan looks fine.</b> Registry and bill in one name, under 55')
               + result_row('note', '<b style="font-weight: 600">Loan possible, with a note.</b> 55 or more: a co-applicant may be needed')
               + result_row('no', '<b style="font-weight: 600">Loan will not work.</b> No registry and no ITR. Offer own funds or a co-applicant', True))
    line = f'''<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 12px 0; border-bottom: 1px solid #EEF0EC">
<div><p style="margin: 0; font-size: 14px; line-height: 20px; font-weight: 600">Site visit</p><p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Done 31 Oct, 42 min</p></div>
<span style="display: flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; font-weight: 600; color: {OK_T}">{mark('ok', 18)}Verified</span>
</div>
<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 12px 0">
<div><p style="margin: 0; font-size: 14px; line-height: 20px; font-weight: 600">Site visit</p><p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Done 2 Nov, 25 min</p></div>
<span style="display: flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; font-weight: 600; color: #8A5300">{mark('note', 18)}Not verified</span>
</div>'''
    return f'''<div id="root" style="width: 1200px; {h}; box-sizing: border-box; padding: 40px; background: {GROUND}; font-family: {FONT}; color: {INK}; display: flex; flex-direction: column; gap: 20px">
<div style="display: flex; gap: 16px">
{row1}
</div>
<div style="display: flex; gap: 16px">
<div style="{CARD}; flex: 3 1 0; min-width: 0; padding: 16px 20px 6px">
<p style="margin: 0 0 2px; {CAPS}; color: {QUIET}">The loan pre-check, its result</p>
{results}
</div>
<div style="{CARD}; flex: 2 1 0; min-width: 0; padding: 16px 20px 6px">
<p style="margin: 0 0 2px; {CAPS}; color: {QUIET}">The marks in a row</p>
{line}
</div>
</div>
</div>'''


BOARDS = [
    ('Art', 'The small drawings and marks', 1200, 560, art_sheet, True),
]

if __name__ == '__main__':
    write_svgs(sys.argv[1] if len(sys.argv) > 1 else 'art')
    print('wrote', len(ART) + 3, 'files')
