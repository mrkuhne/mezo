#!/usr/bin/env python3
"""iPhone composition stills for judging artwork in context — light and dark.

  python3 comps.py            # writes previews/*.jpg

These are flat stills composed from the generated artwork and system type (Avenir Next ships with iOS). They
are not prototypes and not the app: every figure and sentence on them is invented sample content. The artwork
is turned into an "ink map" (paper removed, ink kept as alpha), so one monochrome master serves the light page,
the dark page and any tint — no extra paid image per colour.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageMath, ImageOps

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw-generations/kor-0"
OUT = ROOT / "previews"
AV = "/System/Library/Fonts/Avenir Next.ttc"
AVC = "/System/Library/Fonts/Avenir Next Condensed.ttc"
FACES = {
    "ultralight": (AV, 10), "regular": (AV, 7), "medium": (AV, 5), "demi": (AV, 2), "heavy": (AV, 8),
    "c-heavy": (AVC, 8), "c-demi": (AVC, 2),
}
S = 2  # pixels per point
W, H = 440, 956  # iPhone 17 Pro Max, points

THEMES = {
    "light": dict(bg=(247, 247, 244), ink=(17, 17, 17), muted=(112, 112, 107), blue=(31, 69, 214),
                  green=(11, 122, 92), art=(17, 17, 17)),
    "dark": dict(bg=(14, 15, 17), ink=(236, 234, 228), muted=(150, 148, 142), blue=(128, 150, 255),
                 green=(92, 200, 164), art=(232, 230, 224)),
}
_fonts, _inks = {}, {}


def font(face, size):
    key = (face, size)
    if key not in _fonts:
        path, index = FACES[face]
        _fonts[key] = ImageFont.truetype(path, round(size * S), index=index)
    return _fonts[key]


def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def ink_map(asset_id):
    """255 = full ink, 0 = paper. Flat-fields the paper, clips its texture to clean white."""
    if asset_id in _inks:
        return _inks[asset_id]
    g = Image.open(RAW / f"{asset_id}.jpg").convert("L")
    hist, total, acc, paper = g.histogram(), g.width * g.height, 0, 255
    for level in range(255, -1, -1):
        acc += hist[level]
        if acc >= total * 0.15:
            paper = level
            break
    small = g.resize((max(8, g.width // 16), max(8, g.height // 16)), Image.BILINEAR)
    floor = int(paper * 0.86)
    light = small.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(6)).point(lambda v: max(v, floor))
    light = light.resize(g.size, Image.BICUBIC)
    clean = ImageMath.lambda_eval(
        lambda a: a["convert"](a["min"](a["a"] * 25500 / (a["b"] * 93), 255), "L"), a=g, b=light)
    ink = ImageOps.invert(clean).point(lambda v: 0 if v < 12 else min(255, int((v - 12) * 255 / 224)))
    _inks[asset_id] = ink
    return ink


class Screen:
    def __init__(self, theme):
        self.t = THEMES[theme]
        self.img = Image.new("RGB", (W * S, H * S), self.t["bg"])
        self.d = ImageDraw.Draw(self.img)

    def art(self, asset_id, box, fit="cover", align=(0.5, 0.5), opacity=1.0, fade=(), color=None):
        x, y, w, h = (round(v * S) for v in box)
        ink = ink_map(asset_id)
        scale = max(w / ink.width, h / ink.height) if fit == "cover" else min(w / ink.width, h / ink.height)
        iw, ih = round(ink.width * scale), round(ink.height * scale)
        m = ink.resize((iw, ih), Image.LANCZOS)
        if fit == "cover":
            ox, oy = round((iw - w) * align[0]), round((ih - h) * align[1])
            m, px, py = m.crop((ox, oy, ox + w, oy + h)), x, y
        else:
            px, py = x + round((w - iw) * align[0]), y + round((h - ih) * align[1])
        if opacity < 1:
            m = m.point(lambda v: int(v * opacity))
        for side in fade:  # soft dissolve toward an edge of the box
            ramp = Image.linear_gradient("L")  # black at top → white at bottom
            band = round((m.height if side in "tb" else m.width) * 0.22)
            if side == "t":
                g = Image.new("L", m.size, 255); g.paste(ramp.resize((m.width, band)), (0, 0))
            elif side == "b":
                g = Image.new("L", m.size, 255); g.paste(ramp.resize((m.width, band)).transpose(Image.FLIP_TOP_BOTTOM), (0, m.height - band))
            elif side == "l":
                g = Image.new("L", m.size, 255); g.paste(ramp.resize((m.height, band)).transpose(Image.ROTATE_90).transpose(Image.FLIP_LEFT_RIGHT), (0, 0))
            else:
                g = Image.new("L", m.size, 255); g.paste(ramp.resize((m.height, band)).transpose(Image.ROTATE_90), (m.width - band, 0))
            m = ImageMath.lambda_eval(lambda a: a["convert"](a["a"] * a["b"] / 255, "L"), a=m, b=g)
        self.img.paste(Image.new("RGB", m.size, color or self.t["art"]), (px, py), m)

    def text(self, xy, s, face="regular", size=17, fill="ink", track=0.0, anchor="la"):
        color = self.t[fill] if isinstance(fill, str) else fill
        f, x, y = font(face, size), xy[0] * S, xy[1] * S
        if not track:
            self.d.text((x, y), s, font=f, fill=color, anchor=anchor)
            return
        width = sum(f.getlength(ch) + track * S for ch in s) - track * S
        if anchor[0] == "m":
            x -= width / 2
        elif anchor[0] == "r":
            x -= width
        for ch in s:
            self.d.text((x, y), ch, font=f, fill=color, anchor="l" + anchor[1])
            x += f.getlength(ch) + track * S

    def rule(self, y, x0=28, x1=412, weight=0.5, strength=0.16, fill=None):
        color = fill or mix(self.t["bg"], self.t["ink"], strength)
        self.d.line((x0 * S, y * S, x1 * S, y * S), fill=color, width=max(1, round(weight * S)))

    def pill(self, box, label, filled=True, face="demi", size=17):
        x, y, w, h = (v * S for v in box)
        if filled:
            self.d.rounded_rectangle((x, y, x + w, y + h), radius=h / 2, fill=self.t["ink"])
            self.text((box[0] + box[2] / 2, box[1] + box[3] / 2), label, face, size, fill=self.t["bg"], anchor="mm")
        else:
            self.d.rounded_rectangle((x, y, x + w, y + h), radius=h / 2, outline=mix(self.t["bg"], self.t["ink"], 0.35), width=S)
            self.text((box[0] + box[2] / 2, box[1] + box[3] / 2), label, face, size, anchor="mm")

    def chrome(self, active):
        self.text((34, 22), "9:41", "demi", 16)
        self.rule(872, 0, W, strength=0.10)
        x = 34
        for tab in ("Ma", "Napló", "Edzés", "Test"):
            on = tab == active
            self.text((x, 900), tab, "demi" if on else "regular", 15, fill="ink" if on else "muted")
            if on:
                self.d.ellipse(((x - 9) * S, 906 * S, (x - 4) * S, 911 * S), fill=self.t["ink"])
            x += font("regular", 15).getlength(tab) / S + 34
        self.d.ellipse((372 * S, 888 * S, 408 * S, 924 * S), outline=self.t["ink"], width=S)
        self.text((390, 905), "+", "regular", 24, anchor="mm")


def ma_b(theme):  # B · Graphite Atelier
    s = Screen(theme)
    s.art("bo-graphite-klein3", (96, 28, 344, 600), align=(0.5, 0.25), fade=("b",))
    s.chrome("Ma")
    s.text((30, 86), "SZOMBAT · DECEMBER 12.", "demi", 11, "muted", track=1.4)
    s.text((30, 300), "REGENERÁCIÓ", "demi", 11, "green", track=1.4)
    s.text((22, 310), "72", "ultralight", 132)
    s.text((30, 484), "Kipihent vagy. Ma belefér", "regular", 22)
    s.text((30, 514), "a nehezebb edzés is.", "regular", 22)
    s.art("core-entity-ring-01", (28, 560, 26, 26), fit="contain")
    s.text((60, 573), "Boop", "demi", 13, "muted", anchor="lm")
    for i, (label, value, tone, share) in enumerate((
            ("TERHELÉS", "Közepes", "blue", 0.58), ("ALVÁS", "7 ó 20 p", "ink", 0.82), ("MAI EDZÉS", "Láb és törzs", "ink", 0))):
        y = 640 + i * 72
        s.rule(y)
        s.text((30, y + 18), label, "demi", 11, "muted", track=1.4)
        s.text((30, y + 36), value, "medium", 20)
        if share:
            s.d.line((250 * S, (y + 48) * S, (250 + 160 * share) * S, (y + 48) * S), fill=s.t[tone], width=2 * S)
            s.rule(y + 48, 250 + 160 * share, 410, strength=0.18)
        else:
            s.text((410, y + 38), "52 perc", "regular", 17, "muted", anchor="ra")
    return s.img


def ma_a(theme):  # A · Carbon Ledger
    s = Screen(theme)
    s.chrome("Ma")
    s.text((30, 66), "Ma", "demi", 34)
    s.text((410, 84), "2026. 12. 12.", "regular", 13, "muted", anchor="ra")
    s.rule(118, weight=1, strength=0.9)
    s.art("ledger-plate-01", (0, 128, 440, 330), fit="contain")
    s.rule(470)
    rows = (("Regeneráció", "72", "green"), ("Terhelés", "61", "blue"), ("Alvás", "7:20", "ink"), ("Energia", "1 840 / 2 400", "ink"),
            ("Testsúly", "78,4", "ink"))
    for i, (label, value, tone) in enumerate(rows):
        y = 470 + i * 62
        s.text((30, y + 20), label, "regular", 17)
        s.text((410, y + 14), value, "medium", 24, tone, anchor="ra")
        s.rule(y + 62)
    s.text((30, 800), "Boop: kipihent vagy, ma belefér a nehezebb edzés is.", "regular", 14, "muted")
    return s.img


def edzes_c(theme):  # C · Kinetic Line
    s = Screen(theme)
    s.art("force-smear-01", (-30, 96, 500, 375), fit="contain")
    s.chrome("Edzés")
    s.text((30, 86), "EDZÉS · 3. HÉT", "demi", 11, "muted", track=1.4)
    s.text((28, 452), "LÁB ÉS TÖRZS", "c-heavy", 66)
    s.text((30, 540), "52 perc · 6 gyakorlat · utoljára 9 napja", "regular", 16, "muted")
    s.pill((28, 590, 384, 58), "Indítás")
    for i, (day, name) in enumerate((("HÉTFŐ", "Váll és hát"), ("SZERDA", "Futás · 40 perc"), ("PÉNTEK", "Mell és kar"))):
        y = 690 + i * 56
        s.rule(y)
        s.text((30, y + 20), day, "c-demi", 15, "blue" if i == 0 else "muted", track=1.0)
        s.text((120, y + 17), name, "regular", 18)
    return s.img


def inditas_c(theme):  # workout start, full screen
    s = Screen(theme)
    s.art("force-burst-02", (0, 0, 440, 956), align=(0.5, 0.5))
    s.text((34, 22), "9:41", "demi", 16)
    s.text((30, 86), "EDZÉS INDUL", "demi", 11, "muted", track=1.4)
    s.text((26, 96), "3", "ultralight", 230, "blue")
    s.text((300, 742), "LÁB ÉS", "c-heavy", 44, anchor="la")
    s.text((300, 790), "TÖRZS", "c-heavy", 44, anchor="la")
    s.text((300, 850), "Guggolás · 4 × 8", "regular", 15, "muted")
    return s.img


def test_d(theme):  # D · Bioform Atlas
    s = Screen(theme)
    s.art("bioform-contour-tall-01", (196, 104, 250, 740), fit="contain", align=(0.6, 0.5))
    s.chrome("Test")
    s.text((30, 66), "Test", "demi", 34)
    rows = (("TESTSÚLY", "78,4 kg", "−0,6 kg · 4 hét", 232), ("TESTZSÍR", "17 %", "változatlan", 396),
            ("DERÉK", "84 cm", "−1 cm · 4 hét", 560), ("IZOMEGYENSÚLY", "Rendben", "a láb kap többet", 724))
    for label, value, note, y in rows:
        s.text((30, y), label, "demi", 11, "muted", track=1.4)
        s.text((30, y + 18), value, "medium", 26)
        s.text((30, y + 54), note, "regular", 14, "green")
        s.rule(y + 34, 176, 262, strength=0.45)
        s.d.ellipse((260 * S, (y + 31) * S, 266 * S, (y + 37) * S), outline=s.t["ink"], width=S)
    return s.img


def regen(theme):  # recovery / rest day
    s = Screen(theme)
    s.art("stillness-wave-01", (0, 120, 440, 400), align=(0.5, 0.75), fade=("t",))
    s.chrome("Ma")
    s.text((30, 86), "PIHENŐNAP", "demi", 11, "green", track=1.4)
    s.text((30, 556), "Ma a pihenés", "ultralight", 40)
    s.text((30, 604), "az edzés.", "ultralight", 40)
    s.text((30, 678), "Tegnap sokat dolgoztál. Séta, nyújtás,", "regular", 17, "muted")
    s.text((30, 702), "korai lefekvés — ennyi a mai terv.", "regular", 17, "muted")
    s.d.line((30 * S, 770 * S, 250 * S, 770 * S), fill=s.t["green"], width=2 * S)
    s.rule(770, 250, 410, strength=0.18)
    s.text((30, 784), "Regeneráció · épül", "demi", 13, "green")
    return s.img


def boop(theme):  # companion, empty conversation
    s = Screen(theme)
    s.text((34, 22), "9:41", "demi", 16)
    s.text((220, 66), "Boop", "demi", 17, anchor="ma")
    s.art("core-entity-ring-01", (95, 150, 250, 250), fit="contain")
    s.text((220, 440), "Szia. Miben", "ultralight", 38, anchor="ma")
    s.text((220, 486), "segítsek ma?", "ultralight", 38, anchor="ma")
    for i, q in enumerate(("Mit egyek edzés előtt?", "Hogy aludtam a héten?", "Legyen könnyebb a mai edzés")):
        s.pill((60, 590 + i * 62, 320, 48), q, filled=False, face="regular", size=16)
    s.rule(828, 0, W, strength=0.10)
    s.pill((28, 850, 384, 52), "Kérdezd Boopot", filled=False, face="regular", size=16)
    return s.img


def unnep(theme):  # workout complete
    s = Screen(theme)
    s.text((34, 22), "9:41", "demi", 16)
    s.art("celebration-ring-01", (10, 110, 420, 420), fit="contain")
    s.text((214, 286), "52", "ultralight", 92, anchor="mm")
    s.text((214, 350), "PERC", "demi", 11, "muted", track=1.6, anchor="mm")
    s.text((220, 570), "Megcsináltad.", "demi", 30, anchor="ma")
    s.text((220, 622), "14 sorozat · 6 gyakorlat", "regular", 17, "muted", anchor="ma")
    s.rule(690, 140, 300, strength=0.9, fill=s.t["blue"], weight=1)
    s.text((220, 706), "ÚJ CSÚCS · GUGGOLÁS", "demi", 12, "blue", track=1.6, anchor="ma")
    s.pill((28, 820, 384, 58), "Kész")
    return s.img


def onboarding(theme):
    s = Screen(theme)
    s.art("graphite-origin-02", (0, 0, 440, 760), align=(0.5, 0.35), fade=("b",))
    s.text((34, 22), "9:41", "demi", 16)
    s.text((30, 610), "A tested minden", "ultralight", 42)
    s.text((30, 660), "nap mesél valamit.", "ultralight", 42)
    s.text((30, 736), "Boop segít megérteni — és dönteni.", "regular", 17, "muted")
    s.pill((28, 820, 384, 58), "Kezdjük")
    return s.img


def naplo_e(theme):  # E · Daily Print
    s = Screen(theme)
    s.art("print-brayer-01", (150, 24, 330, 248), fit="contain")
    s.chrome("Napló")
    s.text((30, 150), "NAPLÓ", "heavy", 46)
    s.rule(218, weight=3, strength=1.0)
    s.text((30, 230), "2026. december 12., szombat", "regular", 13, "muted")
    s.rule(256)
    entries = (("07:10", "Reggeli közérzet: jó.", "Kicsit merev a vállam."), ("12:40", "Ebéd", "Csirke, rizs, saláta."),
               ("18:05", "Edzés: láb és törzs", "52 perc, új csúcs guggolásból."), ("22:30", "Esti zárás", "Nyugodt nap, korai lefekvés."))
    for i, (time, head, body) in enumerate(entries):
        y = 256 + i * 104
        s.text((30, y + 22), time, "c-demi", 20, "blue" if i == 2 else "ink")
        s.text((110, y + 20), head, "demi", 19)
        s.text((110, y + 50), body, "regular", 16, "muted")
        s.rule(y + 104)
    return s.img


def framed(img, theme):
    """Rounded phone screen with a hairline, on a transparent tile."""
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=56 * S, fill=255)
    tile = Image.new("RGBA", img.size, (0, 0, 0, 0))
    tile.paste(img, (0, 0), mask)
    ImageDraw.Draw(tile).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=56 * S,
                                           outline=(150, 150, 146, 255) if theme == "light" else (60, 60, 62, 255), width=S)
    return tile


def sheet(name, title, screens):
    """screens: [(label, note, fn)] — each drawn light and dark, side by side."""
    margin, gap, head, foot = 90, 60, 190, 150
    pw, ph = W * S, H * S
    cols = len(screens) * 2
    canvas = Image.new("RGB", (margin * 2 + cols * pw + (cols - 1) * gap, head + ph + foot), (226, 225, 220))
    d = ImageDraw.Draw(canvas)
    d.text((margin, 60), title, font=ImageFont.truetype(AV, 64, index=2), fill=(17, 17, 17))
    x = margin
    for label, note, fn in screens:
        for theme in ("light", "dark"):
            canvas.paste(framed(fn(theme), theme), (x, head), framed(fn(theme), theme))
            if theme == "light":
                d.text((x, head + ph + 30), label, font=ImageFont.truetype(AV, 40, index=2), fill=(17, 17, 17))
                d.text((x, head + ph + 84), note, font=ImageFont.truetype(AV, 30, index=7), fill=(100, 100, 96))
            x += pw + gap
    canvas = canvas.resize((2400, round(canvas.height * 2400 / canvas.width)), Image.LANCZOS)
    OUT.mkdir(exist_ok=True)
    canvas.save(OUT / name, quality=88)
    print(f"previews/{name}: {canvas.width}×{canvas.height}")


def companion_sheet():
    """The three companion identities at 200, 64 and 28 points, light and dark — small-size readability."""
    rows = (("A · Grafitgyűrű", "core-entity-ring-01"), ("B · Pályák", "core-orbital-02"), ("C · Szintvonal", "core-contour-02"),
            ("C×A · Szintvonal, porral", "core-contour-dust-01"))
    sizes, row_h, half, label_w = (200, 64, 28), 260 * S, 520 * S, 250 * S
    canvas = Image.new("RGB", (label_w + 2 * half, 120 * S + len(rows) * row_h), THEMES["light"]["bg"])
    d = ImageDraw.Draw(canvas)
    d.rectangle((label_w + half, 0, canvas.width, canvas.height), fill=THEMES["dark"]["bg"])
    d.text((28 * S, 34 * S), "Boop — három kísérlet, három méretben", font=font("demi", 24), fill=(17, 17, 17))
    for c, size in enumerate(sizes):
        for h, theme in enumerate(("light", "dark")):
            x = label_w + h * half + (40 + c * 200) * S
            d.text((x, 84 * S), f"{size} pt", font=font("regular", 12), fill=THEMES[theme]["muted"])
    for r, (label, asset_id) in enumerate(rows):
        y0 = 120 * S + r * row_h
        d.text((28 * S, y0 + 100 * S), label, font=font("demi", 15), fill=(17, 17, 17))
        d.text((28 * S, y0 + 124 * S), asset_id, font=font("regular", 11), fill=(112, 112, 107))
        ink = ink_map(asset_id)
        box = ink.getbbox() or (0, 0, ink.width, ink.height)
        side = max(box[2] - box[0], box[3] - box[1])
        cx, cy = (box[0] + box[2]) // 2, (box[1] + box[3]) // 2
        crop = ink.crop((cx - side // 2, cy - side // 2, cx + side // 2, cy + side // 2))
        for h, theme in enumerate(("light", "dark")):
            xs = (30, 250, 380)
            for c, size in enumerate(sizes):
                m = crop.resize((size * S, size * S), Image.LANCZOS)
                x = label_w + h * half + xs[c] * S
                y = y0 + (row_h - size * S) // 2
                canvas.paste(Image.new("RGB", m.size, THEMES[theme]["art"]), (x, y), m)
    canvas = canvas.resize((2400, round(canvas.height * 2400 / canvas.width)), Image.LANCZOS)
    canvas.save(OUT / "boop-harom-kiserlet.jpg", quality=88)
    print(f"previews/boop-harom-kiserlet.jpg: {canvas.width}×{canvas.height}")


if __name__ == "__main__":
    sheet("iphone-1-ma.jpg", "Ma — két irányban", [
        ("Ma · B Graphite Atelier", "bo-graphite-klein3 + a Boop-gyűrű kicsiben", ma_b),
        ("Ma · A Carbon Ledger", "ledger-plate-01", ma_a)])
    sheet("iphone-2-edzes.jpg", "Edzés — C Kinetic Line", [
        ("Edzés fül", "force-smear-01", edzes_c),
        ("Edzésindítás, teljes képernyő", "force-burst-02", inditas_c)])
    sheet("iphone-3-test-regeneracio.jpg", "Test és regeneráció", [
        ("Test · D Bioform Atlas", "bioform-contour-tall-01", test_d),
        ("Pihenőnap", "stillness-wave-01", regen)])
    sheet("iphone-4-boop-unnep.jpg", "Boop és az ünnepi pillanat", [
        ("Boop, üres beszélgetés", "core-entity-ring-01", boop),
        ("Edzés vége", "celebration-ring-01", unnep)])
    sheet("iphone-5-onboarding-naplo.jpg", "Első indítás és Napló", [
        ("Első indítás", "graphite-origin-02", onboarding),
        ("Napló · E Daily Print", "print-brayer-01", naplo_e)])
    companion_sheet()
