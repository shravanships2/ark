# Shared pieces for the Arka new-look boards (the look approved on 23 Nov 2026).
# Every board is built from these, so the same piece is drawn the same way everywhere.

INK = '#14201A'
MID = '#48524B'
QUIET = '#5E6A62'
LINE = '#E2E5DF'
HAIR = '#EEF0EC'
GROUND = '#F4F5F2'
WHITE = '#FFFFFF'
GREEN = '#1F6B3A'
TINT = '#E7F3EA'
OK = '#2E8B4E'
OK_T = '#1B6B38'
RED = '#D93025'
RED_T = '#B42318'
AMB = '#C77700'
AMB_T = '#8A5300'
BLU = '#2F6FDE'
BLU_T = '#1E4FA8'
SLA = '#6F7B74'
SLA_T = '#48524B'
TRACK = '#E4E7E2'
FONT = 'Inter, system-ui, sans-serif'

CAPS = 'font-size: 12px; line-height: 16px; font-weight: 600; letter-spacing: 0.04em; text-transform: uppercase'
CARD = f'background: {WHITE}; border: 1px solid {LINE}; border-radius: 16px'
ELL = 'white-space: nowrap; overflow: hidden; text-overflow: ellipsis'
NUM = 'font-variant-numeric: tabular-nums'

ICONS = {
    'home': '<path d="M3 11l9-7 9 7v9a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z"></path>',
    'myday': '<path d="M4 6l1.5 1.5L8 5M4 12l1.5 1.5L8 11M4 18l1.5 1.5L8 17M12 6h8M12 12h8M12 18h8"></path>',
    'leads': '<circle cx="9.5" cy="8" r="3.5"></circle><path d="M3 20v-1a4 4 0 0 1 4-4h5a4 4 0 0 1 4 4v1M16 4.6a3.5 3.5 0 0 1 0 6.8M21 20v-1a4 4 0 0 0-3-3.8"></path>',
    'jobs': '<circle cx="12" cy="12" r="4"></circle><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"></path>',
    'more': '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z"></path>',
    'phone': '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"></path>',
    'phoneoff': '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"></path><path d="M15 4l5 5M20 4l-5 5"></path>',
    'chat': '<path d="M20 12a8 8 0 0 1-11.6 7.1L4 20l1-4.2A8 8 0 1 1 20 12z"></path>',
    'pin': '<path d="M12 21s7-6.2 7-11a7 7 0 1 0-14 0c0 4.8 7 11 7 11z"></path><circle cx="12" cy="10" r="2.5"></circle>',
    'doc': '<path d="M7 3h7l5 5v13H7zM14 3v5h5M10 13h6M10 17h4"></path>',
    'search': '<circle cx="11" cy="11" r="7"></circle><path d="M20 20l-3.5-3.5"></path>',
    'filter': '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"></path><circle cx="15" cy="7" r="2"></circle><circle cx="9" cy="17" r="2"></circle>',
    'plus': '<path d="M12 5v14M5 12h14"></path>',
    'back': '<path d="M15 6l-6 6 6 6"></path>',
    'next': '<path d="M9 6l6 6-6 6"></path>',
    'down': '<path d="M6 9l6 6 6-6"></path>',
    'check': '<path d="M5 12.5l4.5 4.5L19 7.5"></path>',
    'clock': '<circle cx="12" cy="12" r="9"></circle><path d="M12 7v5l3 2"></path>',
    'alert': '<path d="M12 4l9 16H3zM12 10v4M12 17.2v.3"></path>',
    'calendar': '<path d="M5 6h14v14H5zM5 10h14M9 3v4M15 3v4"></path>',
    'user': '<circle cx="12" cy="8" r="4"></circle><path d="M4 21a8 8 0 0 1 16 0"></path>',
    'rupee': '<path d="M7 5h10M7 9h10M7 5c5 0 6 2 6 4s-1 4-6 4l7 7"></path>',
    'bank': '<path d="M4 20h16M6 10v7M10 10v7M14 10v7M18 10v7M3 10l9-6 9 6z"></path>',
    'bolt': '<path d="M13 3L5 13h6l-1 8 8-10h-6z"></path>',
    'scan': '<path d="M4 8V5a1 1 0 0 1 1-1h3M16 4h3a1 1 0 0 1 1 1v3M20 16v3a1 1 0 0 1-1 1h-3M8 20H5a1 1 0 0 1-1-1v-3M8 12h8"></path>',
    'trend': '<path d="M4 18l5-6 4 3 7-9"></path>',
    'target': '<circle cx="12" cy="12" r="3"></circle><circle cx="12" cy="12" r="8"></circle>',
    'okcircle': '<circle cx="12" cy="12" r="9"></circle><path d="M8 12.5l2.7 2.7L16 9.5"></path>',
    'pencil': '<path d="M4 20h4L19 9l-4-4L4 16zM13.5 6.5l4 4"></path>',
    'swap': '<path d="M7 8h11l-3-3M17 16H6l3 3"></path>',
    'camera': '<path d="M4 8h3l2-3h6l2 3h3v11H4z"></path><circle cx="12" cy="13" r="3.5"></circle>',
    'house': '<path d="M4 11l8-6 8 6v8a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1z"></path><path d="M10 20v-5h4v5"></path>',
    'globe': '<circle cx="12" cy="12" r="9"></circle><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"></path>',
    'help': '<path d="M5 13v-1a7 7 0 0 1 14 0v1"></path><path d="M5 13h3v5H6a1 1 0 0 1-1-1zM19 13h-3v5h2a1 1 0 0 0 1-1zM18 18v1a2 2 0 0 1-2 2h-3"></path>',
    'bell': '<path d="M6 16v-5a6 6 0 0 1 12 0v5l2 2H4zM10 21a2 2 0 0 0 4 0"></path>',
    'logout': '<path d="M10 4H5v16h5M14 8l4 4-4 4M18 12H9"></path>',
    'download': '<path d="M12 4v11M7 11l5 5 5-5M5 20h14"></path>',
    'close': '<path d="M6 6l12 12M18 6L6 18"></path>',
    'navigate': '<path d="M12 3l7 18-7-4-7 4z"></path>',
    'image': '<path d="M4 5h16v14H4z"></path><circle cx="9" cy="10" r="1.6"></circle><path d="M4 17l5-4 4 3 3-2 4 3"></path>',
}


