# Leads on Windows, in the new look.
from lib import *
from b_leads_phone import hero_card, lead_timeline
from b_parts import rating, ring4, tagx, why_card
from b_leads_phone import ritu_progress

H1 = 'margin: 0; font-size: 24px; line-height: 30px; font-weight: 700; letter-spacing: -0.02em'


def w_btn(text, kind='outline', ic=None):
    st = {'primary': f'border: 0; background: {GREEN}; color: {WHITE}',
          'outline': f'border: 1px solid #C9D0C9; background: {WHITE}; color: {INK}'}[kind]
    i = icon(ic, 16, 2, flat=kind == 'primary') if ic else ''
    return (f'<button style="height: 40px; padding: 0 14px; border-radius: 10px; font-family: inherit; font-size: 14px; font-weight: 600; '
            f'display: flex; align-items: center; gap: 8px; {st}">{i}{text}</button>')


def w_toggle(items, cur):
    b = []
    for it in items:
        on = it == cur
        st = (f'background: {WHITE}; font-weight: 600; color: {INK}; box-shadow: 0 1px 2px rgba(20, 32, 26, 0.14)' if on
              else f'background: transparent; font-weight: 500; color: {MID}')
        b.append(f'<button aria-pressed="{"true" if on else "false"}" style="height: 36px; padding: 0 14px; border: 0; border-radius: 8px; '
                 f'font-family: inherit; font-size: 13px; {st}">{it}</button>')
    return f'<div style="padding: 2px; background: #E7EAE4; border-radius: 10px; display: flex; gap: 2px">' + ''.join(b) + '</div>'


def w_drop(text):
    return (f'<button style="height: 36px; padding: 0 10px 0 12px; border: 0; border-radius: 8px; background: transparent; color: {MID}; '
            f'font-family: inherit; font-size: 13px; font-weight: 500; display: flex; align-items: center; gap: 4px">{text}{icon("down", 14, 2)}</button>')


COLS = '2.2fr 0.75fr 1.1fr 2.3fr 1.5fr 1.55fr 1.35fr'


def w_row(ini, name, meta, lit, rate, stage, who, what, due, due_color, wants, last, last_row=False, visit_missing=False):
    rt = rating(rate, 16) if rate else ''
    bd = '' if last_row else f'; border-bottom: 1px solid {HAIR}'
    st = (f'<span style="display: flex; flex-direction: column"><span style="font-size: 14px; line-height: 20px; color: {MID}; white-space: nowrap">{stage}</span>'
          f'<span style="font-size: 12.5px; line-height: 18px; font-weight: 600; color: {AMB_T}; white-space: nowrap">visit not done</span></span>'
          if visit_missing else f'<span style="font-size: 14px; line-height: 20px; color: {MID}; white-space: nowrap">{stage}</span>')
    return f'''<li style="display: grid; grid-template-columns: {COLS}; gap: 16px; align-items: center; min-height: 60px; padding: 0 20px{bd}">
<div style="display: flex; align-items: center; gap: 12px; min-width: 0">
{ring4(40, lit, ini)}
<div style="min-width: 0; display: flex; flex-direction: column">
<a href="LeadPageWindows.dc.html" style="font-size: 14px; line-height: 20px; font-weight: 600; color: {INK}; text-decoration: none; {ELL}">{name}</a>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">{meta}</span>
</div>
</div>
<span style="display: flex">{rt or f'<span style="font-size: 12.5px; color: {QUIET}">New</span>'}</span>
{st}
<span style="font-size: 14px; line-height: 20px; color: {MID}; {ELL}"><span style="font-weight: 600; color: {INK}">{who}</span> · {what}</span>
<span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {due_color}; {NUM}; white-space: nowrap">{due}</span>
<span style="font-size: 14px; line-height: 20px; color: {MID}; {ELL}">{wants}</span>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}; {NUM}; {ELL}">{last}</span>
</li>'''


def leads_head(view):
    return f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="{H1}">Leads</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">31 open · Monday, 2 November</p>
