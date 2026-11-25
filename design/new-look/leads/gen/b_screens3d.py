# Screens that show the 3D pictures in use (request R33), in the approved look, with the Progress card,
# the 4-part ring and the rating word as locked in docs/leads-visits-quotes.md.
from b_art3d import HIDDEN_DEFS, ic
from lib import (AMB_T, CAPS, CARD, ELL, GREEN, GROUND, HAIR, INK, LINE, MID, NUM, OK, QUIET, RED_T, TRACK, WHITE, btn, chip,
                 group_label, icon, icon_btn, list_card, phone, quick_actions, top_bar)

H1 = 'margin: 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.01em'
H2 = 'margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em'
RATE = {'Hot': 'flame', 'Warm': 'sun', 'Cold': 'snow'}


def ring4(size, lit, initials, bg=WHITE):
    inner = size - (12 if size >= 56 else 8)
    segs = ', '.join(f'{OK if lit[i] else TRACK} {i * 90}deg {(i + 1) * 90}deg' for i in range(4))
    fs = {40: 13, 44: 14, 72: 22}.get(size, 14)
    names = ['Contact', 'Site visit', 'Quote', 'Booking']
    done = ', '.join(n for n, on in zip(names, lit) if on) or 'nothing yet'
    return (f'<span role="img" aria-label="Done: {done}" style="width: {size}px; height: {size}px; border-radius: 50%; flex: none; display: flex; '
            f'align-items: center; justify-content: center; background: repeating-conic-gradient(from -3deg, {bg} 0 6deg, transparent 6deg 90deg), '
            f'conic-gradient({segs})"><span style="width: {inner}px; height: {inner}px; border-radius: 50%; background: {bg}; display: flex; '
            f'align-items: center; justify-content: center; font-size: {fs}px; font-weight: 600">{initials}</span></span>')


def rating(word, size=18):
    return (f'<span style="display: inline-flex; align-items: center; gap: 3px; font-size: 12.5px; line-height: 18px; font-weight: 600; '
            f'color: {MID}; flex: none">{ic(RATE[word], size)}{word}</span>')


def tag(text, kind='gray'):
    st = f'background: #FBF0DC; color: {AMB_T}' if kind == 'amber' else f'background: {HAIR}; color: {MID}'
    return f'<span style="flex: none; font-size: 12px; line-height: 16px; font-weight: 600; padding: 3px 8px; border-radius: 999px; {st}">{text}</span>'


def lead_row(ini, lit, name, rate, due, due_color, action, context):
    return f'''<a href="LeadProgress.dc.html" style="display: flex; align-items: center; gap: 12px; padding: 12px 14px; text-decoration: none; color: inherit">
{ring4(40, lit, ini)}
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="display: flex; align-items: center; justify-content: space-between; gap: 8px"><span style="display: flex; align-items: center; gap: 8px; min-width: 0"><span style="font-size: 15px; line-height: 20px; font-weight: 600; {ELL}">{name}</span>{rating(rate)}</span>
<span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {due_color}; {NUM}; white-space: nowrap">{due}</span></span>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {ELL}"><b style="font-weight: 600; color: {INK}">{action}</b> · {context}</span>
</span></a>'''


