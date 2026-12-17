"""clean.py <in.png> <out.png> [maxSide] — after lift.swift: removes the light fringe a pale background leaves on a
cut-out. The half-transparent edge takes its colour from the nearest solid pixels inside, and the matte is pulled in
by about a pixel, so the figure sits cleanly on a dark card too."""
import sys
import numpy as np
from PIL import Image, ImageFilter

src, dst = sys.argv[1:3]
side = int(sys.argv[3]) if len(sys.argv) > 3 else 900
im = Image.open(src).convert('RGBA')
a = np.asarray(im).astype(np.float32)
al = a[..., 3] / 255
inner = np.asarray(Image.fromarray((al * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(5))).astype(np.float32) / 255
solid = (inner > .98).astype(np.float32)
rgb, w = a[..., :3] * solid[..., None], solid.copy()
out, done = a[..., :3].copy(), solid > 0
for r in (2, 4, 8, 14):  # grow the solid colour outwards, nearest ring first
    k = np.exp(-np.arange(-3 * r, 3 * r + 1) ** 2 / (2.0 * r * r)); k = (k / k.sum()).astype(np.float32)
    def blur(x):
        for ax in (0, 1): x = np.apply_along_axis(np.convolve, ax, x, k, 'same')
        return x
    bw = blur(w)
    col = np.stack([blur(rgb[..., i]) for i in range(3)], -1) / np.maximum(bw, 1e-4)[..., None]
    take = ~done & (bw > .02)
    out[take] = col[take]; done |= take
mix = np.clip((1 - inner) * 1.6, 0, 1)[..., None] * (al < .995)[..., None]   # only the rim, keep the drawn inside
res = a[..., :3] * (1 - mix) + out * mix
al2 = np.clip((al - .42) / .5, 0, 1)
o = Image.fromarray(np.dstack([res, al2 * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
o = o.crop(o.getchannel('A').getbbox())
o.thumbnail((side, side), Image.LANCZOS)
o.save(dst, optimize=True); print(dst.split('/')[-1], o.size)