</div>
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 8px">
<label style="display: flex; align-items: center; gap: 8px; height: 40px; width: 260px; max-width: 100%; padding: 0 12px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 10px; box-sizing: border-box; color: {QUIET}">
{icon('search', 16, 2)}
<input type="search" placeholder="Name, phone or area" aria-label="Search leads" style="border: 0; outline: 0; background: transparent; font-family: inherit; font-size: 14px; color: {INK}; flex: 1; min-width: 0; padding: 0">
</label>
{w_toggle(['List', 'Pipeline'], view)}
{w_btn('Export to Excel')}
{w_btn('Add a lead', 'primary')}
</div>
</div>'''


def leads_filters(cur='All 31'):
    names = ['All 31', 'Due now 5', 'New 3', 'Hot 7', 'Follow-ups 9', 'Visits 2', 'Quotes 4', 'Nurture 6']
    return f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-wrap: wrap; gap: 6px">
{''.join(chip(n, n == cur) for n in names)}
</div>
<div style="display: flex; flex-wrap: wrap; gap: 6px">
{w_drop('Rating')}{w_drop('Stage')}{w_drop('Owner')}{w_drop('Source')}{w_drop('Payment')}
</div>
</div>'''


def leads_windows(measure=False):
    head = leads_head('List')

    def stat(n, label, color=INK):
        return (f'<div style="display: flex; align-items: baseline; gap: 8px"><span style="font-size: 22px; line-height: 26px; font-weight: 700; '
                f'color: {color}; {NUM}">{n}</span><span style="font-size: 13px; line-height: 18px; color: {QUIET}">{label}</span></div>')

    strip = f'''<section aria-label="Where the 31 leads stand" style="padding: 16px 20px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 14px; display: flex; flex-wrap: wrap; align-items: center; gap: 16px 28px">
<div style="flex: 1 1 420px; min-width: 0; display: flex; flex-direction: column; gap: 12px">
<div aria-hidden="true" style="display: flex; height: 8px; gap: 3px">
<div style="flex: 2; background: {RED}; border-radius: 4px"></div>
<div style="flex: 9; background: {OK}; border-radius: 4px"></div>
<div style="flex: 6; background: {AMB}; border-radius: 4px"></div>
<div style="flex: 14; background: #B9C2BB; border-radius: 4px"></div>
</div>
<div style="display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px">
{stat(2, 'our move, late', RED_T)}
{stat(9, 'our move today', OK_T)}
{stat(6, 'on the customer', AMB_T)}
{stat(14, 'another day')}
</div>
</div>
<div style="flex: 0 1 220px; padding-left: 28px; border-left: 1px solid {HAIR}; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 12px; line-height: 16px; color: {QUIET}">Won in October</span>
<span style="font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em; {NUM}">7 of 38</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">4 Aryan · 3 Gaurav</span>
</div>
</section>'''

    filters = leads_filters()

    rows = [
        ('VJ', 'Vikas Jain', 'Sikandra · JustDial', [0, 0, 0, 0], None, 'New', 'Anjali', 'First call, 4 tries so far', '1 h late', RED_T, 'Not asked yet', 'No contact yet'),
        ('AS', 'Arvind Singhal', 'Kamla Nagar · Referral', [1, 1, 0, 0], 'Hot', 'Visit done', 'Aryan', 'Quote with 2 options', '1 day late', RED_T, '5 kW · bank loan', 'Sat, site visit'),
        ('KS', 'Komal Sinha', 'Dayal Bagh · Meta ad', [0, 0, 0, 0], None, 'New', 'Anjali', 'First call', '3 min left', INK, 'Not asked yet', 'No contact yet'),
        ('NR', 'Neha Rastogi', 'Shahganj · Website', [1, 0, 0, 0], 'Warm', 'Contacted', 'Anjali', 'Call back, she asked', 'Today 10:30 am', MID, '3 kW · not decided', 'Sat, spoke 3 min'),
        ('RA', 'Ritu Agrawal', 'Sikandra · Meta ad', [1, 1, 1, 0], 'Hot', 'Quote sent', 'Aryan', 'Follow-up call 1 of 4', 'Today 11:30 am', MID, '4 kW · own funds', 'Sat, site visit'),
        ('SG', 'Sunita Gupta', 'Sikandra · Referral', [1, 0, 1, 0], 'Warm', 'Quote sent', 'Aryan', 'Follow-up call 2 of 4', 'Today 12:00 pm', MID, '3 kW · bank loan', 'Fri, spoke 7 min', True),
        ('SM', 'Sanjay Mittal', 'Trans Yamuna · Walk-in', [1, 0, 0, 0], 'Hot', 'Visit booked', 'Anjali', 'Assign the Sat visit', 'Today, by 7 pm', MID, '5 kW · own funds', 'Today 9:10 am'),
        ('RS', 'Rakesh Sharma', 'Kamla Nagar · Website', [1, 1, 0, 0], 'Hot', 'Visit done', 'Aryan', 'Send the quote', 'Today, by 7 pm', MID, '3 kW · bank loan', 'Fri, site visit'),
        ('SY', 'Sandeep Yadav', 'Shastripuram · Meta ad', [1, 1, 1, 0], 'Cold', 'Quote sent', 'Sandeep', 'not answering', '5 days quiet', AMB_T, '4 kW · bank loan', 'Wed, no answer'),
        ('MS', 'Meena Saxena', 'Dayal Bagh · Referral', [1, 1, 1, 0], 'Hot', 'Quote sent', 'Meena', 'Decides after Diwali', 'By Tue 10 Nov', AMB_T, '5 kW · own funds', 'Thu, spoke 5 min'),
        ('MJ', 'Mukesh Jain', 'Dayal Bagh · Website', [1, 0, 0, 0], 'Warm', 'Visit booked', 'Gaurav', 'Site visit', 'Tue 3 Nov, 11:30 am', MID, '5 kW · own funds', 'Sat, spoke 4 min'),
    ]
    body_rows = '\n'.join(w_row(*r[:12], last_row=(i == len(rows) - 1), visit_missing=(len(r) > 12 and r[12])) for i, r in enumerate(rows))
    table = f'''<div style="background: {WHITE}; border: 1px solid {LINE}; border-radius: 14px; overflow-x: auto">
<div style="min-width: 980px">
<div aria-hidden="true" style="display: grid; grid-template-columns: {COLS}; gap: 16px; align-items: center; height: 40px; padding: 0 20px; border-bottom: 1px solid {LINE}; font-size: 12px; font-weight: 600; letter-spacing: 0.03em; text-transform: uppercase; color: {QUIET}">
<span>Lead</span><span>Rating</span><span>Stage</span><span>Whose move</span><span>Due</span><span>Wants</span><span>Last contact</span>
</div>
<ul style="list-style: none; margin: 0; padding: 0">
{body_rows}
</ul>
</div>
</div>'''
    return windows(1060, 'Leads', head + '\n' + strip + '\n' + filters + '\n' + table)


