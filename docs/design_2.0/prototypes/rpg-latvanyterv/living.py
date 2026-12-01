"""Living world art (mezo-r36n9.247.1): the Kantin cut into layers in neutral daylight, every character's idle and walk
frames, and a matching surface map (how each pixel faces the light, and what glows by itself). The app adds all light.
Writes kor-3/art/living.png, living_n.png and living.json. Run: python3 living.py [--sheet contact-sheet.png]"""
import json, math, os, sys
import kit
import round3 as R3
from kit import *
from props import *
from PIL import Image

Cv.shadow = lambda s, *a, **k: None          # shadows are drawn by the app
KEY, M, WALL = R3.KEY, 24, 142               # M = art pixels drawn beyond each screen edge, WALL = where the floor starts
SPR, EMIT, TOP = {}, {}, {}                  # name -> canvas, glowing colours, rectangles that face up

def spr(name, w, h, fn, emit=(), top=()):
    cv = Cv(w, h, KEY); fn(cv); SPR[name] = cv.im; EMIT[name] = {rgb(c) for c in emit}; TOP[name] = top

# ---------- the Kantin ----------
WINDOWS = [(9, 64, 42, 52), (167, 64, 42, 52)]
def wall(cv):
    bricks(cv, 0, 0, cv.w, 140, '#c98a70', '#7d4a4c'); cv.r(0, 128, cv.w, 14, '#8a5540'); cv.r(0, 128, cv.w, 1, '#e0a878'); cv.r(0, 141, cv.w, 1, O)
    for x, y, w, h in WINDOWS: cv.r(M + x, y, w, h, KEY)
def floor(cv):
    planks(cv, 0, 0, cv.w, cv.h, ('#bd8358', '#c98f64', '#b07850'), '#85523f', '#e0aa78')
    x, y = M + 84, 228 - WALL
    cv.box(x, y, 124, 58, '#8a4668', O); cv.box(x + 3, y + 3, 118, 52, '#b45f7c', '#f2b934'); cv.box(x + 8, y + 8, 108, 42, '#9c4c70', '#6b3a60')
    for i in range(8): cv.sprite(['..a..', '.aba.', 'abbba', '.aba.', '..a..'], {'a': '#e88d5a', 'b': '#ffd76b'}, x + 7 + i * 15, y + 44)
def frame(cv):
    w, h = cv.w, cv.h
    cv.box(5, 5, w - 10, h - 14, '#a5683f', O, '#dda068'); cv.r(9, 9, w - 18, h - 22, O); cv.r(10, 10, w - 20, h - 24, KEY)
    cv.box(2, h - 10, w - 4, 6, '#c08048', O, '#f0b878', '#8a5534')