# Since 25 Nov (R34) every icon is a picture from the new set (b_art3d). Only arrows, ticks inside text and the
# glyph on a filled button stay as plain lines.
THEME3D = {'home': 'house', 'myday': 'tasks', 'leads': 'people', 'jobs': 'roof', 'more': 'grid', 'phone': 'phone', 'phoneoff': 'missed',
           'chat': 'chat', 'pin': 'pin', 'doc': 'quote', 'search': 'search', 'filter': 'filter', 'plus': 'plus', 'clock': 'clock',
           'alert': 'note', 'calendar': 'calendar', 'user': 'user', 'rupee': 'coin', 'bank': 'bank', 'bolt': 'bolt', 'scan': 'scan',
           'trend': 'chart', 'target': 'target', 'okcircle': 'done', 'pencil': 'pencil', 'swap': 'swap', 'camera': 'camera',
           'house': 'house', 'navigate': 'navigate', 'globe': 'globe', 'help': 'help', 'bell': 'bell', 'logout': 'logout', 'download': 'download', 'image': 'image'}
LINE_ONLY = set()


def defs3d():
    from b_art3d import HIDDEN_DEFS
    return HIDDEN_DEFS


def icon(name, size=20, sw=1.8, color='currentColor', extra='', flat=False):
    if not flat and name in THEME3D:
        from b_art3d import ic
        return ic(THEME3D[name], round(size * 1.35), extra.lstrip('; '))
    if not flat:
        LINE_ONLY.add(name)
    return (f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" aria-hidden="true" style="fill: none; '
            f'stroke: {color}; stroke-width: {sw}; stroke-linecap: round; stroke-linejoin: round; flex: none{extra}">'
            f'{ICONS[name]}</svg>')


def dots_icon(size=22):
    return (f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" aria-hidden="true" style="fill: currentColor; stroke: none">'
            '<circle cx="5" cy="12" r="1.8"></circle><circle cx="12" cy="12" r="1.8"></circle><circle cx="19" cy="12" r="1.8"></circle></svg>')