def leads_rated(measure=False):
    body = f'''{HIDDEN_DEFS}
<div style="padding: 16px 20px 8px; display: flex; align-items: center; justify-content: space-between; gap: 12px; flex: none">
<div><h1 style="{H1}">Leads</h1><p style="margin: 2px 0 0; font-size: 13px; line-height: 18px; color: {QUIET}">31 open · Monday, 2 November</p></div>
{icon_btn('plus', 'Add a lead')}
</div>
<div style="display: flex; gap: 8px; padding: 6px 20px 2px; overflow: hidden; flex: none">
{chip('Due now 5', True)}{chip('New 3')}{chip('Follow-ups 9')}{chip('Visits 2')}
</div>
<section aria-label="Up next" style="margin: 14px 20px 0; {CARD}; padding: 16px; display: flex; flex-direction: column; gap: 12px; flex: none">
<p style="margin: 0; {CAPS}; color: {RED_T}">Up next · 1 h late</p>
<div style="display: flex; align-items: center; gap: 12px">
{ring4(44, [0, 0, 0, 0], 'VJ')}
<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Vikas Jain</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">First call · website form, Sikandra</p></div>
</div>
{btn('Call Vikas', 'primary', 48, 'phone')}
</section>
<div style="padding: 18px 20px 8px; flex: none">{group_label('Due now', 3)}</div>
<div style="padding: 0 20px; flex: none">{list_card([
        lead_row('RA', [1, 0, 1, 0], 'Ritu Agrawal', 'Hot', '11:30 am', INK, 'Follow-up call', '1 of 4 after the quote'),
        lead_row('NR', [1, 0, 0, 0], 'Neha Rastogi', 'Warm', '10:30 am', INK, 'Call back', 'she asked for 10:30'),
        lead_row('SM', [1, 1, 0, 0], 'Sanjay Mittal', 'Hot', 'By 7 pm', INK, 'Make the quote', '3 kW, visit done'),
    ])}</div>
<div style="padding: 18px 20px 8px; flex: none">{group_label('Later today', 2)}</div>
<div style="padding: 0 20px; flex: none">{list_card([
        lead_row('AV', [1, 0, 0, 0], 'Anita Verma', 'Warm', '6:00 pm', MID, 'Call back', 'asked for the evening'),
        lead_row('DV', [0, 0, 0, 0], 'Deepak Verma', 'Cold', '2:00 pm', MID, 'WhatsApp, then call', 'try 4 of 6'),
    ])}</div>'''
    return phone(844, body, 'Leads', measure)


def day_row(time, title, sub, last=False):
    return f'''<a href="#" style="display: flex; align-items: flex-start; gap: 12px; padding: 12px 14px; text-decoration: none; color: inherit">
<span style="width: 44px; flex: none; font-size: 13px; line-height: 20px; font-weight: 600; {NUM}">{time}</span>
<span style="flex: 1; min-width: 0"><span style="display: block; font-size: 15px; line-height: 20px; font-weight: 600; {ELL}">{title}</span>
<span style="display: block; font-size: 13px; line-height: 18px; color: {QUIET}; {ELL}">{sub}</span></span>
<span style="color: #9AA39C; display: flex; align-self: center">{icon('next', 18, 2)}</span></a>'''


def home_morning(measure=False):
    def stat(n, label):
        return (f'<div style="flex: 1; padding: 12px 14px"><p style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; {NUM}">{n}</p>'
                f'<p style="margin: 0; font-size: 12.5px; line-height: 18px; color: {QUIET}">{label}</p></div>')
    steps = ''.join(
        f'<span style="font-size: 12px; line-height: 16px; font-weight: 600; padding: 3px 8px; border-radius: 999px; {st}">{t}</span>'
        for t, st in [('To confirm', f'border: 1px solid {INK}; color: {INK}'), ('On the way', f'color: #7C877F'), ('Reached', 'color: #7C877F'),
                      ('Meeting', 'color: #7C877F')])
    body = f'''{HIDDEN_DEFS}
<div style="padding: 18px 20px 6px; display: flex; align-items: center; gap: 12px; flex: none">
{ic('sun', 56)}
<div><h1 style="{H2}">Good morning, Aryan</h1><p style="margin: 2px 0 0; font-size: 13px; line-height: 18px; color: {QUIET}">Monday, 2 November</p></div>
</div>
<div style="margin: 10px 20px 0; {CARD}; display: flex; flex: none">{stat(4, 'calls')}<span style="width: 1px; background: {HAIR}"></span>{stat(2, 'visits')}<span style="width: 1px; background: {HAIR}"></span>{stat(1, 'quote to make')}</div>
<section aria-label="Next visit" style="margin: 14px 20px 0; {CARD}; padding: 16px; display: flex; flex-direction: column; gap: 10px; flex: none">
<p style="margin: 0; {CAPS}; color: {QUIET}">Next visit</p>
<div style="display: flex; align-items: center; gap: 12px">{ic('calendar', 44)}
<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Site visit, Rakesh Sharma</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">10:30 am · Kamla Nagar · leave by 10:05</p></div></div>
<div style="display: flex; flex-wrap: wrap; gap: 6px">{steps}</div>
{btn('Call to confirm', 'primary', 48, 'phone')}
</section>
<div style="padding: 18px 20px 8px; flex: none">{group_label('Today', 5)}</div>
<div style="padding: 0 20px; flex: none">{list_card([
        day_row('11:30', 'Call Ritu Agrawal', 'Lead · follow-up 1 of 4 after the quote'),
        day_row('12:00', 'Call Sunita Gupta', 'Lead · follow-up 2 of 4'),
        day_row('4:00', 'Site visit, Nitin Garg', 'Sikandra · leave by 3:30'),
        day_row('7:00', 'Quote for Sanjay Mittal', '3 kW · due today'),
    ])}</div>'''
    return phone(844, body, 'Home', measure)


