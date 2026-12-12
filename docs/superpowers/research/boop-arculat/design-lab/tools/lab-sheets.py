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
MAGYAR = {"A": "Szén-főkönyv", "B": "Grafitműhely", "C": "Mozgásvonal", "D": "Élő térkép", "E": "Napi lenyomat"}
TABS = {"ma": "Ma", "naplo": "Napló", "edzes": "Edzés", "test": "Test"}
GROUND, INK, MUTED = (236, 235, 230), (20, 20, 20), (110, 110, 106)
W, GAP, PAD, HEAD = 400, 16, 28, 92


def font(size, index=0):
    try:
        return ImageFont.truetype(AVENIR, size, index=index)
    except OSError:
        return ImageFont.load_default()


def cell(name):
    """A shot by name; "folder:name" reads from build/<folder> instead of build/shots."""
    folder, _, base = name.rpartition(":")
    path = (LAB / "build" / folder if folder else SHOTS) / f"{base}.jpg"
    if not path.exists():
        return None
    im = Image.open(path).convert("RGB")
    return im.resize((W, round(im.height * W / im.width)), Image.LANCZOS)


def sheet(out, title, columns, rows, row_labels=None):
    """columns: [(label, sub)], rows: [[shot name per column]], row_labels: a caption above each row"""
    cells = [[cell(n) for n in row] for row in rows]
    h = max((c.height for row in cells for c in row if c), default=870)
    width = PAD * 2 + len(columns) * W + (len(columns) - 1) * GAP
    cap = 34 if row_labels else 0
    height = PAD + HEAD + len(rows) * (h + GAP + cap) + PAD
    im = Image.new("RGB", (width, height), GROUND)
    d = ImageDraw.Draw(im)
    d.text((PAD, PAD - 6), title, font=font(30, 2), fill=INK)
    for i, (label, sub) in enumerate(columns):
        x = PAD + i * (W + GAP)
        d.text((x, PAD + 40), label, font=font(21, 2), fill=INK)
        d.text((x, PAD + 66), sub, font=font(15), fill=MUTED)
    for r, row in enumerate(cells):
        top = PAD + HEAD + r * (h + GAP + cap)
        if row_labels:
            d.text((PAD, top + 4), row_labels[r], font=font(19, 2), fill=INK)
        for i, c in enumerate(row):
            if c:
                im.paste(c, (PAD + i * (W + GAP), top + cap))
    OUT.mkdir(exist_ok=True)
    im.save(OUT / out, quality=84)
    print(out, im.size)


def main():
    concepts = [(f"{c} · {MAGYAR[c]}", NAMES[c]) for c in "ABCDE"]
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
    sheet("lab-kis-telefon.jpg", "A legkisebb iPhone-on — Ma, Napló, Edzés, Test", concepts,
          [[f"shots-small:{c}-{t}" for c in "ABCDE"] for t in TABS], row_labels=list(TABS.values()))
    sheet("lab-legnagyobb-betu.jpg", "Legnagyobb betűméret a legkisebb iPhone-on", concepts,
          [[f"shots-ax-r1:{c}-ma" for c in "ABCDE"], [f"shots-ax:{c}-ma" for c in "ABCDE"], [f"shots-ax:{c}-edzes" for c in "ABCDE"]],
          row_labels=["Javítás előtt — Ma", "Javítás után — Ma", "Javítás után — Edzés"])
    sheet("lab-javitasok.jpg", "Első kör: előtte és utána",
          [("Mozgásvonal · Edzés", "előtte"), ("", "utána"), ("Élő térkép · Edzés", "előtte"), ("", "utána"), ("Élő térkép · Napló", "előtte"), ("", "utána")],
          [["shots-r1:C-edzes-light-0", "C-edzes-light-0", "shots-r1:D-edzes-light-0", "D-edzes-light-0", "shots-r1:D-naplo-light-800", "D-naplo-light-800"]])
    for c in "ABCDE":
        sheet(f"lab-{c.lower()}-negy-kepernyo.jpg", f"{c} · {MAGYAR[c]} ({NAMES[c]}) — a négy képernyő világosban és sötétben",
              [(TABS[t], "") for t in TABS], [[f"{c}-{t}-light-0" for t in TABS], [f"{c}-{t}-light-800" for t in TABS], [f"{c}-{t}-dark-0" for t in TABS]])


if __name__ == "__main__":
    main()
