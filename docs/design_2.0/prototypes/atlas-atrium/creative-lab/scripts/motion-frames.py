#!/usr/bin/env python3
"""First frames for the round-1 motion tests, made locally (free) from our own generated stills.

A motion clip that has both its first and its last frame fixed stays in place; round 0 showed that with only the
last frame given the form first appears somewhere else and then drifts home. So:
  origin      first frame = the sparse dust field, tone-matched to the ring it will become
  ignition    first frame = the jet image with everything but its knot returned to clean paper
  completion  first frame = the closed ring with all but a short arc returned to clean paper
Usage: python3 scripts/motion-frames.py   (writes motion/kor-1/frames/*.jpg)
"""
import math, os
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW0, RAW1 = os.path.join(ROOT, 'raw-generations/kor-0'), os.path.join(ROOT, 'raw-generations/kor-1')
OUT = os.path.join(ROOT, 'motion/kor-1/frames')
os.makedirs(OUT, exist_ok=True)


def paper(img):
    """The sheet without its ink: per channel, a wide max filter on a small copy, blurred and scaled back."""
    w, h = img.size
    small = img.resize((max(1, w // 8), max(1, h // 8)), Image.BILINEAR)
    small = small.filter(ImageFilter.MaxFilter(25)).filter(ImageFilter.GaussianBlur(10))
    return small.resize((w, h), Image.BICUBIC)


def grain_tile(img, box):
    """The fine tooth of the paper, taken from an empty patch, as an offset-128 high-pass tile of the full size."""
    patch = img.crop(box)
    high = ImageChops.subtract(patch, patch.filter(ImageFilter.GaussianBlur(6)), scale=1, offset=128)
    tile = Image.new('RGB', img.size)
    for y in range(0, img.size[1], patch.size[1]):
        for x in range(0, img.size[0], patch.size[0]):
            tile.paste(high, (x, y))
    return tile


def clear_outside(img, keep, empty_patch):
    """Return ink to clean paper wherever `keep` (L, white = keep) is black; the paper's own tooth stays."""
    p = paper(img)
    clean = ImageChops.add(p, grain_tile(img, empty_patch), scale=1, offset=-128)
    cleared = ImageChops.lighter(img, ImageChops.subtract(clean, Image.new('RGB', img.size, (3, 3, 3))))
    return Image.composite(img, cleared, keep)


def darkest(img):
    """Centre of the densest ink, as fractions of the size."""
    g = img.convert('L').resize((64, 64 * img.size[1] // img.size[0]), Image.BILINEAR).filter(ImageFilter.GaussianBlur(2))
    px = g.load()
    best = min(((px[x, y], x, y) for y in range(g.size[1]) for x in range(g.size[0])))
    return best[1] / g.size[0], best[2] / g.size[1]


def ink_centre(img):
    g = ImageChops.invert(img.convert('L')).resize((96, 96), Image.BILINEAR)
    base = sorted(g.getdata())[len(g.getdata()) // 2]
    px = g.load()
    sx = sy = s = 0.0
    for y in range(96):
        for x in range(96):
            v = max(0, px[x, y] - base - 12)
            sx += v * x; sy += v * y; s += v
    return sx / s / 96, sy / s / 96


def save(img, name, side=None):
    if side:
        img = img.resize((side, side * img.size[1] // img.size[0]), Image.LANCZOS)
    path = os.path.join(OUT, name)
    img.save(path, quality=93)
    print(name, img.size)


# --- origin: tone-match the sparse field to the ring
ring = Image.open(os.path.join(RAW0, 'core-entity-ring-01.jpg')).convert('RGB')
field = Image.open(os.path.join(RAW1, 'origin-start-field-01.jpg')).convert('RGB')
a, b = ImageStat.Stat(paper(ring)).mean, ImageStat.Stat(paper(field)).mean
field = Image.merge('RGB', [ch.point(lambda v, k=a[i] / b[i]: min(255, round(v * k))) for i, ch in enumerate(field.split())])
save(field, 'origin-first.jpg')
save(ring, 'origin-last.jpg')

# --- ignition: only the knot remains
jet = Image.open(os.path.join(RAW1, 'force-burst-hi-01.jpg')).convert('RGB')
w, h = jet.size
kx, ky = darkest(jet)
keep = Image.new('L', jet.size, 0)
r = 0.17 * w
ImageDraw.Draw(keep).ellipse((kx * w - r, ky * h - r * 0.9, kx * w + r, ky * h + r * 0.9), fill=255)
keep = keep.filter(ImageFilter.GaussianBlur(w * 0.035))
save(clear_outside(jet, keep, (int(w * 0.05), int(h * 0.05), int(w * 0.05) + 256, int(h * 0.05) + 256)), 'ignition-first.jpg', 832)
save(jet, 'ignition-last.jpg', 832)
print('knot at', round(kx, 2), round(ky, 2))

# --- completion: a short arc of the ring remains
full = Image.open(os.path.join(RAW1, 'celebration-ring-hi-01.jpg')).convert('RGB')
w, h = full.size
cx, cy = ink_centre(full)
keep = Image.new('L', full.size, 0)
ImageDraw.Draw(keep).pieslice((cx * w - w, cy * h - h, cx * w + w, cy * h + h), start=120, end=205, fill=255)  # lower left
keep = keep.filter(ImageFilter.GaussianBlur(w * 0.03))
save(clear_outside(full, keep, (int(w * 0.44), int(h * 0.44), int(w * 0.44) + 180, int(h * 0.44) + 180)), 'completion-first.jpg', 1024)
save(full, 'completion-last.jpg', 1024)
print('ring centre', round(cx, 2), round(cy, 2))
