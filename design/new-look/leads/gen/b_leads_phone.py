# Leads on the phone, in the new look.
from lib import *


def lead_row(initials, name, stage, tone, n, action, context, due, due_color, pay='', bg=WHITE):
    sc = score(n) if n is not None else ''
    pay_html = (f'<span style="flex: none; font-size: 12.5px; line-height: 18px; color: {QUIET}">{pay}</span>' if pay else '')
    return f'''<a href="LeadPage.dc.html" style="display: flex; align-items: center; gap: 12px; padding: 12px 14px; text-decoration: none; color: inherit">
{lead_ring(44, stage, tone, initials, bg)}
<div style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 8px">
<span style="display: flex; align-items: center; gap: 8px; min-width: 0"><span style="font-size: 16px; line-height: 22px; font-weight: 600; {ELL}">{name}</span>{sc}</span>
<span style="flex: none; font-size: 12.5px; line-height: 18px; font-weight: 600; color: {due_color}; {NUM}">{due}</span>
</div>
<div style="display: flex; align-items: baseline; justify-content: space-between; gap: 8px">
<span style="font-size: 14px; line-height: 20px; color: {MID}; {ELL}"><span style="font-weight: 600; color: {INK}">{action}</span> · {context}</span>
{pay_html}
</div>
</div>
</a>'''


def leads_queue(measure=False):
    head = f'''<header style="padding: 20px 20px 12px; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: flex-end; justify-content: space-between; gap: 12px">
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="margin: 0; font-size: 28px; line-height: 34px; font-weight: 700; letter-spacing: -0.02em">Leads</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">31 open, 5 to call now</p>
</div>
<div style="display: flex; gap: 8px">
{icon_btn('filter', 'Filter')}
{icon_btn('plus', 'Add a lead')}
</div>
</div>
{search_field('Name, phone or area', 'Search leads')}
</header>'''

    chips = (f'<div style="padding: 0 0 0 20px; display: flex; gap: 6px; overflow: hidden; flex: none">'
             + chip('Due now 5', True) + chip('New 3') + chip('Follow-ups 9') + chip('Visits 2') + chip('Nurture 6') + chip('All 31')
             + '</div>')

    up = f'''<section aria-label="Up next" style="padding: 16px; {CARD}; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px">
<span style="{CAPS}; color: {RED_T}">Up next: first call</span>
{pill('1 h late', 'red')}
</div>
<div style="display: flex; align-items: center; gap: 14px">
{lead_ring(56, 1, RED, 'VJ', label='New lead, the first call is late')}
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em">Vikas Jain</span>
<span style="font-size: 13px; line-height: 18px; color: {QUIET}">Sikandra · JustDial · came in at 9:00 am</span>
</div>
</div>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {MID}">4 tries, no answer yet. Last try at 9:52 am.</p>
<div style="display: grid; grid-template-columns: 1.4fr 1fr; gap: 8px">
{btn('Call Vikas', 'primary', 48, 'phone')}
{btn('WhatsApp', 'outline', 48)}
</div>
</section>'''

    due_now = list_card([
        lead_row('KS', 'Komal Sinha', 1, OK, None, 'First call', 'Dayal Bagh, Meta ad', '3 min left', INK),
        lead_row('NR', 'Neha Rastogi', 2, OK, 3, 'Call back', 'she asked for 10:30', '10:30 am', MID),
        lead_row('SM', 'Sanjay Mittal', 3, OK, 3, 'Assign the survey', 'Sat 11:00', 'By 7 pm', MID, 'Own funds'),
        lead_row('SY', 'Sandeep Yadav', 5, AMB, 3, 'Help Aryan', 'office number', 'Asked 9:56', AMB_T, 'Bank loan'),
    ])
    later = list_card([
        lead_row('DV', 'Deepak Verma', 1, OK, 1, 'WhatsApp, then call', 'try 4 of 6', '2:00 pm', MID),
        lead_row('AV', 'Anita Verma', 2, OK, 2, 'Call back', 'she asked for the evening', '6:00 pm', MID),
    ])

    main = f'''<main style="padding: 16px 20px 0; display: flex; flex-direction: column; gap: 8px; flex: none">
{up}
{group_label('Due now', 4, MID, '8px 0 0')}
{due_now}
{group_label('Later today', 9, MID, '8px 0 0')}
{later}
</main>'''
    return phone(1000, head + '\n' + chips + '\n' + main, 'Leads', measure)


