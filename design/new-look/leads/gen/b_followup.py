# After the Build 20 test (request R93, 3 Dec 2026): one talk, one entry. The lead page on the phone with nothing
# repeated, the one Log sheet, the Activity with one row for one entry (docs/leads-visits-quotes.md, section 26),
# and the day on the map without a ring for every position (docs/attendance-leave-and-live.md, section 4).
import base64
import io
import os

from b_art3d import ic
from b_live import ARYAN_STOPS, OFFICE, Map, _curve, _d, figures, stop_row
from b_parts import block, field_label, opt, opts
from b_screens3d import ring4
from b_step1 import H1, H2, SMALL, board, caps_row, frame, two
from lib import (AMB_T, BLU, CAPS, CARD, ELL, FONT, GREEN, GROUND, HAIR, INK, LINE, MID, NUM, OK, OK_T, QUIET, TINT, WHITE, btn, chip, defs3d,
                 group_label, icon, list_card, phone, pill, segmented, text_link, top_bar)

HERE = os.path.dirname(os.path.abspath(__file__))
NEW_LOOK = os.path.dirname(os.path.dirname(HERE))
REPO = os.path.dirname(os.path.dirname(NEW_LOOK))
TODAY_SHOT = os.path.join(NEW_LOOK, 'followup', 'today-lead-page-build20.png')   # the Build 20 screenshot, as tested


def _b64(path):
    return base64.b64encode(open(path, 'rb').read()).decode()


def wa(size=22):
    """The WhatsApp icon Bharat gave on 25 Nov, unchanged."""
    p = os.path.join(REPO, 'app', 'assets', 'brand', 'whatsapp.png')
    return f'<img src="data:image/png;base64,{_b64(p)}" width="{size}" height="{size}" alt="" style="flex: none; display: block">'


def today_img(width=390):
    """The lead page of Build 20 as a picture (a JPEG copy keeps the board small)."""
    from PIL import Image
    im = Image.open(TODAY_SHOT).convert('RGB')
    buf = io.BytesIO()
    im.save(buf, 'JPEG', quality=82)
    h = round(im.height * width / im.width)
    return (f'<img src="data:image/jpeg;base64,{base64.b64encode(buf.getvalue()).decode()}" width="{width}" height="{h}" '
            f'alt="The lead page in Build 20" style="display: block">'), h


# ---- the entry --------------------------------------------------------------------------------------------------

def sentence(stand, pairs):
    """Arka's sentence for an entry: where the customer stands, then each part with its label."""
    out = [f'<span style="font-weight: 600">{stand}.</span>']
    out += [f'<span style="color: {QUIET}">{k}:</span> {v}.' for k, v in pairs]
    return ' '.join(out)


TICK = (f'<span style="display: inline-flex; align-items: center; gap: 3px; color: {OK_T}; font-weight: 600; font-size: 12.5px; line-height: 18px; '
        f'white-space: nowrap">{icon("check", 13, 2.6)}In the call log</span>')


def words(text, mt=4):
    return (f'<span style="margin-top: {mt}px; padding-left: 10px; border-left: 2px solid #CBD1CB; font-size: 13px; line-height: 19px; color: {MID}; '
            f'display: block">{text}</span>')


