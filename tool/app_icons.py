#!/usr/bin/env python3
"""Makes Arka's app icons from the approved artwork (design/new-look/art3d, request R32) into app/platform/,
which tool/platforms.sh copies into the Android and Windows folders on the build machine.

- Android: the launcher icon (mipmap ic_launcher, the full icon on white, for older launchers), the adaptive
  icon (a white background and the roof as its foreground, inside the 66 dp safe circle of 108 dp), and the
  notification mark (drawable ic_stat_arka: white on clear, as the status bar wants it; Android reads only
  its alpha).
- Windows: windows/runner/resources/app_icon.ico, 16 to 256 px.

Needs rsvg-convert and Pillow. Run from the repository root: python3 tool/app_icons.py
"""
import io
import os
import subprocess

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, 'design', 'new-look', 'art3d')
OUT = os.path.join(ROOT, 'app', 'platform')

DENSITIES = {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}


def render(svg, w, h):
    png = subprocess.run(['rsvg-convert', '-w', str(w), '-h', str(h), os.path.join(ART, svg)], check=True, capture_output=True).stdout
    return Image.open(io.BytesIO(png)).convert('RGBA')


def save(img, *parts):
    path = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    return path


def notification_mark(size):
    """The mark's white parts as a white shape on clear; its black lines stay clear (gaps)."""
    pad = round(size * 0.08)
    inner = size - 2 * pad
    src = render('notification.svg', inner * 4, round(inner * 4 * 360 / 520))
    alpha = Image.new('L', src.size, 0)
    px, ap = src.load(), alpha.load()
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = px[x, y]
            ap[x, y] = round(a * ((r + g + b) / 765))
    mark = Image.new('RGBA', src.size, (255, 255, 255, 0))
    mark.putalpha(alpha)
    mark = mark.resize((inner, round(inner * 360 / 520)), Image.LANCZOS)
    out = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    out.alpha_composite(mark, (pad, (size - mark.height) // 2))
    return out


def main():
    made = []
    for name, k in DENSITIES.items():
        made.append(save(render('app-icon.svg', round(48 * k), round(48 * k)), 'android', 'res', f'mipmap-{name}', 'ic_launcher.png'))
        made.append(save(render('app-icon-foreground.svg', round(108 * k), round(108 * k)), 'android', 'res', f'mipmap-{name}', 'ic_launcher_foreground.png'))
        made.append(save(notification_mark(round(24 * k)), 'android', 'res', f'drawable-{name}', 'ic_stat_arka.png'))
    adaptive = os.path.join(OUT, 'android', 'res', 'mipmap-anydpi-v26', 'ic_launcher.xml')
    os.makedirs(os.path.dirname(adaptive), exist_ok=True)
    with open(adaptive, 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@color/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
                '</adaptive-icon>\n')
    colors = os.path.join(OUT, 'android', 'res', 'values', 'ic_launcher_background.xml')
    os.makedirs(os.path.dirname(colors), exist_ok=True)
    with open(colors, 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#FFFFFF</color>\n</resources>\n')
    # release builds shrink resources; the mark is named only from Dart (flutter_local_notifications), so keep it
    keep = os.path.join(OUT, 'android', 'res', 'raw', 'keep.xml')
    os.makedirs(os.path.dirname(keep), exist_ok=True)
    with open(keep, 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<resources xmlns:tools="http://schemas.android.com/tools" tools:keep="@drawable/ic_stat_arka"/>\n')
    ico = os.path.join(OUT, 'windows', 'runner', 'resources', 'app_icon.ico')
    os.makedirs(os.path.dirname(ico), exist_ok=True)
    render('app-icon.svg', 256, 256).save(ico, sizes=[(s, s) for s in (16, 20, 24, 32, 40, 48, 64, 96, 128, 256)])
    print('\n'.join(os.path.relpath(p, ROOT) for p in made + [adaptive, colors, keep, ico]))


if __name__ == '__main__':
    main()
