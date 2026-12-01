# The simple quote (1 Dec 2026, requests R74 to R81). What Bharat asked, in short: simple and good looking; the table
# directly on the front page, the make first on every row; no Paperwork row and no warranty column; JSW as the make of
# the ZAM and hot-dip structures; no art of ours beyond the approved 3D pictures; nothing that is filler ("AI slop");
# the price small, simple and with the subsidy; page 2 You book, we do the rest, and the payments as shares; the
# contact picked in the quote form; residential or commercial under the system; the new S7 logo; and Sunlit's own
# colours (R81: "use our Sunlit colour, the proper Sunlit green").
#   Page 1: the customer's name and his system, with the app's 3D house; the parts as one table; then the warranty and
#           the price, small, in one of the two versions he liked (R82): A, side by side as two short lists, or C, the
#           price as the table's last line. Which one a quote uses is a choice in the app (note 124).
#           The words keep the money honest (R82): "You pay us" is the full price and the strongest figure; the net
#           cost is marked on gold but named "after the subsidy", and is never the bigger figure.
#           A commercial site (R83) gets the same page with no subsidy anywhere: the price is one figure.
#           The ACDB & DCDB row names one make, the quote's own; the cables' quantity is "As needed" or the lengths
#           typed in the quote form, AC then DC (R83).
#   Page 2: the six steps with the app's approved 3D icons, how he pays us as three shares of one bar, Ready to book
#           with the person picked in the quote form (his picture, name and number) or the office number, the terms.
# The colours are the Sunlit card's (design/new-look/quote/Sunlit.png): forest #2E7D32 for us, deep green beside it,
# gold for the one figure that matters, cream for a warm note.
# python3 qsimple.py   writes the pages, a sheet of the quote and a sheet of the two front pages to QUOTE_OUT/simple
#                      (needs Chrome and Poppins).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import qbuild as B  # noqa: E402
import qdata as D  # noqa: E402
import qpages as P  # noqa: E402
from urllib.parse import quote as urlquote  # noqa: E402

from qpages import BROWN, CREAM, CREAM_LINE, DEEP, FOREST, GOLD, INK, INK2, INK3, LINE, M, PALE_GOLD, SAMPLE, SOFT, A  # noqa: E402

# Sunlit's colours come from qpages, as on the Sunlit card: FOREST for what is ours (captions, the table's head, the
# one green button), DEEP beside it, GOLD for the one figure that matters, CREAM for a warm note.
GOLD_LINE = '#F0CF7E'
ON_GREEN = '#DFF0E0'   # quiet words on the green
ROW_TINT = '#F3F8F3'
VERSION = 'a'          # the front page drawn as Simple1: 'a' side by side, 'c' the price inside the table (request R82)
LIFT = 'box-shadow: 0 1px 2px rgba(23, 35, 27, 0.06), 0 10px 26px rgba(23, 35, 27, 0.08)'
TOTAL = 2


def cap(text, color=INK2, size=11.5, extra=''):
    return (f'<div style="font-size: {size}px; font-weight: 600; letter-spacing: 0.1em; text-transform: uppercase; color: {color}; '
            f'line-height: 1.3; {extra}">{text}</div>')


def section(title, right=''):
    right = f'<div style="font-size: 13px; color: {INK2}">{right}</div>' if right else ''
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; height: 20px; margin-bottom: 9px">'
            f'{cap(title, FOREST, 12.5)}{right}</div>')


def topbar():
    q = D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 26px {M}px 14px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar Energy" style="height: 80px; width: auto; display: block">'
            f'<div style="text-align: right">'
            f'<div style="display: flex; justify-content: flex-end; align-items: center; gap: 8px">{SAMPLE}{cap("Quotation", INK2, 12.5)}</div>'
            f'<div style="font-size: 20px; font-weight: 700; line-height: 1.25; margin-top: 2px; color: {INK}">{q["no"]}</div>'
            f'<div style="font-size: 13px; color: {INK2}">{q["date"]} · valid until {q["valid"]}</div></div></div>')


def soft_tag(text):
    # A quiet mark for the kind of system and the segment (request R82): deep green words on a soft green ground.
    return (f'<span style="font-size: 12px; font-weight: 600; line-height: 1.5; color: {DEEP}; background: #E6F2E7; border-radius: 99px; '
            f'padding: 2px 10px; white-space: nowrap">{text}</span>')