def p_line(lead, name, state, right='', last=False):
    border = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return f'''<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {border}">
<span style="width: 26px; display: flex; justify-content: center; flex: none">{lead}</span>
<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 15px; line-height: 20px; font-weight: 600">{name}</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{state}</p></div>{right}
</div>'''


def lead_progress(measure=False):
    dashed = f'<span style="width: 20px; height: 20px; border-radius: 50%; border: 2px dashed #9AA39C; box-sizing: border-box"></span>'
    cal = f'<span style="color: {MID}; display: flex">{icon("calendar", 22)}</span>'

    def why(text):
        return (f'<li style="display: flex; align-items: center; gap: 8px; font-size: 14px; line-height: 20px"><span style="color: {OK}; display: flex">'
                f'{icon("check", 16, 2.4)}</span>{text}</li>')
    body = f'''{HIDDEN_DEFS}
{top_bar('Leads', 'LeadsRated.dc.html')}
<header style="padding: 4px 20px 16px; display: flex; align-items: center; gap: 16px; flex: none">
{ring4(72, [1, 0, 1, 0], 'RA', GROUND)}
<div style="min-width: 0"><h1 style="{H2}">Ritu Agrawal</h1>
<p style="margin: 4px 0 0; display: flex; align-items: center; gap: 4px; font-size: 13px; line-height: 18px; color: {QUIET}">{ic('flame', 20)}<b style="font-weight: 600; color: {INK}">Hot</b> · decides by 30 Nov</p></div>
</header>
<section aria-label="Next action" style="margin: 0 20px; {CARD}; padding: 16px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div><p style="margin: 0; {CAPS}; color: {QUIET}">Your move</p>
<p style="margin: 4px 0 0; font-size: 16px; line-height: 22px; font-weight: 600">Follow-up call, 1 of 4</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Today 11:30 am · she decides with her husband</p></div>
<div style="display: grid; grid-template-columns: 1.4fr 1fr; gap: 8px">{btn('Call now', 'primary', 48, 'phone')}{btn('WhatsApp', 'outline', 48, 'chat')}</div>
</section>
{quick_actions([('WhatsApp', 'chat'), ('Log', 'pencil'), ('Visit', 'calendar'), ('Quote', 'doc')], '14px 20px 0')}
<section aria-label="Progress" style="margin: 14px 20px 0; {CARD}; padding: 14px 16px 2px; flex: none">
<p style="margin: 0; {CAPS}; color: {QUIET}">Progress</p>
{p_line(ic('done', 26), 'Contact', 'Connected 28 Oct, Anjali')}
{p_line(cal, 'Site visit', 'Booked Sat 7 Nov, 11:00', tag('Not done yet', 'amber'))}
{p_line(ic('done', 26), 'Quote', 'Sent Q-0118, ₹2,05,000', tag('Before the visit'))}
{p_line(dashed, 'Booking', 'Open', '', True)}
</section>
<section aria-label="Why Hot" style="margin: 14px 20px 0; {CARD}; padding: 14px 16px; flex: none">
<p style="margin: 0 0 8px; {CAPS}; color: {QUIET}">Why Hot</p>
<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 6px">
{why('Own house, bill ₹4,200 a month')}
{why('Decides by 30 Nov')}
{why('Spoke yesterday')}
</ul>
<p style="margin: 10px 0 0; padding-top: 10px; border-top: 1px solid {HAIR}; display: flex; align-items: center; gap: 8px; font-size: 14px; line-height: 20px">{ic('note', 22)}<span><b style="font-weight: 600">Risk:</b> comparing 3 vendors</span></p>
</section>
<div style="height: 20px; flex: none"></div>'''
    return phone(900, body, None, measure)


