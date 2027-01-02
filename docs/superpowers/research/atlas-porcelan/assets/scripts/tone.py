"""tone.py <in> <out> [<base picture>] — brings a raw picture to the set's one tone before it is cut.

Pictures drawn from the chubby whole-body identity picture came out with a pinkish cast and redder eyes than the ones
drawn from the first identity picture. Two corrections, both measured, nothing repainted:
  1. white balance: the plain background (the picture's corners) is brought to the set's neutral light grey;
  2. the eyes: the glowing warm pixels inside the dark visor get the set's amber hue.
A motion still passes its base picture as the third argument, so it gets exactly the base's white balance."""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

BG = np.array([0.792, 0.780, 0.776])   # the first generation's background (vall, kesz)
AMBER = 18.0                            # the first generation's eye hue, degrees (vall 17, kesz 18, este 20)

def gains(im):
    a = np.asarray(im.convert('RGB')).astype(np.float32) / 255
    c = np.concatenate([a[:40, :40].reshape(-1, 3), a[:40, -40:].reshape(-1, 3)])
    return np.clip(BG / np.median(c, 0), 0.9, 1.12)

def eye_mask(a):
    """The glowing warm pixels inside the dark visor: warm and bright themselves, with mostly dark pixels around them."""
    v = a.max(-1)
    dark = Image.fromarray(((v < 0.25) * 255).astype(np.uint8)).filter(ImageFilter.BoxBlur(int(a.shape[1] * 0.045)))
    return (a[..., 0] > a[..., 2] + 0.12) & (v > 0.4) & (np.asarray(dark) > 70)

def hue(a):
    hsv = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).convert('HSV')).astype(np.float32)
    h = hsv[..., 0] * 360 / 255
    return np.where(h > 180, h - 360, h), hsv

def tone(im, g):
    a = np.clip(np.asarray(im.convert('RGB')).astype(np.float32) / 255 * g, 0, 1)
    m = eye_mask(a)
    if m.sum() < 30: return a, 0.0, int(m.sum())
    h, hsv = hue(a)
    core = m & (hsv[..., 1] > 110)
    shift = AMBER - float(np.median(h[core if core.sum() > 20 else m]))
    if shift > 3:                       # only ever from red towards amber
        soft = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.5))).astype(np.float32) / 255
        hsv[..., 0] = ((h + shift * soft) % 360) * 255 / 360
        a = np.asarray(Image.fromarray(hsv.clip(0, 255).astype(np.uint8), mode='HSV').convert('RGB')).astype(np.float32) / 255
    return a, shift, int(m.sum())

if __name__ == '__main__':
    src, dst = sys.argv[1:3]; im = Image.open(src)
    g = gains(Image.open(sys.argv[3]) if len(sys.argv) > 3 else im)
    a, shift, n = tone(im, g)
    Image.fromarray((a * 255).round().astype(np.uint8)).save(dst)
    print(dst.split('/')[-1], 'gains', g.round(3), 'eye px', n, 'hue shift', round(shift, 1))
