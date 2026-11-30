"""Throwaway pixel kit for the RPG concept art (mezo-r36n9.247). Pillow only, every pixel is drawn here."""
from PIL import Image, ImageDraw, ImageFont
import math, random

BAYER = [[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
def rgb(h):
    if not isinstance(h, str): return h
    h = h.lstrip('#'); h = h if len(h) == 6 else ''.join(c * 2 for c in h); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
def mix(a, b, t):
    a = rgb(a) if isinstance(a, str) else a; b = rgb(b) if isinstance(b, str) else b
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))
def dith(x, y, v, n):
    """v in 0..1 -> step 0..n-1 with ordered dither"""
    f = max(0, min(.999, v)) * (n - 1)
    return min(n - 1, int(f + (BAYER[y % 4][x % 4] + .5) / 16))

FONT = '/System/Library/Fonts/Geneva.ttf'
_f = {}
def font(size=10):
    if size not in _f: _f[size] = ImageFont.truetype(FONT, size)
    return _f[size]

class Cv:
    def __init__(s, w, h, bg='#000000'):
        s.w, s.h = w, h; s.im = Image.new('RGB', (w, h), bg); s.d = ImageDraw.Draw(s.im); s.d.fontmode = '1'; s.px = s.im.load()
    def r(s, x, y, w, h, c):
        if w > 0 and h > 0: s.d.rectangle((x, y, x + w - 1, y + h - 1), fill=c)
    def p(s, x, y, c):
        if 0 <= x < s.w and 0 <= y < s.h: s.px[x, y] = rgb(c) if isinstance(c, str) else c
    def box(s, x, y, w, h, fill, line='#1b1426', hi=None, lo=None):
        s.r(x, y, w, h, line); s.r(x + 1, y + 1, w - 2, h - 2, fill)
        if hi: s.r(x + 1, y + 1, w - 2, 1, hi)
        if lo: s.r(x + 1, y + h - 2, w - 2, 1, lo)
    def grad(s, x, y, w, h, cols):
        cols = [rgb(c) for c in cols]
        for j in range(h):
            for i in range(w): s.p(x + i, y + j, cols[dith(x + i, y + j, j / max(1, h - 1), len(cols))])
    def ball(s, cx, cy, rx, ry, ramp, line='#1b1426', noise=0, seed=1):
        """lit ellipsoid, ramp dark -> light, light from top left"""
        rnd = random.Random(seed); ramp = [rgb(c) for c in ramp]
        for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
                u, v = (x - cx) / rx, (y - cy) / ry; d = u * u + v * v
                if d <= 1:
                    edge = ((abs(x - cx) + 1) / rx) ** 2 + v * v > 1 or u * u + ((abs(y - cy) + 1) / ry) ** 2 > 1
                    if edge and line: s.p(x, y, line); continue
                    z = math.sqrt(1 - d); l = (-u * .5 - v * .65 + z * .6) * .62 + .34 + rnd.uniform(-noise, noise)
                    s.p(x, y, ramp[dith(x, y, l, len(ramp))])
    def shadow(s, cx, cy, rx, ry, k=.6):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if 0 <= x < s.w and 0 <= y < s.h and ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1:
                    s.px[x, y] = mix(s.px[x, y], '#150d2a', 1 - k)
    def sprite(s, rows, pal, x, y, flip=False):
        for j, row in enumerate(rows):
            assert len(row) == len(rows[0]), (j, row, len(row))
            for i, ch in enumerate(row[::-1] if flip else row):
                if ch != '.': s.p(x + i, y + j, pal[ch])
    def text(s, x, y, t, c='#fff6e0', sh='#1b1426', size=10, center=None, right=None):
        w = round(font(size).getlength(t))
        if center is not None: x = center - w // 2
        if right is not None: x = right - w
        if sh: s.d.text((x + 1, y + 1), t, font=font(size), fill=sh)
        s.d.text((x, y), t, font=font(size), fill=c); return w
    def light(s, ambient, lights, box=None, steps=7):
        """ambient = multiply colour; lights = (x, y, radius, colour, strength, squash)"""
        amb = [c / 255 for c in rgb(ambient)]; X, Y, W, H = box or (0, 0, s.w, s.h)
        L = [(a, b, r, [c / 255 for c in rgb(col)], k, q) for a, b, r, col, k, q in lights]
        for y in range(Y, Y + H):
            for x in range(X, X + W):
                m = list(amb)
                for a, b, r, col, k, q in L:
                    dd = math.hypot(x - a, (y - b) * q) / r
                    if dd < 1:
                        v = dith(x, y, (1 - dd) ** 1.15, steps) / (steps - 1) * k
                        for i in range(3): m[i] += col[i] * v
                s.px[x, y] = tuple(min(255, round(c * t)) for c, t in zip(s.px[x, y], m))
    def beam(s, poly, col, k):
        m = Image.new('1', (s.w, s.h)); ImageDraw.Draw(m).polygon(poly, fill=1); mp = m.load()
        y0, y1 = min(p[1] for p in poly), max(p[1] for p in poly)
        for y in range(max(0, y0), min(s.h, y1 + 1)):
            f = 1 - (y - y0) / (y1 - y0 + 1)
            for x in range(s.w):
                if mp[x, y] and f * 16 > BAYER[y % 4][x % 4] * .9: s.px[x, y] = mix(s.px[x, y], col, k)
    def save(s, path, scale, colors=None, size=None):
        im = s.im
        if colors: im = im.quantize(colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert('RGB')
        im = im.resize((s.w * scale, s.h * scale), Image.Resampling.NEAREST)
        if size:
            bg = im.resize(size, Image.Resampling.NEAREST); bg.paste(im, ((size[0] - im.width) // 2, (size[1] - im.height) // 2)); im = bg
        im.save(path, optimize=True)

# ---------- people, 16 x 24 ----------
HEAD_F = ["....oooooooo....","..oohhhhhhhhoo..",".ohhhllhhhhhhho.",".ohhllhhhhhhhho.","ohhllhhhhhhhhhho","ohhhhhhHhhhhhhHo",
          "ohHhHssHhsHhhhHo","ohHssssssssssHHo","oHsssessssessSHo",".oHssessssessSo.","..osksssssskSo..","...oSSssssSSo..."]
HEAD_B = ["....oooooooo....","..oohhhhhhhhoo..",".ohhhllhhhhhhho.",".ohhllhhhhhhhho.","ohhllhhhhhhhhhho","ohhlhhhhhhhhhhHo",
          "ohhhhhhhhhhhhHHo","ohhhhHhhhHhhhHHo","oHhhhHhhhHhhHHHo",".oHhHHhhHHhHHHo.","..oHHoHHHoHHoo..","...oSooSSooSo..."]
HEAD_S = ["....oooooooo....","..oohhhhhhhhoo..",".ohhllhhhhhhhho.",".ohllhhhhhhhhho.","ohhlhhhhhhhhhhho","ohhhhhhhhHhhHhho",
          "ohhhhhhhHssHsso.","oHhhhhhHsssssso.","oHHhhHSssssesso.",".oHHhHsssssesso.","..oHHHSssssksso.","...oooSSsssSoo.."]
BODY_F = ["...oocaaaacoo...","..occcaaaaccCo..",".ocCccaaaaccCco.",".ocCccaaaaccCCo.",".osoccaaaaccoso.",".osobbbbbbbboSo.",
          "..ooppppppPPoo..","...opppooppPo...","...oppPoopPPo...","...offFooffFo...","..offfFooffFFo..","..oooooooooooo.."]
BODY_B = ["...ooccccccoo...","..occcccccccCo..",".ocCcccccccCCCo.",".ocCccccccCCCCo.",".osoccccccCCoso.",".osobbbbbbbboSo.",
          "..ooppppppPPoo..","...opppooppPo...","...oppPoopPPo...","...offFooffFo...","..offfFooffFFo..","..oooooooooooo.."]
BODY_S = ["....ooccccco....","...occccccCCo...","...ocCcccccCo...","...ocCccccCCoo..","...oosccccCoSso.","....obbbbbbooo..",
          "....opppppPo....","...oppPoppPPo...","..oppPo.oppPo...","..offo..offFo...","..offfo.offffo..","..ooooo.oooooo.."]
def person(cv, x, y, pal, face='f', hat=None, flip=False, sh=True):
    if sh: cv.shadow(x + 8, y + 23, 8, 3, .55)
    h, b = {'f': (HEAD_F, BODY_F), 'b': (HEAD_B, BODY_B), 's': (HEAD_S, BODY_S)}[face]
    cv.sprite(h + b, pal, x, y, flip)
    if hat == 'chef':
        cv.box(x + 2, y - 5, 12, 6, '#f7f2ea', '#3a2b45'); cv.r(x + 3, y - 7, 10, 2, '#3a2b45'); cv.r(x + 4, y - 6, 8, 3, '#fffdf6')
        cv.r(x + 3, y + 1, 10, 2, '#cfc6d6'); cv.p(x + 6, y - 3, '#cfc6d6'); cv.p(x + 9, y - 3, '#cfc6d6'); cv.p(x + 6, y - 2, '#cfc6d6'); cv.p(x + 9, y - 2, '#cfc6d6')
    if hat == 'band': cv.r(x + 1, y + 5, 14, 2, '#e8533f'); cv.r(x + 1, y + 5, 14, 1, '#ff8a5c')
    if hat == 'bun': cv.ball(x + 8, y - 1, 5, 4, [pal['H'], pal['h'], pal['l']])
def pal(h, H, l, s, S, c, C, a, b, p, P, f='#6b3f2a', F='#48281f', e='#241a33'):
    return dict(o='#231733', h=h, H=H, l=l, s=s, S=S, k='#ef8f78', e=e, c=c, C=C, a=a, b=b, p=p, P=P, f=f, F=F)
HERO = pal('#5a3527','#3c2220','#8f5a38','#f6c59a','#d9966f','#2fa39a','#1d6f76','#3fc2ae','#e7b44a','#3d4a7a','#2a3259')
CHEF = pal('#d9713b','#a3472c','#f7a558','#f2b98c','#cf8660','#f4efe6','#c9bfd2','#e8574a','#c9bfd2','#5b4a6b','#41344f')
COACH = pal('#2c2a44','#1c1a30','#4c4a78','#b87850','#8c5238','#f0b63c','#b97a22','#f7cf62','#2c2a44','#41344f','#2c2238','#e8574a','#a33232')
GUEST = pal('#8d7bd0','#5d4c9e','#b9a9f0','#f9d7b5','#dba783','#c75a8f','#8d3a6c','#e47fae','#5d2a52','#4b3a66','#33264a')
ELDER = pal('#e4e2ee','#a9a5c4','#ffffff','#efbf94','#c98d68','#4f7a4a','#33553a','#6a9c58','#8a5a33','#5f4a3a','#42332b')

# ---------- interface ----------
def window(cv, x, y, w, h, a='#26306b', b='#141a45'):
    cv.r(x + 2, y, w - 4, h, '#120c22'); cv.r(x, y + 2, w, h - 4, '#120c22'); cv.r(x + 1, y + 1, w - 2, h - 2, '#120c22')
    cv.r(x + 2, y + 1, w - 4, h - 2, '#f6e7c1'); cv.r(x + 1, y + 2, w - 2, h - 4, '#f6e7c1')
    cv.r(x + 2, y + 2, w - 4, h - 4, '#b5814a'); cv.grad(x + 3, y + 3, w - 6, h - 6, [a, mix(a, b, .5), b])
    for i, j in ((x + 2, y + 2), (x + w - 4, y + 2), (x + 2, y + h - 4), (x + w - 4, y + h - 4)): cv.r(i, j, 2, 2, '#ffd66b')
def bar(cv, x, y, w, v, cols, h=6):
    cv.box(x, y, w, h, '#1c1533', '#0e0a1c'); n = round((w - 2) * v)
    cv.r(x + 1, y + 1, n, h - 2, cols[1]); cv.r(x + 1, y + 1, n, 1, cols[0]); cv.r(x + 1, y + h - 2, n, 1, cols[2])
RED, BLUE, GOLD, GREEN = ['#ff9a8a','#e84a55','#a62848'], ['#a6f0ff','#3cb4e8','#2370b8'], ['#fff0a0','#f2b934','#b87422'], ['#c8f58a','#5fbf5a','#2f8052']
def heart(cv, x, y, c='#e84a55'):
    cv.sprite(['.oo.oo.','oaboboo','ooooooo','.ooooo.','..ooo..','...o...'], {'o': c, 'a': '#ffd0c8', 'b': c}, x, y)
def bolt(cv, x, y): cv.sprite(['...oo','..oo.','.oooo','..oo.','.oo..','.o...'], {'o': '#6fe0ff'}, x, y)
def star(cv, x, y, c='#ffd34d'): cv.sprite(['...o...','..ooo..','ooooooo','.ooooo.','.oo.oo.','.o...o.'], {'o': c}, x, y)
def hand(cv, x, y): cv.sprite(['o....','oo...','owo..','owwo.','owo..','oo...','o....'], {'o': '#ffd34d', 'w': '#fff3c0'}, x, y)
def hud(cv, place, when, top=34):
    W = cv.w; window(cv, 6, top, W - 12, 33)
    cv.text(13, top + 5, place, '#ffe08a'); cv.text(0, top + 5, when, '#cfd6ff', right=W - 13)
    half = (W - 12) // 2
    heart(cv, 13, top + 20); bar(cv, 23, top + 20, half - 26, .86, RED); bolt(cv, half + 10, top + 20); bar(cv, half + 18, top + 20, W - half - 31, .62, BLUE)
