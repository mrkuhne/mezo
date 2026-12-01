"""Round 3 art (mezo-r36n9.247.1): clean scenes without any lettering, the cast's sprites and portraits, item pictures.
Writes native-size pixel PNGs to kor-3/art; the SwiftUI prototype scales them with nearest neighbour."""
import os, sys
import kit, props
from kit import *
from props import *

# No lettering, no speech bubbles and no baked companion: the interface is SwiftUI and Boop is an animated overlay.
Cv.text = lambda s, *a, **k: 0

# ---------- the cast ----------
MOCOR = pal('#e8a33c', '#a8632a', '#ffd46a', '#c98a5c', '#9a5f3e', '#35c2b0', '#1d7f86', '#f4efe6', '#f4efe6', '#f4efe6', '#c9bfd2', '#f2b934', '#a5673f')
SZUNYA = pal('#b9b4d8', '#7d78ad', '#e6e2ff', '#f3cfae', '#c99a80', '#3f4a9a', '#2a2f6c', '#6f7cd0', '#ffd66b', '#39407f', '#262a5c', '#8d7bd0', '#5d4c9e')
SZKEPT = pal('#3a3240', '#221c2a', '#66586e', '#e6b894', '#b98868', '#4d6258', '#31433d', '#e9dfc8', '#8a5a33', '#39343f', '#27232d')
DERU, AMBRUS = GUEST, ELDER
BENI, VILMA = CHEF, COACH
_person = kit.person
EXTRA = []   # people a reused scene should also hold; drawn right after the hero, so the scene's light falls on them too
def person(cv, x, y, p, face='f', hat=None, flip=False, sh=True):
    if p is HERO and EXTRA: person(cv, *EXTRA.pop())
    _person(cv, x, y, p, face, hat, flip, sh)
    side = -1 if flip else 1
    if p is ELDER:
        if face == 'f': cv.sprite(['ww......ww', 'wwwooowwww'.replace('o', 'W'), '.wwwwwwww.', '..wwWwww..', '...wwww...'], {'w': '#f4f2fa', 'W': '#c9c6dc'}, x + 3, y + 9)
        else: cv.sprite(['..ww', 'wwww', '.www', '..w.'], {'w': '#f4f2fa'}, x + (9 if side > 0 else 3), y + 9, flip)
        cv.r(x + 1, y + 3, 14, 2, '#5d4230'); cv.box(x + 3, y - 2, 10, 6, '#7a573c', O, '#a5784f'); cv.r(x + 11, y - 5, 1, 5, '#e8574a'); cv.p(x + 12, y - 5, '#ff9a7a')
    if p is MOCOR:
        for i, h in enumerate((2, 4, 3, 5, 3, 4, 2)): cv.r(x + 2 + i * 2, y + 1 - h + 1, 2, h, '#ffd46a' if i % 2 else '#e8a33c'); cv.p(x + 2 + i * 2, y - h + 1, O)
        cv.r(x + 1, y + 5, 14, 2, '#35c2b0'); cv.r(x + 1, y + 5, 14, 1, '#9af0e0')
    if p is SZUNYA:
        cv.r(x + 1, y + 2, 14, 4, '#e6e2ff'); cv.r(x + 1, y + 5, 14, 1, O)
        for j in range(8): w = 14 - j * 1.5; cv.r(round(x + 1 + j * .9), y + 1 - j, round(w), 1, '#4f5cb8' if j % 3 else '#6f7cd0'); cv.p(round(x + 1 + j * .9), y + 1 - j, O); cv.p(round(x + j * .9 + w), y + 1 - j, O)
        cv.ball(x + 13, y - 6, 2, 2, ['#f2b934', '#fff6c0'], O)
    if p is SZKEPT:
        cv.box(x + 2, y - 1, 13, 5, '#5f7a6c', O, '#86a594'); cv.r(x + 1, y + 4, 15, 1, O); cv.r(x + 2, y + 3, 13, 1, '#42584d')
        if face == 'f': [cv.d.rectangle((x + a, y + 7, x + a + 3, y + 10), outline='#e9dfc8') for a in (3, 9)]; cv.r(x + 7, y + 8, 2, 1, '#e9dfc8')
        else: cv.d.rectangle((x + (10 if side > 0 else 2), y + 7, x + (13 if side > 0 else 5), y + 10), outline='#e9dfc8')
    if p is GUEST: cv.p(x + 4, y + 2, '#ffd76b'); cv.p(x + 3, y + 1, '#ff9ab5'); cv.p(x + 5, y + 1, '#ff9ab5'); cv.p(x + 4, y + 0, '#ff9ab5'); cv.p(x + 4, y + 3, '#ff9ab5')
kit.person = person; props.person = person
import scenes as S
import round2 as R
for m in (S, R):
    m.person = person; m.orb = lambda *a, **k: None; m.bubble = lambda *a, **k: None
W, H = 220, 478
KEY = '#ff00fe'

