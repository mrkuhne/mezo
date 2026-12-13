#!/usr/bin/env python3
"""Atlas Graphite (round kor-7) — turn the raw graphite engravings into transparent app illustrations.

  python3 atlas7-export.py [--quality 80] [--scale 1.0] [--only name,name]

Reads  raw-generations/kor-7/<raw>.jpg   (graphite + a little green/blue pigment on flat off-white paper)
Writes ios/BoopKit/Sources/BoopDesign/Resources/Grafit/gr-<name>.heic    (light ground: graphite + forest/ocean)
       ios/BoopKit/Sources/BoopDesign/Resources/Grafit/gr-<name>-d.heic  (dark ground: chalk + jade/sky)
       manifest/kor-7-export.json, and the four contact sheets in ../kepek-atlas-graphite/.

Per image (Pillow only, no numpy): paper colour = median of a 24 px border frame; ink density d from the darkest
channel (soft knee so paper grain vanishes, gamma 0.85); the paper is un-mixed from each ink pixel to read its true
colour; saturation + hue decide the pigment weight w (green 70-165 deg -> forest/jade, blue 195-260 -> ocean/sky,
165-195 blends, every other hue is graphite; 10 deg soft ramps at the outer edges). Light = lerp(graphite, pigment, w)
with alpha d; dark = lerp(chalk, pigment, w) with alpha d**1.15*0.92. Then crop to the ink (3 % margin), resize
(LANCZOS) and write HEIC through macOS `sips` (the intermediate PNGs live in a temp dir). Anatomy pairs share one
canvas; the four full-body plates share one canvas, centre line and baseline.
"""
import argparse, json, math, os, shutil, subprocess, sys, tempfile
from multiprocessing import Pool
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent            # creative-lab
RAW = ROOT / "raw-generations" / "kor-7"
REPO = ROOT.parents[4]
OUT = REPO / "ios" / "BoopKit" / "Sources" / "BoopDesign" / "Resources" / "Grafit"
MANIFEST = ROOT / "manifest" / "kor-7-export.json"
SHEETS = ROOT.parent / "kepek-atlas-graphite"

GRAPHITE = (32, 39, 37); CHALK = (236, 239, 234)
FOREST = (20, 90, 66); OCEAN = (33, 106, 131)
JADE = (116, 205, 163); SKY = (116, 186, 217)

OBJECTS = """nautilus a7-nautilus|armillary a7-armillary|bust a7-bust-x1|ginkgo a7s-ginkgo-f31fast|ginkgo-sprig a7-ginkgo-sprig-x1|
sunrise a7-sunrise|sun a7-sun|sun-cloud a7-sun-cloud|moon a7-moon|fern a7-fern|feather a7-feather|bowl a7-bowl|glass a7-glass|
cup a7-cup|capsules a7-capsules|wine a7-wine|pomegranate a7-pomegranate|dumbbell a7s-dumbbell-f31fast|kettlebell a7-kettlebell|
shoe a7-shoe-x1|volleyball a7-volleyball|basketball a7-basketball|football a7-football|tennis a7-tennis|bicycle a7-bicycle|
goggles a7-goggles|boot a7-boot|rings a7-rings|stopwatch a7-stopwatch|whistle a7-whistle|heart a7s-heart-f31fast|brain a7-brain|
lungs a7-lungs|muscle a7-muscle|knee a7-knee|stomach a7-stomach|scale a7-scale|thermometer a7-thermometer|
stethoscope a7-stethoscope|handaxe a7-handaxe"""
FLOWS = "flow-morning a7-flow-morning|flow-day a7-flow-day|flow-evening a7-flow-evening"
# anatomy plate -> (raw m, raw f)
ANAT = {
    "full-front": ("a7-anat-full-front-m-2", "a7-anat-full-front-f-2"),
    "full-back": ("a7-anat-full-back-m-2", "a7-anat-full-back-f-2"),
    "upper-front": ("a7-anat-upper-front-m-x1", "a7-anat-upper-front-f"),
    "upper-back": ("a7-anat-upper-back-m", "a7-anat-upper-back-f"),
    "shoulder-back": ("a7-anat-shoulder-back-m", "a7-anat-shoulder-back-f"),
    "chest-torso": ("a7-anat-chest-torso-m", "a7-anat-chest-torso-f"),
    "arm": ("a7-anat-arm-m-x1", "a7-anat-arm-f-x1"),
    "lower": ("a7-anat-lower-m", "a7-anat-lower-f"),
    "thigh-glute": ("a7-anat-thigh-glute-m", "a7-anat-thigh-glute-f"),
    "composition": ("a7-anat-composition-m-x1", "a7-anat-composition-f"),
    "monitor": ("a7-anat-monitor-m", "a7-anat-monitor-f"),
}
BIG = 700
BIGSET = set("dumbbell nautilus moon kettlebell shoe bowl heart lungs muscle bust ginkgo-sprig sunrise sun sun-cloud".split())
CUT = {"chest-torso": 0.74, "upper-front": 0.80}   # keep this share of the cropped height, fade the last 6 %
FULL = ["full-front", "full-back"]


