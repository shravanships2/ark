# Renders the preview pages to pictures and reports each board's natural height and any text that is cut off.
import os
import sys

from playwright.sync_api import sync_playwright

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
BASE = os.environ.get('ARKA_OUT') or os.path.dirname(HERE)  # where root/, preview/ and shots/ are written
import build  # noqa: E402

OVERFLOW_JS = '''() => {
  const out = [];
  for (const el of document.querySelectorAll('#root *')) {
    if (el.closest('[data-clip]')) continue;   // a PDF page drawn small is clipped on purpose
    const cs = getComputedStyle(el);
    if (cs.textOverflow === 'ellipsis' && el.scrollWidth > el.clientWidth + 1) {
      out.push('cut: ' + el.textContent.trim().slice(0, 60));
    }
  }
  const root = document.getElementById('root');
  const rr = root.getBoundingClientRect();
  for (const el of root.querySelectorAll('button, a, h1, h2, p, span, li')) {
    if (el.closest('[data-clip]')) continue;
    const r = el.getBoundingClientRect();
    if (r.width > 0 && (r.right > rr.right + 1 || r.left < rr.left - 1)) {
      const t = el.textContent.trim().slice(0, 40);
      if (t) out.push('outside: ' + t);
    }
  }
  return [...new Set(out)];
}'''


def main(only=None):
    shots = os.path.join(BASE, 'shots')
    os.makedirs(shots, exist_ok=True)
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        for name, title, w, h, fn, can_measure in build.BOARDS:
            if only and name not in only:
                continue
            pg = b.new_page(viewport={'width': w, 'height': h}, device_scale_factor=2)
            if can_measure:
                pg.goto('file://' + os.path.join(BASE, 'preview', name + '_m.html'))
                pg.wait_for_timeout(150)
                nat = pg.evaluate("() => Math.ceil(document.getElementById('root').getBoundingClientRect().height)")
            else:
                nat = None
            pg.goto('file://' + os.path.join(BASE, 'preview', name + '.html'))
            pg.wait_for_timeout(150)
            issues = pg.evaluate(OVERFLOW_JS)
            fonts = pg.evaluate("() => getComputedStyle(document.getElementById('root')).fontFamily + ' / ' + document.fonts.check('14px Inter')")
            real_h = pg.evaluate("() => Math.ceil(document.getElementById('root').getBoundingClientRect().height)")
            pg.set_viewport_size({'width': w, 'height': real_h})
            pg.screenshot(path=os.path.join(shots, name + '.png'), full_page=False)
            print(f'{name:18s} set {h}  natural {nat}  drawn {real_h}  font {fonts}')
            for i in issues:
                print('    ' + i)
            pg.close()
        b.close()


if __name__ == '__main__':
    main(sys.argv[1:] or None)
