# The simple quote (requests R74 and R75, 1 Dec 2026). R74: "simple and good looking; the table directly on the front
# page; the price even simpler; no art of yours; page 2 You book, we do the rest, and the paying scheme; no units on
# page 1". R75: "the six steps had icons before, put them back; no Paperwork row in the table, no AI slop; no warranty
# column; JSW is the make of the ZAM and the hot-dip structures; page 1 is flat and light, no contrast".
#   Page 1: the customer and his system on the deep green band; the parts as one table (the part, its make, its
#           specification, its quantity: the make first on every row); the warranties as one gold band; the price as
#           three lines with the total on deep green.
#   Page 2: the six steps with the app's approved 3D icons, how he pays us, Ready to book, the terms.
# Depth from colour and soft shadows: the green band, a green table head, rows that alternate, cards that lift off the
# page. Pictures only where they were approved: the logo, the step icons, the WhatsApp mark.
# python3 qsimple.py   writes the pages and a sheet of the two to QUOTE_OUT/simple (needs Chrome and Poppins).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import qbuild as B  # noqa: E402
import qdata as D  # noqa: E402
import qpages as P  # noqa: E402
from qpages import DEEP, FOREST, INK, INK2, LINE, M, SAMPLE, A, call_btn, wa_btn  # noqa: E402

PALE_GOLD, GOLD_LINE, BROWN, GOLD_WORD = '#FFF3D6', '#F0CF7E', '#6B4700', '#FFD98A'
ROW_TINT = '#F3F8F3'
LIFT = 'box-shadow: 0 1px 2px rgba(23, 35, 27, 0.06), 0 10px 26px rgba(23, 35, 27, 0.08)'
TOTAL = 2


def cap(text, color=INK2, size=11.5, extra=''):
    return (f'<div style="font-size: {size}px; font-weight: 600; letter-spacing: 0.1em; text-transform: uppercase; color: {color}; '
            f'line-height: 1.3; {extra}">{text}</div>')


def section(title, right=''):
    right = f'<div style="font-size: 13px; color: {INK2}">{right}</div>' if right else ''
    return (f'<div style="display: flex; align-items: baseline; justify-content: space-between; margin-bottom: 10px">'
            f'{cap(title, DEEP, 13)}{right}</div>')


def topbar():
    q = D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 26px {M}px 18px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar" style="height: 48px; width: auto; display: block">'
            f'<div style="text-align: right">'
            f'<div style="display: flex; justify-content: flex-end; align-items: center; gap: 8px">{SAMPLE}{cap("Quotation", FOREST, 12.5)}</div>'
            f'<div style="font-size: 20px; font-weight: 700; line-height: 1.25; margin-top: 2px; color: {INK}">{q["no"]}</div>'
            f'<div style="font-size: 13px; color: {INK2}">{q["date"]} · valid until {q["valid"]}</div></div></div>')


