# The simple quote (request R74, 1 Dec 2026): "make it simple and good looking; for the front page go for the table
# directly; make the price thing even simpler; no art of yours; on the second page You book, we do the rest, and
# the paying scheme; don't count their units on the first page; keep the customer's name".
#   Page 1: who it is for and the system, the parts as one table (every row the same order: the part, its make or
#           type, then its specification, quantity and warranty), and the price as three plain lines.
#   Page 2: the six steps, how he pays us, the papers to keep ready, Ready to book, the terms.
# No pictures: the logo and the WhatsApp mark only. Tables and words, in the logo's green and gold.
# python3 qsimple.py   writes the pages and a sheet of the two to QUOTE_OUT/simple (needs Chrome and Poppins).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import qbuild as B  # noqa: E402
import qdata as D  # noqa: E402
import qpages as P  # noqa: E402
from qpages import CREAM, CREAM_LINE, DEEP, FOREST, INK, INK2, INK3, LINE, M, SAMPLE, SOFT, A, call_btn, wa_btn  # noqa: E402

PALE_GOLD, GOLD_LINE, BROWN = '#FFF3D6', '#F3D48A', '#6B4700'
TOTAL = 2


def cap(text, color=INK3, size=11.5, extra=''):
    return (f'<div style="font-size: {size}px; font-weight: 600; letter-spacing: 0.1em; text-transform: uppercase; color: {color}; '
            f'line-height: 1.3; {extra}">{text}</div>')


def section(title, right=''):
    right = f'<div style="font-size: 12.5px; color: {INK2}">{right}</div>' if right else ''
    return (f'<div style="display: flex; align-items: baseline; justify-content: space-between; margin-bottom: 10px">'
            f'{cap(title, FOREST, 12.5)}{right}</div>')


def topbar():
    q = D.QUOTE
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; padding: 30px {M}px 20px">'
            f'<img src="{A["logo"]}" alt="ST Green Solar" style="height: 46px; width: auto; display: block">'
            f'<div style="text-align: right">'
            f'<div style="display: flex; justify-content: flex-end; align-items: center; gap: 8px">{SAMPLE}{cap("Quotation", FOREST, 12.5)}</div>'
            f'<div style="font-size: 19px; font-weight: 600; line-height: 1.3; margin-top: 2px">{q["no"]}</div>'
            f'<div style="font-size: 12.5px; color: {INK2}">{q["date"]} · valid until {q["valid"]}</div></div></div>'
            f'<div style="height: 3px; margin: 0 {M}px; background: linear-gradient(90deg, {DEEP} 0%, {DEEP} 70%, #F9B233 70%, #F9B233 100%); '
            f'border-radius: 2px"></div>')


def who_block():
    c, s, r = D.CUSTOMER, D.SYSTEM, D.work_out()
    kind = s['kind'].lower()
    left = (f'<div style="flex: 1; min-width: 0; padding: 18px 20px">{cap("Prepared for")}'
            f'<div style="font-size: 23px; font-weight: 600; line-height: 1.25; margin-top: 6px; text-wrap: balance">{c["name"]}</div>'
            f'<div style="font-size: 14px; color: {INK2}; margin-top: 3px">{c["area"]}, {c["city"]}</div></div>')
    right = (f'<div style="flex: 1; min-width: 0; padding: 18px 20px; border-left: 1px solid {LINE}">{cap("Your system")}'
             f'<div style="font-size: 23px; font-weight: 600; line-height: 1.25; margin-top: 6px; color: {DEEP}">{r["kw"]:g} kW {kind}</div>'
             f'<div style="font-size: 14px; color: {INK2}; margin-top: 3px">{c["discom"]} · {c["sanctioned_kw"]} kW load, {c["phase"]}</div>'
             f'<div style="font-size: 14px; color: {INK2}">PM Surya Ghar subsidy</div></div>')
    return f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 14px">{left}{right}</div>'


