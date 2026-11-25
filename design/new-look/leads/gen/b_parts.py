# Shared pieces for the Step 1 boards (Part A, request R37): the Progress card, the visit steps, the visit bar,
# the location line and the sheets. The rules behind them are in docs/leads-visits-quotes.md.
from b_art3d import ic
from b_screens3d import p_line, rating, ring4  # noqa: F401  (ring4 and rating are used by the boards that import this)
from lib import (AMB_T, CAPS, CARD, ELL, GREEN, GROUND, HAIR, INK, LINE, MID, NUM, OK, OK_T, QUIET, RED_T, TINT, WHITE, btn, icon)

GREY_T = '#7C877F'
DASHED = ('<span aria-hidden="true" style="width: 20px; height: 20px; border-radius: 50%; border: 2px dashed #9AA39C; '
          'box-sizing: border-box"></span>')


def tagx(text, kind='gray'):
    st = {'gray': f'background: {HAIR}; color: {MID}', 'amber': f'background: #FBF0DC; color: {AMB_T}',
          'green': f'background: {TINT}; color: {OK_T}', 'red': f'background: #FDECEA; color: {RED_T}'}[kind]
    return (f'<span style="flex: none; font-size: 12px; line-height: 16px; font-weight: 600; padding: 3px 8px; border-radius: 999px; '
            f'white-space: nowrap; {st}">{text}</span>')


def p_mark(state):
    """The mark at the start of a Progress line."""
    if state == 'done':
        return ic('done', 26)
    if state == 'booked':
        return f'<span style="display: flex">{icon("calendar", 22)}</span>'
    if state == 'way':
        return ic('navigate', 26)
    if state == 'note':
        return ic('note', 26)
    return DASHED


def progress_card(lines, margin='14px 20px 0', foot=''):
    """The Progress card (solution, section 3): one line per fact, each with its own state, date and person.
    lines: (state, name, text, right) with state done, booked, way, note or open."""
    rows = ''.join(p_line(p_mark(st), name, text, right, i == len(lines) - 1) for i, (st, name, text, right) in enumerate(lines))
    return (f'<section aria-label="Progress" style="margin: {margin}; {CARD}; padding: 14px 16px 2px; flex: none">\n'
            f'<p style="margin: 0; {CAPS}; color: {QUIET}">Progress</p>\n{rows}\n{foot}</section>')


def to_win_row(done, total, nxt):
    return (f'<a href="#" style="min-height: 56px; margin: 0 -16px; padding: 0 16px; border-top: 1px solid {HAIR}; display: flex; align-items: center; '
            f'justify-content: space-between; gap: 12px; text-decoration: none; color: inherit">'
            f'<span style="display: flex; flex-direction: column; gap: 2px; min-width: 0"><span style="font-size: 14px; line-height: 20px; font-weight: 600">'
            f'To win: {done} of {total} done</span><span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{nxt}</span></span>'
            f'{icon("next", 18, 2, QUIET)}</a>')


def why_card(word, reasons, risk=None, margin='14px 20px 0'):
    items = ''.join(f'<li style="display: flex; align-items: center; gap: 8px; font-size: 14px; line-height: 20px"><span style="color: {OK}; '
                    f'display: flex">{icon("check", 16, 2.4)}</span>{r}</li>' for r in reasons)
    r = (f'<p style="margin: 10px 0 0; padding-top: 10px; border-top: 1px solid {HAIR}; display: flex; align-items: center; gap: 8px; '
         f'font-size: 14px; line-height: 20px">{ic("note", 22)}<span><b style="font-weight: 600">Risk:</b> {risk}</span></p>') if risk else ''
    return (f'<section aria-label="Why {word}" style="margin: {margin}; {CARD}; padding: 14px 16px; flex: none">'
            f'<p style="margin: 0 0 8px; {CAPS}; color: {QUIET}">Why {word}</p>'
            f'<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px">{items}</ul>{r}</section>')


