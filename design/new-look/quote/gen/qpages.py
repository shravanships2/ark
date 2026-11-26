# The pages of the quote PDF, each drawn as HTML at A4 size (794 x 1123 px at 96 px an inch).
# Inline styles only, so the same page is a canvas board and a PDF page. The words and the look are the design;
# the figures come from qdata.py.
import os
import sys
from urllib.parse import quote as urlquote

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), 'leads', 'gen'))

from qart import ALL_DEFS, pic  # noqa: E402  the app's 3D pictures, and the six new ones for the parts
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


# ---- page 1: the offer -------------------------------------------------------------------------------------------

def name_size(name, room=448):
    # The biggest of three sizes at which the name still fits one line; the smallest may wrap to two.
    for size in (33, 28):
        if len(name) * 0.64 * size <= room:
            return size
    return 26


def offer(tiles=False, total=None):
    c, q, s, e, r = D.CUSTOMER, D.QUOTE, D.SYSTEM, D.EXEC, D.work_out()
    hero_h = 340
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
    hero = (f'<div style="position: relative; background: {DEEP}; color: #fff; padding: 32px {M}px 82px; height: {hero_h}px; box-sizing: border-box; '
            f'overflow: hidden; display: flex">'
            f'<div style="position: absolute; right: -74px; top: -84px; width: 470px; height: 470px; border-radius: 50%; background: #216725"></div>'
            f'<div style="position: absolute; right: 2px; top: -8px; width: 318px; height: 318px; border-radius: 50%; background: #287532"></div>'
            f'<div style="position: absolute; right: 42px; top: 18px">{ic("house", 238)}</div>'
            f'<div style="position: relative; max-width: 452px; display: flex; flex-direction: column; justify-content: space-between">'
            f'<div>{cap("Solar quote for", "#FFD98A")}'
            f'<div style="font-size: {name_size(c["name"])}px; font-weight: 600; line-height: 1.16; margin-top: 7px">{c["name"]}</div>'
            f'<div style="font-size: 16px; color: #CFE8D0; margin-top: 5px">{c["area"]}, {c["city"]}</div></div>'
            f'<div><div style="display: flex; align-items: flex-end; gap: 14px">'
            f'<div style="font-size: 64px; font-weight: 700; line-height: 0.92; letter-spacing: -0.01em; white-space: nowrap">{r["kw"]:g}'
            f'<span style="font-size: 30px; font-weight: 600; margin-left: 7px; letter-spacing: 0">kW</span></div>'
            f'<div style="padding-bottom: 1px"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">rooftop solar</div>'
            f'<div style="font-size: 14.5px; color: #CFE8D0; line-height: 1.3">{s["kind"].lower()}, with a net meter</div></div></div>'
            f'<div style="display: flex; flex-wrap: wrap; gap: 8px; margin-top: 18px">{chips}</div></div></div></div>')

    def cell(label, amount, note, gold=False):
        box = f'background: {GOLD}; border-radius: 14px; padding: 12px 14px' if gold else 'padding: 12px 2px 12px 6px'
        return (f'<div style="flex: 1; min-width: 0; {box}">'
                f'<div style="font-size: 12px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase; '
                f'color: {INK if gold else INK3}; white-space: nowrap">{label}</div>'
                f'<div style="font-size: 34px; font-weight: 700; line-height: 1.15; margin-top: 3px; white-space: nowrap">{amount}</div>'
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

    def est(icon, label, big, unit, sub):
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 14px 16px">'
                f'<div style="display: flex; align-items: center; gap: 10px">{ic(icon, 36)}'
                f'<div style="font-size: 13px; color: {INK2}; line-height: 1.3">{label}</div></div>'
                f'<div style="font-size: 27px; font-weight: 700; line-height: 1.2; margin-top: 8px; white-space: nowrap">{big}'
                f'<span style="font-size: 14px; font-weight: 500; color: {INK2}"> {unit}</span></div>'
                f'<div style="font-size: 12.5px; color: {INK3}; margin-top: 1px">{sub}</div></div>')

    short, _ = D.years_months(r['payback'])
    ests = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 10px">'
            f'{cap("What it does for you")}{EST}</div><div style="display: flex; gap: 14px">'
            + est('coin', 'Saves about', D.inr(r['save_month']), 'a month', f'on your {D.inr(c["bill"])} bill')
            + est('calendar', 'Pays for itself in about', short, '', 'then the savings are yours')
            + est('sun', 'Makes about', D.num(round(r['year_units'], -1)), 'units a year', f'about {r["day_units"]:.1f} units a day')
            + '</div></div>')

    def spec(label, main, sub, last=False):
        edge = '' if last else f'border-right: 1px solid {LINE}; '
        return (f'<div style="flex: 1; min-width: 0; {edge}padding: 12px 14px">{cap(label, INK3, 12)}'
                f'<div style="font-size: 15px; font-weight: 600; line-height: 1.3; margin-top: 3px">{main}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.4">{sub}</div></div>')

    kit = (f'<div>{cap("In this quote", extra="margin-bottom: 10px")}'
           f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 16px">'
           + spec('Panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', f'{s["panel_cell"]}, DCR')
           + spec('Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW', f'on-grid, {c["phase"]}')
           + spec('Structure', f'{s["structure"]}, {s["structure_size"]}', f'{s["structure_mount"]} mounting')
           + spec('Paperwork', 'Net meter, subsidy', 'done by us', True) + '</div></div>')

    who = (f'<div style="display: flex; align-items: center; gap: 12px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 18px; '
           f'padding: 13px 14px 13px 16px">'
           f'<div style="flex: none; width: 52px; height: 52px; border-radius: 50%; background: #fff; border: 1px solid {CREAM_LINE}; display: flex; '
           f'align-items: center; justify-content: center">{ic("user", 36)}</div>'
           f'<div style="flex: 1; min-width: 0"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">{e["name"]}</div>'
           f'<div style="font-size: 13.5px; color: {INK2}">Your {e["role"].lower()}</div></div>{call_btn()}{wa_btn(CREAM_LINE)}</div>')

    def tile(icon, label, main, sub):
        return (f'<div style="flex: 1; min-width: 0; background: #fff; border: 1px solid {LINE}; border-radius: 14px; padding: 9px 11px 10px">'
                f'<div style="display: flex; align-items: center; gap: 7px">{ic(icon, 34)}<span style="font-size: 12.5px; font-weight: 600; color: {INK3}">{label}</span></div>'
                f'<div style="font-size: 14.5px; font-weight: 600; line-height: 1.28; margin-top: 4px; min-height: 37px">{main}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.35; margin-top: 1px; white-space: nowrap">{sub}</div></div>')

    if tiles:
        kit = (f'<div>{cap("What you get", extra="margin-bottom: 10px")}<div style="display: flex; gap: 9px">'
               + tile('panel', 'Panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', f'{s["panel_cell"]}, DCR')
               + tile('inverter', 'Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW', f'{s["inverter_years"]} yr warranty')
               + tile('structure', 'Structure', s['structure_long'], s['structure_size'])
               + tile('cable', 'Wiring', 'Solar DC cable', '3 earthing pits')
               + tile('clipboard', 'Papers', 'Net meter, subsidy', 'done by us') + '</div></div>')
        return page(top + hero + eq + body(ests, kit, who, gap=16, top=19), 1, total=total)
    return page(top + hero + eq + body(ests, kit, who, gap=20, top=22), 1)


