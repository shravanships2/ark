# The quote maker, a first draft (request R52, 26 Nov 2026): making a quote on the phone and on the PC, the
# customer's quote file, the quote number, the picker for a part and the product list in Settings.
# The rules are in docs/leads-visits-quotes.md, section 20. A draft for the product owner's word: nothing is built.
# Second round (request R53): one quote screen at a visit or not; who makes the quote, with its due time; no part left
# to the office (the inverter follows the size, the type and the phase); off-grid switched off, shown as Being built.
# One customer all the way: Manoj Tiwari, 5 kW on-grid (option A, sent) and 5 kW hybrid (option B, being made).
# The makes and sizes are those of Quote Maker v2.11's own list (reference/quote-maker/).
# The PDF pages inside the screens are the real pages of design/new-look/quote/gen, drawn small. On the canvas the
# two picture files come from upload links: set QUOTE_LOGO and QUOTE_WA, as for quote/gen/qbuild.py boards.
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(HERE))))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(HERE)), 'quote', 'gen'))

import qdata as QD  # noqa: E402  the sample quote: the screens and the PDF read the same rows
import qpages as QP  # noqa: E402  the pages of the quote PDF
from qart import QDEFS, pic  # noqa: E402  the pictures of the parts
from b_art3d import ic  # noqa: E402
from b_leads_win import w_btn, w_toggle  # noqa: E402
from b_parts import block, field_label, money_field, opts, sheet, tagx  # noqa: E402
from b_step1 import H2, LINK, SMALL, board, checkbox, done_mark, links, radio  # noqa: E402
from lib import (AMB_T, CAPS, CARD, GREEN, GROUND, HAIR, INK, LINE, MID, NUM, OK, OK_T, QUIET, TINT, WHITE, avatar, btn, chip, icon,  # noqa: E402
                 phone, pill, search_field, segmented, text_link, top_bar, windows)

FILE = 'STG/Q/26-27/0124'
NAME_A, NAME_B = '5 kW on-grid', '5 kW hybrid, 5 kWh battery'
PDF_NAME = 'ST Green Quote 0124-B, Manoj Tiwari, 5 kW hybrid.pdf'
GOLD = '#C77700'

LOGO = os.environ.get('QUOTE_LOGO') or 'file://' + os.path.join(REPO, 'design', 'stg-logo-600.png')
WA = os.environ.get('QUOTE_WA') or 'file://' + os.path.join(REPO, 'app', 'assets', 'brand', 'whatsapp.png')
QP.A['logo'], QP.A['wa'] = LOGO, WA
QSVG = f'<svg width="0" height="0" style="position: absolute" aria-hidden="true"><defs>{QDEFS}</defs></svg>'
# The PDF is set in Poppins, the app in Inter: a board that shows a page needs both.
POPPINS = '<link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&amp;display=swap" rel="stylesheet">'


# The approved PDF samples leave the structure's and the battery's warranty open until he gives the figures. A
# screen shows a quote as it would go out, so this one carries Quote Maker's own figures (HDG, and Deye lithium).
YEARS = {'structure': '10 years', 'battery': '10 years'}


def option_b(fn):
    """Runs a page of the PDF, or its list of parts, for the quote these screens make: option B."""
    real = QD.warranties
    QD.use('hybrid')
    QD.QUOTE.update(no=FILE + '-B')
    QD.SYSTEM.update(panel_watt=580, panel_count=9, battery=dict(brand='Deye', kwh=5.12, kind='Lithium (LFP)'))
    QD.PRICE.update(system=452000, discount=2000)
    QD.warranties = lambda: [(pc, part, years or YEARS[pc], under) for pc, part, years, under in real()]
    try:
        return fn()
    finally:
        QD.warranties = real
        QD.use('ongrid')


def mini(html, scale, crop=None, radius=6, ring=''):
    """A page of the PDF, drawn small. crop keeps only that many px from the top of the page."""
    w, h = round(QP.W * scale), round((crop or QP.H) * scale)
    inner = html.replace('<div id="root" ', '<div ', 1).replace(QP.ALL_DEFS, '', 1)
    edge = ring or f'0 0 0 1px {LINE}, 0 2px 6px rgba(20, 32, 26, 0.10)'
    return (f'<div data-clip aria-hidden="true" style="width: {w}px; height: {h}px; flex: none; overflow: hidden; border-radius: {radius}px; '
            f'background: #fff; box-shadow: {edge}"><div style="width: {QP.W}px; height: {QP.H}px; transform: scale({scale}); '
            f'transform-origin: 0 0">{inner}</div></div>')


def head_crop(no, date, valid, scale):
    """The top of page 1 with a number of the new kind."""
    QD.use('ongrid')
    QD.QUOTE.update(no=no, date=date, valid=valid)
    try:
        html = QP.s1()
    finally:
        QD.use('ongrid')
    return mini(html, scale, 106, 8)


P1, P2, P3 = option_b(QP.s1), option_b(QP.s2), option_b(QP.s3)
ROWS = option_b(QD.parts)


# ---- pieces -----------------------------------------------------------------

def wa_img(size=22):
    return f'<img src="{WA}" alt="" style="width: {size}px; height: {size}px; display: block; flex: none">'


def letter(ch, size=28, on=True):
    """The letter of an option of the customer's quote file."""
    bg, fg, bd = (INK, WHITE, INK) if on else (WHITE, MID, '#C9D0C9')
    return (f'<span aria-hidden="true" style="width: {size}px; height: {size}px; border-radius: 8px; background: {bg}; color: {fg}; '
            f'border: 1px solid {bd}; box-sizing: border-box; font-size: {14 if size >= 28 else 12}px; line-height: 1; font-weight: 700; '
            f'display: flex; align-items: center; justify-content: center; flex: none">{ch}</span>')


def mark(text, kind='gray'):
    """A small word beside a part's name: Auto, Changed."""
    st = {'gray': f'background: {HAIR}; color: {MID}', 'green': f'background: {TINT}; color: {OK_T}', 'white': f'background: {WHITE}; color: {OK_T}'}[kind]
    return (f'<span style="flex: none; font-size: 11px; line-height: 14px; font-weight: 600; padding: 1px 7px; border-radius: 999px; white-space: nowrap; '
            f'{st}">{text}</span>')


def ready(text='Ready for the PDF'):
    return (f'<span style="display: inline-flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; font-weight: 600; '
            f'color: {OK_T}">{icon("check", 15, 2.6)}{text}</span>')


def chev(size=16):
    return icon('next', size, 2, QUIET)


def type_seg(cur, h=44, fs=13):
    """On-grid or hybrid. Off-grid is switched off until it is built (request R53)."""
    def seg(text):
        if text == 'Off-grid':
            return (f'<button disabled aria-disabled="true" style="height: {h}px; border: 0; border-radius: 10px; font-family: inherit; padding: 0; '
                    f'background: transparent; display: flex; flex-direction: column; align-items: center; justify-content: center">'
                    f'<span style="font-size: {fs}px; line-height: 17px; font-weight: 500; color: #6F7B74">Off-grid</span>'
                    f'<span style="font-size: 11px; line-height: 14px; font-weight: 600; color: {AMB_T}">Being built</span></button>')
        on = text == cur
        st = (f'background: {WHITE}; font-weight: 600; color: {INK}; box-shadow: 0 1px 2px rgba(20, 32, 26, 0.14)' if on
              else f'background: transparent; font-weight: 500; color: {MID}')
        return (f'<button aria-pressed="{"true" if on else "false"}" style="height: {h}px; border: 0; border-radius: 10px; font-family: inherit; '
                f'font-size: {fs}px; padding: 0; {st}">{text}</button>')
    return ('<div style="padding: 2px; background: #E7EAE4; border-radius: 12px; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); '
            'gap: 2px; flex: none">' + ''.join(seg(t) for t in ('On-grid', 'Hybrid', 'Off-grid')) + '</div>')


def w_type_toggle(cur):
    """The same on the PC: Off-grid greyed, with Being built."""
    def seg(text):
        if text == 'Off-grid':
            return (f'<button disabled aria-disabled="true" style="height: 36px; padding: 0 10px 0 14px; border: 0; border-radius: 8px; background: transparent; '
                    f'font-family: inherit; font-size: 13px; font-weight: 500; color: #6F7B74; display: flex; align-items: center; gap: 6px">Off-grid'
                    f'<span style="font-size: 11px; line-height: 14px; font-weight: 600; padding: 2px 7px; border-radius: 999px; background: #FBF0DC; '
                    f'color: {AMB_T}">Being built</span></button>')
        on = text == cur
        st = (f'background: {WHITE}; font-weight: 600; color: {INK}; box-shadow: 0 1px 2px rgba(20, 32, 26, 0.14)' if on
              else f'background: transparent; font-weight: 500; color: {MID}')
        return (f'<button aria-pressed="{"true" if on else "false"}" style="height: 36px; padding: 0 14px; border: 0; border-radius: 8px; '
                f'font-family: inherit; font-size: 13px; {st}">{text}</button>')
    return ('<div style="padding: 2px; background: #E7EAE4; border-radius: 10px; display: flex; gap: 2px">'
            + ''.join(seg(t) for t in ('On-grid', 'Hybrid', 'Off-grid')) + '</div>')


