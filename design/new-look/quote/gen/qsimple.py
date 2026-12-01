# The simple quote (requests R74, R75 and R76, 1 Dec 2026). R74: "simple and good looking; the table directly on the
# front page; the price even simpler; no art of yours; page 2 You book, we do the rest, and the paying scheme; no units
# on page 1". R75: "the six steps had icons before, put them back; no Paperwork row in the table, no AI slop; no
# warranty column; JSW is the make of the ZAM and the hot-dip structures; page 1 is flat and light, no contrast".
# R76: "keep the table and the warranty; the price needs a new, smart and simple way; the header is too green and
# cluttered". R77: "the table a little more spacious; the warranty smaller and less cluttered; rework the price and use
# the room left at the bottom of page 1; How you pay us in percentages, not amounts; the contact is the executive on
# the lead, else Anjali's number; no Keep ready line; no AI slop". R78: "the bank line under the price is AI slop;
# redesign the price; the person picture beside the contact, anyone picked in the quote form or the office number;
# residential or commercial subtly under the system; the new logo with our whole name". R79: "is this green from our
# Sunlit design? use our Sunlit green; the price smaller, a fresh concept; why did you touch the cards of page 2". R80:
# "keep the price simple, not a pie chart; redesign the warranty, it looks ugly".
#   Page 1: the customer's name and his system in dark type on white, with the app's 3D house; the parts as one table
#           (the part, its make, its specification, its quantity); the warranties as a plain row of years; the price
#           as two big figures with plain words under them: what he pays us, and his real cost in green.
#   Page 2: the six steps with the app's approved 3D icons, how he pays us as three shares of one bar, Ready to book
#           with the person picked in the quote form (his picture, name and number) or the office number, the terms.
# Depth from soft shadows and the 3D pictures, contrast from dark type; green only where it means something, and it is
# Sunlit's green as the app draws it (app/lib/core/theme/tokens.dart), not the logo's (request R79).
# Pictures only where they were approved: the new S7 logo, the 3D house, the step icons, the sales executive, the
# WhatsApp mark.
# python3 qsimple.py   writes the pages and a sheet of the two to QUOTE_OUT/simple (needs Chrome and Poppins).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import qbuild as B  # noqa: E402
import qdata as D  # noqa: E402
import qpages as P  # noqa: E402
from urllib.parse import quote as urlquote  # noqa: E402

from qpages import INK, INK2, INK3, LINE, M, SAMPLE, A  # noqa: E402

# Sunlit's green and its tints, as the app draws them (app/lib/core/theme/tokens.dart: tint, tintDark, mint, mint2,
# gold, goldSoft, goldInk), so the quote and the app are one green (request R79). The logo keeps its own colours.
GREEN, GREEN_DARK, MINT, MINT2 = '#1F6B3A', '#17542D', '#E5F0E8', '#F0F6F1'
GOLD, PALE_GOLD, GOLD_LINE, BROWN = '#F9B233', '#FFF4DB', '#F0CF7E', '#7A4B00'
ON_GREEN = '#DCEBE0'   # quiet words on the green
ROW_TINT = MINT2
LIFT = 'box-shadow: 0 1px 2px rgba(23, 35, 27, 0.06), 0 10px 26px rgba(23, 35, 27, 0.08)'
TOTAL = 2
GAP1 = 34   # the air between the blocks of page 1


def cap(text, color=INK2, size=11.5, extra=''):
    return (f'<div style="font-size: {size}px; font-weight: 600; letter-spacing: 0.1em; text-transform: uppercase; color: {color}; '
            f'line-height: 1.3; {extra}">{text}</div>')


def section(title, right=''):
    right = f'<div style="font-size: 13px; color: {INK2}">{right}</div>' if right else ''
    return (f'<div style="display: flex; align-items: baseline; justify-content: space-between; margin-bottom: 10px">'
            f'{cap(title, GREEN, 13)}{right}</div>')


def topbar():
    q = D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 26px {M}px 14px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar Energy" style="height: 80px; width: auto; display: block">'
            f'<div style="text-align: right">'
            f'<div style="display: flex; justify-content: flex-end; align-items: center; gap: 8px">{SAMPLE}{cap("Quotation", INK2, 12.5)}</div>'
            f'<div style="font-size: 20px; font-weight: 700; line-height: 1.25; margin-top: 2px; color: {INK}">{q["no"]}</div>'
            f'<div style="font-size: 13px; color: {INK2}">{q["date"]} · valid until {q["valid"]}</div></div></div>')