def mullion(cv):
    cv.r(cv.w // 2 - 1, 0, 3, cv.h, '#7d4d34'); cv.r(cv.w // 2 - 1, 0, 1, cv.h, '#b57a4a'); cv.r(0, 22, cv.w, 3, '#7d4d34'); cv.r(0, 22, cv.w, 1, '#b57a4a')
def curtain(cv):
    for x in range(2, cv.w - 2):
        for y in range(2, cv.h - 2):
            if x < cv.w - 3 - 4 * math.sin(math.pi * min(1, y / 40)): cv.p(x, y, ('#a33f4a', '#c9555a', '#e0786a', '#c9555a')[(x + y // 14) % 4])
    cv.r(2, cv.h - 5, 9, 1, '#f2b934'); cv.r(1, 34, 8, 2, '#f2b934')
def hood(cv): cv.sprite(['....oooooooooooooooooooo....'] + ['....ohssssssssssssssssSo....'] * 10 + ['...ohsssssssssssssssssSSo...', '..ohssssssssssssssssssSSSo..', '.ohsssssssssssssssssssSSSSo.', 'oooooooooooooooooooooooooooo'], {'o': O, 'h': '#f0d9a0', 's': '#c08a4a', 'S': '#7f4f3a'}, 1, 1)
def stove(cv):
    cv.box(1, 12, 32, 38, '#7a7392', O, '#aaa4c4', '#4b4462'); cv.box(6, 24, 22, 17, '#2a2038', '#aaa4c4'); cv.r(8, 28, 18, 11, '#3a1830')
    cv.box(4, 4, 14, 9, '#8f9dba', O, '#e0e6f2', '#5a6688'); cv.r(2, 6, 2, 2, O); cv.r(18, 6, 2, 2, O)
def counter(cv):
    cv.box(3, 14, 140, 38, '#a5654a', O); cv.box(1, 10, 144, 13, '#e8b075', O, '#ffe0b0'); cv.r(2, 19, 142, 3, '#c08048')
    for i in range(5): cv.box(9 + i * 27, 27, 21, 20, '#b8744f', '#6e3d38', '#dd9a68')
    bowl(cv, 17, 8); mug(cv, 37, 9); bowl(cv, 109, 8, '#e8574a'); cv.box(53, 6, 14, 8, '#f0c060', O, '#ffe9a0'); [cv.r(55 + i * 4, 7, 1, 4, '#b87422') for i in range(3)]
    cv.box(123, 1, 14, 13, '#6a9ad0', O, '#b5dcf5'); cv.r(125, 4, 10, 3, '#1d2a55'); [cv.r(125 + i * 3, 9, 2, 1, '#ffe08a') for i in range(3)]
def board(cv):
    cv.d.polygon([(4, 27), (7, 2), (20, 2), (23, 27)], fill='#a5683f', outline=O); cv.d.polygon([(7, 24), (9, 5), (18, 5), (20, 24)], fill='#35554e', outline=O)
    for i, (a, c) in enumerate(((7, '#e8f5d0'), (5, '#ffd0a0'), (7, '#a6f0ff'))): cv.r(10, 9 + i * 5, a, 1, c)
def lampspr(cv): lamp(cv, 9, 76, 0)
def leaves(cv):   # a big plant in front of everything, at the edge of the view
    G = ['#173a3c', '#1f4d45', '#2f7a52', '#57a957']
    for a, b, r in ((40, 60, 12), (26, 48, 11), (44, 40, 13), (30, 30, 10), (46, 20, 11), (36, 12, 8)): cv.ball(a, b, r, r * .8, G, '#122c30', .1, a)

spr('wall', 220 + 2 * M, WALL, wall); spr('floor', 220 + 2 * M, 250, floor)
spr('frame', 60, 72, frame, top=[(2, 62, 56, 2)]); spr('mullion', 46, 56, mullion); spr('curtain', 18, 62, curtain)
spr('hood', 30, 17, hood); spr('stove', 34, 51, stove, top=[(1, 12, 32, 3)])
spr('shelf1', 62, 16, lambda cv: shelf(cv, 2, 10, 58, ['#e8574a', '#f2b934', '#5fbf5a', '#8d7bd0', '#f4efe6', '#e0885a']))
spr('shelf2', 62, 16, lambda cv: shelf(cv, 2, 10, 58, ['#5fc0cf', '#c75a8f', '#f7a558', '#6a9c58', '#e8574a', '#f2b934']))
spr('counter', 147, 53, counter, emit=['#ffe08a'], top=[(2, 11, 142, 8)])
spr('stool', 22, 18, lambda cv: (cv.box(9, 7, 3, 10, '#7a7392', O), cv.ball(10, 6, 8, 5, ['#8d2a3c', '#e8574a', '#ff9a7a'])), top=[(4, 2, 13, 4)])
spr('table', 42, 30, lambda cv: table(cv, 2, 2), top=[(3, 3, 36, 11)])
spr('plant', 30, 36, lambda cv: plant(cv, 14, 33)); spr('board', 28, 30, board)
spr('lamp', 18, 86, lampspr, emit=['#ffdf7a', '#fffbe0']); spr('leaves', 60, 76, leaves)
spr('boop', 26, 26, lambda cv: cv.im.paste(R3.boop(7).im, (0, 0)), emit=['#d9603a', '#ee8440', '#ffa94d', '#ffc862', '#ffe08a', '#fff6c8'])
spr('candle', 5, 9, lambda cv: (cv.r(1, 4, 3, 5, '#fff3d8'), cv.r(3, 5, 1, 4, '#d8c4a0'), cv.r(2, 1, 1, 3, '#ffc24a'), cv.p(2, 2, '#fffbe0')), emit=['#ffc24a', '#fffbe0'])
spr('cup', 8, 8, lambda cv: mug(cv, 0, 1)); spr('ladle', 5, 12, lambda cv: (cv.r(2, 0, 1, 10, '#cfd6e6'), cv.r(3, 0, 1, 10, O), cv.r(1, 9, 4, 3, '#8d87a8')))

# ---------- the cast: idle and walk frames ----------
F, B, SD = kit.BODY_F, kit.BODY_B, kit.BODY_S
def half_up(rows, left, n=1):
    """one leg lifted: that half of the leg rows moves up"""
    legs = rows[6:]; out = []
    for j in range(6):
        src = legs[j + n] if j + n < 6 and j >= 1 else (legs[j] if j < 1 else '.' * 16)
        out.append(src[:8] + legs[j][8:] if left else legs[j][:8] + src[8:])
    return rows[:6] + out
STAND_S = SD[:6] + ['....opppppPo....', '.....opppPPo....', '.....oppPPo.....', '.....offfFo.....', '.....offffFo....', '.....ooooooo....']
STEP_S = SD[:6] + ['....oppppPPo....', '...oPPPoppPo....', '..oPPPo.oppPo...', '..oFFo..offFo...', '..oFFFo.offffo..', '..ooooo.oooooo..']
ARM_F = ['...oocaaaacoooso', '..occcaaaaccosSo', '.ocCccaaaaccccCo', '.ocCccaaaaccCoo.', '.osoccaaaaccoo..', '.osobbbbbbbboo..'] + F[6:]
ARM_B = ['...ooccccccoooso', '..occcccccccosSo', '.ocCccccccccccCo', '.ocCcccccccCCoo.', '.osocccccccCoo..', '.osobbbbbbbboo..'] + B[6:]
def shut(head, side=False):
    rows = [r.replace('e', 's') for r in head]; k = max(j for j, r in enumerate(head) if 'e' in r)
    rows[k] = ''.join('H' if c == 'e' else c for c in head[k]); return rows
def squash(body): return body[:6] + body[7:]          # breathing in place: the body sinks one pixel, the feet stay
FRAMES = {   # name: (facing, head, body, pixels down)
    'f0': ('f', kit.HEAD_F, F, 0), 'f1': ('f', kit.HEAD_F, squash(F), 1), 'fb': ('f', shut(kit.HEAD_F), F, 0),
    'fw1': ('f', kit.HEAD_F, half_up(F, True), 0), 'fw2': ('f', kit.HEAD_F, half_up(F, False), 0), 'fu': ('f', kit.HEAD_F, ARM_F, 0),
    'b0': ('b', kit.HEAD_B, B, 0), 'b1': ('b', kit.HEAD_B, squash(B), 1), 'bw1': ('b', kit.HEAD_B, half_up(B, True), 0),
    'bw2': ('b', kit.HEAD_B, half_up(B, False), 0), 'bu': ('b', kit.HEAD_B, ARM_B, 0),
    's0': ('s', kit.HEAD_S, STAND_S, 0), 's1': ('s', kit.HEAD_S, squash(STAND_S), 1), 'sb': ('s', shut(kit.HEAD_S), STAND_S, 0),
    'sw1': ('s', kit.HEAD_S, squash(SD), 1), 'sw2': ('s', kit.HEAD_S, squash(STEP_S), 1)}
def person_frame(p, hat, face, head, body, down):
    keep = (kit.HEAD_F, kit.BODY_F, kit.HEAD_B, kit.BODY_B, kit.HEAD_S, kit.BODY_S)
    setattr(kit, 'HEAD_' + face.upper(), head); setattr(kit, 'BODY_' + face.upper(), body)
    cv = Cv(24, 36, KEY); R3.person(cv, 4, 11 + down, p, face, hat, False, False)
    kit.HEAD_F, kit.BODY_F, kit.HEAD_B, kit.BODY_B, kit.HEAD_S, kit.BODY_S = keep
    return cv.im
for who, p, hat in R3.CAST:
    for f, spec in FRAMES.items():
        n = f'{who}_{f}'; SPR[n] = person_frame(p, hat, *spec); EMIT[n] = set(); TOP[n] = ()

# ---------- surface map and atlas ----------
def surface(im, emit, top, flat):
    """rgb = which way the pixel faces (right, up, towards you), alpha = how much it glows by itself"""
    w, h = im.size; px = im.load(); key = rgb(KEY)
    solid = [[px[x, y] != key for x in range(w)] for y in range(h)]
    lum = [[sum(px[x, y]) / 765 if solid[y][x] else 0 for x in range(w)] for y in range(h)]
    R = 4
    def edge(x, y):
        for r in range(1, R + 1):
            for a, b in ((r, 0), (-r, 0), (0, r), (0, -r)):
                u, v = x + a, y + b
                if not (0 <= u < w and 0 <= v < h) or not solid[v][u]: return r - 1
        return R
    H = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if solid[y][x]:
                t = 1 if flat else edge(x, y) / R
                H[y][x] = (0 if flat else math.sqrt(1 - (1 - t) ** 2) * 2.4) + lum[y][x] * (2.2 if flat else 1.2)
    out = Image.new('RGBA', (w, h)); o = out.load()
    at = lambda x, y, c: H[y][x] if 0 <= x < w and 0 <= y < h and solid[y][x] else (c if flat else 0)
    for y in range(h):
        for x in range(w):
            if not solid[y][x]: o[x, y] = (128, 128, 255, 0); continue
            c = H[y][x]; nx = (at(x - 1, y, c) - at(x + 1, y, c)) * .5; ny = (at(x, y + 1, c) - at(x, y - 1, c)) * .5; nz = 1.0
            if any(a <= x < a + ww and b <= y < b + hh for a, b, ww, hh in top): nx, ny, nz = nx * .4, 1.0, .35
            n = math.sqrt(nx * nx + ny * ny + nz * nz)
            o[x, y] = tuple(round((v / n * .5 + .5) * 255) for v in (nx, ny, nz)) + (255 if px[x, y] in emit else 1,)
    return out

def build():
    size, pad = 1024, 2
    col, nor, rects = Image.new('RGBA', (size, size)), Image.new('RGBA', (size, size), (128, 128, 255, 0)), {}
    x = y = row = 0
    for n, im in sorted(SPR.items(), key=lambda kv: (-kv[1].height, kv[0])):
        w, h = im.size
        if x + w + pad > size: x, y, row = 0, y + row + pad, 0
        assert y + h <= size, 'atlas full'
        a = im.convert('RGBA'); p = a.load()
        for j in range(h):
            for i in range(w):
                if p[i, j][:3] == rgb(KEY): p[i, j] = (0, 0, 0, 0)
        col.paste(a, (x, y)); nor.paste(surface(im, EMIT[n], TOP[n], n in ('wall', 'floor')), (x, y)); rects[n] = [x, y, w, h]
        x += w + pad; row = max(row, h)
    return col, nor, rects

if __name__ == '__main__':
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'kor-3', 'art')
    col, nor, rects = build()
    col.save(os.path.join(out, 'living.png'), optimize=True); nor.save(os.path.join(out, 'living_n.png'), optimize=True)
    with open(os.path.join(out, 'living.json'), 'w') as f: json.dump({'rects': rects, 'windows': WINDOWS}, f, sort_keys=True)
    if '--sheet' in sys.argv:
        s = Image.new('RGB', (size_w := 24 * len(FRAMES), 36 * len(R3.CAST)), '#6a6078')
        for j, (who, _, _) in enumerate(R3.CAST):
            for i, f in enumerate(FRAMES):
                rx, ry, w, h = rects[f'{who}_{f}']; c = col.crop((rx, ry, rx + w, ry + h)); s.paste(c, (i * 24, j * 36), c)
        s.resize((s.width * 4, s.height * 4), Image.Resampling.NEAREST).save(sys.argv[sys.argv.index('--sheet') + 1])
    print(len(rects), 'pieces')
