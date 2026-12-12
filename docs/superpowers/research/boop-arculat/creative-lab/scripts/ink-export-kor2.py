#!/usr/bin/env python3
"""Round 2 — the engraved illustration family as one-channel "ink maps" (255 = full ink, 0 = bare surface).

  python3 ink-export-kor2.py            # writes ../optimized/kor-2/*.heic + index-kor-2.json, and copies the
                                        # app's subset into ios/BoopKit/Sources/BoopDesign/Resources/Atlasz/

A pencil drawing on paper keeps its graphite (the paper is flat-fielded away); a chalk drawing on black keeps its
chalk (the black is flat-fielded away). The app turns the brightness into transparency and fills it with a colour,
so the paper drawings serve the light surfaces and the chalk drawings the dark and the deep ones. HEIC is written
with macOS `sips`; nothing is uploaded anywhere.
"""
import json
import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageFilter, ImageMath, ImageOps

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw-generations" / "kor-2"
OUT = ROOT / "optimized" / "kor-2"
APP = ROOT.parents[4] / "ios" / "BoopKit" / "Sources" / "BoopDesign" / "Resources" / "Atlasz"
LONG_EDGE = 1152

# name in the app -> (source id, kind, family, what it is for). kind: paper | chalk | wash
LIBRARY = {
    "eng-dumbbell": ("k2-dumbbell-large", "paper", "training", "gym day"),
    "eng-dumbbell-chalk": ("k2s-dumbbell-chalk", "chalk", "training", "gym day, dark"),
    "eng-dumbbell-2": ("k2s-dumbbell-eng", "paper", "training", "alternate, whole object"),
    "eng-volleyball": ("k2-volleyball-1", "paper", "sport", "volleyball"),
    "eng-volleyball-chalk": ("k2-volleyball-chalk", "chalk", "sport", "volleyball, dark"),
    "eng-volleyball-2": ("k2-volleyball-2", "paper", "sport", "alternate"),
    "eng-shoe": ("k2-shoe", "paper", "sport", "running and outdoor"),
    "eng-shoe-chalk": ("k2-shoe-chalk", "chalk", "sport", "running and outdoor, dark"),
    "eng-bowl": ("k2-bowl-1", "paper", "nutrition", "food"),
    "eng-bowl-chalk": ("k2-bowl-chalk", "chalk", "nutrition", "food, dark"),
    "eng-bowl-2": ("k2-bowl-2", "paper", "nutrition", "breakfast, alternate"),
    "eng-moon": ("k2s-moon-hyb", "paper", "sleep", "sleep"),
    "eng-moon-chalk": ("k2s-moon-chalk", "chalk", "sleep", "sleep, dark"),
    "eng-moon-2": ("k2s-moon-eng", "paper", "sleep", "alternate, large"),
    "eng-moon-line": ("k2s-moon-line", "paper", "sleep", "fine-line variant"),
    "eng-back": ("k2-back-2", "paper", "body", "body, health"),
    "eng-back-chalk": ("k2-back-2-chalk", "chalk", "body", "body, health, dark"),
    "eng-back-2": ("k2-back-1", "paper", "body", "alternate, cropped"),
    "eng-heart": ("k2-heart", "paper", "body", "health, recovery"),
    "eng-heart-chalk": ("k2-heart-chalk", "chalk", "body", "health, recovery, dark"),
    "eng-fern": ("k2-fern", "paper", "recovery", "regeneration"),
    "eng-fern-chalk": ("k2-fern-chalk", "chalk", "recovery", "regeneration, dark"),
    "eng-sunrise": ("k2-sunrise", "paper", "morning", "morning"),
    "eng-sunrise-chalk": ("k2-sunrise-chalk-2", "chalk", "morning", "morning hero"),
    "eng-sunrise-chalk-2": ("k2-sunrise-chalk-1", "chalk", "morning", "morning hero, rays"),
    "eng-evening-chalk": ("k2-evening-chalk", "chalk", "evening", "evening"),
    "eng-stones": ("k2-stones", "paper", "habits", "daily chain"),
    "eng-stones-chalk": ("k2-stones-chalk", "chalk", "habits", "daily chain, dark"),
    "eng-compass": ("k2-compass", "paper", "routine", "direction"),
    "eng-compass-chalk": ("k2-compass-chalk", "chalk", "routine", "direction, dark"),
    "eng-loupe": ("k2-loupe", "paper", "weekly", "weekly discoveries"),
    "eng-loupe-chalk": ("k2-loupe-chalk", "chalk", "weekly", "weekly discoveries, dark"),
    "eng-spyglass": ("k2-spyglass", "paper", "weekly", "the week ahead"),
    "eng-spyglass-chalk": ("k2-spyglass-chalk", "chalk", "weekly", "the week ahead, dark"),
    "eng-terrain": ("k2-terrain-1", "paper", "contour", "abstract contour composition"),
    "eng-terrain-2": ("k2-terrain-2", "paper", "contour", "abstract contour composition"),
    "eng-terrain-chalk": ("k2-terrain-chalk", "chalk", "contour", "abstract contour composition, dark"),
    "eng-dumbbell-line": ("k2s-dumbbell-line", "paper", "training", "fine-line variant"),
    "wash-sweep": ("k2s-wash-sweep", "wash", "pigment", "flowing sweep"),
    "wash-ring": ("k2s-wash-ring", "wash", "pigment", "open ring"),
    "wash-ridge": ("k2-wash-ridge", "wash", "pigment", "two ridges"),
    "wash-bloom": ("k2-wash-bloom", "wash", "pigment", "bloom"),
    "wash-bands": ("k2-wash-bands", "wash", "pigment", "mist bands"),
}

