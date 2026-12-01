# The sample quote behind the PDF design, and the sums a quote needs.
# Every figure on the pages is worked out here from one set of inputs, so the pages always agree.
# The names and figures are samples from the demo story. The real ones come from the lead and from
# Quote Maker's settings (the catalogue, the tariff, the generation pattern, the payment terms).

COMPANY = dict(
    name='ST Green Energy', tagline='Solar Done Right', address='HIG/B-175, Shastripuram, Agra',
    phones=['97626 69501', '97600 18973'], families='100+',
)

# What Bharat set on 26 Nov (request R46):
#   the structure is the customer's choice of ZAM (width 160 mm), HDG (width 150 mm) or Pre-GI (less);
#   AC and DC cables are Havells or Polycab only, pure copper: 4 sq mm on single phase up to 5 kW,
#   6 sq mm on three phase from 5 kW, 10 sq mm from 10 kW; the inverter is Deye unless another is asked for.
# "why" is one or two short sentences for the list of parts; "lines" are the same reasons cut to fit a card.
# The words for Pre-GI wait for Bharat: he has not yet said its width or why a customer would pick it.
STRUCTURES = {
    'zam': dict(short='ZAM', long='ZAM coated steel', width='160 mm',
                why='Zinc, aluminium and magnesium coat: seals cut edges and resists rust several times longer than galvanised steel.',
                lines=['Zinc, aluminium and magnesium coat', 'Seals its own cut edges against rust', 'Outlasts galvanised steel several times']),
    'hdg': dict(short='HDG', long='Hot-dip galvanised steel', width='150 mm',
                why='Dipped whole in molten zinc after it is cut and welded, so every edge and joint carries a thick coat.',
                lines=['Dipped whole in molten zinc', 'Done after cutting and welding', 'So every edge and joint is coated']),
    'pregi': dict(short='Pre-GI', long='Pre-galvanised steel', width='',
                  why='Galvanised steel sheet, formed to shape.',
                  lines=['Galvanised steel sheet', 'Formed to shape']),
}
CABLE_BRANDS = 'Havells or Polycab'
# Why this make. Waaree is India's largest maker of solar panels (checked on the web, 26 Nov 2026).
PANEL_MAKER_WHY = {'Waaree': "India's largest panel maker"}
INVERTER_FIRST = 'Our first choice in inverters'
# The warranty years of a part are a default in the quote settings, and the quote form can change them for one
# quote; the PDF prints what the quote holds (Bharat, 26 Nov, requests R47 and R48). This is the stand-in a sample
# shows where no years are set yet.
WARRANTY_OPEN = 'from quote settings'
# The protection boxes: Havells or Waaree only (request R48).
DB_BRANDS = 'Havells or Waaree'
# Since 1 Dec 2026 (request R83) a quote names one make for its ACDB & DCDB, picked in the quote form: Havells or
# Waaree today; Settings holds the list (more makes can be added, such as Polycab) and which one is the default.
# The older boards above still print DB_BRANDS; the simple quote prints the quote's own make.
DB_MAKES = ['Havells', 'Waaree']
DB_DEFAULT = 'Havells'
# Earthing: the kind of rod and its length are picks in the quote settings and the quote form (request R48).
# Boghi is the process of doing the earthing, not a make; the rod that goes in it is GI or copper bonded
# (Bharat, 26 Nov, request R52).
EARTHING = {'copper': 'Copper bonded', 'gi': 'GI'}
EARTH_PROCESS = 'Boghi'


def rod_words(kind):
    # The rod inside a sentence: "copper bonded", but "GI" keeps its capitals.
    word = EARTHING[kind]
    return word if word.isupper() else word.lower()
EARTH_LENGTHS_M = (2, 3)

