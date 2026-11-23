# The shared screens outside Leads, in the new look: My Day and More.
from lib import *

CHEV = '#9AA39C'


def day_row(time, tcolor, title, sub, trail='next', call_label=''):
    if trail == 'call':
        t = icon_btn('phone', call_label, 40, 'round')
    elif trail == 'done':
        t = icon('check', 18, 2.4, OK)
    else:
        t = icon('next', 18, 2, CHEV)
    return f'''<div style="min-height: 60px; display: flex; align-items: center; gap: 12px; padding: 8px 14px; box-sizing: border-box">
<a href="#" style="flex: 1; min-width: 0; display: flex; align-items: center; gap: 12px; text-decoration: none; color: inherit">
<span style="flex: none; width: 58px; font-size: 13px; line-height: 18px; font-weight: 600; color: {tcolor}; {NUM}">{time}</span>
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">{title}</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">{sub}</span>
</span>
</a>
{t}
</div>'''


def my_day(measure=False):
    head = f'''<header style="padding: 20px 20px 14px; display: flex; align-items: flex-end; justify-content: space-between; gap: 12px; flex: none">
<div style="display: flex; flex-direction: column; gap: 2px; min-width: 0">
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Friday, 30 October</p>
<h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.02em">My Day</h1>
</div>
{icon_btn('plus', 'Add a task')}
</header>'''

    def num(n, label, color=INK, first=False):
        pl = '' if first else f'; padding-left: 16px; border-left: 1px solid {HAIR}'
        return (f'<div style="display: flex; flex-direction: column; gap: 2px{pl}"><span style="font-size: 22px; line-height: 26px; font-weight: 700; '
                f'color: {color}; {NUM}">{n}</span><span style="font-size: 12px; line-height: 16px; color: {QUIET}">{label}</span></div>')

    strip = f'''<section aria-label="Today in numbers" style="margin: 0 20px; padding: 14px 16px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 14px; display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); flex: none">
{num(10, 'to do', INK, True)}
{num(1, 'late', RED_T)}
{num(0, 'done')}
</section>'''

    late = list_card([
        day_row('9:30', RED_T, 'Call back Kavita Verma', 'Lead · she asked for a call after 9', 'call', 'Call Kavita'),
    ])
    today = list_card([
        day_row('10:00', INK, 'Call Rakesh Sharma', 'Lead · before the 10:30 survey', 'call', 'Call Rakesh'),
        day_row('10:30', MID, 'Site survey, Rakesh Sharma', 'Lead · Kamla Nagar · wants 3 kW'),
        day_row('11:30', MID, 'First call, Neha Rastogi', 'Lead · given by Anjali at 9:30', 'call', 'Call Neha'),
        day_row('12:00', MID, 'Follow up with Sunita Gupta', 'Lead · quote sent 3 days ago', 'call', 'Call Sunita'),
        day_row('1:30 pm', MID, 'Site survey, Mukesh Jain', 'Lead · Dayal Bagh · wants 5 kW'),
        day_row('3:00 pm', MID, 'Check the loan at SBI', 'Job 1038 · Shalini Bhatia'),
        day_row('4:00 pm', MID, 'Collect ₹54,500', 'Job 1042 · Anil Bansal, by cheque'),
        day_row('5:30 pm', MID, 'Call Amit Chaturvedi', 'Lead · he takes your call after 5', 'call', 'Call Amit'),
        day_row('7:00 pm', MID, 'Quote for Meena Saxena', 'Lead · 5 kW on-grid'),
    ])
    waiting = list_card([f'''<a href="#" style="min-height: 60px; display: flex; align-items: center; gap: 12px; padding: 8px 14px; box-sizing: border-box; text-decoration: none; color: inherit">
{avatar('AN', 36)}
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 14px; line-height: 20px; font-weight: 600; {ELL}">Yogesh Saini</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}; {ELL}">Next try 11:00 am · your calls wait</span>
</span>
{icon('next', 18, 2, CHEV)}
</a>'''])

    main = f'''<main style="padding: 16px 20px 0; display: flex; flex-direction: column; gap: 8px; flex: none">
{group_label('Late', 1, RED_T)}
{late}
{group_label('Today', 9, MID, '8px 0 0')}
{today}
{group_label('Anjali is helping', 1, MID, '8px 0 0')}
{waiting}
</main>'''
    body = (head + '\n' + strip + '\n'
            + segmented(['All 10', 'Calls 5', 'Visits 2', 'Quotes 1', 'Money 1'], 'All 10', 40, 12.5) + '\n' + main)
    return phone(1100, body, 'My Day', measure)


def menu_row(ic, label, value='', badge=None):
    b = (f'<span style="min-width: 20px; height: 20px; padding: 0 6px; box-sizing: border-box; border-radius: 10px; background: {RED_T}; color: {WHITE}; '
         f'font-size: 12px; line-height: 20px; font-weight: 700; text-align: center; {NUM}">{badge}</span>') if badge else ''
    v = f'<span style="font-size: 13px; line-height: 18px; color: {QUIET}; flex: none">{value}</span>' if value else ''
    return (f'<a href="#" style="min-height: 52px; display: flex; align-items: center; gap: 14px; padding: 0 14px; text-decoration: none; color: inherit">'
            f'{icon(ic, 20, 1.8, MID)}<span style="flex: 1; min-width: 0; font-size: 15px; line-height: 22px; font-weight: 500">{label}</span>'
            f'{v}{b}{icon("next", 18, 2, CHEV)}</a>')


def more(measure=False):
    head = f'''<header style="padding: 20px 20px 14px; flex: none">
<h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.02em">More</h1>
</header>
<a href="#" style="margin: 0 20px; padding: 14px 16px; background: {WHITE}; border: 1px solid {LINE}; border-radius: 16px; display: flex; align-items: center; gap: 14px; text-decoration: none; color: inherit; flex: none">
{avatar('SH', 56, True)}
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 16px; line-height: 22px; font-weight: 600">Shravan</span>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}">CEO · profile and password</span>
</span>
{icon('next', 18, 2, CHEV)}
</a>'''
    main = f'''<main style="padding: 16px 20px 0; display: flex; flex-direction: column; gap: 8px; flex: none">
{group_label('Work', None, MID)}
{list_card([menu_row('alert', 'Needs attention', '', 5), menu_row('user', 'Customers', '118'), menu_row('pin', 'Outside work', '6 open'), menu_row('calendar', 'Visits', '3 today')])}
{group_label('Team', None, MID, '8px 0 0')}
{list_card([menu_row('leads', 'People', '9'), menu_row('clock', 'Attendance', '2 requests'), menu_row('target', 'Last seen')])}
{group_label('Settings', None, MID, '8px 0 0')}
{list_card([menu_row('filter', 'Roles and Settings'), menu_row('phone', 'Calls on this phone', 'On'), menu_row('bell', 'Notifications'), menu_row('download', 'Updates', 'Build 16, up to date')])}
<div style="height: 8px"></div>
{list_card([f'<a href="#" style="min-height: 52px; display: flex; align-items: center; gap: 14px; padding: 0 14px; text-decoration: none; color: {INK}">{icon("logout", 20, 1.8, MID)}<span style="font-size: 15px; line-height: 22px; font-weight: 500">Log out</span></a>'])}
</main>'''
    return phone(1030, head + '\n' + main, 'More', measure)


BOARDS = [
    ('MyDay', 'My Day on the phone, proposed', 390, 1100, my_day, True),
    ('More', 'More on the phone, proposed', 390, 1030, more, True),
]