def steps_line(items):
    """The visit's steps in one line: done ones with a tick, the current one outlined, the rest grey."""
    out = []
    for label, st in items:
        if st == 'done':
            out.append(f'<span style="display: inline-flex; align-items: center; gap: 3px; font-size: 12px; line-height: 16px; font-weight: 600; '
                       f'color: {OK_T}; white-space: nowrap">{icon("check", 13, 2.6)}{label}</span>')
        elif st == 'cur':
            out.append(f'<span style="font-size: 12px; line-height: 16px; font-weight: 600; padding: 3px 8px; border-radius: 999px; '
                       f'border: 1px solid {INK}; color: {INK}; white-space: nowrap">{label}</span>')
        else:
            out.append(f'<span style="font-size: 12px; line-height: 16px; font-weight: 500; color: {GREY_T}; white-space: nowrap">{label}</span>')
    sep = '<span aria-hidden="true" style="width: 8px; height: 1px; background: #C9D0C9; flex: none"></span>'
    # each separator travels with the step after it, so a wrapped line never ends on a dash
    units = [out[0]] + [f'<span style="display: inline-flex; align-items: center; gap: 6px">{sep}{u}</span>' for u in out[1:]]
    return ('<div role="list" aria-label="Visit steps" style="display: flex; flex-wrap: wrap; align-items: center; gap: 4px 6px">'
            + ''.join(units) + '</div>')


STEPS = ['Confirmed', 'On the way', 'Reached', 'Meeting']


def steps_at(n, first='Confirmed'):
    """Steps with the first n done and step n current; step 0 reads To confirm until the call is made."""
    labels = [first if n > 0 else 'To confirm'] + STEPS[1:]
    return [(lb, 'done' if i < n else ('cur' if i == n else 'todo')) for i, lb in enumerate(labels)]


def visit_bar(title, sub, button, pic='navigate'):
    """The visit bar (section 11, A): above the tab bar on every screen from Start the trip to the end of the meeting.
    The title is the customer, the line under it the step; the button is the next step."""
    return (f'<div role="status" aria-label="Visit in progress" style="flex: none; padding: 10px 12px 10px 14px; background: {TINT}; '
            f'border-top: 1px solid #CFE3D5; display: flex; align-items: center; gap: 10px">{ic(pic, 32)}'
            f'<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{title}</p>'
            f'<p style="margin: 0; font-size: 12.5px; line-height: 18px; color: {MID}; {ELL}; {NUM}">{sub}</p></div>'
            f'{btn(button, "primary", 40)}</div>')


def visit_row(time, tcolor, title, sub, steps, button=None, glyph='navigate'):
    """One visit, one row (section 11, B): the call before the visit and the visit move through their steps in one row."""
    b = f'{btn(button, "primary", 44, glyph, "; width: 100%; margin-top: 4px")}' if button else ''
    return f'''<div style="padding: 12px 14px; display: flex; gap: 12px">
<span style="flex: none; width: 58px; font-size: 13px; line-height: 20px; font-weight: 600; color: {tcolor}; {NUM}">{time}</span>
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 8px">
<a href="#" style="text-decoration: none; color: inherit; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{title}</span><span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">{sub}</span></a>
{steps_line(steps)}
{b}
</div></div>'''


def location_line(state, margin='4px 0 0'):
    """The Location line under the Address (section 16)."""
    if state == 'empty':
        return f'''<div style="margin: {margin}; padding-top: 12px; border-top: 1px solid {HAIR}; display: flex; gap: 12px">
{icon('pin', 22)}
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">Location</span>
<span style="font-size: 14px; line-height: 20px; color: {GREY_T}">No location yet</span>
<div style="display: flex; flex-wrap: wrap; gap: 8px; margin-top: 8px">{btn('Paste location', 'green-outline', 40)}{btn('Ask on WhatsApp', 'outline', 40)}</div>
<a href="#" style="margin-top: 6px; font-size: 12.5px; line-height: 18px; color: {GREEN}; text-decoration: none; font-weight: 600">How to copy a location from WhatsApp</a>
</div></div>'''
    return f'''<div style="margin: {margin}; padding-top: 12px; border-top: 1px solid {HAIR}; display: flex; gap: 12px">
{icon('pin', 22)}
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">Location</span>
<span style="font-size: 14px; line-height: 20px; font-weight: 600">Near Sikandra · 11 km from the office</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">From the customer, by Anjali, 29 Oct</span>
<span style="margin-top: 4px">{tagx('Confirmed at the site, 31 Oct', 'green')}</span>
<div style="margin-top: 10px">{btn('Open in Maps', 'primary', 44, 'navigate', '; width: 100%')}</div>
<div style="display: flex; gap: 16px; margin-top: 6px"><a href="#" style="font-size: 14px; line-height: 32px; font-weight: 600; color: {GREEN}; text-decoration: none">Copy</a><a href="#" style="font-size: 14px; line-height: 32px; font-weight: 600; color: {GREEN}; text-decoration: none">Change</a></div>
</div></div>'''


