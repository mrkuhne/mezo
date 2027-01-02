#!/usr/bin/env python3
"""atlas-cut.py <lift binary> <work dir> <key> … — an accepted Atlas picture (manifest/atlas-set.json) becomes the app's
picture, with its motion stills when they exist (raw/a1/<name>-pislog|-ragyog[-vN]-a1).

A figure: tone.py (the set's one tone) -> lift (macOS Vision, the whole frame) -> clean.py -> the catalog, as
`pc-fig-<key>` (the catalog file is the cut-out; no second copy is kept under cut/). A motion still gets the base
picture's white balance and its very matte, and only the part the motion needs is kept (the eyes' place in the visor,
or the chest ring, with a halo in its own colours from atlas_glow.py) on a transparent canvas of the base's size, as `pc-fig-<key>-pislog` / `-ragyog`.
A full-screen scene (`ind-…`) is resized to 1320×2351 JPEG, `pc-ind-<scene>`; its
motion stills are transparent PNGs of the same size. Prints one line per picture; WARN marks a still to look at."""
import sys, os, json, glob, subprocess
import numpy as np
from PIL import Image, ImageFilter
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here); sys.path.insert(0, here)
import tone, atlas_glow
CAT = os.path.join(root, '../../../../../ios/Boop/Assets.xcassets/Porcelan')
LIFT, WORK = sys.argv[1], sys.argv[2]
ACC = json.load(open(os.path.join(root, 'manifest/atlas-set.json')))

def catalog(name, im, ext='png', **kw):
    d = f'{CAT}/{name}.imageset'; os.makedirs(d, exist_ok=True)
    for old in glob.glob(d + '/*'): os.remove(old)
    im.save(f'{d}/{name}.{ext}', **kw)
    json.dump({'images': [{'filename': f'{name}.{ext}', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}}, open(d + '/Contents.json', 'w'), indent=2)

def latest(stem):   # the newest version of a motion still
    c = sorted(glob.glob(os.path.join(root, f'raw/a1/{stem}-v*-a1.*'))) or glob.glob(os.path.join(root, f'raw/a1/{stem}-a1.*'))
    return c[-1] if c else None

def eyes(b, solid, v=None):
    """The box of the two glowing eyes in the base picture (x0, y0, x1, y1) and their pixels, or None. With the
    eyes-closed variant `v` it is what went out: bright in the base, dark in the variant, dark all round (this finds a
    pale eye too, and leaves a highlight on the visor alone). Without it: the warm bright pixels in the dark visor."""
    h, w = solid.shape
    vb = b.max(-1)
    dark = np.asarray(Image.fromarray((((vb < 0.25) & solid) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(max(3, int(w * 0.045))))) > 70
    if v is not None:   # near dark, not „mostly dark all round": a large glowing eye fills its own neighbourhood
        close = np.asarray(Image.fromarray((((vb < 0.25) & solid) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(max(3, int(w * 0.06))))) > 8
        m = (vb > 0.45) & (vb - v.max(-1) > 0.25) & close & solid
    else: m = (b[..., 0] > b[..., 2] + 0.12) & (vb > 0.4) & dark & solid
    if m.sum() < 30: return None, m
    dens = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(max(3, int(w * 0.02))))).astype(np.float32)
    cy, cx = np.unravel_index(dens.argmax(), dens.shape)
    yy, xx = np.mgrid[:h, :w]
    m = m & (dens > 12) & (np.abs(xx - cx) < w * 0.35) & (np.abs(yy - cy) < w * 0.25)   # no stray specks, nothing far away
    ys, xs = np.where(m)
    return (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())), m