def due_tile(top, bottom, on=False):
    """A due time to pick: what it is, and the time it gives."""
    st = f'border: 1.5px solid {GREEN}; background: {TINT}' if on else f'border: 1px solid #D5DAD3; background: {WHITE}'
    return (f'<button aria-pressed="{"true" if on else "false"}" style="min-height: 52px; padding: 6px 6px; border-radius: 12px; font-family: inherit; '
            f'display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 1px; box-sizing: border-box; {st}">'
            f'<span style="font-size: 14px; line-height: 19px; font-weight: 600; color: {OK_T if on else INK}; white-space: nowrap">{top}</span>'
            f'<span style="font-size: 12px; line-height: 16px; color: {MID}; white-space: nowrap">{bottom}</span></button>')


def due_tiles(items, on):
    return (f'<div style="display: grid; grid-template-columns: repeat({len(items)}, minmax(0, 1fr)); gap: 6px">'
            + ''.join(due_tile(t, b, t == on) for t, b in items) + '</div>')


OWN_DUE = [('Today', 'by 7 pm'), ('Tomorrow', 'by 12 pm'), ('Pick a time', 'day and hour')]


def pick_card(title, sub, on=False, inner=''):
    """One choice of who makes the quote, with what it needs under it when chosen."""
    if on:
        dot = (f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 2px solid {GREEN}; display: flex; align-items: center; '
               f'justify-content: center; box-sizing: border-box; flex: none"><span style="width: 10px; height: 10px; border-radius: 50%; '
               f'background: {GREEN}"></span></span>')
    else:
        dot = '<span style="width: 20px; height: 20px; border-radius: 50%; border: 1.5px solid #9AA39C; box-sizing: border-box; flex: none"></span>'
    st = f'border: 1.5px solid {GREEN}; background: #F6FAF7' if on else f'border: 1px solid {LINE}; background: {WHITE}'
    body = f'<div style="display: flex; flex-direction: column; gap: 12px; margin-top: 12px">{inner}</div>' if inner else ''
    return (f'<div style="padding: 12px 14px; border-radius: 14px; {st}"><label style="display: flex; align-items: flex-start; gap: 10px">'
            f'<span style="padding-top: 1px; display: flex">{dot}</span><span style="display: flex; flex-direction: column; gap: 1px">'
            f'<span style="font-size: 15px; line-height: 21px; font-weight: 600">{title}</span><span style="{SMALL}">{sub}</span></span></label>{body}</div>')


def note_box(text, label):
    return (f'<label style="padding: 10px 12px; border: 1px solid #D5DAD3; border-radius: 12px; background: {WHITE}; display: block; box-sizing: border-box">'
            f'<textarea rows="2" aria-label="{label}" style="border: 0; outline: 0; resize: none; width: 100%; display: block; font-family: inherit; '
            f'font-size: 14px; line-height: 20px; color: {INK}; background: transparent; padding: 0">{text}</textarea></label>')


def part_row(p, tag='', last=False):
    """One row of the system, as page 2 of the PDF prints it: the picture, the part, a bold line and its detail."""
    bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return (f'<a href="#" style="{bd}min-height: 70px; padding: 9px 12px 9px 14px; box-sizing: border-box; display: flex; align-items: center; '
            f'gap: 12px; text-decoration: none; color: inherit">{pic(p["pic"], 44)}'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column">'
            f'<span style="display: flex; align-items: center; gap: 8px; font-size: 12px; line-height: 16px; font-weight: 600; color: {OK_T}">{p["part"]}{tag}</span>'
            f'<span style="font-size: 15px; line-height: 21px; font-weight: 600">{p["fit"]}</span>'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}">{p["fit_detail"]}</span></span>{chev(18)}</a>')


def kit_tile(name, sub, on=False):
    st = f'border: 1.5px solid {GREEN}; background: {TINT}' if on else f'border: 1px solid #D5DAD3; background: {WHITE}'
    return (f'<button aria-pressed="{"true" if on else "false"}" style="text-align: left; padding: 10px 12px; border-radius: 12px; '
            f'font-family: inherit; display: flex; flex-direction: column; gap: 2px; box-sizing: border-box; {st}">'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600; color: {OK_T if on else INK}">{name}</span>'
            f'<span style="font-size: 12.5px; line-height: 17px; color: {MID}">{sub}</span></button>')


def term_row(key, value, right='', last=False, strong=False):
    bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return (f'<div style="{bd}min-height: 48px; padding: 0 14px; display: flex; align-items: center; justify-content: space-between; gap: 12px">'
            f'<span style="font-size: 14px; line-height: 20px; color: {MID}">{key}</span>'
            f'<span style="display: flex; align-items: center; gap: 8px; font-size: {16 if strong else 14}px; line-height: 20px; '
            f'font-weight: {700 if strong else 600}; {NUM}">{value}{right}</span></div>')


def build_top(saved='saved 4:31 pm'):
    return (top_bar('Quotes', '#', 'Option B') + f'''
<header style="padding: 2px 20px 14px; display: flex; flex-direction: column; gap: 4px; flex: none">
<h1 style="{H2}">{NAME_B}</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">0124-B · Draft · {saved}</p>
</header>''')


def cust_card():
    return f'''<section style="margin: 0 20px; {CARD}; padding: 12px 14px 14px; display: flex; flex-direction: column; gap: 10px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="{CAPS}; color: {QUIET}">For · from the lead</span>{text_link('Edit')}</div>
<div style="display: flex; align-items: center; gap: 12px">{avatar('MT', 44)}
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column">
<span style="font-size: 15px; line-height: 21px; font-weight: 600">Manoj Tiwari</span>
<span style="{SMALL}">Kamla Nagar, Agra · Torrent Power</span>
<span style="{SMALL}; {NUM}">5 kW, single phase · bill ₹5,100 a month</span>
<span style="{SMALL}">Own funds, no loan</span>
</div></div>
</section>'''


def fits_line():
    return (f'<span style="display: inline-flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; color: {OK_T}; '
            f'font-weight: 600">{icon("check", 14, 2.6)}5 kW fits his ₹5,100 bill</span>')


# ---- the phone ----------------------------------------------------------------

def quote_file(measure=False):
    """The customer's quote file: every requirement he asked for, as an option with its name, number, state and price."""
    head = top_bar('Lead', '#', 'Quotes') + f'''
<header style="padding: 2px 20px 16px; display: flex; flex-direction: column; gap: 4px; flex: none">
<h1 style="{H2}">Manoj Tiwari</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Kamla Nagar · Torrent Power · 5 kW, single phase</p>
<p style="margin: 6px 0 0; display: flex; align-items: center; gap: 8px">{icon('doc', 18)}<span style="font-size: 15px; line-height: 20px; font-weight: 600">{FILE}</span>{tagx('2 options')}</p>
</header>'''
    name = 'margin: 0; flex: 1; min-width: 0; font-size: 16px; line-height: 22px; font-weight: 600'
    small = f'font-size: 13px; line-height: 18px; color: {QUIET}'
    a = f'''<section style="{CARD}; padding: 14px 16px; display: flex; flex-direction: column; gap: 10px">
<div style="display: flex; align-items: center; gap: 10px">{letter('A')}<h2 style="{name}">{NAME_A}</h2>{pill('Sent', 'green')}</div>
<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 8px"><span style="{small}">0124 · Rev 2</span><span style="font-size: 16px; line-height: 22px; font-weight: 700; {NUM}">₹3,02,000</span></div>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {MID}">Sent Tue 24 Nov by Gaurav · valid until Wed 9 Dec</p>
<p style="margin: 0; padding: 8px 12px; border-radius: 10px; background: {GROUND}; font-size: 13px; line-height: 19px; color: {MID}"><b style="font-weight: 600; color: {INK}">Rev 2:</b> HDG to ZAM structure, ₹2,95,000 to ₹3,02,000. Rev 1 is kept.</p>
{links('Open the PDF', 'Revise', 'Send again')}
</section>'''
    b = f'''<section style="{CARD}; padding: 14px 16px 16px; display: flex; flex-direction: column; gap: 10px">
<div style="display: flex; align-items: center; gap: 10px">{letter('B')}<h2 style="{name}">{NAME_B}</h2>{pill('Draft', 'grey')}</div>
<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 8px"><span style="{small}">0124-B · saved 4:26 pm</span><span style="{small}">No price yet</span></div>
<p style="margin: 0; display: flex; align-items: center; gap: 8px; font-size: 13px; line-height: 18px; font-weight: 600; color: {AMB_T}"><span aria-hidden="true" style="width: 8px; height: 8px; border-radius: 50%; background: {GOLD}; flex: none"></span>1 thing left: the price · due today 7 pm</p>
{btn('Continue', 'primary', 44, None, '; width: 100%')}
</section>'''
    add = f'''<section style="border: 1.5px dashed #C3CAC3; border-radius: 16px; padding: 14px 16px; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; align-items: center; gap: 12px">{ic('plus', 34)}<div style="display: flex; flex-direction: column; gap: 1px"><h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Add an option</h2><p style="margin: 0; {SMALL}">A copy of A or B, with one thing different.</p></div></div>
<div style="display: flex; flex-wrap: wrap; gap: 6px">{chip('Another size', False, 34)}{chip('Another make', False, 34)}{chip('From a kit', False, 34)}{chip('Start empty', False, 34)}</div>
</section>'''
    note = f'<p style="margin: 0; padding: 0 4px; {SMALL}">When Manoj books one option, the other closes as Not chosen.</p>'
    main = f'<main style="padding: 0 20px 24px; display: flex; flex-direction: column; gap: 12px; flex: none">\n{a}\n{b}\n{add}\n{note}\n</main>'
    return phone(789, QSVG + head + '\n' + main, None, measure)


