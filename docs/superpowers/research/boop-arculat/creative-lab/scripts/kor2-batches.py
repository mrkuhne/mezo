#!/usr/bin/env python3
"""Round 2 (mezo-r36n9.415) — the engraved illustration family. Writes the batch files fal.mjs runs.

  python3 kor2-batches.py style     # prompts/kor-2-s.batch.json — cheap style and model test
  python3 kor2-batches.py family    # prompts/kor-2-f.batch.json — the selected style across the subjects
  python3 kor2-batches.py fix       # prompts/kor-2-x.batch.json — re-rolls for subjects that missed

Owner-approved cap for the round: 1.50 USD. No product, person or project name goes into a prompt, and nothing
personal is uploaded: the prompts are the only thing sent.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROUND, CAP = "kor-2", 1.50

PAPER = ("on smooth off-white archival cotton paper, viewed straight from above. The paper is one flat, even, "
         "uniform off-white tone that fills the entire frame from edge to edge: no vignette, no shadow gradient, "
         "no paper edge, no creases, and no cast shadow under the subject.")
NEG = ("No text, no letters, no numbers, no labels, no logo, no people, no faces, no hands, no frame, no border, "
       "no drop shadow, no colour, no glow, no 3D render, no photograph.")
NEG_BLACK = NEG.replace("no colour, ", "no colour other than white on black, ")

STYLES = {
    # graphite pencil engraving: the drawing dissolves into dust on one side
    "eng": ("Museum-quality graphite pencil drawing in the manner of a nineteenth-century scientific engraving plate, "
            + PAPER + " Subject: {s}. Rendered with dense fine parallel hatching, cross-hatching and stippling, crisp "
            "precise contour lines, soft silvery graphite mid-tones and a few near-black accents; patient, exquisite "
            "draughtsmanship. Composition: the subject is drawn large in the right two thirds of the sheet{view}; on "
            "its left side the drawing gradually breaks apart into drifting graphite dust, fine particles and a few "
            "loose hairline strokes, and the left third of the sheet stays empty paper. Strictly monochrome graphite. "
            + NEG),
    # fine-line scientific illustration: only contour lines, no fills
    "line": ("Fine-art scientific illustration in hairline black ink " + PAPER + " Subject: {s}, constructed "
             "entirely from thin, evenly spaced contour lines that wrap around its form like the isolines of a "
             "topographic map, with no solid fills and no shading other than line density. Composition: the subject "
             "is drawn large in the right two thirds of the sheet{view}; a loose field of similar flowing contour "
             "lines continues behind it and thins out to empty paper on the left, with a trace of fine graphite dust "
             "where the lines crowd. Strictly monochrome. " + NEG),
    # hybrid: graphite rendering, contour lines sweeping through, particle spray
    "hyb": ("Fine-art mixed-technique drawing " + PAPER + " Subject: {s}, rendered in soft graphite pencil with fine "
            "hatching and stippling and precise contour lines. Long flowing hairline topographic contour lines sweep "
            "behind and past the subject across the sheet like wind over terrain, and a spray of graphite dust and "
            "fine particles trails away from it to the left. Composition: the subject is drawn large in the right "
            "two thirds of the sheet{view}; the left third stays almost empty paper. Strictly monochrome graphite. "
            + NEG),
    # white chalk on black paper: the same family for deep surfaces, with real light logic
    "chalk": ("Museum-quality drawing in white chalk and white pencil on deep matte black paper, viewed straight from "
              "above. The paper is one flat, even, pure black that fills the entire frame from edge to edge: no "
              "vignette, no paper edge, no grey haze. Subject: {s}. Rendered with dense fine parallel hatching, "
              "cross-hatching and stippling in white, crisp precise contour lines, the lit surfaces bright and the "
              "shadows left as bare black paper. Composition: the subject is drawn large in the right two thirds of "
              "the sheet{view}; on its left side the drawing gradually breaks apart into drifting white chalk dust "
              "and fine particles, and the left third of the sheet stays empty black. Strictly white on black. "
              + NEG_BLACK),
    # a diluted ink wash, used as a tint mask for the blue and green pigment
    "wash": ("Fine-art abstract watercolour study in diluted black ink " + PAPER + " {s} Real wet-on-wet "
             "watercolour: granulating pigment, soft blooms, feathered wet edges, a few darker pooled rims, and a "
             "light scatter of fine graphite particles along one edge. Strictly monochrome grey wash; large areas of "
             "empty paper. " + NEG + " No objects, no landscape."),
}

SUBJECTS = {
    "dumbbell": ("a single classic steel dumbbell with round weight plates and a knurled grip, lying at a slight "
                 "diagonal", ", seen in a three-quarter view"),
    "moon": ("the full moon as a sphere, with finely observed maria, craters and rays", ""),
}

KLEIN = ("blackforestlabs/flux-3/klein/text-to-image", 0.009, "model page: $0.009 per image at 1K")
F31F = ("blackforestlabs/flux-3.1/fast/text-to-image", 0.015, "model page: $0.015 per image at 1K, any aspect ratio")
F31 = ("blackforestlabs/flux-3.1/text-to-image", 0.03, "pricing API: $0.03 per image (1K)")


def job(jid, style, subject, view, model, seed, family, purpose, screens, size=(1152, 864), aspect="4:3"):
    endpoint, price, source = model
    prompt = STYLES[style].format(s=subject, view=view)
    if "klein" in endpoint:
        inp = {"prompt": prompt, "image_size": {"width": size[0], "height": size[1]}, "num_images": 1, "seed": seed,
               "enable_prompt_expansion": False, "output_format": "jpeg"}
    else:
        inp = {"prompt": prompt, "resolution": "1k", "aspect_ratio": aspect, "seed": seed, "output_format": "jpeg"}
    return {"id": jid, "kind": "image", "family": family, "concepts": ["LIVING-ATLAS"], "screens": screens,
            "purpose": purpose, "endpoint": endpoint, "unit_price_usd": price, "price_usd": price,
            "price_source": source, "input": inp, "out": f"raw-generations/{ROUND}/{jid}.jpg"}


def style_batch():
    jobs = []
    for sk, (subject, view) in SUBJECTS.items():
        for st in ("eng", "line", "hyb"):
            jobs.append(job(f"k2s-{sk}-{st}", st, subject, view, KLEIN, 3100 + len(jobs), "STYLE-TEST",
                            "style test", ["Ma"]))
        jobs.append(job(f"k2s-{sk}-eng-f31fast", "eng", subject, view, F31F, 3200 + len(jobs), "STYLE-TEST",
                        "model test", ["Ma"]))
    jobs.append(job("k2s-dumbbell-chalk", "chalk", *SUBJECTS["dumbbell"], KLEIN, 3301, "STYLE-TEST",
                    "deep-surface variant test", ["Ma"]))
    jobs.append(job("k2s-moon-chalk", "chalk", *SUBJECTS["moon"], KLEIN, 3302, "STYLE-TEST",
                    "deep-surface variant test", ["Ma"]))
    jobs.append(job("k2s-wash-sweep", "wash",
                    "One broad, flowing S-shaped sweep of wash crossing the sheet from the lower left to the upper "
                    "right, densest in the lower right, dissolving into clean paper.", "", KLEIN, 3311, "STYLE-TEST",
                    "pigment mask test", ["Ma"]))
    jobs.append(job("k2s-wash-ring", "wash",
                    "One loose circular brush sweep, an open ring of wash in the right half of the sheet with a "
                    "trailing tail to the left.", "", KLEIN, 3312, "STYLE-TEST", "pigment mask test", ["Ma"]))
    return {"round": ROUND, "round_cap_usd": CAP, "jobs": jobs}


# The selected family (style test, 2026-12-12): "hyb" on paper for light surfaces, "chalkh" on black for deep ones,
# both on FLUX.3 Klein. Each row: id, style, subject, view, seed, family, purpose, screens.
STYLES["chalkh"] = STYLES["chalk"].replace(
    "Composition:", "Long flowing hairline contour lines in white sweep behind and past the subject across the "
    "sheet like wind over terrain. Composition:")
NO_PEOPLE = "no people, no faces, no hands, "
FAMILY = [
    ("k2-dumbbell-large", "hyb", "a single heavy steel dumbbell with thick round weight plates and a knurled grip, "
     "lying at a slight diagonal, drawn very large so that its right plate is cut off by the right edge of the sheet",
     ", seen in a three-quarter view", 4101, "TRAINING", "training, gym day", ["Ma", "Edzés"]),
    ("k2-volleyball-1", "hyb", "a single volleyball in flight, its curved leather panels and seams finely observed",
     "", 4102, "SPORT", "sport, volleyball", ["Ma", "Edzés"]),
    ("k2-volleyball-2", "hyb", "a single volleyball in flight, its curved leather panels and seams finely observed, "
     "with a few arcing motion lines behind it", "", 4103, "SPORT", "sport, volleyball", ["Ma", "Edzés"]),
    ("k2-bowl-1", "hyb", "a shallow ceramic bowl filled with cooked grains, leafy greens, sliced vegetables and a "
     "halved boiled egg", ", seen in a three-quarter view from above", 4104, "NUTRITION", "food", ["Ma", "Kaja"]),
    ("k2-bowl-2", "hyb", "a shallow ceramic bowl of oat porridge topped with berries, sliced fruit and seeds, a "
     "spoon resting beside it", ", seen in a three-quarter view from above", 4105, "NUTRITION", "food",
     ["Ma", "Kaja"]),
    ("k2-back-1", "hyb", "an anatomical écorché study of the muscles of the human back, shoulders and neck seen "
     "from behind, cropped below the shoulder blades and at the base of the skull, in the manner of a classical "
     "anatomy atlas plate", "", 4106, "BODY", "body, health", ["Ma", "Test"]),
    ("k2-back-2", "hyb", "an anatomical écorché study of the muscles of the human back and shoulders seen from "
     "behind, from the neck to the waist, in the manner of a classical anatomy atlas plate", "", 4107, "BODY",
     "body, health", ["Ma", "Test"]),
    ("k2-heart", "hyb", "an anatomical human heart with its vessels, in the manner of a classical anatomy atlas "
     "plate", "", 4108, "BODY", "health, recovery", ["Ma", "Test"]),
    ("k2-fern", "hyb", "a young fern frond slowly unfurling from a tight spiral, in the manner of a botanical atlas "
     "plate", "", 4109, "RECOVERY", "recovery, regeneration", ["Ma", "Test"]),
    ("k2-sunrise", "hyb", "the sun rising behind three layered mountain ridges that recede into mist, fine "
     "radiating lines around the sun disc", "", 4110, "MORNING", "morning", ["Ma", "Napló"]),
    ("k2-stones", "hyb", "a line of seven smooth stepping stones crossing still water, each with fine concentric "
     "ripples around it", ", seen in a low three-quarter view", 4111, "HABITS", "habits, daily chain",
     ["Ma", "Szokások"]),
    ("k2-compass", "hyb", "a vintage brass pocket compass with an open lid, its needle and engraved degree ring "
     "finely observed, the dial without any letters", ", seen in a three-quarter view", 4112, "ROUTINE",
     "routine, direction", ["Ma", "Rutin"]),
    ("k2-spyglass", "hyb", "a small vintage brass spyglass telescope with three extended draw tubes",
     ", lying at a slight diagonal, seen in a three-quarter view", 4113, "WEEKLY", "weekly discoveries",
     ["Ma", "A heted"]),
    ("k2-loupe", "hyb", "a vintage brass magnifying glass with a turned wooden handle, lying on a sheet covered "
     "with faint hairline topographic contour lines that appear enlarged under the lens",
     ", seen in a three-quarter view", 4114, "WEEKLY", "weekly discoveries", ["Ma", "A heted"]),
    ("k2-terrain-1", "line", "an imaginary mountain terrain shown as a topographic contour map: nested irregular "
     "isolines around two peaks and the saddle between them", "", 4115, "CONTOUR", "abstract contour composition",
     ["Ma", "all"]),
    ("k2-terrain-2", "line", "an imaginary river delta and coastline shown as a topographic and bathymetric contour "
     "map, nested irregular isolines", "", 4116, "CONTOUR", "abstract contour composition", ["Ma", "all"]),
    ("k2-sunrise-chalk-1", "chalkh", "the sun rising behind four layered mountain ridges that recede into mist, "
     "fine radiating lines around the sun disc; the ridges fill the lower half of the sheet and the sun stands in "
     "the upper right", "", 4117, "MORNING", "morning hero, deep surface", ["Ma"]),
    ("k2-sunrise-chalk-2", "chalkh", "a wide panorama of layered mountain ridges at dawn, drawn with fine parallel "
     "hatching that follows the slopes, and the full disc of the rising sun above the farthest ridge in the upper "
     "right", "", 4118, "MORNING", "morning hero, deep surface", ["Ma"]),
    ("k2-evening-chalk", "chalkh", "a thin crescent moon and a few small stars above three layered mountain ridges "
     "that recede into mist", "", 4119, "EVENING", "evening, deep surface", ["Ma", "Napló"]),
    ("k2-wash-ridge", "wash", "One soft wash in the shape of two overlapping distant mountain ridges along the lower "
     "third of the sheet, the nearer one darker, both fading upward into clean paper.", "", 4120, "PIGMENT",
     "pigment mask", ["Ma", "all"]),
    ("k2-wash-bloom", "wash", "One soft, cloud-like bloom of wash in the right half of the sheet, darkest at its "
     "centre, with feathered edges spreading outward.", "", 4121, "PIGMENT", "pigment mask", ["Ma", "all"]),
    ("k2-wash-bands", "wash", "Three long, soft horizontal bands of wash like layers of mist, drifting slightly "
     "upward to the right, each fading at both ends.", "", 4122, "PIGMENT", "pigment mask", ["Ma", "all"]),
]


# Chalk partners: the same subjects for dark mode and the deep cards (a pencil drawing turned light-on-dark reads
# as a photographic negative; a chalk drawing has the light where it belongs).
STYLES["chalkline"] = (
    "Fine-art scientific illustration in hairline white ink on deep matte black paper, viewed straight from above. "
    "The paper is one flat, even, pure black that fills the entire frame from edge to edge: no vignette, no paper "
    "edge, no grey haze. Subject: {s}, constructed entirely from thin, evenly spaced white contour lines, with no "
    "solid fills. Composition: the subject fills the right two thirds of the sheet{view} and thins out to empty "
    "black on the left, with a trace of fine white chalk dust where the lines crowd. Strictly white on black. "
    + NEG_BLACK)
_BY_ID = {r[0]: r for r in FAMILY}
SHOE = ("a single modern running shoe seen from the side, its mesh upper, laces and ridged sole finely observed",
        "")
PARTNERS = [(f"{src}-chalk".replace("-1-chalk", "-chalk").replace("-large-chalk", "-chalk"), "chalkh",
             _BY_ID[src][2], _BY_ID[src][3], 4200 + i, _BY_ID[src][5], _BY_ID[src][6] + ", dark partner",
             _BY_ID[src][7])
            for i, src in enumerate(["k2-volleyball-1", "k2-bowl-1", "k2-back-2", "k2-heart", "k2-fern",
                                     "k2-stones", "k2-compass", "k2-loupe", "k2-spyglass"])]
PARTNERS += [
    ("k2-terrain-chalk", "chalkline", _BY_ID["k2-terrain-1"][2], "", 4220, "CONTOUR",
     "abstract contour composition, dark partner", ["Ma", "all"]),
    ("k2-shoe", "hyb", *SHOE, 4221, "SPORT", "sport, running and outdoor", ["Ma", "Edzés"]),
    ("k2-shoe-chalk", "chalkh", *SHOE, 4222, "SPORT", "sport, running and outdoor, dark partner", ["Ma", "Edzés"]),
]


def family_batch(rows=FAMILY):
    jobs = []
    for jid, st, subject, view, seed, family, purpose, screens in rows:
        j = job(jid, st, subject, view, KLEIN, seed, family, purpose, screens)
        if family == "BODY":   # an anatomy plate is a figure by definition
            j["input"]["prompt"] = j["input"]["prompt"].replace(NO_PEOPLE, "no face, no hands, ")
        jobs.append(j)
    return {"round": ROUND, "round_cap_usd": CAP, "jobs": jobs}


def main():
    which = sys.argv[1] if len(sys.argv) > 1 else "style"
    batch = {"style": style_batch, "family": family_batch, "partners": lambda: family_batch(PARTNERS)}[which]()
    out = ROOT / "prompts" / f"{ROUND}-{which[0]}.batch.json"
    out.write_text(json.dumps(batch, indent=2, ensure_ascii=False) + "\n")
    print(f"{out.name}: {len(batch['jobs'])} jobs, list price {sum(j['price_usd'] for j in batch['jobs']):.3f} USD")


if __name__ == "__main__":
    main()