def p_card(name, rate, what, owner, ini, due, due_color, visit_missing=False):
    rt = rating(rate, 16) if rate else ''
    vm = (f'<span style="align-self: flex-start">{tagx("Visit not done", "amber")}</span>' if visit_missing else '')
    return f'''<li style="padding: 12px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 12px; display: flex; flex-direction: column; gap: 6px">
<a href="LeadPageWindows.dc.html" style="font-size: 14px; line-height: 20px; font-weight: 600; color: {INK}; text-decoration: none; {ELL}">{name}</a>
{f'<span style="display: flex">{rt}</span>' if rt else ''}
<span style="font-size: 13px; line-height: 18px; color: {MID}">{what}</span>
{vm}
<span style="display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-top: 2px">
<span style="font-size: 12.5px; line-height: 18px; font-weight: 600; color: {due_color}; {NUM}; white-space: nowrap">{due}</span>
<span title="{owner}" aria-label="Owner: {owner}" style="display: flex">{avatar(ini, 24)}</span>
</span>
</li>'''


def p_col(title, count, note, note_color, cards, more):
    n = f'<span style="font-size: 12.5px; line-height: 18px; font-weight: 600; color: {note_color}">{note}</span>' if note else ''
    m = (f'<a href="#" style="height: 36px; display: flex; align-items: center; justify-content: center; text-decoration: none; color: {GREEN}; '
         f'font-size: 13px; font-weight: 600">{more} more</a>') if more else ''
    return f'''<section aria-label="{title}" style="flex: 1 1 190px; min-width: 0; box-sizing: border-box; padding: 8px; background: #EBEEE9; border-radius: 14px; display: flex; flex-direction: column; gap: 8px">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px; height: 32px; padding: 0 6px">
<h2 style="margin: 0; display: flex; align-items: baseline; gap: 6px; font-size: 14px; line-height: 20px; font-weight: 600; white-space: nowrap">{title}<span style="font-size: 13px; font-weight: 500; color: {QUIET}; {NUM}">{count}</span></h2>
{n}
</div>
<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column; gap: 8px">
{chr(10).join(cards)}
</ul>
{m}
</section>'''


