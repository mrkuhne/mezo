# Atlas memória — implementation roadmap

> Brief §14. First version by the phase-1 plan session (2026-12-14); every phase plan updates it. Authority for order
> and status is bd (`mezo-r36n9.485.*`); this file explains the why. Research rows R01–R33 are in
> `MEMORY_RESEARCH_SYNTHESIS.md`.

## Dependency graph

```text
1.1 eval ──► 1.2 temporal ──► 1.3 forget ──► 1.4 trust ──► [phase-1 review: switch-on OK]
                 │                 │              │
                 ▼                 ▼              ▼
            2.1 structured extraction ──► 2.2 decision engine ──► 2.4 outbox ──► 2.3 auto-learning
                                                                                          │
                                                                                          ▼
            3.1 one user model ──► 3.2 background synthesis ──► 3.3 change history
                    │
                    ▼
            4.1 context budget ──► 4.2 intent + date + sensitivity ──► 4.3 compaction ──► 4.4 speed / reranker
                                                                                                │
                                                                         5.1 observability ──► 5.2 legacy retirement
```

1.3 reuses 1.2's current rule (history and tool visibility); 1.4 tool parity reuses both. 2.x needs the 1.x rules to be
the truth it writes into. 4.1 needs 3.1 (one user model replaces the facts-always dump the budget would otherwise cut).

## Backlog

| Slice | bd | Research rows | Capability target (from → to) | Latency / cost implication |
|---|---|---|---|---|
| 1.1 Mérési alap | .485.1 | R01–R03 | C22 4→5 | none at runtime; paid eval run 1 of 3 (≤ 3 USD hard cap) |
| 1.2 Idő és ellentmondás | .485.2 | R04, R05, R07 | C08 2→4, C09 2→3 | extraction prompt +≤ 20 short facts (~+300 tokens per extraction call) |
| 1.3 Felejtés végig | .485.3 | R10–R14 | C16 2→4, C17 2→3 | one embedding per forget; summary regeneration on forget only |
| 1.4 Bizalom és biztonság | .485.4 | R15–R18 | C18 3→4, C17 →4 | fence adds ~1 line per memory block |
| 2.1 Strukturált kinyerés | .485.5 | R08, R16 | C03 3→4 | richer extraction output — **merged 2026-12-17** |
| 2.2 Döntésmotor | .485.6 | R09 | C04 2→4, C09 →4, C10 (part) | +1 cheap call per candidate at most |
| 2.3 Auto-tanulás (built after 2.4) | .485.7 | R19 | C03, C04 | none; paid eval run 2 of 3 at its end |
| 2.4 Megbízható háttér | .485.8 | R20 | C20 (part) | table writes per turn |
| 3.1 Egy kép rólad | .485.9 | R21 | C12 4→4 (simpler) | fewer prompt tokens (measured: a 74-fact profile prompt −21 %, its cached fact block −60 %) — **merged 2026-12-19** (switch off; `.485.27` before switch-on) |
| 3.2 Háttérszintézis | .485.10 | R22 | C10 3→4, C11 3→4 | nightly batch, bounded: at most 5 summary rewrites a night outside the catch-up window, no model call on unchanged input — **merged 2026-12-19** (switch off) |
| 3.3 Változások története | .485.11 | R23 | C08 →4, C15 | none |
| 4.1 Egységes keret | .485.12 | R24 | C14 3→4 | lower prompt cost (eval: an ordinary question −56 %; production estimate: its recall −22 %) — **merged 2026-12-23** (switch off) |
| 4.2 Szándék és dátum | .485.13 | R25, R26 | C06 3→4, C17 →4 | none |
| 4.3 Tömörítés | .485.14 | R28 | C14, S12 | occasional summary call |
| 4.4 Gyorsítás + reranker | .485.15 | R29 | C19 2→3, C05 | reranker only if eval proves gain |
| 5.1 Megfigyelés | .485.16 | R30 | C19, C21 | under 1 cent a month (one probe embedding an hour) — **merged and on 2026-12-27** |
| 5.2 Legacy kivezetés | .485.17 | R31 | C21 3→4 | lower storage |

Targets are honest (owner report §6): capability average ≈ 3.9, 5/5 only for testability.

**Paid (real-model) measurement — three runs in the whole programme** (owner, 2026-12-14,
`d-2026-12-14-fizetos-meres-3x`): 1.1 baseline · end of phase 2 (before auto-learning goes live) · programme
close-out. Narrowed set, ≤ 3 USD hard cap per run. Every other slice and phase review uses the free deterministic suite.

## Phase status

| Phase | Plan | Status |
|---|---|---|
| 1 Megbízható alap | `docs/superpowers/plans/2026-12-14-atlas-phase-1.md` | **done 2026-12-17**, all six switches on in production |
| 2 Intelligens tanulás | `docs/superpowers/plans/2026-12-17-atlas-phase-2.md` | **done 2026-12-18**, all five switches on in production since 2026-12-19; order was 2.1 → 2.2 → 2.4 → 2.3 |
| 3 Élő felhasználómodell | `docs/superpowers/plans/2026-12-19-atlas-phase-3.md` | **approved 2026-12-19**; 3.1 and 3.2 merged 2026-12-19; order 3.1 → 3.2 → 3.3; the picture is code-built (no LLM, no stored copy); 3.2 is digest-driven (ledger), 3.3 adds a revision table + the history look from the spike |
| 4 Kontextus-intelligencia | `docs/superpowers/plans/2026-12-23-atlas-phase-4.md` | **approved 2026-12-23**; order 4.1 → 4.2 → 4.4 → 4.5 (`.485.22`); 4.3 deferred until a conversation passes 60 messages / 70 000 characters |
| 5 Éles működés | `docs/superpowers/plans/2026-12-25-atlas-phase-5.md` | **approved 2026-12-25 („Igen, mehet”); 5.1, 5.2a and 5.2b merged 2026-12-27 (`single-store` off in production until the owner's OK)**; order 5.1 → 5.2a (`.485.17`) → 5.2b (`.485.39`) + phase review → 5.3 (`.485.40`, residual fixes during the soak) → 5.2c + close-out (`.485.41`); the legacy path leaves in three releases (reads, writes, data) |
