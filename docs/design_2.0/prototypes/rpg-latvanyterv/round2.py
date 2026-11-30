"""Round 2 (mezo-r36n9.247): logging on half sheets and scrolling pages, Boop's AI as the one to talk to."""
import os, sys
from kit import *; from props import *
import scenes as S
W, H = 220, 478
A, B, CARD, EDGE, CREAM, SOFT, AMB, INK = '#5a2f42', '#351d33', '#6e3d4c', '#a5624f', '#fff3d8', '#e3b9a3', '#ffc860', '#3a1f2f'
K = {'o': O, 'w': '#fff6e0', 'g': '#f2b934', 'r': '#e8574a', 'b': '#5fc0e8', 'n': '#6dbb55', 'p': '#a98de0', 'c': '#c98a55', 'd': '#7a4a38', 's': '#cfd6e6', 'm': '#8d87a8'}
IC = {
 'cam': ['...ooooo...','.oosssssoo.','osssssssrso','ossooooosso','osobbbbbsso','osobwbbboso','osobbbbboso','ossooooosso','ooooooooooo'],
 'pen': ['........oo.','.......orro','......ogrro','.....ogggo.','....ogggo..','...ogggo...','..ogggo....','.owggo.....','.oowo......','.ooo.......'],
 'bar': ['ooooooooooo','owowwowowwo','owowwowowwo','owowwowowwo','owowwowowwo','owowwowowwo','owowwowowwo','ooooooooooo'],
 'book': ['.oooo.oooo.','owwwwowwwwo','owmmwowmmwo','owwwwowwwwo','owmmwowmmwo','owwwwowwwwo','orrrrorrrro','.oooo.oooo.'],
 'bowl': ['....w..w...','...w..w....','.ooooooooo.','oggnggrggno','owwwwwwwwwo','.owwwwwwwo.','..owwwwwo..','...ooooo...'],
 'cup': ['..w..w.....','...w..w....','ooooooooo..','odddddddooo','occccccco.o','occccccco.o','occccccoo..','.ooooooo...'],
 'rep': ['...oooo..o.','..onnnnono.','.onnooonno.','.ono..onnno','..o...ooooo','ooooo...o..','onnno..ono.','.onnooonno.','.ononnnno..','.o..oooo...'],
 'drop': ['....oo.....','...obbo....','..obbbbo...','..obbbbo...','.obwbbbbo..','.obwbbbbo..','.obbbbbbo..','..obbbbo...','...oooo....'],
 'leaf': ['......oooo.','....oonnno.','...onnnnno.','..onnwnnno.','..onwnnno..','.onwnnno...','.owooo.....','oo.........'],
 'dumb': ['.oo.....oo.','orro...orro','orrooooorro','orrsssssrro','orrooooorro','orro...orro','.oo.....oo.'],
 'ball': ['...ooooo...','.oogwgggoo.','.ogwgggggo.','oggggooggwo','oggoogggwgo','ogoggggwggo','.oggggwggo.','.ooggwggoo.','...ooooo...'],
 'scale': ['ooooooooooo','osssooossso','osswwwwwsso','osswworwsso','osssooossso','osssssssSso'.replace('S','s'),'osssssssssso'[:11],'ooooooooooo'],
 'spark': ['.....o.....','....ogo....','....ogo....','.ooogwgooo.','ogggwwwgggo','.ooogwgooo.','....ogo....','....ogo....','.....o.....'],
 'moon': ['...oooo....','..owwwo....','.owwwo.....','owwwo......','owwwo....o.','owwwwo..owo','.owwwwoowo.','..owwwwwo..','...ooooo...'],
 'coin': ['...ooooo...','..ogwgggo..','.ogwggoggo.','.ogggoogg o'.replace(' ','').ljust(11,'.')[:11],'.oggggoggo.','.oggggoggo.','..ogggggo..','...ooooo...'],
 'bell': ['.....o.....','....ogo....','...ogwgo...','..ogwgggo..','..ogwgggo..','..ogggggo..','.oggggggго.'.replace('г','g').replace('о','o'),'ooooooooooo','....orro...','.....oo....'],
 'mic': ['...ooooo...','...orwro...','...orrro...','...orrro...','.w.orrro.w.','.w..ooo..w.','..ww...ww..','....www....','.....w.....','...wwwww...'],
 'cupg': ['.ooooooooo.','oogwggggооo'.replace('о','o'),'o.ogwgggo.o','.oogwgggoo.','...ogggo...','....ogo....','....ogo....','...ooooo...'],
 'clock': ['...ooooo...','..owwwwwo..','.owwwowwwo.','.owwwowwwo.','.owwwooowo.','.owwwwwwwo.','..owwwwwo..','...ooooo...'],
 'swap': ['.......o...','oooooooogo.'.replace('g','o'),'ogggggggggo','ooooooooo..','...........','..ooooooooo','obbbbbbbbbo','.oooooooooo','...o.......'],
 'plus': ['....ooo....','....ono....','....ono....','.ooonnnooo.'[:11],'.onnnnnnno.','.ooonnnooo.','....ono....','....ono....','....ooo....'],
 'minus': ['...........','...........','.ooooooooo.','.orrrrrrro.','.ooooooooo.'],
 'flag': ['oo.........','ogooooooo..','orrrrrrrro.','orrrrrrro..','orrrrrro...','orrrrrrrro.','ogooooooo..','oo.........','oo.........'],
 'send': ['oo.........','owoo.......','.owwoo.....','.owwwwoo...','.owwwwwwoo.','.owwwwoo...','.owwoo.....','owoo.......','oo.........'],
}
def icon(cv, n, x, y):
    rows = IC[n]
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch in K: cv.p(x + i, y + j + (10 - len(rows)) // 2, K[ch])
def cut(t, w, f=10):
    words, out, cur = t.split(' '), [], ''
    for k in words:
        if font(f).getlength((cur + ' ' + k).strip()) > w: out.append(cur); cur = k
        else: cur = (cur + ' ' + k).strip()
    return out + [cur]
def para(cv, x, y, t, w, c=CREAM, sh=INK):
    for l in cut(t, w): cv.text(x, y, l, c, sh); y += 13
    return y
def warm(cv, x, y, w, h): window(cv, x, y, w, h, A, B)
def card(cv, x, y, w, h, hot=False): cv.box(x, y, w, h, '#8a4c4a' if hot else CARD, INK, '#d08a62' if hot else EDGE, '#4d2a3d')
def btn(cv, x, y, w, t, main=True, h=24, ic=None):
    if main: cv.box(x, y, w, h, '#f5b23e', INK, '#fff0a8'); cv.r(x + 1, y + h - 4, w - 2, 3, '#c8752e')
    else: cv.box(x, y, w, h, '#7c4653', INK, '#b5705a'); cv.r(x + 1, y + h - 3, w - 2, 2, '#4d2a3d')
    tw = round(font().getlength(t)) + (15 if ic else 0); tx = x + (w - tw) // 2
    if ic: icon(cv, ic, tx, y + h // 2 - 6); tx += 15
    cv.text(tx, y + h // 2 - 7, t, INK if main else CREAM, None if main else INK)
def tile(cv, x, y, w, h, ic, t, hot=False):
    card(cv, x, y, w, h, hot); icon(cv, ic, x + w // 2 - 5, y + 5); cv.text(0, y + h - 16, t, CREAM, INK, center=x + w // 2)
def field(cv, x, y, w, t, h=24, ic='mic'):
    cv.box(x, y, w, h, '#2c1729', INK, '#1d0f1e', EDGE); cv.text(x + 7, y + h // 2 - 7, t, '#c99a94', None)
    if ic: icon(cv, ic, x + w - 17, y + h // 2 - 6)
def section(cv, x, y, t, right=None, w=None):
    cv.r(x, y + 3, 2, 8, AMB); cv.text(x + 6, y, t, '#ffdf94')
    if right: cv.text(0, y, right, SOFT, right=x + w)
def chev(cv, x, y, c=SOFT): cv.sprite(['o...', 'oo..', '.oo.', '..oo', '.oo.', 'oo..', 'o...'], {'o': c}, x, y)
def rbtn(cv, x, y, kind):
    cv.box(x, y, 24, 24, '#7c4653', INK, '#d08a62', '#4d2a3d')
    if kind == 'down': cv.sprite(['oo.....oo', '.oo...oo.', '..oo.oo..', '...ooo...', '....o....'], {'o': CREAM}, x + 8, y + 10)
    if kind == 'back': cv.sprite(['....oo', '...oo.', '..oo..', '.oo...', 'oo....', '.oo...', '..oo..', '...oo.', '....oo'], {'o': CREAM}, x + 8, y + 8)
    if kind == 'more': [cv.r(x + 6 + k * 5, y + 11, 2, 2, CREAM) for k in range(3)]
    if kind == 'plus': cv.r(x + 11, y + 6, 3, 12, CREAM); cv.r(x + 6, y + 11, 13, 2, CREAM)
    if kind == 'x': [(cv.r(x + 8 + k, y + 8 + k, 2, 1, CREAM), cv.r(x + 15 - k, y + 8 + k, 2, 1, CREAM)) for k in range(8)]
def sheet(cv, y, title, sub, dim=.28, x='x'):
    for j in range(y):
        for i in range(W): cv.px[i, j] = mix(cv.px[i, j], '#1a0e1f', dim)
    warm(cv, 2, y, W - 4, H - y + 8); cv.r(W // 2 - 14, y + 5, 28, 2, '#b5814a')
    cv.text(13, y + 10, sub, SOFT); cv.text(13, y + 23, title, '#ffe08a')
    if x: rbtn(cv, W - 37, y + 11, x)
def scale(cv, x, y, w, label, val, tag='TERV', off=0):
    card(cv, x, y, w, 60); cv.text(x + 6, y + 2, label, SOFT)
    if tag: cv.text(0, y + 2, tag, AMB, right=x + w - 5)
    cv.text(0, y + 13, val, CREAM, INK, size=20, center=x + w // 2)
    cv.box(x + 5, y + 40, w - 10, 15, '#2c1729', INK)
    for k in range(-5, 6):
        px = x + w // 2 + k * 8 + off
        if x + 8 < px < x + w - 8: cv.r(px, y + (43 if k % 5 == 0 else 47), 1, 9 if k % 5 == 0 else 5, SOFT if k % 5 == 0 else '#9a6a6a')
    cv.r(x + w // 2 - 1, y + 38, 3, 17, AMB); cv.sprite(['ooooo', '.ooo.', '..o..'], {'o': AMB}, x + w // 2 - 2, y + 37)
def chips(cv, x, y, w, opts, sel):
    n = len(opts); ws = [round(font().getlength(o)) + 12 for o in opts]; gap = max(2, (w - sum(ws)) // max(1, n - 1)) if sum(ws) < w else 2; px = x
    for i, o in enumerate(opts):
        ww = ws[i] + (max(0, (w - sum(ws) - 4 * (n - 1)) // n)); cv.box(px, y, ww, 20, '#f5b23e' if i == sel else '#7c4653', INK, '#fff0a8' if i == sel else '#b5705a')
        cv.text(0, y + 3, o, INK if i == sel else CREAM, None, center=px + ww // 2); px += ww + 4
def tick(cv, x, y): cv.box(x, y, 12, 12, '#4f9a5a', INK, '#a8e09a'); cv.sprite(['......o', '.....oo', 'o...oo.', 'oo.oo..', '.ooo...', '..o....'], {'o': '#fff'}, x + 3, y + 3)
def whud(cv, place, when):
    warm(cv, 6, 34, W - 12, 33); cv.text(13, 39, place, '#ffe08a'); cv.text(0, 39, when, SOFT, right=W - 13)
    heart(cv, 13, 54); bar(cv, 23, 54, 78, .86, RED); bolt(cv, 114, 54); bar(cv, 122, 54, 84, .62, BLUE)
def tall(scene, h, at):
    """a room on top that scrolls away, warm page below"""
    cv = Cv(W, h); cv.im.paste(scene.im.crop((0, 0, W, at)), (0, 0)); cv.grad(0, at, W, h - at, ['#6a3846', '#4d2a40', '#351d33']); 
    cv.r(0, at, W, 1, INK); cv.r(0, at + 1, W, 2, '#d99a5f'); cv.r(0, at + 3, W, 1, INK); return cv
def tabs(cv, y, names, sel=0):
    w = (W - 12 - 3 * (len(names) - 1)) // len(names)
    for i, n in enumerate(names):
        x = 6 + i * (w + 3); cv.box(x, y, w, 19, '#f5b23e' if i == sel else '#7c4653', INK, '#fff0a8' if i == sel else '#b5705a'); cv.text(0, y + 3, n, INK if i == sel else CREAM, None, center=x + w // 2)

# ---------- food ----------
def food_page():
    cv = tall(S.canteen(False), 800, 240); whud(cv, 'Kantin', 'H 18:42'); y = 250; tabs(cv, y, ['Ma', 'Receptek', 'Kamra', 'Hét'])
    warm(cv, 6, 274, W - 12, 118); section(cv, 14, 281, 'Ami még belefér'); cv.text(14, 294, '907', '#ffe08a', size=20); cv.text(54, 303, 'kcal', SOFT); cv.text(0, 303, '1443 / 2350', SOFT, right=W - 14)
    for i, (n, v, t, c) in enumerate((('Fehérje', .47, 'még 87 g', RED), ('Szénhidrát', .6, 'még 104 g', GOLD), ('Zsír', .64, 'még 29 g', GREEN))):
        cv.text(14, 324 + i * 20, n); bar(cv, 76, 329 + i * 20, 68, v, c); cv.text(0, 324 + i * 20, t, SOFT, right=W - 14)
    btn(cv, 6, 398, W - 12, 'Étkezés rögzítése', ic='bowl')
    section(cv, 8, 432, 'Mai étkezések', '2 kész', W - 16)
    for i, (n, w, p, f, d) in enumerate((('Zabkása áfonyával', 'Reggeli 7:35 · 523 kcal', '82', '#8d7bd0', (86, 92, 78, 64)), ('Csirkés tál rizzsel', 'Ebéd 12:40 · 920 kcal', '88', '#f2b04a', (91, 84, 90, 80)))):
        yy = 448 + i * 102; warm(cv, 6, yy, W - 12, 98); cv.box(14, yy + 9, 34, 34, '#b0723f', INK, '#f0b878'); cv.box(17, yy + 12, 28, 28, '#8a5534', '#8a5534')
        cv.ball(31, yy + 26, 13, 11, ['#b9accb', '#f4efe6', '#fff']); cv.ball(31, yy + 25, 9, 7, [mix(f, '#000', .3), f, mix(f, '#fff', .4)], '#8a5534', .12, i); [cv.r(26 + k * 4, yy + 21 + k % 2 * 3, 2, 2, ('#6dbb55', '#e8574a', '#fff6e0')[k]) for k in range(3)]
        cv.text(55, yy + 8, n, CREAM); cv.text(55, yy + 21, w, SOFT); star(cv, 56, yy + 37); cv.text(67, yy + 33, p + ' pont', '#ffe08a'); chev(cv, W - 20, yy + 22)
        for k in range(8):
            v = d[k % 4] - (k // 4) * 5; x = 14 + k * 24; cv.box(x, yy + 51, 22, 37, '#2c1729', INK); q = round(20 * (v - 40) / 60); c = ('#e8574a', '#f2b934', '#6dbb55', '#5fc0e8', '#a98de0', '#f08a5a', '#4fb5a5', '#e47fae')[k]
            cv.r(x + 2, yy + 72 - q, 18, q, c); cv.r(x + 2, yy + 72 - q, 18, 1, mix(c, '#fff', .5)); cv.text(0, yy + 73, str(v), CREAM, None, center=x + 11)
    warm(cv, 6, 654, W - 12, 60); icon(cv, 'moon', 14, 664); cv.text(32, 661, 'Vacsora', CREAM); cv.text(0, 661, '19:00–20:30', SOFT, right=W - 14); cv.text(32, 675, 'A tervben: lazac burgonyával', SOFT); cv.text(32, 690, 'Kihagyom', AMB); cv.text(100, 690, 'Ezt ettem', AMB)
    warm(cv, 6, 720, W - 12, 60); section(cv, 14, 726, 'Víz', '1,5 / 2,5 l', W - 28)
    for k in range(8): x = 15 + k * 20; cv.box(x, 743, 15, 25, '#2c1729', INK); (k < 5) and (cv.r(x + 1, 750, 13, 17, '#3cb4e8'), cv.r(x + 1, 750, 13, 1, '#c8f4ff'), cv.r(x + 3, 753, 1, 10, '#8ad8f5'))
    rbtn(cv, 180, 743, 'plus'); return cv
def food_log():
    cv = S.canteen(False); whud(cv, 'Kantin', 'H 18:42'); y = 232; sheet(cv, y, 'Mit ettél?', 'Vacsora · 18:42', .18)
    cv.box(12, y + 42, W - 24, 52, '#8a4c4a', INK, '#f0a878', '#4d2a3d'); cv.ball(40, y + 68, 19, 18, ['#a5603f', '#f0a05a', '#ffd590']); icon(cv, 'cam', 35, y + 62); cv.text(70, y + 48, 'Lefotózom', '#ffe9b0'); cv.text(70, y + 62, 'Boop felismeri és', SOFT); cv.text(70, y + 75, 'kiszámolja', SOFT); chev(cv, W - 25, y + 64)
    for i, (a, t) in enumerate((('book', 'Recept'), ('bowl', 'Kamra'), ('bar', 'Vonalkód'), ('rep', 'Szokásos'))): tile(cv, 12 + i * 50, y + 99, 47, 37, a, t)
    field(cv, 12, y + 142, W - 24, 'Írd le vagy mondd el…', 28); cv.text(13, y + 175, 'Mikor?', SOFT); chips(cv, 52, y + 172, 156, ['Most', 'Ma korábban', 'Más'], 0)
    btn(cv, 12, y + 200, W - 24, 'Kiszámolom'); return cv
def food_draft():
    cv = S.canteen(False); whud(cv, 'Kantin', 'H 18:43'); y = 160; sheet(cv, y, 'Így gondolom', 'Vacsora · 18:42', .25)
    for i, (n, g, k, c) in enumerate((('Sült csirkemell', '250 g', '412', '#e0a565'), ('Párolt rizs', '300 g', '390', '#fff3d8'), ('Olívaolaj', '10 g', '90', '#b5c850'))):
        yy = y + 41 + i * 43; card(cv, 12, yy, W - 24, 40); cv.ball(27, yy + 19, 10, 9, [mix(c, '#3a1f2f', .5), c, mix(c, '#fff', .4)]); cv.text(43, yy + 3, n); cv.text(0, yy + 3, k + ' kcal', '#ffe08a', right=W - 18)
        bx = 43; cv.box(bx, yy + 19, 17, 17, '#8a4c4a', INK, '#d08a62'); cv.r(bx + 5, yy + 27, 7, 2, CREAM); cv.text(0, yy + 20, g, CREAM, center=85); cv.box(110, yy + 19, 17, 17, '#8a4c4a', INK, '#d08a62'); cv.r(115, yy + 27, 7, 2, CREAM); cv.r(117, yy + 25, 2, 7, CREAM); cv.text(0, yy + 20, 'Leveszem', SOFT, right=W - 18)
    yy = y + 172; cv.text(13, yy, 'Teszek még hozzá', SOFT)
    for i, (a, t) in enumerate((('cam', 'Fotó'), ('book', 'Recept'), ('bowl', 'Kamra'), ('bar', 'Vonalkód'))): tile(cv, 12 + i * 50, yy + 14, 47, 34, a, t)
    card(cv, 12, yy + 53, W - 24, 34, True); cv.text(18, yy + 55, '892 kcal', '#ffe08a'); cv.text(0, yy + 55, 'belefér a napba', '#c8f0a0', right=W - 18); cv.text(18, yy + 69, 'Fehérje 84 g · Szénh. 84 g · Zsír 22 g', CREAM)
    btn(cv, 12, yy + 93, W - 24, 'Mentem'); cv.text(0, yy + 121, 'Addig semmi nem mentődik el.', SOFT, center=W // 2); return cv

# ---------- training ----------
def gym_page():
    cv = tall(S.gym(False), 760, 270); whud(cv, 'Vaskohó', 'H 17:05'); tabs(cv, 279, ['Ma', 'Blokk', 'Gyakorlat', 'Napló'])
    warm(cv, 6, 303, W - 12, 84); section(cv, 14, 310, 'Mai edzés', '3. hét · 2. nap', W - 28); cv.text(14, 324, 'Nyomónap', '#ffe08a', size=20); cv.text(14, 350, '5 gyakorlat · 16 szett · kb. 62 perc', CREAM)
    for k in range(16): cv.box(14 + k * 12, 370, 10, 7, '#2c1729', INK)
    btn(cv, 6, 393, W - 12, 'Edzés indítása', ic='dumb')
    section(cv, 8, 427, 'A mai gyakorlatok')
    for i, (n, s, m) in enumerate((('Fekvenyomás', '3 szett · 70 kg × 8', 'Mell'), ('Ferde nyomás', '3 szett · 26 kg × 10', 'Mell felső'), ('Vállból nyomás', '3 szett · 42,5 kg × 8', 'Váll'), ('Oldalemelés', '4 szett · 12 kg × 14', 'Váll közép'), ('Tricepsz letolás', '3 szett · 32 kg × 12', 'Tricepsz'))):
        yy = 443 + i * 38; card(cv, 6, yy, W - 12, 35); cv.box(11, yy + 4, 27, 27, '#2c3a5c', INK, '#6a88b5'); icon(cv, 'dumb', 19, yy + 13); cv.text(44, yy + 4, n); cv.text(44, yy + 18, s, SOFT); cv.text(0, yy + 4, m, '#ffdf94', right=W - 12)
    warm(cv, 6, 637, W - 12, 106); section(cv, 14, 644, 'Izmok ezen a héten')
    for i, (n, a, b) in enumerate((('Mell', 9, 14), ('Váll', 8, 16), ('Hát', 12, 14), ('Láb', 6, 12))):
        yy = 660 + i * 19; cv.text(14, yy, n); [cv.box(50 + k * 7, yy + 4, 6, 7, '#f5b23e' if k < a else '#2c1729', INK) for k in range(b)]; cv.text(0, yy, f'{a}/{b}', SOFT, right=W - 13)
    return cv
def player_head(cv, done):
    rbtn(cv, 6, 36, 'down'); rbtn(cv, W - 30, 36, 'more'); warm(cv, 34, 34, W - 68, 30); cv.text(0, 36, 'Edzés', '#ffe08a', center=W // 2); cv.text(0, 48, f'24 perc · {done} / 16 szett', SOFT, center=W // 2)
    x = 8
    for g in (3, 3, 3, 4, 3):
        for k in range(g):
            i = sum((3, 3, 3, 4, 3)[:0]); n = (x - 8); cv.box(x, 67, 11, 5, '#f5b23e' if player_head.i < done else '#fff3d8' if player_head.i == done else '#4d2a3d', INK); x += 12; player_head.i += 1
        x += 3
    player_head.i = 0
player_head.i = 0
def lift_scene(shift):
    g = S.gym(False); cv = Cv(W, H, '#351d33'); cv.im.paste(g.im.crop((0, shift, W, H)), (0, 0)); cv.px = cv.im.load()
    cv.im.paste(g.im.crop((0, 0, W, 72)), (0, 0)); cv.light('#ffe4d0', [(72, 120, 90, '#ffb070', .3, 1)], (0, 0, W, 200)); return cv
def setrow(cv, y, n, t, st):
    c = CREAM if st else SOFT; cv.text(14, y, f'{n}. szett', SOFT); cv.text(70, y, t, c)
    if st == 2: tick(cv, W - 27, y + 1)
    elif st == 1: cv.text(0, y, 'most', AMB, right=W - 14)
    else: cv.text(0, y, 'terv', '#b5857f', right=W - 14)
def player():
    cv = lift_scene(84); player_head(cv, 4); y = 170; warm(cv, 2, y, W - 4, H - y + 8)
    cv.text(13, y + 8, 'Ferde nyomás', '#ffe08a'); cv.text(0, y + 8, '2. szett / 3', SOFT, right=W - 13); cv.text(13, y + 21, 'Mell felső · kézisúlyzó', SOFT)
    card(cv, 10, y + 37, W - 20, 18); icon(cv, 'book', 15, y + 40); cv.text(31, y + 39, 'Lapockát hátra, lassan le.', CREAM)
    scale(cv, 10, y + 59, 98, 'Súly · kg', '26'); scale(cv, 112, y + 59, 98, 'Ismétlés', '10')
    card(cv, 10, y + 123, W - 20, 24); cv.text(16, y + 128, 'Tartalék · ismétlés'); bx = 138; cv.box(bx, y + 126, 18, 18, '#8a4c4a', INK, '#d08a62'); cv.r(bx + 5, y + 134, 8, 2, CREAM); cv.text(0, y + 128, '2', '#ffe08a', center=171); cv.box(186, y + 126, 18, 18, '#8a4c4a', INK, '#d08a62'); cv.r(191, y + 134, 8, 2, CREAM); cv.r(194, y + 131, 2, 8, CREAM)
    cv.box(10, y + 151, 34, 15, '#f5b23e', INK); cv.text(0, y + 151, 'TERV', INK, None, center=27); cv.text(50, y + 151, '26 kg · 10 ismétlés · 2 tartalék', CREAM)
    card(cv, 10, y + 171, W - 20, 52); setrow(cv, y + 174, 1, '26 kg × 11 · 2', 2); setrow(cv, y + 190, 2, '26 kg × 10 · 2', 1); setrow(cv, y + 206, 3, '26 kg × 10 · 1', 0)
    btn(cv, 10, y + 229, W - 20, 'Kész · a terv szerint', h=28); return cv
def camp(night=False, hero=True):
    cv = Cv(W, H); cv.grad(0, 0, W, 130, ['#1d1a4a', '#3c2a6a', '#7a3f7a', '#c9606a', '#f5935a'] if night else ['#5a4a9a', '#b5608a', '#f0805a', '#ffb860', '#ffe09a'])
    rnd = random.Random(5); [cv.p(rnd.randint(0, W), rnd.randint(0, 90), '#ffe9c8') for _ in range(60 if night else 12)]
    if not night: cv.ball(160, 118, 22, 22, ['#ffd070', '#fff0b0', '#fffbe0'], None)
    for base, amp, c in ((122, 22, '#8d4a78' if not night else '#4a2a68'), (136, 14, '#5d3560' if not night else '#351f55')):
        for x in range(W): t = int(base - amp * abs(math.sin(x / 37 + base)) - 2 * math.sin(x / 6)); cv.r(x, t, 1, 160 - t, c)
    for y in range(136, H):
        for x in range(W): cv.p(x, y, ('#5f7a45', '#6f8d4a', '#86a552')[dith(x, y, .5 + .5 * math.sin(x / 25 + y / 30), 3)])
    for _ in range(160): x, y = rnd.randint(0, W), rnd.randint(140, H); cv.p(x, y, '#47643f'); cv.p(x + 1, y - 1, '#47643f')
    for k, (a, b) in enumerate(((14, 150), (34, 144), (190, 146), (208, 154), (176, 141))): tree(cv, a, b, k, k % 2 == 0)
    cv.shadow(108, 204, 34, 9, .5)
    for a in range(9): t = a * 2 * math.pi / 9; cv.ball(108 + 22 * math.cos(t), 200 + 9 * math.sin(t), 5, 4, ['#59526f', '#8d87a8', '#c9c2e6'])
    for d in (-1, 1): cv.d.line((108 - 13 * d, 203, 108 + 13 * d, 193), fill=O, width=6); cv.d.line((108 - 12 * d, 203, 108 + 12 * d, 193), fill='#8a5534', width=3)
    for r, h, c in ((11, 22, '#e8533f'), (8, 17, '#ff8a3a'), (6, 12, '#ffc84d'), (3, 7, '#fff6c0')):
        for j in range(h): q = r * math.sin(math.pi * min(1, (j + 2) / (h + 1)) ** .75); o = 1.6 * math.sin(j / 3 + r); cv.r(round(108 - q + o), 178 + (22 - h) + j, max(1, round(2 * q)), 1, c)
    for _ in range(16): cv.p(108 + rnd.randint(-14, 14), rnd.randint(130, 178), rnd.choice(('#ffd070', '#ff9a55')))
    cv.shadow(52, 213, 26, 5); cv.ball(52, 207, 25, 7, ['#5a3527', '#8a5534', '#b5774a']); cv.ball(30, 207, 5, 6, ['#b5814a', '#f0c890'])
    if hero: person(cv, 48, 182, HERO, 's', None, sh=False)
    orb(cv, 154, 186, 11); cv.sprite(['..ww..', '.wwww.', '..ww..'], {'w': '#fff6c8'}, 151, 170)
    cv.light('#a884a8' if not night else '#6f62a8', [(108, 192, 108, '#ffa050', 1.0, 1.05), (154, 186, 46, '#ffd080', .8, 1), (160, 110, 90, '#ffb070', .45 if not night else .1, 1)]); return cv
def tree(cv, x, y, s, pine): S.tree(cv, x, y, s, pine)
def rest():
    c0 = camp(); cv = Cv(W, H, '#351d33'); cv.im.paste(c0.im.crop((0, 20, W, H)), (0, 0)); cv.px = cv.im.load(); player_head(cv, 5); y = 206; warm(cv, 2, y, W - 4, H - y + 8)
    cv.text(13, y + 8, 'Pihenő', '#ffe08a'); cv.text(0, y + 4, '1:24', CREAM, INK, size=20, right=W - 13); cv.box(12, y + 30, W - 24, 13, '#2c1729', INK); cv.grad(13, y + 31, 124, 11, ['#ffe08a', '#f5a03e', '#d9603f']); cv.r(13, y + 31, 124, 1, '#fff6c8'); cv.r(135, y + 29, 3, 15, '#fff6c8')
    card(cv, 10, y + 49, W - 20, 48, True); cv.ball(28, y + 73, 12, 12, ['#3f7a4a', '#6dbb55', '#c8f08a']); cv.sprite(['...o...', '..ooo..', '.ooooo.', '...o...', '...o...', '...o...'], {'o': '#fff'}, 25, y + 70)
    cv.text(47, y + 51, '2. szett · 26 kg × 11', SOFT); cv.text(47, y + 65, 'Erősebb a tervnél', '#ffe9a0'); cv.text(47, y + 79, 'Eggyel több ismétlés ment.', CREAM)
    card(cv, 10, y + 101, W - 20, 52); setrow(cv, y + 104, 1, '26 kg × 11 · 2', 2); setrow(cv, y + 120, 2, '26 kg × 11 · 2', 2); setrow(cv, y + 136, 3, '26 kg × 10 · 1', 0)
    card(cv, 10, y + 157, W - 20, 35); cv.box(15, y + 162, 25, 25, '#2c3a5c', INK, '#6a88b5'); icon(cv, 'dumb', 22, y + 170); cv.text(46, y + 160, 'Következik · 3. szett / 3', AMB); cv.text(46, y + 174, 'Ferde nyomás · 26 kg × 10', CREAM)
    btn(cv, 10, y + 198, 78, '+30 mp', False, 28); btn(cv, 92, y + 198, W - 102, 'Tovább', True, 28); return cv
def debrief():
    cv = lift_scene(84); player_head(cv, 6); y = 208; sheet(cv, y, 'Hogy ment a Ferde nyomás?', 'Három gyors kérdés', .15, None)
    for i, (q, o, s) in enumerate((('Pumpa · érzed?', ['Semmi', 'Enyhe', 'Jó', 'Brutális'], 2), ('Ízületi fájdalom', ['Nincs', 'Enyhe', 'Erős'], 0), ('Akarunk még?', ['Kevés volt', 'Pont jó', 'Sok volt'], 1))):
        yy = y + 42 + i * 58; card(cv, 10, yy, W - 20, 54); section(cv, 16, yy + 5, q); chips(cv, 15, yy + 25, W - 30, o, s)
    btn(cv, 10, y + 222, W - 20, 'Mentés · tovább', h=28); return cv
def ex_menu():
    cv = lift_scene(84); player_head(cv, 4); y = 144; sheet(cv, y, 'Ferde nyomás', 'Mit csinálunk ezzel?', .25)
    for i, (a, t) in enumerate((('book', 'Jegyzet a gyakorlathoz'), ('spark', 'Eligazítás: a mai edzés'), ('swap', 'Ma mást csinálok helyette'), ('rep', 'Lecserélem a blokkban is'), ('cupg', 'Rekordok'), ('cam', 'Technika'), ('plus', 'Egy szettel több'), ('minus', 'Egy szettel kevesebb'), ('dumb', 'Foglalt a gép, mást csinálok'), ('clock', 'Később csinálom meg'), ('moon', 'Kihagyom ezt a gyakorlatot'), ('flag', 'Befejezem · 12 szett hátra'))):
        yy = y + 41 + i * 23; card(cv, 10, yy, W - 20, 21, i == 11); icon(cv, a, 17, yy + 5); cv.text(35, yy + 4, t); chev(cv, W - 20, yy + 7)
    return cv

# ---------- day ----------
def plus():
    cv = S.worldmap(False); whud(cv, 'Derűvölgy', 'H 16:20'); y = 176; sheet(cv, y, 'Mit rögzítesz?', 'Gyors rögzítés', .22)
    field(cv, 12, y + 41, W - 24, 'Mondd vagy írd le…', 24); cv.text(13, y + 69, 'Étel', SOFT)
    for i, (a, t) in enumerate((('cam', 'Fotó'), ('pen', 'Szöveg'), ('bar', 'Vonalkód'), ('book', 'Recept'), ('bowl', 'Kamra'), ('cup', 'Ital'))): tile(cv, 12 + i % 3 * 66, y + 83 + i // 3 * 36, 64, 34, a, t)
    for i, (a, t) in enumerate((('drop', 'Víz'), ('leaf', 'Kiegészítők'), ('dumb', 'Edzés'), ('ball', 'Sport'), ('scale', 'Súly'), ('spark', 'Check-in'), ('book', 'Napló'), ('moon', 'Alvás'), ('coin', 'Kiadás'), ('bell', 'Emlékeztető'))):
        x, yy = 12 + i % 2 * 99, y + 160 + i // 2 * 24; card(cv, x, yy, 97, 22); icon(cv, a, x + 6, yy + 5); cv.text(x + 23, yy + 4, t)
    return cv
def checkin():
    cv = S.worldmap(False); whud(cv, 'Derűvölgy', 'H 16:02'); y = 250; sheet(cv, y, 'Mennyi energiád van?', 'Délután · 1 / 6', .12)
    cv.text(0, y + 41, '6', '#ffe08a', INK, size=30, center=W // 2)
    for k in range(10):
        x = 14 + k * 19; h = 10 + k * 3; c = mix('#e8574a', '#ffd34d', k / 9); cv.box(x, y + 122 - h, 16, h, c if k < 6 else '#4d2a3d', INK, mix(c, '#fff', .5) if k < 6 else None); cv.text(0, y + 124, str(k + 1), CREAM if k == 5 else SOFT, None, center=x + 8)
    star(cv, 14 + 5 * 19 + 5, y + 86); cv.text(0, y + 142, 'Koppints vagy húzd · legutóbb 7 volt', SOFT, center=W // 2)
    btn(cv, 12, y + 162, 70, 'Kihagyom', False, 28); btn(cv, 86, y + 162, W - 98, 'Tovább', True, 28); cv.text(0, y + 197, 'Most csak ennyi', AMB, center=W // 2); return cv
def sleep():
    cv = tall(S.home(False, True), 740, 284); whud(cv, 'Otthon', 'K 7:04'); tabs(cv, 293, ['Ma', 'Hét', 'Előzmények'])
    warm(cv, 6, 317, W - 12, 92); section(cv, 14, 324, 'Az éjszaka', '84 pont', W - 28); cv.text(14, 338, 'Kipihented magad', '#ffe08a', size=20); para(cv, 14, 364, 'Jól kezdődött az éjszaka: 12 perccel korábban aludtál el, mint szoktál.', W - 30)
    for i, (v, l) in enumerate((('7ó 12p', 'alvás'), ('1ó 36p', 'mély alvás'), ('52', 'pulzus'))): x = 6 + i * 70; card(cv, x, 415, 67, 40); cv.text(0, 419, v, '#ffe08a', center=x + 33); cv.text(0, 434, l, SOFT, center=x + 33)
    warm(cv, 6, 461, W - 12, 120); section(cv, 14, 468, 'Az éjszaka menete'); L = [(0, 4), (1, 8), (2, 16), (1, 10), (0, 3), (1, 12), (2, 20), (1, 9), (3, 3), (1, 12), (0, 3), (2, 10), (1, 14), (0, 8), (1, 12), (0, 12)]; col = ['#f5a860', '#e0788a', '#8d5fc0', '#fff0b0']
    for k, n in enumerate(('Ébren', 'REM', 'Könnyű', 'Mély')): cv.text(14, 483 + k * 19, n, SOFT); cv.r(56, 490 + k * 19, 146, 1, '#6a3d4c')
    x = 56; py = None; row = {3: 0, 0: 1, 1: 2, 2: 3}
    for s, w in L:
        w = round(w * 146 / sum(q for _, q in L)); yy = 485 + row[s] * 19
        if py is not None: a, b = sorted((py, yy)); cv.r(x, a + 5, 1, b - a, '#c98a7a')
        cv.box(x, yy, w + 1, 11, col[s], INK, mix(col[s], '#fff', .5)); x += w; py = yy
    for k, t in enumerate(('23', '1', '3', '5')): cv.text(58 + k * 42, 562, t, SOFT)
    warm(cv, 6, 587, W - 12, 76); orb(cv, 26, 612, 9); cv.text(44, 593, 'Boop', '#ffe08a'); para(cv, 44, 606, 'Mára bírod a nehezebb edzést. Este 22:45-kor érdemes lefeküdni.', W - 62); cv.text(0, 645, 'Miért?', AMB, right=W - 14)
    warm(cv, 6, 669, W - 12, 60); section(cv, 14, 675, 'Az utolsó 7 éjszaka')
    for k, v in enumerate((6.4, 7.1, 6.8, 7.9, 6.2, 7.0, 7.2)): q = round((v - 5) * 11); x = 18 + k * 27; cv.box(x, 722 - q, 20, q, '#f5b23e' if k == 6 else '#9a6ac0', INK, '#fff0a8' if k == 6 else '#d0b0f0')
    return cv
def court():
    cv = camp(False, False); c2 = Cv(W, H); c2.im.paste(cv.im.crop((0, 0, W, 138)), (0, 0)); cv = c2
    for y in range(136, H):
        for x in range(W): cv.p(x, y, ('#d9a05f', '#e8b870', '#f5cc88')[dith(x, y, .5 + .4 * math.sin(x / 19 + y / 11), 3)])
    cv.grad(0, 124, W, 14, ['#3f8ab5', '#62b0d0', '#f0c890']); cv.d.polygon([(22, 152), (198, 152), (214, 222), (6, 222)], outline='#fff6e0', width=2)
    for x in (14, 204): cv.shadow(x, 206, 6, 2); cv.box(x - 2, 132, 5, 74, '#e8574a', O, '#ffb0a0')
    for j in range(140, 166, 5): cv.r(17, j, 185, 1, '#fff6e0')
    for i in range(17, 202, 5): cv.r(i, 140, 1, 26, '#e8dcc8')
    cv.r(17, 138, 185, 3, '#ffffff'); cv.r(17, 165, 185, 2, '#f2b934'); person(cv, 60, 188, HERO, 'b'); person(cv, 136, 192, GUEST, 'b', 'bun'); person(cv, 96, 141, COACH, 'f', 'band'); person(cv, 150, 139, ELDER, 'f')
    for i in range(17, 202, 5): cv.p(i, 152, '#fff6e0')
    cv.shadow(116, 214, 7, 2); cv.ball(114, 112, 8, 8, ['#d98a3a', '#ffd34d', '#fff6c0']); cv.d.arc((106, 98, 126, 122), 60, 170, fill='#b5653a'); orb(cv, 190, 178)
    cv.light('#dcb4b0', [(160, 110, 130, '#ffb070', .4, 1), (190, 178, 40, '#ffd080', .4, 1)], (0, 136, W, H - 136)); return cv
def sport():
    cv = court(); whud(cv, 'Homokpálya', 'Cs 19:48'); y = 206; sheet(cv, y, 'Mit sportoltál?', 'Sport rögzítése', .08)
    card(cv, 10, y + 41, W - 20, 33, True); icon(cv, 'ball', 18, y + 52); cv.text(37, y + 43, 'Az órádról', AMB); cv.text(37, y + 57, 'Röplabda · 78 perc · 612 kcal', CREAM)
    card(cv, 10, y + 78, W - 20, 62); section(cv, 16, y + 82, 'Milyen nehéz volt?', 'kemény', W - 32)
    for k in range(10): c = mix('#f2b934', '#e8574a', k / 9); cv.box(15 + k * 19, y + 101, 17, 30, c if k == 6 else '#7c4653', INK, '#fff0a8' if k == 6 else '#b5705a'); cv.text(0, y + 109, str(k + 1), INK if k == 6 else CREAM, None, center=15 + k * 19 + 9)
    for i, (t, v) in enumerate((('Hány szettet játszottál?', '4'), ('Hogy bírta a vállad?', '3'))):
        yy = y + 144 + i * 27; card(cv, 10, yy, W - 20, 25); cv.text(16, yy + 5, t); cv.box(146, yy + 4, 17, 17, '#8a4c4a', INK, '#d08a62'); cv.r(151, yy + 12, 7, 2, CREAM); cv.text(0, yy + 5, v, '#ffe08a', center=175); cv.box(187, yy + 4, 17, 17, '#8a4c4a', INK, '#d08a62'); cv.r(192, yy + 12, 7, 2, CREAM); cv.r(194, yy + 10, 2, 7, CREAM)
    field(cv, 10, y + 199, W - 20, 'Jegyzet…', 22, None); btn(cv, 10, y + 225, W - 20, 'Mentés'); return cv
def boop():
    cv = camp(); rbtn(cv, 6, 36, 'back'); warm(cv, 34, 34, W - 40, 26); cv.text(42, 40, 'Boop a tábortűznél', '#ffe08a')
    y = 218; warm(cv, 2, y, W - 4, H - y + 8); cv.text(12, y + 7, 'Boop látja · most', SOFT)
    x = 10
    for a, t in (('moon', '7ó 12p'), ('dumb', 'edzés ma'), ('bowl', '907 kcal')): w = 20 + round(font().getlength(t)); card(cv, x, y + 21, w, 18); icon(cv, a, x + 4, y + 24); cv.text(x + 18, y + 23, t); x += w + 3
    cv.box(64, y + 45, 146, 31, '#f5b23e', INK, '#fff0a8'); cv.text(70, y + 47, 'Bírni fogom ma a nehéz', INK, None); cv.text(70, y + 60, 'edzést?', INK, None)
    orb(cv, 16, y + 92, 8); cv.box(29, y + 82, 181, 85, '#fff3d8', INK, '#fff', '#d9b08a'); para(cv, 36, y + 85, 'Igen. Jól aludtál, és tegnap pihentél, ezért maradhat a 70 kg. Ebéd óta viszont eltelt 5 óra: egyél előtte valami könnyűt. Ha nehezebb a vártnál, elég a 67,5 kg.', 168, INK, None)
    cv.text(0, y + 171, 'Miért?', AMB, right=W - 12)
    for i, t in enumerate(('Mit egyek előtte?', 'Mikor feküdjek le?')): w = 98; card(cv, 10 + i * 101, y + 187, w, 20); cv.text(0, y + 190, t, CREAM, center=10 + i * 101 + w // 2)
    field(cv, 10, y + 212, W - 48, 'Kérdezd Boopot…', 26); cv.box(W - 34, y + 212, 24, 26, '#f5b23e', INK, '#fff0a8'); icon(cv, 'send', W - 27, y + 220); return cv
def season():
    h = 820; cv = Cv(W, h); rnd = random.Random(9)
    for y in range(h):
        for x in range(W):
            v = y / h + .05 * math.sin(x / 17) + .03 * math.sin(y / 13); c = ('#b58a7a', '#c79a78', '#cfa763', '#a9a855', '#83a552', '#6fa050')
            cv.p(x, y, c[dith(x, y, v, 6)])
    cv.grad(0, 0, W, 130, ['#5a4a9a', '#c0688f', '#f5935f', '#ffd08a'])
    for mx, my, r in ((30, 170, 70), (190, 172, 76), (110, 176, 98)):
        for j in range(r):
            q = round(j * .95); y = my - r + j
            for x in range(mx - q, mx + q + 1): lit = x > mx + q * .1 + 3 * math.sin(j / 3); cv.p(x, y, (('#e0907a' if lit else '#8d5478') if j > r * .32 + 3 * math.sin(x / 2) else ('#fff0d8' if lit else '#e0b0c0')))
            cv.p(mx - q, y, INK); cv.p(mx + q, y, INK)
    for x in range(W): t = 168 + int(3 * math.sin(x / 11)); cv.r(x, t, 1, 14, '#b58a7a'); cv.p(x, t, '#e0b89a')
    cv.box(102, 92, 18, 34, '#8d7bd0', O, '#d0c5ff'); [cv.r(103 + k * 7, 88, 3, 5, '#8d7bd0') for k in range(3)]; cv.r(109, 102, 4, 8, '#ffd34d'); cv.r(111, 76, 1, 13, O); cv.sprite(['aaaa..', 'aaaaaa', 'aaaa..'], {'a': '#e84a55'}, 112, 77)
    P = [(110, 776), (56, 706), (150, 640), (66, 570), (154, 500), (62, 430), (152, 360), (80, 290), (110, 200)]
    for col, rr in (('#9a6a45', 8), ('#f0cf94', 6)):
        for (a, b), (c, d) in zip(P, P[1:]):
            for k in range(141): t = k / 140; e = t * t * (3 - 2 * t); x, y = a + (c - a) * e, b + (d - b) * t; cv.d.ellipse((x - rr, y - rr * .6, x + rr, y + rr * .6), fill=col)
    for k in range(34):
        x, y = rnd.choice((rnd.randint(8, 30), rnd.randint(192, 214))), 200 + k * 18
        S.tree(cv, x, y, k, y < 480 or k % 3 == 0)
    N = ['1. hét', '2. hét', '3. hét', '4. hét', '5. hét', 'Könnyítő hét', '7. hét', '8. hét']
    for i, n in enumerate(N):
        a, b = P[i]; done, now = i < 2, i == 2; cv.shadow(a, b + 4, 16, 7); cv.ball(a, b, 14, 10, ['#2f7a52', '#57a957', '#b5e070'] if done else ['#c8752e', '#f5b23e', '#fff0a8'] if now else ['#59526f', '#8d87a8', '#cfd0ea'] if i != 5 else ['#3f6ab5', '#6fb0e8', '#d0f0ff'])
        cv.text(0, b - 7, str(i + 1), '#fff', INK, center=a); done and tick(cv, a + 8, b - 14)
        w = round(font().getlength(n)) + 12; bx = min(W - w - 4, a + 20) if a < 110 else max(4, a - 20 - w); cv.box(bx, b + 5, w, 15, CREAM, INK, '#fff', '#d9a860'); cv.text(bx + 6, b + 6, n, INK, None)
    person(cv, P[2][0] - 8, P[2][1] - 28, HERO, 'f'); orb(cv, P[2][0] + 22, P[2][1] - 22, 7)
    cv.light('#f0d4cc', [(110, 110, 150, '#ffb878', .3, 1), (P[2][0], P[2][1], 80, '#ffe0a0', .45, 1)])
    whud(cv, 'Évad', '3. hét / 8'); warm(cv, 6, 212, W - 12, 60); star(cv, 14, 221); cv.text(25, 218, 'Őszi erőépítés', '#ffe08a'); cv.text(0, 218, '78% tartva', '#c8f0a0', right=W - 14); bar(cv, 14, 235, W - 28, .31, GOLD, 8); cv.text(14, 248, 'Cél: erő és izom, nyugodt tempóban', SOFT); return cv
def journal():
    cv = Cv(W, H); planks(cv, 0, 0, W, H, ('#8a5238', '#965c3f', '#7d4933'), '#4d2a2a', '#c98a5a', 4)
    cv.shadow(112, 244, 108, 190, .55); cv.box(6, 72, 208, 340, '#a33f4a', INK, '#e0786a', '#6a2a40'); cv.box(11, 77, 198, 328, '#c99a68', INK); cv.box(13, 77, 194, 324, '#fff0cf', '#b5855a', '#fffbe8')
    for j in range(152, 392, 13): cv.r(24, j, 172, 1, '#ecd2a5')
    cv.r(20, 78, 1, 322, '#f0a890'); [cv.box(8, 92 + k * 44, 9, 5, '#cfd0ea', INK, '#fff') for k in range(7)]
    cv.text(26, 84, 'Hétfő', '#8d3a4c', '#f0d8b0', size=20); cv.text(26, 108, 'november 30.', '#a5704f', None); orb(cv, 188, 97, 9)
    cv.box(26, 125, 168, 22, '#f5d9a0', '#b5855a'); cv.text(32, 129, 'Egy jó nap: 3 küldetésből 2 kész', '#6a3a30', None)
    for i, (a, t, m) in enumerate((('moon', '7:04', 'Kipihenten ébredtél'), ('bowl', '7:35', 'Zabkása áfonyával'), ('spark', '12:10', 'Energia 7, jó kedv'), ('dumb', '17:05', 'Nyomónap, új rekord'), ('bowl', '18:42', 'Csirke rizzsel'))):
        yy = 154 + i * 26; cv.ball(34, yy + 8, 10, 10, ['#e0b880', '#f5d9a0', '#fffbe8'], '#b5855a'); icon(cv, a, 29, yy + 3); cv.text(50, yy + 2, t, '#b5653a', None); cv.text(90, yy + 2, m, '#4a2a2f', None)
    cv.text(26, 288, 'Amit ma leírtál', '#8d3a4c', None); para(cv, 26, 302, 'Jól esett az edzés, végre nem siettem. Holnap is ilyen nyugodt reggelt szeretnék.', 168, '#4a2a2f', None)
    cv.box(26, 352, 168, 38, '#f5d9a0', '#b5855a'); icon(cv, 'pen', 32, 366); cv.text(50, 357, 'Egy sor a mai napról…', '#a5704f', None); cv.text(50, 371, 'írd vagy mondd el', '#c99a78', None); icon(cv, 'mic', 176, 366)
    cv.box(172, 418, 30, 30, '#f5b23e', INK, '#fff0a8'); cv.light('#b89a9a', [(110, 220, 190, '#ffc890', .5, .85), (30, 40, 120, '#ffa050', .6, 1)])
    whud(cv, 'Napló', 'H 21:30'); btn(cv, 6, 421, W - 12, 'Lezárom a napot', True, 30, 'moon'); return cv
def world():
    cv = S.worldmap(False); whud(cv, 'Derűvölgy', 'H 16:20'); warm(cv, 6, 362, W - 12, 62); star(cv, 14, 371); cv.text(25, 368, 'Fő küldetés', '#ffe08a'); cv.text(0, 368, '3 / 8', SOFT, right=W - 14); cv.text(14, 381, 'Út a Hajnaltoronyhoz', CREAM); bar(cv, 14, 396, W - 28, .38, GOLD); cv.text(14, 406, 'Ma: edzés a Vaskohóban', SOFT)
    for i, (a, t) in enumerate((('book', 'Napló'), ('spark', 'Boop'), ('flag', 'Évad'), ('cupg', 'Karakter'))):
        x = 6 + i * 43 + (i > 1) * 38; card(cv, x, 428, 40, 32); icon(cv, a, x + 15, 431); cv.text(0, 445, t if t != 'Karakter' else 'Te', CREAM, center=x + 20)
    cv.box(92, 424, 36, 36, '#f5b23e', INK, '#fff0a8', '#c8752e'); cv.r(107, 433, 6, 18, INK); cv.r(101, 439, 18, 6, INK); return cv
def hero_page():
    s = S.window; q = S.sheet; old = S.window
    S.window = lambda cv, x, y, w, h: warm(cv, x, y, w, h)
    try: cv = q()
    finally: S.window = old
    M = {'#2b3478': CARD, '#5a67b0': EDGE, '#141a45': '#2c1729', '#1c2350': '#7c4653', '#aab4ea': SOFT, '#cfd6ff': CREAM, '#151a48': '#4a2540', '#232a68': '#7a3a4a', '#40357f': '#b5604a', '#6a3f86': '#e0935a', '#8f9ae0': '#ffd090'}
    M = {rgb(a): rgb(b) for a, b in M.items()}; cv.im.putdata([M.get(p, p) for p in cv.im.getdata()])
    return cv
ALL = [('01-terkep', world), ('02-edzes-oldal', gym_page), ('03-edzes-szett', player), ('04-edzes-piheno', rest), ('05-edzes-kerdesek', debrief), ('06-edzes-menu', ex_menu), ('07-kantin-oldal', food_page), ('08-etel-rogzites', food_log), ('09-etel-vazlat', food_draft), ('10-plusz', plus), ('11-checkin', checkin), ('12-alvas-oldal', sleep), ('13-sport', sport), ('14-boop', boop), ('15-evad', season), ('16-naplo', journal), ('17-karakter', hero_page)]
if __name__ == '__main__':
    os.makedirs('kor-2', exist_ok=True)
    for n, f in ALL:
        if len(sys.argv) > 1 and not any(a in n for a in sys.argv[1:]): continue
        f().save(f'kor-2/{n}.png', 6); print(n, end=' ', flush=True)