def leads_pipeline(measure=False):
    cols = [
        p_col('New', 3, '1 late', RED_T, [
            p_card('Vikas Jain', None, 'First call, 4 tries so far', 'Anjali', 'AN', '1 h late', RED_T),
            p_card('Komal Sinha', None, 'First call', 'Anjali', 'AN', '3 min left', INK),
            p_card('Deepak Verma', None, 'Try 4 of 6, WhatsApp first', 'Anjali', 'AN', 'Today 2:00 pm', MID),
        ], 0),
        p_col('Contacted', 5, '', MID, [
            p_card('Neha Rastogi', 'Warm', 'Call back, as she asked', 'Anjali', 'AN', 'Today 10:30 am', MID),
            p_card('Anita Verma', 'Warm', 'Call back this evening', 'Anjali', 'AN', 'Today 6:00 pm', MID),
            p_card('Pooja Mittal', 'Hot', 'Book the visit', 'Anjali', 'AN', 'Tue 11:00 am', MID),
        ], 2),
        p_col('Visit booked', 4, '', MID, [
            p_card('Sanjay Mittal', 'Hot', 'Assign the Sat visit', 'Anjali', 'AN', 'Today, by 7 pm', MID),
            p_card('Mukesh Jain', 'Warm', 'Site visit, Dayal Bagh', 'Gaurav', 'GV', 'Tue 11:30 am', MID),
            p_card('Nitin Garg', 'Warm', 'Site visit, Sikandra', 'Aryan', 'AR', 'Wed 4:00 pm', MID),
        ], 1),
        p_col('Visit done', 4, '1 late', RED_T, [
            p_card('Arvind Singhal', 'Hot', 'Make the quote, 2 options', 'Aryan', 'AR', '1 day late', RED_T),
            p_card('Rakesh Sharma', 'Hot', 'Send the quote, 3 kW', 'Aryan', 'AR', 'Today, by 7 pm', MID),
            p_card('Amit Chaturvedi', 'Warm', 'Make the quote, 5 kW', 'Gaurav', 'GV', 'Tue, by 7 pm', MID),
        ], 1),
        p_col('Quote sent', 9, '', MID, [
            p_card('Ritu Agrawal', 'Hot', 'Follow-up call 1 of 4', 'Aryan', 'AR', 'Today 11:30 am', MID),
            p_card('Sunita Gupta', 'Warm', 'Follow-up call 2 of 4', 'Aryan', 'AR', 'Today 12:00 pm', MID, True),
            p_card('Sandeep Yadav', 'Cold', 'Not answering, 4 tries', 'Aryan', 'AR', '5 days quiet', AMB_T),
            p_card('Meena Saxena', 'Hot', 'Decides after Diwali', 'Gaurav', 'GV', 'By Tue 10 Nov', AMB_T),
        ], 5),
    ]
    board = ('<div style="display: flex; flex-wrap: wrap; align-items: flex-start; gap: 12px">\n' + '\n'.join(cols) + '\n</div>')
    return windows(1010, 'Leads', leads_head('Pipeline') + '\n' + leads_filters() + '\n' + board)


def check_row(title, sub, done=True, last=False):
    bd = '' if last else f'; border-bottom: 1px solid {HAIR}'
    mark = (icon('check', 18, 2.4, OK) if done else
            f'<span aria-hidden="true" style="width: 14px; height: 14px; margin: 2px; border-radius: 50%; border: 1.8px solid #9AA39C; box-sizing: border-box; flex: none"></span>')
    tw = '500' if done else '600'
    return (f'<li style="min-height: 52px; display: flex; align-items: center; gap: 12px{bd}">{mark}'
            f'<span style="display: flex; flex-direction: column; min-width: 0"><span style="font-size: 14px; line-height: 20px; font-weight: {tw}">{title}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{sub}</span></span></li>')