def who_row():
    # The customer and his system in dark type on white (request R76: the green band was too much): his name and
    # where he lives, and the size of the system beside the app's 3D house, with the kind of system and the segment as
    # two soft tags under it.
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    kind = 'Hybrid' if s.get('battery') else 'On-grid'
    # the app's 3D home on a home quote; a commercial quote has no picture (request R84)
    picture = '' if s.get('segment') == 'Commercial' else P.ic('house', 78)
    size = 30 if len(c['name']) <= 24 else 26
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 10px 0 26px; '
            f'border-bottom: 1px solid {LINE}">'
            f'<div style="min-width: 0">'
            f'<div style="font-size: {size}px; font-weight: 600; line-height: 1.2; letter-spacing: -0.01em; color: {INK}; text-wrap: balance">{c["name"]}</div>'
            f'<div style="font-size: 15px; color: {INK2}; margin-top: 4px">{c["area"]}, {c["city"]}</div></div>'
            f'<div style="flex: none; display: flex; align-items: center; gap: 12px">{picture}'
            f'<div style="text-align: {"left" if picture else "right"}"><div style="font-size: 42px; font-weight: 700; line-height: 1; '
            f'letter-spacing: -0.01em; color: {FOREST}">{r["kw"]:g}'
            f'<span style="font-size: 19px; font-weight: 600; margin-left: 5px">kW</span></div>'
            f'<div style="display: flex; gap: 6px; margin-top: 9px; justify-content: {"flex-start" if picture else "flex-end"}">'
            f'{soft_tag(kind)}{soft_tag(s.get("segment", "Residential"))}</div>'
            f'</div></div></div>')


def structure_row():
    s = D.SYSTEM
    st = D.STRUCTURES[s['structure_key']]
    size = f'{st["width"]} wide, legs {s["structure_legs"]}' if st['width'] else f'legs {s["structure_legs"]}'
    return ('Structure', 'JSW', f'{st["long"]}, {size}', '1 set')


def cable_qty():
    # The cables' quantity: "As needed", or the lengths typed in the quote form, AC then DC, as the specification
    # names them (request R83).
    m = D.SYSTEM.get('cable_m')
    return f'{m[0]} m, {m[1]} m' if m else 'As needed'


def parts_rows():
    # Every row in one order: the part, its make (the material where a part has no make), the specification and the
    # quantity. Only the things we fit: the paperwork is a service, not a part, and it is in the steps on page 2.
    s, c = D.SYSTEM, D.CUSTOMER
    sq = D.cable_sqmm(s['inverter_kw'], c['phase'])
    hybrid = s.get('battery') is not None
    rows = [
        ('Solar panels', s['panel_brand'], f'{s["panel_watt"]} W, {s["panel_cell"]}, {"DCR" if s.get("dcr", True) else "non-DCR"}',
         str(s['panel_count'])),
        ('Inverter', s['inverter_brand'], f'{s["inverter_kw"]} kW {"hybrid" if hybrid else "on-grid"}, {c["phase"]}', '1'),
    ]
    if hybrid:
        b = s['battery']
        rows.append(('Battery', b['brand'], f'{b["kwh"]} kWh, {b["kind"]}', '1'))
    rows += [
        structure_row(),
        ('Cables', 'Havells and Polycab', f'{sq} sq mm pure copper, AC and DC', cable_qty()),
        ('ACDB &amp; DCDB', s.get('db_make', D.DB_DEFAULT), 'Breakers and surge protection', '1 each'),
        ('Earthing', D.EARTHING[s['earth_kind']], f'{s["earth_m"]} m rods, lightning arrester', f'{s["earth_pits"]} pits'),
    ]
    return rows