def p1():
    return offer()


def s1():
    return offer(True, 3)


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
    return title('What you get', f'Your {r["kw"]:g} kW solar system',
                 f'{s["panel_count"]} panels on your roof, one inverter, and every form filled by us.')


def p2():
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()

    def part(icon, label, name, lines, badges):
        li = ''.join(f'<div style="display: flex; gap: 8px">{tick()}<span>{t}</span></div>' for t in lines)
        bd = ''
        for text, real in badges:
            look = (f'color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {PALE_GOLD}' if real
                    else f'color: {INK3}; background: #fff; border: 1px dashed #B9C6BB')
            bd += f'<span style="font-size: 12.5px; font-weight: 600; {look}; border-radius: 99px; padding: 3px 10px; line-height: 1.5">{text}</span>'
        return (f'<div style="background: #fff; border: 1px solid {LINE}; border-radius: 16px; padding: 15px 18px 16px; display: flex; '
                f'flex-direction: column; gap: 10px"><div style="display: flex; align-items: center; gap: 12px">{ic(icon, 50)}'
                f'<div style="min-width: 0">{cap(label, INK3, 12)}<div style="font-size: 18px; font-weight: 600; line-height: 1.25">{name}</div></div></div>'
                f'<div style="display: flex; flex-direction: column; gap: 3px; font-size: 14px; color: {INK2}; line-height: 1.45">{li}</div>'
                f'<div style="display: flex; flex-wrap: wrap; gap: 6px; margin-top: auto; padding-top: 2px">{bd}</div></div>')

    parts = (f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 14px">'
             + part('panel', 'Solar panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W',
                    [f'{r["kw"]:g} kW in all', f'{s["panel_cell"]} cells, glass on both sides', 'DCR panels, as the subsidy needs'],
                    [(f'Warranty: {s["panel_product_years"]} yr product, {s["panel_power_years"]} yr power', True)])
             + part('inverter', 'Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW',
                    [s['inverter_kind'], f'{c["phase"].capitalize()}, for a {c["sanctioned_kw"]} kW connection', 'Starts and stops by itself'],
                    [(f'Warranty: {s["inverter_years"]} yr', True)])
             + part('structure', 'Structure and fitting', f'{s["structure"]}, {s["structure_mount"]} {s["structure_size"]}',
                    ['Zinc, aluminium and magnesium coated steel', "Fitted by ST Green's own installers"],
                    [('Warranty: from Settings', False)])
             + part('cable', 'Wiring and safety', 'Cables, boxes, earthing',
                    ['Solar DC cable and AC cable in conduit', 'ACDB and DCDB protection boxes', '3 earthing pits and a lightning arrester'],
                    [('Cable brands: from Settings', False)])
             + '</div>')
    return page(head() + body(system_title(), how_block(), parts, paper_block(), not_in_price(), gap=16, top=22), 2)


