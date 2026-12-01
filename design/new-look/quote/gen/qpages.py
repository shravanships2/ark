# The pages of the quote PDF, each drawn as HTML at A4 size (794 x 1123 px at 96 px an inch).
# Inline styles only, so the same page is a canvas board and a PDF page. The words and the look are the design;
# the figures come from qdata.py.
import os
import sys
from urllib.parse import quote as urlquote

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), 'leads', 'gen'))

from qart import ALL_DEFS, pic  # noqa: E402  the app's 3D pictures, and the new ones for the parts
import qdata as D  # noqa: E402

ic = pic

W, H, M = 794, 1123, 48
TOTAL = 5
FONT = "Poppins, 'Segoe UI', Roboto, Arial, sans-serif"
DEEP, FOREST, GOLD, CREAM, MINT = '#1B5E20', '#2E7D32', '#F9B233', '#FFFBED', '#C8E6C9'
INK, INK2, INK3, LINE, SOFT = '#17231B', '#44524A', '#5F6B64', '#DDE5DD', '#F1F7F1'
CREAM_LINE, AMBER, PALE_GOLD, BROWN = '#F0E2B6', '#E08A00', '#FFF3D6', '#6B4700'

# Where the two picture files are. build.py sets these: file paths for the PDF, upload links for the canvas.
A = {'logo': 'stg-logo-600.png', 'wa': 'whatsapp.png'}


def cap(text, color=FOREST, size=12.5, extra=''):
    return (f'<div style="font-size: {size}px; font-weight: 600; letter-spacing: 0.11em; text-transform: uppercase; '
            f'color: {color}; line-height: 1.4; {extra}">{text}</div>')


SAMPLE = (f'<span style="font-size: 11px; font-weight: 600; letter-spacing: 0.1em; color: {BROWN}; background: {PALE_GOLD}; '
          f'border: 1px solid #F3D48A; border-radius: 99px; padding: 2px 9px; line-height: 1.5">SAMPLE</span>')
def pill(text):
    return (f'<span style="font-size: 12px; font-weight: 500; color: {INK2}; border: 1px solid {LINE}; border-radius: 99px; '
            f'padding: 3px 11px; line-height: 1.5; white-space: nowrap">{text}</span>')


EST = pill('Estimates, not guarantees')
PHONE = ('<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" '
         'stroke-linejoin="round" aria-hidden="true" style="flex: none"><path d="M22 16.92v3a2 2 0 0 1-2.18 2 19.79 19.79 0 0 1-8.63-3.07 '
         '19.5 19.5 0 0 1-6-6 19.79 19.79 0 0 1-3.07-8.67A2 2 0 0 1 4.11 2h3a2 2 0 0 1 2 1.72 12.84 12.84 0 0 0 .7 2.81 2 2 0 0 1-.45 '
         '2.11L8.09 9.91a16 16 0 0 0 6 6l1.27-1.27a2 2 0 0 1 2.11-.45 12.84 12.84 0 0 0 2.81.7A2 2 0 0 1 22 16.92z"/></svg>')


def arrow(color=FOREST, size=20, extra=''):
    return (f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" fill="none" stroke="{color}" stroke-width="2.2" stroke-linecap="round" '
            f'stroke-linejoin="round" aria-hidden="true" style="flex: none; {extra}"><path d="M5 12h14M13 6l6 6-6 6"/></svg>')


def tick(color=FOREST, size=15):
    return (f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" fill="none" stroke="{color}" stroke-width="3" stroke-linecap="round" '
            f'stroke-linejoin="round" aria-hidden="true" style="flex: none; transform: translateY(2px)"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>')


def tel():
    return 'tel:+91' + D.EXEC['phone'].replace(' ', '')


def wa_link():
    return ('https://wa.me/91' + D.EXEC['phone'].replace(' ', '') + '?text='
            + urlquote(f"Hello, I want to talk about quote {D.QUOTE['no']}"))


def call_btn(dark=True):
    look = f'background: {FOREST}; color: #fff' if dark else f'background: #fff; color: {DEEP}'
    return (f'<a href="{tel()}" style="flex: none; display: flex; align-items: center; gap: 8px; {look}; text-decoration: none; '
            f'font-size: 15px; font-weight: 600; border-radius: 12px; padding: 11px 16px; line-height: 1.3">{PHONE}Call {D.EXEC["phone"]}</a>')


def wa_btn(border=LINE):
    return (f'<a href="{wa_link()}" style="flex: none; display: flex; align-items: center; gap: 8px; background: #fff; color: {INK}; '
            f'border: 1px solid {border}; text-decoration: none; font-size: 15px; font-weight: 600; border-radius: 12px; '
            f'padding: 7px 14px 7px 8px; line-height: 1.3"><img src="{A["wa"]}" alt="" style="width: 28px; height: 28px; display: block">WhatsApp</a>')


def head():
    c, q = D.CUSTOMER, D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 26px {M}px 16px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar" style="height: 36px; width: auto; display: block">'
            f'<div style="display: flex; align-items: center; gap: 10px; font-size: 13.5px; color: {INK2}">'
            f'<span><span style="font-weight: 600; color: {INK}">{q["no"]}</span> · {c["name"]}</span>{SAMPLE}</div></div>'
            f'<div style="height: 1px; background: {LINE}; margin: 0 {M}px"></div>')


def foot(n, extra='', total=None):
    k = D.COMPANY
    return (f'<div style="margin-top: auto; padding: 0 {M}px 24px"><div style="height: 1px; background: {LINE}"></div>'
            f'<div style="display: flex; justify-content: space-between; gap: 16px; padding-top: 11px; font-size: 12.5px; color: {INK3}">'
            f'<span><span style="font-weight: 600; color: {FOREST}">{k["name"]}</span> · {k["address"]} · {" · ".join(k["phones"])}{extra}</span>'
            f'<span style="white-space: nowrap">Page {n} of {total or TOTAL}</span></div></div>')


def page(inner, n, foot_extra='', total=None):
    return (f'<div id="root" style="width: {W}px; height: {H}px; box-sizing: border-box; position: relative; overflow: hidden; '
            f'display: flex; flex-direction: column; background: #fff; color: {INK}; font-family: {FONT}; font-size: 15px; '
            f'line-height: 1.45">{ALL_DEFS}{inner}{foot(n, foot_extra, total)}</div>')


def title(label, big, lead='', right=''):
    lead = f'<div style="font-size: 16px; color: {INK2}; margin-top: 8px; max-width: 620px">{lead}</div>' if lead else ''
    return (f'<div><div style="display: flex; align-items: center; justify-content: space-between">{cap(label)}{right}</div>'
            f'<h1 style="margin: 6px 0 0; font-size: 30px; font-weight: 600; line-height: 1.22; letter-spacing: -0.005em; text-wrap: balance">{big}</h1>{lead}</div>')


def body(*blocks, gap=18, top=26):
    return (f'<div style="display: flex; flex-direction: column; gap: {gap}px; padding: {top}px {M}px 0">{"".join(blocks)}</div>')


# How wide the figures of Poppins bold are, in ems (measured in Chrome), so that a long amount stays inside its box.
BOLD_EM = {'0': 0.652, '1': 0.376, '2': 0.571, '3': 0.605, '4': 0.677, '5': 0.65, '6': 0.637, '7': 0.535, '8': 0.648, '9': 0.615,
           ',': 0.287, '.': 0.282, ' ': 0.212, '%': 0.87, '₹': 0.635}


def fit_size(texts, room, biggest):
    # The biggest whole size, up to "biggest", at which the widest of the texts still fits in "room" px.
    widest = max(sum(BOLD_EM.get(ch, 0.66) for ch in t) for t in texts)
    return min(biggest, int(room / widest))


# ---- page 1: the offer -------------------------------------------------------------------------------------------

def name_size(name, room=448):
    # The biggest of three sizes at which the name still fits one line; the smallest may wrap to two.
    for size in (33, 28):
        if len(name) * 0.64 * size <= room:
            return size
    return 26


