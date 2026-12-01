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

from qpages import ARROW, bill_figure, bottom, cover, exec_strip, name_block, price_page, topbar  # noqa: E402,F401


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

PAGES = [('Cover1Sunlit', cover), ('Cover2Green', cover_green), ('Cover3OnePrice', cover_one_price), ('Cover2Price', price_page)]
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