def bust(kind, p):
    """80 x 88 portrait, transparent ground"""
    cv = Cv(80, 88, KEY); cx = 40
    R4 = [p['C'], mix(p['C'], p['c'], .5), p['c'], mix(p['c'], '#ffffff', .3), mix(p['c'], '#ffffff', .5)]
    S4 = [p['S'], mix(p['S'], p['s'], .55), p['s'], mix(p['s'], '#ffffff', .22), mix(p['s'], '#ffffff', .4)]
    H4 = [p['H'], mix(p['H'], p['h'], .6), p['h'], mix(p['h'], p['l'], .6), p['l']]
    # back hair
    if kind == 'deru': cv.ball(cx, 11, 13, 10, H4); cv.ball(cx, 34, 26, 26, H4)
    elif kind == 'vilma': cv.ball(66, 34, 10, 18, H4); cv.ball(68, 48, 6, 12, H4); cv.ball(cx, 33, 25, 24, H4)
    elif kind == 'szunya': cv.ball(cx, 48, 27, 30, H4)
    elif kind == 'ambrus': cv.ball(cx, 40, 25, 22, H4)
    elif kind == 'mocor':
        for a, b in ((17, 22), (25, 13), (36, 9), (47, 10), (57, 15), (64, 25)): cv.ball(a, b, 8, 8, H4)
        cv.ball(cx, 30, 25, 22, H4)
    else: cv.ball(cx, 34, 24, 23, H4)
    # shoulders, neck
    cv.ball(cx, 94, 35, 25, R4); cv.ball(cx, 67, 9, 9, [p['S'], mix(p['S'], p['s'], .4)])
    # head
    for s in (-1, 1): cv.ball(cx + s * 21, 43, 5, 6, S4)
    cv.ball(cx, 41, 21, 22, S4)
    cv.ball(28, 50, 4, 3, [mix(p['s'], '#ef7f70', .5), mix(p['s'], '#ef7f70', .35)], None); cv.ball(52, 50, 4, 3, [mix(p['s'], '#ef7f70', .5), mix(p['s'], '#ef7f70', .35)], None)
    iris = {'beni': '#6b4a2a', 'vilma': '#3a6f9a', 'mocor': '#2a8f86', 'szunya': '#5b5fc0', 'deru': '#8a4fa0', 'ambrus': '#4f7a8a', 'szkept': '#5a6a4a', 'hero': '#4a7a5a'}[kind]
    for n, ex in enumerate((31, 49)):
        if kind == 'szunya':   # half closed
            cv.r(ex - 4, 40, 9, 1, O); cv.r(ex - 3, 41, 7, 3, '#ffffff'); cv.r(ex - 1, 41, 4, 3, iris); cv.p(ex, 42, '#ffffff'); cv.r(ex - 3, 44, 7, 1, mix(p['S'], O, .3)); cv.r(ex - 4, 37, 9, 3, S4[1])
        elif kind == 'ambrus':  # smiling eyes
            cv.sprite(['..ooooo..', '.oo...oo.', 'oo.....oo'], {'o': O}, ex - 4, 41)
        else:
            cv.r(ex - 3, 37, 8, 9, '#ffffff'); cv.r(ex - 4, 36, 9, 2, O); cv.r(ex - 4, 37, 1, 4, O); cv.r(ex - 1, 38, 5, 8, iris); cv.r(ex - 1, 38, 5, 3, mix(iris, O, .6)); cv.r(ex, 40, 2, 4, O); cv.r(ex - 1, 38, 2, 2, '#ffffff'); cv.p(ex + 3, 44, mix(iris, '#ffffff', .5)); cv.r(ex - 2, 46, 6, 1, mix(p['S'], O, .2))
        lift = {'vilma': 0, 'szkept': -3 if n else 1, 'mocor': -2, 'deru': -1}.get(kind, 0)
        if kind != 'szunya': cv.r(ex - 4, 32 + lift, 10, 2, mix(p['H'], O, .25) if kind != 'ambrus' else '#f4f2fa'); cv.p(ex - 5 if n == 0 else ex + 6, 33 + lift + 1, mix(p['H'], O, .25))
        else: cv.r(ex - 3, 34, 8, 1, p['H'])
    cv.r(39, 48, 3, 2, p['S']); cv.p(38, 49, p['S']); cv.p(40, 46, S4[4])
    ln = mix(p['S'], '#6a1f2f', .65)
    if kind in ('mocor', 'hero'): cv.sprite(['o.........o', 'oowwwwwwwoo', '.owwwwwwwo.', '..orrrrro..', '...ooooo...'], {'o': ln, 'w': '#ffffff', 'r': '#e0605a'}, 35, 53)
    elif kind == 'vilma': cv.sprite(['.........oo', 'o......ooo.', '.oooooowwo.', '...ooooo...'], {'o': ln, 'w': '#ffffff'}, 35, 53)
    elif kind == 'szkept': cv.sprite(['.......oo', 'ooooooo..'], {'o': ln}, 36, 55)
    elif kind == 'szunya': cv.sprite(['o.....o', '.ooooo.'], {'o': ln}, 37, 54)
    elif kind == 'deru': cv.sprite(['o.......o', '.ooooooo.', '..rrrrr..'], {'o': ln, 'r': '#e0809a'}, 36, 53)
    # fringe, hats, accessories
    if kind in ('vilma', 'hero', 'szkept', 'mocor'):
        for a, b, c, e in ((22, 25, 9, 8), (33, 20, 11, 8), (46, 20, 12, 8), (57, 26, 7, 8)): cv.ball(a, b, c, e, H4, None)
        cv.r(19, 29, 3, 10, p['h']); cv.r(59, 29, 3, 10, p['h'])
    if kind == 'deru':
        cv.ball(30, 23, 15, 9, H4, None); cv.ball(53, 26, 10, 10, H4, None); cv.r(18, 30, 4, 22, p['h']); cv.r(58, 32, 4, 20, p['H'])
        for a, b in ((20, 21), (27, 15), (35, 11)):
            for u, v in ((-3, 0), (3, 0), (0, -3), (0, 3)): cv.ball(a + u, b + v, 2.4, 2.4, ['#e47fae', '#ffb5cf', '#ffe0ea'], None)
            cv.ball(a, b, 2, 2, ['#f2a934', '#ffe08a'], None)
        for a, b in ((26, 47), (29, 45), (51, 46), (54, 48)): cv.p(a, b, p['S'])
        cv.d.line((18, 74, 40, 84), fill='#ffd0e0', width=2); cv.d.line((62, 74, 40, 84), fill='#ffd0e0', width=2); cv.ball(40, 83, 4, 4, ['#b87422', '#f2b934', '#fff0a0'])
    if kind == 'vilma':
        cv.box(18, 24, 45, 7, '#e8533f', O, '#ff9a6c', '#a33232'); cv.r(26, 26, 10, 3, '#ffd76b'); cv.d.line((30, 72, 40, 80), fill='#2c2a44', width=1); cv.d.line((50, 72, 40, 80), fill='#2c2a44', width=1); cv.box(35, 79, 11, 7, '#cfd6e6', O, '#ffffff', '#8d87a8'); cv.r(43, 81, 3, 3, O)
    if kind == 'mocor':
        cv.box(17, 25, 47, 5, '#35c2b0', O, '#9af0e0'); cv.box(21, 14, 17, 10, '#33507a', O, '#8fd0f0'); cv.box(43, 14, 17, 10, '#33507a', O, '#8fd0f0'); cv.r(38, 17, 5, 2, O); cv.r(23, 16, 5, 2, '#d0f0ff'); cv.r(45, 16, 5, 2, '#d0f0ff')
        cv.r(28, 74, 24, 2, '#f4efe6'); cv.r(36, 80, 3, 8, '#f4efe6'); cv.r(42, 80, 3, 8, '#f4efe6')
    if kind == 'beni':
        for a, r in ((24, 13), (56, 13), (40, 16)): cv.ball(a, 12, r, 11, ['#a99cc0', '#cfc4dc', '#efe8f2', '#fffdf6', '#ffffff'])
        cv.box(18, 17, 45, 13, '#fffdf6', O, '#ffffff', '#cfc6d6'); [cv.r(i, 20, 1, 8, '#cfc6d6') for i in range(23, 61, 5)]
        cv.r(19, 30, 4, 10, p['h']); cv.r(58, 30, 4, 10, p['h'])
        cv.sprite(['..oooooo...oooooo..', '.ohhhhhhooohhhhhho.', 'ohhllhhhhhhhhhllhho', 'ohhhhhhhhhhhhhhhhho', 'oohhhhho...ohhhhhoo', '.oooooo.....oooooo.'], {'o': p['H'], 'h': p['h'], 'l': p['l']}, 31, 49)
        cv.r(37, 56, 7, 1, ln); cv.ball(31, 75, 8, 6, ['#8d2a3c', '#c93f4a', '#e8574a', '#ff9a7a']); cv.ball(49, 75, 8, 6, ['#8d2a3c', '#c93f4a', '#e8574a', '#ff9a7a']); cv.ball(40, 76, 5, 5, ['#8d2a3c', '#e8574a', '#ff9a7a'])
    if kind == 'szunya':
        cv.r(19, 33, 4, 34, p['h']); cv.r(57, 33, 4, 34, p['H']); C = ['#2a2f6c', '#3f4a9a', '#5563be', '#7f8ce0']
        for k in range(16): t = k / 15; cv.ball(40 + 27 * t * t, 23 - 13 * math.sin(t * 2.4), 22 * (1 - t) + 4, 12 * (1 - t) + 4, C, O if k == 0 else None, 0)
        cv.ball(68, 22, 5, 5, ['#b87422', '#f2b934', '#fff6c0']); cv.box(17, 23, 46, 9, '#e6e2ff', O, '#ffffff', '#a9a5d4')
        for a, b in ((30, 15), (42, 12), (52, 16)): star(cv, a - 3, b - 3, '#ffe08a')
        cv.ball(19, 78, 8, 9, ['#e8743f', '#ffb84d', '#ffe08a', '#fffbe0']); cv.box(13, 68, 13, 3, '#8a5534', O); cv.box(13, 85, 13, 3, '#8a5534', O)
    if kind == 'ambrus':
        B4 = ['#a9a5c4', '#cfcbe0', '#ece9f5', '#ffffff']
        for a, b, c, e in ((40, 69, 14, 15), (27, 59, 9, 12), (53, 59, 9, 12), (40, 60, 15, 8)): cv.ball(a, b, c, e, B4, None)
        for a, b in ((32, 72), (40, 79), (47, 71), (36, 66)): cv.r(a, b, 1, 5, '#bcb7d2')
        cv.ball(33, 53, 8, 3, ['#cfcbe0', '#ffffff'], None); cv.ball(47, 53, 8, 3, ['#cfcbe0', '#ffffff'], None); cv.r(37, 57, 7, 2, '#a84a50')
        cv.ball(40, 28, 33, 6, ['#42301f', '#6a4c34', '#8f6a48']); cv.ball(40, 17, 19, 13, ['#42301f', '#6a4c34', '#8f6a48', '#b58a60']); cv.box(21, 21, 39, 5, '#4f7a4a', O, '#7fb070')
        cv.sprite(['....aa', '...abb', '..abba', '.abba.', '.aba..', 'abba..', 'aba...', 'aa....', 'a.....'], {'a': '#c93f4a', 'b': '#ff8a6a'}, 57, 10)
    if kind == 'szkept':
        cv.ball(40, 20, 25, 12, ['#31433d', '#4d6258', '#688477', '#8fae9f']); cv.ball(36, 28, 27, 4, ['#26342f', '#42584d', '#5f7a6c'])
        for ex in (31, 50): cv.d.ellipse((ex - 8, 33, ex + 7, 48), outline='#f0dfae'); cv.d.ellipse((ex - 7, 34, ex + 6, 47), outline='#a88a50')
        cv.r(39, 39, 3, 1, '#f0dfae'); cv.r(26, 36, 2, 3, '#ffffff'); cv.r(45, 36, 2, 3, '#ffffff')
        cv.d.polygon([(22, 72), (38, 84), (30, 88), (16, 88)], fill='#5f7a6c', outline=O); cv.d.polygon([(58, 72), (42, 84), (50, 88), (64, 88)], fill='#42584d', outline=O); cv.r(38, 78, 5, 9, '#a84a50')
    return cv