def offer(short=False, total=None):
    c, q, s, e, r = D.CUSTOMER, D.QUOTE, D.SYSTEM, D.EXEC, D.work_out()
    # The short quote has more room on this page, so its band, tiles and gaps are bigger.
    hero_h, house, house_top, kw_size = (384, 250, 34, 70) if short else (340, 238, 18, 64)
    top = (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 26px {M}px 20px">'
           f'<img src="{A["logo"]}" alt="ST Green Solar" style="height: 60px; width: auto; display: block">'
           f'<div style="text-align: right">'
           f'<div style="display: flex; align-items: center; justify-content: flex-end; gap: 10px">{SAMPLE}{cap("Quotation")}</div>'
           f'<div style="font-size: 25px; font-weight: 600; line-height: 1.2; margin-top: 1px">{q["no"]}</div>'
           f'<div style="font-size: 13.5px; color: {INK2}">{q["date"]} · Valid until {q["valid"]}</div></div></div>')

    def chip(t):
        return (f'<span style="border: 1px solid rgba(255, 255, 255, 0.4); border-radius: 99px; padding: 4px 12px; font-size: 12.5px; '
                f'font-weight: 500; color: #EAF6EA; line-height: 1.5">{t}</span>')

    chips = chip('PM Surya Ghar') + chip(c['discom']) + chip(f'{c["sanctioned_kw"]} kW, {c["phase"]}')
    hero = (f'<div style="position: relative; flex: none; background: {DEEP}; color: #fff; padding: 32px {M}px 82px; height: {hero_h}px; box-sizing: border-box; '
            f'overflow: hidden; display: flex">'
            f'<div style="position: absolute; right: -74px; top: -84px; width: 470px; height: 470px; border-radius: 50%; background: #216725"></div>'
            f'<div style="position: absolute; right: 2px; top: -8px; width: 318px; height: 318px; border-radius: 50%; background: #287532"></div>'
            f'<div style="position: absolute; right: 42px; top: {house_top}px">{ic("house", house)}</div>'
            f'<div style="position: relative; max-width: 452px; display: flex; flex-direction: column; justify-content: space-between">'
            f'<div>{cap("Solar quote for", "#FFD98A")}'
            f'<div style="font-size: {name_size(c["name"])}px; font-weight: 600; line-height: 1.16; margin-top: 7px">{c["name"]}</div>'
            f'<div style="font-size: 16px; color: #CFE8D0; margin-top: 5px">{c["area"]}, {c["city"]}</div></div>'
            f'<div><div style="display: flex; align-items: flex-end; gap: 14px">'
            f'<div style="font-size: {kw_size}px; font-weight: 700; line-height: 0.92; letter-spacing: -0.01em; white-space: nowrap">{r["kw"]:g}'
            f'<span style="font-size: 30px; font-weight: 600; margin-left: 7px; letter-spacing: 0">kW</span></div>'
            f'<div style="padding-bottom: 1px"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">rooftop solar</div>'
            f'<div style="font-size: 14.5px; color: #CFE8D0; line-height: 1.3">{s["kind_line"]}</div></div></div>'
            f'<div style="display: flex; flex-wrap: wrap; gap: 8px; margin-top: 18px">{chips}</div></div></div></div>')

    money = fit_size([D.inr(r['pay']), D.inr(r['subsidy']), D.inr(r['net'])], 168, 34)

    def cell(label, amount, note, gold=False):
        box = f'background: {GOLD}; border-radius: 14px; padding: 12px 14px' if gold else 'padding: 12px 2px 12px 6px'
        return (f'<div style="flex: 1; min-width: 0; {box}">'
                f'<div style="font-size: 12px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; '
                f'color: {INK if gold else INK3}; white-space: nowrap">{label}</div>'
                f'<div style="font-size: {money}px; font-weight: 700; line-height: 1.15; margin-top: 3px; white-space: nowrap">{amount}</div>'
                f'<div style="font-size: 13px; line-height: 1.4; color: {INK if gold else INK2}; margin-top: 3px">{note}</div></div>')

    def op(kind):
        bars = (f'<rect x="9" y="13.75" width="12" height="2.5" rx="1.25" fill="{FOREST}"/>' if kind == 'minus' else
                f'<rect x="9" y="10.5" width="12" height="2.5" rx="1.25" fill="{FOREST}"/><rect x="9" y="17" width="12" height="2.5" rx="1.25" fill="{FOREST}"/>')
        return (f'<svg viewBox="0 0 30 30" width="30" height="30" role="img" aria-label="{kind}" style="align-self: center; flex: none">'
                f'<circle cx="15" cy="15" r="15" fill="{SOFT}"/>{bars}</svg>')

    off = f'With GST,<br>after {D.inr(D.PRICE["discount"])} off' if D.PRICE['discount'] else 'With GST<br>and fitting'
    eq = (f'<div style="position: relative; margin: -58px {M}px 0; background: #fff; border: 1px solid {LINE}; border-radius: 20px; '
          f'box-shadow: 0 12px 28px rgba(23, 35, 27, 0.1); padding: 18px 20px 14px">'
          f'<div style="display: flex; align-items: stretch; gap: 10px">'
          + cell('You pay ST Green', D.inr(r['pay']), off) + op('minus')
          + cell('Subsidy to your bank', D.inr(r['subsidy']), f'{D.inr(r["central"])} central<br>{D.inr(r["state"])} UP state') + op('equals')
          + cell('Your net cost', D.inr(r['net']), 'After both subsidies<br>reach your bank', True)
          + f'</div><div style="display: flex; align-items: center; gap: 10px; border-top: 1px solid {LINE}; margin-top: 14px; padding-top: 11px; '
          f'font-size: 13.5px; color: {INK2}">{ic("shield", 28)}<span style="text-wrap: balance">The government pays the subsidy into your bank account after the net meter '
          f'is fitted. We do the paperwork for you.</span></div></div>')

    pad, art, lab, fig, un, small = ('18px 18px 17px', 44, 14.5, 32, 15, 13.5) if short else ('14px 16px', 36, 13, 27, 14, 12.5)

    def est(icon, label, big, unit, sub):
        size = fit_size([big], 186 - (len(unit) * un * 0.56 + 7 if unit else 0), fig)
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: {pad}">'
                f'<div style="display: flex; align-items: center; gap: 10px">{ic(icon, art)}'
                f'<div style="font-size: {lab}px; color: {INK2}; line-height: 1.3; text-wrap: balance">{label}</div></div>'
                f'<div style="font-size: {size}px; font-weight: 700; line-height: 1.2; margin-top: {10 if short else 8}px; white-space: nowrap">{big}'
                f'<span style="font-size: {un}px; font-weight: 500; color: {INK2}"> {unit}</span></div>'
                f'<div style="font-size: {small}px; color: {INK3}; margin-top: 1px">{sub}</div></div>')

    back, _ = D.years_months(r['payback'])
    ests = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: {12 if short else 10}px">'
            f'{cap("What it does for you")}{EST}</div><div style="display: flex; gap: 14px">'
            + est('coin', 'Saves about', D.inr(r['save_month']), 'a month', f'on your {D.inr(c["bill"])} bill')
            + est('calendar', 'Pays for itself in about', back, '', 'then the savings are yours')
            + est('sun', 'Makes about', D.num(round(r['year_units'], -1)), 'units', f'a year, about {r["day_units"]:.1f} a day')
            + '</div></div>')

    def spec(label, main, sub, last=False):
        edge = '' if last else f'border-right: 1px solid {LINE}; '
        return (f'<div style="flex: 1; min-width: 0; {edge}padding: 12px 14px">{cap(label, INK3, 12)}'
                f'<div style="font-size: {15 if len(main) <= 15 else 13.5}px; font-weight: 600; line-height: 1.3; margin-top: 3px">{main}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.4">{sub}</div></div>')

    kit = (f'<div>{cap("In this quote", extra="margin-bottom: 10px")}'
           f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 16px">'
           + spec('Panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', f'{s["panel_cell"]}, DCR')
           + spec('Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW', f'{s["kind"].lower()}, {c["phase"]}')
           + spec('Structure', f'{s["structure"]}, {s["structure_width"]}' if s['structure_width'] else s['structure'], f'legs {s["structure_legs"]}')
           + spec('Paperwork', 'Net meter, subsidy', 'done by us', True) + '</div></div>')

    face, who_pad = (58, '16px 16px 16px 18px') if short else (52, '13px 14px 13px 16px')
    who = (f'<div style="display: flex; align-items: center; gap: 12px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 18px; '
           f'padding: {who_pad}">'
           f'<div style="flex: none; width: {face}px; height: {face}px; border-radius: 50%; background: #fff; border: 1px solid {CREAM_LINE}; display: flex; '
           f'align-items: center; justify-content: center">{ic("executive", face - 10)}</div>'
           f'<div style="flex: 1; min-width: 0"><div style="font-size: {19.5 if short else 18}px; font-weight: 600; line-height: 1.25">{e["name"]}</div>'
           f'<div style="font-size: {14 if short else 13.5}px; color: {INK2}">Your {e["role"].lower()}</div></div>{call_btn()}{wa_btn(CREAM_LINE)}</div>')

    if short:
        return page(top + hero + eq + body(ests, who, gap=36, top=34), 1, total=total)
    return page(top + hero + eq + body(ests, kit, who, gap=20, top=22), 1)