def hero_card(margin='0 20px', call=True):
    """The first card on every lead: whose move, what happens next and when."""
    buttons = (f'''<div style="display: grid; grid-template-columns: 1.4fr 1fr; gap: 8px">
{btn('Call now', 'primary', 48, 'phone')}
{btn('Change', 'outline', 48)}
</div>''' if call else f'''<div style="display: flex; align-items: center; justify-content: space-between; gap: 12px">
<span style="display: flex; align-items: center; gap: 8px; font-size: 13px; line-height: 18px; color: {MID}">{avatar('AR', 28)}Aryan calls her</span>
{btn('Change', 'outline', 40)}
</div>''')
    return f'''<section aria-label="What happens next" style="margin: {margin}; padding: 16px; {CARD}; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px">
<span style="{CAPS}; color: {AMB_T}">Waiting on Ritu</span>
<span style="font-size: 12.5px; line-height: 18px; font-weight: 600; color: {AMB_T}; {NUM}">Decides by Fri 6 Nov</span>
</div>
<div style="display: flex; flex-direction: column; gap: 4px">
<p style="margin: 0; font-size: 18px; line-height: 24px; font-weight: 600">Call on Fri 6 Nov, 11:00 am</p>
<p style="margin: 0; font-size: 14px; line-height: 20px; color: {MID}">Follow-up 2 of 4 after the quote. She decides with her husband.</p>
</div>
{buttons}
</section>'''


def lead_top():
    return top_bar('Leads', 'LeadsQueue.dc.html') + f'''
<header style="padding: 4px 20px 16px; display: flex; align-items: center; gap: 16px; flex: none">
{lead_ring(72, 5, AMB, 'RA', GROUND, 'Stage 5 of 6, quote sent; waiting on the customer')}
<div style="min-width: 0; display: flex; flex-direction: column; gap: 2px">
<h1 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em">Ritu Agrawal</h1>
<p style="margin: 0; font-size: 13px; line-height: 18px; color: {QUIET}">Sikandra · 4 kW on-grid · own funds</p>
<p style="margin: 0; display: flex; align-items: center; gap: 8px; font-size: 13px; line-height: 18px; color: {QUIET}">{score(4)}Strong · with Aryan</p>
</div>
</header>
''' + hero_card()


def lead_timeline(phone_layout=True):
    m = phone_layout
    today = tl_day('Today', [
        tl_item('phone', 'Spoke 6 min: decides by Friday', '11:40 am',
                'Comparing two quotes. Asked how long the load enhancement takes.', 'Aryan',
                'Has ours and one more. Will decide with Rajesh by Friday.', True, time_in_meta=m),
        tl_item('phoneoff', '2 tries, no answer', '10:05 and 10:50 am', None, last=True, quiet=True, time_in_meta=m),
    ], first=True)
    sat = tl_day('Sat 31 Oct', [
        tl_item('doc', 'Quote sent: 4 kW on-grid', '5:10 pm', 'Q-0118 on WhatsApp · valid until 15 Nov', 'Aryan', time_in_meta=m),
        tl_item('house', 'Survey done: 4 kW fits the roof', '12:30 pm', 'Flat roof, about 420 sq ft without shade · 6 photos', 'Aryan', last=True, time_in_meta=m),
    ])
    thu = tl_day('Thu 29 Oct', [
        tl_item('swap', 'Survey booked, lead given to Aryan', '10:31 am',
                'Sat 31 Oct, 11:30 am. Own funds, 4 kW, decides with her husband.', 'Anjali', time_in_meta=m),
        tl_item('chat', 'Bill photo on WhatsApp', '10:20 am', 'Torrent Power · 3 kW sanctioned · ₹3,800 a month', 'Ritu', time_in_meta=m),
        tl_item('phone', 'First call, 4 min: wants solar for the summer bills', '10:05 am', None, 'Anjali', None, True, time_in_meta=m),
        tl_item('globe', 'Website enquiry, given to Anjali', '10:02 am', 'Meta ad', last=True, time_in_meta=m),
    ])
    return today + sat + thu