def warranty_cell(lines, real):
    look = (f'color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {PALE_GOLD}' if real
            else f'color: {INK3}; background: #fff; border: 1px dashed #B9C6BB')
    return (f'<div style="font-size: 12.5px; font-weight: 600; line-height: 1.4; {look}; border-radius: 10px; padding: 4px 10px; text-align: center">'
            + '<br>'.join(lines) + '</div>')


def p2t():
    # Page 2 as a table: one row for each part, with why it matters.
    cols = 'display: grid; grid-template-columns: 46px 206px 1fr 112px; column-gap: 14px; align-items: center'
    rows = (f'<div style="{cols}; padding: 9px 16px; background: {SOFT}; border-bottom: 1px solid {LINE}">'
            f'<span></span>{cap("The part", INK3, 12)}{cap("Why it matters", INK3, 12)}{cap("Warranty", INK3, 12, "text-align: center")}</div>')
    items = D.parts()
    for i, it in enumerate(items):
        edge = '' if i == len(items) - 1 else f'border-bottom: 1px solid {LINE}; '
        rows += (f'<div style="{cols}; padding: 7px 16px; {edge}">{ic(it["pic"], 46)}'
                 f'<div style="min-width: 0">{cap(it["name"], FOREST, 12)}'
                 f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">{it["what"]}</div>'
                 f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.35">{it["detail"]}</div></div>'
                 f'<div style="font-size: 13px; color: {INK2}; line-height: 1.42">{it["why"]}</div>'
                 f'{warranty_cell(it["warranty"], it["real"])}</div>')
    table = f'<div style="border: 1px solid {LINE}; border-radius: 16px; overflow: hidden">{rows}</div>'
    return page(head() + body(system_title(), how_block(), table, paper_block(), gap=16, top=22), 2)


# ---- page 3: the savings -----------------------------------------------------------------------------------------