def quote_build(measure=False):
    """Making the quote: size and type, a kit, the system as the PDF's own table, price and terms, the check."""
    size = f'''<section style="margin: 18px 20px 0; display: flex; flex-direction: column; gap: 10px; flex: none">
<span style="{CAPS}; color: {MID}">Size and type</span>
{type_seg('Hybrid')}
<div style="display: flex; gap: 6px">{chip('3 kW')}{chip('4 kW')}{chip('5 kW', True)}{chip('6 kW')}{chip('Other')}</div>
{fits_line()}
</section>'''
    kits = f'''<section style="margin: 18px 20px 0; display: flex; flex-direction: column; gap: 10px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="{CAPS}; color: {MID}">Kit · one tap fills every part</span>{text_link('All 4')}</div>
<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 8px">{kit_tile('Deye + Waaree', 'Waaree 580 W panels', True)}{kit_tile('Deye + Adani', 'Adani 620 W panels')}</div>
</section>'''
    tags = {'Cables': mark('Auto'), 'Inverter': mark('Auto'), 'Structure': mark('Changed', 'green')}
    rows = ''.join(part_row(p, tags.get(p['part'], '')) for p in ROWS)
    system = f'''<section style="margin: 18px 20px 0; display: flex; flex-direction: column; gap: 10px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="{CAPS}; color: {MID}">The system</span><span style="{SMALL}">As Manoj will read it</span></div>
<div style="{CARD}; overflow: hidden">{rows}
<a href="#" style="height: 48px; padding: 0 14px; display: flex; align-items: center; gap: 10px; text-decoration: none; font-size: 14px; font-weight: 600; color: {GREEN}">{icon('plus', 16)}Add a line</a></div>
</section>'''
    price = f'''<section style="margin: 18px 20px 0; display: flex; flex-direction: column; gap: 10px; flex: none">
<span style="{CAPS}; color: {MID}">Price and terms</span>
<div style="{CARD}; overflow: hidden">
<div style="padding: 12px 14px 14px; border-bottom: 1px solid {HAIR}; display: flex; flex-direction: column; gap: 8px">{field_label('Price, with GST', 'typed for now')}{money_field('4,52,000')}</div>
{term_row('Discount', '₹2,000', chev())}
{term_row('He pays ST Green', '₹4,50,000', '', False, True)}
{term_row('Subsidy to his bank', '₹1,08,000', mark('Auto'))}
{term_row('Net cost', '₹3,42,000')}
{term_row('Payment', '35% · 50% · 15%', chev())}
{term_row('Valid until', 'Fri 11 Dec', chev())}
{term_row('Warranty years', 'As in the settings', chev(), True)}
</div>
</section>'''
    bar = f'''<div style="flex: none; margin-top: 20px; background: {WHITE}; border-top: 1px solid {LINE}; padding: 10px 20px 16px; display: flex; flex-direction: column; gap: 10px">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px">{ready()}<span style="{SMALL}">The draft saves itself</span></div>
<div style="display: grid; grid-template-columns: 1fr 1.5fr; gap: 8px">{btn('Finish later', 'outline', 48)}{btn('Preview', 'primary', 48)}</div>
</div>'''
    return phone(1750, QSVG + build_top() + cust_card() + size + kits + system + price + bar, None, measure)


def quote_pick(measure=False):
    """The picker, the same for every part: what fits, a search, the makes, the models, and the three ways out."""
    def model(title, sub, on=False, tag='', dim=False, last=False):
        if on:
            dot = (f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 2px solid {GREEN}; display: flex; align-items: center; '
                   f'justify-content: center; box-sizing: border-box; flex: none"><span style="width: 10px; height: 10px; border-radius: 50%; '
                   f'background: {GREEN}"></span></span>')
        else:
            dot = f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 1.5px solid {"#C9D0C9" if dim else "#9AA39C"}; box-sizing: border-box; flex: none"></span>'
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        bg = f'background: {TINT}; ' if on else ''
        return (f'<label style="{bd}{bg}min-height: 60px; padding: 8px 12px; box-sizing: border-box; display: flex; align-items: center; gap: 12px">{dot}'
                f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column"><span style="font-size: 15px; line-height: 21px; '
                f'font-weight: 600; color: {"#7C877F" if dim else INK}">{title}</span><span style="{SMALL}; {NUM}">{sub}</span></span>{tag}</label>')

    def way(picture, title, sub, last=False):
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        return (f'<a href="#" style="{bd}min-height: 56px; padding: 6px 0; box-sizing: border-box; display: flex; align-items: center; gap: 12px; '
                f'text-decoration: none; color: inherit">{ic(picture, 30)}<span style="flex: 1; min-width: 0; display: flex; flex-direction: column">'
                f'<span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span><span style="{SMALL}">{sub}</span></span>{chev()}</a>')

    makes = (f'<div style="display: flex; align-items: center; gap: 6px">{chip("Deye", True, 34)}{chip("V-TAC", False, 34)}{chip("Su-Kam", False, 34)}'
             f'<span style="margin-left: auto; {SMALL}">Deye is the default</span></div>')
    models = (f'<div style="border: 1px solid {LINE}; border-radius: 14px; overflow: hidden">'
              + model('Deye 5 kW hybrid', 'Up to 6.5 kW of panels · 5 years', True, mark("Arka's pick", 'white'))
              + model('Deye 6 kW hybrid', 'Up to 7.8 kW of panels · 5 years')
              + model('Deye 3.6 kW hybrid', 'Up to 4.68 kW: small for these 9 panels', False, '', True, True) + '</div>')
    picked = (f'<div style="padding: 10px 12px; border-radius: 12px; background: {TINT}; display: flex; align-items: center; gap: 10px">{ic("done", 26)}'
              f'<span style="font-size: 13px; line-height: 19px; color: {OK_T}">Arka picks the inverter from the size, the type and the phase. '
              f'Change it only if Manoj asks for another.</span></div>')
    inner = f'''{picked}
{search_field('Search a make or a size', 'Search inverters')}
{makes}
{models}
<a href="#" style="{LINK}; margin-top: -4px">Show all 5 sizes</a>
<div style="display: flex; flex-direction: column; border-top: 1px solid {HAIR}">
{way('pencil', 'Not in our list', 'Type it. The office sees what was typed.', True)}
</div>
{btn('Use Deye 5 kW hybrid', 'primary', 48, None, '; width: 100%')}'''
    behind = build_top() + cust_card()
    return phone(860, QSVG + behind + sheet('Inverter', 'Hybrid · single phase · for 5.22 kW of panels', inner, 14), None, False, '; position: relative')


def quote_add(measure=False):
    """Feeding the product list from the phone: a part typed in a quote becomes a product everyone can pick."""
    def num_field(value, unit):
        return (f'<label style="height: 44px; padding: 0 12px; border: 1px solid #D5DAD3; border-radius: 12px; background: {WHITE}; display: flex; '
                f'align-items: center; gap: 8px; box-sizing: border-box"><input value="{value}" aria-label="{unit}" style="border: 0; outline: 0; '
                f'background: transparent; font-family: inherit; font-size: 16px; font-weight: 600; color: {INK}; width: 100%; min-width: 0; padding: 0; {NUM}">'
                f'<span style="font-size: 13px; color: {QUIET}; flex: none">{unit}</span></label>')

    makes = ('<div style="display: flex; flex-wrap: wrap; gap: 6px">' + chip('Waaree', True, 34) + chip('Adani', False, 34)
             + chip('Premier Energies', False, 34) + chip('UTL', False, 34) + chip('New make', False, 34) + '</div>')
    two = 'display: grid; grid-template-columns: 1fr 1fr; gap: 12px'
    reads = f'''<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; gap: 12px">{pic('panel', 40)}
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column"><span style="{SMALL}">In every quote it will read</span>
<span style="font-size: 15px; line-height: 21px; font-weight: 600">Waaree 590 W</span><span style="font-size: 13px; line-height: 18px; color: {MID}">TOPCon cells, DCR</span></span>{tagx('Offered', 'green')}</div>'''
    inner = f'''{block(field_label('Make'), makes)}
<div style="display: grid; grid-template-columns: 112px 1fr; gap: 12px">{block(field_label('Watt'), num_field('590', 'W'))}{block(field_label('Cell'), opts(['TOPCon', 'PERC', 'HJT'], 3, ('TOPCon',), 44, 13, 6))}</div>
<div style="{two}">{block(field_label('Bifacial'), opts(['Yes', 'No'], 2, ('Yes',), 44))}{block(field_label('DCR'), opts(['Yes', 'No'], 2, ('Yes',), 44))}</div>
{block(field_label('Warranty years', 'from Waaree'), f'<div style="{two}">{num_field("12", "product")}{num_field("30", "power")}</div>')}
{reads}
{btn('Add to our list', 'primary', 48, None, '; width: 100%')}'''
    behind = build_top() + cust_card()
    sub = 'Solar panel · typed in a quote as "waaree 590"'
    return phone(860, QSVG + behind + sheet('Add to our list', sub, inner, 14), None, False, '; position: relative')