def who_band():
    # The customer and his system, white on the brand's deep green: the one strong block at the top of page 1.
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    kind = 'hybrid' if s.get('battery') else 'on-grid'
    chips = [c['discom'], f'{c["sanctioned_kw"]} kW load, {c["phase"]}', 'PM Surya Ghar subsidy']
    chip_row = ''.join(f'<span style="border: 1px solid rgba(255, 255, 255, 0.38); border-radius: 99px; padding: 4px 12px; font-size: 12.5px; '
                       f'font-weight: 500; color: #EAF6EA; white-space: nowrap">{x}</span>' for x in chips)
    return (f'<div style="position: relative; overflow: hidden; background: {DEEP}; padding: 22px {M}px 20px">'
            f'<div style="position: absolute; right: -80px; top: -120px; width: 380px; height: 380px; border-radius: 50%; background: #216725"></div>'
            f'<div style="position: absolute; right: -20px; top: -40px; width: 240px; height: 240px; border-radius: 50%; background: #287532"></div>'
            f'<div style="position: relative; display: flex; align-items: flex-end; justify-content: space-between; gap: 24px">'
            f'<div style="min-width: 0">{cap("Solar quote for", GOLD_WORD, 12.5)}'
            f'<div style="font-size: 30px; font-weight: 600; line-height: 1.2; color: #fff; margin-top: 6px; text-wrap: balance">{c["name"]}</div>'
            f'<div style="font-size: 15px; color: #CFE8D0; margin-top: 3px">{c["area"]}, {c["city"]}</div></div>'
            f'<div style="flex: none; text-align: right; color: #fff">'
            f'<div style="font-size: 52px; font-weight: 700; line-height: 1">{r["kw"]:g}<span style="font-size: 24px; font-weight: 600; margin-left: 6px">kW</span></div>'
            f'<div style="font-size: 14.5px; color: #CFE8D0; margin-top: 6px">{kind} rooftop solar</div></div></div>'
            f'<div style="position: relative; display: flex; flex-wrap: wrap; gap: 8px; margin-top: 14px">{chip_row}</div></div>')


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
    cols = 'grid-template-columns: 126px 154px 1fr 80px'
    head = ''.join(f'<div style="{al}">{cap(t, "#FFFFFF", 11.5)}</div>' for t, al in
                   (('Part', ''), ('Make', ''), ('Specification', ''), ('Qty', 'text-align: right')))
    out = f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 11px 18px; background: {DEEP}">{head}</div>'
    for i, (part, make, spec, qty) in enumerate(parts_rows()):
        tint = ROW_TINT if i % 2 else '#FFFFFF'
        out += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 10px 18px; background: {tint}; '
                f'font-size: 14px; line-height: 1.35">'
                f'<div style="color: {INK}; font-weight: 500">{part}</div>'
                f'<div style="color: {INK}; font-weight: 700">{make}</div>'
                f'<div style="color: {INK2}">{spec}</div>'
                f'<div style="color: {INK}; font-weight: 600; text-align: right; white-space: nowrap">{qty}</div></div>')
    return (f'<div>{section("What we install")}'
            f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; {LIFT}">{out}</div></div>')


def warranty_band():
    # The warranties that matter, out of the table (request R75): big years in one gold band.
    s = D.SYSTEM
    hybrid = s.get('battery') is not None
    inv_years = s['inverter_years'] if hybrid else 10   # Deye on-grid: 10 years up to 10 kW (requests R56, R68)
    cells = [('Solar panels', f'{s["panel_power_years"]} years', f'power; {s["panel_product_years"]} years product'),
             ('Inverter', f'{inv_years} years', f'{s["inverter_brand"]}\'s own warranty')]
    if s['structure_key'] == 'zam':
        cells.append(('Structure', '25 years', 'on the JSW ZAM structure'))
    body = ''.join(f'<div style="flex: 1; min-width: 0; padding: 0 18px; border-left: 1px solid {GOLD_LINE}">'
                   f'<div style="font-size: 13px; font-weight: 600; color: {BROWN}">{name}</div>'
                   f'<div style="font-size: 24px; font-weight: 700; line-height: 1.2; color: {INK}">{years}</div>'
                   f'<div style="font-size: 12.5px; color: {INK2}">{sub}</div></div>' for name, years, sub in cells)
    return (f'<div style="display: flex; align-items: center; padding: 14px 0 14px 20px; background: {PALE_GOLD}; border: 1px solid {GOLD_LINE}; '
            f'border-radius: 14px">'
            f'<div style="flex: none; width: 96px">{cap("Warranty", BROWN, 13)}</div>{body}</div>')


def price_block():
    # Three lines, the way a bill reads: the price, less the subsidy, and what it costs him, on deep green.
    r = D.work_out()
    off = f', after {D.inr(D.PRICE["discount"])} off' if D.PRICE.get('discount') else ''

    def line(words, sub, amount):
        return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 14px 20px; '
                f'border-bottom: 1px solid {LINE}; background: #fff">'
                f'<div><div style="font-size: 15px; font-weight: 600; color: {INK}">{words}</div>'
                f'<div style="font-size: 13px; color: {INK2}; margin-top: 1px">{sub}</div></div>'
                f'<div style="font-size: 20px; font-weight: 700; color: {INK}; white-space: nowrap">{amount}</div></div>')

    total = (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 16px 20px; background: {DEEP}">'
             f'<div style="font-size: 16px; font-weight: 600; color: #fff">Your cost after the subsidy</div>'
             f'<div style="font-size: 30px; font-weight: 700; color: {GOLD_WORD}; white-space: nowrap">{D.inr(r["net"])}</div></div>')
    body = (line('Price of the system', f'With GST, fitting and the net meter work{off}', D.inr(r['pay']))
            + line('Less: subsidy to your bank account', f'{D.inr(r["central"])} central and {D.inr(r["state"])} UP state, after the net meter is fitted',
                   D.inr(r['subsidy']))
            + total)
    return f'<div>{section("Your price")}<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; {LIFT}">{body}</div></div>'


