from kit import *; from props import *
import sys
W, H = 220, 478
def dialog(cv, y, who, kind, p, name, lines, opts, sky, h=None):
    h = h or 136; window(cv, 6, y, W - 12, h); portrait(cv, 15, y + 11, p, kind, sky)
    cv.text(76, y + 8, name, '#ffe08a')
    for i, l in enumerate(lines): cv.text(76, y + 23 + i * 13, l)
    cv.r(14, y + 76, W - 28, 1, '#5a67b0')
    for i, o in enumerate(opts):
        yy = y + 82 + i * 16
        if i == 0: cv.r(13, yy - 1, W - 26, 15, '#3b4aa0'); hand(cv, 17, yy + 3)
        cv.text(28, yy, o, '#ffffff' if i == 0 else '#cfd6ff')

def canteen(ui=True):
    cv = Cv(W, H); bricks(cv, 0, 0, W, 140, '#b5654d', '#6d3446'); cv.r(0, 128, W, 14, '#6b3c2b'); cv.r(0, 128, W, 1, '#d99a5f'); cv.r(0, 141, W, 1, O)
    planks(cv, 0, 142, W, 336)
    pane(cv, 12, 80, 34, 34, ['#5a5aa8', '#c0688f', '#f5935f', '#ffd07a'])
    # kitchen: hood, stove, shelves
    cv.sprite(['....oooooooooooooooooooo....'] + ['....ohssssssssssssssssSo....'] * 10 + ['...ohsssssssssssssssssSSo...', '..ohssssssssssssssssssSSSo..', '.ohsssssssssssssssssssSSSSo.', 'oooooooooooooooooooooooooooo'], {'o': O, 'h': '#f0d9a0', 's': '#c08a4a', 'S': '#7f4f3a'}, 60, 69)
    cv.box(58, 105, 32, 38, '#59526f', O, '#8d87a8', '#37304a'); cv.box(63, 117, 22, 17, '#2a2038', '#8d87a8'); cv.grad(65, 121, 18, 11, ['#7a2436', '#e8533f', '#ffb347'])
    cv.box(61, 97, 14, 9, '#7c8aa8', O, '#cfd6e6', '#4a5577'); cv.r(59, 99, 2, 2, O); cv.r(75, 99, 2, 2, O)
    for a, b, r in ((66, 92, 3), (70, 86, 4), (66, 79, 3)): cv.ball(a, b, r, r, ['#d9c9d6', '#f4eef4'], None)
    shelf(cv, 100, 92, 58, ['#e8574a', '#f2b934', '#5fbf5a', '#8d7bd0', '#f4efe6', '#e0885a']); shelf(cv, 100, 115, 58, ['#5fc0cf', '#c75a8f', '#f7a558', '#6a9c58', '#e8574a', '#f2b934'])
    cv.box(168, 76, 42, 46, '#2d4a44', '#8a5534', None); cv.box(167, 75, 44, 48, '#2d4a44', O); cv.box(168, 76, 42, 46, '#2d4a44', '#b0723f')
    cv.text(0, 79, 'MA', '#ffe08a', None, center=189)
    for i, (a, c) in enumerate(((24, '#e8f5d0'), (18, '#ffd0a0'), (22, '#a6f0ff'))): cv.r(173, 96 + i * 7, a, 1, c); cv.r(173, 98 + i * 7, a - 7, 1, c); cv.r(202, 96 + i * 7, 4, 2, '#ffd34d')
    person(cv, 118, 130, CHEF, 'f', 'chef'); person(cv, 16, 150, GUEST, 's', 'bun')
    # counter
    cv.shadow(112, 190, 74, 8); cv.box(44, 152, 140, 38, '#8d4f38', O); cv.box(42, 148, 144, 13, '#e0a565', O, '#ffd9a0'); cv.r(43, 157, 142, 3, '#b0723f')
    for i in range(5): cv.box(50 + i * 27, 165, 21, 20, '#a5603f', '#5e3030', '#cf8a58')
    bowl(cv, 58, 146); mug(cv, 78, 147); bowl(cv, 150, 146, '#e8574a'); cv.box(94, 144, 14, 8, '#f0c060', O, '#ffe9a0'); [cv.r(96 + i * 4, 145, 1, 4, '#b87422') for i in range(3)]
    cv.box(164, 139, 14, 13, '#5a8ac0', O, '#a6d0f0'); cv.r(166, 142, 10, 3, '#1d2a55'); [cv.r(166 + i * 3, 147, 2, 1, '#ffe08a') for i in range(3)]
    for a in (62, 166): cv.shadow(a, 209, 8, 3); cv.box(a - 1, 200, 3, 9, '#59526f', O); cv.ball(a, 199, 8, 5, ['#8d2a3c', '#e8574a', '#ff9a7a'])
    person(cv, 118, 190, HERO, 'b'); orb(cv, 147, 197); bubble(cv, 136, 112, '...')
    # rug + tables
    cv.box(20, 236, 180, 92, '#7d3a5c', O); cv.box(23, 239, 174, 86, '#a34d68', '#f2b934'); cv.box(28, 244, 164, 76, '#8d3f62', '#5d2a52')
    for i in range(11): cv.sprite(['..a..', '.aba.', 'abbba', '.aba.', '..a..'], {'a': '#e88d5a', 'b': '#ffd76b'}, 36 + i * 14, 314)
    table(cv, 40, 262); person(cv, 14, 254, ELDER, 's'); table(cv, 138, 270); person(cv, 182, 262, COACH, 's', 'band', True)
    plant(cv, 14, 232); plant(cv, 207, 232, seed=9); plant(cv, 108, 300, seed=4)
    cv.beam([(12, 116), (46, 116), (150, 340), (60, 340)], '#ffc07a', .3)
    cv.light('#8f7fb5', [(68, 122, 60, '#ff9a55', .9, 1), (76, 160, 92, '#ffc98a', .75, 1.1), (162, 160, 92, '#ffc98a', .75, 1.1), (29, 100, 70, '#ffb080', .5, 1), (147, 197, 34, '#ffd080', .7, 1), (60, 268, 60, '#ffb870', .55, 1.2), (158, 275, 60, '#ffb870', .55, 1.2)])
    for a, b in ((97, 118), (162, 120)): lamp(cv, a, b - 16)
    rnd = random.Random(7)
    for _ in range(26): cv.p(rnd.randint(30, 150), rnd.randint(130, 310), '#ffe9b0')
    if not ui: return cv
    hud(cv, 'Kantin', 'H 18:42')
    dialog(cv, 324, 0, 'chef', CHEF, 'Paprika Béni', ['Lábnap után vagy,', 'látom rajtad!', 'Mi legyen a tálcán?'], ['Csirke rizzsel, nagy adag', 'A szokásosat kérem', 'Elmesélem, mit ettem'], ('#f2a35f', '#8d4a6b'))
    return cv