def pairs(s):
    return [tuple(x.split()) for x in s.replace("\n", "").split("|") if x.strip()]


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def paper_of(img):
    w, h = img.size
    strips = [img.crop((0, 0, w, 24)), img.crop((0, h - 24, w, h)), img.crop((0, 24, 24, h - 24)), img.crop((w - 24, 24, w, h - 24))]
    px = []
    for s in strips:
        px.extend(s.getdata())
    n = len(px)
    return tuple(sorted(p[c] for p in px)[n // 2] for c in range(3))


def build(job):
    """raw jpg -> (light RGBA, dark RGBA) at full size, paper transparent.
    Density from linear luminance with a multiplicative grain knee only; pigment weight from the ORIGINAL pixel's
    chroma after normalising by the paper colour (so pale tinted hatching stays pale)."""
    raw, flow = job
    img = Image.open(RAW / (raw + ".jpg")).convert("RGB")
    W, H = img.size
    paper = paper_of(img)
    pr, pg, pb = paper
    pl = 0.2126 * pr + 0.7152 * pg + 0.0722 * pb
    lo, hi = (0.012, 0.05) if flow else (0.025, 0.10)
    data = img.tobytes()
    n = W * H
    L = bytearray(n * 4); D = bytearray(n * 4)
    ipr, ipg, ipb = 255.0 / pr, 255.0 / pg, 255.0 / pb
    den = pl - 30.0
    for i in range(n):
        r = data[3 * i]; g = data[3 * i + 1]; b = data[3 * i + 2]
        d = (pl - (0.2126 * r + 0.7152 * g + 0.0722 * b)) / den
        if d <= lo:
            continue
        if d > 1.0: d = 1.0
        d *= smooth(lo, hi, d)
        if d <= 0.0:
            continue
        nr = min(255.0, r * ipr); ng = min(255.0, g * ipg); nb = min(255.0, b * ipb)
        mx = max(nr, ng, nb); mn = min(nr, ng, nb); c = mx - mn
        w = 0.0; tb = 0.0
        if c > 16:
            if mx == nr: hue = ((ng - nb) / c) % 6
            elif mx == ng: hue = (nb - nr) / c + 2
            else: hue = (nr - ng) / c + 4
            hue *= 60.0
            if 60 <= hue < 70: hw = (hue - 60) / 10
            elif 70 <= hue <= 165: hw = 1.0
            elif 165 < hue < 195: hw = 1.0; tb = (hue - 165) / 30
            elif 195 <= hue <= 260: hw = 1.0; tb = 1.0
            elif 260 < hue < 270: hw = (270 - hue) / 10; tb = 1.0
            else: hw = 0.0
            w = smooth(16, 52, c) * hw
        j = 4 * i
        if w > 0:
            for k in range(3):
                pgm = FOREST[k] + (OCEAN[k] - FOREST[k]) * tb
                pd = JADE[k] + (SKY[k] - JADE[k]) * tb
                L[j + k] = int(GRAPHITE[k] + (pgm - GRAPHITE[k]) * w)
                D[j + k] = int(CHALK[k] + (pd - CHALK[k]) * w)
        else:
            L[j], L[j + 1], L[j + 2] = GRAPHITE
            D[j], D[j + 1], D[j + 2] = CHALK
        L[j + 3] = int(d * 255 + 0.5)
        D[j + 3] = int(min(1.0, d * 1.12) * 255 + 0.5)
    return raw, Image.frombytes("RGBA", (W, H), bytes(L)), Image.frombytes("RGBA", (W, H), bytes(D))


def ink_bbox(L):
    return L.getchannel("A").point(lambda a: 255 if a > 8 else 0).getbbox()


def crop_box(L, flow=False):
    x0, y0, x1, y1 = ink_bbox(L)
    mx = round(0.03 * (x1 - x0)); my = round(0.03 * (y1 - y0))
    W, H = L.size
    if flow:
        return (max(0, x0 - mx), max(0, y0 - my), min(W, x1 + mx), min(H, y1 + my))
    return (x0 - mx, y0 - my, x1 + mx, y1 + my)       # may leave the image: Pillow pads with transparency


def fade_bottom(im, share=0.06):
    w, h = im.size
    n = max(1, round(h * share))
    a = im.getchannel("A")
    ramp = Image.new("L", (w, h), 255)
    for k in range(n):
        v = int(255 * (1 - (k + 1) / n))
        ramp.paste(v, (0, h - n + k, w, h - n + k + 1))
    from PIL import ImageChops
    im.putalpha(ImageChops.multiply(a, ramp))
    return im


def resize_to(im, scale):
    w, h = im.size
    return im.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)


def save_heic(im, name, tmp, quality):
    png = Path(tmp) / (name + ".png")
    out = OUT / (name + ".heic")
    im.save(png)
    subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", str(quality), str(png), "--out", str(out)], check=True, capture_output=True)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--quality", type=int, default=60)
    ap.add_argument("--scale", type=float, default=1.0)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True); SHEETS.mkdir(parents=True, exist_ok=True); MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    objs = [(n, r, "object") for n, r in pairs(OBJECTS)] + [(n, r, "flow") for n, r in pairs(FLOWS)]
    jobs = {r: n in ("flow-morning", "flow-day", "flow-evening") for n, r, _ in objs}
    for plate, (rm, rf) in ANAT.items():
        jobs[rm] = False; jobs[rf] = False
    if os.environ.get("ATLAS7_CACHE") and Path(os.environ["ATLAS7_CACHE"]).exists():
        import pickle
        built = pickle.load(open(os.environ["ATLAS7_CACHE"], "rb"))
    else:
        with Pool(os.cpu_count() or 4) as p:
            built = {r: (L, D) for r, L, D in p.map(build, list(jobs.items()))}
        if os.environ.get("ATLAS7_CACHE"):
            import pickle
            pickle.dump(built, open(os.environ["ATLAS7_CACHE"], "wb"))
    S = a.scale
    tmp = tempfile.mkdtemp(prefix="atlas7-")
    final = {}   # name -> (L, D, raw, family)

    # objects and flows
    for name, raw, fam in objs:
        L, D = built[raw]
        box = crop_box(L, fam == "flow")
        cl, cd = L.crop(box), D.crop(box)
        s = (BIG if name in BIGSET else 540) * S / max(cl.size) if fam == "object" else 1000 * S / max(cl.size)
        final[name] = (resize_to(cl, s), resize_to(cd, s), raw, fam)

    # anatomy
    FH = round(960 * S)
    fullplates = {}
    for plate, (rm, rf) in ANAT.items():
        ims = []
        for raw in (rm, rf):
            L, D = built[raw]
            fig = ink_bbox(L)
            if plate in FULL:
                fullplates[raw] = (L, D, fig)
                continue
            box = crop_box(L)
            cl, cd = L.crop(box), D.crop(box)
            if plate in CUT:
                h = cl.size[1]; ch = round(h * CUT[plate])
                cl = fade_bottom(cl.crop((0, 0, cl.size[0], ch))); cd = fade_bottom(cd.crop((0, 0, cd.size[0], ch)))
            ims.append((cl, cd, raw))
        if plate in FULL:
            continue
        if plate == "composition":
            s = FH / max(i[0].size[1] for i in ims)
        else:
            s = 760 * S / max(max(i[0].size) for i in ims)
        sc = [(resize_to(c, s), resize_to(d, s), r) for c, d, r in ims]
        cw = max(i[0].size[0] for i in sc); chh = max(i[0].size[1] for i in sc)
        for (cl, cd, raw), sx in zip(sc, ("m", "f")):
            top = plate in CUT
            ox = (cw - cl.size[0]) // 2; oy = 0 if top else (chh - cl.size[1]) // 2
            PL = Image.new("RGBA", (cw, chh), (0, 0, 0, 0)); PD = Image.new("RGBA", (cw, chh), (0, 0, 0, 0))
            PL.paste(cl, (ox, oy)); PD.paste(cd, (ox, oy))
            final["anat-%s-%s" % (plate, sx)] = (PL, PD, raw, "anatomy")
    # the four full-body plates: same canvas, centre line, baseline, figure height
    figH = round(FH * 0.94); margin = (FH - figH) // 2
    scaled = {}
    maxw = 0
    for raw, (L, D, fig) in fullplates.items():
        s = figH / (fig[3] - fig[1])
        cl = resize_to(L.crop(fig), s); cd = resize_to(D.crop(fig), s)
        scaled[raw] = (cl, cd); maxw = max(maxw, cl.size[0])
    cw = (maxw + 2 * margin + 1) // 2 * 2
    figbox = {}
    for plate in FULL:
        for sx, raw in zip(("m", "f"), ANAT[plate]):
            cl, cd = scaled[raw]
            ox = (cw - cl.size[0]) // 2; oy = FH - margin - cl.size[1]
            PL = Image.new("RGBA", (cw, FH), (0, 0, 0, 0)); PD = Image.new("RGBA", (cw, FH), (0, 0, 0, 0))
            PL.paste(cl, (ox, oy)); PD.paste(cd, (ox, oy))
            final["anat-%s-%s" % (plate, sx)] = (PL, PD, raw, "anatomy")
            figbox["anat-%s-%s" % (plate, sx)] = [round(ox / cw, 3), round(oy / FH, 3), round((ox + cl.size[0]) / cw, 3), round((oy + cl.size[1]) / FH, 3)]

    only = set(x for x in a.only.split(",") if x)
    man = []; total = 0
    decoded = {}
    for name, (L, D, raw, fam) in final.items():
        if only and name not in only:
            continue
        p1 = save_heic(L, "gr-" + name, tmp, a.quality); p2 = save_heic(D, "gr-" + name + "-d", tmp, a.quality)
        b1, b2 = p1.stat().st_size, p2.stat().st_size; total += b1 + b2
        man.append({"name": name, "raw": raw + ".jpg", "width": L.size[0], "height": L.size[1], "bytes_light": b1, "bytes_dark": b2, "family": fam,
                    **({"figure_bbox": figbox[name]} if name in figbox else {})})
        # decode the HEIC again for the contact sheets (proves alpha survived)
        for p, key in ((p1, "l"), (p2, "d")):
            dp = Path(tmp) / ("dec-" + p.stem + ".png")
            subprocess.run(["sips", "-s", "format", "png", str(p), "--out", str(dp)], check=True, capture_output=True)
            decoded[(name, key)] = Image.open(dp).convert("RGBA")
    json.dump({"quality": a.quality, "total_bytes": total, "assets": man}, open(MANIFEST, "w"), indent=1)
    sheets(final, decoded, only)
    if not only:
        compare(decoded)
    shutil.rmtree(tmp)
    print("assets", len(man), "total bytes", total)


