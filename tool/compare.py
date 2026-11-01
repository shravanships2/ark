#!/usr/bin/env python3
"""Side by side: the design board on the left, the app's screenshot on the right, scaled to the same
width, so one picture shows the difference. Usage: python3 tool/compare.py design/boards/Main.png
ci/shots/home_phone.png out.png"""
import sys
from PIL import Image, ImageDraw

board, shot, out = sys.argv[1:4]
a, b = Image.open(board).convert('RGB'), Image.open(shot).convert('RGB')
w = 390 if a.width <= 400 else 1366
a = a.resize((w, round(a.height * w / a.width)))
b = b.resize((w, round(b.height * w / b.width)))
h = max(a.height, b.height) + 28
img = Image.new('RGB', (w * 2 + 24, h), '#D0D0D6')
d = ImageDraw.Draw(img)
d.text((8, 6), 'design', fill='#1C1C1E')
d.text((w + 32, 6), 'app', fill='#1C1C1E')
img.paste(a, (0, 28))
img.paste(b, (w + 24, 28))
img.save(out)
print(out, img.size)
