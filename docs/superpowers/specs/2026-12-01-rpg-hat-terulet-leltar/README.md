# RPG app: inventory of the six areas (`mezo-r36n9.247.2`, decision #167)

Source: the original iPhone app at `origin/main` **6366ec00fe445a7d7e2d4fe0e3a9718f0012687e** (2026-12-01). This branch's
own `ios/` is older: read the source only with `git show <hash>:<path>`.

**State: DRAFTS by read-only subagents, not accepted as the parity contract yet.** Each file becomes final only after its
rows were machine checked, a sample was read against the code, and every Swift file was mapped or excluded with a reason.
**Which rows are verified: [ELLENORZES.md](ELLENORZES.md). Everything not listed there is unverified.**

| Prefix | Content |
|---|---|
| PLY | the running workout |
| EDZ | the rest of Edzés and Mezociklus |
| BLK | block builder, new block, weekly review, yearly plan |
| ETA / ETB | Étel: Ma and logging / recipes, pantry, week, settings |
| ALV | Alvás |
| SUL | Súly, wherever it appears |
| SPT | Sport |
| CHK | check-in and the whole Energia area (#171) |
| KER | the frame: menu bar, entries from outside, notifications, widgets, Health, offline queue |

**GATE (decision #176, 2026-12-01, „Építés előtt"):** the workout flow (start, running workout, finish, restore: all of PLY, those EDZ
rows, and the rows in other drafts they directly depend on) is verified in full now. Every other area, the rest of EDZ and BLK
included, is verified in full right before it is built. **No area's build may start until its whole list is verified.**
Unverified drafts may feed the spec only when marked as drafts. The spec must state this gate and the risk that something
found late can change the plan. The exact split and what is left: ELLENORZES.md, „Scope after decision #176".

**Verification (2026-12-01): 181 of the 188 feature rows of PLY and 35 of the 315 rows of EDZ were read against the code. The other eight
files have no verified row.** Exact IDs,
corrections and the defects checked so far are in ELLENORZES.md.

Row IDs are stable: never renumber, gaps are fine.

**Draft row IDs on 2026-12-01: 2223 unique.** PLY 200 · EDZ 315 · BLK 438 · ETA 251 · ETB 269 · ALV 108 · SUL 101 · SPT 232 ·
CHK 114 · KER 195. 12 of the PLY IDs are links to other areas, not features, and other files may overlap (the same thing seen
from two sides), so these are not final feature counts. Every one of the 407 non-test Swift files at the pinned commit is at
least named in KER's file list; **whether its owner or exclusion reason is right was not checked.**

**Machine check still to fix:** ALV-106, ALV-110, CHK-041, SPT-308, EDZ-306, KER-169. Explained in ELLENORZES.md: PLY-180 and PLY-189
to PLY-200 (the link table's own columns). Quoted labels to review by hand: 24 in EDZ, 1 in PLY (147). Zero in the other files
proves little, because the check only sees labels in Hungarian quotes. Parity checks still „-”: BLK 278, ETA 88, CHK 52,
KER 37, EDZ 31, SPT 27, ALV 25, SUL 20, PLY 15, ETB 0 (counted 2026-12-01 by a simple pattern, PLY partly its links).