def quote_send(measure=False):
    """Preview and send: the PDF as the customer gets it, Short or Full, and the message, into WhatsApp Business."""
    head = top_bar('Option B', '#', 'Preview') + segmented(['Short · 3 pages', 'Full · 5 pages'], 'Short · 3 pages', 40, 13, '2px 20px 0')
    pages = (f'<div style="margin: 14px 0 0 20px; padding: 2px 0 6px 1px; display: flex; gap: 12px; overflow: hidden; flex: none">'
             f'{mini(P1, 0.4)}{mini(P2, 0.4)}</div>')
    under = f'''<p style="margin: 6px 20px 0; text-align: center; {SMALL}">Page 1 of 3 · swipe for the next</p>
<div style="margin: 12px 20px 0; display: flex; align-items: center; gap: 10px; flex: none">{icon('doc', 20)}<span style="font-size: 13px; line-height: 18px; font-weight: 600; min-width: 0">{PDF_NAME}</span></div>'''
    para = 'margin: 0; font-size: 14px; line-height: 21px'
    message = f'''<section style="margin: 14px 20px 0; {CARD}; padding: 14px 16px 16px; display: flex; flex-direction: column; gap: 8px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="{CAPS}; color: {QUIET}">The message · filled by Arka</span>{text_link('Edit')}</div>
<p style="{para}"><b style="font-weight: 600">Namaste Manoj Tiwari ji</b> 🌞</p>
<p style="{para}">🚨 <b style="font-weight: 600">Exciting Update: Your Quotation is Ready</b> 🙌🏻</p>
<p style="{para}">Your solar future is taking shape!</p>
<p style="{para}">Our expert, Gaurav, will walk you through the plan, answer your questions, and tailor the details to your home and savings.</p>
<p style="{para}">Yay! The next step towards energy freedom is just a call away. 🚀</p>
</section>'''
    to = f'''<div style="margin: 12px 20px 0; {CARD}; padding: 10px 14px; display: flex; align-items: center; gap: 12px; flex: none">{wa_img(34)}
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column"><span style="font-size: 14px; line-height: 20px; font-weight: 600; {NUM}">Manoj Tiwari · 98370 41126</span>
<span style="{SMALL}">Opens his chat in WhatsApp Business</span></span></div>'''
    bar = f'''<div style="flex: none; margin-top: 20px; background: {WHITE}; border-top: 1px solid {LINE}; padding: 12px 20px 16px; display: flex; flex-direction: column; gap: 12px">
<button style="height: 52px; border: 0; border-radius: 12px; background: {GREEN}; color: {WHITE}; font-family: inherit; font-size: 16px; font-weight: 600; display: flex; align-items: center; justify-content: center; gap: 10px">{wa_img(28)}Send on WhatsApp</button>
<div style="display: flex; justify-content: center; gap: 24px"><a href="#" style="{LINK}">Share another way</a><a href="#" style="{LINK}">Save for later</a></div>
</div>'''
    return phone(1141, QSVG + head + pages + under + message + to + bar, None, measure)


# ---- the PC --------------------------------------------------------------------

W_H1 = 'margin: 0; font-size: 24px; line-height: 30px; font-weight: 700; letter-spacing: -0.02em'
W_H2 = 'margin: 0; font-size: 16px; line-height: 22px; font-weight: 600'
CRUMB = f'font-size: 12.5px; line-height: 18px; color: {QUIET}'


def crumb(first, second):
    return (f'<nav aria-label="Where you are" style="{CRUMB}"><a href="#" style="color: {GREEN}; text-decoration: none; font-weight: 600">{first}</a> / {second}</nav>')


def opt_tab(ch, name, state, on=False):
    st = f'border: 1.5px solid {INK}' if on else f'border: 1px solid {LINE}'
    cur = ' aria-current="page"' if on else ''
    return (f'<a href="#"{cur} style="height: 52px; padding: 0 16px 0 10px; border-radius: 12px; box-sizing: border-box; background: {WHITE}; display: flex; '
            f'align-items: center; gap: 10px; text-decoration: none; color: {INK}; {st}">{letter(ch, 28, on)}<span style="display: flex; flex-direction: column">'
            f'<span style="font-size: 14px; line-height: 19px; font-weight: 600; white-space: nowrap">{name}</span>'
            f'<span style="font-size: 12px; line-height: 16px; color: {QUIET}; white-space: nowrap">{state}</span></span></a>')


def change_btn():
    return (f'<button style="height: 32px; padding: 0 8px 0 12px; border: 1px solid #C9D0C9; border-radius: 8px; background: {WHITE}; color: {INK}; '
            f'font-family: inherit; font-size: 13px; font-weight: 600; display: flex; align-items: center; gap: 4px">Change{icon("down", 14, 2)}</button>')


W_COLS = '44px 116px minmax(0, 1fr) auto'


def w_part_row(p, tag='', last=False):
    bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return (f'<div style="{bd}min-height: 62px; display: grid; grid-template-columns: {W_COLS}; column-gap: 12px; align-items: center">'
            f'{pic(p["pic"], 40)}<span style="display: flex; flex-direction: column; align-items: flex-start; gap: 3px; font-size: 13px; line-height: 18px; '
            f'font-weight: 600; color: {OK_T}">{p["part"]}{tag}</span>'
            f'<span style="display: flex; flex-direction: column; min-width: 0"><span style="font-size: 15px; line-height: 21px; font-weight: 600">{p["fit"]}</span>'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}">{p["fit_detail"]}</span></span>{change_btn()}</div>')


def pop_row(title, sub, right='', on=False, lead=''):
    bg = f'background: {TINT}; ' if on else ''
    return (f'<div role="option" aria-selected="{"true" if on else "false"}" style="{bg}min-height: 48px; padding: 6px 10px; border-radius: 8px; '
            f'box-sizing: border-box; display: flex; align-items: center; gap: 10px">{lead}<span style="flex: 1; min-width: 0; display: flex; '
            f'flex-direction: column"><span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span>'
            f'<span style="font-size: 12.5px; line-height: 17px; color: {QUIET}; {NUM}">{sub}</span></span>{right}</div>')


def w_field(label, value, w='auto'):
    return (f'<label style="display: flex; flex-direction: column; gap: 6px; width: {w}"><span style="font-size: 12.5px; line-height: 18px; color: {MID}">{label}</span>'
            f'<span style="height: 40px; padding: 0 12px; border: 1px solid #C9D0C9; border-radius: 10px; background: {WHITE}; display: flex; align-items: center; '
            f'gap: 6px; box-sizing: border-box"><span style="color: {QUIET}">₹</span><input value="{value}" aria-label="{label}" style="border: 0; outline: 0; '
            f'background: transparent; font-family: inherit; font-size: 15px; font-weight: 600; color: {INK}; width: 100%; min-width: 0; padding: 0; {NUM}"></span></label>')


def w_stat(label, value, tag=''):
    return (f'<div style="display: flex; flex-direction: column; gap: 6px"><span style="display: flex; align-items: center; gap: 6px; font-size: 12.5px; '
            f'line-height: 18px; color: {MID}">{label}{tag}</span><span style="height: 40px; display: flex; align-items: center; font-size: 18px; '
            f'font-weight: 700; {NUM}">{value}</span></div>')


