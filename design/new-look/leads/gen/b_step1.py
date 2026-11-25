# Step 1, Part A (request R37): the new boards for the visit, the meeting, the first call, Ask once, closing a lead,
# the location check and the update popup. The rules are in docs/leads-visits-quotes.md (sections 4 to 6 and 11 to 17).
from b_art3d import ic
from b_leads_phone import lead_row
from b_parts import (DASHED, GREY_T, block, field_label, location_line, money_field, opt, opts, rating, ring4, sheet, steps_at, steps_line,
                     tagx, visit_bar)
from b_screens3d import home_morning
from lib import (AMB_T, CAPS, CARD, ELL, FONT, GREEN, GROUND, HAIR, INK, LINE, MID, NUM, OK, OK_T, QUIET, RED_T, TINT, WHITE, avatar, btn, chip,
                 defs3d, group_label, icon, list_card, notice, phone, segmented, text_link, top_bar)

H1 = 'margin: 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.02em'
H2 = 'margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em'
TITLE = 'margin: 0; font-size: 18px; line-height: 24px; font-weight: 600'
SUB = f'margin: 0; font-size: 14px; line-height: 20px; color: {MID}'
SMALL = f'font-size: 12.5px; line-height: 18px; color: {QUIET}'
LINK = f'font-size: 14px; line-height: 20px; font-weight: 600; color: {GREEN}; text-decoration: none'


# ---- pieces -----------------------------------------------------------------

def card(inner, gap=12, pad='16px'):
    return f'<section style="{CARD}; padding: {pad}; display: flex; flex-direction: column; gap: {gap}px">{inner}</section>'


def caps_row(left, color=QUIET, right=''):
    return (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="{CAPS}; color: {color}">{left}</span>'
            f'{right}</div>')


def two(a, b, cols='1.4fr 1fr'):
    return f'<div style="display: grid; grid-template-columns: {cols}; gap: 8px">{a}{b}</div>'


def links(*items):
    sep = f'<span aria-hidden="true" style="color: #B9C2BB">·</span>'
    return ('<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 4px 10px">'
            + sep.join(f'<a href="#" style="{LINK}">{t}</a>' for t in items) + '</div>')


def code_boxes(digits, size=52):
    cells = []
    for i in range(4):
        d = digits[i] if i < len(digits) else ''
        focus = i == len(digits)
        border = f'2px solid {GREEN}' if focus else '1px solid #C9D0C9'
        caret = (f'<span aria-hidden="true" style="width: 2px; height: {size // 2}px; background: {GREEN}"></span>' if focus else '')
        cells.append(f'<span style="width: {size}px; height: {size + 8}px; border-radius: 12px; border: {border}; background: {WHITE}; display: flex; '
                     f'align-items: center; justify-content: center; font-size: {size // 2}px; font-weight: 700; box-sizing: border-box; {NUM}">{d}{caret}</span>')
    return (f'<div role="group" aria-label="The customer\'s code, 4 digits" style="display: flex; gap: 10px; justify-content: center">'
            + ''.join(cells) + '</div>')


def must_line(pic, title, sub, right, last=False):
    bd = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return (f'<div style="display: flex; align-items: center; gap: 12px; padding: 10px 0; {bd}">{ic(pic, 36)}'
            f'<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 15px; line-height: 20px; font-weight: 600">{title}</p>'
            f'<p style="margin: 0; {SMALL}">{sub}</p></div>{right}</div>')


def done_mark(text='Saved'):
    return (f'<span style="display: inline-flex; align-items: center; gap: 4px; font-size: 13px; line-height: 18px; font-weight: 600; color: {OK_T}; '
            f'flex: none">{icon("check", 15, 2.6)}{text}</span>')


def radio(text, on=False, sub='', dim=False):
    if on:
        dot = (f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 2px solid {GREEN}; display: flex; align-items: center; '
               f'justify-content: center; box-sizing: border-box; flex: none"><span style="width: 10px; height: 10px; border-radius: 50%; background: {GREEN}"></span></span>')
    else:
        dot = f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 1.5px solid {"#C9D0C9" if dim else "#9AA39C"}; box-sizing: border-box; flex: none"></span>'
    c = GREY_T if dim else INK
    s = f'<span style="{SMALL}">{sub}</span>' if sub else ''
    return (f'<label style="display: flex; align-items: flex-start; gap: 10px; padding: 8px 0"><span style="padding-top: 1px; display: flex">{dot}</span>'
            f'<span style="display: flex; flex-direction: column; gap: 1px"><span style="font-size: 14px; line-height: 20px; font-weight: {600 if on else 500}; color: {c}">{text}</span>{s}</span></label>')


def checkbox(text, on=False, sub='', inner=''):
    box = (f'<span style="width: 22px; height: 22px; border-radius: 6px; background: {GREEN}; color: {WHITE}; display: flex; align-items: center; '
           f'justify-content: center; flex: none">{icon("check", 15, 3)}</span>' if on else
           f'<span style="width: 22px; height: 22px; border-radius: 6px; border: 1.5px solid #9AA39C; box-sizing: border-box; flex: none"></span>')
    s = f'<span style="{SMALL}">{sub}</span>' if sub else ''
    i = f'<div style="margin: 4px 0 0 32px">{inner}</div>' if inner else ''
    return (f'<div style="padding: 10px 0; border-bottom: 1px solid {HAIR}"><label style="display: flex; align-items: flex-start; gap: 10px">{box}'
            f'<span style="display: flex; flex-direction: column; gap: 1px"><span style="font-size: 15px; line-height: 22px; font-weight: 600">{text}</span>{s}</span></label>{i}</div>')


