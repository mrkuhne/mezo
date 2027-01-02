# Atlas memória: a confirmed fact replaces the one it contradicts, an ended fact can be reopened (`mezo-r36n9.485.25`)

Owner's choice 2027-01-02: „Ellentmondó tények”. Size: one feature, one OK (look + this plan).

## Today
- A `REQUEST_CONFIRMATION` proposal that carries a target (the judge says SAME but the numbers or the negation differ)
  shows „Ehhez kapcsolódik: …”. Accepting it mints a second current fact beside the target; both reach the prompt.
- A fact whose validity ended sits on „Már nem érvényes” with *Javítom* and *Felejtsd el* only. The way back is forget + retype.
- Production, 2027-01-02 (counts only): 102 live facts, 7 superseded, 0 ended; no proposal with a target has occurred yet.

## Change (switch `mezo.companion.atlas.settle-conflicts` / `MEZO_ATLAS_SETTLE_CONFLICTS`, off in production)
1. **The line says what „Igen” does.** Such a proposal shows „Ezt váltja: …”; accept and refine supersede the target
   (`FactSupersession`, the day rules of SUPERSEDE). A target that is no longer current: the sentence is simply minted.
2. **„Mindkettő igaz”.** Numbers can differ without a contradiction (two runs on two days), and „Nem” refuses the
   sentence for good, so the card needs a third answer. Contract: decision `keep_both` + response flag `canKeepBoth`. The new fact is
   minted, the target stays, the pair goes into the merge ledger so the Monday sweep does not ask about it again.
3. **„Megint igaz”.** `POST /api/companion/fact/{factId}/reopen`: clears the validity end (and a temporary duration),
   counts as the owner's confirmation. Response flag `canReopen`. A fact that is not ended is returned as it is (a double
   tap); a twin of a current fact is refused (409), so no duplicate is born. The start day is kept: the usual reason is a
   wrong closing.
4. iPhone: „Mindkettő igaz” on the A heted card and the chat note, „Megint igaz” on an ended fact's page; each shows only with
   its server flag.

## Kész, ha…
- [ ] Switch off: byte-identical line and accept behaviour; reopen refused (test)
- [ ] Accept and refine replace the target, one current fact stays, the old one is in the history (test)
- [ ] keep_both keeps two current facts, and the merge sweep does not propose the pair (test)
- [ ] Stale target, other user's fact, double tap, twin text (tests)
- [ ] A reopened fact is back in the prompt and in recall (test)
- [ ] Eval rows unchanged with the switch off; on, no number worse
- [ ] Focused ITs, `ArchitectureTest`, full backend suite, BoopKit + Boop tests, codemap, lint-docs 0/0
- [ ] Look: smallest iPhone, largest text, VoiceOver, swipe-back, offline; separate review before the owner sees it
- [ ] Docs: companion.md, boop-ios.md, MEMORY_LIFECYCLE_SPEC.md, rollout, progress log, decision
- [ ] Merged, deployed off, app on the phone; switched on only with the owner's named OK

## „Amire most adsz engedélyt” (asked together with the look)
Merge to main, deploy, app install on the phone, and switching it on in production. No production data change.
Rollback: switch to "false"; facts replaced or reopened meanwhile stay so.