def must_row(pic, title, sub, action, last=False):
    border = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return f'''<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {border}">
{ic(pic, 40)}
<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 15px; line-height: 20px; font-weight: 600">{title}</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{sub}</p></div>
{btn(action, 'green-outline', 36)}
</div>'''


def meeting_verified(measure=False):
    body = f'''{HIDDEN_DEFS}
{top_bar('Lead', 'LeadProgress.dc.html', 'Ritu Agrawal', False)}
<div style="padding: 8px 20px 0; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px; flex: none">
{ic('shield', 120)}
<h1 style="{H2}">Verified</h1>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {QUIET}">The code matched at the site, 11:02 am</p>
<p style="margin: 10px 0 0; height: 36px; padding: 0 14px; border-radius: 18px; background: {WHITE}; border: 1px solid {LINE}; display: flex; align-items: center; gap: 8px; font-size: 14px; font-weight: 600; {NUM}"><span style="width: 8px; height: 8px; border-radius: 50%; background: {OK}"></span>Meeting · 12:40</p>
</div>
<section aria-label="Before you end the meeting" style="margin: 20px 20px 0; {CARD}; padding: 14px 16px 4px; flex: none">
<p style="margin: 0; {CAPS}; color: {QUIET}">Before you end the meeting</p>
{must_row('clipboard', 'Requirement', 'Not saved yet', 'Add')}
{must_row('camera', 'Photos 0 of 4', 'House front, roof, meter', 'Take', True)}
</section>
<p style="margin: 12px 20px 0; text-align: center; flex: none"><a href="#" style="font-size: 14px; line-height: 20px; font-weight: 600; color: {GREEN}; text-decoration: none">The customer did not allow photos</a></p>
<div style="flex: 1; min-height: 16px"></div>
<div style="padding: 0 20px 24px; display: flex; flex-direction: column; gap: 8px; flex: none">
{btn('End the meeting', 'disabled', 48)}
<p style="margin: 0; text-align: center; font-size: 12.5px; line-height: 18px; color: {QUIET}">Opens when the requirement and the photos are in</p>
</div>'''
    return phone(844, body, None, measure)


def won_row(pic, title, sub, last=False):
    border = '' if last else f'border-bottom: 1px solid {HAIR}; '
    return f'''<div style="display: flex; align-items: center; gap: 12px; padding: 12px 0; {border}">
{ic(pic, 40)}
<div style="flex: 1; min-width: 0"><p style="margin: 0; font-size: 15px; line-height: 20px; font-weight: 600">{title}</p>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">{sub}</p></div>
</div>'''


def won_moment(measure=False):
    body = f'''{HIDDEN_DEFS}
<div style="padding: 72px 20px 0; display: flex; flex-direction: column; align-items: center; text-align: center; gap: 4px; flex: none">
{ic('trophy', 148)}
<h1 style="{H1}">Booked</h1>
<p style="margin: 0; font-size: 15px; line-height: 22px; color: {QUIET}">Ritu Agrawal · 4 kW on-grid · ₹2,05,000</p>
</div>
<section aria-label="What happened" style="margin: 24px 20px 0; {CARD}; padding: 4px 16px; flex: none">
{won_row('coin', 'Booking amount received', '₹10,000 · the receipt photo is saved')}
{won_row('house', 'The job is ready', 'J-0142 · Mukesh takes it from here', True)}
</section>
<div style="flex: 1; min-height: 16px"></div>
<div style="padding: 0 20px 28px; display: flex; flex-direction: column; gap: 8px; flex: none">
{btn('Open the job', 'primary', 48)}
{btn('Back to Leads', 'outline', 48)}
</div>'''
    return phone(844, body, None, measure)


BOARDS = [
    ('HomeMorning', 'Home in the morning, with the pictures', 390, 844, home_morning, True),
    ('LeadsRated', 'Leads with the rating and the new ring', 390, 844, leads_rated, True),
    ('LeadProgress', 'Lead page with Progress', 390, 900, lead_progress, True),
    ('MeetingVerified', 'The meeting, verified', 390, 844, meeting_verified, True),
    ('WonMoment', 'Won', 390, 844, won_moment, True),
]
