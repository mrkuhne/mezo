from kit import *
O = '#231733'
def planks(cv, x, y, w, h, cols=('#a9683f','#b8764a','#9b5c39'), seam='#6f3d2c', hi='#cf8f5c', seed=3):
    rnd = random.Random(seed)
    for j in range(0, h, 12):
        yy = y + j; off = rnd.randint(0, 40); k = x - off
        while k < x + w:
            l = rnd.choice((34, 42, 50)); c = rnd.choice(cols); a, b = max(x, k), min(x + w, k + l)
            cv.r(a, yy, b - a, 12, c); cv.r(a, yy, b - a, 1, mix(c, hi, .6)); cv.r(a, yy + 11, b - a, 1, seam)
            if k >= x: cv.r(k, yy, 1, 12, seam)
            for _ in range(3):
                g = rnd.randint(a, max(a, b - 9)); cv.r(g, yy + rnd.randint(3, 9), min(rnd.randint(4, 9), b - g), 1, mix(c, seam, .35))
            k += l
def tiles(cv, x, y, w, h, a, b, line, n=16):
    for j in range(0, h, n):
        for i in range(0, w, n):
            c = a if (i // n + j // n) % 2 else b; ww, hh = min(n, w - i), min(n, h - j)
            cv.r(x + i, y + j, ww, hh, c); cv.r(x + i, y + j, ww, 1, mix(c, '#ffffff', .18)); cv.r(x + i, y + j + hh - 1, ww, 1, line); cv.r(x + i + ww - 1, y + j, 1, hh, line)
def bricks(cv, x, y, w, h, base, line, seed=5):
    rnd = random.Random(seed); cv.r(x, y, w, h, line)
    for n, j in enumerate(range(0, h, 7)):
        for i in range(-(n % 2) * 8, w, 16):
            a, b = max(0, i), min(w, i + 15); c = mix(base, rnd.choice(('#ffffff', '#1b1030')), rnd.uniform(0, .13)); hh = min(6, h - j)
            cv.r(x + a, y + j, b - a, hh, c); cv.r(x + a, y + j, b - a, 1, mix(c, '#fff', .16))
def plant(cv, x, y, s=1, seed=2):
    cv.shadow(x, y + 1, 8, 3); cv.box(x - 5, y - 9, 11, 10, '#c4643f', O, '#e88d5a', '#8d3f33'); cv.r(x - 6, y - 10, 13, 3, O); cv.r(x - 5, y - 9, 11, 1, '#f0a06a')
    G = ['#1f4d45', '#2f7a52', '#57a957', '#a5d96a']
    for a, b, r in ((-6, -16, 5), (6, -17, 5), (-2, -23, 6), (4, -25, 4), (0, -14, 5)): cv.ball(x + a, y + b, r, r * .9, G, '#16353a', .08, seed + a)
def pane(cv, x, y, w, h, sky):
    cv.box(x - 3, y - 3, w + 6, h + 6, '#8a5534', O, '#c98a55'); cv.grad(x, y, w, h, sky)
    for i in range(w):
        t = y + h - 7 - int(3 * math.sin(i / 5 + x) + 2 * math.sin(i / 2.3)); cv.r(x + i, t, 1, y + h - t, '#3a4270')
    cv.r(x + w // 2, y, 1, h, '#8a5534'); cv.r(x, y + h // 2, w, 1, '#8a5534'); cv.box(x - 5, y + h + 2, w + 10, 4, '#b0723f', O, '#e0a565')
def lamp(cv, x, y, top=60):
    cv.r(x, top, 1, y - top, O); cv.sprite(['.....oo.....','....ogho....','...oghhGo...','..oghhhGGo..','.oghhhhGGGo.','oooooooooooo','..yyYYYYyy..','...yyyyyy...'], {'o': O, 'g': '#f08a5a', 'h': '#d9553f', 'G': '#97353c', 'y': '#ffdf7a', 'Y': '#fffbe0'}, x - 6, y)
def table(cv, x, y, w=38, food=True):
    cv.shadow(x + w // 2, y + 25, w // 2 + 3, 5); cv.box(x + 4, y + 14, 4, 12, '#6b3c2b', O); cv.box(x + w - 8, y + 14, 4, 12, '#6b3c2b', O)
    cv.box(x, y, w, 17, '#c9854e', O, '#f0b878'); cv.r(x + 1, y + 13, w - 2, 3, '#8d5236'); cv.r(x + 5, y + 5, w - 14, 1, '#b3713f'); cv.r(x + 10, y + 9, w - 18, 1, '#b3713f')
    if food: bowl(cv, x + 8, y + 3); mug(cv, x + w - 14, y + 3)
def bowl(cv, x, y, f='#f2b04a'):
    cv.sprite(['..offffo..','.offFFffo.','offFfffffo','owwwwwwwwo','.owwwwwWo.','..oooooo..'], {'o': O, 'f': f, 'F': '#6dbb55', 'w': '#f4efe6', 'W': '#b9accb'}, x, y)
def mug(cv, x, y): cv.sprite(['ooooo..','obbboo.','occcooo','occco.o','occCooo','ooooo..'], {'o': O, 'b': '#5a3527', 'c': '#5fc0cf', 'C': '#33819b'}, x, y)
def jar(cv, x, y, c): cv.box(x, y, 6, 8, c, O, mix(c, '#ffffff', .5)); cv.r(x + 1, y - 1, 4, 2, '#e0a565'); cv.p(x + 2, y + 3, mix(c, '#ffffff', .7))
def shelf(cv, x, y, w, cols):
    for i, c in enumerate(cols): jar(cv, x + 4 + i * 9, y - 8, c)
    cv.box(x, y, w, 4, '#a0623c', O, '#d99a5f'); cv.r(x + 4, y + 4, 2, 3, O); cv.r(x + w - 6, y + 4, 2, 3, O)
def orb(cv, x, y, r=7):
    """the companion: an original little light"""
    for k in range(3): cv.ball(x, y, r, r, ['#e8743f', '#ffa94d', '#ffd76b', '#fff6c8'], '#8d3a4c')
    cv.r(x - 3, y - 1, 1, 3, O); cv.r(x + 3, y - 1, 1, 3, O); cv.p(x - 1, y + 2, O); cv.p(x, y + 3, O); cv.p(x + 1, y + 2, O)
    for a, b in ((-r - 3, -4), (r + 3, -6), (r + 2, 5), (-r - 2, 6)): cv.p(x + a, y + b, '#ffe9a0')
def portrait(cv, x, y, p, kind, sky=('#e0885a', '#8d4a6b')):
    """52 x 56 bust"""
    sub = Cv(52, 56); sub.grad(0, 0, 52, 56, [sky[0], mix(sky[0], sky[1], .5), sky[1]])
    R = [p['C'], mix(p['C'], p['c'], .5), p['c'], mix(p['c'], '#ffffff', .35)]; S = [p['S'], mix(p['S'], p['s'], .6), p['s'], mix(p['s'], '#ffffff', .35)]
    Hh = [p['H'], p['h'], mix(p['h'], p['l'], .6), p['l']]
    sub.ball(26, 58, 23, 16, R); sub.box(21, 38, 11, 8, p['S'], None or O); sub.r(22, 38, 9, 8, p['S'])
    if kind != 'chef': sub.ball(26, 22, 18, 18, Hh)
    if kind == 'chef': sub.ball(26, 27, 17, 14, Hh)
    sub.ball(11, 29, 3, 4, S); sub.ball(41, 29, 3, 4, S); sub.ball(26, 28, 14, 15, S)
    for ex in (20, 32):
        sub.r(ex - 2, 25, 5, 6, '#ffffff'); sub.r(ex - 1, 25, 3, 6, p['e']); sub.r(ex - 1, 28, 3, 2, '#6b4a8a'); sub.p(ex, 26, '#ffffff'); sub.r(ex - 3, 24, 7, 1, O); sub.r(ex - 3, 20, 7, 2, p['H'])
    sub.r(26, 32, 2, 1, p['S']); sub.r(25, 33, 2, 1, p['S']); sub.r(14, 33, 4, 2, '#ef8f78'); sub.r(35, 33, 4, 2, '#ef8f78')
    sub.sprite(['o.......o', '.owwwwwo.', '..okkko..', '...ooo...'], {'o': '#7a2f3f', 'w': '#ffffff', 'k': '#e0605a'}, 22, 36)
    if kind == 'chef':
        sub.sprite(['..oooo...oooo..', '.ohhhhooohhhho.', 'ohhllhhhhhllhho', 'ohhhhho.ohhhhho', '.ooooo...ooooo.'], {'o': p['H'], 'h': p['h'], 'l': p['l']}, 19, 33)
        for a, r in ((14, 8), (38, 8), (26, 10)): sub.ball(a, 8, r, 8, ['#b9accb', '#ddd4e6', '#fffdf6', '#ffffff'])
        sub.box(11, 11, 31, 9, '#fffdf6', O, '#ffffff', '#cfc6d6'); [sub.r(i, 13, 1, 5, '#cfc6d6') for i in (17, 23, 29, 35)]
        sub.sprite(['.oo..oo..', 'oaaooaao.', 'oaaaaaaao', '.oaaoaao.', '..oo.oo..'], {'o': '#8d2a3c', 'a': '#e8574a'}, 22, 45)
    else:
        for a, b, c in ((14, 17, 8), (22, 13, 9), (32, 13, 9), (39, 18, 6)): sub.ball(a, b, c, 6, Hh, None)
        sub.r(13, 20, 2, 5, p['h']); sub.r(38, 20, 2, 5, p['h'])
        if kind == 'coach': sub.box(9, 15, 35, 5, '#e8533f', O, '#ff9a6c', '#a33232'); sub.r(24, 48, 1, 5, O); sub.box(22, 51, 6, 4, '#cfd6e6', O)
        if kind == 'bun': sub.ball(26, 4, 9, 7, Hh)
    cv.box(x - 2, y - 2, 56, 60, '#f6e7c1', '#120c22'); cv.box(x - 1, y - 1, 54, 58, '#b5814a', '#b5814a'); cv.im.paste(sub.im, (x, y))
def bubble(cv, x, y, t='!'):
    cv.sprite(['.ooooooooo.', 'owwwwwwwwwo', 'owwwwwwwwwo', 'owwwwwwwwwo', 'owwwwwwwwwo', 'owwwwwwwwwo', 'owwwwwwwwwo', '.ooowwoooo.', '...owo.....', '....o......'], {'o': O, 'w': '#fffaf0'}, x, y)
    if t == '!': cv.r(x + 5, y + 1, 2, 4, '#e84a55'); cv.r(x + 5, y + 6, 2, 1, '#e84a55')
    else: [cv.r(x + 2 + i * 3, y + 4, 1, 1, O) for i in range(3)]