def dimmed_lead(name, ini, lit, rate, line):
    """A lead page's top, behind a sheet."""
    return (top_bar('Leads', '#') + f'''
<header style="padding: 4px 20px 16px; display: flex; align-items: center; gap: 16px; flex: none">
{ring4(72, lit, ini, GROUND)}
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
<h1 style="{H2}">{name}</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{line}</p>
<p style="margin: 0; display: flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; color: {QUIET}">{rating(rate) if rate else 'No rating yet'}</p>
</div>
</header>''')


def board(w, h, title, sub, inner, measure, gap=28):
    hh = 'height: auto' if measure else f'height: {h}px'
    return (f'<div id="root" style="width: {w}px; {hh}; box-sizing: border-box; padding: 40px; background: {GROUND}; color: {INK}; font-family: {FONT}; '
            f'display: flex; flex-direction: column; gap: {gap}px; overflow: hidden">\n{defs3d()}\n'
            f'<header style="display: flex; flex-direction: column; gap: 6px; max-width: 900px"><h1 style="{H1}">{title}</h1>'
            f'<p style="margin: 0; font-size: 15px; line-height: 22px; color: {MID}">{sub}</p></header>\n{inner}\n</div>')


def frame(n, title, inner, caption):
    return f'''<figure style="margin: 0; display: flex; flex-direction: column; gap: 10px; min-width: 0">
<figcaption style="display: flex; align-items: center; gap: 8px"><span style="width: 24px; height: 24px; border-radius: 50%; background: {INK}; color: {WHITE}; font-size: 12px; font-weight: 700; display: flex; align-items: center; justify-content: center; flex: none">{n}</span><span style="font-size: 15px; line-height: 22px; font-weight: 600">{title}</span></figcaption>
{inner}
<p style="margin: 0; font-size: 13px; line-height: 19px; color: {MID}">{caption}</p>
</figure>'''


def grid3(frames):
    return ('<div style="display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 32px 24px; align-items: start">\n'
            + '\n'.join(frames) + '\n</div>')


def opt_stack(items, on=(), h=40):
    return ('<div style="display: flex; flex-direction: column; gap: 6px">'
            + ''.join(opt(t, t in on, h, 13).replace('padding: 4px 8px', 'padding: 4px 12px; text-align: left') for t in items) + '</div>')


# ---- the visit, step by step -------------------------------------------------

def visit_flow(measure=False):
    c1 = card(f'''{caps_row('Site visit · today 10:30 am')}
<div><p style="{TITLE}">Call Rakesh to confirm</p><p style="{SUB}">Kamla Nagar · 5.2 km from you · leave by 10:05</p></div>
{steps_line(steps_at(0))}
{two(btn('Call to confirm', 'primary', 48, 'phone'), btn('Another time', 'outline', 48))}''')

    c2 = card(f'''<div><p style="{TITLE}">How did the call go?</p><p style="margin: 0; display: flex; align-items: center; gap: 6px; {SMALL}">Rakesh Sharma · 2 min ·<span style="display: inline-flex; align-items: center; gap: 4px; color: {OK_T}; font-weight: 600">{icon('check', 13, 2.6)}in the call log</span></p></div>
{opt_stack(['Confirmed, leaving now', 'Asked for another time', 'No answer'], ('Confirmed, leaving now',), 48)}''')

    c3 = card(f'''{caps_row('On the way · since 10:07', OK_T, f'<span style="font-size: 12.5px; line-height: 18px; font-weight: 600; color: {MID}; {NUM}">Visit 10:30</span>')}
<div><p style="{TITLE}">Rakesh Sharma</p><p style="{SUB}">Kamla Nagar · about 18 min · 5.2 km</p></div>
{steps_line(steps_at(1))}
{two(btn('I have reached', 'primary', 48, 'pin'), btn('Open in Maps', 'outline', 48), '1.2fr 1fr')}
{links('Running late', 'Cannot go')}''')

    c4 = card(f'''{caps_row('Reached 10:26 · 40 m from the pin', OK_T)}
<div><p style="{TITLE}">A code went to Rakesh's WhatsApp</p><p style="{SUB}">Ask him for the 4 digits. The code lasts 10 minutes.</p></div>
{steps_line(steps_at(2))}
{two(btn('Type the code', 'primary', 48), btn('Customer not here', 'outline', 48), '0.9fr 1.1fr')}''')

    c5 = card(f'''<div style="text-align: center"><p style="{TITLE}">Type Rakesh's code</p><p style="margin: 0; {SMALL}; {NUM}">Sent to 98370 22014 · 9:41 left</p></div>
{code_boxes('48')}
<div style="display: flex; justify-content: center">{links('Send again, 2 left', 'No code')}</div>''')

    c6 = card(f'''{caps_row('<span style="display: inline-flex; align-items: center; gap: 6px"><span style="width: 8px; height: 8px; border-radius: 50%; background: ' + OK + '"></span>In the meeting · 12:40</span>', OK_T, tagx('Verified', 'green'))}
<div>
{must_line('clipboard', 'Requirement', '3 kW on-grid · bank loan', done_mark())}
{must_line('camera', 'Photos 2 of 4', 'Still to take: roof, second corner; meter', btn('Take', 'green-outline', 36), True)}
</div>
{btn('End the meeting', 'disabled', 48)}
<p style="margin: -4px 0 0; text-align: center; {SMALL}">Opens when the requirement and the photos are in</p>''')

    frames = [
        frame(1, 'To confirm, 60 minutes before', c1, 'A reminder rings 60 minutes before the visit. "Leave by" is worked out from the distance to the pin.'),
        frame(2, 'After the call, one tap', c2, 'Confirmed opens On the way. Another time and No answer are on the board "When the visit does not go to plan".'),
        frame(3, 'On the way', c3, 'Start the trip saved the time and the place and opened Maps. The team sees "Aryan: on the way to Rakesh Sharma". One trip at a time.'),
        frame(4, 'Reached, the code is sent', c4, 'The place is checked against the pin, within 200 m. Until the WhatsApp number is ready the button reads Start the meeting, and the place and a photo are the proof.'),
        frame(5, "The customer's code", c5, 'The executive never sees the code. 5 tries, 3 sends. The right code starts the meeting and makes the visit Verified.'),
        frame(6, 'In the meeting', c6, 'The requirement and the photos are a must (section 15). End the meeting opens its results (board MeetingEnd). The visit bar shows the clock on every screen.'),
    ]
    sub = ('The first card on the lead page changes with each step. The same step and button show on the visit bar and on the visit\'s row in My Day. '
           'Sample: Aryan visits Rakesh Sharma at 10:30 am. Solution, sections 4 and 5.')
    return board(1200, 960, 'The site visit, step by step', sub, grid3(frames), measure)


