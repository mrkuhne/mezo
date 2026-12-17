#!/usr/bin/env python3
"""Draws the Atlas · Zúzmara light figure (mezo-r36n9.439): our own outline, no face, no hair, no anatomy chart.

Output: template PNGs (white, the picture is in the alpha) in BoopDesign/Resources/Figure.xcassets:
  body   the filled silhouette
  rim    the light on the edges, with a whisper of relief (collarbones, chest, belly, thighs)
  calm   contour lines of the inflated body · wave  the same lines, disturbed
The outline is in head units (the figure is 8 heads tall, x from the middle line); `ZMFigure.swift` uses the same units
for its anchors. Run from the repo root: python3 scripts/gen-zm-figure.py [preview.png]   (numpy + Pillow)
"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw

OUT = 'ios/BoopKit/Sources/BoopDesign/Resources/Figure.xcassets'
U = 240                        # px per head unit
X0, Y0, W_, H_ = -2.0, -0.2, 4.0, 8.4     # the canvas in head units (ZMFigure.canvas)
SS = 3
K = U / 190                    # the soft radii below were set at 190 px per unit

# the right half, from the crown down the outside, round the hand, up to the armpit, down the leg, up to the crotch
HALF = [(0, 0), (.14, .014), (.295, .115), (.385, .30), (.392, .48), (.365, .65), (.30, .82), (.232, .93), (.218, 1.05),
        (.228, 1.17), (.31, 1.28), (.52, 1.365), (.76, 1.43), (.97, 1.53), (1.095, 1.70), (1.15, 1.95), (1.185, 2.25),
        (1.215, 2.56), (1.265, 2.86), (1.345, 3.12), (1.415, 3.42), (1.465, 3.74), (1.505, 3.98), (1.575, 4.14), (1.635, 4.34),
        (1.645, 4.56), (1.605, 4.76), (1.53, 4.865), (1.445, 4.80), (1.40, 4.60), (1.365, 4.44), (1.305, 4.40), (1.285, 4.25),
        (1.315, 4.08), (1.315, 3.92), (1.215, 3.62), (1.10, 3.28), (1.015, 2.98), (.955, 2.66), (.91, 2.36), (.865, 2.10),
        (.828, 2.20), (.80, 2.46), (.745, 2.80), (.695, 3.06), (.680, 3.28), (.705, 3.52), (.765, 3.78), (.815, 4.06),
        (.828, 4.38), (.795, 4.80), (.720, 5.24), (.635, 5.62), (.585, 5.90), (.590, 6.14), (.612, 6.40), (.590, 6.72),
        (.515, 7.08), (.435, 7.40), (.415, 7.60), (.470, 7.76), (.560, 7.90), (.500, 7.99), (.330, 8.0), (.235, 7.90),
        (.225, 7.68), (.235, 7.44), (.215, 7.08), (.185, 6.70), (.195, 6.36), (.235, 6.06), (.225, 5.82), (.185, 5.46),
        (.125, 4.98), (.070, 4.56), (.030, 4.28), (0, 4.20)]
# soft cushions of relief: (x, y, rx, ry, angle°, weight); mirrored
RELIEF = [(.40, 1.93, .36, .25, -8, 1.0), (.96, 1.82, .20, .30, 8, .9), (.17, 2.62, .15, .20, 0, .45), (.17, 2.98, .15, .18, 0, .45),
          (.18, 3.36, .16, .24, 0, .40), (.56, 2.74, .12, .42, 8, .4), (.44, 4.92, .26, .66, 5, .9), (.42, 6.50, .17, .46, 3, .8),
          (1.07, 2.42, .11, .34, -4, .6), (1.26, 3.36, .11, .36, -14, .6), (.40, 5.86, .13, .15, 0, .5)]


def spline(pts, n=14):
    p = np.array(pts, float); out = []
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        # centripetal Catmull–Rom: no loops at the tight places
        t0 = 0; t1 = t0 + max(np.linalg.norm(b - a), 1e-6) ** .5; t2 = t1 + max(np.linalg.norm(c - b), 1e-6) ** .5; t3 = t2 + max(np.linalg.norm(d - c), 1e-6) ** .5
        for t in np.linspace(t1, t2, n, endpoint=False):
            A1 = (t1-t)/(t1-t0)*a + (t-t0)/(t1-t0)*b; A2 = (t2-t)/(t2-t1)*b + (t-t1)/(t2-t1)*c; A3 = (t3-t)/(t3-t2)*c + (t-t2)/(t3-t2)*d
            B1 = (t2-t)/(t2-t0)*A1 + (t-t0)/(t2-t0)*A2; B2 = (t3-t)/(t3-t1)*A2 + (t-t1)/(t3-t1)*A3
            out.append((t2-t)/(t2-t1)*B1 + (t-t1)/(t2-t1)*B2)
    return np.array(out)


def blur(a, r):
    k = np.exp(-0.5 * (np.arange(-int(3 * r) - 1, int(3 * r) + 2) / r) ** 2); k /= k.sum(); m = len(k) // 2
    for ax in (0, 1):
        pad = [(m, m) if i == ax else (0, 0) for i in (0, 1)]
        q = np.pad(a, pad); n = q.shape[ax] + len(k) - 1
        f = np.fft.irfft(np.fft.rfft(q, n, axis=ax) * np.fft.rfft(k, n).reshape((-1, 1) if ax == 0 else (1, -1)), n, axis=ax)
        a = f[2*m:2*m + a.shape[0]] if ax == 0 else f[:, 2*m:2*m + a.shape[1]]
    return a


def resize(a, size, how=Image.BILINEAR): return np.asarray(Image.fromarray(a.astype(np.float32)).resize(size, how), float)


def inflate(mask, levels=6):
    """∇²h = −1 inside the mask, 0 outside, coarse to fine: the body as a soft balloon."""
    h = None
    for l in reversed(range(levels)):
        k = 2 ** l; size = (mask.shape[1] // k, mask.shape[0] // k)
        m = resize(mask, size, Image.BOX) > 0.5
        h = np.zeros(m.shape) if h is None else resize(h, size)
        for _ in range(600 if l > 1 else 160):
            p = np.pad(h, 1)
            h = np.where(m, (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + k * k) / 4, 0)
    return np.sqrt(np.maximum(h, 0))


def bake():
    w, h_ = int(W_ * U), int(H_ * U)
    outline = spline(HALF + [(-x, y) for x, y in reversed(HALF[1:-1])])
    im = Image.new('L', (w * SS, h_ * SS))
    ImageDraw.Draw(im).polygon([((x - X0) * U * SS, (y - Y0) * U * SS) for x, y in outline], fill=255)
    body = np.asarray(im.resize((w, h_), Image.LANCZOS), float) / 255
    h = inflate((body > .5).astype(float)); h /= h.max()
    yy, xx = np.mgrid[0:h_, 0:w]; X, Y = xx / U + X0, yy / U + Y0
    relief = np.zeros_like(h)
    for cx, cy, rx, ry, ang, k in RELIEF:
        for s in (1, -1):
            c, sn = np.cos(np.radians(ang * s)), np.sin(np.radians(ang * s)); dx, dy = X - cx * s, Y - cy
            q = ((dx * c + dy * sn) / rx) ** 2 + ((-dx * sn + dy * c) / ry) ** 2
            relief += k * np.sqrt(np.maximum(1 - q, 0)) * min(rx, ry)
    relief = blur(relief, 5 * K)
    g = blur(h, 2.5 * K) * U * .62 + relief * U * .16
    gy, gx = np.gradient(g); nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    edge = np.clip((1 - nz) * 1.25, 0, 1) ** 1.2
    top = np.clip(-(gx * -.35 + gy * -.75) * nz * -1, 0, 1)            # a little more light from above
    rim = np.clip(blur(edge, 1.2) + .10 * blur(top, 2), 0, 1) * body

    def lines(f, n):
        f = f * n; fy, fx = np.gradient(f); grad = np.maximum(np.hypot(fx, fy), 1e-5)
        d = np.abs(f - np.round(f)) / grad
        return np.clip(1.6 * K - d, 0, 1) * np.clip((.22 - grad * K) / .10, 0, 1) * body
    smooth = blur(h, 10 * K) + .05 * relief
    wob = .026 * np.sin(Y * 10 + 2 * np.sin(X * 4.1)) + .016 * np.sin(X * 15 + Y * 6)
    return dict(body=body, rim=rim, calm=lines(smooth, 17), wave=lines(smooth + blur(wob * body, 4 * K), 17))


def save(name, alpha):
    d = f'{OUT}/zm-figure-{name}.imageset'; os.makedirs(d, exist_ok=True)
    a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    Image.merge('LA', (Image.new('L', a.shape[::-1], 255), Image.fromarray(a))).save(f'{d}/{name}.png', optimize=True)
    json.dump({'images': [{'filename': f'{name}.png', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1},
               'properties': {'template-rendering-intent': 'template'}}, open(f'{d}/Contents.json', 'w'), indent=2)


def preview(layers, path):
    h_, w = layers['body'].shape; sheet = Image.new('RGB', (w * 4, h_)); i = 0
    for bg, fill, line in (((20, 40, 62), (90, 145, 195), (225, 242, 255)), ((246, 238, 228), (63, 124, 174), (255, 255, 255))):
        for wav in ('calm', 'wave'):
            im = np.ones((h_, w, 3)) * np.array(bg, float)
            for a, c in ((blur(layers['body'], 30) * .5, fill), (layers['body'] * .55, fill), (layers['rim'] * .8, line), (layers[wav] * .35, line)):
                im = im * (1 - a[..., None]) + np.array(c) * a[..., None]
            sheet.paste(Image.fromarray(np.clip(im, 0, 255).astype(np.uint8)), (i * w, 0)); i += 1
    sheet.save(path)


if __name__ == '__main__':
    L = bake()
    os.makedirs(OUT, exist_ok=True)
    json.dump({'info': {'author': 'xcode', 'version': 1}}, open(f'{OUT}/Contents.json', 'w'), indent=2)
    for k, v in L.items(): save(k, v)
    if len(sys.argv) > 1: preview(L, sys.argv[1])
