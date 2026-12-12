#!/usr/bin/env python3
"""Pastes screenshots side by side for a quick look: tools/lab-row.py <out.jpg> <width per shot> <shot.jpg>…"""
import sys
from PIL import Image

out, w, paths = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = []
for p in paths:
    im = Image.open(p).convert("RGB")
    ims.append(im.resize((w, round(im.height * w / im.width)), Image.LANCZOS))
h = max(i.height for i in ims)
sheet = Image.new("RGB", (len(ims) * (w + 8) - 8, h), (120, 120, 120))
for n, im in enumerate(ims):
    sheet.paste(im, (n * (w + 8), 0))
sheet.save(out, quality=82)
print(out, sheet.size)
