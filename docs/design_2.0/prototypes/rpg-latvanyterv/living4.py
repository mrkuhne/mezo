"""Round 4 living world art (mezo-r36n9.247.2 spike): every place cut into pieces in neutral light, like the approved
living Kantin (#166). One atlas per scene: kor-4/art/living_<scene>.png, living_<scene>_n.png, living_<scene>.json.
The app adds all light, weather and movement. Run: python3 living4.py [scene ...]"""
import json, math, os, random, sys
import living as L                      # the Kantin pieces, the cast's frames and the surface map
import round3 as R3
import scenes as S
from kit import *
from props import *
from PIL import Image

KEY, M = R3.KEY, L.M
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'kor-4', 'art')
SC = {}                                   # scene -> {name: (image, emit, top, flat)}
META = {}                                 # scene -> extra data for the app (windows, ...)
CAST = [k for k in L.SPR if '_' in k and k.split('_')[0] in {w for w, _, _ in R3.CAST}]
SHARED = CAST + ['boop', 'cup', 'candle']

def spr(scene, name, w, h, fn, emit=(), top=(), flat=False):
    cv = Cv(w, h, KEY); fn(cv); SC.setdefault(scene, {})[name] = (cv.im, {rgb(c) for c in emit}, top, flat)

GLOW = ['#ffd76b', '#fffbe0', '#ffdf8a', '#ffffff']
G = ['#1f5a4c', '#358a55', '#62b858', '#b5e070']

def lantern_head(cv):                      # only the glass: the post is its own piece, so the light can sit in it
    cv.box(0, 2, 9, 12, '#ffd76b', O, '#fffbe0'); cv.r(-1, 1, 11, 2, O); cv.r(2, 0, 5, 2, O); cv.r(-1, 13, 11, 2, O); cv.r(3, 5, 3, 5, '#ffffff')
def post(cv): cv.r(0, 0, 3, cv.h, O); cv.r(1, 0, 1, cv.h - 1, '#8a6a58')
def window_hole(cv, x, y, w, h): cv.r(x, y, w, h, KEY)
def frame_for(cv, w, h, wood=('#a5683f', '#dda068')):
    cv.box(5, 5, w - 10, h - 14, wood[0], O, wood[1]); cv.r(9, 9, w - 18, h - 22, O); cv.r(10, 10, w - 20, h - 24, KEY)
    cv.box(2, h - 10, w - 4, 6, '#c08048', O, '#f0b878', '#8a5534')