def visit_when_not(measure=False):
    w1 = card(f'''{caps_row('Confirm call · no answer at 9:35', AMB_T)}
<div><p style="{TITLE}">Try again at 9:45</p><p style="{SUB}">A WhatsApp went to Rakesh: "We are coming at 10:30 am."</p></div>
{btn('Call again', 'primary', 48, 'phone')}
{two(btn('Go anyway', 'outline', 44), btn('Not reachable', 'outline', 44), '1fr 1fr')}''')

    w2 = card(f'''<p style="{TITLE}">Another time</p>
{block(field_label('New day'), opts(['Today', 'Tomorrow', 'Sat 31', 'Pick'], 4, ('Tomorrow',), 40, 12.5, 6))}
{block(field_label('New time'), opts(['11:00', '12:00', '4:00 pm', 'Pick'], 4, ('12:00',), 40, 12.5, 6))}
{block(field_label('Who moved it?'), opts(['The customer', 'We did'], 2, ('The customer',), 40))}
{btn('Save the new time', 'primary', 48)}''')

    w3 = card(f'''<div style="display: flex; align-items: center; gap: 12px">{ic('door', 56)}<div><p style="margin: 0; {CAPS}; color: {AMB_T}">Waiting at the door</p>
<p style="margin: 2px 0 0; font-size: 34px; line-height: 40px; font-weight: 700; {NUM}">9:12</p><p style="margin: 0; {SMALL}">left of 15 minutes · since 10:31</p></div></div>
{two(btn('Call', 'outline', 44, 'phone'), btn('WhatsApp', 'outline', 44, 'chat'), '1fr 1fr')}
{btn('The customer came', 'primary', 48)}
<a href="#" style="{LINK}; text-align: center">Leave: the customer was not there</a>''')

    msg = ('Hello Rakesh, Aryan from ST Green Energy is running about 20 minutes late. New time: 10:50 am. Sorry for the wait.')
    w4 = card(f'''<p style="{TITLE}">Running late</p>
{block(field_label('How late?'), opts(['10 min', '20 min', '30 min', '1 hour'], 4, ('20 min',), 40, 12.5, 6))}
<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; font-size: 13px; line-height: 19px; color: {INK}">{msg}</div>
<label style="display: flex; align-items: center; gap: 10px; font-size: 14px; line-height: 20px; font-weight: 500"><span style="width: 22px; height: 22px; border-radius: 6px; background: {GREEN}; color: {WHITE}; display: flex; align-items: center; justify-content: center">{icon('check', 15, 3)}</span>Send it to Rakesh on WhatsApp</label>
{btn('Send and save', 'primary', 48)}''')

    def person(lead, name, sub, on):
        return (f'<div style="display: flex; align-items: center; gap: 10px; padding: 8px 0; border-bottom: 1px solid {HAIR}">{lead}'
                f'<span style="flex: 1; min-width: 0"><span style="display: block; font-size: 14px; line-height: 20px; font-weight: 600">{name}</span><span style="display: block; {SMALL}">{sub}</span></span>'
                f'{radio("", on).replace("padding: 8px 0", "padding: 0")}</div>')
    w5 = card(f'''<p style="{TITLE}">Cannot go</p>
{block(field_label('Why'), opts(['Another visit ran long', 'Vehicle problem', 'Unwell', 'Other'], 2, ('Another visit ran long',), 40, 12.5, 6))}
{block(field_label('Who goes instead?'), person(avatar('GV', 32), 'Gaurav', 'Free from 10:00 · 3 km away', True) + person(ic('calendar', 32), 'Move it to another time', 'Ask Rakesh for a day', False), 2)}
{btn('Give the visit to Gaurav', 'primary', 48)}''')

    w6 = card(f'''<p style="{TITLE}">Start without the code</p>
{block(field_label('Why there is no code'), opt_stack(['No WhatsApp on this number', 'The phone is not with them', 'The message did not arrive', 'The customer does not want to', 'No network here'], ('The message did not arrive',), 38), 6)}
{must_line('camera', 'Photo at the site', 'Taken at 10:33, at the gate', done_mark('Taken'), True)}
{btn('Start the meeting', 'primary', 48)}
<p style="margin: -4px 0 0; {SMALL}">The visit is marked Not verified and goes to Shravan's list.</p>''')

    w7 = card(f'''<p style="{TITLE}">The customer did not allow photos</p>
{opt_stack(['Wants the price first', 'The roof is locked or cannot be reached', 'Asked us to come another day', 'Other, typed'], ('Wants the price first',), 40)}
{notice('Progress will say "no photos, the customer did not allow". A quote from this visit says "Estimate, roof not seen".', 'grey', 'alert')}
{btn('Save', 'primary', 48)}''')

    w8 = card(f'''<div style="display: flex; align-items: center; gap: 12px">{ic('pin', 48)}<div><p style="{TITLE}">The pin is 640 m from here</p></div></div>
<p style="{SUB}">The code matched, so Rakesh is here. The location he sent may be from his shop.</p>
{two(btn('Move the pin here', 'primary', 48), btn('Keep the pin', 'outline', 48), '1.3fr 1fr')}''')

    w9 = card(f'''<div style="display: flex; align-items: center; gap: 12px">{ic('clock', 48)}<div><p style="{TITLE}">Still in the meeting with Rakesh?</p><p style="margin: 0; {SMALL}">Started at 10:33, 2 hours ago</p></div></div>
{two(btn('End the meeting', 'primary', 48), btn('Still here', 'outline', 48), '1.3fr 1fr')}''')

    frames = [
        frame(1, 'No answer before leaving', w1, 'A second try 10 minutes later. Not reachable sends the visit back as To rebook, with a call for the lead\'s owner today, and counts a try.'),
        frame(2, 'Another time', w2, 'On the call, at the door or later. Moved by the customer and Moved by us are counted apart; 2 moves by the customer show as a risk.'),
        frame(3, 'The customer is not here', w3, 'The wait clock is 15 minutes (Settings). Leave closes the visit as "Customer was not there", proved by the place and the time, with a rebook call today.'),
        frame(4, 'Running late', w4, 'The customer gets the new time. Until the WhatsApp number is connected, the message opens in WhatsApp for Aryan to send.'),
        frame(5, 'Cannot go', w5, 'The visit goes to another executive or moves, with the reason, counted as Moved by us. Rakesh is told the new name or time.'),
        frame(6, 'No code', w6, 'A reason and a photo at the site. The number can be corrected at the door; a number changed at the door shows on the visit.'),
        frame(7, 'No photos', w7, 'The one way past the photos (section 15). A meeting that ends as Lost or Disqualified needs only its reason.'),
        frame(8, 'The pin is far from here', w8, 'Asked when the code matched more than 200 m from a pasted pin (section 16). A move of more than 1 km shows in Shravan\'s list.'),
        frame(9, 'Still in the meeting?', w9, 'Asked after 2 hours. At 8:30 pm an open meeting closes as "No result given" and shows in Needs attention.'),
    ]
    sub = 'Every way out is one or two taps, and each one says what happens next. Solution, sections 4, 5, 15 and 16.'
    return board(1200, 1745, 'When the visit does not go to plan', sub, grid3(frames), measure)


