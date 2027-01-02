"""motion-cut.py <base raw> <lifted base (lift.swift … 4000 full: the whole canvas)> <variant raw> <scene>-<suffix> <kind: pislog|ragyog>
A motion still for the app: the variant picture gets the base picture's own matte, so both are cut to the very same
outline and size; then only the part that changed (the visor, or the chest ring with its halo) is kept, on a
transparent canvas as large as the base cut-out. The app lays it over the base picture and fades it in and out."""
import sys, os, subprocess, tempfile
import numpy as np
from PIL import Image, ImageFilter
base, lifted, var, name, kind = sys.argv[1:6]
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(here)
cat = os.path.join(root, '../../../../../ios/Boop/Assets.xcassets/Porcelan')
L = Image.open(lifted).convert('RGBA'); t = tempfile.mkdtemp()
def cut(path, out):
    im = Image.open(path).convert('RGB').resize(L.size, Image.LANCZOS); im.putalpha(L.getchannel('A')); im.save(t + '/in.png')
    subprocess.run([sys.executable, os.path.join(here, 'clean.py'), t + '/in.png', out, '840'], check=True, stdout=subprocess.DEVNULL)
    return Image.open(out).convert('RGBA')
B, V = cut(base, t + '/b.png'), cut(var, t + '/v.png')
B.save(os.path.join(root, 'cut/r8', f'pc-fig-{name}.png'), optimize=True); B.save(f'{cat}/pc-fig-{name}.imageset/pc-fig-{name}.png', optimize=True)  # the base from the same matte
b, v = np.asarray(B).astype(np.int16), np.asarray(V).astype(np.int16)
d = np.abs(b[..., :3] - v[..., :3]).max(-1) * (b[..., 3] > 250)
h, w = d.shape
strong = d > 40
if kind == 'pislog': strong[int(h * .42):] = False          # the eyes are in the upper part; ignore noise lower down
ys, xs = np.where(strong); cy, cx = np.median(ys), np.median(xs)
if kind == 'ragyog':                                         # the ring: keep what lies round its centre
    r = 1.9 * max(np.percentile(xs, 95) - np.percentile(xs, 5), np.percentile(ys, 95) - np.percentile(ys, 5)) / 2
    yy, xx = np.mgrid[:h, :w]; box = (yy - cy) ** 2 + (xx - cx) ** 2 < r * r
    m = Image.fromarray((((d > 6) & box) * 255).astype(np.uint8))
else:
    x0, x1, y0, y1 = xs.min() - 10, xs.max() + 10, ys.min() - 10, ys.max() + 10
    m = np.zeros((h, w), np.uint8); m[max(y0, 0):y1, max(x0, 0):x1] = 255; m = Image.fromarray(m)
m = m.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(5))
o = np.asarray(V).copy(); o[..., 3] = (o[..., 3].astype(np.float32) * np.asarray(m) / 255).astype(np.uint8)
n = f'pc-fig-{name}-{kind}'; out = os.path.join(root, 'cut/r8', n + '.png'); Image.fromarray(o).save(out, optimize=True)
os.makedirs(f'{cat}/{n}.imageset', exist_ok=True); Image.fromarray(o).save(f'{cat}/{n}.imageset/{n}.png', optimize=True)
open(f'{cat}/{n}.imageset/Contents.json', 'w').write(open(f'{cat}/pc-fig-suly-m.imageset/Contents.json').read().replace('pc-fig-suly-m', n))
print(n, o.shape[1::-1], '| kept pixels:', int((o[..., 3] > 8).sum()))