def quote_build_win(measure=False):
    """The same quote on the PC: the options as tabs, the builder, and the PDF live beside it. The panels' dropdown is open."""
    send = (f'<button style="height: 40px; padding: 0 16px 0 10px; border: 0; border-radius: 10px; background: {GREEN}; color: {WHITE}; font-family: inherit; '
            f'font-size: 14px; font-weight: 600; display: flex; align-items: center; gap: 8px">{wa_img(24)}Send on WhatsApp</button>')
    head = f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 16px">
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
{crumb('Quotes', 'Manoj Tiwari')}
<h1 style="{W_H1}">Manoj Tiwari</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}"><span style="font-weight: 600; color: {INK}">{FILE}</span> · Kamla Nagar, Agra · Torrent Power · 5 kW, single phase · bill ₹5,100 · with Gaurav</p>
</div>
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 8px">{w_btn('Save as kit')}{w_btn('Finish later')}{send}</div>
</div>'''
    add = (f'<a href="#" style="height: 52px; padding: 0 16px 0 12px; border-radius: 12px; box-sizing: border-box; border: 1.5px dashed #C3CAC3; display: flex; '
           f'align-items: center; gap: 8px; text-decoration: none; font-size: 14px; font-weight: 600; color: {GREEN}">{icon("plus", 16)}Add an option</a>')
    tabs = f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 8px">{opt_tab('A', NAME_A, '0124 · Rev 2 · Sent 24 Nov')}{opt_tab('B', NAME_B, '0124-B · Draft · saved 4:31 pm', True)}{add}</div>
{w_btn('Compare A and B', 'outline', 'swap')}
</div>'''
    lab = f'font-size: 13px; line-height: 18px; color: {MID}'
    sizes = ''.join(chip(t, t == '5 kW', 36) for t in ['3 kW', '4 kW', '5 kW', '6 kW', 'Other'])
    setup = f'''<section style="{CARD}; padding: 16px; display: grid; grid-template-columns: 44px minmax(0, 1fr); gap: 12px 12px; align-items: center">
<span style="{lab}">Type</span><div style="display: flex; align-items: center; justify-content: space-between; gap: 12px">{w_type_toggle('Hybrid')}{fits_line()}</div>
<span style="{lab}">Size</span><div style="display: flex; flex-wrap: wrap; gap: 6px">{sizes}</div>
<span style="{lab}">Kit</span><div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px">{kit_tile('Deye + Waaree', 'Waaree 580 W panels', True)}{kit_tile('Deye + Adani', 'Adani 620 W panels')}{kit_tile('No kit', 'An empty table')}</div>
</section>'''
    pop = f'''<div role="listbox" aria-label="Solar panels" style="position: absolute; left: 184px; right: 0; top: 54px; z-index: 5; background: {WHITE}; border: 1px solid #C9D0C9; border-radius: 12px; box-shadow: 0 14px 32px rgba(20, 32, 26, 0.20); padding: 6px; display: flex; flex-direction: column">
<span style="padding: 6px 10px 4px; {CAPS}; color: {QUIET}">Waaree · 2 of its 4 models</span>
{pop_row('Waaree 580 W', 'TOPCon cells, DCR · 9 panels make 5.22 kW', mark('In the kit', 'white'), True)}
{pop_row('Waaree 550 W', 'Bifacial cells, DCR · 10 panels make 5.5 kW')}
<span aria-hidden="true" style="height: 1px; background: {HAIR}; margin: 6px 4px"></span>
{pop_row('Use "waa 5" as typed', 'Not in our list. The office sees it.', '', False, ic('pencil', 26))}
<span style="padding: 8px 10px 4px; font-size: 12px; line-height: 16px; color: {QUIET}">↑ ↓ to move · Enter picks · Esc closes</span>
</div>'''
    p0 = ROWS[0]
    open_row = f'''<div style="border-bottom: 1px solid {HAIR}; position: relative; min-height: 62px; display: grid; grid-template-columns: {W_COLS}; column-gap: 12px; align-items: center">
{pic(p0['pic'], 40)}<span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {OK_T}">{p0['part']}</span>
<label style="grid-column: 3 / 5; height: 40px; padding: 0 12px; border: 2px solid {GREEN}; border-radius: 10px; background: {WHITE}; display: flex; align-items: center; gap: 8px; box-sizing: border-box">{icon('search', 16)}<input value="waa 5" aria-label="Search a make or a model" style="border: 0; outline: 0; background: transparent; font-family: inherit; font-size: 15px; font-weight: 500; color: {INK}; flex: 1; min-width: 0; padding: 0"><span style="font-size: 12px; color: {QUIET}; flex: none">a make or a watt</span></label>
{pop}
</div>'''
    tags = {'Cables': mark('Auto'), 'Inverter': mark('Auto'), 'Structure': mark('Changed', 'green')}
    rest = ''.join(w_part_row(p, tags.get(p['part'], '')) for p in ROWS[1:])
    system = f'''<section style="{CARD}; padding: 4px 16px 0">
<div style="height: 50px; display: flex; align-items: center; justify-content: space-between; gap: 8px"><h2 style="{W_H2}">The system</h2><span style="{SMALL}">The same table as page 2 of the PDF</span></div>
{open_row}
{rest}
<a href="#" style="height: 48px; display: flex; align-items: center; gap: 10px; text-decoration: none; font-size: 14px; font-weight: 600; color: {GREEN}">{icon('plus', 16)}Add a line</a>
</section>'''
    pay = ''.join(chip(t, t.startswith('35'), 34) for t in ['35% · 50% · 15%', 'Loan: 70% · 30%', 'Custom'])
    price = f'''<section style="{CARD}; padding: 16px; display: flex; flex-direction: column; gap: 14px">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><h2 style="{W_H2}">Price and terms</h2><span style="{SMALL}">The price is typed for now</span></div>
<div style="display: grid; grid-template-columns: 1.15fr 0.9fr 1fr 1fr; gap: 16px; align-items: start">{w_field('Price, with GST', '4,52,000')}{w_field('Discount', '2,000')}{w_stat('Subsidy', '₹1,08,000', mark('Auto'))}{w_stat('Net cost', '₹3,42,000')}</div>
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 8px; padding-top: 12px; border-top: 1px solid {HAIR}"><span style="{lab}; margin-right: 4px">Payment</span>{pay}<span style="{lab}; margin-left: auto">Valid until <b style="font-weight: 600; color: {INK}">Fri 11 Dec</b></span></div>
</section>'''
    ring = f'0 0 0 2px {GREEN}'
    thumbs = (f'<div style="display: flex; align-items: flex-start; gap: 10px">{mini(P1, 0.125, None, 4)}{mini(P2, 0.125, None, 4, ring)}{mini(P3, 0.125, None, 4)}'
              f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 8px; padding-left: 4px"><span style="font-size: 13px; '
              f'line-height: 18px; font-weight: 600">Page 2 of 3</span><span style="{SMALL}">It changes as he picks.</span>{w_btn("Download")}</div></div>')
    live = f'''<section style="{CARD}; padding: 14px 16px 16px; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><div style="display: flex; flex-direction: column; gap: 2px"><span style="{CAPS}; color: {QUIET}">The PDF, live</span>{ready()}</div>{w_toggle(['Short', 'Full'], 'Short')}</div>
{mini(P2, 0.54)}
{thumbs}
<p style="margin: 0; font-size: 12.5px; line-height: 18px; color: {MID}">{PDF_NAME}</p>
</section>'''
    cols = f'''<div style="display: flex; flex-wrap: wrap; align-items: flex-start; gap: 16px">
<div style="flex: 1 1 520px; min-width: 0; display: flex; flex-direction: column; gap: 16px">
{setup}
{system}
{price}
</div>
<div style="flex: 0 0 462px; min-width: 0; display: flex; flex-direction: column; gap: 16px">
{live}
</div>
</div>'''
    return windows(1177, 'Quotes', QSVG + head + '\n' + tabs + '\n' + cols)


def switch(on):
    bg, x = (GREEN, 18) if on else ('#C3CAC3', 2)
    return (f'<span role="switch" aria-checked="{"true" if on else "false"}" style="width: 38px; height: 22px; border-radius: 11px; background: {bg}; '
            f'position: relative; display: inline-block; flex: none"><span style="position: absolute; top: 2px; left: {x}px; width: 18px; height: 18px; '
            f'border-radius: 50%; background: {WHITE}; box-shadow: 0 1px 2px rgba(20, 32, 26, 0.25)"></span></span>')


M_COLS = '120px minmax(0, 1fr) 44px 124px 52px'


def model_line(watt, cell, dcr, years, on=True, default=False, last=False):
    bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
    d = tagx('Default', 'green') if default else ''
    tick = (f'<span style="display: inline-flex; color: {OK_T}">{icon("check", 16, 2.6)}</span>' if dcr
            else f'<span style="font-size: 12.5px; color: {AMB_T}; font-weight: 600">No</span>')
    c = INK if on else '#7C877F'
    return (f'<div style="{bd}min-height: 46px; display: grid; grid-template-columns: {M_COLS}; column-gap: 12px; align-items: center">'
            f'<span style="display: flex; align-items: center; gap: 8px; font-size: 14px; line-height: 20px; font-weight: 600; color: {c}; {NUM}">{watt}{d}</span>'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}">{cell}</span>{tick}'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}; {NUM}">{years}</span>{switch(on)}</div>')


def make_card(name, why, models, default=False):
    d = pill('Default make', 'green') if default else ''
    head = ''.join(f'<span style="font-size: 12px; line-height: 16px; font-weight: 600; color: {QUIET}">{t}</span>'
                   for t in ['Model', 'Cell', 'DCR', 'Warranty', 'Offered'])
    return f'''<section style="{CARD}; padding: 14px 16px 4px; display: flex; flex-direction: column">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px; padding-bottom: 10px">
<div style="display: flex; align-items: center; gap: 10px; min-width: 0"><h3 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">{name}</h3>{d}<span style="{SMALL}">{why}</span></div>
<a href="#" style="{LINK}; white-space: nowrap">Add a model</a></div>
<div style="display: grid; grid-template-columns: {M_COLS}; column-gap: 12px; padding: 6px 0; border-top: 1px solid {HAIR}; border-bottom: 1px solid {HAIR}">{head}</div>
{models}
</section>'''