# ---- phone screens ------------------------------------------------------------

def visit_bar_board(measure=False):
    head = f'''<header style="padding: 20px 20px 12px; display: flex; flex-direction: column; gap: 2px; flex: none">
<h1 style="{H1}">Leads</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">31 open, 5 to call now</p>
</header>
<div style="padding: 0 0 0 20px; display: flex; gap: 6px; overflow: hidden; flex: none">{chip('Due now 5', True)}{chip('New 3')}{chip('Hot 7')}{chip('Follow-ups 9')}</div>'''
    rows = list_card([
        lead_row('NR', 'Neha Rastogi', [1, 0, 0, 0], 'Warm', 'Call back', 'she asked for 10:30', '10:30 am', MID),
        lead_row('SM', 'Sanjay Mittal', [1, 0, 0, 0], 'Hot', 'Assign the visit', 'Sat 11:00', 'By 7 pm', MID),
        lead_row('RG', 'Ravi Goel', [1, 0, 1, 0], 'Warm', 'Call', 'quote sent, visit not done', '12:30 pm', MID),
        lead_row('AV', 'Anita Verma', [1, 0, 0, 0], 'Warm', 'Call back', 'she asked for the evening', '6:00 pm', MID),
    ])
    main = f'''<main style="padding: 16px 20px 0; display: flex; flex-direction: column; gap: 8px; flex: none">
{group_label('Due now', 4, MID)}
{rows}
</main>'''
    bar = visit_bar('Rakesh Sharma', 'On the way since 10:07', 'I have reached')
    return phone(844, head + '\n' + main, 'Leads', False, bar=bar)