def p3():
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    use = r['use']
    use_round = int(round(use, -1))

    share = max(r['after'] / c['bill'], 0.12) * 100
    bars = (f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 12px; justify-content: center">'
            f'<div><div style="font-size: 13.5px; color: {INK2}; margin-bottom: 4px">Your bill today</div>'
            f'<div style="height: 44px; border-radius: 11px; background: #D9E4DA; display: flex; align-items: center; padding: 0 14px; '
            f'font-size: 21px; font-weight: 700">{D.inr(c["bill"])}<span style="font-size: 13.5px; font-weight: 500; color: {INK2}; margin-left: 6px">a month</span></div></div>'
            f'<div><div style="font-size: 13.5px; color: {INK2}; margin-bottom: 4px">With solar</div>'
            f'<div style="display: flex; align-items: center; gap: 12px"><div style="flex: none; width: {share:.1f}%; height: 44px; border-radius: 11px; background: {GOLD}"></div>'
            f'<div style="font-size: 21px; font-weight: 700; white-space: nowrap">about {D.inr(r["after"])}<span style="font-size: 13.5px; font-weight: 500; '
            f'color: {INK2}; margin-left: 6px">a month</span></div></div></div></div>')
    save = (f'<div style="flex: none; width: 212px; box-sizing: border-box; background: {DEEP}; color: #fff; border-radius: 16px; padding: 16px 18px">'
            f'<div style="font-size: 13.5px; color: #CFE8D0">You save about</div>'
            f'<div style="font-size: 38px; font-weight: 700; line-height: 1.15">{D.inr(r["save_month"])}</div>'
            f'<div style="font-size: 14px; color: #CFE8D0">every month</div>'
            f'<div style="border-top: 1px solid rgba(255, 255, 255, 0.25); margin-top: 10px; padding-top: 9px; font-size: 14px; font-weight: 600; color: #FFD98A">'
            f'about {D.inr(r["save_year"])} a year</div></div>')
    bill = (f'<div style="display: flex; gap: 20px; align-items: stretch; border: 1px solid {LINE}; border-radius: 18px; padding: 16px 16px 16px 20px">{bars}{save}</div>')

    area = 192
    top = max(max(r['gen']), use) * 1.12  # the tallest bar leaves a little air above it
    cols = ''
    for m, g in zip(D.MONTHS, r['gen']):
        fig = (f'<div style="position: absolute; left: 0; right: 0; bottom: 6px; text-align: center; font-size: 12px; font-weight: 600; '
               f'color: {INK}">{round(g)}</div>')
        if g > use:
            stack = (f'<div style="width: 34px; height: {(g - use) / top * area:.1f}px; background: {AMBER}; border-radius: 6px 6px 0 0"></div>'
                     f'<div style="position: relative; width: 34px; height: {use / top * area:.1f}px; background: {GOLD}">{fig}</div>')
        else:
            stack = f'<div style="position: relative; width: 34px; height: {g / top * area:.1f}px; background: {GOLD}; border-radius: 6px 6px 0 0">{fig}</div>'
        cols += f'<div style="flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: flex-end">{stack}</div>'
    months = ''.join(f'<div style="flex: 1; text-align: center; font-size: 12.5px; color: {INK2}">{m}</div>' for m in D.MONTHS)

    def key(mark, text):
        return f'<span style="display: flex; align-items: center; gap: 6px">{mark}{text}</span>'

    sq = 'display: inline-block; width: 12px; height: 12px; border-radius: 3px'
    legend = (f'<div style="display: flex; flex-wrap: wrap; gap: 4px 16px; font-size: 12.5px; color: {INK2}">'
              + key(f'<span style="{sq}; background: {GOLD}"></span>', 'Covers your use')
              + key(f'<span style="{sq}; background: {AMBER}"></span>', 'Extra, goes to the grid')
              + key(f'<span style="display: inline-block; width: 18px; border-top: 2px dashed {DEEP}"></span>', f'Your use, about {use_round} units a month')
              + '</div>')
    chart = (f'<div style="border: 1px solid {LINE}; border-radius: 18px; padding: 16px 20px 14px">'
             f'<div style="display: flex; align-items: flex-start; justify-content: space-between; gap: 12px">{cap("Units your roof makes, month by month")}</div>'
             f'<div style="margin-top: 6px">{legend}</div>'
             f'<div style="position: relative; height: {area}px; margin-top: 10px; display: flex; align-items: flex-end; border-bottom: 1.5px solid {INK2}">{cols}'
             f'<div style="position: absolute; left: 0; right: 0; bottom: {use / top * area:.1f}px; border-top: 2px dashed {DEEP}"></div></div>'
             f'<div style="display: flex; margin-top: 5px">{months}</div>'
             f'<div style="font-size: 13.5px; color: {INK2}; margin-top: 10px">About <span style="font-weight: 600; color: {INK}">{D.num(round(r["year_units"], -1))} units a year</span>. '
             f'In the sunny months the extra units go to the grid, and the net meter sets them off against the months you need more.</div></div>')

    short, long = D.years_months(r['payback'])
    at = r['payback'] / 25 * 100
    marks = ''.join(f'<div style="position: absolute; left: {y * 4}%; top: 0; transform: translateX(-50%); font-size: 12px; color: {INK3}">{y} yr</div>' for y in (5, 10, 15, 20))
    back = (f'<div style="background: {SOFT}; border-radius: 18px; padding: 16px 20px 14px">{cap("When it pays for itself")}'
            f'<div style="position: relative; margin-top: 30px"><div style="position: absolute; left: {at:.1f}%; top: -25px; transform: translateX(-12px); '
            f'font-size: 13px; font-weight: 700; color: {INK}; white-space: nowrap">{short}: your {D.inr(r["net"])} is back</div>'
            f'<div style="position: absolute; left: {at:.1f}%; top: -5px; width: 2px; height: 28px; background: {INK}"></div>'
            f'<div style="height: 18px; border-radius: 9px; background: {FOREST}; overflow: hidden"><div style="width: {at:.1f}%; height: 100%; background: {GOLD}"></div></div>'
            f'<div style="position: relative; height: 18px; margin-top: 5px"><div style="position: absolute; left: 0; top: 0; font-size: 12px; color: {INK3}">Today</div>{marks}'
            f'<div style="position: absolute; right: 0; top: 0; font-size: 12px; color: {INK3}">25 yr</div></div></div>'
            f'<div style="font-size: 13.5px; color: {INK2}; margin-top: 8px">After about {long} the system has paid for itself. From then on it keeps saving about '
            f'<span style="font-weight: 600; color: {INK}">{D.inr(r["save_year"])} a year</span>. The panels carry a {s["panel_power_years"]} year power warranty.</div></div>')

    def note(t):
        return f'<div style="display: flex; gap: 8px"><span style="flex: none; width: 4px; height: 4px; border-radius: 50%; background: {INK3}; margin-top: 8px"></span><span>{t}</span></div>'

    how = (f'<div>{cap("How we worked this out", INK3, 12)}'
           f'<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 3px 22px; font-size: 12.5px; color: {INK3}; line-height: 1.5; margin-top: 6px">'
           + note(f'Your {D.inr(c["bill"])} bill is about {use_round} units a month at today\'s UPERC home tariff.')
           + note(f'A roof in Agra makes about {D.UNITS_PER_KW_DAY} units a day for each kW, taken over a year.')
           + note('The fixed charge and the duty stay on your bill, so it does not fall to zero.')
           + note('Shade, dust, weather and the way you use power change the result.')
           + '</div></div>')

    head_block = title('Your savings', f'Your {D.inr(c["bill"])} bill becomes about {D.inr(r["after"])}', right=EST)
    return page(head() + body(head_block, bill, chart, back, how, gap=16, top=22), 3)


