#!/usr/bin/env python3
"""Atlas Graphite — the muscle-load map's derived files (mezo-r36n9.419).

1. Builds the silhouette mask of each full-body plate (`gr-anat-full-<side>-<m|f>-mask.heic`) from the plate's own
   alpha: the line work is closed a little, the outside is flood-filled from the border, the rest is the figure.
2. Renders the check sheet `kepek-atlas-graphite/izomterkep-ellenorzes.jpg` from the region table in
   `ios/BoopKit/Sources/BoopDesign/Grafit/GRMuscleMap.swift` — the app draws from the same table, so what is checked
   by eye here is what ships.

Usage: python3 atlas7-musclemap.py            (Pillow only; uses `sips` for HEIC)
"""
import os, re, subprocess, sys, tempfile
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..', '..', '..'))
RES = os.path.join(ROOT, 'ios/BoopKit/Sources/BoopDesign/Resources/Grafit')
SWIFT = os.path.join(ROOT, 'ios/BoopKit/Sources/BoopDesign/Grafit/GRMuscleMap.swift')
OUT = os.path.join(ROOT, 'docs/superpowers/research/boop-arculat/kepek-atlas-graphite')
PLATES = {'front-m': 'anat-full-front-m', 'front-f': 'anat-full-front-f', 'back-m': 'anat-full-back-m', 'back-f': 'anat-full-back-f'}
COLORS = {'chest': (33, 106, 131), 'shoulder': (200, 120, 30), 'biceps': (150, 60, 160), 'triceps': (190, 60, 90),
          'back': (20, 90, 66), 'core': (70, 150, 90), 'thigh': (60, 90, 190), 'glute': (170, 140, 20)}
PAPER = (244, 244, 239)


def sips(src, dst, fmt):
    subprocess.run(['sips', '-s', 'format', fmt, src, '--out', dst], check=True, capture_output=True)


def load_plate(name, tmp):
    png = os.path.join(tmp, name + '.png')
    sips(os.path.join(RES, f'gr-{name}.heic'), png, 'png')
    return Image.open(png).convert('RGBA')


def silhouette(plate):
    a = plate.getchannel('A')
    lines = a.point(lambda v: 255 if v > 14 else 0)
    closed = lines.filter(ImageFilter.MaxFilter(7))
    pad = ImageOps.expand(closed, border=4, fill=0)
    ImageDraw.floodfill(pad, (0, 0), 128)
    outside = pad.point(lambda v: 255 if v == 128 else 0).crop((4, 4, 4 + plate.width, 4 + plate.height))
    sil = ImageChops.invert(outside).filter(ImageFilter.MinFilter(7))
    # drop specks that are not the figure: keep what survives a strong opening
    core = sil.filter(ImageFilter.MinFilter(15)).filter(ImageFilter.MaxFilter(21))
    sil = ImageChops.multiply(sil, core.point(lambda v: 255 if v > 0 else 0))
    return sil.filter(ImageFilter.GaussianBlur(1.0))


def parse_table():
    text = open(SWIFT).read()
    text = text[text.index('BEGIN-TABLE'):text.index('END-TABLE')]
    crops = {m.group(1): [float(x) for x in m.group(2).split(',')]
             for m in re.finditer(r'"((?:front|back)-[mf])": \[([\d., ]+)\],', text)}
    regions = {}
    part = text[text.index('static let regions'):]
    starts = [(m.start(), m.group(1)) for m in re.finditer(r'"((?:front|back)-[mf])": \[\s*\n', part)]
    for i, (pos, plate) in enumerate(starts):
        block = part[pos:starts[i + 1][0] if i + 1 < len(starts) else len(part)]
        regions[plate] = {}
        for g in re.finditer(r'"(\w+)": \[((?:\s*b\([^)]*\),?\s*)+)\]', block):
            regions[plate][g.group(1)] = [tuple(float(x) for x in b.split(',')) for b in re.findall(r'b\(([^)]*)\)', g.group(2))]
    return crops, regions


def main():
    crops, regions = parse_table()
    tmp = tempfile.mkdtemp(prefix='a7mm-')
    try:
        font = ImageFont.truetype('/System/Library/Fonts/Helvetica.ttc', 22)
    except Exception:
        font = ImageFont.load_default()
    tiles = []
    for key, name in PLATES.items():
        plate = load_plate(name, tmp)
        W, H = plate.size
        sil = silhouette(plate)
        # the mask the app clips the wash with
        mask = Image.new('RGBA', (W, H), (255, 255, 255, 0)); mask.putalpha(sil)
        mpng = os.path.join(tmp, name + '-mask.png'); mask.save(mpng)
        sips(mpng, os.path.join(RES, f'gr-{name}-mask.heic'), 'heic')
        # the check picture: silhouette faint, the regions in their own colours, the engraving on top
        base = Image.new('RGBA', (W, H), PAPER + (255,))
        base.paste(Image.new('RGBA', (W, H), (225, 228, 222, 255)), (0, 0), sil)
        wash = Image.new('RGBA', (W, H), (0, 0, 0, 0))
        d = ImageDraw.Draw(wash)
        for group, blobs in regions.get(key, {}).items():
            for (x, y, rx, ry) in blobs:
                d.ellipse([(x - rx) * W, (y - ry) * H, (x + rx) * W, (y + ry) * H], fill=COLORS[group] + (165,))
        wash = wash.filter(ImageFilter.GaussianBlur(3))
        wash.putalpha(ImageChops.multiply(wash.getchannel('A'), sil))
        base.alpha_composite(wash)
        base.alpha_composite(plate)
        c = crops.get(key, [0, 0, 1, 1])
        tile = base.crop((int(c[0] * W), int(c[1] * H), int(c[2] * W), int(c[3] * H))).convert('RGB')
        tile = tile.resize((int(tile.width * 1.25), int(tile.height * 1.25)), Image.LANCZOS)
        tiles.append((key, tile))
        print(key, 'plate', plate.size, 'groups', sorted(regions.get(key, {})))
    pad = 26
    Wt = sum(t.width for _, t in tiles) + pad * (len(tiles) + 1)
    Ht = max(t.height for _, t in tiles) + 130
    sheet = Image.new('RGB', (Wt, Ht), PAPER)
    d = ImageDraw.Draw(sheet)
    x = pad
    for key, t in tiles:
        sheet.paste(t, (x, 50)); d.text((x, 14), key, fill=(32, 39, 37), font=font); x += t.width + pad
    x = pad
    for g, col in COLORS.items():
        d.rectangle([x, Ht - 52, x + 22, Ht - 30], fill=col); d.text((x + 30, Ht - 54), g, fill=(32, 39, 37), font=font)
        x += 60 + int(d.textlength(g, font=font))
    os.makedirs(OUT, exist_ok=True)
    out = os.path.join(OUT, 'izomterkep-ellenorzes.jpg')
    sheet.save(out, quality=88)
    print('sheet', out, sheet.size)


if __name__ == '__main__':
    main()
