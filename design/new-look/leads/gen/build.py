# Writes every board as a canvas file (root/project) and as a plain page for checking (preview).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
BASE = os.environ.get('ARKA_OUT') or os.path.dirname(HERE)  # where root/, preview/ and shots/ are written

from lib import dc_file, preview_file  # noqa: E402
import b_leads_phone as P  # noqa: E402

BOARDS = [
    # file, title, width, height, builder, takes a measure flag
    ('LeadsQueue', 'Leads on the phone, proposed', 390, 1090, P.leads_queue, True),
    ('LeadPage', 'Lead page on the phone, proposed', 390, 2030, P.lead_page, True),
    ('LeadDetails', 'Lead details on the phone, proposed', 390, 1740, P.lead_details, True),
    ('CallOutcome', 'After a call, on the phone, proposed', 390, 844, P.call_outcome, False),
    ('AddLead', 'Add a lead on the phone, proposed', 390, 730, P.add_lead, True),
]

try:
    import b_leads_win as W
    BOARDS += W.BOARDS
except ImportError:
    pass
try:
    import b_rest as R
    BOARDS += R.BOARDS
except ImportError:
    pass
try:
    import b_art as A
    BOARDS += A.BOARDS
except ImportError:
    pass
try:
    import b_art3d as A3
    BOARDS += A3.BOARDS
except ImportError:
    pass
try:
    import b_screens3d as S3
    BOARDS += S3.BOARDS
except ImportError:
    pass
try:
    import b_step1 as S1
    BOARDS += S1.BOARDS
except ImportError as e:
    print('b_step1 not loaded:', e)
try:
    import b_quotemaker as QM
    BOARDS += QM.BOARDS
except ImportError as e:
    print('b_quotemaker not loaded:', e)
try:
    import b_live as LV
    BOARDS += LV.BOARDS
except ImportError as e:
    print('b_live not loaded:', e)
try:
    import b_followup as FU
    BOARDS += FU.BOARDS
except ImportError as e:
    print('b_followup not loaded:', e)


def main():
    proj = os.path.join(BASE, 'root', 'project')
    prev = os.path.join(BASE, 'preview')
    os.makedirs(proj, exist_ok=True)
    os.makedirs(prev, exist_ok=True)
    for name, title, w, h, fn, can_measure in BOARDS:
        inner = fn()
        dc = dc_file(title, w, h, inner.replace('<div id="root" ', '<div ', 1))
        head = getattr(fn, 'head', '')   # a board that needs one more font says so
        if head:
            dc = dc.replace('</helmet>', head + '\n</helmet>', 1)
        open(os.path.join(proj, name + '.dc.html'), 'w', encoding='utf-8').write(dc)
        open(os.path.join(prev, name + '.html'), 'w', encoding='utf-8').write(preview_file(title, inner))
        if can_measure:
            open(os.path.join(prev, name + '_m.html'), 'w', encoding='utf-8').write(preview_file(title, fn(True)))
        print(f'{name:18s} {w}x{h}  {len(inner) / 1024:.1f} KB')


if __name__ == '__main__':
    main()

import lib as _lib
print('still plain lines:', sorted(_lib.LINE_ONLY))