# ---- page 4: price and payment -----------------------------------------------------------------------------------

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

    def pay(n, name, pct, amount, note_text):
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 14px 16px 14px">'
                f'<div style="display: flex; align-items: center; gap: 9px"><span style="flex: none; width: 26px; height: 26px; border-radius: 50%; background: {FOREST}; '
                f'color: #fff; font-size: 14px; font-weight: 600; display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<span style="font-size: 14.5px; font-weight: 600">{name}</span></div>'
                f'<div style="font-size: 26px; font-weight: 700; line-height: 1.2; margin-top: 8px">{D.inr(amount)}</div>'
                f'<div style="font-size: 12.5px; color: {INK3}; line-height: 1.4; margin-top: 2px"><span style="font-weight: 600; color: {INK2}">{pct}%</span> · {note_text}</div></div>')

    steps = ''.join(pay(i + 1, n, p, a, t) for i, (n, p, a, t) in enumerate(r['steps']))
    plan = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 10px">{cap("How you pay us, in three steps")}'
            f'<span style="font-size: 13px; color: {INK2}">Total {D.inr(r["pay"])}</span></div>'
            f'<div style="display: flex; gap: 14px">{steps}</div>'
            f'<div style="font-size: 13px; color: {INK2}; margin-top: 9px">Pay by UPI, bank transfer or cheque. You get a receipt for every payment.</div></div>')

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

    head_block = title('Price and payment', f'You pay {D.inr(r["pay"])}.<br>The government sends you {D.inr(r["subsidy"])}.',
                       right=pill(f'Valid until {q["valid"]}'))
    return page(head() + body(head_block, table, plan, sub, book, gap=20, top=22), 4)