def page1():
    return P.page(topbar() + who_band() + P.body(parts_table(), warranty_band(), price_block(), gap=20, top=22), 1, total=TOTAL)


# ---- page 2 ------------------------------------------------------------------------------------------------------

def steps():
    # The six steps as before, with the app's approved 3D icons (request R75), lifted off the page.
    return P.steps_grid(True).replace(f'border: 1px solid {LINE}; border-radius: 16px;', f'border: 1px solid {LINE}; border-radius: 16px; {LIFT};')


def pay_table():
    r = D.work_out()
    cols = 'grid-template-columns: 1fr 110px 170px'
    head = (f'<div style="display: grid; {cols}; column-gap: 14px; padding: 11px 20px; background: {DEEP}">'
            f'{cap("When", "#FFFFFF")}<div style="text-align: right">{cap("Share", "#FFFFFF")}</div>'
            f'<div style="text-align: right">{cap("Amount", "#FFFFFF")}</div></div>')
    rows = ''
    for i, (name, pct, amount, _) in enumerate(r['steps']):
        tint = ROW_TINT if i % 2 else '#FFFFFF'
        rows += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 13px 20px; background: {tint}">'
                 f'<div style="font-size: 15px; font-weight: 500; color: {INK}">{name}</div>'
                 f'<div style="text-align: right; font-size: 15px; color: {INK2}">{pct}%</div>'
                 f'<div style="text-align: right; font-size: 18px; font-weight: 700; color: {INK}">{D.inr(amount)}</div></div>')
    rows += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 13px 20px; background: {PALE_GOLD}; '
             f'border-top: 1px solid {GOLD_LINE}">'
             f'<div style="font-size: 15px; font-weight: 700; color: {INK}">Total</div>'
             f'<div style="text-align: right; font-size: 15px; font-weight: 700; color: {INK}">100%</div>'
             f'<div style="text-align: right; font-size: 18px; font-weight: 700; color: {INK}">{D.inr(r["pay"])}</div></div>')
    return (f'<div>{section("How you pay us", "UPI, bank transfer or cheque, with a receipt for each")}'
            f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden; {LIFT}">{head}{rows}</div></div>')


def ready_bar():
    e, w = D.EXEC, D.WORDS
    return (f'<div style="background: {DEEP}; color: #fff; border-radius: 16px; overflow: hidden; {LIFT}">'
            f'<div style="display: flex; align-items: center; gap: 14px; padding: 16px 16px 16px 20px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 13.5px; color: #CFE8D0">Call or WhatsApp {e["name"]}, your sales executive.</div></div>'
            f'{call_btn(False)}{wa_btn("#fff")}</div>'
            f'<div style="display: flex; gap: 12px; background: #174F1B; padding: 10px 20px 11px; font-size: 13.5px; color: #EAF6EA; white-space: nowrap">'
            f'<span style="font-weight: 600; color: {GOLD_WORD}">{w["papers_label"]}</span><span>{w["papers_line"]}</span></div></div>')


def terms():
    c, q = D.CUSTOMER, D.QUOTE
    return (f'<div style="font-size: 12px; color: {INK2}; line-height: 1.55">'
            f'<span style="font-weight: 600; color: {INK}">Terms.</span> This quote is valid until {q["valid"]}, for the system and the site '
            f'described in it. The subsidy is decided and paid by the government; we file the claim for you. {c["discom"]}\'s own fees for '
            f'a higher load or a name change are extra, as charged. Warranties are given by the makers, and we help you claim them.</div>')


def page2():
    w = D.WORDS
    lead = P.title(w['next_label'], w['next_title'], w['next_lead'])
    body = P.body(lead, steps(), pay_table(), ready_bar(), terms(), gap=24, top=24)
    return P.page(P.head() + body, 2, ' · GSTIN [GSTIN]', total=TOTAL)


PAGES = [('Simple1', page1), ('Simple2', page2)]


def build(sample='ongrid', out_name='simple'):
    from playwright.sync_api import sync_playwright
    B.local_assets()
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
