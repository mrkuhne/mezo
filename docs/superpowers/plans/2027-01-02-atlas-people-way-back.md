# Atlas memória: what was let go about a person can come back (`mezo-r36n9.485.52`)

Owner's choice 2027-01-02: „Emberek visszaútja”. Size: one feature, one OK (look + this plan).
The visible half of finding B1 (`mezo-r36n9.485.46`).

## Today
- A person fact is switched off by (a) a replacement or retraction the chat extractor names, (b) the nightly renewal:
  a new `relationship_state` switches off every older one of that person. Nothing says so, nothing brings it back, and
  the inactive text is a veto, so he cannot even retype it (only „jegyezd meg” lifts it).
- The row does not say why it is off, so a fact he took back himself looks the same as one Atlas let go.
- Production 2027-01-02, counts only: 18 facts, 9 off, each beside a newer active fact of the same person; 8 of the 9
  are `relationship_state`. So mostly the renewal, and the rule is blunt: it compares kinds, not contents.

## Change (switch `mezo.people.way-back` / `MEZO_PEOPLE_WAY_BACK`, off in production)
1. **Why and when.** `person_fact` gains `retired_at`, `retired_how` (`replaced` · `retracted` · `undone`),
   `retired_by_ref` (the chat message or the day that did it), `replaced_by_id`, `kept_at`. Always written; additive.
   The rows that are already off have no reason, so they are never offered (one may be his own take-back).
2. **The way back.** `POST /api/people/{personId}/facts/{factId}/restore`: only `replaced` / `retracted`; idempotent on an
   active fact; 409 when he took it back himself, the reason is unknown, or an active twin says the same; 404 foreign.
   The newer fact stays. A fact he brought back (`kept_at`) is not switched off by the nightly kind rule again; a named
   replacement from the chat still can.
3. **Forget wins.** His own take-back, and forgetting the message a let-go fact came from, makes it `undone`: gone for good.
4. **Where he sees it.** Chat: a note „Már nem érvényes” under the answer with *Megint igaz*. „Mit tud rólam Atlas” →
   „Már nem érvényes”: the same cards, with the person's name, what replaced it, *Megint igaz* and *Felejtsd el*.
   No notification for the nightly renewal (it would be noise); it is on that shelf the next morning.

## Kész, ha…
- [x] Switch off: both responses as before, restore refused (test)
- [x] Replacement, retraction and nightly renewal each record why, when, by what (tests)
- [x] Restore: back in the prompt; twin, own take-back, unknown reason, foreign, double tap (tests)
- [x] A kept fact survives the nightly renewal; a named replacement still retires it (test)
- [x] Forgetting the source message takes the way back away (test)
- [x] No let-go text reaches a prompt (test)
- [x] Focused ITs, `ArchitectureTest`, full backend suite, BoopKit + Boop tests, codemap, lint-docs 0/0
- [x] Look (iPhone 17 Pro Max): default and largest text, VoiceOver, swipe-back, offline; separate review before the owner sees it
- [x] Docs: companion.md, boop-ios.md, MEMORY_LIFECYCLE_SPEC.md, rollout, progress log, decision
- [x] Merged, deployed off, app on the phone; switched on only with the owner's named OK

Evidence (2027-01-02): full backend suite 13383 tests with 1 error (an eval class lost its database connection; green when
rerun on the merged code), 235 focused tests, BoopKit 2573 + 152 + 9, Boop 1511; v3.187.0 live, then the switch. VoiceOver:
labels read from the accessibility tree, not listened to. Swipe-back: no pushed page was added; the card layer closes with
its button as before, and its paging works.

## „Amire most adsz engedélyt” (asked together with the look)
Merge to main, deploy (five new empty columns), app install on the phone, and switching it on in production. No
existing production row is changed. Rollback: switch to "false"; facts brought back meanwhile stay.