# ---- page 5: next steps, terms and the sign-off -------------------------------------------------------------------

def p5():
    c, q, e, k, r = D.CUSTOMER, D.QUOTE, D.EXEC, D.COMPANY, D.work_out()
    who = {'you': ('You', BROWN, PALE_GOLD), 'us': ('ST Green', DEEP, '#DDEFDE'), 'out': (c['discom'], '#1D4A86', '#E3ECF8'),
           'gov': ('Government', '#1D4A86', '#E3ECF8')}

    def step(n, by, icon, name, text):
        word, ink, bg = who[by]
        return (f'<div style="background: #fff; border: 1px solid {LINE}; border-radius: 16px; padding: 12px 14px 13px">'
                f'<div style="display: flex; align-items: center; gap: 8px">'
                f'<span style="flex: none; width: 26px; height: 26px; border-radius: 50%; background: {FOREST}; color: #fff; font-size: 14px; font-weight: 600; '
                f'display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<span style="font-size: 12px; font-weight: 600; color: {ink}; background: {bg}; border-radius: 99px; padding: 2px 9px; line-height: 1.5">{word}</span>'
                f'<span style="margin-left: auto; display: flex">{ic(icon, 36)}</span></div>'
                f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3; margin-top: 5px">{name}</div>'
                f'<div style="font-size: 13px; color: {INK2}; line-height: 1.4; margin-top: 2px">{text}</div></div>')

    steps = (f'<div style="display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 12px">'
             + step(1, 'you', 'coin', 'You book', 'Pay the token. It counts in your first payment.')
             + step(2, 'us', 'clipboard', 'Registration', 'We register your home on the PM Surya Ghar portal.')
             + step(3, 'out', 'bolt', 'Approval', 'We apply for you. Load or name changes happen here.')
             + step(4, 'us', 'helmet', 'Installation', 'The material reaches your home and our team fits it.')
             + step(5, 'out', 'swap', 'Net meter', 'The net meter is fitted and your system is switched on.')
             + step(6, 'gov', 'bank', 'Subsidy', 'We file the claim. The money comes to your bank account.')
             + '</div>')

    def have(t):
        return f'<div style="display: flex; gap: 7px; white-space: nowrap">{tick()}<span>{t}</span></div>'

    ready = (f'<div style="display: flex; align-items: center; gap: 14px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; '
             f'padding: 12px 18px 13px">{ic("clipboard", 44)}<div style="flex: 1; min-width: 0">'
             f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">Keep these four ready</div>'
             f'<div style="display: grid; grid-template-columns: auto auto; justify-content: start; gap: 2px 30px; font-size: 13.5px; color: {INK2}; margin-top: 3px">'
             + have('Aadhaar card') + have('Latest electricity bill') + have('PAN card') + have('Bank passbook or a cancelled cheque')
             + '</div></div></div>')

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

    head_block = title('What happens next', 'You book. We do the rest.', 'Six steps, from your yes to the subsidy in your bank account.')
    return page(head() + body(head_block, steps, ready, why, terms, signs, gap=18, top=22), 5, ' · GSTIN [GSTIN]')


# ---- the short PDF: three pages (the offer is offer(True) above) -------------------------------------------------

