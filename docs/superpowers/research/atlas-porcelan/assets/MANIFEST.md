# ATLAS · Porcelán — asset manifest

Generated with the budget-aware runner `scripts/fal.mjs` (ceiling 2 USD, owner 2026-12-13; key read at run time from the
owner's AdForge environment, never written). Background removed locally with macOS Vision (`scripts/lift.swift`, free),
trimmed, longest side 720 px (objects) / 900 px (figures), shipped as 3x PNG in `ios/Boop/Assets.xcassets/Porcelan/`.
Prompts carry no personal data, no product or person name. Artwork is illustration only — never a measured muscle map
or a medical source; the figure is picked only from the profile's sex field (F / M / anything else → neutral).

**Spent:** 1.518 USD of 2.000 (56 images generated, 16 objects + 18 character pictures chosen; booked amounts, see `manifest/ledger.json`).

| Asset (catalog name) | Used on | Source generation | Model · params | Aspect · size | Colour | Version | Cost | Fallback |
|---|---|---|---|---|---|---|---|---|
| `pc-obj-etel` | Étel page hero; Ma Étel door | `pc-obj-etel-v2` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×464 transparent PNG, 456 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `fork.knife` in a glyph seat |
| `pc-obj-water` | Étel water / Napló Víz row | `pc-obj-water` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 640×614 transparent PNG, 500 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `drop.fill` in a glyph seat |
| `pc-obj-naplo` | Napló page hero | `pc-obj-naplo` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×479 transparent PNG, 342 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `book.closed.fill` in a glyph seat |
| `pc-obj-sleep` | Edzés rest-day hero, sleep tiles | `pc-obj-sleep` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 632×628 transparent PNG, 336 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `moon.zzz.fill` in a glyph seat |
| `pc-obj-test` | Súly (weight trend) detail hero | `pc-obj-test` (round s1, seed 4381) | flux-3/klein · 1024×1024, no prompt expansion | 720×454 transparent PNG, 341 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `scalemass.fill` in a glyph seat |
| `pc-obj-edzes` | Edzés page hero | `pc-obj-edzes` (round s0, seed 4380) | flux-3/klein · 1024×1024, no prompt expansion | 554×704 transparent PNG, 463 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `dumbbell.fill` in a glyph seat |
| `pc-body-female` | Test hero, Edzés muscles — profile sex F | `pc-body-female-v2` (round s1, seed 4381) | flux-3/klein · 768×1152, no prompt expansion | 295×900 transparent PNG, 269 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |
| `pc-body-male` | Test hero, Edzés muscles — profile sex M | `pc-body-male-v2` (round s1, seed 4381) | flux-3/klein · 768×1152, no prompt expansion | 299×900 transparent PNG, 289 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |
| `pc-body-neutral` | Test hero, Edzés muscles — sex unknown/other | `pc-body-neutral-v3d` (round s3, seed 4393) | flux-3/klein · 768×1152, no prompt expansion | 285×900 transparent PNG, 241 kB | light + dark (sits on the plinth, no baked background) | v1 | 0.009 | SF Symbol `figure.stand` in a glyph seat |
| `pc-ico-heart` | Health icon — Ma health tile, Test health watch, pulse | `pc-ico-heart-v2` (round s4, seed 4402) | flux-3/klein · 1024², no prompt expansion | 240×223 transparent PNG, 66 kB | light + dark | v1 | 0.009 | SF Symbol `heart.fill` in a glyph seat |
| `pc-ico-flame` | Energy icon — kcal on Étel and Ma | `pc-ico-flame-v1` (round s4, seed 4401) | flux-3/klein · 1024², no prompt expansion | 159×240 transparent PNG, 45 kB | light + dark | v1 | 0.009 | SF Symbol `flame.fill` in a glyph seat |
| `pc-obj-reggel` | Ma — Atlas card, this morning's half and its sheet | `pc-obj-reggel-v2` (round s5) | flux-3/klein · 1024², no prompt expansion | 434×480 transparent PNG, 255 kB | light + dark | v1 | 0.009 | SF Symbol `sun.max.fill` in a glyph seat |
| `pc-obj-tegnap` | Ma — Atlas card, yesterday's half | `pc-obj-tegnap-v1` (round s5) | flux-3/klein · 1024², no prompt expansion | 480×328 transparent PNG, 204 kB | light + dark | v1 | 0.009 | SF Symbol `sunset.fill` in a glyph seat |
| `pc-obj-ropi` | Edzés — the day's volleyball card, A heted sport | `pc-obj-ropi-v2` (round s5) | flux-3/klein · 1024², no prompt expansion | 478×480 transparent PNG, 351 kB | light + dark | v1 | 0.009 | SF Symbol `volleyball.fill` in a glyph seat |
| `pc-obj-futas` | Edzés — the day's run card, Egyedi sport | `pc-obj-futas-v1` (round s5) | flux-3/klein · 1024², no prompt expansion | 480×235 transparent PNG, 156 kB | light + dark | v1 | 0.009 | SF Symbol `figure.run` in a glyph seat |
| `pc-obj-sport` | Edzés — any other sport, Ma movement door | `pc-obj-sport-v2` (round s5) | flux-3/klein · 1024², no prompt expansion | 403×480 transparent PNG, 174 kB | light + dark | v1 | 0.009 | SF Symbol `stopwatch.fill` in a glyph seat |

### The character (round 7): `pc-fig-<scene>-<m|f>`, one man and one woman

Owner's pick 2026-12-17: candidate 2 of three pairs (sandy light-brown hair, slate-blue top, off-white trousers). FLUX.3, 1K,
0.048 USD each; every scene is an edit of the chosen candidate picture, so face and clothes stay the same. Cut with
`lift.swift`, the pale rim removed with `clean.py`, longest side 840 px, shipped as 3x PNG (copies in `cut/s7/`).
The profile's sex field picks the person; no sex → the card keeps its object.

| Scene | Where | Source | Cut |
|---|---|---|---|
| `etel` | Étel calorie card | s6 `pc-fig-jelolt-b-*` | waist, behind the panel |
| `reggel` | Ma, today's half and its sheet | s7 | waist, behind the panel |
| `este` | Ma, yesterday's half and its sheet | s7 | waist, behind the panel |
| `iras` | Napló writing card | s7 f, **s9 `-v3` m** | whole body |
| `suly` | Edzés training card | s7 | card's lower edge |
| `roplabda` | Edzés volleyball card | s7 | card's lower edge |
| `futas` | Edzés run / hike card | s7 | whole body |
| `piheno` | Edzés rest day | s7 m, **s9 `-v3` f** | whole body |
| `test` | Test readings card | s7 | card's lower edge |

## Rejected candidates (kept in `raw/`, not shipped)

- `pc-obj-etel` (s0): photoreal food broke the all-porcelain material → `-v2` sculpts the food in glaze too.
- `pc-body-female`/`pc-body-male` (s0): child-like head-to-body ratio → `-v2` asks for adult proportions, no ears.
- `pc-body-neutral` (s1) and `-v2a`: still read as female; `-v2b` (jointed mannequin) read as a child on the Test page; `-v3c` two-tone like clothing → `-v3d` (tall slender adult, head 1/8 of the height) chosen.

## The shared style prompt (appended to every subject)

```
Soft 3D render, a single object only, made of smooth matte glazed porcelain with a faint satin sheen and soft subsurface glow, rounded friendly simplified forms, calm pastel palette of milky white, mint green, soft teal and warm peach, gentle soft key light from the top left, a soft diffuse contact shadow directly under the object, three-quarter view from slightly above, centered with generous empty margin, isolated on a plain flat uniform very light grey-white background, no other objects, no text, no letters, no numbers, no logo, no pattern, minimalist premium health app illustration, clean silhouette edges, high detail.
```

Each subject line is in `prompts/s0|s1|s2.batch.json`; every generation with its request id, seed, size and cost is in
`manifest/assets.json`, the money in `manifest/ledger.json`.

### Round s4 — icons (owner 2026-12-14: „1 dollár értékben max egy-két ikon … attól 30%-ban kevésbé gyerekes”)
Prompt style shifted from „rounded friendly simplified forms” to „refined and elegant, realistic proportions, restrained
and grown-up rather than cute, not cartoonish, not toy-like”. Two candidates each: `flame-v2` read as a flower bud and
`heart-v1` leaned forward; `flame-v1` and `heart-v2` chosen. Round cost 0.036 USD of the 1 USD allowance.

### Round s5 — the two halves of the Atlas card and the sports (owner 2026-12-17)
Same grown-up style line as s4, two candidates per subject, ten images, 0.090 USD. Raw files are kept as JPG in
`raw/s5/`; the prompts are in `prompts/s5.batch.json`.

### Rounds s6–s9 — the character (owner 2026-12-17)
s6: three candidate pairs (0.288 USD); pairs 1 and 3 are kept in `raw/s6/`, not shipped. s7: eight scenes × two people
(0.768). Two seated pictures (`iras-m`, `piheno-f`) came back as white statues; asking for colour in words (s8, 0.096) did not
help, giving the good sibling picture as image 1 and the person as image 2 (s9, 0.096) did.

### Rounds s10–s22 — the whole app (owner 2026-12-17: every feature, 10 USD in all)
Scene texts live in `prompts/scenes.json`, the shared sentences (person, gaze, anatomy, style) in `scripts/scenes.py`; a job is
`<scene>-<m|f>[<sibling raw][@nano]`. Cut with `scripts/cut.sh` (copies in `cut/r8/`, 840 px, the app's catalog compresses them lossy).
The list of scenes and where they show: `../07-karakterkepek.md`.

| Round | What | Note |
|---|---|---|
| s10, s11 | proof round: `etel` `test` `vall` `roplabda` | the woman takes the man's picture as image 1 (pose) |
| s12 → s16 | approved list, men → women | |
| s13 → s17 | sub-pages, onboarding, the pair `udvozles-p` | |
| s14 → s19 | check-in, men → women | |
| s15 | `mell` `lab` `far` `joga` `uszas` again | grip, depth and equipment |
| s18 | five check-in men again | unclear gesture |
| s20 | `kihagy-m` `szunet-m` with nano | the lift drops furniture; nano returns a transparent picture |
| s21 | `ci-digestion-1`, `ci-hunger-1` again for both (a swollen belly), two women again, the rest of the women | |
| s22 | `piheno-f` with nano | the lift had dropped the cushion |
| s23 | `kiserlet` `joslat` `velemeny`, man and woman: the Szakértők pages (Átépítés 4, `mezo-r36n9.421.30`; owner OK 2026-12-21 „Mehet, így”, cap 0.50 USD with e13) | one try each, all six kept; 0.18 USD |

Raw pictures of s12–s22 are kept as WebP q92. `manifest/assets.json` marks each one `accepted` or `replaced` (with its successor).

### Rounds i1–i9 — the icon set (owner 2026-12-18: „generálsz ikonkészletet is ami passzol a mostani karakterhez?”, then „Mehet a teljes készlet”)
Forty-eight small objects in the characters' own matte clay and colours (dusty denim blue, cream, sand, a little peach), text only, on
`blackforestlabs/flux-3/klein/text-to-image` ($0.009 a picture). Icon texts and the one shared style sentence live in
`prompts/icons.json`; `scripts/icons.py <round> <cap> <key>[#version] …` writes the batch. Cut with `scripts/cut-ico.sh <raw> <key>`
(`FILL=1` for a pale area closed in by the object, e.g. a clock face): the Vision lift drops pale and separate parts on the pale
ground, `scripts/key-union.py` adds them back. Copies in `cut/ico/`, 300 px, catalog name `pc-ico-<key>`.

| Round | What | Note |
|---|---|---|
| i1 | `sun` `etel` `naplo` `edzes` `test` `moon` `drop` `scale` `calendar` `clock` `trophy` `chart` | six kept; „character figurine” in the style put a doll on flat things |
| i2 | `sun` `naplo` `test` `scale` `calendar` `trophy` again | four kept |
| i3, i4 | `naplo`, `scale` again | still a blob in the middle: the style began with „A small … icon object”, read as a second object |
| i5 | `naplo`, `scale` with the style reworded („It is rendered as …”) | both kept |
| i6 | `test` as a bust instead of a whole mannequin | readable at tab-bar size |
| i7 | the other 35 objects (`heart` `flame` `pulse` `bolt` `run` `walk` `kettlebell` `volleyball` `whistle` `mug` `pills` `wine` `leaf` `basket` `jar` `camera` `bell` `gear` `star` `medal` `target` `flag` `sparkle` `horizon` `brain` `thermometer` `tape` `watch` `lock` `chat` `clipboard` `tudas` `bed` `stack` `lungs`) | 31 kept |
| i8 | `heart` (more coral), `brain` (simpler), `tape` (a ruler), `whistle` again | `target` is cut with `FILL=1` |
| i9 | `haze`, the afternoon sun behind a cloud | the four parts of the day are four different icons |
| ch1 | `gallery` (a stack of photo prints), `file` (a sheet with a folded corner) for the chat's „+" sheet and file card (Átépítés 2, `mezo-r36n9.421.15`; owner OK 2026-12-19 „Mehet”, cap 0.10 USD) | both kept, `FILL=1`; 0.018 USD |
| e12 | `protein` (a chicken drumstick), `carbs` (a round loaf), `fat` (a half avocado): the macros' own icons on the Étel meal rows, macro tiles and search rows (Átépítés 12, `mezo-r36n9.421.17`; owner OK 2026-12-19 „Mehet így”, cap 0.15 USD) | two tries each, the second drumstick and avocado and the first loaf kept; shown by name, no system symbol; 0.054 USD |
| e13 | `szakertok` (three busts), `kiserlet` (a flask), `joslat` (a crystal ball), `velemeny` (two speech bubbles): the Szakértők area's doors (Átépítés 4, `mezo-r36n9.421.30`; owner OK 2026-12-21 „Mehet, így”) | two tries each; the second flask and ball, the first busts and bubbles kept; shown by name, no system symbol; 0.072 USD |
| s24i | `fogkefe` (toothbrush), `telefon` (phone), `okol` (raised fist), `tukor` (hand mirror), `ruha` (folded clothes): the habit wizard's choices (Átépítés 29b, `mezo-r36n9.421.27`; owner OK 2026-12-22 „Mehet”, cap 0.20 USD) | two tries each, one kept of each; 0.090 USD |

101 pictures, 62 kept, 0.909 USD (i1–i9: 75 / 48 / 0.675; ch1: 2 / 2 / 0.018; e12: 6 / 3 / 0.054; e13: 8 / 4 / 0.072; s24i: 10 / 5 / 0.090). `flame` and `heart` replace the two glossy icons of round s4 under the same catalog names.
The symbol table in `ios/BoopKit/Sources/BoopDesign/Porcelan/PCIcons.swift` mirrors the `symbols` lists of `prompts/icons.json`.

### Rounds f1–f3, f28, f28b — full-screen show pages (`PCShowPage`)
Whole porcelain worlds edge to edge, portrait 9:16 at 2K on `blackforestlabs/flux-3.1/edit-image`, the candidate-2 man or woman
(`raw/s6/pc-fig-jelolt-b-*`) as the only reference; `scripts/fullscreen.py <round> <cap> 2k <scene>-<m|f>[#v]` writes the batch,
the kept picture is resized to 1320 × 2351 JPEG (`cut/ind/`, catalog `pc-ind-<scene>-<m|f>`). The top tenth and the lower third
stay calm: the bar sits over the top, the title and text over the bottom.

| Round | What | Note |
|---|---|---|
| f1–f3 | `hajnal` `osszerak` `emlek` `beszel`: the Indulás „Mit tud Atlas" pages (row 30, `mezo-r36n9.421.18`; owner 2026-12-19 „Rajzolt, 3 dollár") | eight kept |
| f28 | `rutin` (the Rutin wizard's opening page) and `ismer` („Már ismerlek egy kicsit") (row 28, `mezo-r36n9.421.44`; owner 2026-12-22 „Mehet, képekkel", cap 0.50 USD) | six made, four kept: the first `ismer` pair was a close-up portrait on a plain field, the second (full length on a pebble among porcelain hills) kept; 0.36 USD booked |
| f28b | `konyha` (the Rutin wizard's Étel show page) (row 28b, `mezo-r36n9.421.47`; owner 2026-12-23 „Mehet, képpel", cap 0.30 USD) | five made, two kept: man and woman behind a low porcelain counter on a mint meadow, placing the last leaf on a plate; 0.30 USD booked |

Trap: a style sentence that starts with a noun phrase („A small icon object …”) is drawn as one more object. Say what the subject
is first, then „It is rendered as …”.

## Round p1 — proof round: a porcelain figure and a robot in place of the man and woman (2026-12-31, `mezo-r36n9.611`)

Throwaway, on `spike/atlas-alak-proba` only; nothing of it is in the app on main. Why: a per-user character builder
would mean 91 regenerated pictures per look, so two casts that need no builder were tried in the same four scenes
(`reggel`, `etel`, `iras`, `suly`), with today's picture as the pose reference (image 1) and an identity picture (image 2).

| Cast | Identity picture | Scenes kept | Note |
|---|---|---|---|
| Porcelain figure, man / woman (`porc-a-m`, `porc-a-f`) | today's candidate-2 person, skin and hair as one cream-white bisque porcelain, painted eyes, clothes kept slate blue and off-white | `pc-fig-<scene>-porc-a-<m\|f>` (8 cuts) | the face holds across the four scenes; the man's `reggel` was redone once (the top came out cream) |
| Robot, small companion (`robot-c`) | rounded cream porcelain shell, slate-blue arms, dark visor with two glowing eyes, the woven ring on the chest | `pc-fig-<scene>-robot-c` (4 cuts) | `iras` redone once (it wore the reference's trousers); the visor of `etel` and `iras` carries a small reflection |
| Robot, adult build (`robot-a`) | humanoid shell, oval face screen | not cut, overview sheet only | wore the reference's clothes until told not to; reads cold |
| `porc-b-m`, `robot-b` | whole statue with porcelain clothes; android with a human face | not continued | paler and broader smile; uncanny |

Runner: `scripts/proba.py sheets | scenes <cast> [<scene>#2]`, flux-3.1 edit at 1K, 0.03 USD a picture, 28 pictures,
**0.84 USD of the 1.50 the owner approved** („Mindkettőt mutasd — Porcelánalak és robot ugyanabban a négy jelenetben,
kb. 1,5 dollár”); ledger 11.943 → 12.783. Raw pictures are stored as WebP in `raw/p1/`. Shown in the app with the DEBUG
switch `-pcCast porc|robot` (`PCFigure.name`). Stills: `../screens/p1/`.

### Round p1, Atlas-role step (2026-12-31)

Ten more pictures in the same round: two identity pictures (`atlas-lap` chosen, `atlas-lap-b`), seven scenes of Atlas in
his own roles (`etel`, `iras`, `reggel`, `lab`, `beszelget`, `kihagy`, and the full-screen `hajnal` at 2K) and one redo
(`beszelget-2`: the body ended in the air). Script `scripts/atlas.py`, drawn from the identity picture alone. Round p1
stands at 38 pictures, 1.17 of 1.50 USD; ledger total 13.113 USD. Nothing of this round is in the shipped app.

### Round p1, second proof: face and helper role (2027-01-02)

Nine more pictures after the research (`09-atlas-robot-kutatas.md`): two face variants (`atlas-arc-b` larger eyes with a
light point, `atlas-arc-c` with a small mouth line), five helper scenes (`lab-s`, `lab-t`, `futas-s`, `reggel-s`,
`piheno-s`) and two scenes with the mouth face (`etel-atlas-c`, `kihagy-atlas-c`). Cut for the trial switch
`-pcCast segito` as `pc-fig-{lab,futas,reggel,piheno}-robot-s` (`lab` from `lab-t`: the stand behind him in `lab-s` was
cut in half). Round p1 stands at 47 pictures, 1.44 of 1.50 USD; ledger total 13.383 USD. Nothing is in the shipped app.

## Round p1, motion trial: blink and glowing ring (2027-01-02)

Owner's idea: two small motions made from still pictures. Two edits of the finished `reggel-s` picture
(`atlas.py motion reggel-s`): `pc-fig-reggel-s-atlas-pislog-p1` (eyes closed) and `-ragyog-p1` (chest ring lit), 0.06 USD,
both right first time and pixel-aligned with the base. `scripts/motion-cut.py` (since replaced by `scripts/atlas-cut.py`) gave them the base picture's matte and
keeps only the changed part: `cut/r8/pc-fig-reggel-robot-s-pislog.png`, `-ragyog.png` (the base `pc-fig-reggel-robot-s`
was re-cut from the same matte). Round p1: 49 pictures, 1.50 of 1.50 USD; ledger total 13.443 USD.

## Round a1 — the whole set: Atlas in all 102 scenes, with his two motions (2027-01-02, `mezo-r36n9.611`)

Owner's OK: „Mehet, 9 dollár — Pislogás mindenhol, ragyogás ahol Atlas hozzád szól; főág és telefon is”. **Spent: 7.83 USD
of 9.00** (240 pictures; ledger total 21.273 USD). The man and woman pictures of rounds 7–8 left the app; their raw and
cut files stay here as history.

| What | How many | Made with | Cost |
|---|---|---|---|
| Scenes, cut-out (`pc-fig-<key>`) | 95 (5 kept from round p1, 90 new) | `atlas-set.py scenes`, flux-3.1 edit at 1K from the identity picture | 0.03 each |
| Scenes, full-screen (`pc-ind-<scene>`, 1320×2351 JPEG) | 7 (`hajnal` kept from p1, 6 new) | the same at 2K, 9:16 | 0.06 each |
| Redone scenes | 26 | a `#<version>` on the key; the newest version is the accepted one | 0.03 each |
| Whole-body identity picture | 1 (`pc-fig-atlas-lap-w-a1`) | from the set's own `suly`; whole-body scenes drawn from the frontal one came out lanky | 0.03 |
| Blink stills (`…-pislog`) | 94 (87 cut-outs, 7 full-screen) | `atlas-set.py motion <tag> pislog`, an edit of the accepted picture | as the scene |
| Glow stills (`…-ragyog`) | 23 (16 cut-outs, 7 full-screen; `ind-hajnal` twice; `fig-kave` made from its base, see below) | `atlas-set.py motion <tag> ragyog` | as the scene |

- **The accepted picture of each key** is in `manifest/atlas-set.json`; the raws are stored as WebP (quality 90).
- **Tone** (`scripts/tone.py`): pictures drawn from the chubby identity picture came out with a pinkish cast and
  redder eyes, so every picture's top corners are balanced to one grey and a red eye hue is turned back to amber.
- **Cut** (`scripts/atlas-cut.py <lift binary> <work dir> <key>…`, lift binary = `swiftc -O scripts/lift.swift`): tone →
  Vision lift of the whole frame → `clean.py … 840` → the catalog entry. No copy is written under `cut/`.
- **Motion stills are cut down to what moves.** A redrawn picture differs a little everywhere, so only the eyes' place
  in the visor (blink) or the ring and its halo (glow) is kept, on a transparent canvas of the base's size. On a
  cut-out the eyes are found from what went dark between the two pictures; on a full-screen scene in the base alone,
  and the ring by its four colour families. Look at every still over its base before shipping it.
- **No blink** for the eight scenes whose eyes are already closed in joy (`siker`, `ci-mood-3`, `ci-stress-1`,
  `ci-hunger-1`, `ci-pain-1`, `ci-digestion-3`, `ci-connection-3`, `ci-day-3`).
- **Three paid results arrived late**: a network error stopped batch 13 while it waited; `fal.mjs collect <batch>`
  fetched the three finished requests the ledger named. Nothing was paid twice.
- **Accepted small flaws**: a faint dark blob on the visor (`joslat`, `ci-hunger-3`), a light band on the visor's top
  (`far`), a soft reflection on the visor (`viz`), numbers on the tiles of `ind-beszel`.

### The glow, made visible (2027-01-02, `mezo-r36n9.630`)

Owner after the install: „figyi a ragyogást egyáltalán nem látom”. Measured in the simulator the glow ran, but the drawn
still only adds a whitish halo, which lifts the cream chest by about 10 of 255. `scripts/atlas_glow.py` now makes the
glow still from the base and the drawn still: the drawn lit ring stays, and round it comes a halo in the ring's own
colours (saturated, blurred in float, strength 1.0; 1.4 and up swallow the ring). All 22 glow stills were remade from
the cuts of round a1; `atlas-cut.py` calls it for every new one. No new drawing, no money.

**A glow without a drawn still (`mezo-r36n9.645`, 2027-01-02).** Owner: „telefonon még mindig nem látom a ragyogsát csak a
pislogást”. The Ma card shows the picture of the day's latest message, and the midday one (`pc-fig-kave`) was not among
the glow scenes, so from 12:30 until the evening message nothing glowed on the phone. `atlas_glow.py --from-base
pc-fig-kave 356 352 45` (ring centre and a radius that leaves out the eyes and the cup) lights the picture's own ring
the way the drawn stills do (full brightness, a little paler) and hands it to `strengthen()`. Use it for any further
scene that needs a glow. No drawing, no money.