def boop(r=30, mood=0):
    n = 2 * r + 12; cv = Cv(n, n, KEY); c = n // 2
    cv.ball(c, c, r, r, ['#d9603a', '#ee8440', '#ffa94d', '#ffc862', '#ffe08a', '#fff6c8'], '#8d3a4c')
    if r < 12:
        cv.r(c - 3, c - 2, 1, 3, O); cv.r(c + 3, c - 2, 1, 3, O); cv.p(c - 1, c + 2, O); cv.p(c, c + 3, O); cv.p(c + 1, c + 2, O); return cv
    e, k = r // 10, r // 3
    for s in (-1, 1):
        cv.r(c + s * k - 2, c - 9, 5, 11, O); cv.r(c + s * k - 2, c - 10, 5, 13, O); cv.r(c + s * k - 1, c - 8, 2, 4, '#ffffff'); cv.p(c + s * k + 1, c - 1, '#a5604f')
        cv.ball(c + s * (k + 6), c + 6, 4, 2, ['#f07a55', '#ff9a70'], None)
    cv.sprite(['oo.......oo', 'ooo.....ooo', '.ooooooooo.', '..orrrrro..', '...ooooo...'], {'o': O, 'r': '#e8604f'}, c - 5, c + 6)
    return cv
def sprite1(p, face, hat=None, flip=False):
    cv = Cv(24, 36, KEY); person(cv, 4, 11, p, face, hat, flip, False); return cv

# ---------- new and cleaned scenes ----------
def grass(cv, y0, cols=('#4f7248', '#5f834c', '#779a54'), seed=5):
    rnd = random.Random(seed)
    for y in range(y0, cv.h):
        for x in range(cv.w): cv.p(x, y, cols[dith(x, y, .5 + .5 * math.sin(x / 25 + y / 30), 3)])
    for _ in range(cv.h): x, y = rnd.randint(0, cv.w), rnd.randint(y0 + 2, cv.h); cv.p(x, y, '#3a5c40'); cv.p(x + 1, y - 1, '#3a5c40')
def lantern(cv, x, y, on=True, post=True):
    if post: cv.shadow(x, y + 1, 5, 2); cv.r(x - 1, y - 18, 3, 19, O); cv.r(x, y - 18, 1, 18, '#8a6a58')
    cv.box(x - 4, y - 29, 9, 12, '#ffd76b' if on else '#4a4560', O, '#fffbe0' if on else '#6a6588'); cv.r(x - 5, y - 30, 11, 2, O); cv.r(x - 2, y - 32, 5, 2, O); cv.r(x - 5, y - 18, 11, 2, O); on and cv.r(x - 1, y - 25, 3, 5, '#ffffff')
def flower(cv, x, y, c, k=0):
    cv.r(x, y - 5, 1, 6, '#2f7a52'); cv.p(x - 1, y - 2, '#57a957'); cv.p(x + 1, y - 3, '#57a957')
    cv.sprite(['.aa.', 'abba', 'abba', '.aa.'] if k % 2 else ['a.a', '.b.', 'a.a'], {'a': c, 'b': '#ffe08a'}, x - 1, y - 8)

