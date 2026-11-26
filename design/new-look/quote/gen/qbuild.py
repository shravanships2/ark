# Builds the quote PDF design three ways from the same pages:
#   python3 qbuild.py preview   plain pages and pictures of them, for checking (needs Chrome and the Poppins files)
#   python3 qbuild.py pdf       the sample PDFs, as a customer would get them: the full one, and the short one for on-grid and for hybrid
#   python3 qbuild.py boards    the canvas boards (.dc.html); QUOTE_LOGO and QUOTE_WA give the two upload links
#   python3 qbuild.py sheet     one picture of the new pictures on their own (the parts and the sales executive)
# QUOTE_OUT says where preview/, shots/ and root/ are written (default: a folder beside this one).
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(HERE))))
BASE = os.environ.get('QUOTE_OUT') or os.path.join(os.path.dirname(HERE), 'out')
FONTS = os.environ.get('QUOTE_FONTS') or '/tmp/qfonts/node_modules/@fontsource/poppins/files'

import qpages as P  # noqa: E402

LATIN = ('U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0304,U+0308,U+0329,U+2000-206F,U+20AC,U+2122,'
         'U+2191,U+2193,U+2212,U+2215,U+FEFF,U+FFFD')
LATIN_EXT = ('U+0100-02BA,U+02BD-02C5,U+02C7-02CC,U+02CE-02D7,U+02DD-02FF,U+1D00-1DBF,U+1E00-1E9F,U+1EF2-1EFF,U+2020,'
             'U+20A0-20AB,U+20AD-20C0,U+2113,U+2C60-2C7F,U+A720-A7FF')


def font_css():
    out = []
    for w in (400, 500, 600, 700):
        for name, rng in (('latin-ext', LATIN_EXT), ('latin', LATIN)):
            out.append(f"@font-face{{font-family:Poppins;font-style:normal;font-weight:{w};"
                       f"src:url('file://{FONTS}/poppins-{name}-{w}-normal.woff2') format('woff2');unicode-range:{rng}}}")
    return '\n'.join(out)


def local_assets():
    P.A['logo'] = 'file://' + os.path.join(REPO, 'design', 'stg-logo-600.png')
    P.A['wa'] = 'file://' + os.path.join(REPO, 'app', 'assets', 'brand', 'whatsapp.png')


def plain(title, inner, extra=''):
    return ('<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>' + title + '</title>\n<style>\n' + font_css()
            + '\nhtml,body{margin:0;background:#fff}\n' + extra + '\n</style>\n</head>\n<body>\n' + inner + '\n</body>\n</html>\n')


CHECK_JS = '''() => {
  const out = [];
  const root = document.getElementById('root');
  const rr = root.getBoundingClientRect();
  const foot = root.lastElementChild.getBoundingClientRect();
  if (foot.bottom > rr.bottom + 0.5) out.push('the page is too full by ' + Math.round(foot.bottom - rr.bottom) + ' px');
  if (HAS_FOOT) out.push('room left above the footer: ' + Math.round(foot.top - root.children[root.children.length - 2].getBoundingClientRect().bottom) + ' px');
  for (const el of root.querySelectorAll('a, h1, span, div')) {
    if (el.children.length) continue;
    const t = el.textContent.trim();
    if (!t) continue;
    const r = el.getBoundingClientRect();
    if (r.width > 0 && (r.right > rr.right - 23 || r.left < rr.left + 23)) out.push('near the edge: ' + t.slice(0, 50));
    if (el.scrollWidth > el.clientWidth + 1 && getComputedStyle(el).whiteSpace === 'nowrap') out.push('too wide: ' + t.slice(0, 50));
  }
  return [...new Set(out)];
}'''