# ---- the cover and the price page (request R73, note 108; option 1 of design/new-look/quote/cover, Bharat's pick on
# 1 Dec 2026): the cover says who, the system and the bill; no price. The price has page 2 of the short quote.

ARROW = ('<svg viewBox="0 0 24 24" width="30" height="30" fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round" '
         'stroke-linejoin="round" aria-hidden="true" style="flex: none"><path d="M5 12h14M13 6l6 6-6 6"/></svg>')


def topbar():
    # The logo, and the quote's number and dates kept quiet on the right.
    q = D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 28px {M}px 18px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar" style="height: 46px; width: auto; display: block">'
            f'<div style="text-align: right; font-size: 12.5px; color: {INK3}; line-height: 1.5">'
            f'<div style="display: flex; justify-content: flex-end; align-items: center; gap: 8px">{SAMPLE}'
            f'<span style="font-weight: 600; color: {INK2}">Quotation {q["no"]}</span></div>'
            f'<div>{q["date"]} · Valid until {q["valid"]}</div></div></div>')


def name_block(on_green=False, room=698):
    # one line when it fits the room at 40 px, else 34 px (a long name may take two lines)
    c = D.CUSTOMER
    size = 40 if len(c['name']) * 0.62 * 40 <= room else 34
    word, sub = ('#FFD98A', '#CFE8D0') if on_green else (FOREST, INK2)
    color = '#fff' if on_green else INK
    return (f'<div>{cap("Solar quote for", word)}'
            f'<div style="font-size: {size}px; font-weight: 600; line-height: 1.12; margin-top: 7px; color: {color}; text-wrap: balance">{c["name"]}</div>'
            f'<div style="font-size: 16.5px; color: {sub}; margin-top: 5px">{c["area"]}, {c["city"]}</div></div>')


def bill_figure(big=46):
    # The one promise: the monthly bill before and after, in big figures with plain words.
    c, r = D.CUSTOMER, D.work_out()
    return (f'<div style="display: flex; align-items: center; gap: 12px; margin-top: 8px">'
            f'<span style="font-size: 26px; font-weight: 600; color: {INK3}; text-decoration: line-through; text-decoration-thickness: 2px">'
            f'{D.inr(c["bill"])}</span>{ARROW.format(c=FOREST)}'
            f'<span style="font-size: {big}px; font-weight: 700; line-height: 1.05; color: {DEEP}">{D.inr(r["after"])}</span></div>')


def exec_strip():
    e = D.EXEC
    return (f'<div style="display: flex; align-items: center; gap: 12px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 18px; '
            f'padding: 14px 14px 14px 16px">'
            f'<div style="flex: none; width: 52px; height: 52px; border-radius: 50%; background: #fff; border: 1px solid {CREAM_LINE}; display: flex; '
            f'align-items: center; justify-content: center">{ic("executive", 42)}</div>'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">{e["name"]}</div>'
            f'<div style="font-size: 13.5px; color: {INK2}">Your {e["role"].lower()}</div></div>'
            f'{call_btn()}{wa_btn(CREAM_LINE)}</div>')


def bottom(block):
    return f'<div style="flex: 1"></div><div style="padding: 0 {M}px 26px">{block}</div>'


# The sky: one radial gradient from the sun's glow, top right, to cream and a pale white far from it. The app's PDF
# draws the same with the pdf package's radial gradient (no see-through colours there), so the board and the PDF match.
SKY_STOPS = [('#FCD283', 0), ('#FDE2A6', 15), ('#FEEDC6', 26), ('#FFF4DA', 38), ('#FFF9EA', 60), ('#FFFBF1', 82), ('#F9FAF2', 100)]
SKY = 'radial-gradient(circle 560px at 498px 150px, ' + ', '.join(f'{c} {p}%' for c, p in SKY_STOPS) + ')'


# ---- page 1: the cover (request R73, note 108) -------------------------------------------------------------------------------------------------

def cover(total=4):
    s, r = D.SYSTEM, D.work_out()
    hero = (f'<div style="position: relative; margin: 2px {M}px 0; height: 470px; border-radius: 28px; overflow: hidden; '
            f'background: {SKY}">'
            f'<div style="position: absolute; left: 0; right: 0; bottom: 0; height: 124px; background: linear-gradient(180deg, #E4F1E2, #D2E8D2)"></div>'
            f'<div style="position: absolute; left: 50%; bottom: 34px; transform: translateX(-46%)">{ic("house", 390)}</div>'
            f'<div style="position: absolute; left: 26px; bottom: 26px; display: flex; align-items: center; gap: 8px; background: #fff; '
            f'border: 1px solid {LINE}; border-radius: 99px; padding: 6px 15px 6px 8px">{ic("shield", 26)}'
            f'<span style="font-size: 13px; font-weight: 600; color: {DEEP}">PM Surya Ghar, with the subsidy</span></div></div>')
    system = (f'<div style="flex: 1; min-width: 0; border: 1px solid {LINE}; border-radius: 20px; padding: 18px 20px">'
              f'{cap("Your system", INK3, 12)}'
              f'<div style="font-size: 54px; font-weight: 700; line-height: 1.05; color: {DEEP}; margin-top: 8px; white-space: nowrap">{r["kw"]:g}'
              f'<span style="font-size: 25px; font-weight: 600; margin-left: 7px">kW</span></div>'
              f'<div style="font-size: 14.5px; color: {INK2}; margin-top: 5px">rooftop solar, {s["kind"].lower()}</div></div>')
    bill = (f'<div style="flex: 1.3; min-width: 0; background: {SOFT}; border-radius: 20px; padding: 18px 20px">'
            f'{cap("Your monthly bill", INK3, 12)}{bill_figure()}'
            f'<div style="font-size: 14.5px; color: {INK2}; margin-top: 6px">about, after solar. An estimate</div></div>')
    band = f'<div style="display: flex; gap: 14px">{system}{bill}</div>'
    return page(topbar() + hero + body(name_block(), band, gap=26, top=32) + bottom(exec_strip()), 1, total=total)