def village():
    h = 440; cv = Cv(W, h); rnd = random.Random(12)
    for y in range(h):
        for x in range(W): cv.p(x, y, ('#4f9a58', '#5aa85c', '#68b862')[dith(x, y, .5 + .5 * math.sin(x / 31 + y / 43), 3)])
    for _ in range(420): x, y = rnd.randint(0, W), rnd.randint(60, h); cv.p(x, y, '#377f4c'); cv.p(x + 1, y - 1, '#377f4c'); cv.p(x + 2, y, '#377f4c')
    for _ in range(70): x, y = rnd.randint(0, W - 3), rnd.randint(150, h); c = rnd.choice(('#ff9ab5', '#ffe08a', '#ffffff', '#b5a0ff')); cv.sprite(['.a.', 'aba', '.a.'], {'a': c, 'b': '#f2a934'}, x, y)
    cv.grad(0, 0, W, 140, ['#171433', '#2b1f52', '#57336f', '#a04f78', '#ea7d58', '#ffc070'])
    for _ in range(60): cv.p(rnd.randint(0, W), rnd.randint(0, 66), rnd.choice(('#ffffff', '#cfc0ff', '#8f80c0')))
    for a, b, s in ((24, 92, 4), (36, 90, 5), (48, 93, 4), (178, 84, 5), (190, 87, 4)): cv.ball(a, b, s * 1.9, s * .8, ['#a0557f', '#e88a78'], None)
    for mx, my, r in ((34, 130, 46), (176, 132, 52), (108, 134, 68)):
        for j in range(r):
            q = round(j * .95); y = my - r + j
            for x in range(mx - q, mx + q + 1):
                lit = x < mx - q * .15 + 3 * math.sin(j / 3); c = ('#b5708a' if lit else '#5d3f70') if j > r * .36 + 3 * math.sin(x / 2) else ('#ffe0c8' if lit else '#b59ac0'); cv.p(x, y, c)
            cv.p(mx - q, y, O); cv.p(mx + q, y, O)
    for x in range(W): t = 132 + int(3 * math.sin(x / 11)); cv.r(x, t, 1, 14, '#4f9a58'); cv.p(x, t, '#a5cf70')
    for y in range(138, h):
        c = 200 + 10 * math.sin(y / 24) - max(0, y - 320) * .25
        for x in range(round(c - 8), W): cv.p(x, y, ('#274f8f', '#3f78b5', '#6fa0c8')[dith(x, y, .45 + .3 * math.sin(x / 7) * math.sin(y / 5), 3)])
        cv.r(round(c - 11), y, 3, 1, '#f0d9a0'); cv.p(round(c - 8), y, '#ffe0c0')
    def path(pts):
        for col, a1, b1 in (('#b58252', 6, 4), ('#e0b678', 5, 3)):
            for (a, b), (c, d) in zip(pts, pts[1:]):
                n = max(abs(c - a), abs(d - b))
                for k in range(n + 1): x, y = a + (c - a) * k / n, b + (d - b) * k / n + 1.5 * math.sin(k / 6); cv.d.ellipse((x - a1, y - b1, x + a1, y + b1), fill=col)
    path([(50, 212), (100, 250), (150, 212)]); path([(100, 250), (104, 186), (108, 146)]); path([(106, 170), (34, 160)]); path([(100, 250), (100, 330)])
    path([(100, 320), (48, 326)]); path([(100, 320), (148, 326)]); path([(100, 330), (96, 380)]); path([(96, 372), (40, 396)]); path([(96, 372), (150, 398)])
    cv.ball(100, 252, 18, 12, ['#b58252', '#e0b678'], '#8d5a3f'); cv.ball(100, 250, 11, 8, ['#766c98', '#c9c2e6'], O); cv.ball(100, 249, 8, 5, ['#2f7fc0', '#62bce6', '#e8fbff'], O); cv.r(99, 235, 3, 13, '#a6f0ff'); cv.ball(100, 235, 4, 2, ['#ffffff'], None)
    # observatory on the left hill
    cv.shadow(34, 160, 22, 5); cv.box(17, 138, 34, 22, '#8f89b0', O, '#c9c2e6'); cv.ball(34, 139, 17, 14, ['#31433d', '#4d6258', '#688477', '#a5c4b5']); cv.r(16, 139, 36, 3, '#42584d'); cv.r(16, 142, 36, 1, O); cv.d.polygon([(34, 126), (41, 128), (36, 139), (30, 139)], fill='#171433', outline=O); cv.d.line((34, 135, 46, 121), fill=O, width=5); cv.d.line((34, 135, 45, 122), fill='#e0a565', width=3); cv.box(30, 148, 9, 12, '#7a4a38', O); cv.box(20, 147, 7, 7, '#ffd76b', O); cv.box(42, 147, 7, 7, '#ffd76b', O)
    S.house(cv, 24, 184, 50, '#c8503f'); S.house(cv, 126, 184, 48, '#3f6ab5', '#dcd9e6'); S.house(cv, 22, 302, 46, '#7a5ab5')
    # market stalls
    for x, c in ((120, '#e8574a'), (148, '#3f9a7a')):
        cv.shadow(x + 13, 330, 16, 4); cv.box(x, 312, 26, 16, '#a5673f', O, '#e0a565'); [cv.box(x - 1, 300, 2, 28, '#6b3c2b', O) for x in (x + 1, x + 25)]
        for k in range(5): cv.box(x - 3 + k * 6, 294, 7, 10, c if k % 2 == 0 else '#fff3d8', O)
        for k, q in enumerate(('#f2b934', '#e8574a', '#6dbb55', '#f7a558')): cv.ball(x + 5 + k * 6, 311, 3, 3, [mix(q, O, .4), q, mix(q, '#ffffff', .5)])
    # garden
    cv.box(14, 376, 56, 34, '#4a3a38', O); cv.box(17, 379, 50, 28, '#3f6a42', '#2a4a38')
    for j in range(3):
        for i in range(8): flower(cv, 22 + i * 6, 391 + j * 7, ('#ff9ab5', '#ffe08a', '#b5a0ff', '#ff8a6a')[(i + j) % 4], i)
    for a in (14, 67): cv.box(a, 358, 4, 26, '#8a5534', O, '#c98a55')
    cv.box(10, 354, 65, 5, '#b0723f', O, '#e0a565'); [cv.ball(16 + k * 10, 358, 4, 3, ['#1f5a4c', '#358a55', '#8ccf68'], O) for k in range(6)]
    # beach court
    for y in range(372, 428):
        for x in range(122, 188):
            if ((x - 155) / 34) ** 2 + ((y - 400) / 28) ** 2 < 1: cv.p(x, y, ('#d9a868', '#eec484', '#f8d898')[dith(x, y, .5, 3)])
    cv.d.polygon([(136, 386), (174, 386), (180, 416), (130, 416)], outline='#fff6e0'); cv.r(131, 390, 2, 14, O); cv.r(178, 390, 2, 14, O); [cv.r(133, 391 + k * 3, 45, 1, '#ffffff') for k in range(3)]; cv.ball(164, 384, 3, 3, ['#d98a3a', '#ffe08a'])
    for k, (a, b, p) in enumerate(((66, 160, 1), (92, 172, 1), (124, 160, 1), (150, 158, 1), (170, 162, 1), (12, 236, 0), (82, 208, 0), (12, 288, 0), (80, 292, 1), (176, 290, 1), (12, 350, 1), (84, 352, 0), (118, 360, 0), (176, 358, 1), (14, 432, 0), (110, 430, 1))): S.tree(cv, a, b, k * 5, p)
    cv.box(101, 84, 14, 26, '#8d7bd0', O, '#d0c5ff'); [cv.r(102 + k * 5, 81, 3, 4, '#8d7bd0') for k in range(3)]; cv.r(106, 92, 4, 8, '#ffd34d'); cv.r(108, 70, 1, 12, O); cv.sprite(['aaaa..', 'aaaaaa', 'aaaa..'], {'a': '#e84a55'}, 109, 71)
    for a, b in ((82, 238), (118, 238), (88, 300), (112, 340), (84, 396)): lantern(cv, a, b)
    person(cv, 92, 266, HERO, 'f'); person(cv, 52, 212, BENI, 's', 'chef'); person(cv, 146, 212, VILMA, 'f', 'band'); person(cv, 54, 136, SZKEPT, 'f'); person(cv, 114, 142, AMBRUS, 'f'); person(cv, 56, 326, SZUNYA, 'f'); person(cv, 34, 376, DERU, 'f', 'bun'); person(cv, 158, 402, MOCOR, 'f')
    warm = [(49, 198, 46), (150, 198, 46), (45, 318, 44), (147, 312, 44), (82, 214, 30), (118, 214, 30), (88, 276, 34), (112, 316, 34), (84, 372, 34), (100, 270, 70), (40, 152, 40), (122, 154, 34), (40, 388, 44), (155, 396, 44), (112, 284, 36)]
    cv.light('#8a78b8', [(a, b, r, '#ffb868', .85, 1) for a, b, r in warm] + [(108, 100, 46, '#ffd080', .4, 1)], (0, 128, W, h - 128))
    for a, b in ((82, 238), (118, 238), (88, 300), (112, 340), (84, 396)): cv.box(a - 4, b - 29, 9, 12, '#ffdf8a', O, '#ffffff'); cv.r(a - 1, b - 25, 3, 5, '#ffffff')
    return cv