def preview():
    from playwright.sync_api import sync_playwright
    local_assets()
    prev, shots = os.path.join(BASE, 'preview'), os.path.join(BASE, 'shots')
    os.makedirs(prev, exist_ok=True)
    os.makedirs(shots, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        for name, title, fn, w, h, has_foot, sample in P.EVERY:
            if ONLY and name not in ONLY:
                continue
            P.D.use(sample)
            path = os.path.join(prev, name + '.html')
            open(path, 'w', encoding='utf-8').write(plain(title, fn()))
            pg = b.new_page(viewport={'width': w, 'height': h}, device_scale_factor=2)
            pg.goto('file://' + path)
            pg.wait_for_timeout(400)
            fonts = pg.evaluate("() => [400, 500, 600, 700].map(w => document.fonts.check(w + ' 14px Poppins')).join(' ')")
            pg.screenshot(path=os.path.join(shots, name + '.png'))
            print(f'{name}  fonts {fonts}')
            for line in pg.evaluate(CHECK_JS.replace('HAS_FOOT', 'true' if has_foot else 'false')):
                print('    ' + line)
            pg.close()
        b.close()


def pdf():
    from playwright.sync_api import sync_playwright
    local_assets()
    os.makedirs(BASE, exist_ok=True)
    q = P.D.QUOTE
    extra = '@page{size:210mm 297mm;margin:0}\n*{-webkit-print-color-adjust:exact;print-color-adjust:exact}'
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        for file, word, pages in (('ST-Green-quote-sample', 'sample', P.PAGES), ('ST-Green-quote-short-ongrid-sample', 'short sample', P.SHORT),
                                  ('ST-Green-quote-short-hybrid-sample', 'short hybrid sample', P.SHORT_H)):
            boxes = []
            for i, (name, title, fn, w, h, has_foot, sample) in enumerate(pages):
                P.D.use(sample)
                q = P.D.QUOTE
                inner = fn().replace('<div id="root" ', '<div ', 1)
                if i:
                    inner = inner.replace(P.ALL_DEFS, '', 1)
                last = '' if i == len(pages) - 1 else 'break-after: page; '
                boxes.append(f'<div style="width: 210mm; height: 297mm; overflow: hidden; {last}">{inner}</div>')
            src = os.path.join(BASE, file + '.html')
            open(src, 'w', encoding='utf-8').write(plain(f'ST Green Energy quotation {q["no"]} ({word})', '\n'.join(boxes), extra))
            out = os.path.join(BASE, file + '.pdf')
            pg = b.new_page()
            pg.goto('file://' + src)
            pg.wait_for_timeout(500)
            pg.pdf(path=out, width='210mm', height='297mm', print_background=True, prefer_css_page_size=True)
            pg.close()
            print('wrote', out, os.path.getsize(out) // 1024, 'KB')
        b.close()


HELMET = ('<helmet>\n<link href="https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700&amp;display=swap" rel="stylesheet">\n'
          '<style>\nbody{margin:0}\na{color:#2E7D32}a:hover{color:#1B5E20}\n</style>\n</helmet>')


def dc_file(title, w, h, inner):
    return ('<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>' + title + '</title>\n'
            '<script src="./support.js"></script>\n</head>\n<body>\n<x-dc>\n' + HELMET + '\n' + inner + '\n</x-dc>\n'
            '<script type="text/x-dc" data-dc-script data-props=\'{"$preview":{"width":' + str(w) + ',"height":' + str(h) + '}}\'>\n'
            'class Component extends DCLogic {\nrenderVals() {\nreturn {};\n}\n}\n</script>\n</body>\n</html>\n')


def boards():
    logo, wa = os.environ.get('QUOTE_LOGO'), os.environ.get('QUOTE_WA')
    if not (logo and wa):
        sys.exit('set QUOTE_LOGO and QUOTE_WA to the upload links of the logo and the WhatsApp icon')
    P.A['logo'], P.A['wa'] = logo, wa
    proj = os.path.join(BASE, 'root', 'project')
    os.makedirs(proj, exist_ok=True)
    for name, title, fn, w, h, has_foot, sample in P.EVERY:
        P.D.use(sample)
        inner = fn().replace('<div id="root" ', '<div ', 1)
        open(os.path.join(proj, name + '.dc.html'), 'w', encoding='utf-8').write(dc_file(title, w, h, inner))
        print(f'{name}.dc.html  {len(inner) / 1024:.1f} KB')


def sheet():
    from playwright.sync_api import sync_playwright
    names = (('panel', 'Solar panel'), ('structure', 'Mounting structure'), ('cable', 'Cable'), ('inverter', 'Inverter'),
             ('battery', 'Battery'), ('dbbox', 'Protection box'), ('earth', 'Earthing and lightning rod'), ('executive', 'Sales executive'))
    cells = ''.join(f'<div style="width: 300px; text-align: center; padding: 14px 0 18px">{P.pic(n, 200)}'
                    f'<div style="font-size: 17px; font-weight: 600; margin-top: 4px">{t}</div></div>' for n, t in names)
    inner = (f'<div id="root" style="width: 1260px; font-family: {P.FONT}; color: {P.INK}; background: #fff">{P.ALL_DEFS}'
             f'<div style="padding: 34px 30px 8px; font-size: 26px; font-weight: 600">The eight new pictures, in the Sunlit style</div>'
             f'<div style="display: flex; flex-wrap: wrap; justify-content: center; padding: 0 30px 24px">{cells}</div></div>')
    os.makedirs(BASE, exist_ok=True)
    src = os.path.join(BASE, 'New-part-pictures.html')
    open(src, 'w', encoding='utf-8').write(plain('The new part pictures', inner))
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        pg = b.new_page(viewport={'width': 1260, 'height': 700}, device_scale_factor=1.5)
        pg.goto('file://' + src)
        pg.wait_for_timeout(400)
        pg.locator('#root').screenshot(path=os.path.join(BASE, 'New-part-pictures.png'))
        b.close()
    os.remove(src)
    print('wrote', os.path.join(BASE, 'New-part-pictures.png'))


ONLY = set(sys.argv[2:])   # preview only these pages, by name

if __name__ == '__main__':
    what = sys.argv[1] if len(sys.argv) > 1 else 'preview'
    {'preview': preview, 'pdf': pdf, 'boards': boards, 'sheet': sheet}[what]()