def who_row():
    # The customer and his system in dark type on white (request R76: the green band was too much): his name and
    # where he lives, and the size of the system beside the app's 3D house. No labels and no chips.
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    kind = 'Hybrid' if s.get('battery') else 'On-grid'
    size = 30 if len(c['name']) <= 24 else 26
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 10px 0 26px; '
            f'border-bottom: 1px solid {LINE}">'
            f'<div style="min-width: 0">'
            f'<div style="font-size: {size}px; font-weight: 600; line-height: 1.2; letter-spacing: -0.01em; color: {INK}; text-wrap: balance">{c["name"]}</div>'
            f'<div style="font-size: 15px; color: {INK2}; margin-top: 4px">{c["area"]}, {c["city"]}</div></div>'
            f'<div style="flex: none; display: flex; align-items: center; gap: 12px">{P.ic("house", 78)}'
            f'<div><div style="font-size: 42px; font-weight: 700; line-height: 1; letter-spacing: -0.01em; color: {GREEN}">{r["kw"]:g}'
            f'<span style="font-size: 19px; font-weight: 600; margin-left: 5px">kW</span></div>'
            f'<div style="font-size: 13.5px; color: {INK2}; margin-top: 6px">{kind} rooftop solar</div>'
            f'<div style="font-size: 12.5px; color: {INK3}; margin-top: 1px">{s.get("segment", "Residential")}</div></div></div></div>')


def structure_row():
    s = D.SYSTEM
    st = D.STRUCTURES[s['structure_key']]
    size = f'{st["width"]} wide, legs {s["structure_legs"]}' if st['width'] else f'legs {s["structure_legs"]}'
    return ('Structure', 'JSW', f'{st["long"]}, {size}', '1 set')


def parts_rows():
    # Every row in one order: the part, its make (the material where a part has no make), the specification and the
    # quantity. Only the things we fit: the paperwork is a service, not a part, and it is in the steps on page 2.
    s, c = D.SYSTEM, D.CUSTOMER
    sq = D.cable_sqmm(s['inverter_kw'], c['phase'])
    hybrid = s.get('battery') is not None
    rows = [
        ('Solar panels', s['panel_brand'], f'{s["panel_watt"]} W, {s["panel_cell"]}, DCR', str(s['panel_count'])),
        ('Inverter', s['inverter_brand'], f'{s["inverter_kw"]} kW {"hybrid" if hybrid else "on-grid"}, {c["phase"]}', '1'),
    ]
    if hybrid:
        b = s['battery']
        rows.append(('Battery', b['brand'], f'{b["kwh"]} kWh, {b["kind"]}', '1'))
    rows += [
        structure_row(),
        ('Cables', 'Havells and Polycab', f'{sq} sq mm pure copper, AC and DC', 'As needed'),
        ('ACDB and DCDB', D.DB_BRANDS, 'Breakers and surge protection', '1 each'),
        ('Earthing', D.rod_words(s['earth_kind']).capitalize(), f'{s["earth_m"]} m rods, lightning arrester', f'{s["earth_pits"]} pits'),
    ]
    return rows