def parts_table(foot=''):
    cols = 'grid-template-columns: 120px 158px 1fr 88px'
    head = ''.join(f'<div style="{al}">{cap(t, "#FFFFFF", 11.5)}</div>' for t, al in
                   (('Part', ''), ('Make', ''), ('Specification', ''), ('Qty', 'text-align: right')))
    out = f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 13px 18px; background: {FOREST}">{head}</div>'
    rows = parts_rows()
    pad = 18 if len(rows) <= 6 else 16 if len(rows) == 7 else 14   # a short table gets roomier rows
    for i, (part, make, spec, qty) in enumerate(rows):
        tint = ROW_TINT if i % 2 else '#FFFFFF'
        out += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: {pad}px 18px; background: {tint}; '
                f'font-size: 14.5px; line-height: 1.35">'
                f'<div style="color: {INK}; font-weight: 500">{part}</div>'
                f'<div style="color: {INK}; font-weight: 700">{make}</div>'
                f'<div style="color: {INK2}">{spec}</div>'
                f'<div style="color: {INK}; font-weight: 600; text-align: right; white-space: nowrap">{qty}</div></div>')
    return (f'<div>{section("What we install")}'
            f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; {LIFT}">{out}{foot}</div></div>')


# ---- the warranty and the price: the two versions he liked (requests R81 and R82) ---------------------------------

def warranties():
    # The warranties as (what, years): the panels' two, the inverter's, and the structure's where it is known.
    s = D.SYSTEM
    hybrid = s.get('battery') is not None
    # Deye on-grid: 10 years up to 10 kW (requests R56, R68); another make brings its own years
    inv_years = s.get('inverter_warranty') or (s['inverter_years'] if hybrid else 10)
    rows = [('Panel performance', s['panel_power_years']), ('Panel product', s['panel_product_years']), ('Inverter', inv_years)]
    # the structure's years: ZAM 25 (request R56), hot-dip 15 for now (request R86); Pre-GI has none
    structure = {'zam': ('JSW ZAM structure', 25), 'hdg': ('JSW hot-dip structure', 15)}.get(s['structure_key'])
    if structure:
        rows.append(structure)
    return rows


def money():
    r = D.work_out()
    return D.inr(r['pay']), D.inr(r['subsidy']), D.inr(r['net'])


def no_subsidy():
    # A commercial site gets no subsidy (request R83): then the quote shows one price and never the word.
    return D.work_out()['subsidy'] == 0


def off_tag(size=11.5):
    off = D.PRICE.get('discount')
    return (f'<span style="font-size: {size}px; font-weight: 600; color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {GOLD_LINE}; '
            f'border-radius: 99px; padding: 0 8px; line-height: 1.6; white-space: nowrap">{D.inr(off)} off</span>') if off else ''


def gold(figure, size=16):
    # The net cost, marked on gold (Sunlit, rule 2). Marked, not made big: it is not what he pays us (request R82).
    return (f'<span style="display: inline-block; font-size: {size}px; font-weight: 700; line-height: 1.3; color: {INK}; background: {GOLD}; '
            f'border-radius: 9px; padding: 2px 11px; white-space: nowrap">{figure}</span>')


PAY_WORDS = f'<span style="font-weight: 600; color: {INK}">You pay us</span>, with GST and fitting'
SUBSIDY_WORDS = 'Subsidy, comes back to your bank'
NET_WORDS = 'Net cost after the subsidy'


def line(label, value, weight=600, size=14):
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; padding: 5px 0; '
            f'font-size: 14px; line-height: 1.4"><span style="color: {INK2}">{label}</span>'
            f'<span style="color: {INK}; font-size: {size}px; font-weight: {weight}; white-space: nowrap">{value}</span></div>')


def close_a():
    # Version A, side by side: the warranty on the left and the price on the right, as two short lists in plain type.
    # One row under the table in place of two sections; no boxes. What he pays us is the strongest line; the net cost
    # is on gold, named "after the subsidy".
    pay, sub, net = money()
    left = ''.join(line(what, f'{years} years') for what, years in warranties())
    if no_subsidy():
        # one figure: what he pays us, on gold, with its words under it
        right = (f'<div style="padding-top: 6px">{gold(pay, 20)}'
                 f'<div style="font-size: 14px; color: {INK2}; margin-top: 8px">{PAY_WORDS}</div></div>')
    else:
        right = (line(PAY_WORDS, pay, 700, 16) + line(SUBSIDY_WORDS, sub)
                 + f'<div style="height: 1px; background: {LINE}; margin: 5px 0 5px"></div>'
                 + line(NET_WORDS, gold(net)))
    return (f'<div style="display: flex; gap: 48px; align-items: flex-start">'
            f'<div style="flex: 1; min-width: 0">{section("Warranty")}{left}</div>'
            f'<div style="flex: 1.22; min-width: 0">{section("Your price", off_tag(12))}{right}</div></div>')


