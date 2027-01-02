#!/usr/bin/env python3
"""The chest ring's glow, made strong enough to see (mezo-r36n9.630). The drawn glow still only adds a whitish halo,
which disappears on the cream chest; this keeps the drawn lit ring and puts a halo in the ring's own colours round it.

strengthen(base, still) takes the base picture and the glow still as atlas-cut.py's patch() leaves it (same size,
see-through except the ring and its drawn halo) and returns the new still. atlas-cut.py calls it for every glow still.
One-off use on raw cuts that are already in the catalog: atlas_glow.py <catalog name> … (never twice on one still).

from_base(base, cx, cy, radius) makes a glow still for a picture that has no drawn one (mezo-r36n9.645: the midday
coffee scene on Ma), at no cost: the ring is lit from the picture's own ring, the way the drawn stills light it (full
brightness, a little paler), then strengthen() does the rest. cx, cy, radius say where the chest ring is, so the eyes
and the objects in his hands are left out. CLI: atlas_glow.py --from-base <catalog name> <cx> <cy> <radius>."""
import sys, os, warnings
import numpy as np
from PIL import Image
warnings.simplefilter('ignore')

def _g1(a, s, axis):
    k = int(max(2, s * 3)); x = np.arange(-k, k + 1); ker = np.exp(-x * x / (2 * s * s)); ker /= ker.sum()
    return np.apply_along_axis(lambda v: np.convolve(v, ker, mode='same'), axis, a)
def _blur(a, s): return _g1(_g1(a, s, 0), s, 1)   # in float: an 8-bit blur leaves a visible edge round the halo

def strengthen(base, still, strength=1.0):
    B = np.asarray(base.convert('RGBA')).astype(np.float32) / 255; G = np.asarray(still.convert('RGBA')).astype(np.float32) / 255
    h, w = G.shape[:2]; cut_out = B[..., 3].min() < 0.5
    ys, xs = np.where(G[..., 3] > 0.5)
    if len(ys) < 20: return None
    cy, cx = ys.mean(), xs.mean(); R0 = max(ys.max() - ys.min(), xs.max() - xs.min()) / 2
    # the ring: the coloured pixels of the base inside the drawn still's patch
    rgb = B[..., :3]; mx = rgb.max(-1); sat = (mx - rgb.min(-1)) / np.maximum(mx, 1e-3)
    yy, xx = np.mgrid[0:h, 0:w]
    ring = (((yy - cy) ** 2 + (xx - cx) ** 2) < (R0 * 0.75) ** 2) & (sat > 0.28) & (mx > 0.45) & (B[..., 3] > 0.5)
    if ring.sum() < 20: return None
    ys, xs = np.where(ring); cy, cx = ys.mean(), xs.mean(); r = max(3.0, float(np.sqrt(((ys - cy) ** 2 + (xs - cx) ** 2).mean())))
    W = int(r * 7); y0, y1, x0, x1 = max(0, int(cy) - W), min(h, int(cy) + W), max(0, int(cx) - W), min(w, int(cx) + W)
    win = (slice(y0, y1), slice(x0, x1)); m = ring[win].astype(np.float32)
    hsv = np.asarray(Image.fromarray((rgb[win] * 255).astype(np.uint8)).convert('HSV')).astype(np.float32)
    hsv[..., 1] = np.clip(hsv[..., 1] * 2.2, 0, 255); hsv[..., 2] = 255
    vivid = np.asarray(Image.fromarray(hsv.astype(np.uint8), 'HSV').convert('RGB')).astype(np.float32) / 255
    den = _blur(m, r * 0.9)
    c = np.stack([_blur(vivid[..., i] * m, r * 0.9) for i in range(3)], -1) / np.maximum(den, 1e-4)[..., None]
    near, far = _blur(m, r * 0.55), _blur(m, r * 1.5)
    halo = np.clip((near / near.max() * 0.50 + far / far.max() * 0.38) * strength, 0, 0.9)
    lit = G[win]; edge = np.clip(_blur(m, 1.2) * 1.4, 0, 1) * lit[..., 3]      # the drawn lit ring stays crisp on top
    litc = np.clip(lit[..., :3] * 1.06 + 0.03, 0, 1)
    alpha = edge + halo * (1 - edge)
    col = (litc * edge[..., None] + c * (halo * (1 - edge))[..., None]) / np.maximum(alpha, 1e-4)[..., None]
    if cut_out: alpha = alpha * B[win][..., 3]
    ow = np.dstack([np.clip(col, 0, 1), alpha]); ow[alpha < 0.004] = 0
    o = np.zeros((h, w, 4), np.float32); o[win] = ow
    return Image.fromarray((o * 255).round().astype(np.uint8))

def from_base(base, cx, cy, radius):
    B = np.asarray(base.convert('RGBA')).astype(np.float32) / 255; h, w = B.shape[:2]
    rgb = B[..., :3]; mx = rgb.max(-1); sat = (mx - rgb.min(-1)) / np.maximum(mx, 1e-3)
    yy, xx = np.mgrid[0:h, 0:w]
    ring = (((yy - cy) ** 2 + (xx - cx) ** 2) < radius ** 2) & (sat > 0.28) & (mx > 0.45) & (B[..., 3] > 0.5)
    if ring.sum() < 20: return None
    hsv = np.asarray(Image.fromarray((rgb * 255).astype(np.uint8)).convert('HSV')).astype(np.float32)
    hsv[..., 1] *= 0.8; hsv[..., 2] = 232          # strengthen() lifts it to full brightness
    lit = np.asarray(Image.fromarray(hsv.astype(np.uint8), 'HSV').convert('RGB')).astype(np.float32) / 255
    m = ring.astype(np.float32); den = _blur(m, 1.5)
    col = np.stack([_blur(lit[..., i] * m, 1.5) for i in range(3)], -1) / np.maximum(den, 1e-4)[..., None]
    alpha = np.clip(_blur(m, 1.0) * 1.6, 0, 1)      # the ring with a soft rim, no hard edge
    still = np.dstack([col, alpha]); still[alpha < 0.004] = 0
    return strengthen(base, Image.fromarray((still * 255).round().astype(np.uint8)))

if __name__ == '__main__':
    cat = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../../../../ios/Boop/Assets.xcassets/Porcelan')
    if sys.argv[1:2] == ['--from-base']:
        name, cx, cy, radius = sys.argv[2], *map(float, sys.argv[3:6])
        ext = 'jpg' if name.startswith('pc-ind-') else 'png'
        o = from_base(Image.open(f'{cat}/{name}.imageset/{name}.{ext}'), cx, cy, radius)
        if o is None: sys.exit(f'{name}: no ring found there')
        d = f'{cat}/{name}-ragyog.imageset'; os.makedirs(d, exist_ok=True)
        o.save(f'{d}/{name}-ragyog.png', optimize=True)
        open(f'{d}/Contents.json', 'w').write(open(f'{cat}/pc-fig-este-ragyog.imageset/Contents.json').read()
                                              .replace('pc-fig-este-ragyog', f'{name}-ragyog'))
        print(name, 'made', int((np.asarray(o)[..., 3] > 0).sum()), 'px'); sys.exit(0)
    for name in sys.argv[1:]:
        ext = 'jpg' if name.startswith('pc-ind-') else 'png'; p = f'{cat}/{name}-ragyog.imageset/{name}-ragyog.png'
        o = strengthen(Image.open(f'{cat}/{name}.imageset/{name}.{ext}'), Image.open(p))
        if o is None: print(name, 'WARN no ring found'); continue
        o.save(p, optimize=True); print(name, 'kept', int((np.asarray(o)[..., 3] > 0).sum()), 'px')
