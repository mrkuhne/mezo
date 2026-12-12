#!/usr/bin/env python3
"""Contact sheets for the creative-lab experiment.

  python3 sheet.py <out.jpg> <title> <id,id,...|@all> [--best id,id] [--cell 560]

Reads manifest/assets.json, lays the named candidates out in rows of equal height on paper white, labels each
with its id, model and list price, and frames the ones passed in --best.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
PAPER = (247, 247, 244)
INK = (17, 17, 17)
MUTED = (120, 120, 116)
MARK = (31, 69, 214)  # cobalt from the colour study — used only for the "best" frame
AVENIR = "/System/Library/Fonts/Avenir Next.ttc"


def font(size, index=0):
    try:
        return ImageFont.truetype(AVENIR, size, index=index)
    except OSError:
        return ImageFont.load_default()


def model_name(endpoint):
    return {
        "blackforestlabs/flux-3/klein/text-to-image": "FLUX.3 Klein",
        "fal-ai/flux-2": "FLUX.2",
        "blackforestlabs/flux-3.1/fast/text-to-image": "FLUX 3.1 Fast",
        "blackforestlabs/flux-3.1/text-to-image": "FLUX 3.1",
    }.get(endpoint, endpoint.split("/")[-1])


def main():
    out, title, ids = sys.argv[1], sys.argv[2], sys.argv[3]
    args = sys.argv[4:]
    best = set(args[args.index("--best") + 1].split(",")) if "--best" in args else set()
    cell = int(args[args.index("--cell") + 1]) if "--cell" in args else 560
    assets = {a["id"]: a for a in json.loads((ROOT / "manifest/assets.json").read_text())}
    chosen = list(assets) if ids == "@all" else ids.split(",")

    width, margin, gap, label_h = 2400, 60, 28, 74
    rows, row, row_w = [], [], 0
    for asset_id in chosen:
        a = assets[asset_id]
        img = Image.open(ROOT / a["file"]).convert("RGB")
        w = round(img.width * cell / img.height)
        if row and row_w + gap + w > width - 2 * margin:
            rows.append(row)
            row, row_w = [], 0
        row.append((a, img.resize((w, cell), Image.LANCZOS)))
        row_w += w + (gap if len(row) > 1 else 0)
    if row:
        rows.append(row)

    head = 150
    height = head + len(rows) * (cell + label_h + gap) + margin
    sheet = Image.new("RGB", (width, height), PAPER)
    draw = ImageDraw.Draw(sheet)
    draw.text((margin, 48), title, font=font(46, 2), fill=INK)
    total = sum(assets[i]["cost_usd"] for i in chosen)
    note = f"{len(chosen)} jelölt · listaáron {total:.3f} $"
    if best:
        note += "  ·  kék keret = a legjobbak"
    draw.text((margin, 104), note, font=font(26), fill=MUTED)

    y = head
    for r in rows:
        x = margin
        for a, thumb in r:
            sheet.paste(thumb, (x, y))
            if a["id"] in best:
                draw.rectangle((x - 6, y - 6, x + thumb.width + 5, y + cell + 5), outline=MARK, width=6)
            else:
                draw.rectangle((x, y, x + thumb.width - 1, y + cell - 1), outline=(226, 226, 221), width=1)
            draw.text((x, y + cell + 12), a["id"], font=font(24, 2), fill=MARK if a["id"] in best else INK)
            draw.text((x, y + cell + 42), f"{model_name(a['endpoint'])} · {a['cost_usd']:.3f} $", font=font(20), fill=MUTED)
            x += thumb.width + gap
        y += cell + label_h + gap

    sheet.save(ROOT / out, quality=88)
    print(f"{out}: {sheet.width}×{sheet.height}, {len(chosen)} images")


if __name__ == "__main__":
    main()