def quote_products_win(measure=False):
    """Settings, Quote Maker, Products: one list for every phone and PC, fed day by day."""
    find = f'''<label style="display: flex; align-items: center; gap: 8px; height: 40px; width: 280px; max-width: 100%; padding: 0 12px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 10px; box-sizing: border-box; color: {QUIET}">
{icon('search', 16, 2)}<input type="search" placeholder="Search a setting or a product" aria-label="Search the quote settings" style="border: 0; outline: 0; background: transparent; font-family: inherit; font-size: 14px; color: {INK}; flex: 1; min-width: 0; padding: 0"></label>'''
    head = f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 16px">
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
{crumb('Settings', 'Quote Maker')}
<h1 style="{W_H1}">Quote Maker</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">What every quote is made from. A change here shows on every phone and PC.</p>
</div>
{find}
</div>'''
    tabs = ('<div style="display: flex">'
            + w_toggle(['Products', 'Kits', 'PDF', 'WhatsApp message', 'Quote numbers', 'Calculations', 'Payment terms'], 'Products') + '</div>')

    def cat(picture, name, count, on=False):
        st = f'background: {TINT}; color: {OK_T}; font-weight: 600' if on else f'color: {INK}; font-weight: 500'
        cur = ' aria-current="page"' if on else ''
        return (f'<a href="#"{cur} style="height: 48px; padding: 0 10px 0 8px; border-radius: 10px; display: flex; align-items: center; gap: 10px; '
                f'text-decoration: none; font-size: 14px; {st}">{pic(picture, 32)}<span style="flex: 1; min-width: 0">{name}</span>'
                f'<span style="font-size: 12.5px; font-weight: 500; color: {QUIET}; {NUM}">{count}</span></a>')

    cats = f'''<nav aria-label="Categories" style="flex: 0 0 208px; {CARD}; padding: 8px; box-sizing: border-box; display: flex; flex-direction: column; gap: 2px">
{cat('panel', 'Solar panels', 14, True)}{cat('inverter', 'Inverters', 57)}{cat('battery', 'Batteries', 11)}{cat('structure', 'Structure', 5)}{cat('cable', 'Cables', 2)}{cat('dbbox', 'ACDB and DCDB', 2)}{cat('earth', 'Earthing', 2)}{cat('box', 'Extras', 0)}
</nav>'''
    waaree = make_card('Waaree', '12 years product, 30 years power', (
        model_line('550 W', 'PERC, bifacial', True, '12 and 30 years')
        + model_line('580 W', 'TOPCon, bifacial', True, '12 and 30 years', True, True)
        + model_line('605 W', 'TOPCon, bifacial', True, '12 and 30 years')
        + model_line('615 W', 'TOPCon, bifacial', True, '12 and 30 years', False, False, True)), True)
    adani = make_card('Adani', '12 years product, 30 years power', (
        model_line('620 W', 'TOPCon, bifacial', True, '12 and 30 years')
        + model_line('625 W', 'TOPCon, bifacial', True, '12 and 30 years')
        + model_line('630 W', 'TOPCon, bifacial', True, '12 and 30 years', True, False, True)))

    def more(name, what, last=False):
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        return (f'<a href="#" style="{bd}min-height: 48px; padding: 0 16px; display: flex; align-items: center; justify-content: space-between; gap: 12px; '
                f'text-decoration: none; color: inherit"><span style="font-size: 14px; line-height: 20px; font-weight: 600">{name}</span>'
                f'<span style="display: flex; align-items: center; gap: 8px; font-size: 13px; line-height: 18px; color: {QUIET}">{what}{chev()}</span></a>')

    others = (f'<section style="{CARD}; overflow: hidden">' + more('Premier Energies', '4 models') + more('UTL', '1 model') + more('Reliance', '1 model, HJT')
              + more('Avaada', '1 model, not DCR') + more('Tata', 'No models yet', True) + '</section>')
    mid = f'''<div style="flex: 1 1 0; min-width: 0; display: flex; flex-direction: column; gap: 12px">
<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column"><h2 style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 600">Solar panels</h2><span style="{SMALL}">7 makes · 14 models · 13 offered</span></div>
<div style="display: flex; gap: 8px">{w_btn('Paste a list')}{w_btn('Add a make', 'primary')}</div>
</div>
{waaree}
{adani}
{others}
</div>'''

    def typed(text, who, hint, a, b, last=False):
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        h = f'<span style="font-size: 12.5px; line-height: 18px; color: {OK_T}; font-weight: 600">{hint}</span>' if hint else ''
        small_btn = ('height: 32px; padding: 0 12px; border-radius: 8px; font-family: inherit; font-size: 13px; font-weight: 600; ')
        return (f'<div style="{bd}padding: 12px 0; display: flex; flex-direction: column; gap: 6px"><span style="font-size: 14px; line-height: 20px; '
                f'font-weight: 600">{text}</span><span style="{SMALL}">{who}</span>{h}<div style="display: flex; gap: 6px; margin-top: 2px">'
                f'<button style="{small_btn}border: 1px solid {GREEN}; background: {WHITE}; color: {GREEN}">{a}</button>'
                f'<button style="{small_btn}border: 1px solid #C9D0C9; background: {WHITE}; color: {INK}">{b}</button></div></div>')

    inbox = f'''<section style="{CARD}; padding: 14px 16px 4px; display: flex; flex-direction: column">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><h2 style="{W_H2}">Typed in quotes</h2>{pill('3 this week', 'amber')}</div>
<p style="margin: 2px 0 4px; {SMALL}">Parts the team typed because the list did not have them.</p>
{typed('"waaree 590"', 'Solar panel · 3 quotes · Gaurav, Aryan', '', 'Add to our list', 'Leave')}
{typed('"waree 580 topcon"', 'Solar panel · 2 quotes · Aryan', 'Looks like Waaree 580 W', 'Same as it', 'No')}
{typed('"Growatt 5 kW"', 'Inverter · 1 quote · Gaurav', '', 'Add to our list', 'Leave', True)}
</section>'''

    def change(text, who):
        return (f'<li style="display: flex; flex-direction: column; padding: 8px 0"><span style="font-size: 13px; line-height: 19px">{text}</span>'
                f'<span style="font-size: 12px; line-height: 16px; color: {QUIET}">{who}</span></li>')

    log = f'''<section style="{CARD}; padding: 14px 16px 8px; display: flex; flex-direction: column">
<h2 style="{W_H2}">Last changes</h2>
<ul style="list-style: none; margin: 4px 0 0; padding: 0; display: flex; flex-direction: column">
{change('Waaree 605 W added', 'Shravan · today, 11:20 am')}
{change('Waaree 615 W switched off', 'Pankaj · yesterday')}
{change('Deye made the default inverter', 'Shravan · Tue 24 Nov')}
</ul>
</section>'''
    side = f'<div style="flex: 0 0 280px; min-width: 0; display: flex; flex-direction: column; gap: 12px">{inbox}{log}</div>'
    cols = f'<div style="display: flex; flex-wrap: wrap; align-items: flex-start; gap: 16px">{cats}{mid}{side}</div>'
    return windows(1013, 'Roles and Settings', QSVG + head + '\n' + tabs + '\n' + cols)


# ---- the two explaining boards ----------------------------------------------------

def quote_number(measure=False):
    """The quote number: one number for the customer's file, a letter for each requirement, Rev for a changed quote."""
    big = 'font-size: 54px; line-height: 64px; font-weight: 700; letter-spacing: -0.01em; white-space: nowrap'
    slash = f'<span style="color: #B9C2BB; font-weight: 500">/</span>'
    number = (f'<p style="margin: 0; display: flex; align-items: center; gap: 18px"><span style="{big}">STG/Q{slash}26-27{slash}0124'
              f'<span style="color: {GREEN}">-B</span></span><span style="font-size: 26px; line-height: 34px; font-weight: 700; padding: 6px 16px; '
              f'border-radius: 12px; background: #FFF3D6; color: #6B4100; white-space: nowrap">Rev 2</span></p>')

    def piece(sample, color, title, sub):
        return (f'<div style="display: flex; flex-direction: column; gap: 4px; padding-top: 12px; border-top: 3px solid {color}">'
                f'<span style="font-size: 18px; line-height: 24px; font-weight: 700; color: {color}">{sample}</span>'
                f'<span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span>'
                f'<span style="font-size: 13px; line-height: 19px; color: {MID}">{sub}</span></div>')

    pieces = ('<div style="display: grid; grid-template-columns: repeat(5, minmax(0, 1fr)); gap: 20px">'
              + piece('STG/Q', INK, 'ST Green, quotation', 'The prefix, from the quote settings.')
              + piece('26-27', INK, 'The financial year', 'April to March, the year the file was opened.')
              + piece('0124', INK, "The customer's quote file", 'One for each lead. Given by the server, so two phones never give the same one.')
              + piece('-B', GREEN, 'The option', 'A second requirement of the same customer. The first has no letter.')
              + piece('Rev 2', GOLD, 'The revision', 'A sent quote that was changed. The first has no Rev.') + '</div>')
    anatomy = f'<section style="{CARD}; padding: 28px 28px 26px; display: flex; flex-direction: column; gap: 22px">{number}{pieces}</section>'

    def ask(when, what, no, tail='', tag=''):
        t = f'<span style="color: {GOLD if tail.startswith("Rev") else GREEN}">{tail}</span>' if tail else ''
        return (f'<div style="{CARD}; padding: 16px; display: flex; flex-direction: column; gap: 8px"><span style="{CAPS}; color: {QUIET}">{when}</span>'
                f'<span style="font-size: 15px; line-height: 21px; font-weight: 600; min-height: 42px">{what}</span>'
                f'<span style="padding-top: 10px; border-top: 1px solid {HAIR}; display: flex; flex-wrap: wrap; align-items: center; gap: 6px 8px; font-size: 16px; '
                f'line-height: 22px; font-weight: 700"><span>{no}{t}</span>{tag}</span></div>')

    asks = ('<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 16px">'
            + ask('Mon 23 Nov', 'Manoj asks for a 5 kW on-grid system', FILE)
            + ask('Tue 24 Nov', 'He wants a ZAM structure in place of HDG', FILE, '', pill('Rev 2', 'amber'))
            + ask('Thu 26 Nov', 'He also wants a price for a hybrid, with a battery', FILE, '-B')
            + ask('Later', 'He asks for a quote for his shop: another site', 'STG/Q/26-27/0131', '', tagx('a new file')) + '</div>')

    def tile(title, inner):
        return (f'<div style="{CARD}; padding: 16px; display: flex; flex-direction: column; gap: 12px"><span style="{CAPS}; color: {QUIET}">{title}</span>{inner}</div>')

    def app_row(ch, name, no, state, kind, last=False):
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        return (f'<div style="{bd}padding: 10px 0; display: flex; align-items: center; gap: 10px">{letter(ch, 26)}<span style="flex: 1; min-width: 0; display: flex; '
                f'flex-direction: column"><span style="font-size: 14px; line-height: 20px; font-weight: 600">{name}</span>'
                f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{no}</span></span>{pill(state, kind)}</div>')

    in_app = tile('In Arka: the name first', '<div style="display: flex; flex-direction: column; margin: -6px 0 -8px">'
                  + app_row('A', NAME_A, '0124 · Rev 2', 'Sent', 'green') + app_row('B', NAME_B, '0124-B', 'Draft', 'grey', True) + '</div>')
    on_pdf = tile('On the PDF: the full number', '<div style="display: flex; flex-direction: column; gap: 10px">'
                  + head_crop(FILE, 'Rev 2 · 24 Nov 2026', '9 Dec 2026', 0.54) + head_crop(FILE + '-B', '26 Nov 2026', '11 Dec 2026', 0.54) + '</div>')
    line = f'font-size: 13px; line-height: 19px; color: {MID}'
    strong = f'font-weight: 600; color: {INK}'
    words = tile('The file, the search, a call', f'''<div style="display: flex; align-items: flex-start; gap: 10px">{icon('doc', 20)}<span style="font-size: 13px; line-height: 19px; font-weight: 600; min-width: 0">{PDF_NAME}</span></div>