def table_foot():
    # Version C: the price as the table's last line, on cream. Each figure with its words under it (request R82); what
    # he pays us is the biggest figure, the net cost is on gold and named "after the subsidy".
    pay, sub, net = money()

    def cell(figure, words, extra='', last=False):
        side = 'flex-end' if last else 'flex-start'
        return (f'<div style="{"margin-left: auto" if last else ""}">'
                f'<div style="height: 32px; display: flex; align-items: center; justify-content: {side}; gap: 10px">{figure}{extra}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; margin-top: 3px; text-align: {"right" if last else "left"}">{words}</div></div>')

    def fig(text, size, weight):
        return f'<span style="font-size: {size}px; font-weight: {weight}; line-height: 1.2; color: {INK}; white-space: nowrap">{text}</span>'
    if no_subsidy():
        # one line, as the total of a bill: the words on the left, what he pays us on gold at the right
        return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 15px 18px; '
                f'background: {CREAM}; border-top: 1px solid {CREAM_LINE}"><span style="font-size: 14.5px; color: {INK2}">{PAY_WORDS}</span>'
                f'<span style="display: flex; align-items: center; gap: 10px">{off_tag()}{gold(pay, 19)}</span></div>')
    return (f'<div style="display: flex; gap: 40px; padding: 15px 18px 16px; background: {CREAM}; border-top: 1px solid {CREAM_LINE}">'
            f'{cell(fig(pay, 21, 700), PAY_WORDS, off_tag())}{cell(fig(sub, 18, 600), SUBSIDY_WORDS)}'
            f'{cell(gold(net, 18), NET_WORDS, last=True)}</div>')


def close_c():
    # Version C: under the table, which ends with its price, the warranty as one quiet line with the tick shield.
    words = ', '.join(f'<span style="white-space: nowrap">{what if what.startswith("JSW") else what.lower()} '
                      f'<b style="font-weight: 700; color: {INK}">{years} years</b></span>'
                      for what, years in warranties())
    return (f'<div style="display: flex; align-items: center; gap: 12px; font-size: 14px; line-height: 1.5; color: {INK2}">'
            f'<span style="flex: none; display: flex">{P.ic("shield", 34)}</span>'
            f'<span><span style="font-weight: 600; color: {INK}">Warranty:</span> {words}.</span></div>')


def fill(*blocks, least=22, top=4, bottom=24):
    # A page body that takes the room down to the footer and shares it between its blocks, at least "least" apart.
    return (f'<div style="flex: 1; display: flex; flex-direction: column; justify-content: space-between; gap: {least}px; '
            f'padding: {top}px {M}px {bottom}px">{"".join(blocks)}</div>')


def page1(version=None):
    version = version or VERSION

    def air(weight, least=28):
        return f'<div style="flex: {weight} 0 {least}px"></div>'
    if version == 'c':
        blocks = who_row() + air(1) + parts_table(table_foot()) + '<div style="height: 26px"></div>' + close_c() + air(1.6, 8)
    else:
        blocks = who_row() + air(1) + parts_table() + air(1.7) + close_a()
    return P.page(topbar() + f'<div style="flex: 1; display: flex; flex-direction: column; padding: 4px {M}px 24px">{blocks}</div>', 1, total=TOTAL)


def page1_c():
    return page1('c')


# ---- page 2 ------------------------------------------------------------------------------------------------------

def steps():
    # The six steps as before, with the app's approved 3D icons (request R75), lifted off the page.
    return P.steps_grid(True).replace(f'border: 1px solid {LINE}; border-radius: 16px;', f'border: 1px solid {LINE}; border-radius: 16px; {LIFT};')


def head2():
    # The head of page 2: the new logo, the quote's number and the customer's name, over a hairline.
    c, q = D.CUSTOMER, D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 22px {M}px 14px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar Energy" style="height: 62px; width: auto; display: block">'
            f'<div style="display: flex; align-items: center; gap: 10px; font-size: 13.5px; color: {INK2}">'
            f'<span><span style="font-weight: 600; color: {INK}">{q["no"]}</span> · {c["name"]}</span>{SAMPLE}</div></div>'
            f'<div style="height: 1px; background: {LINE}; margin: 0 {M}px"></div>')