def visit_code(measure=False):
    body = f'''{top_bar('Rakesh', '#', None, False)}
<div style="padding: 8px 24px 0; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 8px; flex: none">
{ic('code', 104)}
<h1 style="{H2}">Ask Rakesh for the code</h1>
<p style="margin: 0; font-size: 15px; line-height: 22px; color: {MID}">We sent 4 digits to his WhatsApp, 98370 22014. The code lasts 10 minutes.</p>
</div>
<div style="padding: 24px 20px 0; flex: none">{code_boxes('48', 60)}</div>
<p style="margin: 14px 0 0; text-align: center; font-size: 14px; line-height: 20px; color: {QUIET}; {NUM}; flex: none">9:41 left · <a href="#" style="{LINK}">Send again, 2 left</a></p>
<div style="margin: 20px 20px 0; padding: 10px 14px; border-radius: 12px; background: {TINT}; display: flex; align-items: center; gap: 10px; flex: none">{icon('pin', 22)}<span style="font-size: 14px; line-height: 20px; color: {OK_T}; font-weight: 600">You are 40 m from the site's pin</span></div>
<div style="flex: 1; min-height: 16px"></div>
<div style="padding: 0 20px 24px; display: flex; flex-direction: column; gap: 8px; flex: none">
{btn('No code? Start without it', 'outline', 48)}
<p style="margin: 0; text-align: center; {SMALL}">The meeting starts by itself when the 4 digits match</p>
</div>'''
    return phone(844, body, None, False)


def meeting_end(measure=False):
    behind = f'''{top_bar('Lead', '#', 'Rakesh Sharma', False)}
<div style="padding: 8px 20px 0; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px; flex: none">
{ic('shield', 88)}<h1 style="{H2}">Verified</h1><p style="margin: 0; {SMALL}">Meeting · 52:10</p></div>'''
    quote = (radio('I make it, by 7 pm today', True) + radio('The office makes it', False, 'A quote request to Shravan')
             + radio('Make it now', False, 'With the price list, in Step 2', True))
    inner = f'''<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; display: flex; flex-wrap: wrap; gap: 6px 16px">{done_mark('Requirement saved')}{done_mark('Photos 4 of 4')}</div>
{block(field_label('How ready is Rakesh?'), opts(['Ready to book', 'Needs time', 'Not now'], 3, ('Needs time',), 44))}
{block(field_label('He decides'), opts(['This week', 'In 15 days', 'Pick a day'], 3, ('In 15 days',), 40, 12.5, 6))}
<div style="display: flex; flex-direction: column">
{field_label('What comes next')}
{checkbox('The quote', True, '', quote)}
{checkbox('A technical survey', False, 'A request to Saurav; it never holds up the quote')}
{checkbox('Booked now', False, 'The booking amount and the receipt photo')}
{checkbox('Not interested, or not a fit', False, 'Close the lead with a reason').replace(f'border-bottom: 1px solid {HAIR}', 'border-bottom: 0')}
</div>
{btn('End the meeting', 'primary', 48, None, '; width: 100%')}'''
    return phone(844, behind + sheet('End the meeting', 'Rakesh Sharma · 52 min · Verified', inner, 14), None, False, '; position: relative')


def ask_once(measure=False):
    behind = dimmed_lead('Neha Rastogi', 'NR', [1, 0, 0, 0], 'Warm', 'Shahganj · website form · with Anjali')
    ask = f'''<div style="padding: 12px 14px; border-radius: 14px; border: 1.5px solid #CFE3D5; background: #F6FAF7; display: flex; flex-direction: column; gap: 10px">
<div><p style="margin: 0; {CAPS}; color: {OK_T}">Still to ask, for the rating</p><p style="margin: 2px 0 0; {SMALL}">Only what is still missing shows here</p></div>
<div style="display: grid; grid-template-columns: 110px 1fr; align-items: center; gap: 8px 10px">
<span style="font-size: 14px; line-height: 20px; font-weight: 600">Own house?</span>{opts(['Yes', 'No'], 2, ('Yes',), 40)}
<span style="font-size: 14px; line-height: 20px; font-weight: 600">Monthly bill?</span>{money_field('3,200').replace('height: 48px', 'height: 40px')}
<span style="grid-column: 1 / -1; font-size: 14px; line-height: 20px; font-weight: 600; margin-top: 2px">Decides when?</span>
<div style="grid-column: 1 / -1">{opts(['This month', '1 to 3 months', 'Later'], 3, ('1 to 3 months',), 40, 13, 6)}</div>
</div>
</div>'''
    nxt = f'''<div style="padding: 12px 14px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; gap: 12px">
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px"><span style="font-size: 14px; line-height: 20px; font-weight: 600">Call on Mon 9 Nov, 11:00 am</span>
<span style="{SMALL}">Then she is Warm: decides in 1 to 3 months</span></span>{text_link('Change')}</div>'''
    inner = f'''{block(field_label('Result'), opts(['Connected', 'No answer', 'Busy', 'Switched off', 'Call back', 'Wrong number'], 3, ('Connected',), 44))}
{block(field_label('What she said'), opts(['Wants a visit', 'Thinking it over', 'Call later', 'Not interested'], 2, ('Thinking it over',), 44))}
{ask}
{nxt}
{btn('Save', 'primary', 48, None, '; width: 100%')}'''
    sub = (f'<span style="display: inline-flex; align-items: center; gap: 6px">Neha Rastogi · 4 min ·<span style="display: inline-flex; align-items: center; gap: 4px; '
           f'color: {OK_T}; font-weight: 600">{icon("check", 13, 2.6)}in the call log</span></span>')
    return phone(900, behind + sheet('How did the call go?', sub, inner, 14), None, False, '; position: relative')


