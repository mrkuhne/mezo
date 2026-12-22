# Átépítés 29b — Szokás varázsló (plan)

> Row 29b of `.claude/skills/atepites/terkep.md`, issue `mezo-r36n9.421.27`. One OK covers look and plan (`SKILL.md` §5).

## Goal

With „Új kinézet" on, every way into the seven-step habit wizard (new habit, edit, „Atlas javasol", a kept
experiment, the Ma card, the chain editor) lands on seven Porcelán step pages; it saves exactly what today's wizard
saves. Switch off: today's wizard, unchanged.

## Architecture

- **Door:** `SzokasVarazslo.body` — `PorcelanLook.on ? PSzokasVarazslo : classic`. Every caller (10 call sites in
  both looks) already builds `SzokasVarazslo`, so no caller changes.
- **No forked logic:** the rules (step, chain, anchor / celebration choices, „Tovább" validation, close keeps the draft,
  save + reminder permission) moved unchanged into `ios/Boop/Szokasok/SzWizardRules.swift`; both screens call it.
- **New screens:** `ios/Boop/Porcelan/SzokasVarazslo/` — `PSzokasVarazslo` (the flow on `PCStepPage`, `PCStepFoot`,
  `PCFieldTray`, `PCField`, `PCChoiceTiles`, `PCAtlasNote`, the onboarding's `PIChoiceRow`), `PSzVarazsloParts`
  (chain tile, idea tile, effort row and live verdict, data chip, the habit sentence, the chain rope, the vow row,
  the clay icon map). `PCStep.swift` is not edited. Hue: Ma teal (`pcSkin .ma`, the Szokások page's); chains keep
  their own mark (morning rose, evening violet).
- DEBUG still hooks: `-pMaOpen szokasok`, `-pSzOpen wizard|edit`, `-pSzStep N`, `-pSzSample YES`, `-pSzVow YES`.

## Sorting (elso-valtozat §2)

Elöl: the question, the choices with clay icons, the field, Atlas's reason (pearl), the one action. Ajtó mögött:
the habit sentence (live on every old step) only on the last, review step; the step name in the chapter bar's
VoiceOver label. Elhagynám: the grey line under every title (7), „minden reggel / minden este" under the moments,
the „láncból" tag, „Ötletek egy koppintásra", „Miből látszik?", the microphone tip, the floating icon, the burst.

## Kész, ha…

- [x] Parity: every control, input, route and state of the old wizard reachable (list in the issue); still or test each.
- [x] Switch off: the old wizard unchanged (app tests pass, one still).
- [x] Entries: new from the Szokások page, the Ma card, the chain editor; edit from a habit page and the chain editor;
      „Atlas javasol" pre-filled (step 2, act / anchor / celebration); kept experiment pre-filled (step 7).
- [x] Each step's validation; back keeps the answers; close mid-way keeps a new habit's draft (not an edit's);
      notifications denied: saving still works, no prompt loop; save failing / offline: the store's line in the foot,
      the draft kept, no queue change.
- [x] Looks: light and dark, largest accessibility text, smallest iPhone (keyboard up on the field steps), Reduce Motion.
- [x] VoiceOver: every control labelled; the chapter bar names the step; the verdict and the size read out.
- [x] Canon and §3 checks on all seven steps.
- [x] Gates: `xcodebuild test` BoopKit + Boop; `SzWizardRulesTests`; `gen-codemap`; `lint-docs` 0 errors.
- [x] Books: `terkep.md` row kész, `kanon.md` §10, `kepek.md` (new icons), `docs/features/boop-ios.md`, roadmap,
      decision in `14-decisions.md`, `docs/IZLES.md` if he rejects something.
- [x] Review on the most capable model; merged `--no-ff`, pushed, primary checkout fast-forwarded, issue closed,
      tracker backup. Phone install: the coordinator, on his word.

**Result (2026-12-22).** Owner's OK: „Mehet" (decision #299). Parity 48 rows: 38 in front, 2 behind, 8 dropped (the OK
message said 46 / 38 / 1 / 7; two rows were found and sorted later, the drops are the ones he was shown).

- Tests: BoopKit 2207, three timing tests failed under load and passed alone (31 in 3 suites). App: 1348 in 175 suites
  green without `EsteFlowTests`; that suite passes alone but fails in the full run with and without this row's tests
  (known, `mezo-r36n9.501`). After the review round only `SzWizardRulesTests` + `EsteFlowTests` ran again: 40 green.
- Tapped by hand in the simulator: every entry except the chat (it has none), Reduce Motion, close and resume, the failing
  save. The successful save is proven with a stub transport, not against the live server.
- Review (fresh context, most capable model): no difference in what is saved; eight findings fixed (double tap on a leaving
  page, app look not pinned, ground behind the slide, haptic at every letter, the sentence, two weak tests, chain tray,
  leftover rule copies). Old bugs found on the way: `mezo-r36n9.421.48`, `.49`, `.50`.
- Not done here: VoiceOver was checked on the accessibility tree, not by ear; the phone install waits for his word.

## Amire most adsz engedélyt

- Merge to main and push.
- Picture budget **0.20 USD** for up to five clay icons that replace stand-ins (toothbrush, phone, fist, mirror smile,
  folded clothes), round `s24i`; ledger about 11.2 USD before, at most 11.4 after (ceiling 13).
- Small listed edits outside the folder: `ios/Boop/Szokasok/SzokasVarazslo.swift` (door + rules), the DEBUG still hooks
  in `Porcelan/Szokasok/PSzokasokPage.swift` and `Porcelan/Ma/PMaPage.swift`; `PCIconSet.keys` lines for new icons.

## Parity list (old `SzokasVarazslo` against `PSzokasVarazslo`)

E = in front, A = behind (one step or VoiceOver away), X = dropped with the owner's OK (2026-12-22, „Mehet").

| # | Element of the old wizard | Where now |
|---|---|---|
| 1 | Back, answers kept | E round back button on steps 2–7; step 1 had „back = close", now the round close does it |
| 2 | Leave half-way („Félbehagyom"), new draft kept | E round close on every step |
| 3 | „Új szokás" / „Szokás szerkesztése" | E as a line under the title when editing; A chapter bar's label when new |
| 4 | Progress dots, „n. lépés a 7-ből" | E chapter bar |
| 5 | Floating icon of the step | X |
| 6 | Step name (Lánc, Horgony …) | A chapter bar's label |
| 7 | The question | E |
| 8 | Grey line under the question | X |
| 9 | The habit sentence filling up | A whole on the last step |
| 10 | „Tovább" / „Vállalom" / „Mentem", disabled until the step is answered | E |
| 11 | Saving state | E spinner in the action |
| 12 | The store's failure line on the last step | E above the action |
| 13 | Draft saved after every answer | same store call |
| 14 | Chain tiles (a change clears anchor and rest) | E |
| 15 | Beads per habit, open bead for the new one | E |
| 16 | „van hely" / „tele, egy pihen" | E |
| 17 | Chain locked when editing | E |
| 18 | Why this chain | E note |
| 19 | „Kész: …" anchors of the last two habits, „a lánc n. szeme" | E |
| 20 | „láncból" tag | X |
| 21 | Moments of the day | E |
| 22 | „minden reggel / minden este" | X |
| 23 | „Saját szavakkal", „bármi, ami naponta megvan" | E |
| 24 | Own anchor's field | E |
| 25 | Why it is a good anchor | E note |
| 26 | The act's field | E |
| 27 | Size verdict „pici, jó" / „lehetne kisebb" | E the note's title |
| 28 | Microphone tip | X |
| 29 | „Ötletek egy koppintásra" | X |
| 30 | Four ideas per chain | E |
| 31 | Why so small | E note |
| 32 | Four effort questions | E |
| 33 | Three grades each | E |
| 34 | Live gauge, „ennyibe kerül most a szokás" | E above the questions |
| 35 | What the effort means | E note |
| 36 | „Én pipálom" / „Az adataimból" with their hints | E |
| 37 | „Miből látszik?" | X |
| 38 | The data chips | E |
| 39 | Why | E note |
| 40 | Four celebrations | E |
| 41 | Own celebration and its field | E |
| 42 | Why celebrate | E note |
| 43 | „Melyik pihenjen?" on a full chain | E note |
| 44 | Tap a habit to rest it, tap again to undo | E |
| 45 | The chain with the new / edited / resting habit | E |
| 46 | The vow with its start | E |
| 47 | Burst at the vow | X |
| 48 | What happens next (new / edit) | E note |

48 elements: 38 in front, 2 behind, 8 dropped. (The OK message said 46 / 38 / 1 / 7.)