def price_page(total=4):
    c, r, w = D.CUSTOMER, D.work_out(), D.WORDS
    money = fit_size([D.inr(r['pay']), D.inr(r['subsidy']), D.inr(r['net'])], 168, 34)

    def cell(label, amount, note, gold=False):
        box = f'background: {GOLD}; border-radius: 14px; padding: 12px 14px' if gold else 'padding: 12px 2px 12px 6px'
        return (f'<div style="flex: 1; min-width: 0; {box}">'
                f'<div style="font-size: 12px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; color: {INK if gold else INK3}; '
                f'white-space: nowrap">{label}</div>'
                f'<div style="font-size: {money}px; font-weight: 700; line-height: 1.15; margin-top: 3px; white-space: nowrap">{amount}</div>'
                f'<div style="font-size: 13px; line-height: 1.4; color: {INK if gold else INK2}; margin-top: 3px">{note}</div></div>')

    def op(sign):
        return (f'<div style="flex: none; align-self: center; width: 30px; height: 30px; border-radius: 50%; background: {SOFT}; color: {FOREST}; '
                f'font-size: 18px; font-weight: 700; display: flex; align-items: center; justify-content: center">{sign}</div>')

    eq = (f'<div style="border: 1px solid {LINE}; border-radius: 20px; padding: 18px 20px 14px">'
          f'<div style="display: flex; align-items: stretch; gap: 10px">'
          + cell('You pay ST Green', D.inr(r['pay']), 'With GST<br>and fitting') + op('-')
          + cell('Subsidy to your bank', D.inr(r['subsidy']), f'{D.inr(r["central"])} central<br>{D.inr(r["state"])} UP state') + op('=')
          + cell('Your net cost', D.inr(r['net']), 'After both subsidies<br>reach your bank', True)
          + f'</div><div style="display: flex; align-items: center; gap: 10px; border-top: 1px solid {LINE}; margin-top: 14px; padding-top: 11px; '
          f'font-size: 13.5px; color: {INK2}">{ic("shield", 28)}<span>The government pays the subsidy into your bank account after the net meter '
          f'is fitted. We do the paperwork for you.</span></div></div>')

    def est(icon, label, big, unit, sub):
        size = fit_size([big], 186 - (len(unit) * 15 * 0.56 + 7 if unit else 0), 32)
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 18px 18px 17px">'
                f'<div style="display: flex; align-items: center; gap: 10px">{ic(icon, 44)}'
                f'<div style="font-size: 14.5px; color: {INK2}; line-height: 1.3">{label}</div></div>'
                f'<div style="font-size: {size}px; font-weight: 700; line-height: 1.2; margin-top: 10px; white-space: nowrap">{big}'
                f'<span style="font-size: 15px; font-weight: 500; color: {INK2}"> {unit}</span></div>'
                f'<div style="font-size: 13.5px; color: {INK3}; margin-top: 1px">{sub}</div></div>')

    back, _ = D.years_months(r['payback'])
    ests = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px">'
            f'{cap("What it does for you")}{EST}</div><div style="display: flex; gap: 14px">'
            + est('coin', 'Saves about', D.inr(r['save_month']), 'a month', f'on your {D.inr(c["bill"])} bill')
            + est('calendar', 'Pays for itself in about', back, '', 'then the savings are yours')
            + est('sun', 'Makes about', D.num(round(r['year_units'], -1)), 'units', f'a year, about {r["day_units"]:.1f} a day')
            + '</div></div>')
    s = D.SYSTEM

    def spec(label, main, sub, last=False):
        edge = '' if last else f'border-right: 1px solid {LINE}; '
        return (f'<div style="flex: 1; min-width: 0; {edge}padding: 13px 15px">{cap(label, INK3, 12)}'
                f'<div style="font-size: {15 if len(main) <= 15 else 13.5}px; font-weight: 600; line-height: 1.3; margin-top: 3px">{main}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.4">{sub}</div></div>')

    kit = (f'<div>{cap("What the price buys", extra="margin-bottom: 12px")}'
           f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 16px">'
           + spec('Panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', f'{s["panel_cell"]}, DCR')
           + spec('Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW', f'{s["kind"].lower()}, {c["phase"]}')
           + spec('Structure', f'{s["structure"]}, {s["structure_width"]}' if s['structure_width'] else s['structure'], f'legs {s["structure_legs"]}')
           + spec('Paperwork', 'Net meter, subsidy', 'done by us', True) + '</div></div>')
    lead = title('Your price', f'You pay {D.inr(r["pay"])}.<br>The government sends you {D.inr(r["subsidy"])}.')
    return page(head() + body(lead, eq, kit, ests, pay_band(), gap=34, top=26), 2, total=total)


def p1():
    return cover(5)


def s1():
    return cover(4)


def s_price():
    return price_page(4)


# ---- page 2: the system ------------------------------------------------------------------------------------------

def how_block():
    s = D.SYSTEM

    def step(icon, text):
        return (f'<div style="flex: 1; min-width: 0; text-align: center"><div style="display: flex; justify-content: center">{ic(icon, 56)}</div>'
                f'<div style="font-size: 13.5px; line-height: 1.4; margin-top: 6px">{text}</div></div>')

    b = 'font-weight: 600'
    gap = arrow(extra='margin-top: 18px')
    return (f'<div style="background: {SOFT}; border-radius: 18px; padding: 16px 18px 15px">{cap("How on-grid solar works")}'
            f'<div style="display: flex; align-items: flex-start; gap: 6px; margin-top: 12px">'
            + step('panel', f'Sunlight falls on your <span style="{b}">{s["panel_count"]} panels</span>') + gap
            + step('inverter', f'The <span style="{b}">inverter</span> turns it into power for your home') + gap
            + step('house', f'Your <span style="{b}">home</span> uses this power first') + gap
            + step('swap', f'Extra units go to the <span style="{b}">grid</span> and come off your bill')
            + f'</div><div style="border-top: 1px solid #D5E5D6; margin-top: 13px; padding-top: 10px; font-size: 13px; color: {INK2}; text-wrap: balance">'
            f'On-grid has no battery. In a power cut the system switches off for safety, and starts again by itself when the power is back.</div></div>')


def paper_block():
    c = D.CUSTOMER

    def done(t):
        return f'<div style="display: flex; gap: 8px">{tick()}<span>{t}</span></div>'

    return (f'<div style="display: flex; align-items: center; gap: 16px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; '
            f'padding: 15px 18px">{ic("clipboard", 52)}<div style="flex: 1; min-width: 0">'
            f'<div style="font-size: 18px; font-weight: 600; line-height: 1.25">The paperwork is ours</div>'
            f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 3px 18px; font-size: 14px; color: {INK2}; margin-top: 6px">'
            + done('PM Surya Ghar registration') + done(f'{c["discom"]} approval, net meter')
            + done('Subsidy claim, central and UP') + done('Warranty cards at handover') + '</div></div></div>')


def not_in_price():
    c = D.CUSTOMER
    return (f'<div style="font-size: 13px; color: {INK3}; line-height: 1.5"><span style="font-weight: 600; color: {INK2}">Not in this price:</span> '
            f'{c["discom"]}\'s own fees for a higher load or a name change, if needed.</div>')


def system_title():
    s, r = D.SYSTEM, D.work_out()
    w = D.WORDS
    return title(w['system_label'], w['system_title'].format(kw=f'{r["kw"]:g}'), w['system_lead'].format(panels=s['panel_count']))


def p2():
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()

    def part(icon, label, name, lines, badges):
        li = ''.join(f'<div style="display: flex; gap: 8px">{tick()}<span>{t}</span></div>' for t in lines)
        bd = ''
        for text, real in badges:
            look = (f'color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {PALE_GOLD}' if real
                    else f'color: {INK3}; background: #fff; border: 1px dashed #B9C6BB')
            bd += f'<span style="font-size: 12.5px; font-weight: 600; {look}; border-radius: 99px; padding: 3px 10px; line-height: 1.5">{text}</span>'
        bd = f'<div style="display: flex; flex-wrap: wrap; gap: 6px; margin-top: auto; padding-top: 2px">{bd}</div>' if bd else ''
        return (f'<div style="background: #fff; border: 1px solid {LINE}; border-radius: 16px; padding: 15px 18px 16px; display: flex; '
                f'flex-direction: column; gap: 10px"><div style="display: flex; align-items: center; gap: 12px">{ic(icon, 50)}'
                f'<div style="min-width: 0">{cap(label, INK3, 12)}<div style="font-size: 18px; font-weight: 600; line-height: 1.25">{name}</div></div></div>'
                f'<div style="display: flex; flex-direction: column; gap: 3px; font-size: 14px; color: {INK2}; line-height: 1.45">{li}</div>{bd}</div>')

    st = D.STRUCTURES[s['structure_key']]
    sq = D.cable_sqmm(s['inverter_kw'], c['phase'])
    parts = (f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 14px">'
             + part('panel', 'Solar panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W',
                    [D.PANEL_MAKER_WHY[s['panel_brand']], f'{s["panel_cell"]} cells: more power in heat', 'DCR, so the subsidy applies'],
                    [(f'Warranty: {s["panel_product_years"]} yr product, {s["panel_power_years"]} yr power', True)])
             + part('inverter', 'Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW',
                    [D.INVERTER_FIRST, 'Your units show live on your phone', f'{s["kind"]}, {c["phase"]}'],
                    [(f'Warranty: {s["inverter_years"]} yr', True)])
             + part('structure', 'Structure', st['long'], st['lines'] + [D.structure_size()], [(f'Warranty: {D.WARRANTY_OPEN}', False)])
             + part('cable', 'Cables and safety', f'{sq} sq mm copper cable',
                    [f'{D.CABLE_BRANDS} only, AC and DC', 'Pure copper, not copper-coated wire', f'ACDB and DCDB: {D.DB_BRANDS}',
                     f'{s["earth_pits"]} earthing pits, {s["earth_m"]} m {D.EARTHING[s["earth_kind"]].lower()}', 'Lightning arrester'],
                    [])
             + '</div>')
    return page(head() + body(system_title(), how_block(), parts, paper_block(), not_in_price(), gap=16, top=22), 2)


def warranty_cell(lines, real, covered=True, size=12.5):
    # The years the quote holds for the part. None set yet: the sample shows a stand-in, and nothing at all for a
    # part whose warranty nobody asks about.
    if not lines and not covered:
        return '<span></span>'
    look = (f'color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {PALE_GOLD}' if real
            else f'color: {INK3}; background: #fff; border: 1px dashed #B9C6BB')
    text, wrap = ('<br>'.join(lines), 'white-space: nowrap') if lines else (D.WARRANTY_OPEN, 'text-wrap: balance')
    return (f'<div style="font-size: {size}px; font-weight: 600; line-height: 1.4; {look}; border-radius: 10px; padding: 4px 8px; text-align: center; '
            f'{wrap}">{text}</div>')


