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


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "style":
        style_batch()
    else:
        print(__doc__)