# The headlines and fixed lines of the PDF. In the app the CEO changes them in the quote settings (request R48);
# these are the defaults. Words in braces are filled from the quote.
WORDS = dict(
    system_label='What you get', system_title='Your {kw} kW solar system',
    system_lead='{panels} panels on your roof, one inverter, and every form filled by us.',
    savings_label='Your savings', savings_title='Your {bill} bill becomes about {after}',
    price_label='Price and payment', price_title='You pay {pay}.<br>The government sends you {subsidy}.',
    next_label='What happens next', next_title='You book. We do the rest.',
    next_lead='Six steps, from your yes to the subsidy in your bank account.',
    parts_label='Why ST Green', parts_title='Every part matters, not only the panels',
    strip_title='A system is only as strong as its weakest part',
    strip_sub='So an engineer picks each of ours, for 25 years on your roof.',
    compare_title='Comparing quotes?',
    compare_text='Ask each vendor what they fit for these {count} parts. The answers explain the price.',
    warranty_label='Warranty',
    # the last page of the short quote (request R49)
    pay_label='How you pay us', pay_total='{total} in three payments',
    book_title='Ready to book?', book_sub='Call or WhatsApp {name}.',
    papers_label='Keep ready', papers_line='Aadhaar · PAN · latest electricity bill · bank passbook or cancelled cheque',
    terms_label='Terms',
)


def cable_sqmm(kw, phase):
    if kw >= 10:
        return 10
    if phase == 'three phase' and kw >= 5:
        return 6
    return 4


def structure_size():
    # The size of the structure as the customer reads it: the width Bharat gave for the material, and the two legs
    # (the app's "Height, front and back legs").
    st = STRUCTURES[SYSTEM['structure_key']]
    legs = f'legs {SYSTEM["structure_legs"]}'
    return f'Width {st["width"]}, {legs}' if st['width'] else legs.capitalize()


QUOTE, CUSTOMER, EXEC, SYSTEM, PRICE = {}, {}, {}, {}, {}
# Whom the customer calls, picked in the quote form (request R78): anyone at ST Green with his own number, such as
# Shravan, Anjali or an executive, or the office number, which is Anjali's line (the number that ends in 01).
CONTACT = {}
OFFICE = dict(name='ST Green office', phone='97626 69501')

SAMPLES = {
    'ongrid': dict(
        QUOTE=dict(no='Q-0118', date='26 Nov 2026', valid='11 Dec 2026'),
        CUSTOMER=dict(name='Ramesh Chandra Saxena', area='Kamla Nagar', city='Agra', discom='Torrent Power', sanctioned_kw=3,
                      phase='single phase', bill=3200),
        EXEC=dict(name='Aryan', role='Sales executive', phone='97626 69501'),
        CONTACT=dict(kind='person', name='Aryan', role='sales executive', phone="[Aryan's number]"),
        SYSTEM=dict(kind='On-grid', kind_line='on-grid, with a net meter', panel_brand='Waaree', panel_watt=540, panel_count=6,
                    panel_cell='TOPCon', panel_product_years=12, panel_power_years=30, inverter_brand='Deye', inverter_kw=3,
                    inverter_kind='On-grid inverter', inverter_years=5, structure_key='zam', structure_legs='6 ft and 8 ft', earth_pits=3, earth_kind='copper', earth_m=2,
                    structure_mount='standard', battery=None),
        PRICE=dict(system=190000, discount=5000)),
    'hybrid': dict(
        QUOTE=dict(no='Q-0124', date='26 Nov 2026', valid='11 Dec 2026'),
        CUSTOMER=dict(name='Manoj Tiwari', area='Kamla Nagar', city='Agra', discom='Torrent Power', sanctioned_kw=5,
                      phase='single phase', bill=5100),
        EXEC=dict(name='Gaurav', role='Sales executive', phone='97600 18973'),
        CONTACT=dict(kind='office'),
        SYSTEM=dict(kind='Hybrid', kind_line='hybrid, with battery and net meter', panel_brand='Waaree', panel_watt=540, panel_count=10,
                    panel_cell='TOPCon', panel_product_years=12, panel_power_years=30, inverter_brand='Deye', inverter_kw=5,
                    inverter_kind='Hybrid inverter', inverter_years=5, structure_key='hdg', structure_legs='6 ft and 8 ft', earth_pits=3, earth_kind='copper', earth_m=2,
                    structure_mount='standard', battery=dict(brand='Luminous', kwh=5, kind='Lithium (LFP)')),
        PRICE=dict(system=460000, discount=10000)),
    # A commercial site (request R83): no subsidy, non-DCR panels, three phase, one make for the ACDB & DCDB, and the
    # cable lengths typed by hand (AC, then DC). A sample business; the figures follow the commercial quotes of 27 and
    # 30 Nov (requests R56 and R72a).
    'commercial': dict(
        QUOTE=dict(no='Q-0131', date='1 Dec 2026', valid='16 Dec 2026'),
        CUSTOMER=dict(name='Bansal Hardware Store', area='Sikandra', city='Agra', discom='Torrent Power', sanctioned_kw=10,
                      phase='three phase', bill=18000),
        EXEC=dict(name='Shravan', role='CEO', phone='97626 69501'),
        CONTACT=dict(kind='person', name='Shravan', role='ST Green', phone="[Shravan's number]"),
        SYSTEM=dict(kind='On-grid', kind_line='on-grid, with a net meter', segment='Commercial', panel_brand='Adani', panel_watt=630,
                    panel_count=16, panel_cell='TOPCon bifacial', dcr=False, panel_product_years=12, panel_power_years=25,
                    inverter_brand='Sungrow', inverter_kw=10, inverter_kind='On-grid inverter', inverter_years=8, inverter_warranty=8,
                    structure_key='zam', structure_legs='6 ft and 8 ft', earth_pits=3, earth_kind='gi', earth_m=3,
                    structure_mount='standard', battery=None, db_make='Waaree', cable_m=(25, 60)),
        PRICE=dict(system=392000, discount=0, subsidy=False)),
}