def lead_page(measure=False):
    stage = f'''<section style="margin: 16px 20px 0; padding: 16px 16px 4px; {CARD}; display: flex; flex-direction: column; gap: 12px; flex: none">
{card_head('Quote sent', f'<span style="font-size: 13px; line-height: 18px; color: {QUIET}">Stage 5 of 6 · next, Won</span>')}
{seg_bar(6, 4, AMB)}
<ul style="list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column">
{kv('Last contact', 'Today 11:40 am · spoke 6 min')}
{kv('Quote', 'Q-0118 · valid until 15 Nov')}
<li><a href="#" style="min-height: 60px; display: flex; align-items: center; justify-content: space-between; gap: 12px; text-decoration: none; color: inherit">
<span style="display: flex; flex-direction: column; gap: 2px; min-width: 0"><span style="font-size: 14px; line-height: 20px; font-weight: 600">To win: 4 of 5 done</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">Next, say how long the load enhancement takes</span></span>
{icon('next', 18, 2, QUIET)}</a></li>
</ul>
</section>'''

    act = f'''<section style="margin: 12px 20px 0; padding: 16px 16px 8px; {CARD}; display: flex; flex-direction: column; flex: none">
<div style="display: flex; align-items: center; justify-content: space-between; gap: 8px; margin-bottom: 14px">
<h2 style="margin: 0; font-size: 16px; line-height: 22px; font-weight: 600">Activity</h2>
<button style="height: 32px; padding: 0 4px 0 8px; border: 0; background: transparent; font-family: inherit; font-size: 13px; font-weight: 600; color: {MID}; display: flex; align-items: center; gap: 4px">Key events{icon('down', 14, 2)}</button>
</div>
{lead_timeline()}
<a href="#" style="height: 44px; margin-top: 8px; border-top: 1px solid {HAIR}; display: flex; align-items: center; justify-content: space-between; text-decoration: none; color: {GREEN}; font-size: 14px; font-weight: 600">Show everything, 9 more
{icon('next', 18, 2)}</a>
</section>'''

    body = (lead_top() + '\n'
            + quick_actions([('WhatsApp', 'chat'), ('Log', 'pencil'), ('Visit', 'calendar'), ('Quote', 'doc')]) + '\n'
            + stage + '\n'
            + segmented(['Activity', 'Quotes 1', 'Visits 1', 'Details'], 'Activity', margin='16px 20px 0') + '\n'
            + act)
    return phone(1790, body, 'Leads', measure)


def contact_row(title, sub, label, last=False):
    bd = '' if last else f'; border-bottom: 1px solid {HAIR}'
    return (f'<li style="min-height: 64px; display: flex; align-items: center; justify-content: space-between; gap: 12px{bd}">'
            f'<span style="display: flex; flex-direction: column; gap: 2px; min-width: 0">'
            f'<span style="font-size: 14px; line-height: 20px; font-weight: 600">{title}</span>'
            f'<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{sub}</span></span>'
            f'{icon_btn("phone", label, 40, "round")}</li>')


def detail_card(title, inner, right=None, pad='16px 16px 4px'):
    r = text_link('Edit') if right is None else right
    return (f'<section style="margin: 12px 20px 0; padding: {pad}; {CARD}; display: flex; flex-direction: column; gap: 8px; flex: none">\n'
            f'{card_head(title, r)}\n{inner}\n</section>')


