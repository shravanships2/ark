#!/usr/bin/env python3
"""Makes Arka's app icons from the approved artwork (design/new-look/art3d, request R32) into app/platform/,
which tool/platforms.sh copies into the Android and Windows folders on the build machine.

- Android: the launcher icon (mipmap ic_launcher, the whole icon on its rounded tile, for older launchers), the
  adaptive icon (the green tile as its background, the white letter A as its foreground inside the 66 dp safe
  circle of 108 dp, and a one colour layer for Android's themed icons; note 92, 29 Nov 2026), and the
  notification mark (drawable ic_stat_arka: the A, white on clear, as the status bar wants it; Android reads
  only its alpha).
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
    """The letter A, white on clear, with a little room around it."""
    pad = round(size * 0.08)
    inner = size - 2 * pad
    out = Image.new('RGBA', (size, size), (255, 255, 255, 0))
    out.alpha_composite(render('notification.svg', inner, inner), (pad, pad))
    return out


def main():
    made = []
    for name, k in DENSITIES.items():
        made.append(save(render('app-icon.svg', round(48 * k), round(48 * k)), 'android', 'res', f'mipmap-{name}', 'ic_launcher.png'))
        for layer in ('foreground', 'background', 'monochrome'):
            made.append(save(render(f'app-icon-{layer}.svg', round(108 * k), round(108 * k)), 'android', 'res', f'mipmap-{name}', f'ic_launcher_{layer}.png'))
        made.append(save(notification_mark(round(24 * k)), 'android', 'res', f'drawable-{name}', 'ic_stat_arka.png'))
    adaptive = os.path.join(OUT, 'android', 'res', 'mipmap-anydpi-v26', 'ic_launcher.xml')
    os.makedirs(os.path.dirname(adaptive), exist_ok=True)
    with open(adaptive, 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n'
                '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
                '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
                '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
                '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
                '</adaptive-icon>\n')
    colors = os.path.join(OUT, 'android', 'res', 'values', 'ic_launcher_background.xml')
    os.makedirs(os.path.dirname(colors), exist_ok=True)
    with open(colors, 'w') as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#2E7D32</color>\n</resources>\n')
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