def p2t():
    # Page 2 as a table: one row for each part, with why it matters.
    cols = 'display: grid; grid-template-columns: 46px 200px 1fr 112px; column-gap: 12px; align-items: center'
    rows = (f'<div style="{cols}; padding: 9px 16px; background: {SOFT}; border-bottom: 1px solid {LINE}">'
            f'<span></span>{cap("The part", INK3, 12)}{cap("Why this one", INK3, 12)}{cap("Warranty", INK3, 12, "text-align: center")}</div>')
    items = D.parts()
    for i, it in enumerate(items):
        edge = '' if i == len(items) - 1 else f'border-bottom: 1px solid {LINE}; '
        rows += (f'<div style="{cols}; padding: 7px 16px; {edge}">{ic(it["pic"], 46)}'
                 f'<div style="min-width: 0">{cap(it["name"], FOREST, 12)}'
                 f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">{it["what"]}</div>'
                 f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.35">{it["detail"]}</div></div>'
                 f'<div style="font-size: 13px; color: {INK2}; line-height: 1.42; text-wrap: pretty">{it["why"]}</div>'
                 f'{warranty_cell(it["warranty"], it["real"], it["covered"])}</div>')
    table = f'<div style="border: 1px solid {LINE}; border-radius: 16px; overflow: hidden">{rows}</div>'
    return page(head() + body(system_title(), how_block(), table, paper_block(), gap=16, top=22), 2)


# ---- page 3: the savings -----------------------------------------------------------------------------------------

def p3():
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    use = r['use']
    use_round = int(round(use, -1))

    share = max(r['after'] / c['bill'], 0.12) * 100
    bars = (f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 16px; justify-content: center">'
            f'<div><div style="font-size: 14.5px; color: {INK2}; margin-bottom: 5px">Your bill today</div>'
            f'<div style="height: 54px; border-radius: 13px; background: #D9E4DA; display: flex; align-items: center; padding: 0 16px; '
            f'font-size: 25px; font-weight: 700">{D.inr(c["bill"])}<span style="font-size: 14.5px; font-weight: 500; color: {INK2}; margin-left: 7px">a month</span></div></div>'
            f'<div><div style="font-size: 14.5px; color: {INK2}; margin-bottom: 5px">With solar</div>'
            f'<div style="display: flex; align-items: center; gap: 14px"><div style="flex: none; width: {share:.1f}%; height: 54px; border-radius: 13px; background: {GOLD}"></div>'
            f'<div style="font-size: 25px; font-weight: 700; white-space: nowrap">about {D.inr(r["after"])}<span style="font-size: 14.5px; font-weight: 500; '
            f'color: {INK2}; margin-left: 7px">a month</span></div></div></div></div>')
    save = (f'<div style="flex: none; width: 228px; box-sizing: border-box; background: {DEEP}; color: #fff; border-radius: 18px; padding: 20px 22px; '
            f'display: flex; flex-direction: column; justify-content: center">'
            f'<div style="font-size: 14.5px; color: #CFE8D0">You save about</div>'
            f'<div style="font-size: {fit_size([D.inr(r["save_month"])], 182, 44)}px; font-weight: 700; line-height: 1.15">{D.inr(r["save_month"])}</div>'
            f'<div style="font-size: 15px; color: #CFE8D0">every month</div>'
            f'<div style="border-top: 1px solid rgba(255, 255, 255, 0.25); margin-top: 12px; padding-top: 11px; font-size: 15px; font-weight: 600; color: #FFD98A">'
            f'about {D.inr(r["save_year"])} a year</div></div>')
    bill = (f'<div style="display: flex; gap: 22px; align-items: stretch; border: 1px solid {LINE}; border-radius: 20px; padding: 20px 20px 20px 24px">{bars}{save}</div>')

    def stat(icon, label, big, unit, sub):
        size = fit_size([big], 186 - (len(unit) * 15 * 0.56 + 7), 32)
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 18px 18px 17px">'
                f'<div style="display: flex; align-items: center; gap: 10px">{ic(icon, 44)}<div style="font-size: 14.5px; color: {INK2}; line-height: 1.3">{label}</div></div>'
                f'<div style="font-size: {size}px; font-weight: 700; line-height: 1.2; margin-top: 10px; white-space: nowrap">{big}'
                f'<span style="font-size: 15px; font-weight: 500; color: {INK2}"> {unit}</span></div>'
                f'<div style="font-size: 13.5px; color: {INK3}; margin-top: 1px">{sub}</div></div>')

    # In place of the units graph: what the roof makes, what the home uses, and what that does to the bill.
    stats = ('<div style="display: flex; gap: 14px">'
             + stat('sun', 'Your roof makes', D.num(round(r['year_units'], -1)), 'units', f'a year, about {r["day_units"]:.1f} a day')
             + stat('house', 'Your home uses', D.num(use_round * 12), 'units', f'a year, about {use_round} a month')
             + stat('chart', 'So your bill falls by', f'{r["less"]}%', '', 'the fixed charge stays')
             + '</div>')

    short, long = D.years_months(r['payback'])
    at = r['payback'] / 25 * 100
    marks = ''.join(f'<div style="position: absolute; left: {y * 4}%; top: 0; transform: translateX(-50%); font-size: 12.5px; color: {INK3}">{y} yr</div>' for y in (5, 10, 15, 20))
    back = (f'<div style="background: {SOFT}; border-radius: 20px; padding: 20px 24px 20px">{cap("When it pays for itself")}'
            f'<div style="position: relative; margin-top: 38px"><div style="position: absolute; left: {at:.1f}%; top: -30px; transform: translateX(-12px); '
            f'font-size: 14.5px; font-weight: 700; color: {INK}; white-space: nowrap">{short}: your {D.inr(r["net"])} is back</div>'
            f'<div style="position: absolute; left: {at:.1f}%; top: -6px; width: 2px; height: 36px; background: {INK}"></div>'
            f'<div style="height: 24px; border-radius: 12px; background: {FOREST}; overflow: hidden"><div style="width: {at:.1f}%; height: 100%; background: {GOLD}"></div></div>'
            f'<div style="position: relative; height: 19px; margin-top: 7px"><div style="position: absolute; left: 0; top: 0; font-size: 12.5px; color: {INK3}">Today</div>{marks}'
            f'<div style="position: absolute; right: 0; top: 0; font-size: 12.5px; color: {INK3}">25 yr</div></div></div>'
            f'<div style="font-size: 14.5px; color: {INK2}; margin-top: 12px">After about {long} the system has paid for itself. From then on it keeps saving about '
            f'<span style="font-weight: 600; color: {INK}">{D.inr(r["save_year"])} a year</span>. The panels carry a {s["panel_power_years"]} year power warranty.</div></div>')

    def note(t):
        return f'<div style="display: flex; gap: 8px"><span style="flex: none; width: 4px; height: 4px; border-radius: 50%; background: {INK3}; margin-top: 8px"></span><span>{t}</span></div>'

    how = (f'<div>{cap("How we worked this out", INK3, 12)}'
           f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 5px 26px; font-size: 13px; color: {INK3}; line-height: 1.5; margin-top: 8px">'
           + note(f'Your {D.inr(c["bill"])} bill is about {use_round} units a month at today\'s UPERC home tariff.')
           + note(f'A roof in Agra makes about {D.UNITS_PER_KW_DAY} units a day for each kW, taken over a year.')
           + note('The fixed charge and the duty stay on your bill, so it does not fall to zero.')
           + note('Shade, dust, weather and the way you use power change the result.')
           + '</div></div>')

    head_block = title(D.WORDS['savings_label'], D.WORDS['savings_title'].format(bill=D.inr(c['bill']), after=D.inr(r['after'])), right=EST)
    return page(head() + body(head_block, bill, stats, back, how, gap=34, top=30), 3)


# ---- page 4: price and payment -----------------------------------------------------------------------------------

