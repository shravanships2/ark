# The front page of the quote, drawn again (request R73, note 108): "on the first page there is a lot to digest,
# like the price and all on the face". Three options for Bharat's pick, in Sunlit (the 3D pictures lit from the top
# left, the logo's colours, calm white cards, big figures with plain words, one job at a time):
#   1  Sunlit cover: a white page, the house in the sun, the system and the bill it saves; no price. The price gets
#      a page of its own, page 2 (the short quote then has 4 pages, one job each).
#   2  Green cover: today's green band, calmer: the name, the system, the bill it saves; no price (page 2 as in 1).
#   3  One price: the green band with one figure of money, the net cost, and one quiet line; the short quote stays
#      3 pages and the full split of the price moves to page 3, beside How you pay us.
# python3 qcover.py   writes the pages and a sheet of the three to QUOTE_OUT/cover (needs Chrome and Poppins).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import qbuild as B  # noqa: E402
import qdata as D  # noqa: E402
import qpages as P  # noqa: E402
from qpages import (CREAM, CREAM_LINE, DEEP, FOREST, GOLD, INK, INK2, INK3, LINE, M, SAMPLE, SOFT, A, cap, call_btn, ic,  # noqa: E402
                    wa_btn)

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
    return (f'<div>{cap("Solar proposal for", word)}'
            f'<div style="font-size: {size}px; font-weight: 600; line-height: 1.12; margin-top: 7px; color: {color}">{c["name"]}</div>'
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


# ---- 1: Sunlit cover -------------------------------------------------------------------------------------------------

def cover_white(total=4):
    s, r = D.SYSTEM, D.work_out()
    hero = (f'<div style="position: relative; margin: 2px {M}px 0; height: 470px; border-radius: 28px; overflow: hidden; '
            f'background: linear-gradient(180deg, #FFF3D2 0%, #FFFBED 46%, #F3F8F1 100%)">'
            f'<div style="position: absolute; right: -60px; top: -110px; width: 520px; height: 520px; border-radius: 50%; '
            f'background: radial-gradient(circle, rgba(249, 178, 51, 0.5) 0%, rgba(249, 178, 51, 0.16) 42%, rgba(249, 178, 51, 0) 70%)"></div>'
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
    return P.page(topbar() + hero + P.body(name_block(), band, gap=26, top=32) + bottom(exec_strip()), 1, total=total)


# ---- 2: Green cover --------------------------------------------------------------------------------------------------

def green_band(height, inner_bottom):
    return (f'<div style="position: relative; flex: none; height: {height}px; background: {DEEP}; overflow: hidden">'
            f'<div style="position: absolute; right: -90px; top: -60px; width: 520px; height: 520px; border-radius: 50%; background: #216725"></div>'
            f'<div style="position: absolute; right: -10px; top: 30px; width: 360px; height: 360px; border-radius: 50%; background: #287532"></div>'
            f'{inner_bottom}</div>')


def cover_green(total=4):
    s, r = D.SYSTEM, D.work_out()
    inner = (f'<div style="position: absolute; right: 36px; top: 96px">{ic("house", 340)}</div>'
             f'<div style="position: absolute; left: {M}px; top: 44px; width: 470px">{name_block(True, 470)}</div>'
             f'<div style="position: absolute; left: {M}px; bottom: 100px">'
             f'<div style="display: flex; align-items: flex-end; gap: 14px; color: #fff">'
             f'<div style="font-size: 76px; font-weight: 700; line-height: 0.92; white-space: nowrap">{r["kw"]:g}'
             f'<span style="font-size: 32px; font-weight: 600; margin-left: 7px">kW</span></div>'
             f'<div style="padding-bottom: 2px"><div style="font-size: 19px; font-weight: 600; line-height: 1.25">rooftop solar</div>'
             f'<div style="font-size: 14.5px; color: #CFE8D0">{s["kind_line"]}</div></div></div>'
             f'<div style="display: inline-flex; align-items: center; gap: 8px; margin-top: 18px; border: 1px solid rgba(255, 255, 255, 0.4); '
             f'border-radius: 99px; padding: 5px 14px 5px 7px">{ic("shield", 24)}'
             f'<span style="font-size: 13px; font-weight: 500; color: #EAF6EA">PM Surya Ghar, with the subsidy</span></div></div>')
    card = (f'<div style="position: relative; margin: -64px {M}px 0; background: #fff; border: 1px solid {LINE}; border-radius: 22px; '
            f'padding: 20px 22px; display: flex; align-items: center; gap: 18px">'
            f'<div style="flex: none">{ic("coin", 64)}</div>'
            f'<div style="flex: 1; min-width: 0">{cap("Your monthly bill", INK3, 12)}{bill_figure(50)}'
            f'<div style="font-size: 14.5px; color: {INK2}; margin-top: 4px">about, after solar. An estimate, not a guarantee</div></div></div>')
    return P.page(topbar() + green_band(620, inner) + card + bottom(exec_strip()), 1, total=total)


# ---- 3: One price ----------------------------------------------------------------------------------------------------

def cover_one_price(total=3):
    s, r = D.SYSTEM, D.work_out()
    back, _ = D.years_months(r['payback'])
    inner = (f'<div style="position: absolute; right: 36px; top: 80px">{ic("house", 330)}</div>'
             f'<div style="position: absolute; left: {M}px; top: 44px; width: 470px">{name_block(True, 470)}</div>'
             f'<div style="position: absolute; left: {M}px; bottom: 96px">'
             f'<div style="display: flex; align-items: flex-end; gap: 14px; color: #fff">'
             f'<div style="font-size: 72px; font-weight: 700; line-height: 0.92; white-space: nowrap">{r["kw"]:g}'
             f'<span style="font-size: 30px; font-weight: 600; margin-left: 7px">kW</span></div>'
             f'<div style="padding-bottom: 2px"><div style="font-size: 18px; font-weight: 600; line-height: 1.25">rooftop solar</div>'
             f'<div style="font-size: 14.5px; color: #CFE8D0">{s["kind_line"]}</div></div></div>'
             f'<div style="display: inline-flex; align-items: center; gap: 8px; margin-top: 18px; border: 1px solid rgba(255, 255, 255, 0.4); '
             f'border-radius: 99px; padding: 5px 14px 5px 7px">{ic("shield", 24)}'
             f'<span style="font-size: 13px; font-weight: 500; color: #EAF6EA">PM Surya Ghar, with the subsidy</span></div></div>')
    card = (f'<div style="position: relative; margin: -60px {M}px 0; background: #fff; border: 1px solid {LINE}; border-radius: 22px; '
            f'padding: 16px; display: flex; align-items: stretch; gap: 18px">'
            f'<div style="flex: none; background: {GOLD}; border-radius: 16px; padding: 16px 20px 15px; min-width: 250px">'
            f'<div style="font-size: 12px; font-weight: 600; letter-spacing: 0.06em; text-transform: uppercase">Your net cost</div>'
            f'<div style="font-size: 44px; font-weight: 700; line-height: 1.1; margin-top: 4px; white-space: nowrap">{D.inr(r["net"])}</div>'
            f'<div style="font-size: 13.5px; margin-top: 2px">after the subsidy reaches your bank</div></div>'
            f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; justify-content: center; gap: 10px; font-size: 14.5px; '
            f'color: {INK2}; line-height: 1.45">'
            f'<div><span style="font-weight: 600; color: {INK}">{D.inr(r["pay"])}</span> with GST and fitting, less '
            f'<span style="font-weight: 600; color: {INK}">{D.inr(r["subsidy"])}</span> the government pays into your bank</div>'
            f'<div style="height: 1px; background: {LINE}"></div>'
            f'<div>Saves about <span style="font-weight: 600; color: {INK}">{D.inr(r["save_month"])} a month</span>, so it pays for itself in about '
            f'<span style="font-weight: 600; color: {INK}">{back}</span></div></div></div>')
    return P.page(topbar() + green_band(600, inner) + card + bottom(exec_strip()), 1, total=total)


# ---- with 1 or 2: page 2, the price ----------------------------------------------------------------------------------

def price_page(total=4):
    c, r, w = D.CUSTOMER, D.work_out(), D.WORDS
    money = P.fit_size([D.inr(r['pay']), D.inr(r['subsidy']), D.inr(r['net'])], 168, 34)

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
        size = P.fit_size([big], 186 - (len(unit) * 15 * 0.56 + 7 if unit else 0), 32)
        return (f'<div style="flex: 1; min-width: 0; background: {SOFT}; border-radius: 16px; padding: 18px 18px 17px">'
                f'<div style="display: flex; align-items: center; gap: 10px">{ic(icon, 44)}'
                f'<div style="font-size: 14.5px; color: {INK2}; line-height: 1.3">{label}</div></div>'
                f'<div style="font-size: {size}px; font-weight: 700; line-height: 1.2; margin-top: 10px; white-space: nowrap">{big}'
                f'<span style="font-size: 15px; font-weight: 500; color: {INK2}"> {unit}</span></div>'
                f'<div style="font-size: 13.5px; color: {INK3}; margin-top: 1px">{sub}</div></div>')

    back, _ = D.years_months(r['payback'])
    ests = (f'<div><div style="display: flex; align-items: center; justify-content: space-between; margin-bottom: 12px">'
            f'{cap("What it does for you")}{P.EST}</div><div style="display: flex; gap: 14px">'
            + est('coin', 'Saves about', D.inr(r['save_month']), 'a month', f'on your {D.inr(c["bill"])} bill')
            + est('calendar', 'Pays for itself in about', back, '', 'then the savings are yours')
            + est('sun', 'Makes about', D.num(round(r['year_units'], -1)), 'units', f'a year, about {r["day_units"]:.1f} a day')
            + '</div></div>')
    s = D.SYSTEM

    def spec(label, main, sub, last=False):
        edge = '' if last else f'border-right: 1px solid {LINE}; '
        return (f'<div style="flex: 1; min-width: 0; {edge}padding: 13px 15px">{cap(label, INK3, 12)}'
                f'<div style="font-size: 15px; font-weight: 600; line-height: 1.3; margin-top: 3px">{main}</div>'
                f'<div style="font-size: 12.5px; color: {INK2}; line-height: 1.4">{sub}</div></div>')

    kit = (f'<div>{cap("What the price buys", extra="margin-bottom: 12px")}'
           f'<div style="display: flex; border: 1px solid {LINE}; border-radius: 16px">'
           + spec('Panels', f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', f'{s["panel_cell"]}, DCR')
           + spec('Inverter', f'{s["inverter_brand"]} {s["inverter_kw"]} kW', f'{s["kind"].lower()}, {c["phase"]}')
           + spec('Structure', f'{s["structure"]}, {s["structure_width"]}' if s['structure_width'] else s['structure'], f'legs {s["structure_legs"]}')
           + spec('Paperwork', 'Net meter, subsidy', 'done by us', True) + '</div></div>')
    head = P.title('Your price', f'You pay {D.inr(r["pay"])}.<br>The government sends you {D.inr(r["subsidy"])}.')
    return P.page(P.head() + P.body(head, eq, kit, ests, P.pay_band(), gap=34, top=26), 2, total=total)


PAGES = [('Cover1Sunlit', cover_white), ('Cover2Green', cover_green), ('Cover3OnePrice', cover_one_price), ('Cover2Price', price_page)]
LABELS = {'Cover1Sunlit': ('1', 'Sunlit cover', 'No price on the face. Short quote: 4 pages'),
          'Cover2Green': ('2', 'Green cover', 'No price on the face. Short quote: 4 pages'),
          'Cover3OnePrice': ('3', 'One price', 'One figure of money. Short quote stays 3 pages'),
          'Cover2Price': ('With 1 or 2', 'Page 2: Your price', 'The price, what it does, how you pay')}


def build():
    from playwright.sync_api import sync_playwright
    B.local_assets()
    D.use('ongrid')
    out = os.path.join(B.BASE, 'cover')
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
                print(f'{name}: {line}')
            pg.close()
        # one sheet with the four, side by side, for the chat
        cells = ''
        for name, _ in PAGES:
            n, t, sub = LABELS[name]
            cells += (f'<div style="width: 620px"><div style="font: 600 15px/1.3 Poppins; color: {FOREST}; letter-spacing: 0.08em; '
                      f'text-transform: uppercase">{n}</div><div style="font: 600 26px/1.25 Poppins; color: {INK}; margin-top: 4px">{t}</div>'
                      f'<div style="font: 400 16px/1.4 Poppins; color: {INK2}; margin: 4px 0 14px">{sub}</div>'
                      f'<img src="{name}.png" style="width: 620px; display: block; border: 1px solid {LINE}; border-radius: 8px; '
                      f'box-shadow: 0 10px 30px rgba(23, 35, 27, 0.12)"></div>')
        sheet = os.path.join(out, 'sheet.html')
        open(sheet, 'w', encoding='utf-8').write(B.plain('Front page options', f'<div id="sheet" style="display: flex; gap: 44px; padding: 40px; '
                                                          f'background: #F4F5F2; width: max-content">{cells}</div>'))
        pg = b.new_page(viewport={'width': 2800, 'height': 1200}, device_scale_factor=1)
        pg.goto('file://' + sheet)
        pg.wait_for_timeout(600)
        pg.locator('#sheet').screenshot(path=os.path.join(out, 'Front-page-options.png'))
        pg.close()
        b.close()
    print('wrote', out)


if __name__ == '__main__':
    build()