PAY_ART = {'At booking': 'coin', 'Before dispatch': 'box', 'After installation': 'done'}


def pay_split():
    # How he pays us, in shares only (request R77), each stage with its picture from the app's 3D set (request R84):
    # three soft tiles under the three columns of steps. The share, when it is due, nothing else.
    r = D.work_out()
    tiles = ''.join(f'<div style="display: flex; align-items: center; gap: 14px; padding: 13px 16px; border-radius: 16px; background: {SOFT}">'
                    f'<span style="flex: none; display: flex">{P.ic(PAY_ART.get(name, "coin"), 44)}</span>'
                    f'<div><div style="font-size: 25px; font-weight: 700; line-height: 1.15; color: {DEEP}">{pct}%</div>'
                    f'<div style="font-size: 14px; font-weight: 500; color: {INK}; white-space: nowrap">{name}</div></div></div>'
                    for name, pct, _, _ in r['steps'])
    return (f'<div>{section("How you pay us", "UPI, bank transfer or cheque")}'
            f'<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 12px">{tiles}</div></div>')


def ready_bar():
    # Ready to book, with whom to call (request R78): the person picked in the quote form, his picture (the sales
    # executive, in the app's 3D set) beside his name and number, or the office number beside a phone. The number is
    # printed, for a quote that is printed; the buttons work in the PDF.
    k = D.contact()
    number = k['phone'].replace(' ', '')
    tel = f'tel:+91{number}' if number.isdigit() else '#'
    wa = (f'https://wa.me/91{number}?text=' + urlquote(f"Hello, I want to talk about quote {D.QUOTE['no']}")) if number.isdigit() else '#'
    face = (f'<span style="flex: none; width: 52px; height: 52px; border-radius: 50%; background: #fff; display: flex; align-items: center; '
            f'justify-content: center; box-shadow: 0 4px 12px rgba(0, 0, 0, 0.18)">{P.ic("executive" if k["person"] else "phone", 42)}</span>')
    call = (f'<a href="{tel}" style="flex: none; display: flex; align-items: center; gap: 8px; background: #fff; color: {FOREST}; '
            f'text-decoration: none; font-size: 15px; font-weight: 600; border-radius: 12px; padding: 11px 18px; line-height: 1.3">{P.PHONE}Call</a>')
    chat = (f'<a href="{wa}" style="flex: none; display: flex; align-items: center; gap: 8px; background: #fff; color: {INK}; '
            f'text-decoration: none; font-size: 15px; font-weight: 600; border-radius: 12px; padding: 7px 16px 7px 9px; line-height: 1.3">'
            f'<img src="{A["wa"]}" alt="" style="width: 28px; height: 28px; display: block">WhatsApp</a>')
    return (f'<div style="display: flex; align-items: center; gap: 14px; padding: 16px 18px; border-radius: 16px; color: #fff; '
            f'background: {FOREST}; {LIFT}">{face}'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 14px; color: {ON_GREEN}; margin-top: 2px">{k["who"]} · '
            f'<span style="font-weight: 600; color: #fff; white-space: nowrap">{k["phone"]}</span></div></div>{call}{chat}</div>')


def terms():
    # The terms as small print: only what binds, nothing that the pages already say.
    c, q = D.CUSTOMER, D.QUOTE
    subsidy = '' if no_subsidy() else 'The subsidy is decided and paid by the government. '
    return (f'<div style="font-size: 12px; color: {INK2}; line-height: 1.55">'
            f'<span style="font-weight: 600; color: {INK}">Terms.</span> Valid until {q["valid"]}. {subsidy}{c["discom"]}\'s own fees for '
            f'a higher load or a name change are extra. Warranties are given by the makers; we help you claim them.</div>')


def page2():
    w = D.WORDS
    lead = P.title(w['next_label'], w['next_title'])
    def air(weight, least=24):
        return f'<div style="flex: {weight} 0 {least}px"></div>'
    blocks = lead + air(0.55) + steps() + air(1) + pay_split() + air(1) + ready_bar() + air(1) + terms()
    body = f'<div style="flex: 1; display: flex; flex-direction: column; padding: 24px {M}px 24px">{blocks}</div>'
    return P.page(head2() + body, 2, ' · GSTIN [GSTIN]', total=TOTAL)