def pay_plan():
    r = D.work_out()

    def pay(n, name, pct, amount, note_text):
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 14px 16px 14px">'
                f'<div style="display: flex; align-items: center; gap: 9px"><span style="flex: none; width: 26px; height: 26px; border-radius: 50%; background: {FOREST}; '
                f'color: #fff; font-size: 14px; font-weight: 600; display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<span style="font-size: 14.5px; font-weight: 600">{name}</span></div>'
                f'<div style="display: flex; align-items: center; gap: 8px; margin-top: 8px">'
                f'<span style="font-size: 26px; font-weight: 700; line-height: 1.2; white-space: nowrap">{D.inr(amount)}</span>'
                f'<span style="font-size: 12.5px; font-weight: 600; color: {INK2}; background: #fff; border: 1px solid {LINE}; border-radius: 99px; '
                f'padding: 1px 8px; line-height: 1.5">{pct}%</span></div>'
                f'<div style="font-size: 12.5px; color: {INK3}; line-height: 1.4; margin-top: 2px; white-space: nowrap">{note_text}</div></div>')

    steps = ''.join(pay(i + 1, n, p, a, t) for i, (n, p, a, t) in enumerate(r['steps']))
    return (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 10px">{cap("How you pay us, in three steps")}'
            f'<span style="font-size: 13px; color: {INK2}">Total {D.inr(r["pay"])}</span></div>'
            f'<div style="display: flex; gap: 14px">{steps}</div>'
            f'<div style="font-size: 13px; color: {INK2}; margin-top: 9px">Pay by UPI, bank transfer or cheque. You get a receipt for every payment.</div></div>')


def p4():
    c, q, e, r = D.CUSTOMER, D.QUOTE, D.EXEC, D.work_out()

    def row(name, amount, kind=''):
        if kind == 'pay':
            look, size, weight = f'background: {SOFT}', 18, 700
        elif kind == 'net':
            look, size, weight = f'background: {GOLD}', 19, 700
        else:
            look, size, weight = '', 15.5, 400
        edge = '' if kind == 'net' else f'border-bottom: 1px solid {LINE}; '
        return (f'<div style="display: flex; justify-content: space-between; align-items: baseline; gap: 16px; padding: 11px 20px; {edge}{look}">'
                f'<span style="font-size: {size}px; font-weight: {600 if kind else 400}">{name}</span>'
                f'<span style="font-size: {size if kind else 16}px; font-weight: {weight if kind else 600}; white-space: nowrap">{amount}</span></div>')

    table = (f'<div style="border: 1px solid {LINE}; border-radius: 18px; overflow: hidden">'
             + row('System price, with GST', D.inr(D.PRICE['system']))
             + (row('Discount', D.inr(D.PRICE['discount'], True)) if D.PRICE['discount'] else '')
             + row('You pay ST Green', D.inr(r['pay']), 'pay')
             + row('Central subsidy, PM Surya Ghar', D.inr(r['central'], True)) + row('UP state subsidy', D.inr(r['state'], True))
             + row('Your net cost', D.inr(r['net']), 'net') + '</div>')

    plan = pay_plan()

    def way(icon, head_text, text, last=False):
        return (f'<div style="flex: 1; min-width: 0; display: flex; gap: 10px; align-items: flex-start">{ic(icon, 40)}'
                f'<div style="min-width: 0"><div style="font-size: 14.5px; font-weight: 600; line-height: 1.3">{head_text}</div>'
                f'<div style="font-size: 13px; color: {INK2}; line-height: 1.4; margin-top: 2px">{text}</div></div></div>'
                + ('' if last else arrow('#B58A1F', 18, 'margin-top: 11px')))

    sub = (f'<div style="background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 18px; padding: 16px 18px">'
           f'{cap(f"How the {D.inr(r["subsidy"])} reaches you", BROWN)}'
           f'<div style="display: flex; gap: 8px; margin-top: 12px">'
           + way('done', 'Net meter fitted', 'Your system is on and making power.')
           + way('clipboard', 'We file the claim', 'On the PM Surya Ghar portal, from your account.')
           + way('bank', 'Money in your bank', f'{D.inr(r["central"])} from the centre first, then {D.inr(r["state"])} from UP.', True)
           + f'</div><div style="border-top: 1px solid {CREAM_LINE}; margin-top: 13px; padding-top: 10px; font-size: 13px; color: {INK2}">'
           f'The subsidy is not taken off what you pay us. It is the government\'s money, sent straight to you, and it follows the government\'s rules and timing.</div></div>')

    book = (f'<div style="display: flex; align-items: center; gap: 14px; background: {DEEP}; color: #fff; border-radius: 18px; padding: 15px 16px 15px 20px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 13.5px; color: #CFE8D0">The token counts in your first payment.</div></div>'
            f'{call_btn(False)}{wa_btn("#fff")}</div>')

    head_block = title(D.WORDS['price_label'], D.WORDS['price_title'].format(pay=D.inr(r['pay']), subsidy=D.inr(r['subsidy'])),
                       right=pill(f'Valid until {q["valid"]}'))
    return page(head() + body(head_block, table, plan, sub, book, gap=20, top=22), 4)


# ---- page 5: next steps, terms and the sign-off -------------------------------------------------------------------

def steps_grid(roomy=False):
    # The six steps as cards. "roomy" is for the short quote's last page, which has the space: the same cards, a
    # little taller, with bigger pictures. The words keep their size, so every line breaks where it did.
    c = D.CUSTOMER
    who = {'you': ('You', BROWN, PALE_GOLD), 'us': ('ST Green', DEEP, '#DDEFDE'), 'out': (c['discom'], '#1D4A86', '#E3ECF8'),
           'gov': ('Government', '#1D4A86', '#E3ECF8')}
    pad, disc, art, name_size, name_top, text_top = ('17px 14px 18px', 28, 42, 16.5, 8, 3) if roomy else ('12px 14px 13px', 26, 36, 15.5, 5, 2)

    def step(n, by, icon, name, text):
        word, ink, bg = who[by]
        return (f'<div style="background: #fff; border: 1px solid {LINE}; border-radius: 16px; padding: {pad}">'
                f'<div style="display: flex; align-items: center; gap: 8px">'
                f'<span style="flex: none; width: {disc}px; height: {disc}px; border-radius: 50%; background: {FOREST}; color: #fff; font-size: 14px; font-weight: 600; '
                f'display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<span style="font-size: 12px; font-weight: 600; color: {ink}; background: {bg}; border-radius: 99px; padding: 2px 9px; line-height: 1.5">{word}</span>'
                f'<span style="margin-left: auto; display: flex">{ic(icon, art)}</span></div>'
                f'<div style="font-size: {name_size}px; font-weight: 600; line-height: 1.3; margin-top: {name_top}px">{name}</div>'
                f'<div style="font-size: 13px; color: {INK2}; line-height: 1.4; margin-top: {text_top}px">{text}</div></div>')

    return (f'<div style="display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 12px">'
            + step(1, 'you', 'coin', 'You book', 'Pay the token. It counts in your first payment.')
            + step(2, 'us', 'clipboard', 'Registration', 'We register your home on the PM Surya Ghar portal.')
            + step(3, 'out', 'bolt', 'Approval', 'We apply for you. Load or name changes happen here.')
            + step(4, 'us', 'helmet', 'Installation', 'The material reaches your home and our team fits it.')
            + step(5, 'out', 'swap', 'Net meter', 'The net meter is fitted and your system is switched on.')
            + step(6, 'gov', 'bank', 'Subsidy', 'We file the claim. The money comes to your bank account.')
            + '</div>')


def ready_card():
    def have(t):
        return f'<div style="display: flex; gap: 7px; white-space: nowrap">{tick()}<span>{t}</span></div>'

    return (f'<div style="display: flex; align-items: center; gap: 14px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; '
            f'padding: 12px 18px 13px">{ic("clipboard", 44)}<div style="flex: 1; min-width: 0">'
            f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">Keep these four ready</div>'
            f'<div style="display: grid; grid-template-columns: auto auto; justify-content: start; gap: 2px 30px; font-size: 13.5px; color: {INK2}; margin-top: 3px">'
            + have('Aadhaar card') + have('Latest electricity bill') + have('PAN card') + have('Bank passbook or a cancelled cheque')
            + '</div></div></div>')