def s2():
    # Why ST Green: every part, in the order the power travels, with why it matters.
    k = D.COMPANY
    items = D.parts()
    rows = ''
    for it in items:
        rows += (f'<div style="position: relative; display: flex; align-items: center; gap: 16px">'
                 f'<div style="flex: none; width: 78px; height: 78px; border-radius: 50%; background: #fff; border: 1px solid {LINE}; display: flex; '
                 f'align-items: center; justify-content: center">{ic(it["pic"], 56)}</div>'
                 f'<div style="flex: none; width: 232px">{cap(it["name"], FOREST, 12)}'
                 f'<div style="font-size: 19px; font-weight: 600; line-height: 1.25">{it["what"]}</div>'
                 f'<div style="font-size: 14px; color: {INK2}; line-height: 1.35">{it["detail"]}</div></div>'
                 f'<div style="flex: 1; min-width: 0; font-size: 14.5px; color: {INK2}; line-height: 1.45; border-left: 2px solid {MINT}; padding-left: 14px">{it["why"]}</div></div>')
    chain = (f'<div style="position: relative"><div style="position: absolute; left: 38px; top: 40px; bottom: 40px; width: 2px; background: {MINT}"></div>'
             f'<div style="display: flex; flex-direction: column; gap: 22px">{rows}</div></div>')

    engineer = (f'<div style="display: flex; align-items: center; gap: 14px; background: {DEEP}; color: #fff; border-radius: 18px; padding: 14px 18px">'
                f'<div style="flex: none; width: 52px; height: 52px; border-radius: 50%; background: #fff; display: flex; align-items: center; justify-content: center">'
                f'{ic("helmet", 36)}</div><div style="flex: 1; min-width: 0">'
                f'<div style="font-size: 18px; font-weight: 600; line-height: 1.25">Chosen part by part by Shravan, our engineer</div>'
                f'<div style="font-size: 13.5px; color: #CFE8D0">For 25 years on your roof, not for the lowest quote.</div></div>'
                f'<div style="flex: none; font-size: 14px; font-weight: 600; color: #FFD98A">{k["tagline"]}</div></div>')

    ask = (f'<div style="display: flex; align-items: center; gap: 14px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; padding: 12px 18px">'
           f'{ic("search", 40)}<div><div style="font-size: 16px; font-weight: 600; line-height: 1.3">Comparing quotes?</div>'
           f'<div style="font-size: 13.5px; color: {INK2}">Ask each vendor what they fit for these six parts. The answers explain the price.</div></div></div>')

    head_block = title('Why ST Green', 'Every part matters, not only the panels',
                       'Quotes get compared on the panel and the price. A system lasts 25 years only when the parts around the panel '
                       'are as good. This is what we fit, from the panel to the earth pit.')
    return page(head() + body(head_block, chain, engineer, ask, gap=20, top=22), 2, total=3)


