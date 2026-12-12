#!/usr/bin/env python3
"""Lays the simulator screenshots of build/shots out as comparison sheets for the results document.

  python3 tools/lab-sheets.py            # writes ../kepek-lab/*.jpg
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

LAB = Path(__file__).resolve().parent.parent
SHOTS = LAB / "build" / "shots"
OUT = LAB.parent / "kepek-lab"
AVENIR = "/System/Library/Fonts/Avenir Next.ttc"
NAMES = {"A": "Carbon Ledger", "B": "Graphite Atelier", "C": "Kinetic Line", "D": "Bioform Atlas", "E": "Daily Print"}
TABS = {"ma": "Ma", "naplo": "Napló", "edzes": "Edzés", "test": "Test"}
GROUND, INK, MUTED = (236, 235, 230), (20, 20, 20), (110, 110, 106)
W, GAP, PAD, HEAD = 400, 16, 28, 92


def font(size, index=0):
    try:
        return ImageFont.truetype(AVENIR, size, index=index)
    except OSError:
        return ImageFont.load_default()


def cell(name):
    path = SHOTS / f"{name}.jpg"
    if not path.exists():
        return None
    im = Image.open(path).convert("RGB")
    return im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)


def sheet(out, title, columns, rows):
    """columns: [(label, sub)], rows: [[shot name per column]]"""
    cells = [[cell(n) for n in row] for row in rows]
    h = max((c.height for row in cells for c in row if c), default=870)
    width = PAD * 2 + len(columns) * W + (len(columns) - 1) * GAP
    height = PAD + HEAD + len(rows) * (h + GAP) + PAD
    im = Image.new("RGB", (width, height), GROUND)
    d = ImageDraw.Draw(im)
    d.text((PAD, PAD - 6), title, font=font(30, 2), fill=INK)
    for i, (label, sub) in enumerate(columns):
        x = PAD + i * (W + GAP)
        d.text((x, PAD + 40), label, font=font(21, 2), fill=INK)
        d.text((x, PAD + 66), sub, font=font(15), fill=MUTED)
    for r, row in enumerate(cells):
        for i, c in enumerate(row):
            if c:
                im.paste(c, (PAD + i * (W + GAP), PAD + HEAD + r * (h + GAP)))
    OUT.mkdir(exist_ok=True)
    im.save(OUT / out, quality=84)
    print(out, im.size)


def main():
    concepts = [(f"{c} · {NAMES[c]}", "") for c in "ABCDE"]
    for tab, name in TABS.items():
        sheet(f"lab-{tab}.jpg", f"{name} — az öt irány, világos változat (felülről lefelé görgetve)", concepts,
              [[f"{c}-{tab}-light-{y}" for c in "ABCDE"] for y in (0, 800, 1600)])
        sheet(f"lab-{tab}-teteje.jpg", f"{name} — az öt irány első képernyője", concepts,
              [[f"{c}-{tab}-light-0" for c in "ABCDE"], [f"{c}-{tab}-dark-0" for c in "ABCDE"]])
    sheet("lab-allapotok.jpg", "Állapotok — üres nap, betöltés, hálózat nélkül", concepts,
          [[f"{c}-state-empty" for c in "ABCDE"], [f"{c}-state-loading" for c in "ABCDE"], [f"{c}-state-offline" for c in "ABCDE"]])
    sheet("lab-mukodes.jpg", "Működés — rögzítés, beszélgetés Booppal, bejelentkezés", concepts,
          [[f"{c}-sheet-capture" for c in "ABCDE"], [f"{c}-sheet-boop" for c in "ABCDE"], [f"{c}-sheet-checkin" for c in "ABCDE"]])
    sheet("lab-edzes-folyamat.jpg", "Edzés indítása és lezárása, korábbi nap a Naplóban", concepts,
          [[f"{c}-workout-briefing" for c in "ABCDE"], [f"{c}-workout-completion" for c in "ABCDE"], [f"{c}-naplo-day3" for c in "ABCDE"]])
    for c in "ABCDE":
        sheet(f"lab-{c.lower()}-negy-kepernyo.jpg", f"{c} · {NAMES[c]} — a négy képernyő világosban és sötétben",
              [(TABS[t], "") for t in TABS], [[f"{c}-{t}-light-0" for t in TABS], [f"{c}-{t}-light-800" for t in TABS], [f"{c}-{t}-dark-0" for t in TABS]])


if __name__ == "__main__":
    main()