def lead_page_windows(measure=False):
    head = f'''<div style="display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 16px">
<div style="display: flex; align-items: center; gap: 16px; min-width: 0">
{ring4(64, [1, 1, 1, 0], 'RA', GROUND)}
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
<nav aria-label="Where you are" style="font-size: 12.5px; line-height: 18px; color: {QUIET}"><a href="LeadsWindows.dc.html" style="color: {GREEN}; text-decoration: none; font-weight: 600">Leads</a> / Ritu Agrawal</nav>
<h1 style="{H1}">Ritu Agrawal</h1>
<p style="margin: 0; display: flex; flex-wrap: wrap; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; color: {QUIET}">{rating('Hot')}· Sikandra · 4 kW on-grid · own funds · with Aryan</p>
</div>
</div>
<div style="display: flex; flex-wrap: wrap; align-items: center; gap: 8px">
{w_btn('WhatsApp', 'outline', 'chat')}
{w_btn('Log', 'outline', 'pencil')}
{w_btn('Book a visit', 'outline', 'calendar')}
{w_btn('Call', 'primary', 'phone')}
<button aria-label="More actions" style="width: 40px; height: 40px; border: 1px solid #C9D0C9; border-radius: 10px; background: {WHITE}; color: {INK}; display: flex; align-items: center; justify-content: center; padding: 0">{dots_icon(20)}</button>
</div>
</div>'''

    win = f'''<section style="padding: 16px 16px 4px; {CARD}; display: flex; flex-direction: column; gap: 8px">
{card_head('To win', f'<span style="font-size: 13px; line-height: 18px; font-weight: 600; color: {MID}">4 of 5 done</span>')}
<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column">
{check_row('Who decides', 'Ritu, with her husband Rajesh')}
{check_row('How they pay', 'Own funds')}
{check_row('Requirement agreed', '4 kW on-grid, 8 panels')}
{check_row('Quote the same day', 'Q-0118, on the day of the site visit')}
{check_row('Main worry answered', 'How long the load enhancement takes', False, True)}
</ul>
</section>'''

    act = f'''<section style="padding: 20px 20px 8px; {CARD}; display: flex; flex-direction: column">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 16px">
<h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Activity</h2>
<button style="height: 32px; padding: 0 4px 0 8px; border: 0; background: transparent; font-family: inherit; font-size: 13px; font-weight: 600; color: {MID}; display: flex; align-items: center; gap: 4px">Key events{icon('down', 14, 2)}</button>
</div>
{lead_timeline(False)}
<a href="#" style="height: 44px; margin-top: 8px; border-top: 1px solid {HAIR}; display: flex; align-items: center; justify-content: space-between; text-decoration: none; color: {GREEN}; font-size: 14px; font-weight: 600">Show everything, 9 more
{icon('next', 18, 2)}</a>
</section>'''

    why = why_card('Hot', ['Own house, bill ₹3,800 a month', 'Decides by Fri 6 Nov', 'Spoke today'], 'comparing our quote with one more', '0')
    cols = f'''<div style="display: flex; flex-wrap: wrap; align-items: flex-start; gap: 16px">
<div style="flex: 5 1 340px; min-width: 0; display: flex; flex-direction: column; gap: 16px">
{hero_card('0', False)}
{ritu_progress('0', False)}
{why}
{win}
</div>
<div style="flex: 7 1 460px; min-width: 0; display: flex; flex-direction: column; gap: 12px">
<div style="max-width: 440px">{segmented(['Activity', 'Quotes 1', 'Visits 1', 'Details'], 'Activity', 36, 13, '0')}</div>
{act}
</div>
</div>'''
    return windows(1150, 'Leads', head + '\n' + cols)


BOARDS = [
    ('LeadsWindows', 'Leads on Windows, proposed', 1366, 1060, leads_windows, False),
    ('LeadsPipeline', 'Leads pipeline on Windows, proposed', 1366, 1010, leads_pipeline, False),
    ('LeadPageWindows', 'Lead page on Windows, proposed', 1366, 1150, lead_page_windows, False),
]