def s3():
    # What happens next, with what is paid at each step.
    c, q, e, r = D.CUSTOMER, D.QUOTE, D.EXEC, D.work_out()
    who = {'you': ('You', BROWN, PALE_GOLD), 'us': ('ST Green', DEEP, '#DDEFDE'), 'out': (c['discom'], '#1D4A86', '#E3ECF8'),
           'gov': ('Government', '#1D4A86', '#E3ECF8')}
    st = r['steps']

    def chip(amount, words, get=False):
        ink, bg = (DEEP, '#DDEFDE') if get else (BROWN, PALE_GOLD)
        return (f'<div style="flex: none; width: 158px; box-sizing: border-box; background: {bg}; border-radius: 12px; padding: 6px 12px 7px">'
                f'<div style="font-size: 11.5px; font-weight: 600; letter-spacing: 0.08em; color: {ink}; line-height: 1.4">{"YOU GET" if get else "YOU PAY"}</div>'
                f'<div style="font-size: 18px; font-weight: 700; line-height: 1.2">{D.inr(amount)}</div>'
                f'<div style="font-size: 12px; font-weight: 500; color: {ink}; line-height: 1.35; white-space: nowrap">{words}</div></div>')

    def step(n, by, name, text, chips=''):
        word, ink, bg = who[by]
        return (f'<div style="position: relative; display: flex; align-items: center; gap: 14px">'
                f'<span style="flex: none; width: 34px; height: 34px; border-radius: 50%; background: {FOREST}; color: #fff; font-size: 15.5px; font-weight: 600; '
                f'display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<div style="flex: 1; min-width: 0"><div style="display: flex; align-items: center; gap: 8px; flex-wrap: wrap">'
                f'<span style="font-size: 17.5px; font-weight: 600; line-height: 1.3">{name}</span>'
                f'<span style="font-size: 12px; font-weight: 600; color: {ink}; background: {bg}; border-radius: 99px; padding: 2px 9px; line-height: 1.5">{word}</span></div>'
                f'<div style="font-size: 14px; color: {INK2}; line-height: 1.4">{text}</div></div>'
                f'<div style="flex: none; display: flex; gap: 8px">{chips}</div></div>')

    rows = (step(1, 'you', 'You book', 'Pay the token. It counts in this payment.', chip(st[0][2], f'{st[0][1]}% at booking'))
            + step(2, 'us', 'Registration', 'We register your home on the PM Surya Ghar portal.')
            + step(3, 'out', 'Approval', 'We apply for you. Load or name changes happen here.')
            + step(4, 'us', 'Material and fitting', 'It reaches your home and our team fits it.',
                   chip(st[1][2], f'{st[1][1]}% before dispatch') + chip(st[2][2], f'{st[2][1]}% after fitting'))
            + step(5, 'out', 'Net meter', 'The net meter is fitted and your system is switched on.')
            + step(6, 'gov', 'Subsidy', 'We file the claim for you.', chip(r['subsidy'], 'in your bank account', True)))
    journey = (f'<div style="position: relative"><div style="position: absolute; left: 16px; top: 24px; bottom: 24px; width: 2px; background: {MINT}"></div>'
               f'<div style="display: flex; flex-direction: column; gap: 32px">{rows}</div></div>')

    def have(t):
        return f'<div style="display: flex; gap: 7px; white-space: nowrap">{tick()}<span>{t}</span></div>'

    ready = (f'<div style="display: flex; align-items: center; gap: 14px; background: {CREAM}; border: 1px solid {CREAM_LINE}; border-radius: 16px; '
             f'padding: 12px 18px 13px">{ic("clipboard", 44)}<div style="flex: 1; min-width: 0">'
             f'<div style="font-size: 15.5px; font-weight: 600; line-height: 1.3">Keep these four ready</div>'
             f'<div style="display: grid; grid-template-columns: auto auto; justify-content: start; gap: 2px 30px; font-size: 13.5px; color: {INK2}; margin-top: 3px">'
             + have('Aadhaar card') + have('Latest electricity bill') + have('PAN card') + have('Bank passbook or a cancelled cheque')
             + '</div></div></div>')

    book = (f'<div style="display: flex; align-items: center; gap: 14px; background: {DEEP}; color: #fff; border-radius: 18px; padding: 15px 16px 15px 20px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 13.5px; color: #CFE8D0">Call or WhatsApp {e["name"]}.</div></div>{call_btn(False)}{wa_btn("#fff")}</div>')

    def term(t):
        return (f'<div style="display: flex; gap: 8px; break-inside: avoid; margin-bottom: 3px"><span style="flex: none; width: 4px; height: 4px; border-radius: 50%; '
                f'background: {INK3}; margin-top: 8px"></span><span>{t}</span></div>')

    terms = (f'<div style="columns: 2; column-gap: 26px; font-size: 12.5px; color: {INK3}; line-height: 1.5">'
             + term(f'This quote is valid until {q["valid"]}, for the system and the site described in it.')
             + term('Savings, units and payback are estimates, not guarantees.')
             + term('The subsidy is decided and paid by the government. We file the claim for you.')
             + term(f'{c["discom"]}\'s own fees for a higher load or a name change are extra, as charged.') + '</div>')

    head_block = title('What happens next', 'You book. We do the rest.', 'Six steps, with what you pay at each one.')
    return page(head() + body(head_block, journey, ready, book, terms, gap=20, top=22), 3, ' · GSTIN [GSTIN]', total=3)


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

    new = ''.join(f'<div style="flex: 1; text-align: center">{ic(n, 74)}<div style="font-size: 12.5px; color: {INK2}; margin-top: 2px">{t}</div></div>'
                  for n, t in (('panel', 'Solar panel'), ('structure', 'Structure'), ('cable', 'Solar cable'), ('inverter', 'Inverter'),
                               ('dbbox', 'Protection box'), ('earth', 'Earthing')))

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


# name, title, builder, width, height, has the page footer
A4 = (W, H, True)
PAGES = [('QuotePdf1', 'Quote PDF, page 1: the offer', p1) + A4, ('QuotePdf2', 'Quote PDF, page 2: the system', p2) + A4,
         ('QuotePdf3', 'Quote PDF, page 3: the savings', p3) + A4, ('QuotePdf4', 'Quote PDF, page 4: price and payment', p4) + A4,
         ('QuotePdf5', 'Quote PDF, page 5: next steps and terms', p5) + A4]
SHORT = [('QuoteShort1', 'Short quote, page 1: the offer', s1) + A4, ('QuoteShort2', 'Short quote, page 2: every part', s2) + A4,
         ('QuoteShort3', 'Short quote, page 3: the steps and the money', s3) + A4]
MORE = [('QuotePdf2Table', 'Quote PDF, page 2 as a table', p2t) + A4, ('Sunlit', 'Sunlit: the name of our look', sunlit, W, SUNLIT_H, False)]
EVERY = PAGES + SHORT + MORE