def score(n, size=6, gap=3):
    """Lead score, 0 to 5, as dots."""
    words = ['Cold', 'Weak', 'Unsure', 'Good', 'Strong', 'Very strong'][n]
    d = ''.join(f'<span style="width: {size}px; height: {size}px; border-radius: 50%; background: {OK if i < n else "#CBD1CB"}"></span>'
                for i in range(5))
    return f'<span role="img" aria-label="Lead score {n} of 5, {words}" style="display: flex; gap: {gap}px; flex: none">{d}</span>'


RING = {  # outer: (inner, initials size)
    40: (31, 12), 44: (34, 13), 56: (44, 16), 64: (50, 19), 72: (58, 22),
}


def lead_ring(size, stage, tone, initials, bg=WHITE, label=None):
    """The lead's picture: six segments, one per lead stage, around the customer's initials."""
    inner, fs = RING[size]
    a, b = (stage - 1) * 60, stage * 60
    grad = (f'repeating-conic-gradient(from -1deg, {bg} 0 2deg, transparent 2deg 60deg), '
            f'conic-gradient({OK} 0 {a}deg, {tone} {a}deg {b}deg, {TRACK} 0)')
    aria = f'role="img" aria-label="{label}"' if label else 'aria-hidden="true"'
    return (f'<div {aria} style="width: {size}px; height: {size}px; border-radius: 50%; flex: none; background: {grad}; '
            f'display: flex; align-items: center; justify-content: center">'
            f'<div style="width: {inner}px; height: {inner}px; border-radius: 50%; background: {WHITE}; display: flex; '
            f'align-items: center; justify-content: center; font-size: {fs}px; line-height: 1; font-weight: 700; '
            f'letter-spacing: 0.01em; color: {INK}">{initials}</div></div>')


def avatar(initials, size=28, solid=False):
    fs = {24: 10, 28: 11, 32: 12, 36: 12, 44: 14, 56: 18}[size]
    bg, fg = (GREEN, WHITE) if solid else ('#DDE7DF', OK_T)
    return (f'<span aria-hidden="true" style="width: {size}px; height: {size}px; border-radius: 50%; flex: none; background: {bg}; '
            f'color: {fg}; font-size: {fs}px; font-weight: 700; display: flex; align-items: center; justify-content: center">{initials}</span>')


def seg_bar(total, done, tone, h=6):
    """A stage strip: done segments green, the current one in its status colour."""
    cells = []
    for i in range(total):
        c = OK if i < done else (tone if i == done else TRACK)
        cells.append(f'<div style="flex: 1; background: {c}; border-radius: 3px"></div>')
    return f'<div aria-hidden="true" style="display: flex; gap: 4px; height: {h}px">' + ''.join(cells) + '</div>'


def segmented(items, cur, h=40, fs=13, margin='12px 20px 0'):
    """One control for switching views: the chosen one is a white tile."""
    btns = []
    for it in items:
        on = it == cur
        st = (f'background: {WHITE}; font-weight: 600; color: {INK}; box-shadow: 0 1px 2px rgba(20, 32, 26, 0.14)'
              if on else f'background: transparent; font-weight: 500; color: {MID}')
        btns.append(f'<button aria-pressed="{"true" if on else "false"}" style="height: {h}px; border: 0; border-radius: 10px; '
                    f'font-family: inherit; font-size: {fs}px; padding: 0; {st}">{it}</button>')
    return (f'<div style="margin: {margin}; padding: 2px; background: #E7EAE4; border-radius: 12px; display: grid; '
            f'grid-template-columns: repeat({len(items)}, minmax(0, 1fr)); gap: 2px; flex: none">' + ''.join(btns) + '</div>')


def chip(text, on=False, h=36):
    st = (f'border: 1px solid {INK}; background: {INK}; color: {WHITE}; font-weight: 600' if on
          else f'border: 1px solid #D5DAD3; background: {WHITE}; color: {INK}; font-weight: 500')
    return (f'<button aria-pressed="{"true" if on else "false"}" style="height: {h}px; padding: 0 12px; border-radius: {h // 2}px; '
            f'font-family: inherit; font-size: 13px; flex: none; white-space: nowrap; {st}">{text}</button>')