def parts_table():
    cols = 'grid-template-columns: 120px 158px 1fr 80px'
    head = ''.join(f'<div style="{al}">{cap(t, "#FFFFFF", 11.5)}</div>' for t, al in
                   (('Part', ''), ('Make', ''), ('Specification', ''), ('Qty', 'text-align: right')))
    out = f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 14px 18px; background: {GREEN}">{head}</div>'
    for i, (part, make, spec, qty) in enumerate(parts_rows()):
        tint = ROW_TINT if i % 2 else '#FFFFFF'
        out += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 16px 18px; background: {tint}; '
                f'font-size: 14.5px; line-height: 1.35">'
                f'<div style="color: {INK}; font-weight: 500">{part}</div>'
                f'<div style="color: {INK}; font-weight: 700">{make}</div>'
                f'<div style="color: {INK2}">{spec}</div>'
                f'<div style="color: {INK}; font-weight: 600; text-align: right; white-space: nowrap">{qty}</div></div>')
    return (f'<div>{section("What we install")}'
            f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; {LIFT}">{out}</div></div>')


def warranty_row():
    # The warranties, redesigned (request R80: the gold band looked ugly): a caption like the other sections, then the
    # years in a row, each with a short label, on white. No band, no lines, no box.
    s = D.SYSTEM
    hybrid = s.get('battery') is not None
    inv_years = s['inverter_years'] if hybrid else 10   # Deye on-grid: 10 years up to 10 kW (requests R56, R68)
    cells = [('Panel performance', s['panel_power_years']), ('Panel product', s['panel_product_years']), ('Inverter', inv_years)]
    if s['structure_key'] == 'zam':
        cells.append(('JSW ZAM structure', 25))
    items = ''.join(f'<div style="flex: 1; min-width: 0">'
                    f'<div style="font-size: 24px; font-weight: 700; line-height: 1.2; color: {INK}; white-space: nowrap">{years} years</div>'
                    f'<div style="font-size: 13.5px; color: {INK2}; margin-top: 2px; white-space: nowrap">{name}</div></div>' for name, years in cells)
    return f'<div>{section("Warranty")}<div style="display: flex; gap: 18px; padding: 0 2px">{items}</div></div>'


def price_simple():
    # The price kept simple (request R80: not a chart): two big figures with plain words under them, in one white card.
    # On the left what he pays us; on the right, in Sunlit green, what the system really costs him, with the subsidy that
    # makes the difference named in its words.
    r = D.work_out()
    pay, sub, net = D.inr(r['pay']), D.inr(r['subsidy']), D.inr(r['net'])
    off = D.PRICE.get('discount')
    tag = (f'<span style="font-size: 12px; font-weight: 600; color: {BROWN}; background: {PALE_GOLD}; border: 1px solid {GOLD_LINE}; '
           f'border-radius: 99px; padding: 0 9px; line-height: 1.6; white-space: nowrap">{D.inr(off)} off</span>') if off else ''
    size = P.fit_size([pay, net], 220, 36)

    def half(figure, colour, words, extra='', rule=''):
        return (f'<div style="flex: 1; min-width: 0; padding: 24px 26px 25px; {rule}">'
                f'<div style="display: flex; align-items: center; gap: 10px"><span style="font-size: {size}px; font-weight: 700; line-height: 1.15; '
                f'color: {colour}; white-space: nowrap">{figure}</span>{extra}</div>'
                f'<div style="font-size: 13.5px; line-height: 1.45; color: {INK2}; margin-top: 6px; text-wrap: balance">{words}</div></div>')

    body = (half(pay, INK, 'You pay us, with GST, fitting and the net meter work', tag)
            + half(net, GREEN, f'Your real cost, after the {sub} subsidy comes back to your bank', rule=f'border-left: 1px solid {LINE}'))
    return (f'<div>{section("Your price")}'
            f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 16px; background: #fff; {LIFT}">{body}</div></div>')


def fill(*blocks, least=22, top=4, bottom=24):
    # A page body that takes the room down to the footer and shares it between its blocks, at least "least" apart.
    return (f'<div style="flex: 1; display: flex; flex-direction: column; justify-content: space-between; gap: {least}px; '
            f'padding: {top}px {M}px {bottom}px">{"".join(blocks)}</div>')


def sunlit(html):
    # The parts that qpages draws in the logo's green, in Sunlit's green as the app draws it (request R79): the step
    # numbers, the ST Green tag on a step, the gold tags (You, SAMPLE) and the company's name in the footer. The 3D
    # pictures and the logo keep their own colours, so only these exact styles change.
    for a, b in (('background: #2E7D32; color: #fff; font-size: 14px', f'background: {GREEN}; color: #fff; font-size: 14px'),
                 ('color: #1B5E20; background: #DDEFDE', f'color: {GREEN}; background: {MINT}'),
                 ('color: #6B4700; background: #FFF3D6', f'color: {BROWN}; background: {PALE_GOLD}'),
                 ('<span style="font-weight: 600; color: #2E7D32">', f'<span style="font-weight: 600; color: {GREEN}">')):
        html = html.replace(a, b)
    return html


def page1():
    return sunlit(P.page(topbar() + fill(who_row(), parts_table(), warranty_row(), price_simple(), least=20), 1, total=TOTAL))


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


def pay_split():
    # How he pays us, in shares only (request R77: percentages, not amounts): one bar cut into the three payments, each
    # as wide as its share, the share inside and when it is due under it. Nothing else.
    r = D.work_out()
    tints = [MINT2, MINT, '#D3E6D9']
    segs, names = '', ''
    for i, (name, pct, _, _) in enumerate(r['steps']):
        gap = 'margin-left: 4px;' if i else ''
        last = i == len(r['steps']) - 1
        segs += (f'<div style="flex: {pct}; {gap} display: flex; align-items: center; justify-content: {"flex-end" if last else "flex-start"}; '
                 f'padding: 0 18px; background: {tints[i]}; font-size: 26px; font-weight: 700; color: {GREEN}">{pct}%</div>')
        names += (f'<div style="flex: {pct}; {gap} display: flex; justify-content: {"flex-end" if last else "flex-start"}; '
                  f'padding: 0 18px; font-size: 14px; font-weight: 600; color: {INK}; white-space: nowrap">{name}</div>')
    return (f'<div>{section("How you pay us", "UPI, bank transfer or cheque")}'
            f'<div style="display: flex; height: 62px; border-radius: 14px; overflow: hidden">{segs}</div>'
            f'<div style="display: flex; margin-top: 8px">{names}</div></div>')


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
    call = (f'<a href="{tel}" style="flex: none; display: flex; align-items: center; gap: 8px; background: #fff; color: {GREEN}; '
            f'text-decoration: none; font-size: 15px; font-weight: 600; border-radius: 12px; padding: 11px 18px; line-height: 1.3">{P.PHONE}Call</a>')
    chat = (f'<a href="{wa}" style="flex: none; display: flex; align-items: center; gap: 8px; background: #fff; color: {INK}; '
            f'text-decoration: none; font-size: 15px; font-weight: 600; border-radius: 12px; padding: 7px 16px 7px 9px; line-height: 1.3">'
            f'<img src="{A["wa"]}" alt="" style="width: 28px; height: 28px; display: block">WhatsApp</a>')
    return (f'<div style="display: flex; align-items: center; gap: 14px; padding: 16px 18px; border-radius: 16px; color: #fff; '
            f'background: {GREEN}; {LIFT}">{face}'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 14px; color: {ON_GREEN}; margin-top: 2px">{k["who"]} · '
            f'<span style="font-weight: 600; color: #fff; white-space: nowrap">{k["phone"]}</span></div></div>{call}{chat}</div>')


def terms():
    c, q = D.CUSTOMER, D.QUOTE
    return (f'<div style="font-size: 12px; color: {INK2}; line-height: 1.55">'
            f'<span style="font-weight: 600; color: {INK}">Terms.</span> This quote is valid until {q["valid"]}, for the system and the site '
            f'described in it. The subsidy is decided and paid by the government; we file the claim for you. {c["discom"]}\'s own fees for '
            f'a higher load or a name change are extra, as charged. Warranties are given by the makers, and we help you claim them.</div>')


def page2():
    w = D.WORDS
    lead = P.title(w['next_label'], w['next_title'], w['next_lead'])
    body = fill(lead, steps(), pay_split(), ready_bar(), terms(), least=26, top=24)
    return sunlit(P.page(head2() + body, 2, ' · GSTIN [GSTIN]', total=TOTAL))


PAGES = [('Simple1', page1), ('Simple2', page2)]


def build(sample='ongrid', out_name='simple'):
    from playwright.sync_api import sync_playwright
    B.local_assets()
    P.A['logo'] = 'file://' + os.path.join(B.REPO, 'design', 'stg-logo-s7.svg')   # the new logo, S7 (request R78)
    D.use(sample)
    out = os.path.join(B.BASE, out_name)
    os.makedirs(out, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        for name, fn in PAGES:
            path = os.path.join(out, name + '.html')
            open(path, 'w', encoding='utf-8').write(B.plain(name, fn()))
            pg = b.new_page(viewport={'width': P.W, 'height': P.H}, device_scale_factor=2)
            pg.goto('file://' + path)
            pg.wait_for_timeout(500)
            pg.screenshot(path=os.path.join(out, name + '.png'))
            for line in pg.evaluate(B.CHECK_JS.replace('HAS_FOOT', 'true')):
                print(f'{sample} {name}: {line}')
            pg.close()
        cells = ''.join(f'<img src="{n}.png" style="width: 680px; display: block; border: 1px solid {LINE}; border-radius: 8px; '
                        f'box-shadow: 0 10px 30px rgba(23, 35, 27, 0.12)">' for n, _ in PAGES)
        sheet = os.path.join(out, 'sheet.html')
        open(sheet, 'w', encoding='utf-8').write(B.plain('sheet', f'<div id="s" style="display: flex; gap: 36px; padding: 30px; '
                                                                    f'background: #F4F5F2; width: max-content">{cells}</div>'))
        pg = b.new_page(viewport={'width': 1500, 'height': 1100}, device_scale_factor=1)
        pg.goto('file://' + sheet)
        pg.wait_for_timeout(500)
        pg.locator('#s').screenshot(path=os.path.join(out, 'Simple-quote.png'))
        b.close()
    print('wrote', out)


if __name__ == '__main__':
    build()
    build('hybrid', 'simple-hybrid')