def parts_rows():
    # Every row in one order: the part, then its make (or its type, where it has no make), then the specification,
    # the quantity and the warranty. The cables were the other way round before (request R74).
    s, c = D.SYSTEM, D.CUSTOMER
    sq = D.cable_sqmm(s['inverter_kw'], c['phase'])
    st = D.STRUCTURES[s['structure_key']]
    hybrid = s.get('battery') is not None
    rows = [
        ('Solar panels', s['panel_brand'], f'{s["panel_watt"]} W, {s["panel_cell"]}, DCR', str(s['panel_count']),
         f'{s["panel_power_years"]} yr power<br>{s["panel_product_years"]} yr product'),
        ('Inverter', s['inverter_brand'], f'{s["inverter_kw"]} kW {"hybrid" if hybrid else "on-grid"}, {c["phase"].replace(" phase", "")} phase', '1',
         f'{s["inverter_years"]} yr'),
    ]
    if hybrid:
        b = s['battery']
        rows.append(('Battery', b['brand'], f'{b["kwh"]} kWh, {b["kind"]}', '1', ''))
    rows += [
        ('Structure', st['long'].replace(' coated', ''), f'{st["width"]} wide, legs {s["structure_legs"]}' if st['width'] else f'legs {s["structure_legs"]}',
         '1 set', '25 yr' if s['structure_key'] == 'zam' else ''),
        ('Cables', 'Havells and Polycab', f'{sq} sq mm pure copper, AC and DC', 'As needed', ''),
        ('ACDB and DCDB', D.DB_BRANDS, 'Breakers and surge protection', '1 each', ''),
        ('Earthing', D.rod_words(s['earth_kind']).capitalize() + ' rods', f'{s["earth_m"]} m rods, lightning arrester', f'{s["earth_pits"]} pits', ''),
        ('Paperwork', 'Done by us', 'Portal registration, net meter, subsidy claim', '', ''),
    ]
    return rows


def parts_table():
    cols = 'grid-template-columns: 106px 146px 1fr 76px 100px'
    head = ''.join(f'<div style="{al}">{cap(t, INK3, 11)}</div>' for t, al in
                   (('Part', ''), ('Make', ''), ('Specification', ''), ('Qty', 'text-align: center'), ('Warranty', '')))
    out = (f'<div style="display: grid; {cols}; column-gap: 12px; align-items: center; padding: 10px 18px; background: {SOFT}; '
           f'border-bottom: 1px solid {LINE}">{head}</div>')
    rows = parts_rows()
    for i, (part, make, spec, qty, years) in enumerate(rows):
        edge = '' if i == len(rows) - 1 else f'border-bottom: 1px solid {LINE}; '
        out += (f'<div style="display: grid; {cols}; column-gap: 12px; align-items: center; padding: 10px 18px; {edge}font-size: 13.5px; line-height: 1.35">'
                f'<div style="color: {INK2}">{part}</div>'
                f'<div style="font-weight: 600">{make}</div>'
                f'<div style="color: {INK2}">{spec}</div>'
                f'<div style="text-align: center; color: {INK2}; white-space: nowrap">{qty}</div>'
                f'<div style="color: {INK2}; font-size: 12.5px">{years}</div></div>')
    return f'<div>{section("What we install")}<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden">{out}</div></div>'


def price_block():
    # Three plain lines, the way a bill reads: the price, less the subsidy, what it costs him (request R74).
    r = D.work_out()
    off = f', after {D.inr(D.PRICE["discount"])} off' if D.PRICE.get('discount') else ''

    def line(words, sub, amount, last=False):
        look = (f'background: {PALE_GOLD}; border-top: 1px solid {GOLD_LINE}' if last else f'border-bottom: 1px solid {LINE}')
        big = '26px' if last else '18px'
        return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 20px; padding: 13px 18px; {look}">'
                f'<div><div style="font-size: {15 if last else 14.5}px; font-weight: {600 if last else 500}; color: {INK}">{words}</div>'
                f'<div style="font-size: 12.5px; color: {INK2 if not last else BROWN}; margin-top: 1px">{sub}</div></div>'
                f'<div style="font-size: {big}; font-weight: {700 if last else 600}; white-space: nowrap">{amount}</div></div>')

    body = (line('Price of the system', f'With GST, fitting and the net meter work{off}', D.inr(r['pay']))
            + line('Less: subsidy to your bank account', f'{D.inr(r["central"])} central and {D.inr(r["state"])} UP state, '
                   'after the net meter is fitted', D.inr(r['subsidy']))
            + line('Your cost after the subsidy', 'What the system costs you in the end', D.inr(r['net']), last=True))
    return (f'<div>{section("Your price")}<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden">{body}</div></div>')


def exec_line():
    e = D.EXEC
    return (f'<div style="display: flex; align-items: center; gap: 14px; padding: 14px 16px 14px 20px; background: {CREAM}; '
            f'border: 1px solid {CREAM_LINE}; border-radius: 14px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 12.5px; color: {INK2}">Your sales executive</div>'
            f'<div style="font-size: 17px; font-weight: 600; line-height: 1.3">{e["name"]}</div></div>{call_btn()}{wa_btn(CREAM_LINE)}</div>')


def page1():
    return P.page(topbar() + P.body(who_block(), parts_table(), price_block(), gap=26, top=26), 1, total=TOTAL)


# ---- page 2 ------------------------------------------------------------------------------------------------------