def contact():
    # Whom the customer calls from the quote (request R78): the person picked in the quote form, with his own number, or
    # the office number. In Arka a person's number is his phone in People.
    if CONTACT.get('kind') == 'person':
        return dict(person=True, name=CONTACT['name'], who=f'{CONTACT["name"]}, {CONTACT["role"]}', phone=CONTACT['phone'])
    return dict(person=False, name=OFFICE['name'], who=OFFICE['name'], phone=OFFICE['phone'])


def use(name):
    # Makes one of the samples the quote that the pages draw.
    for key, val in SAMPLES[name].items():
        d = globals()[key]
        d.clear()
        d.update(val)
    st = STRUCTURES[SYSTEM['structure_key']]
    SYSTEM.update(structure=st['short'], structure_long=st['long'], structure_width=st['width'])


use('ongrid')

# PM Surya Ghar: Rs 30,000 a kW for the first 2 kW, Rs 18,000 for the third, so Rs 78,000 at 3 kW and above.
# Uttar Pradesh adds Rs 15,000 a kW, up to Rs 30,000.
def subsidy(kw):
    whole = min(kw, 3)
    central = 30000 * min(whole, 2) + 18000 * max(0, whole - 2)
    state = min(15000 * kw, 30000)
    return int(round(central)), int(round(state))


# The home tariff of UP (UPERC, LMV-1, town, with a meter): unchanged for 2026-27.
SLABS = [(150, 5.5), (150, 6.0), (None, 6.5)]
FIXED_PER_KW = 110
DUTY = 0.05