def entry_row(pic, head, time, who, body, said=None, verified=False, last=False, quiet=False):
    """One row of the Activity: how and when in the head, then the sentence. No box, no second row."""
    rail = '' if last else f'<span style="flex: 1; width: 1px; background: {LINE}; margin-top: 4px"></span>'
    col = MID if quiet else INK
    return (f'<li style="display: flex; gap: 12px">'
            f'<div style="flex: none; width: 30px; display: flex; flex-direction: column; align-items: center">{ic(pic, 28)}{rail}</div>'
            f'<div style="flex: 1; min-width: 0; padding: 3px 0 {4 if last else 18}px; display: flex; flex-direction: column; gap: 2px">'
            f'<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 10px">'
            f'<span style="display: flex; flex-wrap: wrap; align-items: center; gap: 0 8px; font-size: 14px; line-height: 20px; font-weight: 600">'
            f'{head}{TICK if verified else ""}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; flex: none; {NUM}">{time}</span></div>'
            f'<span style="font-size: 13.5px; line-height: 20px; color: {col}">{body}</span>{words(said) if said else ""}'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{who}</span></div></li>')


def day(label, rows, first=False, right=''):
    return (f'<div style="margin: {0 if first else 16}px 0 10px; display: flex; align-items: center; justify-content: space-between">'
            f'<h3 style="margin: 0; {CAPS}; color: {QUIET}">{label}</h3>{right}</div>'
            f'<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column">' + ''.join(rows) + '</ul>')


RITU_TODAY = sentence('Comparing installers', [('Concern', 'price'), ('Promised', 'quote with ZAM'), ('Next', 'Aryan calls Fri 6 Nov')])
RITU_WORDS = 'Has ours and one more. Decides by Friday.'


def mark(n, pos):
    """A numbered tag on the compare board."""
    return (f'<span style="position: absolute; {pos}; min-width: 20px; height: 20px; padding: 0 6px; box-sizing: border-box; border-radius: 10px; '
            f'background: {BLU}; color: {WHITE}; font-size: 11px; line-height: 20px; font-weight: 700; text-align: center; white-space: nowrap; '
            f'box-shadow: 0 1px 3px rgba(20, 32, 26, 0.3); {NUM}">{n}</span>')


# ---- the lead page on the phone ---------------------------------------------------------------------------------

def stands_card(margin='12px 20px 0', tag='', office=True):
    heard = (f'<p style="margin: 0; padding: 7px 10px; border-radius: 10px; background: #FFF3D6; color: #6B4100; font-size: 13px; line-height: 19px">'
             f'<b style="font-weight: 600">To the office:</b> price, ZAM costs too much</p>') if office else ''
    return f'''<section aria-label="Where it stands" style="position: relative; margin: {margin}; {CARD}; padding: 12px 16px; display: flex; flex-direction: column; gap: 8px; flex: none">
{tag}{caps_row('Where it stands', QUIET, f'<span style="{SMALL}; {NUM}">Today 11:40 am</span>')}
<div><p style="margin: 0; font-size: 17px; line-height: 24px; font-weight: 700">Comparing installers</p>
<p style="margin: 0; display: flex; flex-wrap: wrap; align-items: center; gap: 0 6px; {SMALL}">Aryan · call, 6 min · {TICK}</p></div>
<dl style="margin: 0; display: grid; grid-template-columns: 74px 1fr; gap: 6px 8px; font-size: 14px; line-height: 20px">
<dt style="color: {QUIET}">Concern</dt><dd style="margin: 0; font-weight: 600">Price</dd>
<dt style="color: {QUIET}">Promised</dt><dd style="margin: 0; font-weight: 600; display: flex; flex-wrap: wrap; align-items: center; gap: 4px 8px">Quote with ZAM {pill('Not sent yet', 'amber')}</dd>
</dl>
{words(RITU_WORDS, 0)}
{heard}
</section>'''


def next_card(margin='0 20px', tag=''):
    return f'''<section aria-label="Next action" style="position: relative; margin: {margin}; {CARD}; padding: 14px 16px; display: flex; flex-direction: column; gap: 12px; flex: none">
{tag}{caps_row('Next action · Aryan', QUIET, pill('In 4 days', 'blue'))}
<div style="display: flex; align-items: center; gap: 12px">{ic('phone', 40)}
<div style="min-width: 0"><p style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 700">Call Ritu</p>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {MID}; {NUM}">Fri 6 Nov, 11:00 am</p></div></div>
{two(btn('Call now', 'primary', 46, 'phone'), btn('Log', 'outline', 46, 'pencil'), '1.5fr 1fr')}
</section>'''


def action(pic, label):
    return (f'<button style="height: 44px; border: 1px solid {LINE}; background: {WHITE}; border-radius: 12px; font-family: inherit; display: flex; '
            f'align-items: center; justify-content: center; gap: 7px; font-size: 13px; font-weight: 600; color: {INK}; padding: 0 6px">{pic}{label}</button>')


def strip(tag=''):
    def part(name, done):
        m = (f'<span style="width: 16px; height: 16px; border-radius: 50%; background: {OK}; color: {WHITE}; display: flex; align-items: center; '
             f'justify-content: center; flex: none">{icon("check", 10, 3.2, flat=True)}</span>' if done else
             f'<span style="width: 16px; height: 16px; border-radius: 50%; border: 1.5px dashed #9AA39C; box-sizing: border-box; flex: none"></span>')
        return (f'<span style="display: flex; align-items: center; gap: 5px; font-size: 12.5px; line-height: 18px; font-weight: 600; '
                f'color: {INK if done else MID}">{m}{name}</span>')
    return (f'<a href="#" aria-label="Progress: contact, visit and quote done, booking open" style="position: relative; margin: 12px 20px 0; height: 44px; '
            f'padding: 0 8px 0 14px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 12px; display: flex; align-items: center; '
            f'justify-content: space-between; gap: 6px; text-decoration: none; color: {INK}; flex: none; box-sizing: border-box">{tag}'
            + part('Contact', 1) + part('Visit', 1) + part('Quote', 1) + part('Booking', 0)
            + f'<span style="color: #9AA39C; display: flex">{icon("next", 18, 2, flat=True)}</span></a>')


def activity():
    flt = f'<a href="#" style="font-size: 13px; line-height: 18px; font-weight: 600; color: {GREEN}; text-decoration: none">Filter</a>'
    return (day('Today', [
        entry_row('phone', 'Call · 6 min', '11:40 am', 'Aryan', RITU_TODAY, RITU_WORDS, True),
        entry_row('missed', '2 tries, no answer', '10:50 am', 'Aryan · 10:05 and 10:50 am', 'Counted on the follow-up', quiet=True),
    ], True, flt) + day('Sat 31 Oct', [
        entry_row('phone', 'Visit feedback', '5:40 pm', 'Anjali · 3 min', sentence('Has a concern', [('Concern', 'price')]),
                  'Thinks ZAM costs too much.', True),
        entry_row('quote', 'Quote sent · 4 kW on-grid', '5:10 pm', 'Aryan', '0124 on WhatsApp · ₹2,40,000 · valid until 15 Nov', quiet=True),
        entry_row('house', 'Site visit · met Ritu and Rajesh', '12:30 pm', 'Aryan · meeting verified',
                  sentence('Wants a quote', [('Concern', 'none'), ('Promised', 'the quote, today'), ('Next', 'Aryan makes the quote today')])),
    ]) + day('Thu 29 Oct', [
        entry_row('phone', 'Call · 4 min', '10:31 am', 'Anjali',
                  sentence('Wants a visit', [('Concern', 'none'), ('Promised', 'a visit'), ('Next', 'Aryan visits Sat 31 Oct')]), None, True, last=True),
    ]))


def lead_page2(measure=False, marks=False):
    t = (lambda n, pos='top: -9px; right: 10px': mark(n, pos)) if marks else (lambda n, pos='': '')
    body = f'''{top_bar('Leads', '#')}
<header style="position: relative; padding: 2px 20px 12px; display: flex; align-items: center; gap: 14px; flex: none">
{ring4(56, [1, 1, 1, 0], 'RA', GROUND)}
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
<h1 style="{H2}; display: flex; align-items: center; gap: 6px">Ritu Agrawal {ic('flame', 22)}</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}; {ELL}">AG1042 · Sikandra · 4 kW on-grid</p>
</div>{t('2 · 7', 'top: 4px; right: 30px')}
</header>
{next_card(tag=t('3 · 4'))}
{stands_card(tag=t('1 · 5'))}
<div style="margin: 12px 20px 0; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px; flex: none">
{action(wa(), 'WhatsApp')}{action(ic('calendar', 24), 'Visit')}{action(ic('quote', 24), 'Quote')}</div>
{strip(t('6'))}
<div id="fu-tabs" style="flex: none">{segmented(['Activity', 'Quotes 1', 'Visits 1', 'Details'], 'Activity', 38, 13, '14px 20px 0')}</div>
<section aria-label="Activity" style="margin: 14px 20px 0; flex: none">
{activity()}
</section>
<div style="height: 12px; flex: none"></div>'''
    return phone(1559, body, 'Leads', measure)


# ---- today beside proposed --------------------------------------------------------------------------------------

MOVES = [
    ('1', 'Two lines under the name', 'The card Where it stands'),
    ('2', 'The chips: how they pay, the rating, with whom', 'The rating beside the name; with whom in the card\'s label; how they pay in Details'),
    ('3', 'The Call and Log tiles', 'The card\'s two buttons'),
    ('4', 'Call now and Can\'t today', 'Call now and Log; Not today is inside Log'),
    ('5', 'Four lines under the buttons', 'The card Where it stands'),
    ('6', 'Progress in four rows, and To win', 'One strip; a tap opens the card'),
    ('7', 'Why Hot, a card', 'Opens from the rating\'s picture'),
]
TODAY_MARKS = [('1', 157), ('2', 193), ('3', 252), ('4', 451), ('5', 564), ('6', 850), ('7', 1170)]   # the tags' tops on the screenshot
SCREEN = 844   # one phone screen
TODAY_ACTIVITY, NEW_ACTIVITY = 1308, 630   # where the Activity's tabs start, measured on the two pages


def fold(left):
    return f'<span aria-hidden="true" style="position: absolute; left: {left}px; top: {SCREEN}px; width: 390px; border-top: 2px dashed {BLU}"></span>'


FOLD_LABEL = (f'<span style="position: absolute; left: 50%; top: {58 + SCREEN - 11}px; transform: translateX(-50%); padding: 2px 10px; border-radius: 10px; '
              f'background: {BLU}; color: {WHITE}; font-size: 12px; line-height: 18px; font-weight: 600; white-space: nowrap">The first screen ends here</span>')


def col_head(title, sub):
    return (f'<div style="display: flex; flex-direction: column; gap: 2px"><h2 style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 700">{title}</h2>'
            f'<p style="margin: 0; font-size: 13px; line-height: 19px; color: {MID}">{sub}</p></div>')


def lead_page_compare(measure=False):
    img, h = today_img()
    new = lead_page2(True, True).replace('<div id="root" ', '<div ', 1)
    tags = ''.join(mark(n, f'left: 398px; top: {y}px') for n, y in TODAY_MARKS)
    rows = ''.join(
        f'<li style="display: grid; grid-template-columns: 26px 1fr; gap: 2px 8px; padding: 10px 0; border-bottom: 1px solid {HAIR}">'
        f'<span style="grid-row: 1 / 3; position: relative; height: 20px">{mark(n, "left: 0; top: 0")}</span>'
        f'<span style="font-size: 13px; line-height: 19px; color: {MID}">{a}</span>'
        f'<span style="font-size: 14px; line-height: 20px; font-weight: 600">{b}</span></li>' for n, a, b in MOVES)
    legend = f'''<aside style="position: relative; width: 300px; flex: none; display: flex; flex-direction: column; gap: 14px; padding-top: 58px">
<div style="{CARD}; padding: 14px 16px 6px"><p style="margin: 0 0 2px; {CAPS}; color: {QUIET}">What moves where</p>
<ul style="list-style: none; margin: 0; padding: 0">{rows}</ul></div>
{figures([(f'{TODAY_ACTIVITY} px', 'Activity starts, today', AMB_T), (f'{NEW_ACTIVITY} px', 'Activity starts, proposed', OK_T)], '12px 14px', '0', 20)}
<p style="margin: 0; font-size: 13px; line-height: 19px; color: {MID}">A phone screen is 844 px high here. Today the Activity starts a screen and a half down; proposed, it starts on the first screen. Follow-up buttons on the page: 5 today (Call, Log, Call now, Can't today, the menu), 2 proposed.</p>
{FOLD_LABEL}
</aside>'''
    left = f'''<div style="width: 430px; flex: none; display: flex; flex-direction: column; gap: 12px">{col_head('Today, Build 20', 'The same lead, from the app\'s own screenshot')}
<div style="position: relative; width: 430px; height: {h}px"><div style="width: 390px; border-radius: 18px; overflow: hidden; border: 1px solid {LINE}">{img}</div>{tags}{fold(0)}</div></div>'''
    right = f'''<div style="width: 390px; flex: none; display: flex; flex-direction: column; gap: 12px">{col_head('Proposed', 'Nothing said twice; one button to log')}
<div style="position: relative; width: 390px"><div style="border-radius: 18px; overflow: hidden; border: 1px solid {LINE}">{new}</div>{fold(0)}</div></div>'''
    inner = f'<div style="display: flex; align-items: flex-start; gap: 28px">{left}{legend}{right}</div>'
    return board(1284, 1804, 'The lead page on the phone: today and proposed',
                 'One talk is one entry. It is read in one card, Where it stands, and recorded from one button, Log. The numbers show where each part of '
                 'today\'s page goes.', inner, measure, 22)


# ---- the Log sheet ----------------------------------------------------------------------------------------------

def sheet_card(title, sub, inner, gap=14):
    return (f'<section style="background: {WHITE}; border: 1px solid {LINE}; border-radius: 20px; padding: 8px 18px 18px; display: flex; flex-direction: column; '
            f'gap: {gap}px"><span aria-hidden="true" style="width: 36px; height: 4px; border-radius: 2px; background: #CBD1CB; align-self: center"></span>'
            f'<div style="display: flex; flex-direction: column; gap: 2px"><h2 style="margin: 0; font-size: 20px; line-height: 26px; font-weight: 700; '
            f'letter-spacing: -0.01em">{title}</h2><p style="margin: 0; display: flex; flex-wrap: wrap; align-items: center; gap: 0 6px; {SMALL}">{sub}</p></div>'
            f'{inner}</section>')


def big_row(pic, title, sub, on=False, last=False):
    st = f'border: 1.5px solid {GREEN}; background: {TINT}' if on else f'border: 1px solid #D5DAD3; background: {WHITE}'
    return (f'<button style="min-height: 64px; padding: 8px 12px; border-radius: 14px; {st}; font-family: inherit; display: flex; align-items: center; gap: 12px; '
            f'text-align: left; color: {INK}; box-sizing: border-box">{ic(pic, 36)}<span style="display: flex; flex-direction: column; gap: 1px; min-width: 0">'
            f'<span style="font-size: 15px; line-height: 20px; font-weight: 600">{title}</span><span style="{SMALL}">{sub}</span></span></button>')


def chips(items, on=(), h=34):
    return '<div style="display: flex; flex-wrap: wrap; gap: 6px">' + ''.join(
        opt(t, t in on, h, 13).replace('padding: 4px 8px', 'padding: 4px 12px').replace('border-radius: 12px', f'border-radius: {h // 2}px') for t in items) + '</div>'


def saves_as():
    return (f'<div style="padding: 10px 12px; border-radius: 12px; border: 1.5px solid #CFE3D5; background: #F6FAF7; display: flex; flex-direction: column; gap: 4px">'
            f'<span style="{CAPS}; color: {OK_T}">Saves as</span><span style="font-size: 13.5px; line-height: 20px">{RITU_TODAY}</span></div>')


def log_sheet(measure=False):
    due = 'Call Ritu · due Fri 6 Nov, 11:00 am'
    f1 = sheet_card('What happened?', due, f'''<div style="display: flex; flex-direction: column; gap: 8px">
{big_row('phone', 'Talked', 'On a call, on WhatsApp, at the office or at the site', True)}
{big_row('missed', 'No answer', 'A try Arka did not see. Saved as a note')}
{big_row('clock', 'Not today', 'Another day, with the reason')}
</div>
<a href="#" style="align-self: center; font-size: 14px; line-height: 20px; font-weight: 600; color: {GREEN}; text-decoration: none">Note only</a>''')

    nxt = (f'<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; gap: 12px">'
           f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 1px"><span style="font-size: 14px; line-height: 20px; font-weight: 600">'
           f'Aryan calls Fri 6 Nov, 11:00 am</span><span style="{SMALL}">Set by Arka · follow-up 2 of 4 after the quote</span></span>{text_link("Change")}</div>')
    promise = (chips(['Nothing', 'The quote', 'A new price', 'The documents list', 'An answer', 'A visit'], ('The quote',))
               + f'<label style="height: 40px; padding: 0 12px; border: 1px solid #D5DAD3; border-radius: 12px; display: flex; align-items: center; '
                 f'box-sizing: border-box; font-size: 14px; color: {INK}">with ZAM<span aria-hidden="true" style="width: 1.5px; height: 18px; background: {GREEN}; '
                 f'margin-left: 1px"></span></label>')
    f2 = sheet_card('Ritu Agrawal', f'Call · 6 min · {TICK}', f'''{block(field_label('Where does Ritu stand?'), opts(['Ready to book', 'Wants a visit', 'Wants a quote', 'Thinking it over', 'Family or money', 'Comparing installers', 'Call me later', 'Not interested'], 2, ('Comparing installers',), 38, 13, 6), 6)}
{block(field_label('Concern'), chips(['None', 'Price', 'Loan or money', 'Family to decide', 'Papers', 'Technical', 'Trust', 'Other'], ('Price',)), 6)}
{block(field_label('We promised'), promise, 6)}
{block(field_label('Next action'), nxt, 6)}
{saves_as()}
<a href="#" style="font-size: 14px; line-height: 20px; font-weight: 600; color: {GREEN}; text-decoration: none">Add the customer's words</a>
{btn('Save', 'primary', 48, None, '; width: 100%')}''', 12)

    def nt(pic, title, sub, last=False):
        bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
        return (f'<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {bd}">{ic(pic, 34)}<span style="flex: 1; min-width: 0; display: flex; '
                f'flex-direction: column; gap: 1px"><span style="font-size: 15px; line-height: 20px; font-weight: 600">{title}</span><span style="{SMALL}">{sub}</span>'
                f'</span><span style="color: #9AA39C; display: flex">{icon("next", 18, 2, flat=True)}</span></div>')
    f3 = sheet_card('Not today?', due, f'''<div style="display: flex; flex-direction: column; margin: -6px 0">
{nt('calendar', 'The customer asked for another day', 'The day Ritu gave, up to 30 days. After a talk')}
{nt('tasks', 'My day is full', 'Once, to the next working day')}
{nt('box', 'Waiting on our side', 'The quote, a price or an answer from the office')}
{nt('swap', 'Ask for a cover call', 'Anjali calls once. The lead stays yours', True)}
</div>''')

    row = (f'<div style="{CARD}; padding: 14px 16px 6px"><p style="margin: 0 0 10px; {CAPS}; color: {QUIET}">In the Activity: one row</p>'
           f'<ul style="list-style: none; margin: 0; padding: 0">{entry_row("phone", "Call · 6 min", "11:40 am", "Aryan", RITU_TODAY, RITU_WORDS, True, True)}</ul></div>')
    f4 = f'<div style="display: flex; flex-direction: column; gap: 12px">{row}{stands_card("0", office=False)}</div>'

    frames = [
        frame(1, 'Log opens on one question', f1, 'Log is the only button for a follow-up. After a call from Arka that connected, the sheet opens by itself on Talked, with the call\'s minutes.'),
        frame(2, 'Talked: four parts, three taps', f2, 'Arka writes the sentence, and shows it before Save. Nobody types to leave a good remark; the customer\'s own words can be added as one line.'),
        frame(3, 'Not today: the same honest choices', f3, 'Can\'t today moves into the same sheet. Its rules do not change: each choice shows only when it is allowed.'),
        frame(4, 'What it leaves: one row and one card', f4, 'The same entry in the same words: its row in the Activity, and the card Where it stands on the lead page while it is the newest. A promise shows a tick once Arka sees it done.'),
    ]
    inner = ('<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 24px; align-items: start">\n' + '\n'.join(frames) + '\n</div>')
    return board(1640, 1226, 'Log: one sheet for every follow-up',
                 'Today a follow-up is answered from five places through three sheets that ask different things. Proposed: one button, Log, and one sheet. '
                 'A talk is saved as one entry with four parts: where the customer stands, the concern, what we promised, and the next action Arka sets.',
                 inner, measure, 26)


# ---- the day on the map -----------------------------------------------------------------------------------------

TRIP1 = [(150, 250), (230, 215), (290, 198), (400, 250), (470, 292), (540, 262), (610, 240)]   # office to Kamla Nagar, about 6 km
TRIP2 = [(540, 345), (575, 295), (610, 240), (600, 110), (520, 120)]                         # Sanjay Place to Dayal Bagh, about 4 km
PICKED = (400, 250)                                                                         # where the phone was at 11:02 am
T0, T1 = 10 * 60, 16 * 60                                                                   # the bar: 10 am to 4 pm


def _trip(m, pts):
    d = _d(_curve(pts), lambda p: m.pt(*p))
    return (f'<path d="{d}" fill="none" stroke="{WHITE}" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
            f'<path d="{d}" fill="none" stroke="{GREEN}" stroke-width="4.5" stroke-linecap="round" stroke-linejoin="round"/>')


def time_bar():
    def x(mins):
        return (mins - T0) / (T1 - T0) * 100
    stops = [(602, 642), (680, 760), (775, 810), (835, 935)]
    trips = [(642, 680), (810, 835)]
    seg = ''.join(f'<span style="position: absolute; left: {x(a):.2f}%; width: {x(b) - x(a):.2f}%; top: 0; height: 10px; border-radius: 5px; background: {INK}"></span>'
                  for a, b in stops)
    seg += ''.join(f'<span style="position: absolute; left: {x(a):.2f}%; width: {x(b) - x(a):.2f}%; top: 3px; height: 4px; border-radius: 2px; background: {GREEN}"></span>'
                   for a, b in trips)
    hours = ''.join(f'<span style="position: absolute; left: {x(h * 60):.2f}%; top: 16px; transform: translateX(-50%); font-size: 11px; line-height: 14px; '
                    f'color: {QUIET}; {NUM}">{h if h <= 12 else h - 12}</span>' for h in range(10, 17))
    at = x(11 * 60 + 2)
    thumb = (f'<span style="position: absolute; left: {at:.2f}%; top: -7px; transform: translateX(-50%); width: 24px; height: 24px; border-radius: 50%; '
             f'background: {WHITE}; border: 3px solid {GREEN}; box-sizing: border-box; box-shadow: 0 1px 4px rgba(20, 32, 26, 0.3)"></span>'
             f'<span style="position: absolute; left: {at:.2f}%; top: -34px; transform: translateX(-50%); padding: 2px 8px; border-radius: 9px; background: {INK}; '
             f'color: {WHITE}; font-size: 11.5px; line-height: 16px; font-weight: 600; white-space: nowrap; {NUM}">11:02 am</span>')
    return (f'<div role="slider" aria-label="The time shown on the map" aria-valuetext="11:02 am" style="position: relative; height: 32px; margin: 30px 10px 0">'
            f'<span style="position: absolute; left: 0; right: 0; top: 3px; height: 4px; border-radius: 2px; background: #D9DED4"></span>{seg}{hours}{thumb}</div>')


def trip_row(to, times, km):
    return (f'<div style="min-height: 44px; display: flex; align-items: center; gap: 12px; padding: 4px 14px; box-sizing: border-box; background: #F6FAF7">'
            f'<span style="width: 22px; display: flex; justify-content: center; flex: none"><span style="width: 4px; height: 26px; border-radius: 2px; background: {GREEN}"></span></span>'
            f'<span style="flex: 1; min-width: 0; display: flex; flex-direction: column"><span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {OK_T}; {ELL}">'
            f'Trip to {to}</span><span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {NUM}">{times}</span></span>'
            f'<span style="font-size: 13px; line-height: 18px; color: {MID}; flex: none; {NUM}">{km}</span></div>')


def day_map(measure=False):
    mw, mh = 350, 250
    m = Map(mw, mh, 385, 216, 0.6, 0.9)
    svg = (f'<svg width="{mw}" height="{mh}" aria-hidden="true" style="position: absolute; left: 0; top: 0; display: block; overflow: visible">'
           f'{_trip(m, TRIP1)}{_trip(m, TRIP2)}</svg>')
    stops = '\n'.join(m.stop(x, y, i + 1) for i, (x, y) in enumerate(ARYAN_STOPS) if (x, y) != OFFICE)
    pin = m.pin(*PICKED, 'AR', 'trail', 36, acc=16, label='11:02 am', below=False)
    legend = (f'<p style="margin: 0; display: flex; flex-wrap: wrap; gap: 4px 14px; font-size: 12.5px; line-height: 18px; color: {QUIET}">'
              f'<span style="display: inline-flex; align-items: center; gap: 6px"><span style="width: 14px; height: 10px; border-radius: 5px; background: {INK}"></span>A stop</span>'
              f'<span style="display: inline-flex; align-items: center; gap: 6px"><span style="width: 14px; height: 4px; border-radius: 2px; background: {GREEN}"></span>A visit\'s trip</span>'
              f'<span style="display: inline-flex; align-items: center; gap: 6px"><span style="width: 14px; height: 4px; border-radius: 2px; background: #D9DED4"></span>Between two positions</span></p>')
    rows = [stop_row(1, 'Office, Shastripuram', '10:02 to 10:42 am', '40 min'),
            trip_row('Rakesh Sharma', '10:42 to 11:20 am · 38 min', '6 km'),
            stop_row(2, 'Rakesh Sharma, Kamla Nagar', '11:20 am to 12:40 pm · visit', '1 h 20 min'),
            stop_row(3, 'Sanjay Place', '12:55 to 1:30 pm', '35 min'),
            trip_row('Mukesh Jain', '1:30 to 1:55 pm · 25 min', '4 km'),
            stop_row(4, 'Mukesh Jain, Dayal Bagh', '1:55 to 3:35 pm · visit', '1 h 40 min')]
    days = ('<div style="display: flex; gap: 8px; overflow: hidden">' + chip('Today', True, 34) + chip('Yesterday', False, 34) + chip('Sun 29 Nov', False, 34)
            + chip('Sat 28 Nov', False, 34) + '</div>')
    body = f'''{top_bar('Last seen', '#', 'Aryan', right=False)}
<main style="padding: 4px 20px 20px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px; min-width: 0">
<h1 style="margin: 0; font-size: 20px; line-height: 26px; font-weight: 700; letter-spacing: -0.01em">Tuesday, 1 December</h1>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {NUM}">First seen 10:02 am · last seen 3:40 pm</span>
</div>
{pill('In', 'green')}
</div>
<div style="position: relative; height: {mh}px; flex: none; overflow: hidden; border-radius: 16px; border: 1px solid {LINE}">
{m.base()}
{m.places(skip=('Dayal Bagh', 'Kamla Nagar', 'Shastripuram', 'Sanjay Place', 'Sikandra'))}
{svg}
{m.office(label=False)}
{stops}
{pin}
{m.credit()}
</div>
<section aria-label="Where at a time" style="{CARD}; padding: 12px 14px 12px; display: flex; flex-direction: column; gap: 10px">
{caps_row('Where at a time', QUIET, f'<span style="{SMALL}">Drag, or tap a time</span>')}
{time_bar()}
<p style="margin: 6px 0 0; font-size: 14px; line-height: 20px"><b style="font-weight: 600">On the way to Rakesh Sharma.</b> <span style="color: {MID}">From the 11:02 am position, exact to about 15 m.</span></p>
{legend}
</section>
{figures([('4', 'stops', INK), ('2', 'visits', INK), ('10 km', 'on trips', INK)], '12px 16px', '0', 20)}
{group_label('The day', None, MID, '4px 0 0')}
{list_card(rows)}
{group_label('Other days', None, MID, '4px 0 0')}
{days}
<p style="margin: 0; font-size: 12.5px; line-height: 18px; color: {QUIET}">A position is stored every 10 minutes, and every minute on a visit's trip. The map shows the stops, the trips and the one time picked. Kept 7 days.</p>
</main>'''
    return phone(1217, body, None, measure)


BOARDS = [
    ('LeadPage2', 'The lead page on the phone, one entry in one place, proposed', 390, 1559, lead_page2, True),
    ('LeadPageCompare', 'The lead page on the phone: today and proposed', 1284, 1804, lead_page_compare, True),
    ('LogSheet', 'Log: one sheet for every follow-up, proposed', 1640, 1226, log_sheet, True),
    ('DayMap', 'The day on the map: stops, visit trips and one time, proposed', 390, 1217, day_map, True),
]