def p5():
    c, q, e, k, r = D.CUSTOMER, D.QUOTE, D.EXEC, D.COMPANY, D.work_out()
    steps, ready = steps_grid(), ready_card()

    def proof(icon, big, text):
        return (f'<div style="flex: 1; min-width: 0; display: flex; align-items: center; gap: 12px; background: {SOFT}; border-radius: 16px; padding: 12px 14px">'
                f'{ic(icon, 42)}<div style="min-width: 0"><div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">{big}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.4">{text}</div></div></div>')

    why = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 8px">{cap("Why ST Green")}'
           f'<span style="display: flex; align-items: center; gap: 7px; font-size: 15px; font-weight: 600; color: {FOREST}">{ic("sun", 24)}{k["tagline"]}</span></div>'
           f'<div style="display: flex; gap: 12px">'
           + proof('people', f'{k["families"]} families', 'in Agra have gone solar with us')
           + proof('pin', 'A local office', 'at Shastripuram, Agra')
           + proof('shield', 'One team', 'from this quote to service')
           + '</div></div>')

    def term(n, t):
        return (f'<div style="display: flex; gap: 8px; break-inside: avoid; margin-bottom: 4px"><span style="flex: none; width: 14px; font-weight: 600; '
                f'color: {INK2}">{n}</span><span>{t}</span></div>')

    terms_list = [
        f'This quote is valid until {q["valid"]}.',
        'The price is for the system and the site described here. A change in size, brand or structure changes the price.',
        'The subsidy is decided and paid by the government. We file the claim for you.',
        'Savings, units and payback are estimates, not guarantees.',
        'Warranties are given by the makers. We help you claim them.',
        f'{c["discom"]}\'s fees for a higher load, a name change or a new connection are extra, as charged.',
    ]
    terms = (f'<div>{cap("Terms", INK3, 12)}'
             f'<div style="columns: 2; column-gap: 26px; font-size: 12.5px; color: {INK3}; line-height: 1.5; margin-top: 6px">'
             + ''.join(term(i + 1, t) for i, t in enumerate(terms_list)) + '</div></div>')

    def sign(head_text, under):
        return (f'<div style="flex: 1; min-width: 0; border: 1px solid {LINE}; border-radius: 14px; padding: 12px 16px 12px">'
                f'<div style="font-size: 13px; font-weight: 600; color: {INK2}">{head_text}</div>'
                f'<div style="height: 44px; border-bottom: 1px solid {INK3}"></div>'
                f'<div style="font-size: 12.5px; color: {INK3}; margin-top: 5px">{under}</div></div>')

    signs = (f'<div style="display: flex; gap: 14px">' + sign(f'For {k["name"]}', 'Authorised signatory')
             + sign('Accepted by the customer', f'{c["name"]} · Date') + '</div>')

    head_block = title(D.WORDS['next_label'], D.WORDS['next_title'], D.WORDS['next_lead'])
    return page(head() + body(head_block, steps, ready, why, terms, signs, gap=18, top=22), 5, ' · GSTIN [GSTIN]')


# ---- the short PDF: three pages (the offer is offer(True) above) -------------------------------------------------

def warranty_card():
    # The warranties a customer asks about, on their own and not in the table (request R48): big years, plain words.
    # Years not set yet show as an empty dashed box; the real PDF leaves such a part out.
    cells = D.warranties()
    narrow = len(cells) > 3
    out = ''
    for pic_name, part, years, under in cells:
        fig = (years if years else '<span style="display: inline-block; width: 30px; height: 21px; box-sizing: border-box; background: #fff; '
               'border: 1.5px dashed #B99A3E; border-radius: 6px; vertical-align: -2px; margin-right: 6px"></span>years')
        out += (f'<div style="flex: 1; min-width: 0; border-left: 1px solid #EBD9A5; padding: 1px {12 if narrow else 16}px 0">'
                f'<div style="font-size: 13.5px; font-weight: 600; color: {BROWN}; line-height: 1.3">{part}</div>'
                f'<div style="font-size: 23px; font-weight: 700; line-height: 1.25; white-space: nowrap">{fig}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.35">{under}</div></div>')
    return (f'<div style="display: flex; align-items: stretch; background: {PALE_GOLD}; border: 1px solid #F3D48A; border-radius: 18px; padding: 14px 6px 14px 16px">'
            f'<div style="flex: none; width: {104 if narrow else 122}px; display: flex; flex-direction: column; justify-content: center; gap: 4px">{ic("shield", 34)}'
            f'{cap(D.WORDS["warranty_label"], BROWN)}</div>{out}</div>')


def s2():
    # Why ST Green: every part in one plain table, in the order the power travels: the part, then what we fit, written
    # as a bold line with its detail under it (request R49). No description of a part (request R47) and no warranty
    # column (request R48): the warranties that matter stand under the table. The headline and the lines come from
    # the quote settings.
    k, w = D.COMPANY, D.WORDS
    items = D.parts()
    tight = len(items) > 6
    art, pad = (48, 10) if tight else (52, 13)
    cols = 'display: grid; grid-template-columns: 60px 190px 1fr; column-gap: 18px; align-items: center'
    rows = (f'<div style="{cols}; padding: 11px 20px; background: {SOFT}; border-bottom: 1px solid {LINE}">'
            f'<span></span>{cap("The part", INK3, 12)}{cap("What we fit", INK3, 12)}</div>')
    for i, it in enumerate(items):
        edge = '' if i == len(items) - 1 else f'border-bottom: 1px solid {LINE}; '
        rows += (f'<div style="{cols}; padding: {pad}px 20px; {edge}">'
                 f'<div style="display: flex; justify-content: center">{ic(it["pic"], art)}</div>'
                 f'<div style="font-size: 16px; font-weight: 600; color: {FOREST}; line-height: 1.3">{it["part"]}</div>'
                 f'<div style="min-width: 0"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">{it["fit"]}</div>'
                 f'<div style="font-size: 14px; color: {INK2}; line-height: 1.35">{it["fit_detail"]}</div></div></div>')
    table = f'<div style="border: 1px solid {LINE}; border-radius: 18px; overflow: hidden">{rows}</div>'

    strip = (f'<div style="display: flex; align-items: center; gap: 14px; background: {DEEP}; color: #fff; border-radius: 18px; padding: 14px 18px">'
             f'<div style="flex: none; width: 52px; height: 52px; border-radius: 50%; background: #fff; display: flex; align-items: center; justify-content: center">'
             f'{ic("helmet", 36)}</div><div style="flex: 1; min-width: 0">'
             f'<div style="font-size: 17.5px; font-weight: 600; line-height: 1.25; text-wrap: balance">{w["strip_title"]}</div>'
             f'<div style="font-size: 13.5px; color: #CFE8D0; margin-top: 1px">{w["strip_sub"]}</div></div>'
             f'<div style="flex: none; font-size: 14px; font-weight: 600; color: #FFD98A">{k["tagline"]}</div></div>')

    count = ('zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine')[len(items)]
    ask = (f'<div style="display: flex; align-items: center; gap: 14px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; padding: 12px 18px">'
           f'{ic("search", 40)}<div><div style="font-size: 16px; font-weight: 600; line-height: 1.3">{w["compare_title"]}</div>'
           f'<div style="font-size: 13.5px; color: {INK2}">{w["compare_text"].format(count=count)}</div></div></div>')

    head_block = title(w['parts_label'], w['parts_title'])
    return page(head() + body(head_block, table, warranty_card(), strip, ask, gap=22, top=24), 3, total=4)


def pay_band():
    # The short quote's payments (request R49): one calm band in place of three tiles. Each cell says what share,
    # when, and how much. No notes and no numbered discs, so nothing here is mixed up with the six steps above it.
    # The cells stand under the three columns of step cards, and their words start where the cards' words start.
    r, w = D.work_out(), D.WORDS
    size = fit_size([D.inr(a) for _, _, a, _ in r['steps']], 184, 30)
    cells = ''
    for i, (name, pct, amount, _) in enumerate(r['steps']):
        edge = 'padding: 1px 15px 2px' if i == 0 else 'margin-left: -6.5px; border-left: 1px solid #D5E5D6; padding: 1px 15px 2px 20.5px'
        cells += (f'<div style="min-width: 0; {edge}">'
                  f'<div style="font-size: 14.5px; color: {INK2}; line-height: 1.3; white-space: nowrap">'
                  f'<span style="font-weight: 600; color: {INK}">{pct}%</span> {name[0].lower()}{name[1:]}</div>'
                  f'<div style="font-size: {size}px; font-weight: 700; line-height: 1.2; margin-top: 3px; white-space: nowrap">{D.inr(amount)}</div></div>')
    return (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px">{cap(w["pay_label"])}'
            f'<span style="font-size: 13.5px; color: {INK2}">{w["pay_total"].format(total=D.inr(r["pay"]))}</span></div>'
            f'<div style="display: grid; grid-template-columns: 1fr 1fr 1fr; column-gap: 12px; background: {SOFT}; border-radius: 18px; '
            f'padding: 21px 0">{cells}</div></div>')