# Units a kW makes in a day, month by month. A sample shape for Agra; Quote Maker's own pattern replaces it.
# It is scaled so that the year comes to 4.2 units a kW a day, the figure Quote Maker uses.
PATTERN = [3.45, 4.30, 5.00, 5.30, 5.20, 4.60, 3.70, 3.60, 4.20, 4.40, 3.80, 3.25]
DAYS = [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
UNITS_PER_KW_DAY = 4.2

PAY_PLAN = [('At booking', 35, 'Your token counts in this'), ('Before dispatch', 50, 'Then we send the material'),
            ('After installation', 15, 'When the system is fitted')]


def parts():
    # The parts of the system in the order the power travels.
    #   name, what, detail      the full quote's table: a bold line with its detail under it; "why" says why this
    #                           make or material is the better one
    #   part, fit, fit_detail   the short quote's table, written the same way (request R49): the part, then a bold
    #                           line with its detail under it. They are "name", "what" and "detail" unless a row says otherwise.
    #   warranty, real          the years the quote holds (empty: none set yet); "real" marks a maker's own warranty
    #   covered                 a part whose warranty the customer asks about (the others show none)
    s, c = SYSTEM, CUSTOMER
    st = STRUCTURES[s['structure_key']]
    sq = cable_sqmm(s['inverter_kw'], c['phase'])
    hybrid = s['battery'] is not None
    rod = rod_words(s['earth_kind'])
    rows = [
        dict(pic='panel', name='Solar panels', what=f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', detail=f'{s["panel_cell"]} cells, DCR',
             why=f'{PANEL_MAKER_WHY[s["panel_brand"]]}. {s["panel_cell"]} cells give more power in heat and weak light. DCR, so the subsidy applies.',
             warranty=[f'{s["panel_product_years"]} yr product', f'{s["panel_power_years"]} yr power'], real=True, covered=True),
        dict(pic='structure', name='Structure', what=st['long'], detail=structure_size(),
             why=st['why'], warranty=[], real=False, covered=True),
        dict(pic='cable', name='Cables', what=f'{sq} sq mm pure copper', detail=f'AC and DC, {CABLE_BRANDS}',
             why=f'Pure copper, not copper-coated wire: less loss and less heat. {CABLE_BRANDS} only.',
             warranty=[], real=False, covered=False),
        dict(pic='inverter', name='Inverter', what=f'{s["inverter_brand"]} {s["inverter_kw"]} kW', detail=f'{s["kind"]}, {c["phase"]}',
             why=(f'{INVERTER_FIRST}: one box runs the panels, the battery and the grid, and it works with most lithium batteries.' if hybrid
                  else f'{INVERTER_FIRST}: a {s["inverter_years"]} year warranty, and your units show live on your phone.'),
             warranty=[f'{s["inverter_years"]} yr'], real=True, covered=True),
    ]
    if hybrid:
        b = s['battery']
        rows.append(dict(pic='battery', name='Battery', what=f'{b["brand"]} {b["kwh"]} kWh', detail=b['kind'],
                         why='Lithium, not tubular: many more charge cycles, no water to top up, and a fraction of the space.',
                         warranty=[], real=False, covered=True))
    rows += [
        dict(pic='dbbox', name='Protection', part='ACDB and DCDB', what='ACDB and DCDB boxes', detail=DB_BRANDS,
             fit=DB_BRANDS, fit_detail='Breakers and surge guards',
             why=f'{DB_BRANDS} only. Two boxes, not one: the panel side and the house side each get their own.',
             warranty=[], real=False, covered=False),
        dict(pic='earth', name='Earthing', what=f'{s["earth_pits"]} {rod} pits', detail=f'{s["earth_m"]} m rods, lightning arrester',
             fit_detail=f'{s["earth_m"]} m rods, with a lightning arrester',
             why=(f'Three separate pits with {s["earth_m"]} m {rod} rods: one each for the panels, the inverter and the lightning arrester.'),
             warranty=[], real=False, covered=False),
    ]
    for r in rows:
        r.setdefault('part', r['name'])
        r.setdefault('fit', r['what'])
        r.setdefault('fit_detail', r['detail'])
    return rows


def warranties():
    # The warranties a customer asks about, shown on their own and not in the table (request R48): the panels, the
    # inverter and the structure, and the battery when there is one. (picture, part, years or None, the words under)
    s = SYSTEM
    st = STRUCTURES[s['structure_key']]
    out = [('panel', 'Solar panels', f'{s["panel_power_years"]} years', f'on power, {s["panel_product_years"]} on the product'),
           ('inverter', 'Inverter', f'{s["inverter_years"]} years', f'{s["inverter_brand"]}\'s own warranty'),
           ('structure', 'Structure', None, f'on the {st["short"]} structure')]
    if s['battery'] is not None:
        out.append(('battery', 'Battery', None, f'on the {s["battery"]["brand"]} battery'))
    return out


def bill_for(units, load_kw):
    left, energy = units, 0.0
    for size, rate in SLABS:
        take = left if size is None else min(left, size)
        energy += take * rate
        left -= take
        if left <= 0:
            break
    return (energy + FIXED_PER_KW * load_kw) * (1 + DUTY)


def units_for(bill, load_kw):
    lo, hi = 0.0, 5000.0
    for _ in range(60):
        mid = (lo + hi) / 2
        if bill_for(mid, load_kw) < bill:
            lo = mid
        else:
            hi = mid
    return lo


def monthly_units(kw):
    raw = [kw * y * d for y, d in zip(PATTERN, DAYS)]
    k = kw * UNITS_PER_KW_DAY * 365 / sum(raw)
    return [r * k for r in raw]


def inr(n, sign=False):
    n = int(round(n))
    s = str(abs(n))
    if len(s) > 3:
        head, tail = s[:-3], s[-3:]
        parts = []
        while len(head) > 2:
            parts.insert(0, head[-2:])
            head = head[:-2]
        if head:
            parts.insert(0, head)
        s = ','.join(parts) + ',' + tail
    return ('− ' if (n < 0 or sign) else '') + '₹' + s


def num(n):
    return inr(n)[1:]


def years_months(years):
    months = int(round(years * 12))
    y, m = divmod(months, 12)
    if y and m:
        return f'{y} yr {m} mo', f'{y} years {m} months'
    if y:
        return f'{y} yr', f'{y} years'
    return f'{m} mo', f'{m} months'


def work_out():
    s, c = SYSTEM, CUSTOMER
    kw = s['panel_count'] * s['panel_watt'] / 1000
    central, state = subsidy(kw) if PRICE.get('subsidy', True) else (0, 0)   # a commercial site gets no subsidy
    pay = PRICE['system'] - PRICE['discount']
    net = pay - central - state
    gen = monthly_units(kw)
    year_units = sum(gen)
    use = units_for(c['bill'], c['sanctioned_kw'])
    bought = max(0.0, use * 12 - year_units) / 12
    after = round(bill_for(bought, c['sanctioned_kw']) / 10) * 10
    save_month = c['bill'] - after
    save_year = save_month * 12
    payback = net / save_year
    steps, left = [], pay
    for i, (name, pct, note) in enumerate(PAY_PLAN):
        amount = left if i == len(PAY_PLAN) - 1 else round(pay * pct / 100)
        left -= amount
        steps.append((name, pct, amount, note))
    return dict(kw=kw, central=central, state=state, subsidy=central + state, pay=pay, net=net, gen=gen,
                year_units=year_units, day_units=year_units / 365, use=use, after=after, save_month=save_month,
                save_year=save_year, payback=payback, less=round((c['bill'] - after) * 100 / c['bill']), steps=steps)


if __name__ == '__main__':
    r = work_out()
    for k, v in r.items():
        print(k, [round(x) for x in v] if k == 'gen' else v)
    assert r['pay'] - r['subsidy'] == r['net']
    assert sum(a for _, _, a, _ in r['steps']) == r['pay']
    assert abs(r['year_units'] - r['kw'] * UNITS_PER_KW_DAY * 365) < 0.01
    assert abs(bill_for(r['use'], CUSTOMER['sanctioned_kw']) - CUSTOMER['bill']) < 0.01
    use('hybrid')
    h = work_out()
    assert h['pay'] - h['subsidy'] == h['net'] and sum(a for _, _, a, _ in h['steps']) == h['pay']
    assert [cable_sqmm(3, 'single phase'), cable_sqmm(5, 'single phase'), cable_sqmm(5, 'three phase'), cable_sqmm(8, 'three phase'),
            cable_sqmm(10, 'three phase')] == [4, 4, 6, 6, 10]
    assert [p['part'] for p in parts()] == ['Solar panels', 'Structure', 'Cables', 'Inverter', 'Battery', 'ACDB and DCDB', 'Earthing']
    assert len(warranties()) == 4 and SYSTEM['earth_m'] in EARTH_LENGTHS_M
    print('hybrid:', h['kw'], 'kW, pay', h['pay'], 'net', h['net'], 'saves', h['save_month'], 'payback', round(h['payback'], 2))
    print('sums agree')