# What the Ma screen uses today; the rest stays in the library for the other screens.
IN_APP = [
    "eng-sunrise-chalk", "eng-evening-chalk", "eng-dumbbell", "eng-dumbbell-chalk", "eng-volleyball", "eng-volleyball-chalk", "eng-shoe",
    "eng-shoe-chalk", "eng-bowl", "eng-bowl-chalk", "eng-back", "eng-back-chalk", "eng-heart-chalk", "eng-moon-chalk",
    "eng-fern", "eng-fern-chalk", "eng-compass", "eng-compass-chalk", "eng-loupe", "eng-loupe-chalk", "eng-spyglass",
    "eng-spyglass-chalk", "eng-stones", "eng-stones-chalk", "eng-terrain", "eng-terrain-chalk",
    "wash-sweep", "wash-ring", "wash-ridge", "wash-bloom", "wash-bands",
]


def ink_map(g, clip=12):
    """255 = full ink, 0 = bare surface, from a dark-on-light image. Flat-fields the surface, clips its texture."""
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
    return ImageOps.invert(clean).point(lambda v: 0 if v < clip else min(255, int((v - clip) * 255 / (236 - clip))))


def convert(path, kind):
    g = Image.open(path).convert("L")
    if kind == "chalk":            # white on black: the black is the surface
        return ink_map(ImageOps.invert(g), clip=20)
    if kind == "wash":             # keep the soft edges of the wash: a lower clip, a slight blur against JPEG grain
        return ink_map(g.filter(ImageFilter.GaussianBlur(0.6)), clip=8)
    return ink_map(g)


def write(img, name):
    scale = min(1.0, LONG_EDGE / max(img.size))
    if scale < 1.0:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    with tempfile.TemporaryDirectory() as tmp:
        png = Path(tmp) / f"{name}.png"
        img.save(png)
        out = OUT / f"ink-{name}.heic"
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "58", str(png), "--out", str(out)],
                       check=True, capture_output=True)
    return out, img.size


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    index, total_in, total_out, app_bytes = [], 0, 0, 0
    for name, (src, kind, family, use) in LIBRARY.items():
        path = RAW / f"{src}.jpg"
        out, size = write(convert(path, kind), name)
        total_in += path.stat().st_size
        total_out += out.stat().st_size
        in_app = name in IN_APP
        if in_app:
            shutil.copy2(out, APP / out.name)
            app_bytes += out.stat().st_size
        index.append({"name": name, "source": f"kor-2/{src}", "kind": kind, "family": family, "use": use,
                      "pixels": list(size), "bytes": out.stat().st_size, "in_app": in_app})
    (ROOT / "optimized" / "index-kor-2.json").write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(index)} ink maps · source {total_in / 1e6:.1f} MB -> library {total_out / 1e6:.1f} MB · "
          f"{len(IN_APP)} in the app, {app_bytes / 1e6:.2f} MB")


if __name__ == "__main__":
    main()