def garden():
    cv = Cv(W, H); cv.grad(0, 0, W, 140, ['#231a4a', '#5a3570', '#b5608a', '#f5935f', '#ffd08a']); rnd = random.Random(8)
    for _ in range(40): cv.p(rnd.randint(0, W), rnd.randint(0, 60), '#ffe9c8')
    for base, amp, c in ((118, 18, '#7a4478'), (136, 10, '#4a2f60')):
        for x in range(W): t = int(base - amp * abs(math.sin(x / 41 + base)) - 2 * math.sin(x / 6)); cv.r(x, t, 1, 160 - t, c)
    grass(cv, 142)
    for x in range(0, W, 9): cv.ball(x, 145, 9, 9, ['#1f4a44', '#2f6a4c', '#4f9250'], O, .06, x)
    for y in range(170, H):
        c = 110 + 16 * math.sin(y / 30); cv.r(round(c - 13), y, 26, 1, '#c9985f'); cv.r(round(c - 11), y, 22, 1, '#e6bd80')
        for x in range(round(c - 11), round(c + 11)):
            if (x * 7 + y * 13) % 23 == 0: cv.p(x, y, '#b5804f')
    # pond
    cv.ball(44, 252, 36, 20, ['#766c98', '#b5acd0'], O); cv.ball(44, 252, 31, 16, ['#274f8f', '#3f78b5', '#6fb0d8', '#ffd0a0'], O); cv.ball(34, 256, 5, 2, ['#2f7a52', '#7cc97a'], None); cv.ball(56, 247, 4, 2, ['#2f7a52', '#7cc97a'], None); cv.sprite(['.a.', 'aba', '.a.'], {'a': '#ff9ab5', 'b': '#ffe08a'}, 55, 244)
    # flower beds
    for x0, y0, n in ((150, 196, 10), (146, 262, 11), (14, 300, 12)):
        cv.box(x0 - 5, y0 - 4, n * 6 + 8, 24, '#5a3c38', O, '#8a5f4a')
        for j in range(3):
            for i in range(n): flower(cv, x0 + i * 6, y0 + 4 + j * 7, ('#ff9ab5', '#ffe08a', '#b5a0ff', '#ff8a6a', '#ffffff')[(i * 2 + j) % 5], i + j)
    # pergola with bench
    cv.shadow(112, 190, 50, 8)
    for a in (70, 148): cv.box(a, 112, 6, 78, '#8a5534', O, '#c98a55')
    cv.box(60, 104, 104, 7, '#b0723f', O, '#e0a565'); [cv.box(66 + k * 14, 98, 5, 16, '#a5673f', O, '#d99a5f') for k in range(7)]
    for k in range(13): cv.ball(64 + k * 8, 112 + 3 * math.sin(k * 1.7), 6, 5, ['#1f5a4c', '#358a55', '#62b858'], O, .06, k); k % 2 and flower(cv, 64 + k * 8, 119, ('#ff9ab5', '#b5a0ff')[k // 2 % 2], 1)
    cv.box(82, 160, 60, 5, '#c9854e', O, '#f0b878'); cv.box(82, 170, 60, 7, '#c9854e', O, '#f0b878'); [cv.box(a, 176, 4, 12, '#6b3c2b', O) for a in (86, 134)]
    cv.box(122, 165, 12, 6, '#a33f4a', O, '#e0786a'); cv.r(125, 164, 8, 1, '#fff6e0')
    for a, b in ((60, 206), (164, 190), (136, 320)): lantern(cv, a, b)
    person(cv, 96, 156, DERU, 'f', 'bun'); person(cv, 102, 222, HERO, 'b')
    for a, b in ((30, 170), (200, 172), (206, 248)): S.tree(cv, a, b, a, False)
    L = [(60, 182), (164, 166), (136, 296)]
    cv.light('#8f7cb8', [(a, b, 66, '#ffb868', .95, 1) for a, b in L] + [(112, 150, 70, '#ffc080', .6, 1), (128, 232, 40, '#ffd080', .6, 1)], (0, 96, W, H - 96))
    for a, b in ((60, 206), (164, 190), (136, 320)): cv.box(a - 4, b - 29, 9, 12, '#ffdf8a', O, '#ffffff'); cv.r(a - 1, b - 25, 3, 5, '#ffffff')
    for _ in range(26): cv.p(rnd.randint(10, 210), rnd.randint(140, 320), '#fff0a8')
    return cv

def observatory():
    cv = Cv(W, H); rnd = random.Random(3); bricks(cv, 0, 0, W, 150, '#4d5f66', '#25303f', 21); planks(cv, 0, 150, W, 328, ('#5d4a5a', '#685364', '#544254'), '#332838', '#8a7088', 6)
    cv.r(0, 140, W, 10, '#2a2f3f'); cv.r(0, 140, W, 1, '#8fae9f'); cv.r(0, 149, W, 1, O)
    cv.d.ellipse((44, 26, 176, 158), fill='#6a584a', outline=O); cv.d.ellipse((49, 31, 171, 153), fill='#0d1230', outline=O)
    for y in range(32, 152):
        for x in range(50, 171):
            if (x - 110) ** 2 + (y - 92) ** 2 < 59 ** 2: cv.p(x, y, ('#0d1230', '#1a1d4a', '#37306e', '#6a4a8a')[dith(x, y, max(0, 1 - abs((x - 60) * .55 + (y - 130) * .9) / 90) ** 2 * .9, 4)])
    for _ in range(110):
        x, y = rnd.randint(52, 168), rnd.randint(34, 150)
        if (x - 110) ** 2 + (y - 92) ** 2 < 56 ** 2: cv.p(x, y, rnd.choice(('#ffffff', '#cfd6ff', '#ffe9b0', '#8f9ae0')))
    P = [(74, 70), (90, 58), (104, 72), (124, 62), (140, 78), (134, 98)]
    for (a, b), (c, d) in zip(P, P[1:]): cv.d.line((a, b, c, d), fill='#5a68b0')
    for a, b in P: cv.sprite(['.a.', 'aba', '.a.'], {'a': '#a6b8ff', 'b': '#ffffff'}, a - 1, b - 1)
    cv.r(109, 31, 3, 122, '#6a584a'); cv.box(40, 146, 140, 6, '#8a6a50', O, '#c9a07a'); cv.box(109, 28, 3, 124, '#6a584a')
    # boards with two readings of the same dots
    for x, kind in ((6, 0), (182, 1)):
        cv.box(x, 84, 34, 44, '#8a5534', O, '#c98a55'); cv.box(x + 2, 86, 30, 40, '#24453f', O)
        for k in range(6): cv.r(x + 6 + k * 4, 112 - (k * 4 if kind == 0 else (0, 9, 3, 12, 5, 8)[k]), 2, 2, '#ffe08a')
        cv.d.line((x + 5, 114, x + 28, 92) if kind == 0 else (x + 5, 106, x + 28, 106), fill='#e8f5d0')
    # telescope
    cv.shadow(112, 236, 34, 8)
    for a in (-18, 0, 18): cv.d.line((112, 190, 112 + a, 234), fill=O, width=5); cv.d.line((112, 190, 112 + a, 233), fill='#a5673f', width=3)
    for w, c in ((24, O), (21, '#8a5a2f'), (16, '#d9a050'), (6, '#ffe0a0')): cv.d.line((92, 208, 146, 138), fill=c, width=w)
    cv.ball(147, 137, 13, 13, ['#4d6258', '#8fae9f', '#e0f0ff']); cv.ball(148, 136, 8, 8, ['#274f8f', '#6fb0d8', '#e8fbff']); cv.ball(90, 210, 8, 8, ['#4a3020', '#a5673f'])
    # desk
    cv.shadow(176, 286, 36, 6); cv.box(142, 246, 70, 14, '#9b6a45', O, '#d9a06a'); cv.box(146, 260, 62, 24, '#6b4632', O); cv.box(152, 264, 22, 14, '#855a3f', O, '#b5805a'); cv.box(180, 264, 22, 14, '#855a3f', O, '#b5805a')
    for k, (a, b) in enumerate(((150, 243), (162, 240), (176, 244))): cv.box(a, b, 14, 9, '#fff3d8', O); [cv.r(a + 2, b + 2 + j * 2, 8 - j, 1, '#8d87a8') for j in range(3)]
    cv.box(198, 230, 8, 18, '#4a3a38', O); cv.ball(202, 227, 7, 5, ['#42584d', '#8fae9f'])
    for k, c in enumerate(('#a84a50', '#4d6258', '#d9a050', '#5a5fa0')): cv.box(8 + k * 1, 292 - k * 7, 32 - k * 3, 8, c, O, mix(c, '#ffffff', .35))
    cv.ball(40, 236, 16, 5, ['#5d3560', '#8d5a85'], O); cv.box(28, 206, 24, 26, '#7a4a6a', O, '#b57a9a'); cv.box(24, 222, 32, 12, '#8d5a7a', O, '#c98aa8')
    person(cv, 158, 218, SZKEPT, 'f'); person(cv, 60, 222, HERO, 's')
    cv.light('#707ab0', [(202, 230, 92, '#ffc070', 1.1, 1), (110, 92, 92, '#a0b0ff', .6, 1), (90, 232, 60, '#ffc880', .65, 1), (120, 190, 60, '#ffd8a0', .4, 1)])
    cv.ball(202, 236, 3, 2, ['#ffffff'], None); return cv

def tower():
    cv = Cv(W, H); rnd = random.Random(5); bricks(cv, 0, 0, W, 160, '#8a7a9a', '#4a3a62', 31)
    for j in range(0, 160, 14):
        for i in range(-10 + (j // 14 % 2) * 12, W, 24): cv.box(i, j, 24, 14, mix('#7f7096', '#b09ac0', rnd.uniform(0, .4)), '#4a3a62', '#a595b8')
    tiles(cv, 0, 160, W, 318, '#7a6a80', '#6c5d74', '#4a3c58', 18)
    # arched window, the valley below
    cv.d.ellipse((58, 34, 162, 138), fill='#5d4c78', outline=O); cv.box(58, 86, 105, 62, '#5d4c78', O)
    cv.r(59, 86, 103, 4, '#5d4c78')
    for y in range(40, 143):
        for x in range(64, 157):
            if y > 86 or (x - 110) ** 2 + (y - 86) ** 2 < 46 ** 2: cv.p(x, y, rgb(('#3c2a6a', '#8d4a88', '#e0706a', '#ffa860', '#ffe09a')[dith(x, y, (y - 40) / 80, 5)]))
    cv.ball(128, 108, 13, 13, ['#ffd070', '#fff0b0', '#fffbe0'], None)
    for base, amp, c in ((120, 12, '#8d4a78'), (130, 6, '#4f7a4f'), (137, 3, '#6a9a52')):
        for x in range(64, 157): t = int(base - amp * abs(math.sin(x / 23 + base))); cv.r(x, t, 1, 143 - t, c)
    for a, b, c in ((82, 133, '#c8503f'), (104, 136, '#7a5ab5'), (92, 138, '#3f6ab5'), (126, 135, '#3f9a7a')): cv.r(a, b, 6, 2, c); cv.r(a + 1, b + 2, 4, 3, '#ffe08a')
    cv.r(109, 40, 3, 104, '#5d4c78'); cv.r(64, 96, 93, 3, '#5d4c78'); cv.box(52, 143, 117, 8, '#b5a5c8', O, '#e0d5ee')
    for x, fl in ((8, 0), (172, 1)):
        cv.box(x, 66, 40, 80, '#7a4a38', O, '#c98a55')
        for s in range(3):
            cv.r(x + 4, 71 + s * 25, 32, 20, '#38233a')
            for k in range(4): cv.ball(x + 9 + k * 8, 84 + s * 25, 4, 4, ['#b58a5a', '#f0d9a0', '#fff6d8'], O); cv.ball(x + 9 + k * 8, 84 + s * 25, 1.4, 1.4, ['#8a5a33'], None)
    # round map table
    cv.shadow(110, 268, 66, 14); cv.box(102, 240, 17, 32, '#6b4632', O); cv.ball(110, 234, 62, 24, ['#8a5534', '#b0723f', '#d99a5f']); cv.ball(110, 231, 58, 21, ['#b0723f', '#c98a55', '#e0a565'], '#6b3c2b')
    cv.d.polygon([(72, 224), (138, 218), (150, 238), (78, 246)], fill='#f7e6bd', outline='#8a5a33')
    for (a, b), (c, d) in zip([(82, 240), (94, 232), (108, 236), (122, 226), (136, 230)], [(94, 232), (108, 236), (122, 226), (136, 230), (138, 224)]): cv.d.line((a, b, c, d), fill='#c8503f')
    for a, b in ((82, 240), (94, 232), (108, 236)): cv.ball(a, b, 2, 2, ['#57a957', '#b5e070'])
    cv.ball(122, 226, 2, 2, ['#f5b23e', '#fff0a8']); cv.sprite(['oaa', 'oaa', 'o..', 'o..'], {'o': O, 'a': '#e84a55'}, 137, 219); cv.box(148, 222, 6, 10, '#f4efe6', O); cv.ball(151, 218, 3, 4, ['#ff8a3a', '#ffe08a'], None)
    cv.box(20, 246, 18, 24, '#8a5534', O, '#c98a55'); [cv.box(23 + k * 4, 234 + k * 2, 4, 14, '#f0d9a0', O) for k in range(3)]
    cv.ball(190, 250, 14, 14, ['#274f8f', '#3f78b5', '#6fb0d8', '#e8fbff']); cv.ball(186, 247, 5, 4, ['#57a957', '#b5e070'], None); cv.ball(195, 254, 4, 3, ['#57a957'], None); cv.box(184, 264, 13, 4, '#b0723f', O)
    person(cv, 72, 190, AMBRUS, 'f'); person(cv, 128, 252, HERO, 'b')
    cv.light('#8d7ab0', [(110, 100, 120, '#ffb070', .75, 1), (151, 220, 74, '#ffc070', .9, 1), (100, 262, 50, '#ffd080', .55, 1)])
    cv.beam([(64, 143), (156, 143), (196, 300), (70, 300)], '#ffc890', .22); return cv

def market():
    cv = Cv(W, H); cv.grad(0, 0, W, 130, ['#231a4a', '#6a3a78', '#d06a78', '#ffa860', '#ffe09a']); grass(cv, 120)
    for x in range(W): t = int(112 - 12 * abs(math.sin(x / 37))); cv.r(x, t, 1, 14, '#5d3560')
    tiles(cv, 0, 132, W, 346, '#a5806a', '#987460', '#6a4a4a', 14)
    S.house(cv, 12, 96, 46, '#7a5ab5'); S.house(cv, 160, 94, 46, '#c8503f')
    def stall(x, y, w, c, goods):
        cv.shadow(x + w // 2, y + 62, w // 2 + 5, 7); [cv.box(a, y, 4, 62, '#6b3c2b', O) for a in (x + 2, x + w - 6)]; cv.box(x, y + 34, w, 28, '#a5673f', O, '#e0a565'); [cv.r(x + 3, y + 42 + k * 7, w - 6, 1, '#7a4a38') for k in range(3)]
        for k in range(w // 10 + 1): cv.box(x - 4 + k * 10, y - 10, 11, 17, c if k % 2 == 0 else '#fff3d8', O); cv.ball(x + 1 + k * 10, y + 7, 5, 4, [c if k % 2 == 0 else '#fff3d8'], O)
        for k, g in enumerate(goods):
            a = x + 4 + k * ((w - 8) // len(goods)); cv.box(a, y + 28, (w - 8) // len(goods) - 2, 10, '#c9985f', O, '#f0c890')
            for q in range(3): cv.ball(a + 4 + q * 5, y + 27 - q % 2, 4, 4, [mix(g, O, .45), g, mix(g, '#ffffff', .45)])
    stall(18, 150, 82, '#e8574a', ('#e8574a', '#f2b934', '#6dbb55', '#f7a558')); stall(124, 150, 78, '#3f9a7a', ('#8d7bd0', '#f0d9a0', '#6dbb55'))
    for a, c in ((22, '#f2b934'), (44, '#6dbb55')): cv.box(a, 252, 18, 13, '#8a5534', O, '#c98a55'); [cv.ball(a + 4 + k * 5, 251, 4, 4, [mix(c, O, .4), c, mix(c, '#fff', .5)]) for k in range(3)]
    person(cv, 98, 206, BENI, 's', 'chef'); cv.box(114, 222, 11, 8, '#c98a55', O, '#f0c890'); cv.ball(119, 221, 3, 3, ['#6dbb55', '#b5e070']); person(cv, 104, 260, HERO, 'b'); plant(cv, 206, 244, seed=5)
    for x in range(0, W, 2): y = 136 + round(10 * math.sin(x / W * math.pi * 2 - 1.5) * .5); cv.p(x, y, O); x % 26 == 0 and cv.ball(x, y + 3, 3, 3, ['#ffb347', '#fff0a8'])
    cv.light('#9480b8', [(58, 180, 74, '#ffb868', .9, 1), (162, 180, 74, '#ffb868', .9, 1), (110, 250, 70, '#ffc080', .55, 1)], (0, 88, W, H - 88)); return cv

def home(morning):
    EXTRA.append((46, 186, SZUNYA, 'f')); return S.home(False, morning)
def court():
    R.COACH = MOCOR
    try: return R.court()
    finally: R.COACH = VILMA
def seasonpath():
    _t, _l = R.warm, R.whud; R.warm = R.whud = R.star = R.bar = lambda *a, **k: None; R.Cv = Cv
    box = Cv.box
    def nobox(s, x, y, w, h, fill, line='#1b1426', hi=None, lo=None):   # round 2's label boards were cream boxes
        if fill == R.CREAM and h == 15: return
        box(s, x, y, w, h, fill, line, hi, lo)
    Cv.box = nobox
    try: cv = R.season()
    finally: Cv.box = box; R.warm, R.whud = _t, _l
    cv.light('#b59ac0', [(110, 100, 150, '#ffb878', .5, 1), (150, 640, 110, '#ffd080', .7, 1)]); return cv

# ---------- small pictures ----------
def it(fn, w=32, h=32):
    cv = Cv(w, h, KEY); fn(cv); return cv
def _plate(cv): cv.ball(16, 18, 15, 11, ['#8d87a8', '#cfd0ea', '#f4efe6', '#ffffff']); cv.ball(16, 17, 11, 7.5, ['#cfc6d6', '#e8e2ee'], '#a9a5c4')
def i_oat(cv): cv.ball(16, 20, 14, 10, ['#33508a', '#4f7ac0', '#8fb8e8']); cv.ball(16, 14, 12, 6, ['#c99a62', '#ecd2a5', '#fff0cf']); [cv.ball(a, b, 2.4, 2.4, ['#2f2a78', '#6a68d0', '#b5b0ff']) for a, b in ((11, 12), (17, 15), (21, 12), (15, 11))]
def i_chick(cv): _plate(cv); cv.ball(13, 15, 8, 6, ['#8d4a2a', '#c97a3a', '#f0b060', '#ffe0a0']); cv.ball(21, 18, 6, 4, ['#8d4a2a', '#d98a45', '#ffc880']); [cv.r(9 + k * 3, 12 + k, 1, 5, '#7a3a28') for k in range(3)]
def i_rice(cv): _plate(cv); cv.ball(16, 13, 9, 7, ['#b9accb', '#e8e2ee', '#fffdf6', '#ffffff'], O, .1)
def i_oil(cv): cv.box(11, 10, 11, 20, '#b5c23f', O, '#f0f0a0'); cv.box(14, 3, 5, 8, '#8fa03a', O); cv.box(13, 1, 7, 4, '#a5673f', O); cv.r(13, 13, 2, 13, '#f6f8c0'); cv.box(13, 17, 8, 7, '#fff3d8', O); cv.ball(17, 20, 2, 2, ['#57a957'], None)
def i_soup(cv): cv.ball(16, 20, 14, 10, ['#7a2f3a', '#c84f4a', '#ff9a7a']); cv.ball(16, 14, 12, 6, ['#d9702a', '#f5a03a', '#ffd070']); [cv.ball(a, b, 2, 1.6, [c]) for a, b, c in ((11, 13, '#6dbb55'), (18, 15, '#fff3d8'), (20, 12, '#e8574a'))]
def i_coffee(cv): cv.ball(15, 27, 13, 4, ['#8d87a8', '#f4efe6']); cv.box(7, 12, 16, 14, '#f4efe6', O, '#ffffff', '#b9accb'); cv.d.ellipse((20, 14, 28, 23), outline=O, width=2); cv.ball(15, 12, 8, 3, ['#4a2a22', '#7a4a38']); [cv.r(11 + k * 4, 4 + k % 2 * 2, 1, 4, '#e8e2ee') for k in range(3)]
def _db(cv, y, c): cv.r(8, y + 4, 16, 3, O); cv.r(8, y + 5, 16, 1, '#cfd6e6'); [cv.box(a, y, 5, 11, c, O, mix(c, '#fff', .5)) for a in (3, 24)]; [cv.box(a, y + 2, 3, 7, mix(c, O, .3), O) for a in (8, 21)]
def i_db(cv): _db(cv, 5, '#3cb4e8'); _db(cv, 17, '#f2b934')
def i_bb(cv): cv.r(0, 14, 32, 4, O); cv.r(0, 15, 32, 2, '#dfe6f2'); [cv.box(a, 16 - r, 4, r * 2, c, O, mix(c, '#fff', .5)) for a, r, c in ((4, 12, '#e8574a'), (8, 9, '#f2b934'), (24, 12, '#e8574a'), (20, 9, '#f2b934'))]
def i_cable(cv): cv.box(4, 2, 8, 28, '#4a4866', O, '#8d87a8'); [cv.box(6, 12 + k * 4, 5, 3, '#cfd6e6', O) for k in range(4)]; cv.ball(14, 5, 3, 3, ['#8d87a8', '#ffffff']); cv.d.line((14, 6, 26, 18), fill='#dfe6f2'); cv.box(22, 18, 9, 4, '#e8574a', O, '#ff9a7a')
def i_dip(cv): [cv.box(a, 8, 4, 22, '#8d87a8', O, '#cfd6e6') for a in (5, 23)]; cv.box(2, 6, 12, 5, '#e8574a', O, '#ff9a7a'); cv.box(18, 6, 12, 5, '#e8574a', O, '#ff9a7a'); cv.r(8, 24, 16, 3, O)
def i_fly(cv): cv.box(12, 14, 8, 16, '#b53a4c', O, '#f07a6a'); cv.d.arc((1, 4, 31, 28), 180, 360, fill='#cfd6e6', width=3); [cv.box(a, 14, 5, 8, '#f2b934', O, '#fff0a0') for a in (0, 27)]
def i_vball(cv): cv.ball(16, 16, 14, 14, ['#b87422', '#f2b934', '#ffe08a', '#fffbe0']); cv.d.arc((6, 2, 38, 34), 130, 220, fill='#3f6ab5', width=2); cv.d.arc((-8, -4, 24, 28), 300, 60, fill='#3f6ab5', width=2)
def i_book(cv): cv.box(3, 5, 26, 22, '#a33f4a', O, '#e0786a'); cv.box(6, 7, 20, 18, '#fff0cf', O); cv.r(15, 7, 2, 18, '#c99a68'); [(cv.r(8, 11 + k * 3, 6, 1, '#b5855a'), cv.r(18, 11 + k * 3, 6, 1, '#b5855a')) for k in range(4)]
def i_moon(cv): cv.ball(16, 16, 13, 13, ['#b5a05a', '#ffe08a', '#fff6c8']); cv.ball(22, 12, 11, 11, [KEY], None)
def i_flag(cv): cv.box(6, 2, 3, 28, '#8a5534', O); cv.d.polygon([(9, 4), (28, 9), (9, 16)], fill='#e84a55', outline=O); cv.d.line((10, 6, 22, 9), fill='#ff9a7a'); cv.ball(8, 30, 6, 2, ['#57a957'])
def i_scope(cv):
    for w, c in ((11, O), (9, '#8a5a2f'), (5, '#e0a850')): cv.d.line((7, 20, 24, 8), fill=c, width=w)
    cv.ball(25, 7, 5, 5, ['#6fb0d8', '#e8fbff']); cv.d.line((14, 18, 8, 30), fill=O, width=2); cv.d.line((14, 18, 22, 30), fill=O, width=2)
def i_banner(cv): cv.box(5, 3, 22, 4, '#b0723f', O, '#e0a565'); cv.box(8, 7, 16, 18, '#b53a4c', O, '#f07a6a'); cv.d.polygon([(8, 24), (16, 20), (24, 24), (24, 29), (16, 25), (8, 29)], fill='#b53a4c', outline=O); star(cv, 13, 11)
def i_basket(cv): cv.d.arc((6, 2, 26, 26), 180, 360, fill='#8a5534', width=3); [cv.ball(a, 13, 4, 4, [mix(c, O, .4), c, mix(c, '#fff', .5)]) for a, c in ((10, '#e8574a'), (16, '#6dbb55'), (22, '#f2b934'))]; cv.box(4, 15, 24, 13, '#c9985f', O, '#f0c890'); [cv.r(5, 19 + k * 4, 22, 1, '#8a5a33') for k in range(2)]
def bloom(n):
    """the check-in flower, 5 stages"""
    cv = Cv(64, 72, KEY); cv.ball(32, 66, 17, 6, ['#5a3527', '#8a5534']); cv.box(20, 54, 25, 13, '#c4643f', O, '#f0a06a', '#8d3f33'); cv.box(17, 51, 31, 5, '#d9774a', O, '#ffb88a')
    top = (44, 36, 30, 25, 22)[n]; lean = (9, 5, 2, 0, 0)[n]
    for k in range(51 - top): cv.r(round(31 + lean * (k / (51 - top)) ** 2), 50 - k, 3, 1, '#2f7a52'); cv.p(round(31 + lean * (k / (51 - top)) ** 2), 50 - k, '#7cc97a')
    if n > 0: cv.ball(25, 46, 6, 3, ['#1f5a4c', '#57a957', '#a5d96a'])
    if n > 1: cv.ball(40, 41, 6, 3, ['#1f5a4c', '#57a957', '#a5d96a'])
    cx = 32 + lean
    if n == 0: cv.ball(cx + 2, top + 2, 4, 5, ['#5d2a52', '#8d3a6c'])
    else:
        m, r = ((0, 0), (5, 3.5), (6, 5), (7, 7), (9, 8))[n]
        for k in range(m): t = k * 2 * math.pi / m - 1.57; cv.ball(cx + (r + 2) * math.cos(t), top + (r + 2) * math.sin(t), r, r, ['#b0407a', '#e47fae', '#ffb5cf', '#ffe6ef'])
        cv.ball(cx, top, r * .8 + 1, r * .8 + 1, ['#c8752e', '#f5b23e', '#fff0a8'])
        if n == 4: [star(cv, a, b, '#fff0a8') for a, b in ((4, 10), (52, 6), (54, 36))]
    return cv
def barbell(n):
    """the workout's progress: one more pair of plates after every finished exercise"""
    cv = Cv(150, 36, KEY); cv.r(0, 16, 150, 5, O); cv.r(0, 17, 150, 3, '#dfe6f2'); cv.r(0, 17, 150, 1, '#ffffff'); [cv.box(a, 13, 4, 11, '#8d87a8', O, '#e8ecf5') for a in (44, 102)]
    for k in range(5):
        c, r = ('#e8574a', '#f2b934', '#3cb4e8', '#6dbb55', '#8d7bd0')[k], (16, 15, 13, 11, 9)[k]
        for x in (36 - k * 8, 106 + k * 8):
            if k < n: cv.box(x, 18 - r, 8, 2 * r, c, O, mix(c, '#ffffff', .5), mix(c, O, .4)); cv.r(x + 2, 20 - r, 1, 2 * r - 5, mix(c, '#ffffff', .5))
            else: cv.d.rectangle((x, 18 - r, x + 7, 17 + r), outline='#4f4a66')
    return cv
def node(cols):
    cv = Cv(36, 30, KEY); cv.ball(18, 17, 16, 11, [mix(cols[0], O, .4), cols[0]]); cv.ball(18, 14, 16, 11, cols); return cv
def verdict(cols): return it(lambda c: (c.ball(16, 16, 14, 14, cols), c.r(9, 7, 4, 2, '#ffffff')))

CAST = [('beni', BENI, 'chef'), ('vilma', VILMA, 'band'), ('mocor', MOCOR, None), ('szunya', SZUNYA, None), ('deru', DERU, 'bun'), ('ambrus', AMBRUS, None), ('szkept', SZKEPT, None), ('hero', HERO, None)]
JOBS = {'s_volgy': village, 's_kantin': lambda: S.canteen(False), 's_vaskoho': lambda: S.gym(False), 's_otthon': lambda: home(False), 's_otthon_reggel': lambda: home(True), 's_tabor': lambda: R.camp(False), 's_palya': court, 's_kert': garden, 's_csillag': observatory, 's_torony': tower, 's_piac': market, 's_evad': seasonpath}
for k, p, hat in CAST:
    JOBS['p_' + k] = lambda k=k, p=p: bust(k, p)
    for f in 'fb': JOBS[f'w_{k}_{f}'] = lambda p=p, f=f, hat=hat: sprite1(p, f, hat)
JOBS['boop_s'] = lambda: boop(7); JOBS['boop_l'] = lambda: boop(30)
for n, f in dict(oat=i_oat, chick=i_chick, rice=i_rice, oil=i_oil, soup=i_soup, coffee=i_coffee, db=i_db, bb=i_bb, cable=i_cable, dip=i_dip, fly=i_fly, vball=i_vball, book=i_book, moon=i_moon, flag=i_flag, scope=i_scope, banner=i_banner, basket=i_basket).items(): JOBS['i_' + n] = lambda f=f: it(f)
for n in range(5): JOBS[f'bloom_{n}'] = lambda n=n: bloom(n)
for n in range(6): JOBS[f'bar_{n}'] = lambda n=n: barbell(n)
JOBS['lamp_on'] = lambda: it(lambda c: lantern(c, 8, 33, True), 17, 36); JOBS['lamp_off'] = lambda: it(lambda c: lantern(c, 8, 33, False), 17, 36)
JOBS['v_good'] = lambda: verdict(['#1f5a4c', '#358a55', '#6dbb55', '#c8f58a']); JOBS['v_ok'] = lambda: verdict(['#8d4a2a', '#d98a3a', '#f5c24e', '#fff0a8']); JOBS['v_low'] = lambda: verdict(['#3a2f78', '#5f62b5', '#8fa0e8', '#e0e8ff'])

if __name__ == '__main__':
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'kor-3', 'art'); os.makedirs(out, exist_ok=True)
    for n, f in JOBS.items():
        if len(sys.argv) > 1 and sys.argv[1] not in n: continue
        im = f().im.convert('RGB')
        if not n.startswith('s_'):
            a = im.convert('RGBA'); px = a.load()
            for y in range(a.height):
                for x in range(a.width):
                    # shadows blend into the key colour: anything still close to it is ground
                    q = px[x, y]
                    if q[0] > 80 and q[2] > 80 and q[1] < 30 and abs(q[0] - q[2]) < 30: px[x, y] = (0, 0, 0, 0)
            im = a
        im.save(os.path.join(out, n + '.png'), optimize=True)
    print('ok')
