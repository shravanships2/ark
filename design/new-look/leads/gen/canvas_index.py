# Writes root/project/canvas.json: the boards already on the UI polish canvas (kept as they are)
# plus the Leads boards on their own page. Read the live index first; this file must match it.
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
BASE = os.environ.get('ARKA_OUT') or os.path.dirname(HERE)  # where root/, preview/ and shots/ are written

import build  # noqa: E402

SIZES = {b[0]: (b[1], b[2], b[3]) for b in build.BOARDS}
PAGE = 'leads'

index = {
    "v": 3, "attachments": {},
    "boards": {
        "Home.dc.html": {"h": 1000, "title": "Home, phone: proposed", "w": 390, "x": 1410, "y": 1200},
        "JobPage.dc.html": {"h": 1400, "title": "Job page, phone: proposed", "w": 390, "x": 940, "y": 1200},
        "JobPicture.dc.html": {"h": 620, "title": "The job's picture", "w": 1200, "x": 0, "y": 0},
        "JobsToday.dc.html": {"h": 844, "title": "Jobs, phone: today (Build 15)", "w": 390, "x": 0, "y": 1200},
        "JobsWindows.dc.html": {"expand": "fill", "h": 900, "title": "Jobs, Windows: proposed", "w": 1366, "x": 0, "y": 2760},
        "Look.dc.html": {"h": 780, "title": "The look: one set of rules", "w": 1200, "x": 1280, "y": 0},
        "Main.dc.html": {"h": 844, "title": "Jobs, phone: proposed", "w": 390, "x": 470, "y": 1200},
    },
    "createdOnFiles": {"at": "2026-11-14T10:20:00Z", "v": 1},
    "designSystems": [],
    "launch": {"view": "canvas", "page": PAGE},
    "notes": {
        "t1": {"kind": "title1", "maxW": 2480, "text": "The idea: a job picture that says something, and one set of rules", "w": 240, "x": 0, "y": -300},
        "t2": {"kind": "title1", "maxW": 1800, "text": "On the phone: today, then proposed", "w": 240, "x": 0, "y": 900},
        "t3": {"kind": "title1", "maxW": 2270, "text": "Leads on the phone, proposed", "x": 0, "y": -300, "page": PAGE},
        "t4": {"kind": "title1", "maxW": 4258, "text": "Leads on Windows, proposed", "x": 0, "y": 1910, "page": PAGE},
        "t5": {"kind": "title1", "maxW": 860, "text": "Outside Leads: My Day and More", "x": 0, "y": 3360, "page": PAGE},
    },
    "order": ["JobPicture.dc.html", "Look.dc.html", "JobsToday.dc.html", "Main.dc.html", "JobPage.dc.html", "Home.dc.html", "JobsWindows.dc.html"],
    "pages": [{"id": "look", "name": "The look and jobs"}, {"id": PAGE, "name": "Leads and the rest"}],
    "title": "Arka UI polish: jobs and the product look",
}


def add(name, x, y, fill=False):
    title, w, h = SIZES[name]
    entry = {"h": h, "title": title.replace(', proposed', ''), "w": w, "x": x, "y": y, "page": PAGE}
    if fill:
        entry["expand"] = "fill"
    index["boards"][name + '.dc.html'] = entry
    index["order"].append(name + '.dc.html')


for i, n in enumerate(['LeadsQueue', 'LeadPage', 'LeadDetails', 'CallOutcome', 'AddLead']):
    add(n, i * 470, 0)
for i, n in enumerate(['LeadsWindows', 'LeadsPipeline', 'LeadPageWindows']):
    add(n, i * 1446, 2210, True)
add('MyDay', 0, 3660)
add('More', 470, 3660)
add('Art', 940, 3660)
add('Art3D', 2220, 3660)
add('AppIcon', 940, 4340)
for i, n in enumerate(['HomeMorning', 'LeadsRated', 'LeadProgress', 'MeetingVerified', 'WonMoment']):
    add(n, i * 470, 5280)

out = os.path.join(BASE, 'root', 'project', 'canvas.json')
json.dump(index, open(out, 'w', encoding='utf-8'), indent=2, ensure_ascii=False)
print(len(index["boards"]), 'boards,', len(index["order"]), 'in order ->', out)