def close_lead(measure=False):
    behind = dimmed_lead('Meena Saxena', 'MS', [1, 1, 1, 0], 'Hot', 'Dayal Bagh · 5 kW on-grid · with Gaurav')
    groups = ['Price', 'Competitor', 'Timing', 'Interest', 'Finance', 'Eligibility', 'Site', 'Contact', 'Our side', 'Other']
    gchips = ('<div style="display: flex; flex-wrap: wrap; gap: 6px">' + ''.join(chip(g, g == 'Price', 34) for g in groups) + '</div>')
    names = ('<div style="display: flex; flex-wrap: wrap; gap: 6px">' + chip('Sunrise Solar', True, 34) + chip('Agra Solar Hub', False, 34)
             + chip('Another', False, 34) + '</div>')
    inner = f'''{block(field_label('What happened?'), gchips)}
{block(field_label('Reason, Price'), opt_stack(['The price is above their budget', 'Got a lower price from another installer'], ('Got a lower price from another installer',), 42), 6)}
{block(field_label('Which installer'), names)}
{block(field_label('Their price'), money_field('1,82,000', 'ours ₹2,05,000'))}
<div style="padding: 10px 12px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; gap: 10px">{ic('archive', 32)}<span style="font-size: 14px; line-height: 20px"><b style="font-weight: 600">This closes the lead as Lost.</b> The reason is counted in the reports.</span></div>
{btn('Close as Lost', 'primary', 48, None, '; width: 100%')}'''
    return phone(900, behind + sheet('Close the lead', 'Meena Saxena · quote sent · with Gaurav', inner, 14), None, False, '; position: relative')


def location_paste(measure=False):
    behind = (top_bar('Leads', '#', 'Neha Rastogi') + '\n'
              + segmented(['Activity', 'Quotes', 'Visits', 'Details'], 'Details', margin='4px 20px 4px') + f'''
<section style="margin: 12px 20px 0; padding: 16px; {CARD}; display: flex; flex-direction: column; gap: 6px; flex: none">
<div style="display: flex; align-items: baseline; justify-content: space-between"><h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Address</h2>{text_link('Edit')}</div>
<p style="margin: 0; font-size: 14px; line-height: 20px">22, Shahganj, near the Mughal Road crossing, Agra 282010</p>
{location_line('empty', '6px 0 0')}
</section>''')
    found = f'''<div style="padding: 14px; border-radius: 14px; background: {GROUND}; display: flex; gap: 12px">
{ic('pin', 44)}
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 16px; line-height: 22px; font-weight: 600">Near Shahganj</span>
<span style="font-size: 14px; line-height: 20px; color: {MID}">4.8 km from the office, in Agra</span>
<span style="{SMALL}; {NUM}">27.1767, 78.0081</span>
<a href="#" style="{LINK}; margin-top: 4px">See on the map</a>
</div></div>'''
    pasted = (f'<div style="display: flex; flex-direction: column; gap: 4px">{field_label("What you pasted")}'
              f'<span style="padding: 8px 10px; border-radius: 8px; border: 1px dashed #C9D0C9; font-family: ui-monospace, Menlo, monospace; font-size: 12.5px; '
              f'line-height: 18px; color: {MID}; {ELL}">https://maps.app.goo.gl/k3Rt7Yb2Pq9Wx</span></div>')
    inner = f'''{found}
{pasted}
<p style="margin: 0; {SMALL}">Saved as "From the customer, by Anjali". The first visit confirms it or moves it.</p>
{two(btn('Save location', 'primary', 48), btn('Cancel', 'outline', 48))}'''
    return phone(844, behind + sheet('Location found', 'Check it before saving', inner, 14), None, False, '; position: relative')


def update_popup(measure=False):
    home = home_morning(False).replace('overflow: hidden', 'overflow: hidden; position: relative', 1)
    news = ''.join(f'<li style="display: flex; align-items: flex-start; gap: 8px; text-align: left; font-size: 14px; line-height: 20px"><span style="color: {OK}; display: flex; padding-top: 2px">{icon("check", 16, 2.4)}</span>{t}</li>'
                   for t in ['The first call form, with the loan check', 'Paste a location from WhatsApp', "The visit in steps, with the customer's code"])
    pop = f'''<div style="position: absolute; left: 0; top: 0; right: 0; bottom: 0; background: rgba(20, 32, 26, 0.5); display: flex; align-items: center; justify-content: center; padding: 24px; box-sizing: border-box">
<section role="dialog" aria-label="A new version of Arka is ready" style="width: 100%; background: {WHITE}; border-radius: 20px; padding: 24px 20px 20px; display: flex; flex-direction: column; align-items: center; gap: 6px; text-align: center; box-sizing: border-box">
{ic('update', 72)}
<h1 style="{H2}">A new version of Arka is ready</h1>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {QUIET}">Build 17 · you have Build 16</p>
<div style="align-self: stretch; margin: 10px 0 6px; padding: 12px 14px; border-radius: 12px; background: {GROUND}; display: flex; flex-direction: column; gap: 6px">
<span style="{CAPS}; color: {QUIET}; text-align: left">What is new</span>
<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px">{news}</ul>
</div>
{btn('Update now', 'primary', 48, None, '; width: 100%')}
{btn('Later', 'outline', 48, None, '; width: 100%')}
<p style="margin: 4px 0 0; {SMALL}">Asked again later today, 2 of 3</p>
</section>
</div>'''
    i = home.rfind('</div>')
    return home[:i] + pop + '\n' + home[i:]


# ---- the first call form ---------------------------------------------------------