def steps():
    c = D.CUSTOMER
    who = {'you': ('You', PALE_GOLD, BROWN), 'us': ('ST Green', '#DDEFDE', DEEP), 'out': (None, '#E3ECF8', '#1D4A86')}
    items = [
        ('you', 'You book', 'Pay the booking amount. It counts in your first payment.'),
        ('us', 'Registration', 'We register your home on the PM Surya Ghar portal.'),
        ('out', 'Approval', f'We apply to {c["discom"]} for you. Load or name changes happen here.'),
        ('us', 'Installation', 'The material reaches your home and our team fits it.'),
        ('out', 'Net meter', 'The net meter is fitted and your system is switched on.'),
        ('gov', 'Subsidy', 'We file the claim. The money comes to your bank account.'),
    ]
    cards = ''
    for n, (k, name, text) in enumerate(items, 1):
        label, bg, fg = ('Government', '#E3ECF8', '#1D4A86') if k == 'gov' else who[k]
        label = label or c['discom']
        cards += (f'<div style="border: 1px solid {LINE}; border-radius: 14px; padding: 13px 15px 14px">'
                  f'<div style="display: flex; align-items: center; justify-content: space-between">'
                  f'<div style="width: 28px; height: 28px; border-radius: 50%; background: {FOREST}; color: #fff; font-size: 14px; '
                  f'font-weight: 600; display: flex; align-items: center; justify-content: center">{n}</div>'
                  f'<span style="background: {bg}; color: {fg}; font-size: 11.5px; font-weight: 600; border-radius: 99px; padding: 3px 10px">{label}</span></div>'
                  f'<div style="font-size: 16px; font-weight: 600; margin-top: 10px">{name}</div>'
                  f'<div style="font-size: 13px; color: {INK2}; line-height: 1.45; margin-top: 2px">{text}</div></div>')
    return f'<div style="display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 12px">{cards}</div>'


def pay_table():
    r = D.work_out()
    cols = 'grid-template-columns: 1fr 90px 150px'
    head = (f'<div style="display: grid; {cols}; column-gap: 14px; padding: 10px 18px; background: {SOFT}; border-bottom: 1px solid {LINE}">'
            f'{cap("When", INK3, 11)}<div style="text-align: right">{cap("Share", INK3, 11)}</div>'
            f'<div style="text-align: right">{cap("Amount", INK3, 11)}</div></div>')
    rows = ''
    for name, pct, amount, note in r['steps']:
        rows += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 10px 18px; border-bottom: 1px solid {LINE}">'
                 f'<div><div style="font-size: 14.5px; font-weight: 500">{name}</div><div style="font-size: 12.5px; color: {INK2}">{note}</div></div>'
                 f'<div style="text-align: right; font-size: 14.5px; color: {INK2}">{pct}%</div>'
                 f'<div style="text-align: right; font-size: 17px; font-weight: 600">{D.inr(amount)}</div></div>')
    rows += (f'<div style="display: grid; {cols}; column-gap: 14px; align-items: center; padding: 10px 18px; background: {SOFT}">'
             f'<div style="font-size: 14.5px; font-weight: 600">Total</div><div style="text-align: right; font-size: 14.5px; font-weight: 600">100%</div>'
             f'<div style="text-align: right; font-size: 17px; font-weight: 700">{D.inr(r["pay"])}</div></div>')
    return (f'<div>{section("How you pay us", "UPI, bank transfer or cheque, with a receipt for each")}'
            f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden">{head}{rows}</div></div>')


def ready_bar():
    e, w = D.EXEC, D.WORDS
    return (f'<div style="background: {DEEP}; color: #fff; border-radius: 16px; overflow: hidden">'
            f'<div style="display: flex; align-items: center; gap: 14px; padding: 16px 16px 16px 20px">'
            f'<div style="flex: 1; min-width: 0"><div style="font-size: 20px; font-weight: 600; line-height: 1.25">Ready to book?</div>'
            f'<div style="font-size: 13.5px; color: #CFE8D0">Call or WhatsApp {e["name"]}, your sales executive.</div></div>'
            f'{call_btn(False)}{wa_btn("#fff")}</div>'
            f'<div style="display: flex; gap: 12px; background: #174F1B; padding: 10px 20px 11px; font-size: 13.5px; color: #EAF6EA; white-space: nowrap">'
            f'<span style="font-weight: 600; color: #FFD98A">{w["papers_label"]}</span><span>{w["papers_line"]}</span></div></div>')


def terms():
    c, q = D.CUSTOMER, D.QUOTE
    return (f'<div style="font-size: 12px; color: {INK3}; line-height: 1.55">'
            f'<span style="font-weight: 600; color: {INK2}">Terms.</span> This quote is valid until {q["valid"]}, for the system and the site '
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