def lead_details(measure=False):
    ul = 'list-style: none; margin: 0; padding: 0; display: flex; flex-direction: column'
    contact = detail_card('Contact', f'''<ul style="{ul}">
{contact_row('98370 10015', 'Ritu · on WhatsApp too · best after 4 pm', 'Call Ritu')}
{contact_row('Rajesh Agrawal, her husband', '98370 10016 · decides with her', 'Call Rajesh', True)}
</ul>''')

    address = detail_card('Address', f'''<p style="margin: 0; font-size: 14px; line-height: 20px">14, Sector 7, Avas Vikas Colony, Sikandra, Agra 282007</p>
<p style="margin: 0; font-size: 12.5px; line-height: 18px; color: {QUIET}">Near Shiv Mandir · 11 km from the office</p>
<a href="#" style="height: 44px; display: flex; align-items: center; gap: 6px; text-decoration: none; color: {GREEN}; font-size: 14px; font-weight: 600">{icon('pin', 18)}Directions</a>''')

    name_ok = (f'<span style="display: inline-flex; align-items: center; gap: 6px; color: {OK_T}">{icon("check", 15, 2.6)}Ritu Agrawal</span>')
    conn = detail_card('Electricity connection', f'''<ul style="{ul}">
{kv('DISCOM', 'Torrent Power')}
{kv('Consumer number', '1102 3344 56')}
{kv('Name on the bill', name_ok)}
{kv('Sanctioned load', '3 kW, single phase')}
{kv('Monthly bill', '₹3,800 · about 450 units', True)}
</ul>
{notice('<span style="font-weight: 600">Eligible after 1 correction.</span> Load enhancement, 3 kW to 4 kW. Pankaj applies at Torrent after booking.')}
<div style="height: 4px"></div>''')

    pay = detail_card('Payment and decision', f'''{segmented(['Own funds', 'Bank loan', 'Not decided'], 'Own funds', 36, 13, '4px 0 0')}
<ul style="{ul}">
{kv('Who decides', 'Ritu and Rajesh')}
{kv('By when', 'Fri 6 Nov')}
{kv('Main worry', 'Load enhancement time', True)}
</ul>''')

    roof = detail_card('Roof and site', f'''<ul style="{ul}">
{kv('Roof', 'Flat RCC, 2 floors')}
{kv('Shade-free area', 'About 420 sq ft')}
{kv('Fits', '4 kW · 8 panels')}
<li><a href="#" style="min-height: 44px; display: flex; align-items: center; justify-content: space-between; gap: 12px; text-decoration: none; color: {GREEN}; font-size: 14px; font-weight: 600">6 survey photos{icon('next', 18, 2)}</a></li>
</ul>''', f'<span style="font-size: 13px; line-height: 18px; color: {QUIET}">Survey, Sat 31 Oct</span>')

    src = detail_card('Enquiry', f'''<p style="margin: 0; font-size: 14px; line-height: 20px">Website form, from a Meta ad</p>
<p style="margin: 0 0 12px; font-size: 12.5px; line-height: 18px; color: {QUIET}">Thu 29 Oct, 10:02 am · first call 3 minutes later</p>''', '')

    body = (top_bar('Leads', 'LeadsQueue.dc.html', 'Ritu Agrawal') + '\n'
            + segmented(['Activity', 'Quotes 1', 'Visits 1', 'Details'], 'Details', margin='4px 20px 4px') + '\n'
            + contact + '\n' + address + '\n' + conn + '\n' + pay + '\n' + roof + '\n' + src)
    return phone(1570, body, 'Leads', measure)


def opt(text, on=False):
    st = (f'border: 1.5px solid {GREEN}; background: {TINT}; color: {OK_T}; font-weight: 600' if on
          else f'border: 1px solid #D5DAD3; background: {WHITE}; color: {INK}; font-weight: 500')
    return (f'<button aria-pressed="{"true" if on else "false"}" style="height: 44px; padding: 0 4px; border-radius: 12px; font-family: inherit; '
            f'font-size: 13px; box-sizing: border-box; {st}">{text}</button>')


def call_outcome():
    grid3 = 'display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 8px'
    grid2 = 'display: grid; grid-template-columns: repeat(2, minmax(0, 1fr)); gap: 8px'
    sheet = f'''<section role="dialog" aria-label="How did the call go?" style="position: absolute; left: 0; right: 0; bottom: 0; background: {WHITE}; border-radius: 20px 20px 0 0; padding: 8px 20px 20px; display: flex; flex-direction: column; gap: 16px">
<span aria-hidden="true" style="width: 36px; height: 4px; border-radius: 2px; background: #CBD1CB; align-self: center"></span>
<div style="display: flex; flex-direction: column; gap: 2px">
<h1 style="margin: 0; font-size: 22px; line-height: 28px; font-weight: 700; letter-spacing: -0.01em">How did the call go?</h1>
<p style="margin: 0; display: flex; align-items: center; gap: 6px; font-size: 13px; line-height: 18px; color: {QUIET}">Ritu Agrawal · 6 min ·<span style="display: inline-flex; align-items: center; gap: 4px; color: {OK_T}; font-weight: 600">{icon('check', 13, 2.6)}in the call log</span></p>
</div>
<div style="display: flex; flex-direction: column; gap: 8px">
<span style="{CAPS}; color: {MID}">Result</span>
<div style="{grid3}">
{opt('Connected', True)}{opt('No answer')}{opt('Busy')}
{opt('Switched off')}{opt('Call back')}{opt('Wrong number')}
</div>
</div>
<div style="display: flex; flex-direction: column; gap: 8px">
<span style="{CAPS}; color: {MID}">What she said</span>
<div style="{grid2}">
{opt('Wants a visit')}{opt('Thinking it over', True)}
{opt('Call later')}{opt('Not interested')}
</div>
<textarea aria-label="A few words, if needed" rows="2" style="margin: 0; padding: 10px 12px; border: 1px solid #D5DAD3; border-radius: 12px; font-family: inherit; font-size: 14px; line-height: 20px; color: {INK}; resize: none; box-sizing: border-box; width: 100%; height: 62px; outline: 0">Has our quote and one more. Decides with Rajesh by Friday.</textarea>
</div>
<div style="display: flex; flex-direction: column; gap: 8px">
<span style="{CAPS}; color: {MID}">Next follow-up</span>
<div style="padding: 12px 14px; border-radius: 12px; background: {GROUND}; display: flex; align-items: center; gap: 12px">
<span aria-hidden="true" style="width: 36px; height: 36px; border-radius: 50%; flex: none; background: {WHITE}; border: 1px solid {LINE}; box-sizing: border-box; display: flex; align-items: center; justify-content: center; color: {MID}">{icon('phone', 17)}</span>
<span style="flex: 1; min-width: 0; display: flex; flex-direction: column; gap: 2px">
<span style="font-size: 14px; line-height: 20px; font-weight: 600">Call on Fri 6 Nov, 11:00 am</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">Follow-up 2 of 4 after the quote · Aryan</span>
</span>
{text_link('Change')}
</div>
</div>
{btn('Save', 'primary', 48, None, '; width: 100%')}
</section>'''
    body = (lead_top() + '\n'
            + f'<div aria-hidden="true" style="position: absolute; left: 0; top: 0; right: 0; bottom: 0; background: rgba(20, 32, 26, 0.5)"></div>\n'
            + sheet)
    return phone(844, body, None, False, '; position: relative')


