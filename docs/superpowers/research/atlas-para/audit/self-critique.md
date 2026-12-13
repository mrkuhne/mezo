# Pára — trade-offs and honest self-critique

## Trade-offs taken

| Decision | Why | What it costs |
|---|---|---|
| A generated misty landscape behind every page | the reference's core quality is „a real world behind glass"; flat gradients read as generic | an older owner decision (2026‑11‑13) rejected a blurred‑photo ground; the brief explicitly asks for the reference's look, so this experiment overrides it **for the experiment only** — the owner decides at the gate |
| The frost is a pre‑blurred copy of the backdrop, pinned to screen coordinates, not live blur | live material blur on 10–15 tiles per page is the main scroll‑performance risk; the pinned copy costs one image | the frost does not refract content scrolling under another tile (only the landscape) — a deliberate simplification |
| System Liquid Glass only on the bottom bar and the header row | those two float over content; everything else is the app's own glass | two glass dialects side by side (system bar, own tiles); they are tuned to match but are not identical |
| One porcelain tile per screen | strongest single tool for guided attention | some pages had two equally important actions (Étel: log and search) — both live inside the one porcelain tile instead of each getting a tile |
| Carousels became grids or lists on screen at once (Ma „A mai napod", Napló averages, Test metric slides) | value first: nothing hidden behind a swipe | longer pages; Test metrics now expand in place instead of swiping |
| No page title and no date line in the header (owner lesson, 2026‑12‑13) | the owner asked for a one‑row header | the shown day is only visible in the week strip; once the strip scrolls away, nothing on screen names the day (VoiceOver still hears it) |
| Legacy skin for every page not redesigned | parity: deep pages keep working unchanged | those pages are coherent in surface and ground, but not in composition (old card layouts, old 3D icons) |
| Score page tones follow the score (Terhelés → Edzés mist, Regeneráció → Test mist, Alvás → Napló mist) | the tone tells where the number comes from | the score page does not keep the tone of the page it was opened from (Ma) |

## Self-critique

**What works**

- The porcelain rule is strong: on all five pages the eye lands on the one white tile first, and that tile is always
  the right verb (Indítás, Mit ettél?, Most kitöltöm, Rögzítés, Beszéljük meg).
- The dial family carries across pages without looking repeated: full dial on Étel/Test/score page, half‑dials on
  Ma and Edzés, mini dials in rows.
- Night mist (Sötét) is the best state; the reference translates almost directly.
- Function parity: the code‑level check found no missing function (see `function-map.md`).

**What is weak**

- **Ma's lower half is not Pára yet.** The weekly learning card, „A heted", the Rutin card, habits and experts keep
  their own coloured scenes and 3D icons. They are skinned, but they are visibly another app's cards. This is the
  biggest coherence gap.
- **Legacy deep pages** (Alvás, Súly, Testadatok, Kaja‑célok, the meal page, the workout player) are only skinned.
  The brief's five representative detail views are: the score page (fully redesigned), the „+" capture panel (fully
  redesigned), and three embedded flows that open in place (Napló check‑in answers, Test metric trends, Étel quality
  factors). The big deep pages wait for the owner's go.
- **Day mist (Világos)** is less distinctive than night: white type on a pale fog needs the darker tint, which makes
  the day variant greyer than the reference.
- **Long legacy strings.** Deep pages still say „Boop" and „Kaja" (e.g. „Kaja-célok"); only new Pára strings say
  „Atlas"/„Étel".
- **Header without a day name.** Following the owner's lesson, nothing names the shown day once the strip scrolls
  away; on a past day only the „Ma" chip in the header signals that it is not today.
- **Motion is checked by eye only.** No Instruments run; transitions were checked in the simulator.

## Score against §16 (my own estimate, honest)

| Criterion | Weight | Score (0–10) | Note |
|---|---|---|---|
| Uniqueness | 15 | 8 | mist + frost + porcelain + dial is not a stock look; the mist photography idea itself is not new |
| Coherence | 15 | 6 | the five tops are one system; Ma's legacy lower half and deep pages pull it down |
| Usability | 20 | 7 | one target per tile, bigger touch areas, nothing behind swipes; one‑row header loses the day name |
| Hierarchy | 15 | 8 | porcelain → thin → glass is clear on every page |
| Motion | 10 | 6 | tokens, staggered arrival, bar fold, zoom; no recorded motion review beyond the simulator |
| Value communication | 15 | 8 | every page opens on its answer |
| Technical quality | 10 | 7 | no logic duplicated, pages reuse their stores, parity check clean; legacy skin is a global override that a real build would replace |
| **Weighted** | 100 | **≈ 7.2 / 10** | |