def opt(text, on=False, h=44, fs=13, dim=False):
    """A one-tap choice tile. A chosen one is the green tint with a green border."""
    if dim:
        st = f'border: 1px dashed #D5DAD3; background: {GROUND}; color: #9AA39C; font-weight: 500'
    elif on:
        st = f'border: 1.5px solid {GREEN}; background: {TINT}; color: {OK_T}; font-weight: 600'
    else:
        st = f'border: 1px solid #D5DAD3; background: {WHITE}; color: {INK}; font-weight: 500'
    return (f'<button aria-pressed="{"true" if on else "false"}" style="min-height: {h}px; padding: 4px 8px; border-radius: 12px; font-family: inherit; '
            f'font-size: {fs}px; line-height: 18px; box-sizing: border-box; {st}">{text}</button>')


def opts(items, cols=None, on=(), h=44, fs=13, gap=8, dim=()):
    n = cols or len(items)
    cells = ''.join(opt(t, t in on, h, fs, t in dim) for t in items)
    return f'<div style="display: grid; grid-template-columns: repeat({n}, minmax(0, 1fr)); gap: {gap}px">{cells}</div>'


def field_label(text, hint=''):
    h = f'<span style="font-weight: 500; text-transform: none; letter-spacing: 0; color: {QUIET}"> · {hint}</span>' if hint else ''
    return f'<span style="{CAPS}; color: {MID}">{text}{h}</span>'


def money_field(value, hint=''):
    h = f'<span style="font-size: 13px; line-height: 18px; color: {QUIET}">{hint}</span>' if hint else ''
    return (f'<div style="display: flex; align-items: center; gap: 10px"><label style="flex: 1; height: 48px; padding: 0 14px; border: 1px solid #D5DAD3; '
            f'border-radius: 12px; background: {WHITE}; display: flex; align-items: center; gap: 6px; box-sizing: border-box">'
            f'<span style="font-size: 16px; color: {QUIET}">₹</span><input value="{value}" aria-label="Amount" style="border: 0; outline: 0; '
            f'background: transparent; font-family: inherit; font-size: 17px; font-weight: 600; color: {INK}; width: 100%; padding: 0; {NUM}"></label>{h}</div>')


def sheet(title, sub, inner, gap=16):
    """A bottom sheet over a dimmed screen. Put it last in a phone(...) with position: relative."""
    s = f'<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{sub}</p>' if sub else ''
    return f'''<div aria-hidden="true" style="position: absolute; left: 0; top: 0; right: 0; bottom: 0; background: rgba(20, 32, 26, 0.5)"></div>
<section role="dialog" aria-label="{title}" style="position: absolute; left: 0; right: 0; bottom: 0; background: {WHITE}; border-radius: 20px 20px 0 0; padding: 8px 20px 20px; display: flex; flex-direction: column; gap: {gap}px">
<span aria-hidden="true" style="width: 36px; height: 4px; border-radius: 2px; background: #CBD1CB; align-self: center"></span>
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em">{title}</h1>
{s}
</div>
{inner}
</section>'''


def block(label, inner, gap=8):
    return f'<div style="display: flex; flex-direction: column; gap: {gap}px">{label}{inner}</div>'
