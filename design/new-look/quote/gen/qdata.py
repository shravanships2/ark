# The sample quote behind the PDF design, and the sums a quote needs.
# Every figure on the pages is worked out here from one set of inputs, so the pages always agree.
# The names and figures are samples from the demo story. The real ones come from the lead and from
# Quote Maker's settings (the catalogue, the tariff, the generation pattern, the payment terms).

COMPANY = dict(
    name='ST Green Energy', tagline='Solar Done Right', address='HIG/B-175, Shastripuram, Agra',
    phones=['97626 69501', '97600 18973'], families='100+',
)

CUSTOMER = dict(name='Ramesh Chandra Saxena', area='Kamla Nagar', city='Agra', discom='Torrent Power',
                sanctioned_kw=3, phase='single phase', bill=3200)

QUOTE = dict(no='Q-0118', date='26 Nov 2026', valid='11 Dec 2026')

EXEC = dict(name='Aryan', role='Sales executive', phone='97626 69501')

SYSTEM = dict(
    kind='On-grid', panel_brand='Waaree', panel_watt=540, panel_count=6, panel_cell='TOPCon',
    panel_build='glass on both sides (bifacial)', panel_dcr=True, panel_product_years=12, panel_power_years=30,
    inverter_brand='Growatt', inverter_kw=3, inverter_kind='On-grid string inverter', inverter_years=5,
    structure='ZAM', structure_long='ZAM coated steel', structure_size='6 × 8 ft', structure_mount='standard',
)

PRICE = dict(system=190000, discount=5000)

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

PAY_PLAN = [('At booking', 35, 'Your token counts in this'), ('Before dispatch', 50, 'Then the material comes to your home'),
            ('After installation', 15, 'When the system is fitted')]


def parts():
    # The six parts of the system, in the order the power travels: what we fit, and why it matters.
    # "real" says the warranty is the maker's own; the others are filled from Settings.
    s, c = SYSTEM, CUSTOMER
    return [
        dict(pic='panel', name='Solar panels', what=f'{s["panel_count"]} × {s["panel_brand"]} {s["panel_watt"]} W', detail=f'{s["panel_cell"]} cells, DCR',
             why='More units from the same roof, and it passes for the subsidy',
             warranty=[f'{s["panel_product_years"]} yr product', f'{s["panel_power_years"]} yr power'], real=True),
        dict(pic='structure', name='Structure', what=s['structure_long'], detail=f'{s["structure_mount"].capitalize()} height, {s["structure_size"]}',
             why='A coat of zinc, aluminium and magnesium. It resists rust several times better than plain galvanised steel',
             warranty=['from Settings'], real=False),
        dict(pic='cable', name='Cables', what='Solar DC cable, copper', detail='AC cable in conduit',
             why='Made for sun, heat and rain. Ordinary house wire cracks on a roof',
             warranty=['from Settings'], real=False),
        dict(pic='inverter', name='Inverter', what=f'{s["inverter_brand"]} {s["inverter_kw"]} kW', detail=f'On-grid, {c["phase"]}',
             why='The part that works hardest: a proven make, sized to your connection',
             warranty=[f'{s["inverter_years"]} yr'], real=True),
        dict(pic='dbbox', name='Protection', what='ACDB and DCDB boxes', detail='Breakers and surge protection',
             why='Switches the power off in a fault, on the panel side and on the house side',
             warranty=['from Settings'], real=False),
        dict(pic='earth', name='Earthing', what='3 earthing pits', detail='And a lightning arrester',
             why='Takes a fault or a lightning strike safely into the ground',
             warranty=['from Settings'], real=False),
    ]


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
    central, state = subsidy(kw)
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
    print('sums agree')