def pill(text, kind):
    bg, fg = {'red': ('#FDECEA', RED_T), 'amber': ('#FFF3D6', '#6B4100'), 'grey': ('#EEF0EC', SLA_T),
              'green': (TINT, OK_T), 'blue': ('#E8F0FD', BLU_T)}[kind]
    return (f'<span style="padding: 2px 8px; border-radius: 8px; background: {bg}; color: {fg}; font-size: 12.5px; '
            f'line-height: 18px; font-weight: 600; flex: none; white-space: nowrap">{text}</span>')


def group_label(text, count=None, color=MID, margin='0'):
    c = f' <span style="color: {QUIET}; font-weight: 500">{count}</span>' if count is not None else ''
    return (f'<h2 style="margin: {margin}; display: flex; align-items: center; gap: 6px; {CAPS}; color: {color}">{text}{c}</h2>')


def list_card(rows):
    """Rows in one card, split by hairlines."""
    out = []
    for i, r in enumerate(rows):
        bd = f' style="border-bottom: 1px solid {HAIR}"' if i < len(rows) - 1 else ''
        out.append(f'<li{bd}>\n{r}\n</li>')
    return (f'<ul style="list-style: none; margin: 0; padding: 0; background: {WHITE}; border: 1px solid {LINE}; '
            f'border-radius: 14px; overflow: hidden; flex: none">\n' + '\n'.join(out) + '\n</ul>')