def fc_need(cols_size=4):
    return f'''{block(field_label('Monthly bill', 'must'), money_field('4,500', f'About 4 kW · <a href="#" style="{LINK}">Take it</a>'))}
{block(field_label('Size wanted'), opts(['2 kW', '3 kW', '4 kW', '5 kW', '6 kW', '8 kW', '10 kW', 'Other'], cols_size, ('4 kW',), 40, 13, 6))}
{block(field_label('System type'), opts(['On-grid', 'Hybrid', 'Off-grid'], 3, ('On-grid',), 40))}
{block(field_label('Phase', 'three phase from 5 kW'), opts(['Single phase', 'Three phase'], 2, ('Single phase',), 40, 13, 8, ('Three phase',)))}
<a href="#" style="display: flex; align-items: center; justify-content: space-between; min-height: 40px; padding: 0 2px; text-decoration: none; color: {MID}; font-size: 14px; font-weight: 600; border-top: 1px solid {HAIR}">They mentioned the structure{icon('down', 16, 2)}</a>'''


def fc_home():
    return block(field_label('Own house, with the right to use the roof', 'must'), opts(['Yes', 'No'], 2, ('Yes',), 40))


def fc_money(stack=False):
    reg = (opt_stack(["In the applicant's name", "In a family member's name", 'No registry'], ("In the applicant's name",), 40) if stack
           else opts(["Applicant's name", 'Family member', 'No registry'], 3, ("Applicant's name",), 40, 12, 6))
    pre = f'''<div style="padding: 12px; border-radius: 12px; background: {GROUND}; display: flex; flex-direction: column; gap: 10px">
<span style="{CAPS}; color: {MID}">Loan pre-check</span>
{block(field_label('Property papers (registry)'), reg, 6)}
{block(field_label('Electricity bill'), opts(['Same name', 'Another name'], 2, ('Same name',), 40, 13, 6), 6)}
{block(field_label("Applicant's age"), opts(['Under 55', '55 or more'], 2, ('55 or more',), 40, 13, 6), 6)}
<p style="margin: 0; {SMALL}">Income tax returns are asked only when there is no registry.</p>
<div style="padding: 10px 12px; border-radius: 10px; background: #FFF3D6; display: flex; align-items: flex-start; gap: 10px">{ic('note', 24)}<span style="font-size: 13px; line-height: 19px; color: #6B4100"><b style="font-weight: 600">Loan possible, with a note.</b> 55 or more: a co-applicant may be needed.</span></div>
</div>'''
    return block(field_label('How they will pay', 'must'), opts(['Own funds', 'Bank loan', 'Not decided'], 3, ('Bank loan',), 40, 13, 6)) + '\n' + pre


def fc_decision():
    return (block(field_label('When they will decide', 'must'), opts(['This month', '1 to 3 months', 'Later'], 3, ('This month',), 40, 12.5, 6)) + '\n'
            + block(field_label('Who decides'), opts(['Self', 'With family'], 2, ('With family',), 40)))


def fc_notes(h=64):
    return block(field_label('Notes'), f'<textarea aria-label="Notes" style="margin: 0; padding: 10px 12px; border: 1px solid #D5DAD3; border-radius: 12px; font-family: inherit; font-size: 14px; line-height: 20px; color: {INK}; resize: none; box-sizing: border-box; width: 100%; height: {h}px; outline: 0">Wants to see a working system nearby before deciding.</textarea>')


def fc_rating_line():
    return (f'<div style="padding: 10px 12px; border-radius: 12px; background: {TINT}; display: flex; align-items: center; gap: 10px">{ic("flame", 26)}'
            f'<span style="font-size: 13px; line-height: 19px; color: {OK_T}"><b style="font-weight: 600">Komal turns Hot</b> after this call: own house, bill ₹4,500, decides this month.</span></div>')


def fc_card(title, inner):
    return f'<section style="{CARD}; padding: 14px 16px 16px; display: flex; flex-direction: column; gap: 12px"><h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">{title}</h2>{inner}</section>'


def first_call_phone(measure=False):
    status = (f'<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="display: inline-flex; align-items: center; gap: 6px; '
              f'font-size: 13px; line-height: 18px; font-weight: 600; color: {OK_T}; {NUM}"><span style="width: 8px; height: 8px; border-radius: 50%; background: {OK}"></span>On call · 3:42</span>'
              f'{done_mark("Saved as you type")}</div>')
    ends = opts(['Book the visit', 'Call back', 'Send details on WhatsApp', 'Not now'], 2, ('Book the visit',), 44, 13, 8)
    body = f'''{top_bar('Lead', '#', 'First call', False)}
<div style="padding: 0 20px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; gap: 12px">{ring4(44, [0, 0, 0, 0], 'KS')}<div><p style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 700">Komal Sinha</p><p style="margin: 0; {SMALL}">98370 33451 · Dayal Bagh</p></div></div>
{status}
<div style="padding: 10px 12px; border-radius: 12px; background: {WHITE}; border: 1px solid {LINE}; font-size: 13px; line-height: 19px; color: {MID}"><b style="font-weight: 600; color: {INK}">From the Meta form:</b> Dayal Bagh · bill ₹4,000 to ₹5,000 · wants solar for the summer bills</div>
{fc_card('Need', fc_need())}
{fc_card('Home', fc_home())}
{fc_card('Money', fc_money(True))}
{fc_card('Decision', fc_decision())}
{fc_card('Notes', fc_notes().replace(field_label('Notes'), ''))}
{fc_rating_line()}
{block(field_label('How the call ends'), ends + f'<a href="#" style="{LINK}; text-align: center; margin-top: 4px">Lost or disqualified</a>')}
{btn('Save and book the visit', 'primary', 48, None, '; width: 100%')}
<div style="height: 12px"></div>
</div>'''
    return phone(2130, body, None, measure)