def canteen_retro():
    w, h = 146, 318; cv = Cv(w, h); C0, C1, C2, C3 = '#f8f0d8', '#f0a858', '#a84848', '#282040'
    cv.r(0, 0, w, h, C0)
    for j in range(96, h, 16):
        for i in range(0, w, 16): cv.r(i, j, 15, 15, '#f0d8a0' if (i // 16 + j // 16) % 2 else '#f8e8b8'); cv.r(i + 2, j + 12, 3, 1, '#d0a868')
    cv.r(0, 0, w, 96, '#88c0a8'); [cv.r(i, 0, 1, 90, '#60988c') for i in range(0, w, 12)]; cv.r(0, 88, w, 8, '#785048'); cv.r(0, 88, w, 1, C3); cv.r(0, 95, w, 1, C3)
    cv.box(8, 60, 22, 20, '#78c8f0', C3); cv.r(18, 60, 1, 20, C3); cv.r(9, 70, 20, 1, C3); cv.r(11, 63, 3, 3, C0)
    cv.box(40, 70, 26, 27, '#9098b0', C3, C0); cv.box(44, 80, 18, 12, C3, C3); cv.r(47, 85, 12, 5, '#f07840'); cv.r(50, 83, 5, 4, '#f8d858'); cv.box(44, 63, 14, 8, '#606888', C3, C0)
    for yy in (68, 84):
        for i, c in enumerate(('#e85050', '#f0c840', '#60b060', '#7070d0')): cv.box(92 + i * 11, yy - 9, 8, 9, c, C3); cv.p(94 + i * 11, yy - 7, C0)
        cv.r(89, yy, 48, 2, C3)
    person(cv, 70, 81, CHEF, 'f', 'chef', sh=False)
    cv.box(26, 101, 106, 24, C2, C3); cv.box(24, 98, 110, 10, C1, C3, C0); [cv.box(30 + i * 20, 111, 16, 11, '#c86850', '#703040') for i in range(5)]
    bowl(cv, 36, 96); mug(cv, 54, 97); bowl(cv, 106, 96, '#e85050')
    person(cv, 70, 128, HERO, 'b', sh=False); orb(cv, 98, 138, 6)
    cv.box(8, 160, 34, 14, '#c88850', C3, C0); cv.r(12, 174, 3, 8, C3); cv.r(35, 174, 3, 8, C3); bowl(cv, 18, 161); person(cv, 44, 152, ELDER, 's', None, True, sh=False)
    for x, y in ((128, 148), (128, 186)): cv.box(x - 5, y - 8, 11, 9, '#d07048', C3); cv.ball(x, y - 14, 8, 8, ['#287050', '#58b060', '#b0e070'], C3)
    cv.r(0, 198, w, h - 198, '#58a0b8')
    cv.light('#e0d0e8', [(82, 120, 80, '#ffd890', .35, 1), (53, 85, 40, '#ff9850', .45, 1)], (0, 0, w, 198), 4)
    def win(x, y, ww, hh):
        cv.r(x, y, ww, hh, C3); cv.r(x + 1, y + 1, ww - 2, hh - 2, C0); cv.r(x + 3, y + 3, ww - 6, hh - 6, C3); cv.r(x + 4, y + 4, ww - 8, hh - 8, C0)
        for a, b in ((x, y), (x + ww - 5, y), (x, y + hh - 5), (x + ww - 5, y + hh - 5)): cv.box(a, b, 5, 5, '#e85050', C3)
    win(3, 22, w - 6, 32); cv.text(11, 26, 'KANTIN', C3, None); cv.text(0, 26, 'H 18:42', C3, None, right=w - 11)
    heart(cv, 11, 41); cv.box(21, 41, 44, 6, C0, C3); cv.r(22, 42, 36, 4, '#e85050'); bolt(cv, 73, 41); cv.box(81, 41, 52, 6, C0, C3); cv.r(82, 42, 31, 4, '#48a0e0')
    cv.r(0, 198, w, 1, C3); win(3, 203, w - 6, 98)
    cv.text(11, 208, 'PAPRIKA BÉNI', '#c03848', None); cv.text(11, 222, 'Lábnap után vagy!', C3, None); cv.text(11, 234, 'Mi legyen a tálcán?', C3, None); cv.r(10, 249, w - 20, 1, C3)
    for i, o in enumerate(('Csirke rizzsel', 'A szokásosat', 'Elmesélem')):
        cv.text(24, 251 + i * 14, o, C3, None)
    cv.sprite(['o...', 'oo..', 'ooo.', 'oooo', 'ooo.', 'oo..', 'o...'], {'o': '#e85050'}, 14, 255)
    return cv

def home(ui=True, morning=False):
    cv = Cv(W, H); cv.r(0, 0, W, 150, '#5b5a9a')
    for i in range(0, W, 14): cv.r(i, 0, 7, 140, '#6564a6')
    for j in range(72, 130, 18):
        for i in range(4 + (j // 18 % 2) * 14, W, 28): cv.sprite(['.a.', 'aba', '.a.'], {'a': '#8f8ed0', 'b': '#ffe9a0'}, i, j)
    cv.r(0, 136, W, 12, '#3d2f55'); cv.r(0, 136, W, 1, '#9a83b8'); cv.r(0, 147, W, 1, O); planks(cv, 0, 148, W, 330, ('#80536a', '#8d5f72', '#755062'), '#4d3150', '#b5859a', 8)
    # big window, moon
    cv.box(70, 70, 78, 60, '#8a5534', O, '#c98a55'); cv.grad(74, 74, 70, 50, ['#6fb0e0', '#b8d8e8', '#ffe0a8', '#ffb870'] if morning else ['#141b4a', '#26306b', '#454a98', '#7a62b0'])
    rnd = random.Random(4); [cv.p(rnd.randint(75, 142), rnd.randint(75, 105), rnd.choice(('#ffffff', '#cfd6ff'))) for _ in range(0 if morning else 26)]
    if morning: cv.ball(126, 104, 11, 11, ['#ffd070', '#fff0b0', '#fffbe0'], None)
    else: cv.ball(128, 86, 8, 8, ['#d9c98a', '#fff0b0', '#ffffff'], None); cv.ball(125, 84, 2, 1.6, ['#d9c98a'], None); cv.ball(131, 89, 1.6, 1.4, ['#d9c98a'], None)
    for i in range(70): t = 117 - int(5 * math.sin(i / 9) + 2 * math.sin(i / 3)); cv.r(74 + i, t, 1, 124 - t, '#7a9a5a' if morning else '#1a2148')
    for a, b in ((82, 117), (100, 119), (119, 115)): cv.r(a, b, 2, 2, '#ffd34d')
    cv.r(108, 74, 2, 50, '#8a5534'); cv.r(74, 98, 70, 2, '#8a5534'); cv.box(64, 128, 90, 5, '#b0723f', O, '#e0a565')
    for sx, d in ((62, 1), (142, -1)):
        for j in range(66):
            ww = 15 - int(5 * math.sin(j / 66 * 3.1)); x0 = sx if d == 1 else sx + 15 - ww; cv.r(x0, 68 + j, ww, 1, '#b04a6c')
            for k in range(1, ww, 4): cv.p(x0 + k, 68 + j, '#d9708a'); cv.p(x0 + k + 2 if k + 2 < ww else x0 + k, 68 + j, '#7d3058')
    cv.box(56, 64, 108, 5, '#c98a55', O, '#f0b878'); cv.ball(56, 66, 3, 3, ['#b87422', '#ffd34d'])
    cv.ball(163, 66, 3, 3, ['#b87422', '#ffd34d'])
    # bookshelf
    cv.box(170, 84, 44, 70, '#7a4a38', O, '#c98a55')
    for s in range(3):
        yy = 89 + s * 21; cv.r(174, yy, 36, 17, '#38233a'); x = 175
        for k in range(6): hh = 11 + (k * 7 + s * 3) % 5; c = ('#e8574a', '#f2b934', '#5fc0cf', '#8d7bd0', '#6a9c58', '#f4efe6')[(k + s * 2) % 6]; cv.box(x, yy + 17 - hh, 5, hh, c, O, mix(c, '#ffffff', .4)); x += 6
    # desk + lamp left
    cv.shadow(32, 168, 28, 5); cv.box(8, 134, 46, 34, '#8a5534', O); cv.box(6, 130, 50, 12, '#c9854e', O, '#f0b878'); cv.box(12, 147, 17, 14, '#a5673f', '#5e3030', '#cf8a58'); cv.box(33, 147, 17, 14, '#a5673f', '#5e3030', '#cf8a58'); cv.r(19, 153, 3, 2, '#ffd34d'); cv.r(40, 153, 3, 2, '#ffd34d')
    cv.r(17, 118, 2, 14, O); cv.sprite(['..oooooo..', '.oyyyyyyo.', 'oyyYYYYyyo', 'oooooooooo'], {'o': O, 'y': '#ffb84d', 'Y': '#fff3c0'}, 13, 115); cv.box(30, 129, 18, 8, '#f4efe6', O); cv.r(39, 129, 1, 8, O); [cv.r(32, 131 + i * 2, 5, 1, '#8d7bd0') for i in range(2)]
    # rug, bed
    cv.ball(96, 262, 78, 50, ['#4a3f88', '#5d52a5', '#6b60b5'], O); cv.ball(96, 262, 66, 41, ['#5348a0', '#6b60b5'], '#ffd34d'); cv.ball(96, 262, 58, 35, ['#40387a', '#4f458f', '#5d52a5'], None)
    for a in range(12): t = a * math.pi / 6; star(cv, round(93 + 47 * math.cos(t)), round(259 + 27 * math.sin(t)), '#9a8fe0')
    cv.shadow(168, 279, 42, 8); cv.box(130, 170, 74, 30, '#8a5534', O, '#e0a565'); cv.box(135, 175, 64, 18, '#b0723f', '#5e3030'); star(cv, 163, 180)
    cv.box(132, 192, 70, 84, '#f4efe6', O); cv.box(143, 194, 48, 22, '#ffffff', '#a9a5c4', None, '#cfc6e6'); cv.box(132, 218, 70, 58, '#3f7fb8', O); cv.r(133, 219, 68, 7, '#f4efe6'); cv.r(133, 225, 68, 1, '#a9c9e0')
    for j in range(4):
        for i in range(5): cv.sprite(['..a..', '.aaa.', 'aaaaa', '.aaa.', '..a..'], {'a': '#6bb0dd' if (i + j) % 2 else '#346aa0'}, 137 + i * 13, 230 + j * 11)
    cv.box(130, 272, 74, 10, '#8a5534', O, '#e0a565')
    person(cv, 92, 232, HERO, 's'); orb(cv, 78, 226); bubble(cv, 101, 218, '...')
    # cat
    cv.shadow(62, 288, 10, 3); cv.ball(62, 282, 10, 6, ['#a3472c', '#d9713b', '#f7a558']); cv.ball(54, 278, 5, 5, ['#a3472c', '#d9713b', '#f7a558']); cv.sprite(['o...o', 'oo.oo'], {'o': O}, 52, 272); cv.r(51, 279, 2, 1, O); cv.r(55, 279, 2, 1, O); cv.r(62, 278, 1, 3, '#a3472c'); cv.r(65, 278, 1, 3, '#a3472c')
    plant(cv, 14, 222, seed=6); cv.box(8, 292, 24, 16, '#b0723f', O, '#e0a565'); cv.box(17, 298, 6, 4, '#ffd34d', O)
    cv.beam([(74, 130), (146, 130), (196, 330), (96, 330)], '#ffe0a0' if morning else '#a9b8ff', .34 if morning else .26)
    cv.light('#dcb4b4' if morning else '#6670b8', [(110, 100, 110, '#ffc880', .6, 1), (150, 230, 110, '#ffb870', .45, 1)] if morning else [(18, 122, 80, '#ffb060', 1.1, 1), (78, 226, 60, '#ffc070', 1.05, 1), (110, 100, 62, '#a0b0ff', .6, 1), (150, 240, 80, '#90a0f0', .3, 1)])
    if not ui: return cv
    hud(cv, 'Otthon', 'H 22:36')
    dialog(cv, 324, 0, 'hero', HERO, 'Esti pihenő', ['Szép nap volt.', 'Holnap edzőnap,', 'jól jön az alvás.'], ['Lefekszem aludni', 'Írok a naplómba', 'Megnézem a holnapot'], ('#5d62b5', '#2a2259'))
    return cv

def plate(cv, x, y, r, c='#59526f'):
    cv.ball(x, y, r, r, [mix(c, '#000000', .45), c, mix(c, '#ffffff', .3)]); cv.ball(x, y, max(2, r * .35), max(2, r * .35), ['#8d87a8', '#e8ecf5'])
def gym(ui=True):
    cv = Cv(W, H); bricks(cv, 0, 0, W, 142, '#4d6a86', '#2a3558', 11); cv.r(0, 130, W, 12, '#2c2a44'); cv.r(0, 130, W, 2, '#f2b934'); cv.r(0, 141, W, 1, O)
    tiles(cv, 0, 142, W, 336, '#55566f', '#4b4c66', '#383850')
    rnd = random.Random(2); [cv.p(rnd.randint(0, W), rnd.randint(142, 330), '#777a98') for _ in range(240)]
    cv.box(12, 76, 62, 50, '#8fb8c9', O, '#d9f0f5'); cv.box(14, 78, 58, 46, '#a9d0dd', '#e8ecf5'); [cv.beam([(a, 79), (a + 7, 79), (a - 12, 123), (a - 19, 123)], '#ffffff', .5) for a in (36, 52, 62)]
    cv.box(84, 74, 54, 34, '#b53a4c', O, '#f07a6a'); cv.text(0, 77, 'VASKOHÓ', '#ffe9a0', center=111, size=10); plate(cv, 98, 98, 5); plate(cv, 124, 98, 5); cv.r(98, 97, 27, 2, '#e8ecf5')
    # dumbbell rack
    cv.shadow(180, 163, 36, 5); cv.box(148, 110, 64, 52, '#2c2a44', O, '#6a6790')
    for s in range(3):
        cv.r(150, 125 + s * 16, 60, 3, '#8d87a8')
        for k in range(4):
            c = ('#e8574a', '#3cb4e8', '#f2b934')[s]; x, y = 152 + k * 15, 117 + s * 16
            cv.box(x, y, 4, 8, c, O, mix(c, '#fff', .5)); cv.r(x + 4, y + 3, 4, 2, '#e8ecf5'); cv.box(x + 8, y, 4, 8, c, O, mix(c, '#fff', .5))
    # punching bag
    cv.shadow(184, 250, 13, 4); cv.ball(184, 246, 11, 5, ['#1c1a30', '#3a3a55', '#6a6790']); cv.r(182, 236, 5, 9, O); cv.grad(177, 199, 15, 38, ['#e8574a', '#b53a4c', '#7a2440']); cv.d.rectangle((176, 198, 192, 237), outline=O); cv.r(177, 207, 15, 3, '#f4efe6'); cv.r(179, 200, 1, 35, '#ff9a8a')
    # platform + squat rack
    cv.shadow(72, 262, 62, 8); cv.box(14, 184, 118, 76, '#9b6a45', O, '#e0a565'); planks(cv, 17, 187, 112, 70, ('#c08a58', '#b57f50', '#cf9a66'), '#8a5a3a', '#f0c890', 9); cv.box(14, 184, 24, 76, '#3a3a55', O); cv.box(108, 184, 24, 76, '#3a3a55', O)
    for x in (40, 100): cv.box(x, 148, 6, 76, '#e8574a', O, '#ffb0a0'); [cv.p(x + 3, j, O) for j in range(156, 220, 6)]; cv.box(x - 4, 222, 14, 5, '#b53a4c', O)
    cv.box(38, 146, 70, 6, '#b53a4c', O, '#ff9a8a'); cv.box(12, 187, 122, 4, '#dfe6f2', O, '#ffffff')
    for x, r in ((20, 14), (27, 11), (126, 14), (119, 11)): cv.box(x - 3, 189 - r, 6, r * 2, '#4a4866' if r == 14 else '#3cb4e8', O, '#a9a5c4'); cv.r(x - 2, 189 - r + 2, 1, r * 2 - 4, '#8d87a8' if r == 14 else '#a6f0ff')
    person(cv, 65, 198, HERO, 'f'); person(cv, 144, 200, COACH, 's', 'band', True); orb(cv, 92, 236); bubble(cv, 148, 184)
    # bench + kettlebells + mat
    cv.shadow(180, 292, 30, 5); cv.box(152, 270, 56, 12, '#b53a4c', O, '#f07a6a', '#7a2440'); cv.box(157, 282, 5, 10, '#8d87a8', O); cv.box(198, 282, 5, 10, '#8d87a8', O)
    for i, c in enumerate(('#3cb4e8', '#f2b934', '#e8574a')):
        x = 24 + i * 19; cv.shadow(x, 301, 8, 3); cv.d.ellipse((x - 5, 282, x + 5, 294), outline=O, width=2); cv.ball(x, 295, 7, 6, [mix(c, '#1b1030', .5), c, mix(c, '#fff', .5)])
    cv.box(88, 278, 50, 26, '#3f9a8c', O, '#8ae0c0'); cv.box(92, 282, 42, 18, '#3f9a8c', '#2a7470'); plant(cv, 208, 236, seed=3)
    cv.light('#8088b8', [(72, 178, 105, '#ffe0b0', .85, .9), (176, 150, 70, '#b0d8ff', .55, 1), (111, 92, 46, '#ff9a6a', .65, 1), (92, 236, 34, '#ffd080', .6, 1), (170, 270, 70, '#ffb080', .4, 1)])
    cv.beam([(62, 66), (84, 66), (130, 262), (16, 262)], '#fff3c8', .22)
    if not ui: return cv
    hud(cv, 'Edzőterem', 'H 17:05')
    dialog(cv, 324, 0, 'coach', COACH, 'Vas Vilma', ['Jól aludtál, ma mehet', 'a nehezebb súly.', 'Készen állsz?'], ['Kihívom a Vasgólemet', 'Könnyebb kört kérek', 'Ma inkább pihenek'], ('#7fb0d0', '#3a3a75'))
    return cv

def battle():
    cv = Cv(W, H); cv.grad(0, 0, W, 190, ['#231a4a', '#4a2a68', '#8d3a6c', '#d9604f', '#f7a558'])
    for base, amp, c in ((150, 18, '#5d2a5c'), (172, 12, '#41204f')):
        for x in range(W): t = int(base - amp * abs(math.sin(x / 23 + base)) - 4 * math.sin(x / 7)); cv.r(x, t, 1, 200 - t, c)
    cv.grad(0, 186, W, 292, ['#7a4658', '#5d3550', '#3d2444', '#2a1a38']); rnd = random.Random(6)
    for _ in range(90): x, y = rnd.randint(0, W), rnd.randint(192, 330); cv.r(x, y, rnd.randint(3, 10), 1, rnd.choice(('#a0607a', '#41264a')))
    for x in (16, 204):
        cv.shadow(x, 206, 14, 4); cv.box(x - 8, 110, 16, 96, '#5d5478', O, '#a9a5c4'); cv.r(x - 6, 112, 2, 92, '#857ca8'); cv.box(x - 11, 104, 22, 8, '#766c98', O, '#c9c2e6'); cv.box(x - 11, 200, 22, 8, '#766c98', O, '#c9c2e6')
        for a, b, r, c in ((0, 95, 7, '#e8533f'), (0, 93, 5, '#ffa23a'), (0, 95, 3, '#fff0a0')): cv.ball(x + a, b, r, r * 1.5, [c], None)
    # golem
    I = ['#231d38', '#3d3857', '#5f5a80', '#8d8ab0', '#cfd0ea']; cv.shadow(86, 246, 64, 12, .65)
    for s in (-1, 1): cv.ball(86 + s * 22, 228, 15, 19, I, O, .03); cv.ball(86 + s * 24, 243, 19, 7, I, O)
    for s in (-1, 1):
        cv.ball(86 + s * 47, 160, 15, 18, I, O, .03); cv.ball(86 + s * 55, 188, 11, 18, I, O, .03)
    cv.ball(86, 176, 42, 46, I, O, .03); cv.ball(86, 124, 24, 21, I, O, .03)
    for s in (-1, 1):
        x = 86 + s * 45; cv.ball(x, 147, 18, 18, ['#5d1f3c', '#a33247', '#e8574a', '#ff9a7a'], O); cv.ball(x, 147, 8, 8, ['#4a4866', '#cfd0ea'], O); cv.ball(x, 147, 3, 3, ['#231d38'], None)
        cv.ball(86 + s * 57, 210, 14, 13, I, O, .03); [cv.r(86 + s * 57 - 8 + k * 5, 212, 1, 8, O) for k in range(4)]
    cv.ball(86, 178, 22, 22, ['#1d4d78', '#2a7fb8', '#3cb4e8', '#a6f0ff'], O); cv.ball(86, 178, 11, 11, ['#e8533f', '#ffa23a', '#fff0a0'], O)
    for a in range(8): t = a * math.pi / 4; cv.ball(86 + 34 * math.cos(t), 178 + 36 * math.sin(t), 2.4, 2.4, ['#231d38', '#cfd0ea'], O)
    for s in (-1, 1): cv.sprite(['ooooooo.', 'oyyYYyyo', '.oyYYyyo', '..ooooo.'], {'o': O, 'y': '#ffa23a', 'Y': '#fff6c0'}, 86 + (4 if s == 1 else -12), 120, s == -1)
    cv.box(75, 132, 22, 6, '#231733', O); [cv.r(77 + i * 4, 133, 3, 4, '#cfd0ea') for i in range(5)]
    cv.ball(86, 106, 8, 5, ['#b87422', '#f2b934', '#fff0a0'], O)
    person(cv, 176, 236, HERO, 's', None, True); orb(cv, 200, 228, 6)
    for k in range(5): cv.d.arc((104 + k, 176 + k, 182 - k, 262 - k), 190, 285, fill=('#ffffff', '#fff0a0', '#ffd34d', '#ffa23a', '#e8533f')[k])
    for a, b in ((118, 192), (124, 183), (110, 204), (131, 198)): star(cv, a, b, '#fff0a0')
    cv.light('#b8a0d0', [(16, 95, 72, '#ff9a4a', .8, 1), (204, 95, 72, '#ff9a4a', .8, 1), (86, 178, 62, '#70c8ff', .5, 1), (188, 232, 52, '#ffd080', .7, 1), (120, 195, 34, '#fff0c0', .6, 1)])
    cv.text(118, 156, '10!', '#fff0a0', '#8d2a3c', size=20)
    window(cv, 6, 34, W - 12, 33); cv.text(13, 39, 'Vasgólem', '#ffe08a'); cv.text(0, 39, 'Guggolás', '#cfd6ff', right=W - 13); bar(cv, 13, 54, W - 26, .5, RED)
    window(cv, 6, 268, W - 12, 52); cv.text(13, 273, 'Te', '#ffe08a'); cv.text(0, 273, '24. szint', '#cfd6ff', right=W - 13)
    heart(cv, 13, 290); bar(cv, 24, 290, 178, .86, RED); bolt(cv, 14, 304); bar(cv, 24, 304, 178, .48, BLUE)
    window(cv, 6, 324, W - 12, 136); cv.text(14, 330, '3. sorozat / 4', '#ffe08a'); cv.text(0, 330, 'pihenő 1:30', '#a6f0ff', right=W - 14)
    for i in range(4):
        x = 15 + i * 49; d = i < 2; cv.box(x, 346, 43, 20, '#3f8a5a' if d else '#3b4aa0' if i == 2 else '#1c2350', '#120c22' if i != 2 else '#ffd34d', '#8ae0a0' if d else None); cv.text(0, 349, '10' if d else '?', '#ffffff' if i < 3 else '#7c88c8', center=x + 21)
    cv.r(14, 372, W - 28, 1, '#5a67b0'); cv.text(14, 376, 'Vasgólem inog! Még két sorozat.')
    for i, (o, s) in enumerate((('Támadás', '80 kg × 10'), ('Súlyváltás', ''), ('Pihenő', ''), ('Visszavonulás', ''))):
        yy = 392 + i * 16
        if i == 0: cv.r(13, yy - 1, W - 26, 15, '#3b4aa0'); hand(cv, 17, yy + 3)
        cv.text(28, yy, o, '#ffffff' if i == 0 else '#cfd6ff'); cv.text(0, yy, s, '#ffe08a', right=W - 18)
    return cv

def house(cv, x, y, w, roof, wall='#f0d9b0', sign=None):
    h = 26; cv.shadow(x + w // 2, y + h, w // 2 + 6, 6); cv.box(x, y, w, h, wall, O); cv.r(x + 1, y + h - 4, w - 2, 3, mix(wall, '#5a3527', .4))
    for i in range(6, w - 4, 12): cv.r(x + i, y + 1, 2, h - 2, '#a5673f')
    for j in range(20):
        a = x - 6 + max(0, 10 - j); ww = w + 12 - 2 * max(0, 10 - j); cv.r(a, y - 18 + j, ww, 1, mix(roof, '#1b1030', .35) if j % 5 == 4 else mix(roof, '#ffffff', .28) if j % 5 == 0 else roof); cv.p(a, y - 18 + j, O); cv.p(a + ww - 1, y - 18 + j, O)
        if j % 5 < 4: [cv.p(a + k, y - 18 + j, mix(roof, '#1b1030', .25)) for k in range(3 + (j // 5 % 2) * 4, ww - 2, 8)]
    cv.r(x + 4, y - 19, w - 8, 1, O); cv.r(x - 6, y + 2, w + 12, 1, O)
    cv.box(x + w // 2 - 5, y + 10, 11, 16, '#7a4a38', O, '#c98a55'); cv.p(x + w // 2 + 3, y + 18, '#ffd34d')
    for a in (x + 5, x + w - 14): cv.box(a, y + 9, 9, 9, '#ffe08a', O, '#fffbe0'); cv.r(a + 4, y + 10, 1, 7, '#8a5534')
    cv.box(x + w - 14, y - 26, 8, 12, '#8d6a78', O, '#c9a9b5')
def tree(cv, x, y, s=0, pine=False):
    cv.shadow(x, y + 1, 9, 3); cv.box(x - 2, y - 6, 5, 7, '#7a4a38', O)
    if pine:
        for k, r in enumerate((10, 8, 6)):
            for j in range(9): q = round(r * (j + 1) / 9); yy = y - 13 - k * 6 + j; cv.r(x - q, yy, 2 * q + 1, 1, '#2a6a5c' if j > 5 else '#3f9068'); cv.p(x - q, yy, O); cv.p(x + q, yy, O); cv.p(x - q // 2, yy, '#7cc97a')
    else:
        G = ['#1f5a4c', '#358a55', '#62b858', '#b5e070']; cv.ball(x - 5, y - 11, 7, 6, G, O, .07, s); cv.ball(x + 5, y - 11, 7, 6, G, O, .07, s + 1); cv.ball(x, y - 17, 8, 8, G, O, .07, s + 2)
def worldmap(ui=True):
    cv = Cv(W, H); rnd = random.Random(12)
    for y in range(H):
        for x in range(0, W): cv.p(x, y, ('#5fae58', '#6ab85c', '#74c262')[dith(x, y, .5 + .5 * math.sin(x / 31 + y / 43), 3)])
    for _ in range(420): x, y = rnd.randint(0, W), rnd.randint(60, H); cv.p(x, y, '#3f9050'); cv.p(x + 1, y - 1, '#3f9050'); cv.p(x + 2, y, '#3f9050')
    for _ in range(60): x, y = rnd.randint(0, W - 3), rnd.randint(150, H); c = rnd.choice(('#ff9ab5', '#ffe08a', '#ffffff', '#b5a0ff')); cv.sprite(['.a.', 'aba', '.a.'], {'a': c, 'b': '#f2a934'}, x, y)
    cv.grad(0, 0, W, 140, ['#4a86c8', '#78b8e0', '#c0e4ec', '#f7e6c9'])
    for a, b, s in ((30, 78, 5), (46, 75, 7), (58, 79, 5), (172, 74, 6), (186, 78, 5)): cv.ball(a, b, s * 1.5, s, ['#c9dcf0', '#ffffff'], None)
    # mountains
    for mx, my, r in ((40, 130, 44), (172, 132, 50), (108, 134, 64)):
        for j in range(r):
            q = round(j * .95); y = my - r + j
            for x in range(mx - q, mx + q + 1):
                lit = x < mx - q * .15 + 3 * math.sin(j / 3); c = ('#a49cc8' if lit else '#6b6398') if j > r * .36 + 3 * math.sin(x / 2) else ('#ffffff' if lit else '#c5cdf0'); cv.p(x, y, c)
            cv.p(mx - q, y, O); cv.p(mx + q, y, O)
    for x in range(W): t = 132 + int(3 * math.sin(x / 11)); cv.r(x, t, 1, 14, '#5fae58'); cv.p(x, t, '#9adb70')
    # river + sea
    for y in range(138, H):
        c = 198 + 12 * math.sin(y / 24); 
        for x in range(round(c - 8), W): cv.p(x, y, ('#2f7fc0', '#46a0d8', '#62bce6')[dith(x, y, .45 + .3 * math.sin(x / 7) * math.sin(y / 5), 3)])
        cv.r(round(c - 11), y, 3, 1, '#f0d9a0'); cv.p(round(c - 8), y, '#e8fbff')
    # paths
    def path(pts):
        for (a, b), (c, d) in zip(pts, pts[1:]):
            n = max(abs(c - a), abs(d - b))
            for k in range(n + 1): x, y = a + (c - a) * k / n, b + (d - b) * k / n + 1.5 * math.sin(k / 6); cv.d.ellipse((x - 6, y - 4, x + 6, y + 4), fill='#c99a62')
        for (a, b), (c, d) in zip(pts, pts[1:]):
            n = max(abs(c - a), abs(d - b))
            for k in range(n + 1): x, y = a + (c - a) * k / n, b + (d - b) * k / n + 1.5 * math.sin(k / 6); cv.d.ellipse((x - 5, y - 3, x + 5, y + 3), fill='#ecc988')
    path([(50, 222), (100, 262), (150, 222)]); path([(100, 262), (100, 330)]); path([(100, 262), (104, 190), (108, 146)]); path([(100, 320), (50, 338)]); path([(100, 320), (146, 336)])
    cv.ball(100, 264, 18, 12, ['#c99a62', '#ecc988'], '#a5673f'); cv.ball(100, 262, 11, 8, ['#766c98', '#c9c2e6'], O); cv.ball(100, 261, 8, 5, ['#2f7fc0', '#62bce6', '#e8fbff'], O); cv.r(99, 247, 3, 13, '#a6f0ff'); cv.ball(100, 247, 4, 2, ['#ffffff'], None)
    house(cv, 24, 194, 50, '#c8503f'); house(cv, 126, 194, 48, '#3f6ab5', '#dcd9e6'); house(cv, 24, 316, 46, '#7a5ab5'); house(cv, 124, 314, 44, '#3f9a7a', '#f4e6c9')
    for k, (a, b, p) in enumerate(((12, 170, 1), (92, 172, 1), (124, 168, 1), (14, 246, 0), (84, 218, 0), (12, 292, 0), (80, 300, 1), (166, 286, 1), (14, 366, 1), (90, 362, 0), (168, 362, 0), (72, 178, 1))): tree(cv, a, b, k * 5, p)
    # tower on the mountain
    cv.box(101, 86, 14, 24, '#8d7bd0', O, '#d0c5ff'); [cv.r(102 + k * 5, 83, 3, 4, '#8d7bd0') for k in range(3)]; cv.r(107, 94, 3, 6, '#ffd34d'); cv.r(108, 72, 1, 12, O); cv.sprite(['aaaa..', 'aaaaaa', 'aaaa..'], {'a': '#e84a55'}, 109, 73)
    person(cv, 92, 278, HERO, 'f'); orb(cv, 120, 284, 6); person(cv, 60, 228, GUEST, 's', 'bun'); person(cv, 154, 232, ELDER, 'f')
    cv.light('#f0dcd8', [(100, 262, 110, '#ffe0a0', .22, 1), (49, 208, 40, '#ffc870', .3, 1), (150, 208, 40, '#ffc870', .3, 1)])
    for x, y, t in ((49, 162, 'Kantin'), (150, 162, 'Edzőterem'), (47, 284, 'Otthon'), (146, 282, 'Piac')):
        w = round(font(10).getlength(t)) + 10; cv.box(x - w // 2, y, w, 15, '#fff3d0', O, '#ffffff', '#d9a860'); cv.text(0, y + 1, t, '#4a2f3a', None, center=x)
    bubble(cv, 63, 215); bubble(cv, 120, 84)
    if not ui: return cv
    hud(cv, 'Derűvölgy', 'H 16:20')
    window(cv, 6, 376, W - 12, 84); star(cv, 14, 384); cv.text(25, 381, 'Fő küldetés', '#ffe08a'); cv.text(14, 395, 'Út a Hajnaltoronyhoz'); cv.text(0, 395, '3 / 8', '#a6f0ff', right=W - 14); bar(cv, 14, 410, W - 28, .38, GOLD)
    cv.r(14, 421, W - 28, 1, '#5a67b0'); cv.text(14, 425, 'Ma: egyél valamit a Kantinban', '#cfd6ff'); cv.text(14, 439, 'Ma: győzd le a Vasgólemet', '#cfd6ff')
    return cv

def sheet():
    cv = Cv(W, H); cv.grad(0, 0, W, H, ['#151a48', '#232a68', '#40357f', '#6a3f86']); rnd = random.Random(3)
    for _ in range(90): cv.p(rnd.randint(0, W), rnd.randint(0, H), rnd.choice(('#8f9ae0', '#ffffff')))
    window(cv, 6, 34, W - 12, 92); portrait(cv, 16, 48, HERO, 'hero', ('#5fc0b0', '#2a5c8a'))
    cv.text(78, 41, 'Te', '#ffe08a'); cv.text(0, 41, '24. szint', '#cfd6ff', right=W - 14); cv.text(78, 55, 'Hajnali vándor')
    for i, (f, v, c) in enumerate(((heart, .86, RED), (bolt, .62, BLUE), (star, .44, GOLD))): f(cv, 78, 74 + i * 15); bar(cv, 90, 74 + i * 15, 112, v, c)
    window(cv, 6, 130, W - 12, 116); cv.text(14, 135, 'Képességek', '#ffe08a')
    for i, (n, v, s, c) in enumerate((('Erő', 32, 'edzés', RED), ('Állóképesség', 21, 'sport', BLUE), ('Regeneráció', 27, 'alvás', ['#d0c0ff', '#8d7bd0', '#5d4c9e']), ('Táplálkozás', 25, 'étel', GREEN), ('Nyugalom', 18, 'napló', GOLD))):
        y = 151 + i * 18; cv.text(14, y, n); cv.text(14 + 72, y, str(v), '#ffe08a'); bar(cv, 104, y + 4, 62, v / 40, c); cv.text(0, y, s, '#aab4ea', right=W - 14)
    window(cv, 6, 250, W - 12, 210); cv.box(13, 256, 60, 17, '#ffd34d', '#120c22', '#fff6c0'); cv.text(0, 258, 'Ma', '#3a2545', None, center=43)
    for x, t in ((76, 'Hét'), (139, 'Történet')): cv.box(x, 256, 60 if x == 76 else 67, 17, '#1c2350', '#120c22'); cv.text(0, 258, t, '#cfd6ff', center=x + (30 if x == 76 else 33))
    Q = (('Reggeli a Kantinban', 1, 1, 1, 'Kész', GREEN), ('Edzés a Vaskohóban', 0, 2, 4, '2/4', RED), ('Este a naplónál', 0, 0, 1, '0/1', BLUE), ('Mellékszál: Béni receptje', 0, 3, 5, '3/5', GOLD))
    for i, (t, d, a, b, l, c) in enumerate(Q):
        y = 279 + i * 34; cv.box(13, y, W - 26, 31, '#2b3478', '#120c22', '#5a67b0'); cv.box(18, y + 5, 10, 10, '#3f8a5a' if d else '#141a45', '#f6e7c1')
        if d: cv.sprite(['......o', '.....oo', 'o...oo.', 'oo.oo..', '.ooo...', '..o....'], {'o': '#ffffff'}, 20, y + 7)
        cv.text(33, y + 3, t); cv.text(0, y + 16, l, '#ffe08a', right=W - 18); bar(cv, 33, y + 20, 132, a / b, c)
    cv.text(0, 419, 'Ami ma kimarad, csendben lejár.', '#aab4ea', center=W // 2); cv.text(0, 433, 'Veszíteni nem tudsz vele.', '#aab4ea', center=W // 2)
    return cv

ALL = [('1-kantin-16bit', canteen), ('2-kantin-retro', canteen_retro), ('3-edzoterem', gym), ('4-csata', battle), ('5-otthon', home), ('6-terkep', worldmap), ('7-karakter', sheet)]
if __name__ == '__main__':
    for n, f in ALL:
        if len(sys.argv) > 1 and sys.argv[1] not in n: continue
        cv = f()
        if cv.w == 146: cv.save(n + '.png', 9, 32, (1320, 2868))
        else: cv.save(n + '.png', 6)
        print(n)
