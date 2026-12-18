"""key-union.py <raw.png> <lifted-full.png> <out.png> [fill] — adds to the Vision lift the parts it leaves out on a pale
ground: coloured pieces standing apart (a sun's rays, a star) and, with `fill`, pale areas closed in by the object
(a clock's face). Only adds, never removes; soft shadows stay out because they have the ground's own colour."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

raw = np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(np.float32)
lift = Image.open(sys.argv[2]).convert('RGBA').resize((raw.shape[1], raw.shape[0]))
av = np.asarray(lift)[..., 3].astype(np.float32) / 255
edge = np.concatenate([raw[:8].reshape(-1, 3), raw[-8:].reshape(-1, 3), raw[:, :8].reshape(-1, 3), raw[:, -8:].reshape(-1, 3)])
bg = np.median(edge, 0)
chroma = lambda p: np.stack([p[..., 0] - p[..., 1], p[..., 1] - p[..., 2]], -1)
dc = np.linalg.norm(chroma(raw) - chroma(bg), axis=-1)
dl = raw.mean(-1) - bg.mean()
ground = (dc < 9) & (dl > -70) & (dl < 14)              # the ground and its shadows
img = lambda m: Image.fromarray((m * 255).astype(np.uint8))
keep = np.asarray(img(~ground).filter(ImageFilter.MinFilter(9)).filter(ImageFilter.MaxFilter(9))) > 127   # coloured pieces, no specks
if len(sys.argv) > 4 and sys.argv[4] == 'fill':
    wall = Image.new('L', (raw.shape[1] + 2, raw.shape[0] + 2), 0)
    wall.paste(img(keep | (av > .5)), (1, 1))
    ImageDraw.floodfill(wall, (0, 0), 128)                # everything the outside reaches
    keep |= np.asarray(wall)[1:-1, 1:-1] != 128
key = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))).astype(np.float32) / 255
a = np.maximum(av, key)
Image.fromarray(np.dstack([raw, a * 255]).clip(0, 255).astype(np.uint8)).save(sys.argv[3])