def kv(key, value, last=False, vstyle=''):
    bd = '' if last else f'; border-bottom: 1px solid {HAIR}'
    return (f'<li style="min-height: 44px; display: flex; align-items: center; justify-content: space-between; gap: 16px{bd}">'
            f'<span style="font-size: 14px; line-height: 20px; color: {MID}; flex: none">{key}</span>'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600; text-align: right; min-width: 0; {vstyle}">{value}</span></li>')


def card_head(title, right=''):
    return (f'<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 8px">'
            f'<h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">{title}</h2>{right}</div>')


def text_link(text, href='#'):
    return f'<a href="{href}" style="font-size: 14px; line-height: 20px; font-weight: 600; text-decoration: none; color: {GREEN}">{text}</a>'


def notice(text, kind='amber', ic='alert'):
    bg, fg = {'amber': ('#FFF3D6', '#6B4100'), 'red': ('#FDECEA', RED_T), 'grey': (GROUND, MID)}[kind]
    return (f'<div style="padding: 10px 12px; border-radius: 10px; background: {bg}; color: {fg}; display: flex; gap: 10px; '
            f'align-items: flex-start">{icon(ic, 18, 2, extra="; margin-top: 1px")}'
            f'<span style="font-size: 13px; line-height: 19px">{text}</span></div>')


def btn(text, kind='primary', h=48, ic=None, extra=''):
    st = {'primary': f'border: 0; background: {GREEN}; color: {WHITE}',
          'outline': f'border: 1px solid #C9D0C9; background: {WHITE}; color: {INK}',
          'green-outline': f'border: 1px solid {GREEN}; background: {WHITE}; color: {GREEN}',
          'disabled': f'border: 0; background: #E7EAE4; color: #7C877F'}[kind]
    i = icon(ic, 18, 2, flat=kind in ('primary', 'disabled')) if ic else ''
    r = 12 if h >= 44 else 10
    fs = 15 if h >= 44 else 14
    return (f'<button style="height: {h}px; padding: 0 16px; border-radius: {r}px; font-family: inherit; font-size: {fs}px; '
            f'font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 8px; {st}{extra}">{i}{text}</button>')


def icon_btn(ic, label, size=44, kind='outline'):
    st = {'outline': f'border: 1px solid {LINE}; background: {WHITE}; color: {INK}',
          'primary': f'border: 0; background: {GREEN}; color: {WHITE}',
          'plain': f'border: 0; background: transparent; color: {INK}',
          'round': f'border: 1px solid {LINE}; background: {WHITE}; color: {GREEN}'}[kind]
    rad = '50%' if kind == 'round' else '12px'
    inner = dots_icon() if ic == 'dots' else icon(ic, 20, 2 if kind == 'primary' else 1.8, flat=kind == 'primary')
    return (f'<button aria-label="{label}" style="width: {size}px; height: {size}px; border-radius: {rad}; flex: none; display: flex; '
            f'align-items: center; justify-content: center; padding: 0; box-sizing: border-box; {st}">{inner}</button>')


def quick_actions(items, margin='12px 20px 0'):
    cells = []
    for name, ic in items:
        cells.append(
            f'<button style="border: 0; background: transparent; padding: 0; font-family: inherit; display: flex; flex-direction: column; '
            f'align-items: center; gap: 6px; color: {INK}; font-size: 12px; font-weight: 500">'
            f'<span style="width: 48px; height: 48px; border-radius: 50%; background: {WHITE}; border: 1px solid {LINE}; display: flex; '
            f'align-items: center; justify-content: center; color: {GREEN}; box-sizing: border-box">{icon(ic, 24)}</span>{name}</button>')
    return (f'<div style="margin: {margin}; display: grid; grid-template-columns: repeat({len(items)}, minmax(0, 1fr)); gap: 8px; flex: none">'
            + '\n'.join(cells) + '</div>')


def search_field(placeholder, label, h=44):
    return (f'<label style="display: flex; align-items: center; gap: 10px; height: {h}px; padding: 0 14px; background: {WHITE}; '
            f'border: 1px solid {LINE}; border-radius: 12px; box-sizing: border-box; color: {QUIET}">{icon("search", 18)}'
            f'<input type="search" placeholder="{placeholder}" aria-label="{label}" style="border: 0; outline: 0; background: transparent; '
            f'font-family: inherit; font-size: 15px; color: {INK}; flex: 1; min-width: 0; padding: 0"></label>')


# ---- the activity timeline -------------------------------------------------

def tl_item(ic, title, time, detail=None, who=None, note=None, verified=False, last=False, quiet=False, time_in_meta=False):
    """One event. On the phone the time joins the who line, so the title keeps the full width."""
    rail = '' if last else f'<span style="flex: 1; width: 1px; background: {LINE}; margin-top: 4px"></span>'
    tw, tc = ('500', MID) if quiet else ('600', INK)
    t_right = '' if time_in_meta else (f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; flex: none; {NUM}">{time}</span>')
    parts = [f'<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 12px">'
             f'<span style="font-size: 14px; line-height: 20px; font-weight: {tw}; color: {tc}">{title}</span>{t_right}</div>']
    if detail:
        parts.append(f'<span style="font-size: 13px; line-height: 19px; color: {MID}">{detail}</span>')
    if note:
        parts.append(f'<span style="margin: 6px 0 2px; padding: 8px 12px; border-radius: 10px; background: {GROUND}; font-size: 13px; '
                     f'line-height: 19px; color: {INK}">{note}</span>')
    meta = [m for m in [who, time if time_in_meta else None] if m]
    v = (f'<span style="display: inline-flex; align-items: center; gap: 4px; color: {OK_T}; font-weight: 600">'
         f'{icon("check", 13, 2.6)}In the call log</span>') if verified else ''
    if meta or v:
        txt = ' · '.join(meta)
        sep = ' · ' if (txt and v) else ''
        parts.append(f'<span style="display: flex; align-items: center; gap: 4px; font-size: 12.5px; line-height: 18px; color: {QUIET}; {NUM}">'
                     f'<span>{txt}{sep}</span>{v}</span>')
    pb = 4 if last else 18
    return (f'<li style="display: flex; gap: 12px">'
            f'<div style="flex: none; width: 28px; display: flex; flex-direction: column; align-items: center">'
            f'<span style="width: 28px; height: 28px; border-radius: 50%; border: 1px solid {LINE}; background: {WHITE}; box-sizing: border-box; '
            f'display: flex; align-items: center; justify-content: center; color: {QUIET if quiet else MID}">{icon(ic, 15, 1.9)}</span>{rail}</div>'
            f'<div style="flex: 1; min-width: 0; padding: 4px 0 {pb}px; display: flex; flex-direction: column; gap: 2px">'
            + ''.join(parts) + '</div></li>')


def tl_day(label, items, first=False):
    mt = '0' if first else '16px'
    return (f'<h3 style="margin: {mt} 0 10px; {CAPS}; color: {QUIET}">{label}</h3>'
            f'<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column">' + ''.join(items) + '</ul>')


# ---- frames ----------------------------------------------------------------

TABS = [('Home', 'home', 'Home.dc.html'), ('My Day', 'myday', 'MyDay.dc.html'), ('Leads', 'leads', 'LeadsQueue.dc.html'),
        ('Jobs', 'jobs', 'Main.dc.html'), ('More', 'more', 'More.dc.html')]


def nav(cur):
    items = []
    for name, ic, href in TABS:
        on = name == cur
        cur_attr = ' aria-current="page"' if on else ''
        items.append(f'<a href="{href}"{cur_attr} style="display: flex; flex-direction: column; align-items: center; justify-content: center; '
                     f'gap: 3px; text-decoration: none; color: {GREEN if on else QUIET}; font-size: 11px; font-weight: {600 if on else 500}">\n'
                     f'{icon(ic, 22, 2 if on else 1.8, extra="" if on else "; filter: grayscale(1); opacity: 0.72")}\n{name}</a>')
    return (f'<nav aria-label="Main" style="flex: none; height: 64px; background: {WHITE}; border-top: 1px solid {LINE}; display: grid; '
            f'grid-template-columns: repeat(5, minmax(0, 1fr))">\n' + '\n'.join(items) + '\n</nav>')


def phone(h, body, tab=None, measure=False, extra='', bar=''):
    hh = 'height: auto' if measure else f'height: {h}px'
    foot = f'\n<div style="flex: 1; min-height: 16px"></div>\n{bar}{nav(tab)}' if tab else ''
    return (f'<div id="root" style="width: 390px; {hh}; box-sizing: border-box; background: {GROUND}; color: {INK}; font-family: {FONT}; '
            f'display: flex; flex-direction: column; overflow: hidden{extra}">\n{defs3d()}\n{body}{foot}\n</div>')


def top_bar(back, back_href, title=None, right=True):
    mid = (f'<span style="font-size: 16px; line-height: 22px; font-weight: 600; {ELL}">{title}</span>' if title else '<span></span>')
    r = icon_btn('dots', 'More actions', 44, 'plain') if right else '<span style="width: 44px"></span>'
    return (f'<div style="height: 52px; padding: 0 8px 0 12px; display: grid; grid-template-columns: 1fr auto 1fr; align-items: center; flex: none">'
            f'<a href="{back_href}" style="height: 44px; padding: 0 8px 0 4px; display: flex; align-items: center; gap: 2px; text-decoration: none; '
            f'color: {GREEN}; font-size: 15px; font-weight: 600; justify-self: start">{icon("back", 22, 2)}{back}</a>{mid}'
            f'<span style="justify-self: end; display: flex">{r}</span></div>')


SIDE = [
    ('Work', [('Home', 'home'), ('Jobs', 'jobs'), ('Leads', 'leads'), ('Visits', 'calendar'), ('Quotes', 'doc'), ('Customers', 'user'),
              ('Needs attention', 'alert')]),
    ('Money', [('Money', 'rupee'), ('Bank desk', 'bank')]),
    ('Operations', [('Outside work', 'pin'), ('DISCOM desk', 'bolt'), ('Serials and dispatch', 'scan')]),
    ('Team', [('Sales team', 'trend'), ('Attendance', 'clock'), ('Last seen', 'target'), ('Roles and Settings', 'filter')]),
]


def _app_icon():
    from b_art3d import app_icon
    return app_icon(36, True, 0)


def sidebar(cur):
    out = [f'<div style="display: flex; align-items: center; gap: 10px; padding: 0 8px 12px">'
           f'<span aria-hidden="true" style="width: 36px; height: 36px; border-radius: 10px; flex: none; overflow: hidden; display: flex; '
           f'box-shadow: 0 1px 3px rgba(20, 32, 26, 0.18)">{_app_icon()}</span>'
           f'<span style="display: flex; flex-direction: column"><span style="font-size: 16px; line-height: 20px; font-weight: 700">Arka</span>'
           f'<span style="font-size: 12px; line-height: 16px; color: {QUIET}">ST Green Energy</span></span></div>',
           '<nav aria-label="Sections" style="display: flex; flex-direction: column; gap: 2px">']
    for gi, (group, items) in enumerate(SIDE):
        pt = 8 if gi == 0 else 14
        out.append(f'<span style="padding: {pt}px 10px 4px; font-size: 11px; line-height: 16px; font-weight: 600; letter-spacing: 0.05em; '
                   f'text-transform: uppercase; color: {QUIET}">{group}</span>')
        for name, ic in items:
            on = name == cur
            st = (f'background: {TINT}; color: {OK_T}; font-weight: 600' if on else f'color: {MID}; font-weight: 500')
            badge = (f'<span style="min-width: 20px; height: 20px; padding: 0 6px; box-sizing: border-box; border-radius: 10px; background: {RED_T}; '
                     f'color: {WHITE}; font-size: 12px; line-height: 20px; font-weight: 700; text-align: center">5</span>'
                     if name == 'Needs attention' else '')
            label = f'<span style="flex: 1">{name}</span>' if badge else name
            cur_attr = ' aria-current="page"' if on else ''
            out.append(f'<a href="#"{cur_attr} style="display: flex; align-items: center; gap: 10px; height: 40px; padding: 0 10px; border-radius: 8px; '
                       f'text-decoration: none; font-size: 14px; {st}">{icon(ic, 18, 2 if on else 1.8)}{label}{badge}</a>')
    out.append('</nav>')
    out.append('<div style="flex: 1; min-height: 12px"></div>')
    out.append(f'<div style="display: flex; align-items: center; gap: 10px; padding: 12px 8px 0; border-top: 1px solid {HAIR}">'
               f'{avatar("SH", 32, True)}<span style="display: flex; flex-direction: column">'
               f'<span style="font-size: 14px; line-height: 18px; font-weight: 600">Shravan</span>'
               f'<span style="font-size: 12px; line-height: 16px; color: {QUIET}">CEO</span></span></div>')
    return (f'<aside style="flex: 1 0 232px; max-width: 100%; box-sizing: border-box; padding: 20px 12px 16px; background: {WHITE}; '
            f'border-right: 1px solid {LINE}; display: flex; flex-direction: column; gap: 4px">\n' + '\n'.join(out) + '\n</aside>')


def windows(min_h, cur, main):
    return (f'<div id="root" style="min-height: {min_h}px; display: flex; flex-wrap: wrap; background: {GROUND}; color: {INK}; font-family: {FONT}">\n{defs3d()}\n{sidebar(cur)}\n'
            f'<main style="flex: 999 1 560px; min-width: 0; box-sizing: border-box; padding: 24px 28px 32px; display: flex; flex-direction: column; '
            f'gap: 16px">\n{main}\n</main>\n</div>')


# ---- file wrappers ---------------------------------------------------------

HELMET = ('<helmet>\n<link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700&amp;display=swap" rel="stylesheet">\n'
          '<style>\nbody{margin:0}\na{color:#1F6B3A}a:hover{color:#174F2B}\n</style>\n</helmet>')


def dc_file(title, w, h, inner):
    return ('<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>' + title + '</title>\n'
            '<script src="./support.js"></script>\n</head>\n<body>\n<x-dc>\n' + HELMET + '\n' + inner + '\n</x-dc>\n'
            '<script type="text/x-dc" data-dc-script data-props=\'{"$preview":{"width":' + str(w) + ',"height":' + str(h) + '}}\'>\n'
            'class Component extends DCLogic {\nrenderVals() {\nreturn {};\n}\n}\n</script>\n</body>\n</html>\n')


def preview_file(title, inner):
    return ('<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>' + title + '</title>\n'
            '<style>\nbody{margin:0}\na{color:#1F6B3A}\nbutton{cursor:default}\n</style>\n</head>\n<body>\n' + inner + '\n</body>\n</html>\n')