def mullion_for(cv, w, h, c=('#7d4d34', '#b57a4a')):
    cv.r(w // 2 - 1, 0, 3, h, c[0]); cv.r(w // 2 - 1, 0, 1, h, c[1]); cv.r(0, 22, w, 3, c[0]); cv.r(0, 22, w, 1, c[1])
def tree_spr(cv, pine, s):
    x, y = cv.w // 2, cv.h - 2
    cv.box(x - 2, y - 6, 5, 7, '#7a4a38', O)
    if pine:
        for k, r in enumerate((10, 8, 6)):
            for j in range(9):
                q = round(r * (j + 1) / 9); yy = y - 13 - k * 6 + j
                cv.r(x - q, yy, 2 * q + 1, 1, '#2a6a5c' if j > 5 else '#3f9068'); cv.p(x - q, yy, O); cv.p(x + q, yy, O); cv.p(x - q // 2, yy, '#7cc97a')
    else:
        cv.ball(x - 5, y - 11, 7, 6, G, O, .07, s); cv.ball(x + 5, y - 11, 7, 6, G, O, .07, s + 1); cv.ball(x, y - 17, 8, 8, G, O, .07, s + 2)

def grass_field(cv, cols=('#4f7248', '#5f834c', '#779a54'), tuft='#3a5c40', seed=5):
    rnd = random.Random(seed)
    for y in range(cv.h):
        for x in range(cv.w): cv.p(x, y, cols[dith(x, y, .5 + .5 * math.sin(x / 25 + y / 30), 3)])
    for _ in range(cv.w * cv.h // 90): x, y = rnd.randint(0, cv.w), rnd.randint(2, cv.h); cv.p(x, y, tuft); cv.p(x + 1, y - 1, tuft)

# ================= Vaskohó: the gym (inside, one window) =================
V = 'vaskoho'; VW = [(14, 78, 58, 46)]
def v_wall(cv):
    bricks(cv, 0, 0, cv.w, 142, '#4d6a86', '#2a3558', 11); cv.r(0, 130, cv.w, 12, '#2c2a44'); cv.r(0, 130, cv.w, 2, '#f2b934'); cv.r(0, 141, cv.w, 1, O)
    for x, y, w, h in VW: window_hole(cv, M + x, y, w, h)
def v_floor(cv):
    tiles(cv, 0, 0, cv.w, cv.h, '#55566f', '#4b4c66', '#383850'); rnd = random.Random(2)
    [cv.p(rnd.randint(0, cv.w), rnd.randint(0, cv.h), '#777a98') for _ in range(300)]
    x, y = M + 14, 184 - 142                                              # lifting platform, flat in the floor
    cv.box(x, y, 118, 76, '#9b6a45', O, '#e0a565'); planks(cv, x + 3, y + 3, 112, 70, ('#c08a58', '#b57f50', '#cf9a66'), '#8a5a3a', '#f0c890', 9)
    cv.box(x, y, 24, 76, '#3a3a55', O); cv.box(x + 94, y, 24, 76, '#3a3a55', O)
    cv.box(M + 88, 278 - 142, 50, 26, '#3f9a8c', O, '#8ae0c0'); cv.box(M + 92, 282 - 142, 42, 18, '#3f9a8c', '#2a7470')   # mat
spr(V, 'wall', 220 + 2 * M, 142, v_wall, flat=True); spr(V, 'floor', 220 + 2 * M, 250, v_floor, flat=True)
spr(V, 'frame', 58 + 18, 46 + 26, lambda cv: frame_for(cv, cv.w, cv.h, ('#5d7d93', '#a9c9d9')), top=[(2, 62, 70, 2)])
spr(V, 'mullion', 62, 50, lambda cv: mullion_for(cv, 62, 50, ('#3d4f63', '#8fb0c4')))
def v_sign(cv):
    cv.box(0, 0, 54, 34, '#b53a4c', O, '#f07a6a'); S.plate(cv, 14, 20, 5); S.plate(cv, 40, 20, 5); cv.r(14, 19, 27, 2, '#e8ecf5')
    for k in range(3): cv.r(12 + k * 12, 6, 7, 2, '#ffe9a0')
spr(V, 'sign', 54, 34, v_sign)
def v_rack(cv):
    cv.box(0, 0, 64, 52, '#2c2a44', O, '#6a6790')
    for s in range(3):
        cv.r(2, 15 + s * 16, 60, 3, '#8d87a8'); c = ('#e8574a', '#3cb4e8', '#f2b934')[s]
        for k in range(4):
            x, y = 4 + k * 15, 7 + s * 16
            cv.box(x, y, 4, 8, c, O, mix(c, '#fff', .5)); cv.r(x + 4, y + 3, 4, 2, '#e8ecf5'); cv.box(x + 8, y, 4, 8, c, O, mix(c, '#fff', .5))
spr(V, 'rack', 64, 52, v_rack, top=[(1, 1, 62, 3)])
def v_bag(cv):
    cv.r(7, 0, 2, 26, O); cv.grad(1, 26, 15, 38, ['#e8574a', '#b53a4c', '#7a2440']); cv.d.rectangle((0, 25, 16, 64), outline=O); cv.r(1, 34, 15, 3, '#f4efe6'); cv.r(3, 27, 1, 35, '#ff9a8a')
spr(V, 'bag', 17, 66, v_bag)
def v_uprights(cv):
    for x in (0, 60):
        cv.box(x, 2, 6, 76, '#e8574a', O, '#ffb0a0'); [cv.p(x + 3, j, O) for j in range(10, 74, 6)]; cv.box(x - 4 + 4, 76, 14, 5, '#b53a4c', O)
    cv.box(0, 0, 66, 6, '#b53a4c', O, '#ff9a8a')
spr(V, 'uprights', 70, 82, v_uprights, top=[(0, 0, 66, 2)])
def v_bar(cv):
    cv.box(2, 13, 122, 4, '#dfe6f2', O, '#ffffff')
    for x, r in ((8, 14), (15, 11), (114, 14), (107, 11)):
        cv.box(x - 3, 15 - r, 6, r * 2, '#4a4866' if r == 14 else '#3cb4e8', O, '#a9a5c4'); cv.r(x - 2, 15 - r + 2, 1, r * 2 - 4, '#8d87a8' if r == 14 else '#a6f0ff')
spr(V, 'bar', 126, 30, v_bar)
def v_bench(cv): cv.box(0, 0, 56, 12, '#b53a4c', O, '#f07a6a', '#7a2440'); cv.box(5, 12, 5, 10, '#8d87a8', O); cv.box(46, 12, 5, 10, '#8d87a8', O)
spr(V, 'bench', 56, 22, v_bench, top=[(1, 1, 54, 4)])
def v_bell(cv, c): cv.d.ellipse((3, 0, 13, 12), outline=O, width=2); cv.ball(8, 13, 7, 6, [mix(c, '#1b1030', .5), c, mix(c, '#fff', .5)])
for i, c in enumerate(('#3cb4e8', '#f2b934', '#e8574a')): spr(V, f'bell{i}', 16, 20, lambda cv, c=c: v_bell(cv, c))
spr(V, 'plant', 30, 36, lambda cv: plant(cv, 14, 33, seed=3))
def v_lamp(cv):                           # an industrial shade on a long wire
    cv.r(10, 0, 1, 70, O); cv.sprite(['....oooooooooooo....', '...osssssssssssSo...', '..osssssssssssssSo..', '.osssssssssssssssSo.', 'oooooooooooooooooooo', '...yyyyYYYYYYyyyy...', '.....yyyyyyyyyy.....'],
                                     {'o': O, 's': '#5a6a88', 'S': '#33405a', 'y': '#e8f4ff', 'Y': '#ffffff'}, 0, 70)
spr(V, 'lamp', 21, 77, v_lamp, emit=['#e8f4ff', '#ffffff'])
META[V] = {'windows': VW}

# ================= Otthon: home (inside, one window with curtains) =================
H_ = 'otthon'; HW = [(74, 74, 70, 50)]
def h_wall(cv):
    cv.r(0, 0, cv.w, 142, '#5b5a9a')
    for i in range(0, cv.w, 14): cv.r(i, 0, 7, 130, '#6564a6')
    for j in range(20, 120, 18):
        for i in range(4 + (j // 18 % 2) * 14, cv.w, 28): cv.sprite(['.a.', 'aba', '.a.'], {'a': '#8f8ed0', 'b': '#ffe9a0'}, i, j)
    cv.r(0, 130, cv.w, 12, '#3d2f55'); cv.r(0, 130, cv.w, 1, '#9a83b8'); cv.r(0, 141, cv.w, 1, O)
    for x, y, w, h in HW: window_hole(cv, M + x, y, w, h)
def h_floor(cv):
    planks(cv, 0, 0, cv.w, cv.h, ('#80536a', '#8d5f72', '#755062'), '#4d3150', '#b5859a', 8)
    cx, cy = M + 96, 262 - 142                                           # the star rug
    cv.ball(cx, cy, 78, 50, ['#4a3f88', '#5d52a5', '#6b60b5'], O); cv.ball(cx, cy, 66, 41, ['#5348a0', '#6b60b5'], '#ffd34d'); cv.ball(cx, cy, 58, 35, ['#40387a', '#4f458f', '#5d52a5'], None)
    for a in range(12): t = a * math.pi / 6; star(cv, round(cx - 3 + 47 * math.cos(t)), round(cy - 3 + 27 * math.sin(t)), '#9a8fe0')
spr(H_, 'wall', 220 + 2 * M, 142, h_wall, flat=True); spr(H_, 'floor', 220 + 2 * M, 250, h_floor, flat=True)
spr(H_, 'frame', 88, 76, lambda cv: frame_for(cv, 88, 76), top=[(2, 66, 84, 2)])
spr(H_, 'mullion', 74, 54, lambda cv: mullion_for(cv, 74, 54))
spr(H_, 'curtain', 18, 70, L.curtain)
def h_rail(cv): cv.box(0, 1, 108, 5, '#c98a55', O, '#f0b878'); cv.ball(2, 3, 3, 3, ['#b87422', '#ffd34d']); cv.ball(105, 3, 3, 3, ['#b87422', '#ffd34d'])
spr(H_, 'rail', 110, 8, h_rail)
def h_books(cv):
    cv.box(0, 0, 44, 70, '#7a4a38', O, '#c98a55')
    for s in range(3):
        yy = 5 + s * 21; cv.r(4, yy, 36, 17, '#38233a'); x = 5
        for k in range(6):
            hh = 11 + (k * 7 + s * 3) % 5; c = ('#e8574a', '#f2b934', '#5fc0cf', '#8d7bd0', '#6a9c58', '#f4efe6')[(k + s * 2) % 6]
            cv.box(x, yy + 17 - hh, 5, hh, c, O, mix(c, '#ffffff', .4)); x += 6
spr(H_, 'books', 44, 70, h_books, top=[(1, 1, 42, 2)])
def h_desk(cv):
    cv.box(2, 4, 46, 34, '#8a5534', O); cv.box(0, 0, 50, 12, '#c9854e', O, '#f0b878'); cv.box(6, 17, 17, 14, '#a5673f', '#5e3030', '#cf8a58'); cv.box(27, 17, 17, 14, '#a5673f', '#5e3030', '#cf8a58')
    cv.r(13, 23, 3, 2, '#ffd34d'); cv.r(34, 23, 3, 2, '#ffd34d'); cv.box(24, -1 + 1, 18, 8, '#f4efe6', O); cv.r(33, 0, 1, 8, O)
spr(H_, 'desk', 50, 38, h_desk, top=[(1, 1, 48, 5)])
def h_dlamp(cv): cv.r(5, 4, 2, 14, O); cv.sprite(['..oooooo..', '.oyyyyyyo.', 'oyyYYYYyyo', 'oooooooooo'], {'o': O, 'y': '#ffb84d', 'Y': '#fff3c0'}, 1, 0)
spr(H_, 'dlamp', 12, 18, h_dlamp, emit=['#ffb84d', '#fff3c0'])
def h_bed(cv):
    cv.box(0, 0, 74, 30, '#8a5534', O, '#e0a565'); cv.box(5, 5, 64, 18, '#b0723f', '#5e3030'); star(cv, 33, 10)
    cv.box(2, 22, 70, 84, '#f4efe6', O); cv.box(13, 24, 48, 22, '#ffffff', '#a9a5c4', None, '#cfc6e6'); cv.box(2, 48, 70, 58, '#3f7fb8', O); cv.r(3, 49, 68, 7, '#f4efe6'); cv.r(3, 55, 68, 1, '#a9c9e0')
    for j in range(4):
        for i in range(5): cv.sprite(['..a..', '.aaa.', 'aaaaa', '.aaa.', '..a..'], {'a': '#6bb0dd' if (i + j) % 2 else '#346aa0'}, 7 + i * 13, 60 + j * 11)
    cv.box(0, 102, 74, 10, '#8a5534', O, '#e0a565')
spr(H_, 'bed', 74, 112, h_bed, top=[(2, 24, 70, 80)])
def h_cat(cv, k):
    cv.ball(13, 9 - k, 10, 6, ['#a3472c', '#d9713b', '#f7a558']); cv.ball(5, 5, 5, 5, ['#a3472c', '#d9713b', '#f7a558']); cv.sprite(['o...o', 'oo.oo'], {'o': O}, 3, -1)
    cv.r(2, 6, 2, 1, O) if k == 0 else cv.r(2, 5, 2, 2, '#241a33'); cv.r(6, 6, 2, 1, O) if k == 0 else cv.r(6, 5, 2, 2, '#241a33')
    cv.r(20, 9, 4, 2, '#d9713b')
spr(H_, 'cat0', 25, 16, lambda cv: h_cat(cv, 0)); spr(H_, 'cat1', 25, 16, lambda cv: h_cat(cv, 1))
spr(H_, 'plant', 30, 36, lambda cv: plant(cv, 14, 33, seed=6))
def h_nightl(cv): cv.box(0, 0, 24, 16, '#b0723f', O, '#e0a565'); cv.box(9, 6, 6, 4, '#ffd34d', O)
spr(H_, 'nightlight', 24, 16, h_nightl, emit=['#ffd34d'], top=[(1, 1, 22, 3)])
META[H_] = {'windows': HW}

# ================= Hajnaltorony: the tower (inside, one tall arched window) =================
T = 'torony'; TW = [(64, 44, 93, 99)]
def t_wall(cv):
    rnd = random.Random(5)
    for j in range(0, 150, 14):
        for i in range(-10 + (j // 14 % 2) * 12, cv.w, 24): cv.box(i, j, 24, 14, mix('#7f7096', '#b09ac0', rnd.uniform(0, .4)), '#4a3a62', '#a595b8')
    cv.r(0, 142, cv.w, 8, '#3d2f55'); cv.r(0, 142, cv.w, 1, '#b5a5c8'); cv.r(0, 149, cv.w, 1, O)
    x0, y0, w, h = TW[0]; x0 += M
    cv.d.ellipse((x0 - 6, y0 - 8, x0 + w + 6, y0 + 96), fill='#5d4c78', outline=O); cv.box(x0 - 6, y0 + 44, w + 12, h - 40, '#5d4c78', O)
    for y in range(y0, y0 + h):
        for x in range(x0, x0 + w):
            if y > y0 + 44 or (x - x0 - w / 2) ** 2 + (y - y0 - 46) ** 2 < 46 ** 2: cv.p(x, y, KEY)
spr(T, 'wall', 220 + 2 * M, 150, t_wall, flat=True)
spr(T, 'floor', 220 + 2 * M, 250, lambda cv: tiles(cv, 0, 0, cv.w, cv.h, '#7a6a80', '#6c5d74', '#4a3c58', 18), flat=True)
def t_mull(cv):
    cv.r(45, 0, 3, 99, '#5d4c78'); cv.r(45, 0, 1, 99, '#8d7ab0'); cv.r(0, 52, 93, 3, '#5d4c78'); cv.r(0, 52, 93, 1, '#8d7ab0')
spr(T, 'mullion', 93, 99, t_mull)
spr(T, 'sill', 117, 8, lambda cv: cv.box(0, 0, 117, 8, '#b5a5c8', O, '#e0d5ee'), top=[(1, 1, 115, 3)])
def t_shelf(cv):
    cv.box(0, 0, 40, 80, '#7a4a38', O, '#c98a55')
    for s in range(3):
        cv.r(4, 5 + s * 25, 32, 20, '#38233a')
        for k in range(4): cv.ball(9 + k * 8, 18 + s * 25, 4, 4, ['#b58a5a', '#f0d9a0', '#fff6d8'], O); cv.ball(9 + k * 8, 18 + s * 25, 1.4, 1.4, ['#8a5a33'], None)
spr(T, 'shelf', 40, 80, t_shelf, top=[(1, 1, 38, 2)])
def t_table(cv):
    cv.box(54, 30, 17, 32, '#6b4632', O); cv.ball(62, 24, 62, 24, ['#8a5534', '#b0723f', '#d99a5f']); cv.ball(62, 21, 58, 21, ['#b0723f', '#c98a55', '#e0a565'], '#6b3c2b')
    cv.d.polygon([(24, 14), (90, 8), (102, 28), (30, 36)], fill='#f7e6bd', outline='#8a5a33')
    pts = [(34, 30), (46, 22), (60, 26), (74, 16), (88, 20), (90, 14)]
    for (a, b), (c, d) in zip(pts, pts[1:]): cv.d.line((a, b, c, d), fill='#c8503f')
    for a, b in pts[:3]: cv.ball(a, b, 2, 2, ['#57a957', '#b5e070'])
    cv.ball(74, 16, 2, 2, ['#f5b23e', '#fff0a8']); cv.sprite(['oaa', 'oaa', 'o..', 'o..'], {'o': O, 'a': '#e84a55'}, 89, 9)
spr(T, 'table', 125, 64, t_table, top=[(6, 2, 112, 40)])
spr(T, 'candle', 6, 14, lambda cv: (cv.box(0, 4, 6, 10, '#f4efe6', O), cv.ball(3, 2, 2, 3, ['#ff8a3a', '#ffe08a'], None)), emit=['#ff8a3a', '#ffe08a'])
def t_globe(cv): cv.ball(14, 14, 14, 14, ['#274f8f', '#3f78b5', '#6fb0d8', '#e8fbff']); cv.ball(10, 11, 5, 4, ['#57a957', '#b5e070'], None); cv.ball(19, 18, 4, 3, ['#57a957'], None); cv.box(8, 28, 13, 4, '#b0723f', O); cv.r(13, 31, 3, 8, '#6b4632'); cv.box(6, 38, 17, 4, '#8a5534', O)
spr(T, 'globe', 29, 42, t_globe)
def t_scrolls(cv): cv.box(0, 12, 18, 24, '#8a5534', O, '#c98a55'); [cv.box(3 + k * 4, k * 2, 4, 14, '#f0d9a0', O) for k in range(3)]
spr(T, 'scrolls', 18, 36, t_scrolls)
META[T] = {'windows': TW}

# ================= Homokpálya: the beach court (outside) =================
P = 'palya'
def p_floor(cv):
    for y in range(cv.h):
        for x in range(cv.w): cv.p(x, y, ('#d9a05f', '#e8b870', '#f5cc88')[dith(x, y, .5 + .4 * math.sin(x / 19 + y / 11), 3)])
    cv.d.polygon([(M + 22, 16), (M + 198, 16), (M + 214, 86), (M + 6, 86)], outline='#fff6e0', width=2)
    cv.r(M + 16, 48, 190, 1, '#fff6e0')
    rnd = random.Random(4); [cv.p(rnd.randint(0, cv.w), rnd.randint(0, cv.h), '#c48a50') for _ in range(400)]
spr(P, 'floor', 220 + 2 * M, 320, p_floor, flat=True)
def p_sea(cv):
    for y in range(cv.h):
        for x in range(cv.w): cv.p(x, y, ('#2f6f9a', '#3f8ab5', '#62b0d0', '#9ad0e0')[dith(x, y, y / cv.h * .8 + .1 * math.sin(x / 9), 4)])
    cv.r(0, cv.h - 2, cv.w, 2, '#f0e0c0')
spr(P, 'sea', 220 + 2 * M, 12, p_sea, flat=True)
def p_net(cv):
    for x in (0, 196): cv.box(x, 0, 5, 74, '#e8574a', O, '#ffb0a0')
    for j in range(8, 34, 5): cv.r(3, j, 194, 1, '#fff6e0')
    for i in range(5, 196, 5): cv.r(i, 8, 1, 26, '#e8dcc8')
    cv.r(3, 6, 194, 3, '#ffffff'); cv.r(3, 33, 194, 2, '#f2b934')
spr(P, 'net', 201, 74, p_net)
spr(P, 'ball', 9, 9, lambda cv: cv.ball(4, 4, 4, 4, ['#d98a3a', '#ffd34d', '#fff6c0']))
def p_towel(cv): cv.box(0, 0, 30, 14, '#3f9a7a', O, '#8ae0c0'); [cv.r(1, 3 + k * 4, 28, 1, '#fff3d8') for k in range(3)]
spr(P, 'towel', 30, 14, p_towel, flat=True)
def p_umbrella(cv):
    cv.r(19, 10, 2, 44, O); cv.r(20, 10, 1, 43, '#e0d0b0')
    for j in range(12):
        q = round(4 + j * 1.5)
        for x in range(20 - q, 20 + q): cv.p(x, j, ('#e8574a' if (x // 5) % 2 else '#fff3d8'))
        cv.p(20 - q, j, O); cv.p(20 + q - 1, j, O)
    cv.r(2, 12, 37, 1, O)
spr(P, 'umbrella', 40, 54, p_umbrella, top=[(3, 0, 34, 12)])
spr(P, 'torch', 9, 30, lambda cv: (cv.r(3, 6, 3, 24, O), cv.r(4, 6, 1, 23, '#8a6a58'), cv.box(1, 0, 7, 7, '#ffb84d', O, '#fff3c0')), emit=['#ffb84d', '#fff3c0'])
spr(P, 'pine', 24, 40, lambda cv: tree_spr(cv, True, 1)); spr(P, 'tree', 26, 30, lambda cv: tree_spr(cv, False, 3))
META[P] = {'windows': []}

# ================= Kert: the garden (outside) =================
K = 'kert'
def k_floor(cv):
    grass_field(cv)
    for y in range(28, cv.h):
        c = M + 110 + 16 * math.sin((y + 142) / 30); cv.r(round(c - 13), y, 26, 1, '#c9985f'); cv.r(round(c - 11), y, 22, 1, '#e6bd80')
        for x in range(round(c - 11), round(c + 11)):
            if (x * 7 + y * 13) % 23 == 0: cv.p(x, y, '#b5804f')
    cv.ball(M + 44, 110, 36, 20, ['#766c98', '#b5acd0'], O); cv.ball(M + 44, 110, 31, 16, ['#274f8f', '#3f78b5', '#6fb0d8', '#9ad0e0'], O)
    cv.ball(M + 34, 114, 5, 2, ['#2f7a52', '#7cc97a'], None); cv.ball(M + 56, 105, 4, 2, ['#2f7a52', '#7cc97a'], None)
spr(K, 'floor', 220 + 2 * M, 320, k_floor, flat=True)
def k_hedge(cv):
    for x in range(0, cv.w, 9): cv.ball(x, 9, 9, 9, ['#1f4a44', '#2f6a4c', '#4f9250'], O, .06, x)
spr(K, 'hedge', 220 + 2 * M, 18, k_hedge)
def k_bed(cv, n, seed):
    cv.box(0, 0, n * 6 + 8, 24, '#5a3c38', O, '#8a5f4a')
    for j in range(3):
        for i in range(n): R3.flower(cv, 5 + i * 6, 8 + j * 7, ('#ff9ab5', '#ffe08a', '#b5a0ff', '#ff8a6a', '#ffffff')[(i * 2 + j + seed) % 5], i + j)
for n, (cnt, s) in enumerate(((10, 0), (11, 1), (12, 2))): spr(K, f'bed{n}', cnt * 6 + 8, 24, lambda cv, cnt=cnt, s=s: k_bed(cv, cnt, s), top=[(1, 1, cnt * 6 + 6, 20)])
def k_pergola(cv):
    for a in (10, 88): cv.box(a, 14, 6, 78, '#8a5534', O, '#c98a55')
    cv.box(0, 6, 104, 7, '#b0723f', O, '#e0a565'); [cv.box(6 + k * 14, 0, 5, 16, '#a5673f', O, '#d99a5f') for k in range(7)]
    for k in range(13):
        cv.ball(4 + k * 8, 14 + 3 * math.sin(k * 1.7), 6, 5, G, O, .06, k)
        if k % 2: R3.flower(cv, 4 + k * 8, 21, ('#ff9ab5', '#b5a0ff')[k // 2 % 2], 1)
spr(K, 'pergola', 104, 92, k_pergola, top=[(0, 0, 104, 22)])
def k_bench(cv):
    cv.box(0, 0, 60, 5, '#c9854e', O, '#f0b878'); cv.box(0, 10, 60, 7, '#c9854e', O, '#f0b878'); [cv.box(a, 16, 4, 12, '#6b3c2b', O) for a in (4, 52)]
    cv.box(40, 5, 12, 6, '#a33f4a', O, '#e0786a')
spr(K, 'bench', 60, 28, k_bench, top=[(1, 10, 58, 4)])
spr(K, 'post', 3, 18, post); spr(K, 'lantern', 11, 15, lantern_head, emit=GLOW)
spr(K, 'tree', 26, 30, lambda cv: tree_spr(cv, False, 30)); spr(K, 'tree2', 26, 30, lambda cv: tree_spr(cv, False, 7))
def k_hills(cv):                           # the purple ridges behind the hedge
    for base, amp, c in ((cv.h - 24, 18, '#7a4478'), (cv.h - 6, 10, '#4a2f60')):
        for x in range(cv.w): t = int(base - amp * abs(math.sin(x / 41 + base)) - 2 * math.sin(x / 6)); cv.r(x, t, 1, cv.h - t, c)
spr(K, 'hills', 220 + 2 * M, 44, k_hills, flat=True)
META[K] = {'windows': []}

# ================= Tábortűz: the camp fire (outside) =================
C = 'tabor'
def c_floor(cv):
    grass_field(cv, ('#5f7a45', '#6f8d4a', '#86a552'), '#47643f', 6)
    cx, cy = M + 108, 64                                                   # the burnt patch under the fire
    cv.ball(cx, cy, 30, 11, ['#3a3028', '#4a3a2e', '#5a4632'], None)
spr(C, 'floor', 220 + 2 * M, 320, c_floor, flat=True)
spr(C, 'hills', 220 + 2 * M, 44, k_hills, flat=True)
def c_ring(cv):
    for a in range(9):
        t = a * 2 * math.pi / 9; cv.ball(24 + 22 * math.cos(t), 11 + 9 * math.sin(t), 5, 4, ['#59526f', '#8d87a8', '#c9c2e6'])
    for d in (-1, 1): cv.d.line((24 - 13 * d, 14, 24 + 13 * d, 4), fill=O, width=6); cv.d.line((24 - 12 * d, 14, 24 + 12 * d, 4), fill='#8a5534', width=3)
spr(C, 'ring', 50, 24, c_ring)
def c_log(cv): cv.ball(26, 7, 25, 7, ['#5a3527', '#8a5534', '#b5774a']); cv.ball(4, 7, 5, 6, ['#b5814a', '#f0c890'])
spr(C, 'log', 52, 15, c_log, top=[(2, 0, 48, 4)])
spr(C, 'log2', 52, 15, c_log, top=[(2, 0, 48, 4)])
for k in range(5): spr(C, f'tree{k}', 26, 40 if k % 2 == 0 else 30, lambda cv, k=k: tree_spr(cv, k % 2 == 0, k))
def c_pack(cv): cv.box(2, 4, 16, 18, '#7a5a3a', O, '#b5865a'); cv.box(4, 0, 12, 6, '#5a3a28', O); cv.r(6, 10, 8, 4, '#3f9a7a')
spr(C, 'pack', 20, 22, c_pack)
def c_kettle(cv): cv.ball(7, 8, 7, 6, ['#2c2a44', '#4a4866', '#8d87a8']); cv.d.arc((1, -2, 13, 10), 180, 360, fill=O)
spr(C, 'kettle', 15, 15, c_kettle)
META[C] = {'windows': []}

# ================= Völgy: the valley, seen from above (outside) =================
VY = 'volgy'
def y_floor(cv):
    rnd = random.Random(12); w, h = cv.w, cv.h
    for y in range(h):
        for x in range(w): cv.p(x, y, ('#4f9a58', '#5aa85c', '#68b862')[dith(x, y, .5 + .5 * math.sin(x / 31 + y / 43), 3)])
    for _ in range(520): x, y = rnd.randint(0, w), rnd.randint(0, h); cv.p(x, y, '#377f4c'); cv.p(x + 1, y - 1, '#377f4c'); cv.p(x + 2, y, '#377f4c')
    for _ in range(90):
        x, y = rnd.randint(0, w - 3), rnd.randint(20, h); c = rnd.choice(('#ff9ab5', '#ffe08a', '#ffffff', '#b5a0ff'))
        cv.sprite(['.a.', 'aba', '.a.'], {'a': c, 'b': '#f2a934'}, x, y)
    oy = -138                                                              # village() coordinates start 138 higher
    for y in range(h):                                                     # the river on the right
        c = M + 200 + 10 * math.sin((y - oy) / 24) - max(0, (y - oy) - 320) * .25
        for x in range(round(c - 8), w): cv.p(x, y, ('#274f8f', '#3f78b5', '#6fa0c8')[dith(x, y, .45 + .3 * math.sin(x / 7) * math.sin(y / 5), 3)])
        cv.r(round(c - 11), y, 3, 1, '#f0d9a0'); cv.p(round(c - 8), y, '#ffe0c0')
    def path(pts):
        for col, a1, b1 in (('#b58252', 6, 4), ('#e0b678', 5, 3)):
            for (a, b), (c2, d) in zip(pts, pts[1:]):
                n = max(abs(c2 - a), abs(d - b))
                for k in range(n + 1):
                    x, y = M + a + (c2 - a) * k / n, b + oy + (d - b) * k / n + 1.5 * math.sin(k / 6); cv.d.ellipse((x - a1, y - b1, x + a1, y + b1), fill=col)
    path([(50, 212), (100, 250), (150, 212)]); path([(100, 250), (104, 186), (108, 140)]); path([(100, 250), (100, 330)])
    path([(100, 320), (48, 326)]); path([(100, 320), (148, 326)]); path([(100, 330), (96, 380)]); path([(96, 372), (40, 396)]); path([(96, 372), (150, 398)])
    cv.ball(M + 100, 252 + oy, 18, 12, ['#b58252', '#e0b678'], '#8d5a3f')
    cv.box(M + 14, 376 + oy, 56, 34, '#4a3a38', O); cv.box(M + 17, 379 + oy, 50, 28, '#3f6a42', '#2a4a38')         # garden bed
    for yy in range(372, 428):                                                                                       # the sand court
        for xx in range(122, 188):
            if ((xx - 155) / 34) ** 2 + ((yy - 400) / 28) ** 2 < 1: cv.p(M + xx, yy + oy, ('#d9a868', '#eec484', '#f8d898')[dith(xx, yy, .5, 3)])
    cv.d.polygon([(M + 136, 386 + oy), (M + 174, 386 + oy), (M + 180, 416 + oy), (M + 130, 416 + oy)], outline='#fff6e0')
    cv.ball(M + 34, 448 + oy, 12, 5, ['#3a3028', '#5a4632'], None)                                                    # camp fire patch
spr(VY, 'floor', 220 + 2 * M, 330, y_floor, flat=True)
def y_mountains(cv):
    for mx, my, r in ((34 + M, cv.h, 46), (176 + M, cv.h, 52), (108 + M, cv.h, 68)):
        for j in range(r):
            q = round(j * .95); y = my - r + j
            for x in range(mx - q, mx + q + 1):
                lit = x < mx - q * .15 + 3 * math.sin(j / 3)
                c = ('#b5708a' if lit else '#5d3f70') if j > r * .36 + 3 * math.sin(x / 2) else ('#ffe0c8' if lit else '#b59ac0'); cv.p(x, y, c)
            cv.p(mx - q, y, O); cv.p(mx + q, y, O)
    for x in range(cv.w): t = cv.h - 6 + int(3 * math.sin(x / 11)); cv.r(x, t, 1, 6, '#4f9a58'); cv.p(x, t, '#a5cf70')
spr(VY, 'mountains', 220 + 2 * M, 70, y_mountains, flat=True)
def y_tower(cv):
    cv.box(0, 3, 14, 26, '#8d7bd0', O, '#d0c5ff'); [cv.r(1 + k * 5, 0, 3, 4, '#8d7bd0') for k in range(3)]; cv.r(5, 11, 4, 8, '#ffd34d')
    cv.r(7, -11 + 11, 1, 1, O)
spr(VY, 'tower', 14, 29, y_tower, emit=['#ffd34d'])
spr(VY, 'flag', 9, 15, lambda cv: (cv.r(0, 0, 1, 15, O), cv.sprite(['aaaa..', 'aaaaaa', 'aaaa..'], {'a': '#e84a55'}, 1, 1)))
def y_house(cv, w, roof, wall='#f0d9b0'):
    S.house(cv, 6, 27, w, roof, wall)
for n, (w, roof, wall) in enumerate(((50, '#c8503f', '#f0d9b0'), (48, '#3f6ab5', '#dcd9e6'), (46, '#7a5ab5', '#f0d9b0'))):
    spr(VY, f'house{n}', w + 12, 54, lambda cv, w=w, roof=roof, wall=wall: y_house(cv, w, roof, wall), emit=['#ffe08a', '#fffbe0'], top=[(0, 0, w + 12, 26)])
def y_gym(cv):                              # Vaskohó: a stone hall with an iron sign
    cv.box(0, 18, 46, 28, '#5a6a88', O, '#8d9dba'); cv.d.polygon([(-1, 19), (23, 4), (47, 19)], fill='#3a3a55', outline=O)
    cv.box(18, 30, 11, 16, '#2c2a44', O); cv.box(4, 26, 9, 8, '#ffe08a', O, '#fffbe0'); cv.box(33, 26, 9, 8, '#ffe08a', O, '#fffbe0')
    cv.box(13, 9, 20, 8, '#b53a4c', O); cv.r(16, 12, 14, 2, '#e8ecf5')
spr(VY, 'gym', 47, 46, y_gym, emit=['#ffe08a', '#fffbe0'], top=[(0, 4, 47, 15)])
def y_stall(cv, c):
    [cv.box(a, 6, 2, 28, '#6b3c2b', O) for a in (1, 25)]; cv.box(0, 18, 26, 16, '#a5673f', O, '#e0a565')
    for k in range(5): cv.box(-3 + 3 + k * 5, 0, 6, 10, c if k % 2 == 0 else '#fff3d8', O)
    for k, q in enumerate(('#f2b934', '#e8574a', '#6dbb55', '#f7a558')): cv.ball(5 + k * 6, 17, 3, 3, [mix(q, O, .4), q, mix(q, '#ffffff', .5)])
spr(VY, 'stall0', 28, 34, lambda cv: y_stall(cv, '#e8574a'), top=[(0, 0, 28, 10)]); spr(VY, 'stall1', 28, 34, lambda cv: y_stall(cv, '#3f9a7a'), top=[(0, 0, 28, 10)])
def y_well(cv): cv.ball(11, 9, 11, 8, ['#766c98', '#c9c2e6'], O); cv.ball(11, 8, 8, 5, ['#2f7fc0', '#62bce6', '#e8fbff'], O)
spr(VY, 'well', 23, 18, y_well)
def y_pergola(cv):
    for a in (0, 53): cv.box(a, 4, 4, 26, '#8a5534', O, '#c98a55')
    cv.box(-4 + 4, 0, 57, 5, '#b0723f', O, '#e0a565'); [cv.ball(6 + k * 9, 4, 4, 3, G[:3], O) for k in range(6)]
spr(VY, 'pergola', 57, 30, y_pergola, top=[(0, 0, 57, 6)])
def y_flowers(cv):
    for j in range(3):
        for i in range(8): R3.flower(cv, 3 + i * 6, 9 + j * 7, ('#ff9ab5', '#ffe08a', '#b5a0ff', '#ff8a6a')[(i + j) % 4], i)
spr(VY, 'flowers', 50, 28, y_flowers)
def y_net(cv): cv.r(0, 0, 2, 14, O); cv.r(47, 0, 2, 14, O); [cv.r(2, 1 + k * 3, 45, 1, '#ffffff') for k in range(3)]
spr(VY, 'net', 49, 14, y_net)
spr(VY, 'ball', 7, 7, lambda cv: cv.ball(3, 3, 3, 3, ['#d98a3a', '#ffd34d']))
spr(VY, 'post', 3, 18, post); spr(VY, 'lantern', 11, 15, lantern_head, emit=GLOW)
for k in range(3): spr(VY, f'tree{k}', 26, 30, lambda cv, k=k: tree_spr(cv, False, k * 5)); spr(VY, f'pine{k}', 24, 40, lambda cv, k=k: tree_spr(cv, True, k))
spr(VY, 'ring', 50, 24, c_ring)
META[VY] = {'windows': []}

# ================= build =================
def build(scene):
    pieces = dict(SC.get(scene, {}))
    if scene == 'kantin': pieces = {n: (L.SPR[n], L.EMIT[n], L.TOP[n], n in ('wall', 'floor')) for n in L.SPR}
    for n in SHARED: pieces.setdefault(n, (L.SPR[n], L.EMIT[n], L.TOP[n], False))
    size, pad = 1024, 2
    col, nor, rects = Image.new('RGBA', (size, size)), Image.new('RGBA', (size, size), (128, 128, 255, 0)), {}
    x = y = row = 0
    for n, (im, emit, top, flat) in sorted(pieces.items(), key=lambda kv: (-kv[1][0].height, kv[0])):
        w, h = im.size
        if x + w + pad > size: x, y, row = 0, y + row + pad, 0
        assert y + h <= size, f'{scene}: atlas full'
        a = im.convert('RGBA'); p = a.load()
        for j in range(h):
            for i in range(w):
                if p[i, j][:3] == rgb(KEY): p[i, j] = (0, 0, 0, 0)
        col.paste(a, (x, y)); nor.paste(L.surface(im, emit, top, flat), (x, y)); rects[n] = [x, y, w, h]
        x += w + pad; row = max(row, h)
    col.save(os.path.join(OUT, f'living_{scene}.png'), optimize=True); nor.save(os.path.join(OUT, f'living_{scene}_n.png'), optimize=True)
    meta = {'rects': rects, 'windows': META.get(scene, {}).get('windows', L.WINDOWS if scene == 'kantin' else [])}
    with open(os.path.join(OUT, f'living_{scene}.json'), 'w') as f: json.dump(meta, f, sort_keys=True)
    print(scene, len(rects), 'pieces')

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for s in (sys.argv[1:] or ['kantin'] + list(SC)): build(s)
