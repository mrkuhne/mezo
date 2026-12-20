# Átépítés 3b — Beszélgetés · válaszok lapjai (plan)

> bd `mezo-r36n9.421.20` · branch `claude/atepites-3b-chat-lapok-780b57` · skill `/atepites` · epic `mezo-r36n9.421`.
> One OK covers look and plan (SKILL.md §5). Neutral, no area hue (#274). No new picture (0 USD).

## What he gets

With „Új kinézet" on, everything that opens from an answer in the chat is in Atlas · Porcelán: the four „miért"
sheets behind the marks (Utánanézett, Emlékek, Tudom rólad, Szakértők), the page a long look-up or topic opens on,
the memories folded by family, and the recipe / weekly-menu page behind „Megnézem" on a plan card. Switch off: today's
app, unchanged.

## Area map (from today's code)

**Entries** (all land on the new screens with the switch on; the old chat keeps the old ones):

| # | Entry | Door |
|---|---|---|
| E1–E4 | The four marks under an answer (`PChatAnswer.pill`) | `PChatAnswer` `.sheet(item: $detail)` → `PChatDetailSheet` |
| E5 | „Mind a N sor" on a long look-up, „Mind a N tény" on a topic | inside the sheet → `PChatDetailPageView` |
| E6 | „Megnézem" on a recipe or weekly-menu card (`PChatPlanCard`) | `.sheet(isPresented: $page)` → `PChatPlanPage` |

No other caller: `ChatDetailSheet` is opened only by `ChatAnswerView` (old chat) and was by `PChatAnswer`;
`ChatPlanPage` only by `ChatPlanCard` and was by `PChatPlanCard`. Nothing in these sheets links to an Étel page
(rows 14 / 15), the Szakértők page (row 4) or „Mit tud rólam Atlas" (row 6): no link was dropped, none added.
Recipe / menu: the page is the chat's own (a proposal not yet written); the saved recipe and the menu pages are Étel's.

**Screens**: `ChatDetailSheet` ×4 kinds (+ attribution states done / failed / legacy, pending counts) →
`PChatDetailSheet`; `ChatDetailPageView` (numbered facts · week carousel · stacked sections) → `PChatDetailPageView`;
`MemoryGroupsView` + `MemoryGistView` → `PChatMemoryGroups` + `PChatMemoryGist` (+ `PChatMemoryTimeline`,
`PChatMemoryFoot`); `ChatPlanPage` recipe · week (online · offline) → `PChatPlanPage`.
Changed since 2026-12-13: only 3a's door wiring and the own-workout card (not in this area). No prototype version.

## Parity list — 42 / 42 megvan

| # | Screen | Item | Where now |
|---|---|---|---|
| 1 | Sheet | title per kind | `PCSheetHead` title |
| 2 | Sheet | count line („7 forrás", „4 emlékre építettem") | drawn by the hero (numbered path, ring total, timeline, group counts); spoken with the intro |
| 3 | Sheet | intro sentence per kind and state | under the head |
| 4 | Sheet | „Kész" | round close, „Bezárom" |
| 5 | Sheet | tap outside closes | swipe the sheet down |
| 6 | Sheet | kind icon | one scene per kind: `tervez`, `iras`, `profil`, none for the experts |
| 7 | Sources | look-up path, numbered, names, VO „Így néztem utána: …" | `PChatLookupPath` (well) |
| 8 | Sources | per look-up: numbered seat in its area's hue, title, why | group head |
| 9 | Sources | failed → „Most nem sikerült elérni" | well |
| 10 | Sources | memory search → folded by family | `PChatMemoryGroups` |
| 11 | Sources | long → part chips (8 + „+n"), first 3 lines, „Mind a N sor" | raised tile that opens the page |
| 12 | Sources | one finding as the big line | well |
| 13 | Sources | titled parts with dots | well, `PChatSectionBlock` |
| 14 | Memories | attributed: built-on timeline, „Ezeket is megkaptam · n" / „Ezeket kaptam meg" | `PChatDetailLook.memories` (tested) |
| 15 | Memories | legacy ≤ 5 → timeline; else folded (title only when checked) | same |
| 16 | Memories | label, day, dialogue („Te", „Atlas"), hidden hides the text | timeline row / opened line |
| 17 | Memories | match bar + „n% egyezés" / „Elrejtve" | `PChatMemoryFoot` |
| 18 | Memories | „Nem ide illik" / „Visszahozom" only when it can hide | `PChatMemoryFoot` → `onHide` |
| 19 | Groups | family row with count, chevron, open / close, VO label, hint, header | `PChatMemoryGroups` |
| 20 | Groups | line: label, day, two-line preview, opens whole, one at a time | same |
| 21 | Facts | ring with total + legend (title, count), VO summary | well |
| 22 | Facts | per topic: icon, title, count; ≤ 4 all, else 3 lines | group head + well |
| 23 | Facts | „Mind a N tény" → numbered page | `PCSecondaryButton` → page |
| 24 | Council | faces row (hidden from VO) | `PChatExpertFace` |
| 25 | Council | per expert: face, name, „n vélemény", every quote | group head + well |
| 26 | Page | „Vissza" with hint | round back |
| 27 | Page | head: icon, title, why, „x rész · n sor" | page head |
| 28 | Page | facts as numbered lines | one well with rules |
| 29 | Page | a week's days swipe, untitled parts first; „N rész · lapozd" | `PCCarousel` with dots; VO „N rész, lapozható" |
| 30 | Page | other parts stacked, steps numbered („Elkészítés", „Lépés") | wells |
| 31 | All | slide between sheet and page; Reduce Motion fades | `PCMotion.navigate` / opacity |
| 32 | Plan page | title (recipe name / „Heti menü"), close | `PCSheetHead` |
| 33 | Recipe | kcal per serving, macros | well + `PChatMacros` |
| 34 | Recipe | servings 1–12, amounts follow | `PCStepper` |
| 35 | Recipe | ingredient: name, „változott", amount, − / + (below one step it leaves) | `PChatAmountRow` on one tray |
| 36 | Recipe | steps numbered | one well |
| 37 | Week | dates, „A jóváhagyás után … n tétellel." | under the head |
| 38 | Week | per day: name, kcal; meals: slot, name, „változott", kcal | group + well |
| 39 | Plan page | the confirm (its words), off when offline | `PCSheetFoot` (filled round, words spoken) + the card's own offline line |
| 40 | Plan page | DEBUG `-chatCardEdit YES` opens it | kept |
| 41 | 3a leftover | chip touch area 40 pt | `PChatChip`, whole 44-pt row |
| 42 | 3a leftover | the card that weakens a food setting has no mark of its own | drawn „allergens" mark |

## Az én döntéseim (he can correct them)

- Neutral (#274); a look-up or topic wears its area's hue on its mark only; health is violet (Test), never red.
- Scenes: Utánanézett — he with a tablet (`tervez`); Emlékek — writing in his notebook (`iras`); Tudom rólad — himself
  (`profil`); Szakértők — none (the experts' own faces); recipe — none (canon §6); week — he with the plan sheet (`naptar`).
- The sheet rises from the bottom as every Porcelán sheet (the old card floated over the blurred chat).
- The weakening card's mark is a drawn symbol (free) rather than a new clay icon (about 0.02 USD).

## New patterns (2)

- **Folded groups** (`PChatMemoryGroups`): one tray, a row per family with its count and a chevron, opened in place
  into lines; a line opens to the whole item, one at a time.
- **Timeline** (`PChatMemoryTimeline`): read-only items in one well on a drawn rail, a dot per item.

## Kész, ha…

- [ ] Parity: 42 / 42 with a still or a test.
- [ ] Switch off: the old chat's sheets unchanged (app tests; one still).
- [ ] Entries E1–E6 land on the new screens (stills).
- [ ] Looks: light and dark, largest accessibility text, smallest iPhone, offline (plan page), Reduce Motion.
- [ ] VoiceOver: every control labelled, the removed count line spoken, figures hidden.
- [ ] Canon: neutral, one scene per sheet, symbols through `PCSymbol`, controls drawn; `kanon.md`, `kepek.md`, `IZLES.md`.
- [ ] Gates: `xcodebuild test` BoopKit and Boop; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Books: `terkep.md` row 3b `kész`, `kanon.md` §10 (+2), `docs/features/boop-ios.md`, roadmap, a decision in `14-decisions.md`.
- [ ] Shipped: merged to main, pushed. **Phone install: the coordinator, on the owner's word.**

## Amire most adsz engedélyt

Merge to main and push (local `--no-ff`); picture budget **0 USD** (total stays 9.44 of 10); the shared files written
last after a rebase (`terkep.md` „Állás", `kanon.md` §10, `14-decisions.md`, roadmap, `boop-ios.md`). No kit file,
no shell file, no server change. Phone install is not part of this run.