def compare(decoded):
    names = [("bowl", "a7-bowl"), ("cup", "a7-cup"), ("capsules", "a7-capsules"), ("heart", "a7s-heart-f31fast"), ("boot", "a7-boot"), ("nautilus", "a7-nautilus")]
    cell = 520
    sheet = Image.new("RGB", (len(names) * cell // 2 * 1, 2 * cell), (244, 244, 239))
    sheet = Image.new("RGB", (3 * 2 * cell, 2 * (cell + 24)), (244, 244, 239)); dr = ImageDraw.Draw(sheet); f = font(15)
    for i, (n, raw) in enumerate(names):
        x, y = (i % 3) * 2 * cell, (i // 3) * (cell + 24)
        r = Image.open(RAW / (raw + ".jpg")).convert("RGB"); r.thumbnail((cell - 10, cell - 10), Image.LANCZOS)
        sheet.paste(r, (x + 5, y + 5))
        e = decoded[(n, "l")]; bg = Image.new("RGBA", e.size, (244, 244, 239, 255)); bg.alpha_composite(e); bg = bg.convert("RGB"); bg.thumbnail((cell - 10, cell - 10), Image.LANCZOS)
        sheet.paste(bg, (x + cell + 5, y + 5))
        dr.text((x + 8, y + cell), n + "  raw | export", fill=(60, 60, 60), font=f)
    sheet.save(SHEETS / "export-osszevetes.jpg", quality=88)


def font(sz):
    for f in ("/System/Library/Fonts/Helvetica.ttc", "/System/Library/Fonts/Supplemental/Arial.ttf"):
        try:
            return ImageFont.truetype(f, sz)
        except Exception:
            pass
    return ImageFont.load_default()


def over(bg, im, box):
    w, h = box
    t = im.copy(); t.thumbnail((w, h), Image.LANCZOS)
    return t


def sheets(final, decoded, only):
    if only:
        return
    names = [n for n in final if not n.startswith("anat-")]
    for key, bgc, fn, txt in (("l", (244, 244, 239), "assetek-vilagos.jpg", (60, 60, 60)), ("d", (18, 24, 23), "assetek-sotet.jpg", (190, 195, 190))):
        cols, cell, lab = 8, 296, 22
        rows = math.ceil(len(names) / cols)
        sheet = Image.new("RGB", (cols * cell, rows * (cell + lab)), bgc); dr = ImageDraw.Draw(sheet); f = font(14)
        for i, n in enumerate(names):
            x, y = (i % cols) * cell, (i // cols) * (cell + lab)
            t = over(None, decoded[(n, key)], (cell - 16, cell - 16))
            sheet.paste(t, (x + (cell - t.size[0]) // 2, y + 8 + (cell - 16 - t.size[1]) // 2), t)
            dr.text((x + 8, y + cell, ), n, fill=txt, font=f)
        sheet.save(SHEETS / fn, quality=88)
    plates = list(ANAT)
    for key, bgc, fn, txt in (("l", (244, 244, 239), "anatomia-ferfi-noi.jpg", (60, 60, 60)), ("d", (18, 24, 23), "anatomia-ferfi-noi-sotet.jpg", (190, 195, 190))):
        cols, cw_, ch_, lab = 4, 600, 640, 24
        rows = math.ceil(len(plates) / cols)
        sheet = Image.new("RGB", (cols * cw_, rows * (ch_ + lab)), bgc); dr = ImageDraw.Draw(sheet); f = font(15)
        for i, p in enumerate(plates):
            x, y = (i % cols) * cw_, (i // cols) * (ch_ + lab)
            m, fm = decoded[("anat-%s-m" % p, key)], decoded[("anat-%s-f" % p, key)]
            pair = Image.new("RGBA", (m.size[0] * 2 + 10, m.size[1]), (0, 0, 0, 0)); pair.paste(m, (0, 0)); pair.paste(fm, (m.size[0] + 10, 0))
            t = over(None, pair, (cw_ - 16, ch_ - 16))
            sheet.paste(t, (x + (cw_ - t.size[0]) // 2, y + 8), t)
            dr.text((x + 8, y + ch_), "anat-%s  (m | f)" % p, fill=txt, font=f)
        sheet.save(SHEETS / fn, quality=88)


if __name__ == "__main__":
    main()
