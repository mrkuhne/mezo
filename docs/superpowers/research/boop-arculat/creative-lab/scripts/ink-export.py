#!/usr/bin/env python3
"""Turns the selected stills into the form the iPhone prototypes use: a one-channel "ink map".

  python3 ink-export.py            # writes ../design-lab/BoopLab/Resources/ink-*.heic and optimized/index.json

The paper is flat-fielded to nothing and only the ink is kept, stored as light on black (255 = full ink). The app
turns that brightness into transparency and fills it with any colour, so one small file serves the light page, the
dark page (chalk) and both signal colours. HEIC is written with macOS `sips`; nothing is uploaded anywhere.
"""
import json
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageFilter, ImageMath, ImageOps

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw-generations"
OUT = ROOT.parent / "design-lab" / "BoopLab" / "Resources"
LONG_EDGE = 1400

# name in the app -> (source id, family, what it is for)
LIBRARY = {
    "ink-origin": ("kor-1/origin-hi-01", "origin", "morning / Ma plate, onboarding"),
    "ink-origin-2": ("kor-1/origin-hi-02", "origin", "alternate morning plate"),
    "ink-state-calm": ("kor-1/graphite-state-calm", "state", "one structure, low energy"),
    "ink-state-balanced": ("kor-1/graphite-state-balanced", "state", "one structure, mid energy"),
    "ink-state-charged": ("kor-1/graphite-state-charged", "state", "one structure, high energy"),
    "ink-force-arc": ("kor-1/force-arc-02", "force", "workout, load"),
    "ink-force-arc-2": ("kor-1/force-arc-03", "force", "workout, load"),
    "ink-force-smear": ("kor-1/force-smear-02", "force", "workout band"),
    "ink-force-burst": ("kor-1/force-burst-hi-01", "force", "workout start, tall"),
    "ink-force-tall": ("kor-1/force-arc-tall-01", "force", "workout, tall"),
    "ink-bioform": ("kor-1/bioform-tall-hi-01", "bioform", "body figure, tall"),
    "ink-bioform-2": ("kor-1/bioform-tall-hi-02", "bioform", "body figure, tall"),
    "ink-contour": ("kor-1/bioform-contour-02", "bioform", "contour field"),
    "ink-mesh": ("kor-1/bioform-mesh-02", "bioform", "mesh field"),
    "ink-still-horizon": ("kor-1/stillness-horizon-01", "recovery", "recovery, rest day"),
    "ink-still-rings": ("kor-1/stillness-rings-02", "recovery", "recovery"),
    "ink-still-wave": ("kor-1/stillness-wave-02", "recovery", "recovery, journal"),
    "ink-still-tall": ("kor-1/stillness-tall-01", "recovery", "recovery, tall"),
    "ink-sleep-crescent": ("kor-1/sleep-crescent-01", "sleep", "sleep"),
    "ink-sleep-strata": ("kor-1/sleep-strata-01", "sleep", "sleep stages"),
    "ink-sleep-tall": ("kor-1/sleep-crescent-tall-01", "sleep", "sleep, tall"),
    "ink-sleep-drift": ("kor-1/sleep-drift-01", "sleep", "sleep, quiet"),
    "ink-food-bowl": ("kor-1/nourish-bowl-01", "food", "food"),
    "ink-food-three": ("kor-1/nourish-three-02", "food", "three macros"),
    "ink-food-seeds": ("kor-1/nourish-seeds-02", "food", "food"),
    "ink-sport-ridge": ("kor-1/sport-ridge-01", "sport", "sport, terrain"),
    "ink-sport-route": ("kor-1/sport-route-01", "sport", "sport, route"),
    "ink-sport-wind": ("kor-1/sport-wind-01", "sport", "sport, speed"),
    "ink-sport-laps": ("kor-1/sport-laps-01", "sport", "sport, laps"),
    "ink-week-piles": ("kor-1/week-seven-piles-02", "week", "weekly summary, seven days"),
    "ink-week-rings": ("kor-1/week-seven-rings-02", "week", "weekly summary, seven days"),
    "ink-celebration": ("kor-1/celebration-ring-hi-01", "celebration", "closed ring"),
    "ink-celebration-2": ("kor-1/celebration-ring-hi-02", "celebration", "closed ring"),
    "ink-celebration-rise": ("kor-1/celebration-rise-01", "celebration", "rise"),
    "ink-empty": ("kor-1/empty-drift-01", "state", "empty state"),
    "ink-offline": ("kor-1/offline-line-01", "state", "offline / error state"),
    "ink-halftone": ("kor-1/print-halftone-disc-01", "print", "Daily Print disc"),
    "ink-brayer": ("kor-1/print-brayer-02", "print", "Daily Print roller mark"),
    "ink-trace": ("kor-1/trace-marks-02", "journal", "journal marks"),
    "ink-ring": ("kor-1/core-ring-02", "companion", "companion reference, large"),
    "ink-ring-2": ("kor-1/core-ring-03", "companion", "companion reference, large"),
    "ink-contour-core": ("kor-1/core-contour-03", "companion", "contour alternative"),
    "ink-rub": ("kor-1/texture-rub-02", "texture", "hatch texture"),
}


def ink_map(path):
    """255 = full ink, 0 = paper. Flat-fields the paper and clips its texture away."""
    g = Image.open(path).convert("L")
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
    return ImageOps.invert(clean).point(lambda v: 0 if v < 12 else min(255, int((v - 12) * 255 / 224)))


def paper_grain(path):
    """Paper texture as a faint grain map (255 = darkest fibre), for a tiled overlay."""
    g = Image.open(path).convert("L")
    soft = g.filter(ImageFilter.GaussianBlur(14))
    return ImageMath.lambda_eval(
        lambda a: a["convert"](a["min"](a["max"]((a["b"] - a["a"]) * 9, 0), 255), "L"), a=g, b=soft)


def write(img, name, long_edge=LONG_EDGE):
    scale = min(1.0, long_edge / max(img.size))
    if scale < 1.0:
        img = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    with tempfile.TemporaryDirectory() as tmp:
        png = Path(tmp) / f"{name}.png"
        img.save(png)
        out = OUT / f"{name}.heic"
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "62", str(png), "--out", str(out)],
                       check=True, capture_output=True)
    return out, img.size


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    index, total_in, total_out = [], 0, 0
    for name, (src, family, use) in LIBRARY.items():
        path = RAW / f"{src}.jpg"
        out, size = write(ink_map(path), name)
        total_in += path.stat().st_size
        total_out += out.stat().st_size
        index.append({"name": name, "source": src, "family": family, "use": use, "pixels": list(size),
                      "bytes": out.stat().st_size, "source_bytes": path.stat().st_size})
    out, size = write(paper_grain(RAW / "kor-1/texture-paper-01.jpg").crop((128, 128, 1152, 1152)), "tex-paper", 768)
    index.append({"name": "tex-paper", "source": "kor-1/texture-paper-01", "family": "texture",
                  "use": "paper grain, tiled", "pixels": list(size), "bytes": out.stat().st_size})
    (ROOT / "optimized").mkdir(exist_ok=True)
    (ROOT / "optimized" / "index.json").write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n")
    print(f"{len(index)} ink maps · source {total_in / 1e6:.1f} MB -> app {total_out / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