<p style="margin: 0; {line}">Search takes <span style="{strong}">124</span>, <span style="{strong}">124b</span>, a name or a mobile.</p>
<p style="margin: 0; {line}">On a call it is said <span style="{strong}">"one two four B"</span>.</p>''')
    shows = f'<div style="display: grid; grid-template-columns: 1fr 1.5fr 1fr; gap: 16px; align-items: stretch">{in_app}{on_pdf}{words}</div>'

    def rule(text):
        return (f'<li style="display: flex; align-items: flex-start; gap: 8px; font-size: 14px; line-height: 20px"><span style="color: {OK_T}; display: flex; '
                f'padding-top: 2px">{icon("check", 16, 2.6)}</span>{text}</li>')

    rules = ('<ul style="list-style: none; margin: 0; padding: 0; display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 10px 24px">'
             + rule('A number that went to a customer is never used again and never renamed.')
             + rule('The running number starts again at 0001 each April.')
             + rule("Quote Maker's R and C letter is left out: it reads like Rev or an option.")
             + rule('Quotes already sent from Quote Maker keep their numbers.') + '</ul>')
    sub = ('One customer can ask for several things. They stay in one file, each with its own letter, so nobody mixes them up. '
           'Sample: Manoj Tiwari. Solution, section 20.')
    b = board(1200, 913, 'One number for the customer, a letter for each requirement', sub, anatomy + '\n' + asks + '\n' + shows + '\n' + rules, measure, 24)
    return b.replace('<header ', QSVG + '<header ', 1)


def quote_flow(measure=False):
    """Making a quote, in five steps, and what makes it flexible."""
    def step(n, picture, title, text):
        return (f'<div style="{CARD}; padding: 16px 16px 18px; display: flex; flex-direction: column; gap: 10px">'
                f'<div style="display: flex; align-items: center; justify-content: space-between"><span style="width: 26px; height: 26px; border-radius: 50%; '
                f'background: {INK}; color: {WHITE}; font-size: 13px; font-weight: 700; display: flex; align-items: center; justify-content: center">{n}</span>'
                f'<span style="height: 56px; display: flex; align-items: center">{picture}</span></div>'
                f'<span style="font-size: 16px; line-height: 22px; font-weight: 600">{title}</span>'
                f'<span style="font-size: 13.5px; line-height: 20px; color: {MID}">{text}</span></div>')

    arrow = f'<span aria-hidden="true" style="display: flex; align-items: center; color: #9AA39C">{icon("next", 20, 2)}</span>'
    steps = [step(1, ic('people', 56), 'Open it from the lead', 'At a visit or not. The name, the DISCOM, the load and the bill come with it.'),
             step(2, ic('box', 56), 'Size and a kit', 'Arka marks the size that fits the bill. One tap on a kit fills every part.'),
             step(3, pic('panel', 56), 'Change what he asked', 'Tap a part. Pick a make and a model, or type one. Only what fits is offered.'),
             step(4, ic('coin', 56), 'Price and terms', 'Type the price. The subsidy, the payments and the last day fill in.'),
             step(5, wa_img(48), 'Preview and send', 'The PDF, short or full, goes to WhatsApp Business with the message.')]
    row = ('<div style="display: grid; grid-template-columns: 1fr 20px 1fr 20px 1fr 20px 1fr 20px 1fr; gap: 8px; align-items: stretch">'
           + arrow.join(steps) + '</div>')

    def way(picture, title, text):
        return (f'<div style="display: flex; align-items: flex-start; gap: 12px">{picture}<span style="display: flex; flex-direction: column; gap: 1px">'
                f'<span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span>'
                f'<span style="font-size: 13px; line-height: 19px; color: {MID}">{text}</span></span></div>')

    def auto(text):
        return (f'<li style="display: flex; align-items: center; justify-content: space-between; gap: 10px; padding: 7px 0; border-bottom: 1px solid {HAIR}; '
                f'font-size: 14px; line-height: 20px">{text}{tagx("Auto")}</li>')

    def box(title, sub, inner):
        return (f'<section style="{CARD}; padding: 18px 18px 16px; display: flex; flex-direction: column; gap: 12px"><div style="display: flex; flex-direction: column; '
                f'gap: 2px"><h2 style="margin: 0; font-size: 17px; line-height: 24px; font-weight: 600">{title}</h2><span style="{SMALL}">{sub}</span></div>{inner}</section>')

    three = box('Every part: pick it or type it', 'The office does not decide a part.',
                way(ic('done', 32), 'Pick it', 'From the product list: the make, then its models. Only what fits is offered.')
                + way(ic('pencil', 32), 'Type it', 'A part not in our list goes on the quote as typed. The office sees it and can add it.')
                + way(pic('inverter', 32), "The inverter: Arka's pick", 'It follows the size, the type and the phase, Deye by default.'))
    worked = box('Arka works it out, and says so', 'A person can set any of these by hand. One tap gives it back.',
                 '<ul style="list-style: none; margin: -4px 0 0; padding: 0; display: flex; flex-direction: column">'
                 + auto('The inverter, from the size, the type and the phase') + auto('The panel count, from the size and the watt') + auto('The cable size, from the phase and the kW')
                 + auto('The subsidy and the net cost')
                 + auto('Load enhancement, when the inverter is above the load').replace(f'border-bottom: 1px solid {HAIR}; ', '') + '</ul>')
    hands = box('Who makes the quote', 'At a visit or not. The draft saves itself.',
                way(ic('quote', 32), 'Make it now', 'The price, the PDF and WhatsApp, at once.')
                + way(ic('clock', 32), 'I finish it later', 'His own task: due today 7 pm, or a time he picks.')
                + way(ic('people', 32), 'The office makes it', 'Due in 24 hours, or urgent in 6 or 2, with a push.'))
    lower = f'<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; align-items: stretch">{three}{worked}{hands}</div>'
    sub = ('A quote is built on the table the customer will read: page 2 of the PDF. A kit fills it, and a tap on a row changes that part. '
           'Sample: Gaurav makes a second option for Manoj Tiwari. Solution, section 20.')
    b = board(1280, 732, 'Making a quote, in five steps', sub, row + '\n' + lower, measure, 24)
    return b.replace('<header ', QSVG + '<header ', 1)


# ---- second round (request R53): at a visit or not, who makes the quote, and by when ----------------

def quote_who(measure=False):
    """Finish later on the quote screen: he keeps it, with a due time, or sends it to the office (24 hours, or urgent 6 or 2)."""
    office = f"""{block(field_label('Due'), due_tiles([('24 hours', 'Fri 4:31 pm'), ('6 hours', 'Fri 1:31 pm'), ('2 hours', 'Today 6:31 pm')], '24 hours'), 6)}
<p style="margin: -6px 0 0; {SMALL}">6 or 2 hours marks it urgent and rings Shravan.</p>
{block(field_label('Note for the office'), note_box('He may want a 10 kWh battery. Price both.', 'Note for the office'), 6)}
{block(field_label('When it is ready'), opts(['Back to me to send', 'The office sends it'], 2, ('Back to me to send',), 40, 13, 6), 6)}"""
    inner = (pick_card('I finish it', 'A task in My Day, due today 7 pm')
             + pick_card('The office makes it', 'On the Quote desk, with Shravan', True, office)
             + btn('Send to the office', 'primary', 48, None, '; width: 100%'))
    behind = build_top() + cust_card()
    return phone(860, QSVG + behind + sheet('Finish later', '5 kW hybrid for Manoj Tiwari · the price is left', inner, 12), None, False,
                 '; position: relative')


def quote_meeting_end(measure=False):
    """End the meeting at a visit: the requirement is the quote's top half, then who makes the quote, with its due time."""
    behind = f"""{top_bar('Lead', '#', 'Manoj Tiwari', False)}
<div style="padding: 8px 20px 0; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px; flex: none">
{ic('shield', 88)}<h1 style="{H2}">Verified</h1><p style="margin: 0; {SMALL}">Meeting · 48:20</p></div>"""
    quote = (radio('Make it now', False, 'The price, the PDF and WhatsApp, before you leave')
             + radio('I finish it later', True, 'A task in your My Day')
             + f'<div style="margin: 0 0 8px">{due_tiles(OWN_DUE, "Today")}</div>'
             + radio('The office makes it', False, 'Due in 24 hours, or urgent in 6 or 2, with a note'))
    inner = f"""<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; display: flex; flex-wrap: wrap; gap: 6px 16px">{done_mark('Requirement: 5 kW hybrid')}{done_mark('Photos 4 of 4')}</div>
{block(field_label('How ready is Manoj?'), opts(['Ready to book', 'Needs time', 'Not now'], 3, ('Needs time',), 44))}
{block(field_label('He decides'), opts(['This week', 'In 15 days', 'Pick a day'], 3, ('In 15 days',), 40, 12.5, 6))}
<div style="display: flex; flex-direction: column">
{field_label('What comes next')}
{checkbox('The quote', True, '', quote)}
{checkbox('A technical survey', False, 'A request to Saurav; it never holds up the quote')}
{checkbox('Booked now', False, 'The booking amount and the receipt photo')}
{checkbox('Not interested, or not a fit', False, 'Close the lead with a reason').replace(f'border-bottom: 1px solid {HAIR}', 'border-bottom: 0')}
</div>
{btn('End the meeting', 'primary', 48, None, '; width: 100%')}"""
    return phone(940, behind + sheet('End the meeting', 'Manoj Tiwari · 48 min · Verified', inner, 14), None, False, '; position: relative')


def quote_when(measure=False):
    """One quote screen, at a visit or not: the two halves, the two ways in, who makes it and by when."""
    def ticks(lines):
        return ('<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px">'
                + ''.join(f'<li style="display: flex; align-items: flex-start; gap: 8px; font-size: 14px; line-height: 20px"><span style="color: {OK}; '
                          f'display: flex; padding-top: 2px">{icon("check", 15, 2.6)}</span>{t}</li>' for t in lines) + '</ul>')

    def half(picture, title, tag, lines):
        return (f'<div style="flex: 1; min-width: 0; padding: 16px 18px; border-radius: 14px; background: {GROUND}; display: flex; gap: 14px">{picture}'
                f'<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 8px"><div style="display: flex; align-items: center; gap: 8px">'
                f'<h3 style="margin: 0; font-size: 17px; line-height: 24px; font-weight: 600">{title}</h3>{tag}</div>{ticks(lines)}</div></div>')

    arrow = f'<span aria-hidden="true" style="display: flex; align-items: center; color: #9AA39C">{icon("next", 22, 2)}</span>'
    halves = (f'<section style="{CARD}; padding: 18px 20px; display: flex; flex-direction: column; gap: 14px">'
              f'<h2 style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 600">One form: the requirement is the top half of the quote</h2>'
              f'<div style="display: flex; align-items: stretch; gap: 10px">'
              + half(ic('clipboard', 48), '1. What he wants', tagx('the requirement', 'green'),
                     ['How he pays and his connection, from the lead', 'Size and type: on-grid or hybrid', 'A kit, then the parts as page 2 of the PDF',
                      'More details, folded: the roof, notes'])
              + arrow
              + half(ic('coin', 48), '2. Price and terms', '',
                     ['The price, typed for now, and the discount', 'The subsidy and the net cost: worked out', 'The payments and the last day',
                      'The warranty years, from the settings'])
              + f'</div><p style="margin: 0; {SMALL}">Saved after half 1, it is a requirement. Filled to the end, it is the quote. Every save is kept.</p></section>')

    def lane(picture, title, sub, steps):
        lis = ''.join(f'<li style="display: flex; gap: 10px; align-items: flex-start"><span style="width: 22px; height: 22px; border-radius: 50%; '
                      f'background: {INK}; color: {WHITE}; font-size: 12px; font-weight: 700; display: flex; align-items: center; justify-content: center; '
                      f'flex: none; margin-top: 1px">{i}</span><span style="font-size: 14px; line-height: 21px">{t}</span></li>' for i, t in enumerate(steps, 1))
        return (f'<section style="{CARD}; padding: 18px 20px; display: flex; flex-direction: column; gap: 14px"><div style="display: flex; align-items: center; '
                f'gap: 12px">{picture}<div style="display: flex; flex-direction: column; gap: 1px"><h2 style="margin: 0; font-size: 18px; line-height: 24px; '
                f'font-weight: 600">{title}</h2><span style="{SMALL}">{sub}</span></div></div>'
                f'<ol style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 10px">{lis}</ol></section>')

    lanes = ('<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px">'
             + lane(ic('house', 44), 'At a visit', "In the meeting at the customer's house",
                    ['Tap Requirement in the meeting: the quote screen opens', 'Fill half 1. With the photos, it is a must to end the meeting',
                     'He wants the price now? Fill half 2 and send it on WhatsApp there', 'Else End the meeting asks who makes the quote'])
             + lane(ic('phone', 44), 'Not at a visit', 'A call, WhatsApp, a walk-in, a customer back after months',
                    ['Open the lead and tap Quote', 'New quote, or Continue a draft', 'Fill both halves, Preview, Send on WhatsApp',
                     'Not now? Finish later asks who finishes it'])
             + '</div>')

    def who(picture, title, text, due):
        return (f'<section style="{CARD}; padding: 18px; display: flex; flex-direction: column; gap: 12px"><div style="display: flex; align-items: center; '
                f'gap: 12px">{picture}<h3 style="margin: 0; font-size: 17px; line-height: 24px; font-weight: 600">{title}</h3></div>'
                f'<p style="margin: 0; font-size: 14px; line-height: 20px; color: {MID}">{text}</p><div style="margin-top: auto">{due}</div></section>')

    now_due = (f'<div style="min-height: 52px; padding: 0 14px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; '
               f'font-size: 14px; font-weight: 600; color: {MID}">No due time: it goes now</div>')
    whos = (f'<h2 style="margin: 0 0 -10px; {CAPS}; color: {MID}">Who makes the quote, and by when</h2>'
            '<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; align-items: stretch">'
            + who(ic('quote', 40), 'Make it now', 'The price, the PDF and Send on WhatsApp, at once.', now_due)
            + who(ic('clock', 40), 'I finish it later', 'A task in his My Day: "Make the quote, Manoj Tiwari".', due_tiles(OWN_DUE, 'Today'))
            + who(ic('people', 40), 'The office makes it', 'On the Quote desk, with his note. Made, it comes back to him to send.',
                  due_tiles([('24 hours', 'the default'), ('6 hours', 'urgent'), ('2 hours', 'urgent')], '24 hours'))
            + '</div>'
            f'<p style="margin: -6px 0 0; font-size: 13.5px; line-height: 20px; color: {MID}">Hours skip closed time: 24 hours is the same time the next '
            'working day, and urgent hours count office hours, 10 am to 7 pm. Each choice shows the time it gives. An urgent request rings the desk.</p>')

    def note(picture, title, text):
        return (f'<section style="{CARD}; padding: 16px 18px; display: flex; align-items: flex-start; gap: 14px">{picture}<div style="display: flex; '
                f'flex-direction: column; gap: 2px"><h3 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">{title}</h3>'
                f'<p style="margin: 0; font-size: 14px; line-height: 20px; color: {MID}">{text}</p></div></section>')

    notes = ('<div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px">'
             + note(pic('inverter', 40), 'No part is left to the office',
                    'The kit and Arka fill every part: the inverter from the size, the type and the phase, Deye by default. A part not in the list is '
                    'typed. Unsure of something? Send the whole quote to the office with a note.')
             + note(ic('gear', 40), 'Off-grid: being built',
                    'Only on-grid and hybrid for now. Off-grid shows greyed, with Being built, on the phone and the PC until it is built.')
             + '</div>')
    sub = ('At the customer\'s house or not, the executive opens the same screen from the lead page. Only a meeting\'s musts differ. '
           'Sample: Gaurav and Manoj Tiwari. Solution, section 20 (request R53).')
    b = board(1280, 1148, 'One quote screen, at a visit or not', sub, halves + '\n' + lanes + '\n' + whos + '\n' + notes, measure, 24)
    return b.replace('<header ', QSVG + '<header ', 1)


for _fn in (quote_send, quote_build_win, quote_number):
    _fn.head = POPPINS   # these boards show pages of the PDF

BOARDS = [
    ('QuoteWhen', 'One quote screen, at a visit or not', 1280, 1148, quote_when, True),
    ('QuoteWho', 'Finish later: who makes the quote, and by when, phone', 390, 860, quote_who, False),
    ('QuoteMeetingEnd', 'End the meeting, with who makes the quote, phone', 390, 940, quote_meeting_end, False),
    ('QuoteFlow', 'Making a quote, in five steps', 1280, 732, quote_flow, True),
    ('QuoteNumber', 'The quote number', 1200, 913, quote_number, True),
    ('QuoteFile', "The customer's quote file, phone", 390, 789, quote_file, True),
    ('QuoteBuild', 'Making the quote, phone', 390, 1750, quote_build, True),
    ('QuotePick', 'Picking a part, phone', 390, 860, quote_pick, False),
    ('QuoteAddProduct', 'Adding a product, phone', 390, 860, quote_add, False),
    ('QuoteSend', 'Preview and send, phone', 390, 1141, quote_send, True),
    ('QuoteBuildWindows', 'Making the quote, PC', 1366, 1177, quote_build_win, False),
    ('QuoteProductsWindows', 'Settings, Quote Maker, Products, PC', 1366, 1013, quote_products_win, False),
]