def first_call_tablet(measure=False):
    head = f'''<header style="height: 64px; padding: 0 24px; background: {WHITE}; border-bottom: 1px solid {LINE}; display: flex; align-items: center; justify-content: space-between; gap: 16px; flex: none">
<div style="display: flex; align-items: center; gap: 14px; min-width: 0">
<a href="#" style="display: flex; align-items: center; gap: 2px; text-decoration: none; color: {GREEN}; font-size: 15px; font-weight: 600">{icon('back', 22, 2)}Leads</a>
<span style="width: 1px; height: 28px; background: {LINE}"></span>
{ring4(40, [0, 0, 0, 0], 'KS')}
<div style="min-width: 0"><p style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 700">First call · Komal Sinha</p><p style="margin: 0; {SMALL}">98370 33451 · Dayal Bagh · Meta ad</p></div>
</div>
<div style="display: flex; align-items: center; gap: 16px">
<span style="height: 36px; padding: 0 14px; border-radius: 18px; background: {TINT}; display: inline-flex; align-items: center; gap: 8px; font-size: 13px; font-weight: 600; color: {OK_T}; {NUM}"><span style="width: 8px; height: 8px; border-radius: 50%; background: {OK}"></span>On call from your phone · 3:42</span>
{done_mark('Saved as you type')}
</div>
</header>'''

    def fact(k, v):
        return (f'<li style="display: flex; flex-direction: column; gap: 1px; padding: 8px 0; border-bottom: 1px solid {HAIR}"><span style="{SMALL}">{k}</span>'
                f'<span style="font-size: 14px; line-height: 20px; font-weight: 500">{v}</span></li>')
    known = f'''<section style="{CARD}; padding: 14px 16px; display: flex; flex-direction: column; gap: 4px">
<h2 style="margin: 0 0 4px; font-size: 16px; line-height: 22px; font-weight: 600">What we know</h2>
<ul style="list-style: none; margin: 0; padding: 0">
{fact('From the Meta form', 'Bill ₹4,000 to ₹5,000 · wants solar for the summer bills')}
{fact('Came in', 'Today 9:58 am · Meta ad "Free site visit"')}
{fact('Tries', '10:02 no answer · 10:05 connected')}
{fact('Area', 'Dayal Bagh · 7 km from the office')}
</ul>
</section>
{fc_rating_line()}'''
    col_b = fc_card('Need', fc_need(4)) + '\n' + fc_card('Home and decision', fc_home() + '\n' + fc_decision())
    col_c = fc_card('Money', fc_money()) + '\n' + fc_card('Notes', fc_notes(56).replace(field_label('Notes'), ''))
    ends = ''.join(opt(t, t == 'Book the visit', 44, 13).replace('padding: 4px 8px', 'padding: 4px 16px') for t in
                   ['Book the visit', 'Call back', 'Send details on WhatsApp', 'Not now', 'Lost or disqualified'])
    foot = f'''<footer style="padding: 12px 24px; background: {WHITE}; border-top: 1px solid {LINE}; display: flex; align-items: center; justify-content: space-between; gap: 16px; flex: none">
<div style="display: flex; align-items: center; gap: 8px"><span style="{CAPS}; color: {MID}; margin-right: 6px">How the call ends</span>{ends}</div>
{btn('Save and book the visit', 'primary', 48)}
</footer>'''
    body = f'''<div style="flex: 1; min-height: 0; padding: 20px 24px; display: grid; grid-template-columns: 280px minmax(0, 1fr) minmax(0, 1fr); gap: 16px; align-items: start; overflow: hidden">
<div style="display: flex; flex-direction: column; gap: 12px">{known}</div>
<div style="display: flex; flex-direction: column; gap: 12px">{col_b}</div>
<div style="display: flex; flex-direction: column; gap: 12px">{col_c}</div>
</div>'''
    hh = 'height: auto' if measure else 'height: 940px'
    return (f'<div id="root" style="width: 1280px; {hh}; box-sizing: border-box; background: {GROUND}; color: {INK}; font-family: {FONT}; display: flex; '
            f'flex-direction: column; overflow: hidden">\n{defs3d()}\n{head}\n{body}\n{foot}\n</div>')


BOARDS = [
    ('VisitBar', 'The visit bar, over any screen', 390, 844, visit_bar_board, False),
    ('VisitCode', "The customer's code", 390, 844, visit_code, False),
    ('MeetingEnd', 'End the meeting', 390, 844, meeting_end, False),
    ('AskOnce', 'Ask once, after a call', 390, 900, ask_once, False),
    ('CloseLead', 'Close a lead with a reason', 390, 900, close_lead, False),
    ('LocationPaste', 'A location pasted from WhatsApp', 390, 844, location_paste, False),
    ('UpdatePopup', 'The update popup', 390, 844, update_popup, False),
    ('FirstCallPhone', 'The first call form, phone', 390, 2130, first_call_phone, True),
    ('FirstCallTablet', 'The first call form, tablet', 1280, 940, first_call_tablet, True),
    ('VisitFlow', 'The site visit, step by step', 1200, 960, visit_flow, True),
    ('VisitWhenNot', 'When the visit does not go to plan', 1200, 1745, visit_when_not, True),
]
