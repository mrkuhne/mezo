#!/usr/bin/env python3
"""Round 7 (mezo-r36n9.419) — "Atlas — Graphite & Living Forms": the engraved, pigment-touched illustration family.
Writes the batch files fal.mjs runs.

  python3 atlas7-batches.py style            # prompts/kor-7-s.batch.json — style and model test (5 subjects x 3 models)
  python3 atlas7-batches.py family <model>   # prompts/kor-7-f.batch.json — the whole family on the chosen model
  python3 atlas7-batches.py fix <model> id[:seed],id…   # prompts/kor-7-x<n>.batch.json — re-rolls

Owner-approved cap for the round: 3.00 USD of new spend. No product, person or project name goes into a prompt,
and nothing personal is uploaded: the prompts are the only thing sent. The owner's master prompt is used verbatim
as the base of every illustration; the subject, view, scale and composition are appended.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROUND, CAP = "kor-7", 3.00

# The owner's master illustration prompt (brief §4), verbatim.
MASTER = ("Contemporary scientific atlas illustration, extremely refined graphite engraving, intricate fine-line "
          "cross-hatching, clean anatomical or botanical study, crisp intentional linework, subtle mineral paper "
          "texture, restrained deep forest green and ocean blue pigment integrated into the engraved lines, precise "
          "proportions, modern editorial art direction, elegant negative space, isolated subject suitable for a "
          "premium iOS application, no text, no labels, no border, no UI elements, no photorealism, no watercolor "
          "painting, no dramatic lighting, no 3D render, no heavy shadows, no scenery, no decorative background. "
          "Visually consistent with an entire family of modern scientific atlas illustrations.")
# What the cut-out step needs: one subject on a flat, plain ground.
GROUND = ("Composition: {comp}, on a perfectly flat, plain, uniform off-white background that fills the whole frame "
          "edge to edge, with a generous even margin on every side, nothing cropped, no cast shadow, no ground line, "
          "no vignette.")
COMP_OBJECT = "one single isolated subject, centred, drawn large"
# Pigment rules per kind of subject.
PIG = {
    "touch": "Pigment: mostly graphite; a few passages of the engraved hatching are drawn in deep forest green and "
             "ocean blue ink instead of graphite, never as a flat fill.",
    "none": "Strictly monochrome graphite: no colour pigment anywhere in this plate.",
    "flow": "Pigment: the flowing lines shift from graphite into deep forest green and ocean blue ink.",
}
FIGURE = ("a medical anatomy atlas plate of the superficial muscles of an adult {sex} human figure, {extent}, "
          "{view} view, {pose}; the muscle groups are clearly delineated by engraved contour lines and fine hatching; "
          "natural, healthy, average adult {sex} proportions, neither a bodybuilder nor an idealised body; the head is a "
          "simple neutral form with no facial features and no hair; no genital detail (a smooth neutral pelvis as in a "
          "classical ecorche study){female}; clinical, dignified, non-sexualised")
FEMALE = (", the chest drawn as in medical muscle atlases: the pectoral muscle with a simple modest breast contour, "
          "no nipples")
POSE_FULL = ("standing upright in the standard anatomical position, perfectly symmetrical and frontal to the viewer, "
             "arms straight and held slightly away from the sides, feet slightly apart, the whole figure from the top "
             "of the head to the soles of the feet inside the frame")

MODELS = {
    "klein": ("blackforestlabs/flux-3/klein/text-to-image", 0.009, "pricing API 2026-12-12: $0.009 per megapixel; size kept under 1.0 MP"),
    "f31fast": ("blackforestlabs/flux-3.1/fast/text-to-image", 0.015, "pricing API 2026-12-12: $0.015 per image (1K)"),
    "f31": ("blackforestlabs/flux-3.1/text-to-image", 0.03, "pricing API 2026-12-12: $0.03 per image (1K)"),
}
SIZES = {"sq": ((992, 992), "1:1"), "land": ((1152, 864), "4:3"), "port": ((864, 1152), "3:4"), "tall": ((704, 1408), "1:2")}


def figure(sex, extent, view, pose=POSE_FULL):
    return FIGURE.format(sex=sex, extent=extent, view=view, pose=pose, female=FEMALE if sex == "female" else "")


def job(jid, subject, model, seed, family, purpose, screens, shape="sq", pig="touch", comp=COMP_OBJECT):
    endpoint, price, source = MODELS[model]
    prompt = f"{MASTER} Subject: {subject}. {PIG[pig]} {GROUND.format(comp=comp)}"
    size, aspect = SIZES[shape]
    if model == "klein":
        inp = {"prompt": prompt, "image_size": {"width": size[0], "height": size[1]}, "num_images": 1, "seed": seed,
               "enable_prompt_expansion": False, "output_format": "jpeg"}
    else:
        inp = {"prompt": prompt, "resolution": "1k", "aspect_ratio": aspect, "seed": seed, "output_format": "jpeg"}
    return {"id": jid, "kind": "image", "family": family, "concepts": ["ATLAS-GRAPHITE"], "screens": screens,
            "purpose": purpose, "endpoint": endpoint, "unit_price_usd": price, "price_usd": price,
            "price_source": source, "input": inp, "out": f"raw-generations/{ROUND}/{jid}.jpg"}


def write(name, jobs):
    out = ROOT / "prompts" / f"{ROUND}-{name}.batch.json"
    out.write_text(json.dumps({"round": ROUND, "round_cap_usd": CAP, "jobs": jobs}, indent=2, ensure_ascii=False) + "\n")
    print(out.name, len(jobs), "jobs", f"${sum(j['price_usd'] for j in jobs):.3f}")


def style_batch():
    subjects = [
        ("dumbbell", "a single classic steel dumbbell with round weight plates and a knurled grip, seen in three-quarter view", "sq", "touch", COMP_OBJECT),
        ("ginkgo", "a botanical study of a single ginkgo leaf with its stem, every vein drawn", "sq", "touch", COMP_OBJECT),
        ("heart", "an anatomical study of the human heart with its great vessels", "sq", "touch", COMP_OBJECT),
        ("body-m-front", figure("male", "full body", "anterior (front)"), "tall", "none", "one single figure, centred"),
        ("body-f-front", figure("female", "full body", "anterior (front)"), "tall", "none", "one single figure, centred"),
    ]
    jobs = []
    for m in ("klein", "f31fast", "f31"):
        for k, (sid, subj, shape, pig, comp) in enumerate(subjects):
            jobs.append(job(f"a7s-{sid}-{m}", subj, m, 7100 + k, "STYLE-TEST", "style and model test", ["Ma", "Edzés"], shape, pig, comp))
    write("s", jobs)


HEAD = ("the complete head is included at the top of the figure: a smooth, bald, neutral head like an artist's "
        "mannequin, the face left blank")
COMP_FIG = "one single figure, centred, complete, nothing cut off by the frame"
COMP_PART = "one single anatomical study, centred, its cut edges fading out softly into the paper"
COMP_FLOW = ("the abstract form occupies the right two thirds of the frame and thins out to nothing toward the left "
             "side and toward every edge")

# id -> (subject, shape, pigment, composition, family, screens)
OBJECTS = {
    # Atlas — general
    "nautilus": ("a scientific study of a nautilus shell cut in half, the logarithmic spiral of chambers drawn precisely", "sq", "touch"),
    "bust": ("a classical marble portrait bust of a bearded ancient Greek titan with curly hair and a simple band around the head, museum sculpture study, three-quarter view, the shoulders ending in a plain rounded base", "sq", "none"),
    "ginkgo-sprig": ("a botanical study of a ginkgo twig carrying three fan-shaped leaves on long stalks, the fine parallel veins of every leaf drawn precisely", "sq", "touch"),
    "armillary": ("an antique armillary sphere on a small stand, its rings drawn as fine precise ellipses", "sq", "touch"),
    "sunrise": ("an engraved emblem of the rising sun: a half sun disc above a single fine horizon line, with long thin straight rays", "sq", "touch"),
    "sun": ("an engraved emblem of the midday sun: a full round sun disc with alternating long and short fine straight rays", "sq", "touch"),
    "sun-cloud": ("an engraved emblem of the afternoon sun half hidden behind one small cumulus cloud, with fine rays", "sq", "touch"),
    "moon": ("an astronomical study of the full moon with its maria and craters finely engraved", "sq", "touch"),
    # food and journal
    "bowl": ("a ceramic bowl filled with a simple grain and vegetable meal, seen from a three-quarter view above", "sq", "touch"),
    "glass": ("a plain drinking glass filled with still water, seen from the side", "sq", "touch"),
    "cup": ("a porcelain coffee cup on its saucer, seen from a three-quarter view", "sq", "touch"),
    "capsules": ("three medicine capsules and two round tablets lying together", "sq", "touch"),
    "wine": ("a stemmed wine glass one third full, seen from the side", "sq", "touch"),
    "pomegranate": ("a botanical study of a pomegranate cut open, the seeds visible", "sq", "touch"),
    # training and sport
    "kettlebell": ("a single cast-iron kettlebell, seen in three-quarter view", "sq", "touch"),
    "shoe": ("a single plain unbranded running shoe seen exactly from the side, a simple mesh upper with laces, no logo, no emblem, no side stripes, no brand marks of any kind", "sq", "touch"),
    "volleyball": ("a single volleyball with its curved panels", "sq", "touch"),
    "basketball": ("a single basketball with its seams", "sq", "touch"),
    "football": ("a single classic association football (soccer ball) with pentagon and hexagon panels", "sq", "touch"),
    "tennis": ("a tennis racket with one tennis ball beside it", "sq", "touch"),
    "bicycle": ("a road racing bicycle seen exactly from the side", "land", "touch"),
    "goggles": ("a pair of swimming goggles with their strap", "sq", "touch"),
    "boot": ("a single leather hiking boot, seen from the side", "sq", "touch"),
    "rings": ("a pair of wooden gymnastic rings hanging on two straps", "sq", "touch"),
    "feather": ("an ornithological study of a single bird feather", "sq", "touch"),
    "stopwatch": ("a mechanical stopwatch with a crown and a clean dial without any numerals or lettering", "sq", "touch"),
    # health and experts
    "brain": ("an anatomical study of the human brain, lateral view", "sq", "touch"),
    "lungs": ("an anatomical study of the human lungs with the trachea and bronchial tree", "sq", "touch"),
    "muscle": ("an anatomical study of a single skeletal muscle with its tendons, the fibres drawn as fine parallel lines", "sq", "touch"),
    "knee": ("an anatomical study of the human knee joint with its bones and ligaments, anterior view", "sq", "touch"),
    "stomach": ("an anatomical study of the human stomach", "sq", "touch"),
    "fern": ("a botanical study of a young fern frond unfurling (a fiddlehead)", "sq", "touch"),
    "scale": ("an antique laboratory balance scale with two pans", "sq", "touch"),
    "thermometer": ("a glass laboratory thermometer without numerals, lying diagonally", "sq", "touch"),
    "whistle": ("a metal referee whistle with its ring", "sq", "touch"),
    "stethoscope": ("a stethoscope, loosely coiled", "sq", "touch"),
    "handaxe": ("an archaeological study of a prehistoric flint hand axe", "sq", "touch"),
}
FLOWS = {
    "flow-morning": "an abstract organic form: a rising band of fine parallel contour lines like a topographic relief, sweeping upward from the lower left to the upper right, light and open, breaking apart on its lower left side into a drifting cloud of fine stippled graphite particles",
    "flow-day": "an abstract organic form: a broad flowing wave of fine parallel contour lines like wind-shaped dunes seen from above, sweeping diagonally across, breaking apart on its left side into a drifting cloud of fine stippled graphite particles",
    "flow-evening": "an abstract organic form: a settling, descending fold of dense fine parallel contour lines like layered strata, curving downward to the right, breaking apart on its upper left side into a drifting cloud of fine stippled graphite particles",
}
# id stem -> (extent, view, pose, shape, pigment, composition); every one is generated for male and female
ANATOMY = {
    "full-front": ("full body", "anterior (front)", POSE_FULL + "; " + HEAD, "tall", "none", COMP_FIG),
    "full-back": ("full body", "posterior (back)", POSE_FULL.replace("frontal to the viewer", "seen exactly from behind") + "; " + HEAD, "tall", "none", COMP_FIG),
    "upper-front": ("upper body from the top of the head to the hips", "anterior (front)", "upright, symmetrical, arms relaxed slightly away from the sides; " + HEAD, "port", "none", COMP_PART),
    "upper-back": ("upper body from the top of the head to the hips", "posterior (back)", "upright, symmetrical, seen exactly from behind, arms relaxed slightly away from the sides; " + HEAD, "port", "none", COMP_PART),
    "shoulder-back": ("shoulders and upper back only, from the base of the skull to the waist", "posterior (back)", "upright, symmetrical, the arms ending just below the elbows", "sq", "touch", COMP_PART),
    "chest-torso": ("chest and abdomen only, from the collarbones to the hips", "anterior (front)", "upright, symmetrical, the arms ending at the upper arm", "sq", "touch", COMP_PART),
    "arm": ("a single isolated arm only, a detached study from the shoulder joint down to the fingertips, with no torso, no neck, no head and no other part of the body", "lateral (side)", "the arm hanging straight down and relaxed, the deltoid, biceps, triceps and forearm muscles visible", "port", "touch", "one single isolated arm, centred, drawn large, vertical"),
    "lower": ("lower body from the waist to the soles of the feet", "anterior (front)", "standing upright, symmetrical, feet slightly apart", "port", "touch", COMP_PART),
    "thigh-glute": ("hips, gluteal muscles and thighs only, from the waist to just below the knees", "posterior (back)", "standing upright, symmetrical, seen exactly from behind", "sq", "touch", COMP_PART),
    "composition": ("full body", "lateral (side, in profile)", "standing upright in profile facing left, arms hanging at the sides, the whole figure from the top of the head to the soles of the feet inside the frame; " + HEAD, "tall", "none", COMP_FIG),
    "monitor": ("neck, shoulders and torso, from the chin to the waist", "three-quarter anterior", "upright and calm, the arms ending at the upper arm, a few long flowing contour lines passing behind the torso", "port", "flow", COMP_PART),
}


def family_batch(model):
    jobs, seed = [], 7200
    for sid, (subj, shape, pig) in OBJECTS.items():
        seed += 1
        jobs.append(job(f"a7-{sid}", subj, model, seed, "OBJECT", "illustration", ["Ma", "Napló", "Edzés", "Test"], shape, pig))
    for sid, subj in FLOWS.items():
        seed += 1
        jobs.append(job(f"a7-{sid}", subj, model, seed, "FLOW", "daily message artwork", ["Ma"], "port", "flow", COMP_FLOW))
    for stem, (extent, view, pose, shape, pig, comp) in ANATOMY.items():
        seed += 1
        for sex, tag in (("male", "m"), ("female", "f")):
            jobs.append(job(f"a7-anat-{stem}-{tag}", figure(sex, extent, view, pose), model, seed, "ANATOMY",
                            f"anatomy pair, {sex}", ["Edzés", "Test", "Ma"], shape, pig, comp))
    # a second take of the four figures that carry the muscle-load overlays, to choose the more symmetrical one
    for stem in ("full-front", "full-back"):
        extent, view, pose, shape, pig, comp = ANATOMY[stem]
        for sex, tag in (("male", "m"), ("female", "f")):
            jobs.append(job(f"a7-anat-{stem}-{tag}-2", figure(sex, extent, view, pose), model, 7391, "ANATOMY",
                            f"anatomy pair, {sex}, second take", ["Edzés"], shape, pig, comp))
    write("f", jobs)


def fix_batch(model, spec, n):
    table = {f"a7-{k}": (v[0], v[1], v[2], COMP_OBJECT) for k, v in OBJECTS.items()}
    table.update({f"a7-{k}": (v, "port", "flow", COMP_FLOW) for k, v in FLOWS.items()})
    for stem, (extent, view, pose, shape, pig, comp) in ANATOMY.items():
        for sex, tag in (("male", "m"), ("female", "f")):
            table[f"a7-anat-{stem}-{tag}"] = (figure(sex, extent, view, pose), shape, pig, comp)
    jobs = []
    for item in spec.split(","):
        jid, _, seed = item.partition(":")
        subj, shape, pig, comp = table[jid]
        s = int(seed or 7500 + n)
        jobs.append(job(f"{jid}-x{n}", subj, model, s, "FIX", "re-roll", ["Ma", "Napló", "Edzés", "Test"], shape, pig, comp))
    write(f"x{n}", jobs)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "style":
        style_batch()
    elif cmd == "family":
        family_batch(sys.argv[2])
    elif cmd == "fix":
        fix_batch(sys.argv[2], sys.argv[3], int(sys.argv[4]) if len(sys.argv) > 4 else 1)
    else:
        print(__doc__)