# ---- page 3, a rough sketch (requests R84 and R85): what makes ST Green different from a low quote ----------------
# The optional page on the JSW ZAM structure, the stainless steel nuts and bolts, the installation and the service.
# Second sketch, after the SolarSquare brochure he shared (R85). What it does well, taken as ways of showing and not
# as words or pictures: one real photo of the structure with the points marked on it; the customer's own question as
# the heading; a side by side with the low-cost choice, our column marked. Everything said here is ST Green's own.
# A sketch to settle the flow and the words: the photo is a box until his own photo comes, and a line marked
# "to confirm" is a draft that waits for his yes. Nothing here is on a customer's quote yet.

CONFIRM = (f'<span style="font-size: 10.5px; font-weight: 600; color: {BROWN}; background: {PALE_GOLD}; border: 1px dashed {GOLD_LINE}; '
           f'border-radius: 99px; padding: 0 7px; line-height: 1.6; white-space: nowrap; margin-left: 6px">to confirm</span>')


def marked_photo():
    # One photo of our own structure, wide, with the points marked on it: a dot on the part and its words beside it.
    def mark(left, top, words, extra=''):
        return (f'<div style="position: absolute; left: {left}%; top: {top}%; display: flex; align-items: center; gap: 8px">'
                f'<span style="flex: none; width: 12px; height: 12px; border-radius: 50%; background: {GOLD}; box-shadow: 0 0 0 4px rgba(249, 178, 51, 0.3)"></span>'
                f'<span style="display: flex; align-items: center; gap: 8px; padding: 5px 12px; border-radius: 99px; background: #fff; '
                f'box-shadow: 0 3px 10px rgba(23, 35, 27, 0.14); font-size: 13.5px; font-weight: 600; color: {INK}; white-space: nowrap">{words}{extra}</span></div>')
    return (f'<div style="position: relative; height: 300px; border: 1.5px dashed #C3CEC5; border-radius: 16px; background: #F7F9F7">'
            f'<div style="position: absolute; left: 0; right: 0; bottom: 18px; text-align: center; font-size: 13px; color: {INK3}">'
            f'Photo: one of our own ZAM structures, taken from below, with a joint and its bolts in view</div>'
            + mark(7, 14, 'JSW ZAM coated steel', gold('25 year warranty', 12))
            + mark(47, 40, 'Stainless steel nuts and bolts')
            + mark(16, 62, '160 mm wide sections') + '</div>')


def side_by_side():
    # ST Green beside a low quote, row by row, our column marked. The marks are the tick and the cross of the app's 3D set.
    cols = 'grid-template-columns: 124px 1fr 1fr'
    rows = [
        ('Structure', 'JSW ZAM coated steel: a zinc, aluminium and magnesium coat that seals its own cut edges', False,
         'Plain GI or painted iron', False),
        ('Nuts and bolts', 'Stainless steel: no rust, and they still open after years', False, 'GI or iron bolts that rust', False),
        ('Installation', 'Our own trained team, and a second person checks it before handover', True, 'Hired labour, nobody checks', True),
        ('Service', 'Service from us for 5 years, and we handle the warranty claims', True, 'No service promise', True),
    ]
    out = (f'<div style="display: grid; {cols}">'
           f'<div style="padding: 12px 18px; background: #fff"></div>'
           f'<div style="padding: 12px 16px; background: {FOREST}">{cap("ST Green", "#FFFFFF", 11.5)}</div>'
           f'<div style="padding: 12px 16px; background: #EEF0EC">{cap("A low quote often has", INK2, 11.5)}</div></div>')
    for i, (what, ours, c1, theirs, c2) in enumerate(rows):
        line = f'border-top: 1px solid {LINE};' if i else ''
        out += (f'<div style="display: grid; {cols}; font-size: 14px; line-height: 1.45">'
                f'<div style="padding: 13px 18px; font-weight: 600; color: {INK}; {line}">{what}</div>'
                f'<div style="display: flex; gap: 10px; padding: 13px 16px; background: {SOFT}; color: {INK}; {line}">'
                f'<span style="flex: none; display: flex; margin-top: 1px">{P.ic("done", 20)}</span><span>{ours}{CONFIRM if c1 else ""}</span></div>'
                f'<div style="display: flex; gap: 10px; padding: 13px 16px; color: {INK2}; {line}">'
                f'<span style="flex: none; display: flex; margin-top: 1px">{P.ic("no", 20)}</span><span>{theirs}{CONFIRM if c2 else ""}</span></div></div>')
    return f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; background: #fff; {LIFT}">{out}</div>'