def add_lead(measure=False):
    field = lambda label, ph, last=False: (
        f'<li style="min-height: 56px; display: flex; align-items: center; justify-content: space-between; gap: 12px'
        + ('' if last else f'; border-bottom: 1px solid {HAIR}') + '">'
        f'<span style="display: flex; flex-direction: column; gap: 2px"><span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">{label}</span>'
        f'<span style="font-size: 14px; line-height: 20px; color: #7C877F">{ph}</span></span>{icon("next", 18, 2, "#B9C2BB")}</li>')
    body = top_bar('Leads', 'LeadsQueue.dc.html', 'New lead', False) + f'''
<div style="padding: 12px 20px 0; display: flex; flex-direction: column; gap: 8px; flex: none">
<label for="mobile" style="{CAPS}; color: {MID}">Mobile number</label>
<input id="mobile" type="tel" value="98370 10015" style="height: 56px; width: 100%; padding: 0 16px; border: 1.5px solid {GREEN}; border-radius: 12px; background: {WHITE}; font-family: inherit; font-size: 22px; font-weight: 600; letter-spacing: 0.02em; color: {INK}; box-sizing: border-box; outline: 0">
</div>
<section aria-label="This number already has a lead" style="margin: 12px 20px 0; padding: 16px; {CARD}; display: flex; flex-direction: column; gap: 12px; flex: none">
<div style="display: flex; align-items: center; gap: 8px; color: {AMB_T}">{icon('alert', 18, 2)}<span style="font-size: 14px; line-height: 20px; font-weight: 600">This number already has a lead</span></div>
<a href="LeadPage.dc.html" style="display: flex; align-items: center; gap: 12px; padding: 12px; border-radius: 12px; background: {GROUND}; text-decoration: none; color: inherit">
{lead_ring(44, 5, AMB, 'RA', GROUND)}
<span style="display: flex; flex-direction: column; gap: 2px; min-width: 0">
<span style="font-size: 16px; line-height: 22px; font-weight: 600">Ritu Agrawal</span>
<span style="font-size: 13px; line-height: 18px; color: {MID}">Quote sent · with Aryan · Sikandra</span>
<span style="font-size: 12.5px; line-height: 18px; color: {QUIET}">Last contact today, 11:40 am</span>
</span>
</a>
<div style="display: grid; grid-template-columns: 1fr 1.2fr; gap: 8px">
{btn('Open the lead', 'outline', 48)}
{btn('Add this enquiry', 'primary', 48)}
</div>
</section>
<ul aria-label="The rest of the form, off until the number is new" style="list-style: none; margin: 12px 20px 0; padding: 0 16px; {CARD}; opacity: 0.6; display: flex; flex-direction: column; flex: none">
{field('Name', "Customer's name")}
{field('Area', 'Area or colony')}
{field('Came from', 'Pick the source', True)}
</ul>
<div style="flex: 1; min-height: 24px"></div>
<div style="padding: 12px 20px 20px; background: {WHITE}; border-top: 1px solid {LINE}; flex: none">
{btn('Save the new lead', 'disabled', 48, None, '; width: 100%')}
</div>'''
    return phone(720, body, None, measure)