def patch(B, V, kind, box=None, scene=False):
    """Only the part of the variant V that the motion needs, over the base B (same size, RGBA): the eyes' place in the
    visor for a blink, the chest ring and its halo for a glow. The rest of the variant is thrown away, because a
    redrawn picture differs a little everywhere and would make the whole figure twitch."""
    b, v = np.asarray(B).astype(np.float32) / 255, np.asarray(V).astype(np.float32) / 255
    solid = b[..., 3] > 0.98
    h, w = solid.shape
    found, m = eyes(b[..., :3], solid, v[..., :3] if kind == 'pislog' and not scene else None)   # a redrawn scene differs everywhere: its eyes are found in the base alone
    box = box or found   # a glow reuses the box its blink found
    if box is None: return None, 'no eyes found in the base', None
    x0, y0, x1, y1 = box; ew, eh = x1 - x0, y1 - y0
    vb, vv = b[..., :3].max(-1), v[..., :3].max(-1)
    yy, xx = np.mgrid[:h, :w]
    if kind == 'pislog':
        inbox = (xx > x0 - 0.14 * ew) & (xx < x1 + 0.14 * ew) & (yy > y0 - 0.35 * eh) & (yy < y1 + 0.35 * eh)
        visor = np.asarray(Image.fromarray((((vb < 0.38) | m) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))) > 0
        core = (xx >= x0 - 4) & (xx <= x1 + 4) & (yy >= y0 - 4) & (yy <= y1 + 4)   # the eyes themselves, whole: no ring of the open eye may stay
        mask = (core | (inbox & visor)) & solid
        wide = ew / max(1, eh)
        note = f'eyes {box}' + ('  WARN the box is not two eyes wide' if wide < 1.25 else '')
        soft = 3
    else:
        reg = (np.abs(xx - (x0 + x1) / 2) < 1.3 * ew) & (yy > y1 + 0.25 * ew) & (yy < y1 + 2.6 * ew) & solid
        sat = lambda a: a[..., :3].max(-1) - a[..., :3].min(-1)
        gain = np.clip(vv - vb, 0, 1) + np.clip(sat(v) - sat(b), 0, 1)
        blur = np.asarray(Image.fromarray((np.clip(gain * reg * 4, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(max(3, int(ew * 0.12))))).astype(np.float32)
        if scene:   # a redrawn scene brightens in many places: the ring is found in the base by its own colours,
            # four hue families side by side (orange, green, blue, pink), which no food or prop has together
            hsv = np.asarray(Image.fromarray((b[..., :3] * 255).astype(np.uint8)).convert('HSV')).astype(np.float32)
            hue, col = hsv[..., 0] * 360 / 255, (hsv[..., 1] > 55) & (hsv[..., 2] > 125) & reg
            fam = [np.asarray(Image.fromarray(((col & (hue >= lo) & (hue < hi)) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(max(3, int(ew * 0.12))))).astype(np.float32)
                   for lo, hi in ((15, 70), (80, 185), (190, 255), (260, 345))]
            ring = np.minimum.reduce(fam)
            if ring.max() < 2: return None, 'no ring found under the visor', box
            cy, cx = np.unravel_index(ring.argmax(), ring.shape)
            near = (yy - cy) ** 2 + (xx - cx) ** 2 < (0.34 * ew) ** 2
            if blur[near].max() < 20: return None, 'the ring did not light up', box
            mask = (gain > 0.04) & near & solid   # only what got brighter: the rest of a redrawn scene stays out
        else:
            if blur.max() < 20: return None, 'no glow found under the visor', box
            cy, cx = np.unravel_index(blur.argmax(), blur.shape)
            d = np.abs(b[..., :3] - v[..., :3]).max(-1)
            mask = (d > 6 / 255) & ((yy - cy) ** 2 + (xx - cx) ** 2 < (0.42 * ew) ** 2) & solid
        note = f'ring at ({cx}, {cy}), strength {blur.max():.0f}'
        soft = 5
    mk = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(2 * soft + 1)).filter(ImageFilter.GaussianBlur(soft))
    o = np.asarray(V).copy(); o[..., 3] = (o[..., 3].astype(np.float32) * np.asarray(mk) / 255 * solid).astype(np.uint8)
    o[o[..., 3] == 0] = 0   # an emptied picture under the see-through part: the file is a tenth of the size
    return Image.fromarray(o), f'kept {int((o[..., 3] > 8).sum())} px, ' + note, box

def figure(key):
    name = 'pc-fig-' + key; src = os.path.join(root, ACC[key]); base = Image.open(src); g = tone.gains(base)
    def cut(im, out):
        a, shift, n = tone.tone(im, g)
        rgb = Image.fromarray((a * 255).round().astype(np.uint8))
        matte = f'{WORK}/matte/{key}.png'
        if out.endswith('/b.png') and not os.path.exists(matte):     # the base makes the matte, once per work dir
            rgb.save(f'{WORK}/tmp/in.png'); subprocess.run([LIFT, f'{WORK}/tmp/in.png', matte, '4000', 'full'], check=True, stdout=subprocess.DEVNULL)
        L = Image.open(matte).convert('RGBA')
        rgb = rgb.resize(L.size, Image.LANCZOS); rgb.putalpha(L.getchannel('A')); rgb.save(f'{WORK}/tmp/m.png')
        subprocess.run([sys.executable, os.path.join(here, 'clean.py'), f'{WORK}/tmp/m.png', out, '840'], check=True, stdout=subprocess.DEVNULL)
        return Image.open(out).convert('RGBA'), shift
    B, shift = cut(base, f'{WORK}/tmp/b.png')
    catalog(name, B, optimize=True)
    print(f'{name} {B.size} eye hue +{shift:.0f}')
    box = None
    for kind in ('pislog', 'ragyog'):
        f = latest(f'{name}-{kind}')
        if not f: continue
        V, _ = cut(Image.open(f), f'{WORK}/tmp/v.png')
        o, note, box = patch(B, V, kind, box)
        if o is None: print(f'  {kind}: WARN {note}'); continue
        if kind == 'ragyog': o = atlas_glow.strengthen(B, o) or o   # a halo in the ring's own colours (mezo-r36n9.630)
        catalog(f'{name}-{kind}', o, optimize=True)
        print(f'  {kind}: {note}')

def full(key):
    name = 'pc-' + key; W, H = 1320, 2351
    def fit(path):
        im = Image.open(path).convert('RGB'); s = max(W / im.width, H / im.height)
        im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS); x, y = (im.width - W) // 2, (im.height - H) // 2
        return im.crop((x, y, x + W, y + H))
    B = fit(os.path.join(root, ACC[key])); catalog(name, B, 'jpg', quality=88, optimize=True); print(name, B.size)
    box = None
    for kind in ('pislog', 'ragyog'):
        f = latest(f'{name}-{kind}')
        if not f: continue
        o, note, box = patch(B.convert('RGBA'), fit(f).convert('RGBA'), kind, box, scene=True)
        if o is None: print(f'  {kind}: WARN {note}'); continue
        if kind == 'ragyog': o = atlas_glow.strengthen(B, o) or o
        catalog(f'{name}-{kind}', o, optimize=True); print(f'  {kind}: {note}')

for key in sys.argv[3:]:
    (full if key.startswith('ind-') else figure)(key)