def page3_sketch():
    sketch = (f'<span style="font-size: 11px; font-weight: 600; letter-spacing: 0.1em; color: #fff; background: {INK2}; border-radius: 99px; '
              f'padding: 3px 11px">ROUGH SKETCH</span>')
    lead = P.title('Why ST Green', 'What holds your panels up for 25 years?', right=sketch)
    ask = (f'<div style="display: flex; align-items: center; gap: 14px; padding: 14px 18px; border-radius: 16px; background: {CREAM}; '
           f'border: 1px solid {CREAM_LINE}">{P.ic("search", 40)}<div><div style="font-size: 16px; font-weight: 600; color: {INK}">Comparing quotes?</div>'
           f'<div style="font-size: 14px; color: {INK2}">Ask each vendor what the structure and the nuts and bolts are made of.</div></div></div>')

    def air(weight, least=22):
        return f'<div style="flex: {weight} 0 {least}px"></div>'
    blocks = lead + air(0.6) + marked_photo() + air(1) + side_by_side() + air(1) + ask
    body = f'<div style="flex: 1; display: flex; flex-direction: column; padding: 24px {M}px 24px">{blocks}</div>'
    return P.page(head2() + body, 3, total=3)


PAGES = [('Simple1', page1), ('Simple1-C', page1_c), ('Simple2', page2)]


def build(sample='ongrid', out_name='simple', pages=None):
    from playwright.sync_api import sync_playwright
    B.local_assets()
    P.A['logo'] = 'file://' + os.path.join(B.REPO, 'design', 'stg-logo-s7.svg')   # the new logo, S7 (request R78)
    D.use(sample)
    out = os.path.join(B.BASE, out_name)
    os.makedirs(out, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        pages = pages or PAGES
        for name, fn in pages:
            path = os.path.join(out, name + '.html')
            open(path, 'w', encoding='utf-8').write(B.plain(name, fn()))
            pg = b.new_page(viewport={'width': P.W, 'height': P.H}, device_scale_factor=2)
            pg.goto('file://' + path)
            pg.wait_for_timeout(500)
            pg.screenshot(path=os.path.join(out, name + '.png'))
            for line in pg.evaluate(B.CHECK_JS.replace('HAS_FOOT', 'true')):
                print(f'{sample} {name}: {line}')
            pg.close()
        def sheet(name, cells, width):
            path = os.path.join(out, name + '.html')
            open(path, 'w', encoding='utf-8').write(B.plain(name, f'<div id="s" style="display: flex; gap: 36px; padding: 30px; '
                                                                 f'background: #F4F5F2; width: max-content; font-family: {P.FONT}">{cells}</div>'))
            pg = b.new_page(viewport={'width': width, 'height': 1100}, device_scale_factor=1)
            pg.goto('file://' + path)
            pg.wait_for_timeout(500)
            pg.locator('#s').screenshot(path=os.path.join(out, name + '.png'))
            pg.close()

        frame = f'display: block; border: 1px solid {LINE}; border-radius: 8px; box-shadow: 0 10px 30px rgba(23, 35, 27, 0.12)'
        if len(pages) >= len(PAGES):
            sheet('Simple-quote', ''.join(f'<img src="{n}.png" style="width: 680px; {frame}">' for n in ('Simple1', 'Simple2')), 1500)
        names = {'Simple1': 'Version A. Side by side', 'Simple1-C': 'Version C. The price inside the table'}
        sheet('Simple-versions', ''.join(f'<div><div style="font-size: 22px; font-weight: 600; color: {INK}; margin: 0 0 14px 4px">{names[k]}</div>'
                                         f'<img src="{k}.png" style="width: 680px; {frame}"></div>' for k in names), 1500)
        b.close()
    print('wrote', out)


if __name__ == '__main__':
    build(pages=PAGES + [('Sketch3', page3_sketch)])
    build('hybrid', 'simple-hybrid')
    build('commercial', 'simple-commercial', PAGES[:2])   # the front page only, in both versions