def s3():
    # What happens next, and how the customer pays (request R49). Four things only, with air between them: the six
    # steps as cards, the payments as one band, one closing bar that also names the papers to keep ready, and the
    # terms as small print.
    c, q, e, w = D.CUSTOMER, D.QUOTE, D.EXEC, D.WORDS
    book = (f'<div style="background: {DEEP}; color: #fff; border-radius: 18px; overflow: hidden">'
            f'<div style="display: flex; align-items: center; gap: 14px; padding: 16px 16px 16px 15px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">{w["book_title"]}</div>'
            f'<div style="font-size: 13.5px; color: #CFE8D0">{w["book_sub"].format(name=e["name"])}</div></div>{call_btn(False)}{wa_btn("#fff")}</div>'
            f'<div style="display: flex; align-items: baseline; gap: 12px; background: #174F1B; padding: 10px 15px 11px; font-size: 13.5px; line-height: 1.45; '
            f'color: #EAF6EA; white-space: nowrap"><span style="font-weight: 600; color: #FFD98A">{w["papers_label"]}</span>'
            f'<span>{w["papers_line"]}</span></div></div>')

    small = (f'<div style="font-size: 12.5px; color: {INK3}; line-height: 1.55; text-wrap: pretty">'
             f'<span style="font-weight: 600; color: {INK2}">{w["terms_label"]}.</span> '
             f'This quote is valid until {q["valid"]}, for the system and the site described in it. '
             f'Savings, units and payback are estimates, not guarantees. '
             f'The subsidy is decided and paid by the government. We file the claim for you. '
             f'{c["discom"]}\'s own fees for a higher load or a name change are extra, as charged. '
             f'Pay by UPI, bank transfer or cheque. You get a receipt for every payment.</div>')

    head_block = title(w['next_label'], w['next_title'], w['next_lead'])
    # the payments moved to page 2, Your price (note 108)
    return page(head() + body(head_block, steps_grid(True), book, small, gap=60, top=24), 4, ' · GSTIN [GSTIN]', total=4)


# ---- the style card: the name of the look, for later work ----------------------------------------------------------

SUNLIT_H = 860


def sunlit():
    def rule(n, name, text, show=''):
        return (f'<div style="display: flex; gap: 14px; align-items: flex-start">'
                f'<span style="flex: none; width: 28px; height: 28px; border-radius: 50%; background: {FOREST}; color: #fff; font-size: 14px; font-weight: 600; '
                f'display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<div style="flex: 1; min-width: 0"><div style="font-size: 16.5px; font-weight: 600; line-height: 1.3">{name}</div>'
                f'<div style="font-size: 13.5px; color: {INK2}; line-height: 1.45">{text}</div>{show}</div></div>')

    def sw(hexa, name, dark=False):
        return (f'<div style="display: flex; align-items: center; gap: 7px"><span style="width: 26px; height: 26px; border-radius: 8px; background: {hexa}; '
                f'border: 1px solid {LINE}"></span><span style="font-size: 12.5px; color: {INK2}">{name}<br><span style="color: {INK3}">{hexa}</span></span></div>')

    pics = f'<div style="display: flex; gap: 10px; margin-top: 8px">{ic("sun", 46)}{ic("house", 46)}{ic("coin", 46)}{ic("shield", 46)}{ic("trophy", 46)}</div>'
    colours = (f'<div style="display: flex; flex-wrap: wrap; gap: 8px 18px; margin-top: 8px">' + sw(FOREST, 'Forest') + sw(DEEP, 'Deep green')
               + sw(GOLD, 'Gold') + sw(CREAM, 'Cream') + sw('#205495', 'Panel blue') + '</div>')
    card = (f'<div style="display: flex; align-items: center; gap: 12px; margin-top: 8px"><div style="background: #fff; border: 1px solid {LINE}; border-radius: 16px; '
            f'padding: 10px 14px"><div style="font-size: 12px; font-weight: 600; letter-spacing: 0.11em; color: {INK3}">YOUR NET COST</div>'
            f'<div style="font-size: 24px; font-weight: 700; line-height: 1.2">₹77,000</div></div>'
            f'<span style="background: {FOREST}; color: #fff; font-size: 14.5px; font-weight: 600; border-radius: 12px; padding: 10px 16px">One green button</span></div>')

    new = ''.join(f'<div style="flex: 1; text-align: center">{ic(n, 68)}<div style="font-size: 12.5px; color: {INK2}; margin-top: 2px">{t}</div></div>'
                  for n, t in (('panel', 'Solar panel'), ('structure', 'Structure'), ('cable', 'Cable'), ('inverter', 'Inverter'),
                               ('battery', 'Battery'), ('dbbox', 'Protection box'), ('earth', 'Earthing')))

    return (f'<div id="root" style="width: {W}px; height: {SUNLIT_H}px; box-sizing: border-box; position: relative; overflow: hidden; background: #fff; color: {INK}; '
            f'font-family: {FONT}; font-size: 15px; line-height: 1.45; padding: 40px {M}px 36px; display: flex; flex-direction: column; gap: 22px">{ALL_DEFS}'
            f'<div style="display: flex; align-items: center; gap: 18px">{ic("sun", 84)}<div>{cap("The name of our look")}'
            f'<div style="font-size: 54px; font-weight: 700; line-height: 1.05; letter-spacing: -0.01em">Sunlit</div>'
            f'<div style="font-size: 15px; color: {INK2}; max-width: 520px">Arka and everything ST Green sends to a customer: objects lit by the sun, '
            f'on calm white cards, in the logo\'s green and gold.</div></div></div>'
            f'<div style="display: flex; flex-direction: column; gap: 16px">'
            + rule(1, 'Lit from the top left', 'Every picture is a soft 3D shape: light at the top left, darker at the bottom right, one gloss mark, '
                   'a soft shadow on the ground, no outlines.', pics)
            + rule(2, 'The logo\'s colours', 'Green for us and for done, gold for the sun and for the one figure that matters, cream for a warm note.', colours)
            + rule(3, 'Calm white cards', 'White, a hairline edge, round corners, plenty of air. One green button on a screen or a page.', card)
            + rule(4, 'Big figures, plain words', 'Poppins on what a customer sees (quotes, posts), Inter inside the app. Short sentences, no jargon.')
            + rule(5, 'One job at a time', 'Each page or screen answers one question. An estimate is always marked as an estimate.')
            + f'</div><div style="background: {SOFT}; border-radius: 18px; padding: 14px 16px 12px">{cap("New in the set on 26 Nov: the parts of a solar system")}'
            f'<div style="display: flex; gap: 6px; margin-top: 8px">{new}</div></div></div>')


# name, title, builder, width, height, has the page footer, the sample it draws
A4 = (W, H, True)
PAGES = [('QuotePdf1', 'Quote PDF, page 1: the cover', p1) + A4 + ('ongrid',), ('QuotePdf2', 'Quote PDF, page 2: the system', p2) + A4 + ('ongrid',),
         ('QuotePdf3', 'Quote PDF, page 3: the savings', p3) + A4 + ('ongrid',), ('QuotePdf4', 'Quote PDF, page 4: price and payment', p4) + A4 + ('ongrid',),
         ('QuotePdf5', 'Quote PDF, page 5: next steps and terms', p5) + A4 + ('ongrid',)]
SHORT = [('QuoteShort1', 'Short quote, on-grid, page 1: the cover', s1) + A4 + ('ongrid',),
         ('QuoteShort2', 'Short quote, on-grid, page 2: your price', s_price) + A4 + ('ongrid',),
         ('QuoteShort3', 'Short quote, on-grid, page 3: every part', s2) + A4 + ('ongrid',),
         ('QuoteShort4', 'Short quote, on-grid, page 4: the steps', s3) + A4 + ('ongrid',)]
SHORT_H = [('QuoteShortHybrid1', 'Short quote, hybrid, page 1: the cover', s1) + A4 + ('hybrid',),
           ('QuoteShortHybrid2', 'Short quote, hybrid, page 2: your price', s_price) + A4 + ('hybrid',),
           ('QuoteShortHybrid3', 'Short quote, hybrid, page 3: every part', s2) + A4 + ('hybrid',),
           ('QuoteShortHybrid4', 'Short quote, hybrid, page 4: the steps', s3) + A4 + ('hybrid',)]
MORE = [('QuotePdf2Table', 'Quote PDF, page 2 as a table', p2t) + A4 + ('ongrid',), ('Sunlit', 'Sunlit: the name of our look', sunlit, W, SUNLIT_H, False, 'ongrid')]
EVERY = PAGES + SHORT + SHORT_H + MORE
