---
title: Language (Hungarian + English)
type: feature-platform
status: mixed
updated: 2027-01-02
tags: [platform, frontend, backend, auth, ai, boop, b4-etel]
key_files:
  - backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserLanguage.java
  - backend/src/main/java/io/mrkuhne/mezo/techcore/message
  - backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OutputLanguageDirective.java
  - backend/src/main/resources/messages_hu.properties
  - backend/src/main/resources/messages_en.properties
related: [_platform-auth-security, _platform-design-system, companion, settings, _platform-api-backend]
---


> **2027-01-02 — reviewed after the way back for person facts (`mezo-r36n9.485.52`, no mechanism change).** One new error key in both bundles (parity kept): `PERSON_FACT_NOT_RESTORABLE` (409).

> **2027-01-02 — reviewed after the settled contradictions (`mezo-r36n9.485.25`, no mechanism change).** One new error key in both bundles (parity kept): `COMPANION_FACT_ALREADY_CURRENT` (409).

> **2027-01-02 — one new message (`mezo-r36n9.585`, slice 6).** `COMPANION_METRIC_WITHOUT_SOURCE` in both message files.

> **2027-01-02 — one new message (`mezo-r36n9.585`, slice 7, [`lifelog.md`](lifelog.md)).** `LIFELOG_FACTS_UNREADABLE` in both message files: a finder that
> reads his own words once a day stops when one source cannot be read, instead of taking half a day for a whole one.
>
> **2027-01-01 — one new message (`mezo-r36n9.585`, slice 4, [`lifelog.md`](lifelog.md)).** `COMPANION_DAY_UNREADABLE` in both message files.
>
> **2026-12-31 — one source for every AI feature, the base (`mezo-r36n9.585`, slice 2).** The output-language rule is
> bound by `AiFeature` constants instead of free-text labels; the stored label strings are the same. Details:
> [`lifelog.md`](lifelog.md).

> **2026-12-18 — `COMPANION_MEMORY_JOB_MODEL_FAILED` (`mezo-r36n9.485.8`).** New message key (hu + en): a background memory job's model call failed and is retried; never shown to the user ([`companion.md`](companion.md)).

> **2026-12-14 — `CHAT_ACTION_WORKOUT_QUESTIONS_FIRST` in both bundles (`mezo-r36n9.449`).** hu and en, the own-workout card's refusal before the questions card.

> **2026-12-11 — Szakértők S2 (`mezo-r36n9.362`).** New message codes `SZAKERTOK_EXPERIMENT_NOT_FOUND`, `_STATE`, `_BUSY`, `SZAKERTOK_TICK_OUT_OF_WINDOW`, `_EMPTY`, `_VALUE_INVALID` (hu + en) for the council-experiment endpoints ([`character.md`](character.md)).
> **2026-12-10 — reviewed after Boop chat search (`mezo-r36n9.315`, no mechanism change).** One new error key in both bundles (parity kept): `COMPANION_SEARCH_QUERY_INVALID`.
> **2026-12-10 — reviewed after Boop chat files (`mezo-r36n9.314`, no mechanism change).** Five new error keys in both bundles (parity kept): `COMPANION_FILE_UNSUPPORTED`, `COMPANION_FILE_TOO_LARGE`, `COMPANION_OFFICE_TOO_LARGE`, `COMPANION_FILE_UNREADABLE`, `COMPANION_UPLOAD_IN_USE`.
>
> **2026-12-09 — reviewed after Boop chat photos (`mezo-r36n9.313`, no mechanism change).** Two new error keys in both bundles (parity kept): `COMPANION_PHOTO_INVALID`, `COMPANION_TOO_MANY_PHOTOS`.
>
> **2026-12-09 — reviewed after Rutin (`mezo-r36n9.317`, wording only).** The Hungarian texts of the `SEASON_*` / `EXPERIMENT_*` keys in `messages_hu.properties` say „Rutin” instead of „évad”; keys, parity with `messages_en` and the language layer are unchanged.
>
> **2026-12-08 — mezociklus life-cycle codes (`mezo-r36n9.288.28`).** Both bundles gain `TRAIN_MESO_NOT_PAUSED`, `TRAIN_MESO_WEEKS_OVERLAP` (`{0}` = the planned run's title), `TRAIN_MESO_WEEKS_INVALID`, `TRAIN_DAY_NAME_INVALID`; `TRAIN_MESO_NOT_ACTIVE` now covers pausing too. Key parity kept.

> **2026-12-07 — reviewed after Világos S3 (`mezo-r36n9.288.5`).** One new message key pair in `messages_hu`/`messages_en`: `DAY_MARKER_DATE_OUT_OF_WINDOW` (see [`day-markers.md`](day-markers.md)); no mechanism change.

> **2026-11-29 — recipe prose v3 (`mezo-r36n9.225`, `mezo-r36n9.220`).** In the recipe prose prompt the Hungarian rules are a separate block (`LANGUAGE_HU`), replaced by `LANGUAGE_NEUTRAL` in `SYSTEM_PROMPT_NEUTRAL`. Plant category names on the score card are now bundle keys (`FUEL_SCORE_PLANT_CATEGORY_*`) in both languages (parity kept); a newly configured plant category needs its key in both. The Hungarian fibre and portion sentences were reworded.

> **2026-11-26 — reviewed after Boop Mezociklus kezelés (`mezo-r36n9.177`, no language-layer change).** One new code in both catalogs: `TRAIN_MESO_NOT_ACTIVE` (409 — restart / save-to-template of a mesocycle that is not the running one), parity kept.

> **2026-11-26 — reviewed after the K3 final review (`mezo-r36n9.17`, no language-layer change).** One new code in both catalogs: `TRAIN_AS_PLANNED_MOVED` („Ezt az edzést áttetted egy másik napra — azon a napon pótold.” / „This session was moved to another day — catch it up on that day.”).

> **2026-11-25 — reviewed after Boop Levél Google sign-in (`mezo-r36n9.38`/`.39`, no language-layer change).** Two mail keys (`MAIL_GOOGLE_NOT_CONFIGURED`, `MAIL_GOOGLE_REDIRECT_INVALID`) added to both `messages_hu` and `messages_en` (parity kept); the `MAIL_AUTH_FAILED` text made neutral (password or Google).

> **Exercise SPE palettes (`mezo-eiux9`).** `TRAIN_TECHNIQUE_NOT_ALLOWED` was added to both message bundles; it includes the exercise name. Boop's selection copy describes the specific movement. No language-layer mechanism changed. See [`train.md`](train.md) §4.
> **2026-11-24 — reviewed after `mezo-r36n9.161` (no platform change).** One new code in both catalogs: `TRAIN_AS_PLANNED_DATE_OUT_OF_WINDOW` („Egy hétre visszamenőleg tudsz pótolni." / „A catch-up may be dated at most a week back.").

> **2026-11-21 — reviewed after the Levél final review (`mezo-r36n9.39`, no language-layer change).** The dummy mail key moved from `application.yml` to the test properties; no message keys changed.

> **2026-11-21 — reviewed after Boop Levél L1+L2 (`mezo-r36n9.38/.39`, no language-layer change).** Mail error keys (`MAIL_AUTH_FAILED`, `MAIL_UNREACHABLE`, `MAIL_RUN_COOLDOWN`, `MAIL_NOT_CONNECTED`, `MAIL_ITEM_NOT_FOUND`, `MAIL_INTAKE_ERROR`, `MAIL_SECRET_UNREADABLE`) added to both bundles; the phone's Levél copy is Hungarian-only like the rest of Boop.
> **2026-11-21 — reviewed after Boop B7 K3 Task 17 (`mezo-r36n9.17`, no language-layer change).** One new capacity key in both `messages_hu` and `messages_en` (parity kept): `CAPACITY_CLIENT_REF_REUSED`. See [`capacity.md`](capacity.md) §4.
> **2026-11-25 — reviewed after Boop B7 K3 Task 20 (`mezo-r36n9.17`, no language-layer change).** Only a new capacity migration landed under `backend/src/main/resources`; no message key changed. See [`capacity.md`](capacity.md) §4.
>
> **2026-11-21 — reviewed after Boop B7 K3 Task 17 (`mezo-r36n9.17`, no language-layer change).** New keys in both `messages_hu` and `messages_en` (parity kept): `CAPACITY_CLIENT_REF_REUSED`, `TRAIN_SKIP_CAPACITY_OWNED`. See [`capacity.md`](capacity.md) §4.

> **2026-11-21 — reviewed after Boop B6 Évad S4 (`mezo-r36n9.16`).** Five `EXPERIMENT_*` keys added to both `messages_hu` and `messages_en` (parity kept); the experiment copy on the phone is Hungarian-only like the rest of Boop. No language mechanism changed. See [`season.md`](season.md) §3.14.

> **2026-11-21 — reviewed after the Boop plan recommender (`mezo-r36n9.113`, no language-layer change).** Two new train error keys in both `messages_hu` and `messages_en` (parity kept): `TRAIN_MESO_EMPHASIZE_CAP` (400, more than `mezo.volume.bands.emphasize-max` Hangsúly muscles) and `TRAIN_MESO_SPLIT_UNKNOWN` (400, a `split` key not catalogued for the day count). A third, after the final review: `TRAIN_MESO_DISCARD_HAS_LOGS` (409, `POST /mesocycles/{id}/discard` on a block with a logged workout). Mechanics unchanged. See [`train.md`](train.md).
> **2026-11-21 — reviewed after Boop B6 Évad S3 (`mezo-r36n9.16`, no language-layer change).** One new season error key in both `messages_hu` and `messages_en` (parity kept): `MENU_NOT_PROPOSED`; `application.yml` gained `mezo.season.menu-job.enabled`.
> **2026-11-21 — reviewed after the rest-pause technique (`mezo-r36n9.125`, no language-layer change).** Only the `mezo.train.technique.rest-pause` block was added to `application.yml`; no message key, no bundle change. The visible name „Rest pause” lives in the iOS app. See [`train.md`](train.md).
> **2026-11-21 — reviewed after the block day editor refinements (`mezo-r36n9.127`, no language-layer change).** One new train error key in both `messages_hu` and `messages_en` (parity kept): `TRAIN_CHALLENGE_FREE_WEIGHT_COMPOUND` (400, the day's challenge on a free-weight compound). `TRAIN_TECHNIQUE_NOT_STABLE` and `TRAIN_TECHNIQUE_NOT_LENGTHENED` no longer mention the challenge. Mechanics unchanged. See [`train.md`](train.md).
> **2026-11-21 — reviewed after the Boop Pénz weekly review (`mezo-r36n9.120`) and the `.119` review round (no language-layer change).** `backend/src/main/resources` changed only in the Liquibase changelog (`penz_weekly_review`, a unique index); no message key added or changed.

> **2026-11-21 — reviewed after Boop Pénz investment ↔ money account (`mezo-r36n9.119`, no language-layer change).** Two `PENZ_*` keys added to both bundles (`PENZ_SMS_LINK_MISMATCH`, `PENZ_TRANSACTION_INVEST_LINKED`, parity kept); with the account-currency lock (`.108`) the bundle count line below is now 332 keys each. See [`penz.md`](penz.md) §3.6.

> **2026-11-20 — reviewed after the Boop block day editor (`mezo-r36n9.116`, no language-layer change).** Two new train error keys in both `messages_hu` and `messages_en` (parity kept): `TRAIN_SUGGESTIONS_REQUEST_INVALID` (400, the day-suggestions request) and `TRAIN_DAY_WORKOUT_RUNNING` (409, a day with a running workout cannot be edited). Mechanics unchanged. See [`train.md`](train.md).
> **2026-11-20 — reviewed after Boop Pénz L7 (`mezo-r36n9.105`, no language-layer change).** Ten `PENZ_*` keys added to both bundles (practice: `PENZ_PAPER_TRADE_NOT_FOUND`, `PENZ_PRACTICE_CAP_EXCEEDED`, `PENZ_PAPER_TRADE_STATE`, `PENZ_PAPER_TRADE_INVALID_STOP`, `PENZ_PRACTICE_TAG_UNKNOWN`; catalog/proposals: `PENZ_PRODUCT_NOT_FOUND`, `PENZ_PRODUCT_NOT_APPROVED`, `PENZ_PROPOSAL_NOT_FOUND`, `PENZ_PROPOSAL_STATE`, `PENZ_PROPOSAL_AMOUNT_INVALID`); the bundle count is now 321 keys each. **Same known gap as the digest:** the weekly practice review and the proposal fallback copy are Hungarian Java literals, not `UserMessages` keys — acceptable because the sole consumer is the Hungarian-only native app. See [`penz.md`](penz.md).
> **2026-11-20 — reviewed after Boop B6 Évad S1 (`mezo-r36n9.16`, no language-layer change).** Six `SEASON_*` error keys in both bundles (`SEASON_REQUIRED`, `SEASON_PREVIEW_STALE`, `SEASON_NOT_EDITABLE`, `SEASON_ACTIVE_EXISTS`, `SEASON_PROFILE_REQUIRED`, `SEASON_BLOCK_DAYS_LOCKED` — replaced 2026-11-25 by `SEASON_BLOCK_NEEDS_GYM_DAY`, `mezo-r36n9.122`) and the `mezo.season.mesocycle-gate.*` block in `application.yml`; the season's own Hungarian copy (warnings, *Ehhez ezt kell tenned*) is server-built Hungarian like the other Boop surfaces. See [`season.md`](season.md).

> **2026-11-20 — reviewed after Boop Pénz L6 (`mezo-r36n9.104`, no language-layer change).** Six `PENZ_*` error keys in both bundles (`PENZ_HOLDING_NOT_FOUND`, `PENZ_INVEST_TXN_NOT_FOUND`, `PENZ_HOLDING_EVENT_NOT_FOUND`, `PENZ_SYMBOL_UNKNOWN`, `PENZ_SELL_EXCEEDS_POSITION`, `PENZ_DIGEST_REFRESH_LIMITED` — see [`penz.md`](penz.md) §4.2) and the `mezo.penz.news.*` / `penz-news-job` switches in `application.yml`. **Known gap, same as B4's:** the daily news digest is Hungarian-only — the model is told to write Hungarian and the fallback copy (`DigestFallbackCopy`) and effect notes are Java literals, not `UserMessages` keys; acceptable only because the sole consumer is the Hungarian-only native app. The bundle count line below was corrected to 311 keys each.

> **2026-11-20 — reviewed after the train default style (`mezo-r36n9.115`, no language-layer change).** Only the `mezo.meso-plan.default-training-style` key and the per-class reserves of `mezo.train.style.styles` were added to `application.yml`; no language mechanism or message bundle changed (re-checked after the config comment edit).

> **2026-11-19 — reviewed after T3 (`mezo-r36n9.81`, no language-layer change).** The train technique planner added only its `mezo.train.technique.planner` block to `application.yml`; no language mechanism or message bundle changed.

> **2026-11-18 — `mezo-r36n9.78` (no language change).** Four new error keys in `messages_hu`/`messages_en` (train, volume engine v2 S3, both bundles in parity): `TRAIN_MESO_NOT_FOUND` (404 on `GET …/week-proposals`), `TRAIN_WEEK_PROPOSAL_NOT_FOUND` (404), `TRAIN_WEEK_PROPOSAL_CLOSED` (409) and `TRAIN_WEEK_PROPOSAL_DECISION_INVALID` (400) on the decisions endpoint. The proposal's reason codes are enum values; their Hungarian wording is the client's. The bundle mechanics below are unchanged.
> **2026-11-18 — `mezo-r36n9.77` (no language change).** Two new error keys `TRAIN_SPORT_GROUP_INVALID` and `TRAIN_MESO_PHASE_CURVE_LENGTH` in `messages_hu`/`messages_en` (train, S2); the bundle mechanics below are unchanged.

> **2026-11-19 — `mezo-r36n9.63` (new server sentences, no mechanism change).** Seven keys in both `messages_hu` and `messages_en`: `RECIPE_COOKED_DEFAULT_NAME` („Főztöm" / "My dish" — the draft's name when none was said, rendered through `UserMessages` in the account's language), `RECIPE_COOKED_LLM_UNAVAILABLE`, `RECIPE_COOKED_EXTRACT_FAILED`, `PANTRY_QUICK_ADD_NAME_TAKEN`, `PANTRY_QUICK_ADD_ESTIMATE_FAILED`, `PANTRY_QUICK_ADD_LLM_UNAVAILABLE`, `PANTRY_CATALOG_BARCODE_TAKEN`. The three new prompts (the „Ezt főztem" read and pick, the quick-add estimate) are English instruction text that returns data only — nothing they produce is shown as prose. A pantry food's score breakdown reuses the existing `FUEL_SCORE_*` keys, rendered on read. See [`recipe.md`](recipe.md) §9 and [`pantry.md`](pantry.md) §4.

> **2026-11-18 — `mezo-r36n9.80` (no language change).** New train error keys in `messages_hu`/`messages_en` (`TRAIN_TECHNIQUE_NOT_STABLE`, `…_NOT_LENGTHENED`, `…_ON_CHALLENGE`, `…_TWO_CHALLENGES`, `TRAIN_TECHNIQUES_DISABLED`, `TRAIN_SET_LEGS_NEED_TECHNIQUE`, `TRAIN_SET_LEG_KIND_MISMATCH`, `TRAIN_SET_LEGS_TOO_MANY`, `TRAIN_SET_LEG_VALUE_INVALID`, and after the final review `TRAIN_RUN_NOT_EDITABLE`, `TRAIN_SET_TECHNIQUE_ON_WARMUP`); mechanics unchanged (re-verified after the S3 merge). See [`train.md`](train.md) §4 *Intensity techniques*.
> **2026-11-19 — reviewed after `mezo-r36n9.66` (reasoned swap):** `backend/src/main/resources` gained three Liquibase changesets, the catalogue JSON attributes and `mezo.train.substitute.*` in `application.yml`; no message-bundle key changed. The swap's reason sentences are fixed Hungarian phrases rendered server-side by `SubstituteReason` (the phone app is Hungarian-only), not bundle keys.

> **2026-11-17 — reviewed after `mezo-l5lvh`:** the change under `backend/src/main/resources` only switched on `server.compression` in `application.yml`; no message-bundle key and no user-facing string changed. Same day, `mezo-7ahl8` added one more non-language key there (`mezo.proactive.feed.lazy-retry-minutes`).

> **2026-11-16 — the pantry allergen baseline (`mezo-r36n9.48`) added no translatable text.** Its derivation and its two boot-time backfills live in Java and log in Hungarian only; no message-bundle key, no new user-facing string. Recorded here because the change touched `backend/src/main/resources` (a new Liquibase changeset), not the bundles.

# Language — Feature Documentation

> **Change 2026-12-14 (App Store purchases, `mezo-r36n9.458` Task 10):** message key `CREDIT_APPLE_UNVERIFIED` (hu + en). See [credit](credit.md).

> **Change 2026-12-14 (paid tiers + credit, `mezo-r36n9.458`):** new message keys for the credit 402 refusals and `COMPANION_MESSAGE_NOT_FOUND` (hu + en). See [credit](credit.md).

> **2026-12-09 — reviewed after Boop „Az egy AI” slice 1 (`mezo-r36n9.18`, no mechanism change).** One new error key in both bundles (parity kept): `COMPANION_DAILY_CONVERSATION`. The new prompts (follow-ups, tone line) are Hungarian like every Boop prompt and follow the output-language directive unchanged.

> **2026-12-08 — two meal-draft job messages (`mezo-r36n9.303`).** `MEAL_DRAFT_JOB_NOT_FOUND` and `MEAL_AI_DRAFT_FAILED` added in Hungarian and English; the draft-ready push text („Kész a(z) <slot> naplózása”) is Hungarian-only, like the other Boop notifications.

> **2026-11-19 — Boop Pénz L4 (`mezo-r36n9.102`, no language-layer change).** Seventeen `PENZ_*` error codes (incl. `PENZ_CURRENCY_MISMATCH` and `PENZ_CLIENT_REF_CONFLICT` from the review round) were added to both `messages_hu.properties` and `messages_en.properties` (see [`penz.md`](penz.md) §4.2); the SMS ingest's principal carries the key owner, so the message language resolves as for a JWT user.

> **2026-11-19 — `mezo-r36n9.98` (no language-layer change).** The `TRAIN_TECHNIQUE_ON_CHALLENGE` key was removed from `messages_hu`/`messages_en` (a technique and the challenge may now share an exercise); no mechanism changed.

> **2026-11-19 — reviewed after T4 (`mezo-r36n9.82`, no language-layer change).** Only the `mezo.feature.technique-ai.enabled` switch was added to `application.yml`; the AI's Hungarian prompt lives in the adapter, not in a message bundle.

> **2026-11-13 — Boop B4 Étel (`mezo-r36n9.14`): the meal coach's wording changed, and some new server sentences are Hungarian-only.** (1) **Prompt wording (`MealCoachService.SYSTEM_PROMPT`).** The old absolute ban — "SOHA ne diagnosztizálj és ne nevezz meg ételérzékenységet" — is gone: the coach may now **name a sensitivity the owner has himself recorded** (`GET/PUT /api/sensitivity`, [`pantry.md`](pantry.md)). The person block carries an "ÉRZÉKENYSÉGEK" list built by `MealCoachPrompt` from `PersonContext.sensitivity` (`key · level · note` lines; "ÉRZÉKENYSÉGEK: nincs rögzítve" when the profile is empty, "nincs adat" when it could not be read), and the naming rule is: only items on that list, under the name and at the level the owner recorded, **never** a guess about composition, never "free of" / "mentes" (the data model cannot say it), and never a diagnosis. The digestion bullet closes the causal door in both directions: the coach may mention heavier, fattier items but "SOHA ne diagnosztizálj, és egy panaszt SOHA ne tulajdoníts egyetlen tételnek vagy érzékenységnek sem" — see [`character.md`](character.md) for the paired disclaimer. A second, optional cue: **FELDOLGOZOTTSÁG** — only when `MealCoachPrompt.processedDominates` says NOVA 3 + NOVA 4 carry more than half the plate's kcal (scaled by the share of the plate the NOVA dimension covers; exactly 50 % is silent; gated on the owner's NOVA rule being on) does the prompt tell the model to write **at most one quiet sentence**, no advice and no verdict, scoped to tagline / summary / improve (the NOVA dimension note is exempt). The numbers are never the model's; the sentence is prose from a cue. `MealCoachService.SYSTEM_PROMPT_NEUTRAL` (the English-account variant) inherits both rules through its `.replace` derivation — pinned by `MealCoachPromptTest.neutralVariantKeepsTheSameRule`. (2) **New message keys** `RECIPE_IMPORT_LLM_UNAVAILABLE`, `RECIPE_IMPORT_EXTRACT_FAILED`, `RECIPE_IMPORT_FETCH_UNAVAILABLE` in both bundles. (3) **Known gap — Hungarian-only server words.** The day plan's window labels (`WindowPlacer`: "Reggeli", "Tízórai", …), the plan's suggestion/tip sentences and the sensitivity verdict's "nincs adat" warning text are Java literals, **not** `UserMessages` keys, so an English account still receives Hungarian from `GET /api/fuel/plan/{date}` and the verdicts; this is acceptable only because the sole consumer is the Hungarian-only native app. A web or English consumer must first move them into the bundles (pattern: *Server-written sentences* below).

> **2026-11-12 — reviewed after Boop B3 (`mezo-r36n9.13`).** No language-switch change; B3 adds two backend message keys (`DAY_CLOSE_NOT_FOUND`, `DAY_CLOSE_LINE_UNAVAILABLE`) to `messages_{hu,en}.properties`. Boop's own copy is Hungarian-only.

> **2026-11-11 — Config-only touch (Boop B0, `mezo-lb2yb`).** `application.yml` gained memory-embedding provider/generation keys and retriever timing keys; nothing language-related changed. See [`companion.md`](companion.md).

> **2026-11-10 — Boop S3 (`mezo-r36n9.7`).** Two more server sentences in both bundles: `BOOP_REGENERATE_LIMIT_REACHED` and `BOOP_NO_PLANNED_SESSION`. The Boop brief itself is written in Hungarian by the companion LLM (see [`boop-ios.md`](boop-ios.md)). Re-verified after the final-review fixes: the only resources change was the `mezo.boop.llm-timeout` tunable in `application.yml`; no message bundle or language behaviour changed.

> One-line: the app speaks Hungarian (source, default) and English (second). The choice is stored with the account (`app_user.language`), switched in Settings → Nyelv, and drives the client message catalog, the date/number formats, the server-written error sentences and the language of every LLM answer. **Status: ✅ the mechanism is done (slice N1, `mezo-n4wf5.11`, 2026-10-11); 🔶 coverage is partial** — the frame, the Folyadék kit, the Settings pages and, since slice F5 (`mezo-n4wf5.5`, 2026-10-12), the whole **Fuel** domain (client catalogs and the server-written Fuel sentences) are bilingual; every other screen still shows Hungarian in English mode until its slice (N2 Nap/Edzés/Edzés közben, F6–F8 the rest, N3 the prompts and catalogs, F9 the full audit). This is a *platform* feature — no route of its own; its one control is the Nyelv block on `/settings/general`.

---

## 1. Summary

Owner decision 2026-10-11: the app must be usable in English; Hungarian stays. N1 built what every later slice stands on, and nothing else:

- **A stored preference** — `app_user.language` (`hu` | `en`), `MeResponse.language`, `PUT /api/auth/me/language`, `RegisterRequest.language`.
- **A typed client catalog, no library** — `frontend/src/shared/i18n`: Hungarian is the source object, English is typed `Shape<typeof hu>`, so a missing or mis-shaped English entry is a compile error.
- **A switch without a reload** — `LanguageProvider` aligns the store with the account and remounts nothing; `LanguageBoundary`, inside each shell just above the routed screens, remounts the screens (the title bar, top tabs, page and bottom bar) while everything with app-root lifetime (splash, toasts, ceremony / tutorial / arrival providers, theme, router) stays mounted.
- **One formatting module** — `shared/lib/format.ts` (`hu-HU` / `en-GB`), with a ratchet that stops new hand-rolled formats.
- **Server sentences in the user's language** — two message bundles, `UserMessages`, `Accept-Language` for requests with no account.
- **The LLM answers in the user's language** — an output-language directive appended to the system prompt of every call that a person reads.
- **Six guards** that keep all of this from rotting.

Owner decisions (spec §2, 2026-10-11, not to be re-litigated): history is never translated; a new account takes the device language (Hungarian device → `hu`, anything else → `en`) and existing accounts stay `hu`; English names are Today · Training · Fuel · Mezo · Me and Sleep · Movement · Food · Mood · Mezo · Skeptic; built-in catalogs (exercises, habits, quests, titles, pantry) are translated in N3 and user-created items stay as written; units do not change (kg, km, 24-hour clock); the Settings note „Az angol változat készül, egyes oldalak még magyarul jelennek meg." / "English is in progress — some pages still appear in Hungarian." stays until F9.

Driving design: [`docs/superpowers/specs/2026-10-11-nyelv-alap-design.md`](../superpowers/specs/2026-10-11-nyelv-alap-design.md) (the authority on the mechanism; §4 is the design, §4.7 the guards); plan [`docs/superpowers/plans/2026-10-11-nyelv-alap.md`](../superpowers/plans/2026-10-11-nyelv-alap.md). English copy rules: [style bible §2.5](../design_2.0/2026-10-09-folyadek-style-bible.md). Driver skill: `.claude/skills/folyadek/SKILL.md` (*Language*).

| Layer | State |
|---|---|
| Backend: preference, bundles, `UserMessages`, LLM directive | ✅ |
| FE core: store, catalog, provider, formatting, guards | ✅ |
| FE coverage: frame (title bar, tabs, bottom bar, splash, return bar), kit strings, Settings | ✅ |
| FE coverage: Nap, Edzés, Edzés közben | ⬜ Hungarian in English mode — N2 |
| FE coverage: Fuel (all nine areas, the Fuel settings pages, the server-written Fuel sentences) | ✅ F5 (`mezo-n4wf5.5`) — leftovers listed in §9 |
| FE coverage: Én, Mezo, overlays, login | ⬜ F6–F8, bilingual from their first line |
| Prompts, team voice, notifications, built-in catalogs | ⬜ N3 |
| Train style (T1, `mezo-r36n9.79`): the engine's Hungarian rationales (`Új tartomány …`) and the weekly-audit reason `megállt a fejlődés`, the master catalog's new attributes | ⬜ server-written Hungarian only, like the other engine sentences — N3 |
| Mock mode | ✅ the mock account's language follows the device cache |

---

## 2. User-facing behavior

- **Settings → Beállítások (`/settings/general`) → first section „Nyelv" / "Language".** Two buttons, *Magyar* and *English* (`aria-pressed`, ≥ 44 px, one row at 320 px), a one-sentence body and the „in progress" note (both in the language that is active). Pressing the other language changes the whole app at once, with no reload and without losing the URL or the query cache. Pressing the current one does nothing. The choice survives a restart and a second device (stored with the account); if the save fails the app returns to the previous language and then shows the save-failed toast, in that previous language. Two quick taps (Magyar → English → Magyar) end on the last choice, whatever order the server answers in.
- **First start.** A fresh device with no cache resolves from `navigator.language` (starts with `hu` → Hungarian, else English). The login and register screens read the same value; registration sends it, so a new account starts in the language its first screen was in.
- **What is English today:** the title bar (labels, notification panel and its day headings), the top tabs, the bottom bar, the splash, the floating „back to your workout" bar, the kit's own strings (Back, Close, Cancel, Loading…, Retry, steppers), the team field names, the frame date, every Settings page, **every Fuel route, sheet and state** (Mai, the log flow and the meal ceremony, meal detail and the score pages, Tanulás and its sheets, Kiegészítők / Protokoll / the add wizard / Gyógyszer, Trendek, Konyha / Kamra, Receptek / recipe / editor / Műhely, Fuel settings and the meal windows — with the server-written Fuel sentences: score envelope, placement reasons, pantry suggestion reasons, workshop replies), the frame-level server errors (`AUTH_*`, `VALIDATION_*`, `RESOURCE_NOT_FOUND`, `INTERNAL_ERROR`, `METHOD_NOT_ALLOWED`, account settings) and every new LLM answer.
- **What stays Hungarian in English mode (known, by design until its slice):** all other screens (Nap, Edzés, Én, Mezo, the overlays, login); the `PAGE_INDEX` labels of pages without an English name (27 routes have one after F5 — the Settings pages and eleven Fuel sub-pages; the rest fall back to the Hungarian label) and every page-index hint; the goal settings page, the gym / sport / biometric / sleep-goal / change-password sheets and the learned-profile card; server-provided text (assembled context, what the user wrote); everything already stored (old AI messages, memories, summaries, journal, meal and exercise names). The Fuel-specific leftovers after F5 are listed in §9.
- **Formats.** English dates are day-first with the month written out and no ordinal („Wednesday, 7 October", „2 Nov"), the 24-hour clock, metric units, `.` decimal and `,` thousands; Hungarian is unchanged word for word.

---

## 3. Architecture & data flow

### Resolution order — who writes what

```
account (me.language)  →  device cache (localStorage 'mezo-lang')  →  device language (navigator.language)
```

| Source | Written by | Read by |
|---|---|---|
| Account `app_user.language` | `PUT /api/auth/me/language` (targeted `@Modifying` update, never a whole-entity save); registration | `GET /api/auth/me` → `useMe()` → `LanguageProvider` |
| Device cache `mezo-lang` | `setLang()` (a switch), `announceLang()` (whenever the account value is known, also when it already equals the store) | `resolveInitialLang()` at module load, the login/register screens, everything outside the query provider, the mock account |
| Device language | the browser | `deviceLang()` only when the cache is empty or garbage |

The store (`lang.ts`) is a module-level value with subscribers (`useSyncExternalStore`), so code outside React (`m()`, `format.ts`, label maps) reads the same language as components. `<html lang>` follows it. `src/test/setup.ts` pins `hu` before every test (jsdom reports `en-US`).

### The switch

```
Nyelv button → useLanguageSetting().setLanguage(next)            data/auth/languageHooks.ts
  onMutate (synchronous): cancel in-flight `me` reads; remember the rollback point (first write of a chain only);
                          patch cached `me.language`; setLang(next) → store + device cache + <html lang>
  mutationFn: PUT /api/auth/me/language  (mock mode: resolves locally, nothing fetched)   — serialised: scope { id: 'language' }
  onSuccess: the rollback point moves to what the server confirmed; only the NEWEST write may cache the server's `me`
  onError:   only the newest write acts: restore `me` and setLang(rollback point), THEN emitSaveFailedToast(error)
→ the store notifies → LanguageBoundary remounts the screens (below)
```

- **Everything is in mutation-level options** because the caller unmounts mid-mutation (the boundary remounts the screen that holds the button); per-call callbacks would never run.
- **Quick double switches.** Writes are serialised (`scope`), so the server sees them in tap order. `latest` (a module counter) names the newest write: a response to an older tap is confirmed silently and never flips the app back. `base` (module state, not component state, because every tap gets a fresh hook instance) is the rollback point of the whole chain: taken when the first write starts, moved forward by every write the server confirms. If both fail the app returns to where the chain began; if the first lands and the second fails it returns to what the server holds.
- **The failed-switch toast is emitted by the hook, after the rollback.** The default mutation-error toast (`QueryProvider`'s mutation cache) fires before any `onError`, i.e. in the language the user just left. This mutation therefore opts out with `meta: { ownErrorToast: true }` (`OWN_ERROR_TOAST`) and calls `emitSaveFailedToast(error)` (`data/_client/saveFailedToast.ts`) itself once the store is back, so the words are in the language the app now shows. The toast host (`ToastProvider`) is above the boundary and survives the switch; a toast keeps the words it was emitted with.

### `LanguageProvider` — the contract

Mounted in `AppProviders` (`app/providers/AppProviders.tsx`, the one provider stack `main.tsx` renders; tests mount the same component) inside `QueryProvider`, above `ThemeProvider`, the splash, the router and `Suspense` (`ErrorBoundary` is outside it and builds its fallback lazily, so it reads the language when it crashes). It **only aligns the language store with the account and remounts nothing**:

- **Store aligned before children render.** When the account language is already known at render (cached `me`, mock `initialData`), the provider writes it to the store *during render* (`alignLang`, silent — no subscriber is notified mid-render) and announces it from an effect (`announceLang`: device cache, `<html lang>`, subscribers). The first paint is already right. Without this the store starts on the device language, the account value flips it a moment later, and the whole tree mounts twice. The device cache is written whenever the account language is known, also when it already equals the store.
- Signing out keeps the last language, so the login screen stays in the language last used.

### `LanguageBoundary` — the remount, and what lives on either side

The remount exists because some code reads the catalog with the non-hook `m()` (label maps, logic files, values captured in state) and cannot re-render by itself. `LanguageBoundary` (`shared/i18n/LanguageBoundary.tsx`) is mounted in `AppLayout` and `AdminLayout`, around the title bar / top tabs / routed page / bottom bar / floating layers. It is **two-phase**: on a change it first commits its children as unmounted (`null`), then a layout effect mounts the new tree under `<Fragment key={lang}>` (no painted blank frame). **Why two phases:** fourteen source files create a portal whose target is resolved *during render* with `document.querySelector('.phone-screen') ?? document.body`. With a plain keyed remount the new tree's render runs while the old nodes are still in the DOM, so a target inside the old tree is found and the portal's content lands in a detached node (Fuel settings' save bar disappeared). With two phases the new tree renders against a DOM without the old nodes, like a cold start; and because `.phone-screen` itself sits above the boundary and stays mounted, the lookup finds the LIVE node. Cost: one extra synchronous commit per switch.

The boundary used to sit at the app root. That reset everything with app-root lifetime on every switch: the startup splash replayed (three seconds, the app inert) and a toast that was just shown was wiped. Placing it just above the routed screens fixed that; the reviewed list is the header comment of `LanguageBoundary.tsx`.

| Above the boundary — survives a switch | Below the boundary — remounted |
|---|---|
| `QueryProvider` / `AuthGate` (query cache, session) | `MezoThreadProvider` (its state is in localStorage, re-read on mount) |
| `LanguageProvider` (account sync) | `FrameProvider` (the mounted page re-registers title / back) |
| `ThemeProvider`, `CircadianTheme`, `PhoneFrame` / `.phone-screen`, `ClaySprites` | `ScreenContent` (remembered scroll offsets — a switch lands at the top) |
| `StartupSplash` (its intro plays once) | `TitleBar`, `TopTabs`, the routed page (`Outlet`), `BottomBar`, `QuickLogFab`, `FloatingReturnLayer` |
| the router and the Suspense fallback | the admin rail and the admin page |
| `AppLayout` itself (once-per-session effects: schedule snapshot, screen telemetry) | |
| `ToastProvider` (visible toasts are state) | |
| `ArrivalProvider`, `MealCeremonyProvider`, `LevelUpProvider`, `TutorialProvider` (refs / open ceremony / once-per-session guards) | |
| `AdminLayout`'s `ToastProvider`, `ArrivalProvider` and owner check | |

**Authoring rule.** Whatever sits ABOVE the boundary renders its words through `useM()` / `useLang()` (hooks), because nothing remounts it — the splash label, the toast close label, the auth pages and the Suspense fallback do. The non-hook `m()` is safe only BELOW the boundary, or in code called at render of a component that subscribes. Before moving or adding a provider, check which side its state belongs on: anything that must live through a switch goes above, and a component below the boundary must be fine being unmounted mid-gesture.

### Message catalog

```
frontend/src/shared/i18n/messages/<area>.hu.ts   the SOURCE: a nested plain object, string or function leaves
frontend/src/shared/i18n/messages/<area>.en.ts   export const xEn: Shape<typeof xHu> = { … }
frontend/src/shared/i18n/messages/index.ts       registers each area in `catalogs: Record<Lang, Messages>`
```

- **Leaves** are strings or functions for slots: `decrease: (who: string) => \`${who} csökkentése\``. `Shape<T>` widens string leaves to `string` and keeps function parameter lists, so a missing key, a wrong leaf kind or a wrong arity does not compile.
- **One sentence = one message with slots.** Never concatenate halves; word order differs between the languages.
- **Plurals:** `plural(n, { one, other })` (`plural.ts`) picks the form with `Intl.PluralRules` of the current language. Use it inside a function leaf: `setsDone: (n) => \`${n} ${plural(n, { one: 'set', other: 'sets' })} done\``.
- **Areas today:** `frame` (title bar, tabs, bottom bar, splash, return bar, page names, crash/loading, the shared `DatePicker`'s words), `kit` (the Folyadék kit's own strings), `settings` (nine page sections + `general`, `notifications`, `language`), and Fuel's eleven: `fuelKozos` (`fuel-kozos`, the words of the Fuel-shared pieces), `fuelLogika` (`fuel-logika`, the label maps and sentence builders of the logic files) and one per build area — `fuelMai`, `fuelLog`, `fuelEtkezes`, `fuelTanulas`, `fuelKieg`, `fuelTrendek`, `fuelKamra`, `fuelRecept`, `fuelBeallitas` (file `fuel-<area>.{hu,en}.ts`). The layout rule is in §7.
- **Reading:** `useM()` in a component (re-renders on a switch), `m()` anywhere else (label maps, logic files, `navModel`). Both return the current language's catalog and never throw.

### `useM()` vs `m()` — and the cache-key rule

`m()` is a plain read: it does not re-render anything. It is correct inside a function that runs at render or event time (it will see the language of that moment) and wrong in a module-level constant (evaluated once at import). The rule that follows:

> **No translated text is cached without the language in the cache key.** A `useMemo`, a `useState` initialiser, a `useRef`, a module constant or a query-selected value that holds *text* must either list the language in its dependencies/key or hold *data* (ids, numbers, `{ sent, attempted }`) and build the sentence at render time.

The boundary's remount hides this today — it resets every memo below it — but it is the contract: two reviewed bugs (`useDayOrbFill` label and the title bar's notification day headings) memoised translated text with the language missing from the deps and would have gone stale the day the remount is narrowed (and anything above the boundary is not reset at all). Module-level label maps (`navModel.DOMAINS` labels, `MEMBER_LABEL`, `PUSH_ERROR_COPY`, `WEEKDAY_HU`) are turned into lookup functions that read `m()` when called (`domainName`, `tabLabel`, `tabTitle`, `pageLabel`, `memberLabel`, `memberMeta`). `DOMAINS` itself keeps the Hungarian values as **source ids** (tests, `pageIndex` and the leltár key on them); only display goes through the lookups.

### Formatting — `shared/lib/format.ts`

The locale is **always the app language** (`locale()` → `hu-HU` | `en-GB`), never the device. `fmtDate(d, style)` (`weekdayLong | weekdayShort | monthDay | monthDayWeekday | full | frame`, plus the Folyadék styles below), `fmtClock`, `fmtDateTime`, `fmtRange`, `fmtNum`, `fmtFixed`, `fmtGrouped`, `fmtInt`, `isoDay` (machine format, not display; built from the date's own local year / month / day, never from a cached `Intl` formatter, which would keep the time zone of its first use). Hungarian keeps the hand-rolled strings the app always showed (verified characterisation tests); English is built from `Intl.DateTimeFormat('en-GB')` parts (day first, no ordinal, no dots). Display `Intl` formatters are cached per locale + options. A date-only string (`'2026-10-07'`) is read by its parts, never parsed as UTC, so it is the 7th in every time zone (the time-zone test runs the module in several zones and was shown red against `new Date(d)`).

**The Folyadék styles (added by F5, `mezo-n4wf5.5`).** The prototype prints dates in a lower-case, dotted Hungarian form the six original styles do not have; nine areas each reported the same gaps and the styles were added centrally. They are built from the date's own fields and name tables — no `Intl` formatter, so nothing can keep a stale time zone:

| Signature | Hungarian | English |
|---|---|---|
| `fmtDate(d, 'short')` | „okt. 7." | "7 Oct" |
| `fmtDate(d, 'long')` | „október 7." | "7 October" |
| `fmtDate(d, 'shortWeekday')` | „Sze, okt. 7." | "Wed, 7 Oct" |
| `fmtDate(d, 'longWeekday')` | „szerda, október 7." | "Wednesday, 7 October" |
| `fmtDate(d, 'weekdayLower')` | „szerda" | "Wednesday" |
| `fmtDate(d, 'weekdayCompact')` | „Sze" (V · H · K · Sze · Cs · P · Szo) | "Wed" |
| `fmtDate(d, 'weekdayLetter')` | „S" (first letter of the compact form) | "W" |
| `fmtDate(d, 'monthYear')` | „2026. október" | "October 2026" |
| `fmtClock(input: Date \| string): string` | „09:14" | "09:14" |
| `fmtDateTime(input: Date \| string): string` | „máj. 20. · 09:14" | "20 May · 09:14" |
| `fmtRange(start: Date \| string, end: Date \| string): string` | „okt. 5–11." · „szept. 28. – okt. 4." | "5–11 Oct" · "28 Sep – 4 Oct" |
| `fmtFixed(v: number, digits: 1 \| 2 \| 3 = 1): string` | „5,0" | "5.0" |

`fmtClock` prints a zone-less wall clock (`2026-05-20T09:14:00`, what the server sends for a logged time) with its own digits, and an instant with a zone in the zone the device is in now, read from the `Date`'s local fields. `fmtFixed` keeps the zero fraction (`fmtNum` drops it: a score of 5,0 must not print „5"), uses the Unicode minus and never prints a minus on a value that rounds to zero. Tests: `shared/lib/format.f5.test.ts` (both languages, the time-zone cases included).

`shared/lib/dates.ts` and `huNum.ts` keep their exported names and delegate to `format.ts`, so their ~300 importers follow the language without edits. The Hungarian grammar helpers (`huFrom`, `huArticle`, `article`, `azA`, `outOf`) have an English branch that returns the plain form („the", „of 5"); sentences built on them are rewritten as messages by the slice that owns the screen.

**Import rule.** The leaf utilities `format.ts`, `dates.ts`, `huNum.ts` and `huText.ts` (hundreds of importers) import the store and the plural rule from `@/shared/i18n/lang` / `@/shared/i18n/plural`, never from the `@/shared/i18n` barrel: the barrel re-exports `LanguageProvider`, which would drag the auth data hooks and react-query in behind every formatter. `shared/lib/i18nLeafImports.guard.test.ts` enforces it.

**What does not change with the language:** kg, km, cm, the 24-hour clock, machine formats (`isoDay`, wire dates), ids and enum values.

**Ratchet.** `format.ratchet.test.ts` scans non-test sources for `hu-HU`, `toLocale(Date|Time)?String(` and `new Intl.` outside `format.ts`; the files that still do are in a sorted allowlist that may only shrink (train, insights, character, me, today, admin). A slice that converts a file removes its line; **after F5 no file under `features/fuel/` or `data/fuel/` is on the list** — the local helpers the builders had to write for missing styles (`fixed1`, `dec`, `fmtAmount`, hand-padded clocks, a catalog key holding the decimal mark) were replaced by the styles above and deleted.

### Server side

```
request → (JWT) → LlmActorContext.capture()  ──►  UserLanguage.of(userId)  ──►  'hu' | 'en'
                                                         ▲ app_user.language, unknown/missing → 'hu'
UserMessages.text(key, args…) → MessageSource (messages_hu / messages_en) → text
```

- **`UserLanguage`** (`feature/auth/service`): `of(userId)`, `current()` (through `LlmActorContext.capture()`, the same actor resolution the LLM audit uses, so request, SSE and cron threads all work without signature changes), `normalize(raw)`, `DEFAULT = "hu"`, `SUPPORTED`. It takes a user id and never reads `CurrentUser`, so it is safe on a cron or a pool thread that re-bound an actor.
- **Bundles.** `messages_hu.properties` and `messages_en.properties`, 332 keys each (2026-11-21); there is **no** base `messages.properties` — Hungarian is a bundle like English and the host locale must never pick a language. `MessageSourceConfiguration` declares the `MessageSource` bean (`ResourceBundleMessageSource`, UTF-8, `fallbackToSystemLocale=false`); `spring.messages.*` would stay inert without a base bundle. `MessageBundleParityTest` fails on a key present in one bundle only. Boop S2 (`mezo-r36n9.2`, 2026-11-10) added `WEARABLE_BATCH_TOO_LARGE` to both bundles. (The later `mezo-6byhm` change under `backend/src/main/resources` only renamed database constraints — no message keys.)
- **`UserMessages`** (`techcore/message`): `text(key, args…)` resolves with the acting account's language; with no account (login, register, a missing token) it takes the first two letters of the `Accept-Language` header, which the client sends on every request and SSE call (`data/_client/api.ts`); else Hungarian. If loading the account fails (the database is the failure being reported) it falls back to Hungarian rather than mask the error. `GlobalExceptionHandler` resolves every `SystemMessage` through it.
- **The stable `code` stays the contract.** Where the client maps codes to its own copy (`authErrorText.ts`) it keeps doing so — through the catalog now.
- **Pattern for domain sentences** (first applied by Fuel, slice F5 — see the subsection below): a rule-based sentence a service produces is a bundle key with arguments rendered by `UserMessages`. Text that is **persisted** (feed rows, push bodies, summaries, a meal's score envelope, a stack item's placement reason) is rendered once, in the user's language at that moment, and stays as written; it is never re-translated on a later switch.
- **Formerly English server messages are Hungarian in Hungarian mode now** (`INTERNAL_ERROR`, `AUTH_LOGIN_INVALID_CREDENTIALS`, …): an English sentence shown to a Hungarian user was a defect, not a parity target. "Gentle mode" is the provisional English of „kímélő mód" in the `TRAIN_RECOVERY_*` keys until N2 settles the term.

### Server-written sentences: the pattern (set by Fuel, `mezo-n4wf5.5`)

A service that writes a word a person reads injects `UserMessages` and renders a bundle key. Nothing else — no language parameter on method signatures, no second code path.

```java
// PlacementRules: the rule table carries KEYS, not sentences
new Rule(List.of("kreatin", "creatine"), "wake", null,
    "FUEL_PLACEMENT_REASON_CREATINE", "FUEL_PLACEMENT_HINT_CREATINE")

// PlacementEngine: rendered where the sentence is produced
return new Placement(rule.slotKey(), "rule", messages.text(rule.reasonKey()), rule.restDayFallback());
```

```properties
# messages_hu.properties — the former literal, byte for byte
FUEL_PLACEMENT_REASON_CREATINE=Kreatin ébredés után vízben — étkezéstől független, a napi konzisztencia számít.
# messages_en.properties — written, not converted
FUEL_PLACEMENT_REASON_CREATINE=Creatine in water after waking. It does not depend on meals; taking it every day is what counts.
```

The five rules:

1. **Numbers go in as strings.** `MessageFormat` groups and localises a `Number` ("3 100", "3,100"); a caller formats (`Long.toString`, `String.format(Locale.ROOT, "%.1f", …)`) and passes text, so the Hungarian output is exactly what `String.format` used to print. Units that are not language (`kcal`, `g`, `kcal/100g`) may stay in code.
2. **One message per sentence.** Where the old code glued two halves (`"%s · %s"` with a variant on each side), each combination is its own key (`FUEL_SCORE_WHO_TEXT`, `…_SUGAR_ONLY`, `…_SALT_ONLY`; the four `FUEL_SCORE_MACRO_ORIGIN_*`). A plural that differs in English is a second key (`FUEL_SCORE_PLANT_TEXT_ONE`); Hungarian repeats its one form. A slot may hold a *name* (a slot label, an item name), never half a sentence.
3. **Many texts, one lookup.** A composer that renders a whole envelope takes `messages.pinned()` once and renders everything through it (`MealScoringService` — ~40 texts per score, one account lookup).
4. **No request behind the thread → bind the owner.** `UserMessages` (and the LLM directive) resolve the language from `LlmActorContext`. A backfill or an `@Async` listener has no principal: wrap the write in `LlmActorContext.runAs(ownerId, …)` (`MealService.rescore`, `MealCoachEagerListener`), otherwise an English account gets Hungarian text.
5. **Pure services stay unit-testable.** `UserMessages.fixed("hu" | "en")` is a renderer with no account or request behind it: `new MealScoringService(props, targets, UserMessages.fixed("en"))`.

**An LLM prompt that demands Hungarian fights the directive.** Prompts stay Hungarian until N3, but a line such as „Válaszolj … magyarul" contradicts the appended English directive. Each such service keeps its prompt as a constant and derives a second one with only the language demands removed (`SYSTEM_PROMPT_NEUTRAL = SYSTEM_PROMPT.replace(…)`), chosen with `"hu".equals(messages.language())`. Hungarian accounts get the original constant (same instance, byte-identical); the prefix is unchanged, so the fake LLM's marker dispatch and the provider's prompt cache still hold; JSON keys keep their names even when they say `Hu` (`reasonHu`). A unit test per service asserts that the neutral prompt contains no „magyar" / "Hungarian" — a reworded prompt that no longer matches the `replace` fails there.

### The LLM directive

`OutputLanguageDirective.apply(prompt, language, slug)` (`feature/companion/llm`), called through `SpringAiCompanionLlm.withAdditions(...)`:

- **Hungarian → nothing.** The method returns the same instance, so every prompt is byte-identical: golden prompt tests, the fake LLM's `startsWith` dispatch and the OpenAI prompt-cache prefix are untouched.
- **English → a `[OUTPUT LANGUAGE]` block appended to the end** (never prepended): the instructions and data above are Hungarian; write every sentence a person reads in natural English; keep JSON keys, enum values, tool names, ids and fixed options exactly as specified; do not translate names or quoted user text.
- **Where it rides.** When the call has a turn context (the volatile second system message), the directive goes on the *turn context* so the cacheable system prefix stays untouched; otherwise on the system prompt. A provider's per-function instruction block (`feature-styles`, mezo-r36n9.534) is appended at the same point, just before the directive. It is applied exactly once per call, on the caller's thread, at the entry point that first receives the prompt — the result is both what is sent and what the audit row stores — and never by an overload that merely delegates (the 5-arg overloads, the OpenAI → Gemini media hand-off).
- **Exempt** by feature slug (`LlmCallContextHolder`): `embed_memory` (embeddings), `companion_recall` (the recall query embedding, rewriter and reranker, internal, never shown) and `admin_replay` (the admin dry-run replay re-runs the recall rewriter / reranker under its own slug with the *inspected user* as actor; without the exemption a replay for an English account would send a prompt production never sends and stop being a replay). The audio transcription overload (`complete(..., InlineAudio)`) is exempt by overload: a transcript is the user's own words. The slugs are the shared constants `LlmCallContext.FEATURE_EMBED_MEMORY` / `FEATURE_COMPANION_RECALL` / `FEATURE_ADMIN_REPLAY`, used by every call site and by `OutputLanguageDirective.EXEMPT_SLUGS`, so a renamed slug cannot silently drop out of the set. A call with no slug (null) is simply not exempt.
- **Known limit until N3:** prompts and the context fed to the model are Hungarian, so an English answer can drift back to Hungarian, especially in long chats with Hungarian history. N1 does not translate prompts.

### Mock mode

`mockMe.language` is a getter: the device cache `mezo-lang` if it holds `hu`/`en`, else `hu` — never `navigator.language`, so a fresh mock session and every unit test stay Hungarian. A layout spec loads any route in English by seeding `mezo-lang`. The mock switch resolves locally (pattern: `useAccountSettings`); mock data decides what a runtime pass can see, so a mock-mode English pass shows English only where the screen reads the catalog, never the server.

**The mock returns the real SHAPE (F5).** A mock seed that carries a ready-made display string („Máj 20 · 09:14" as `scrapedAt`, „tegnap 21:00" / „4 napja" as `lastLogged`, „Ma" as `createdDate`, a Hungarian suggestion reason) survives every catalog and shows Hungarian in English mock mode — and mock mode is what the owner's runtime pass and the layout specs look at. A mock field holds what the server sends for it (an ISO instant, an enum, a number, `null`) and the screen formats it through `format.ts` / the catalog; only text the server itself stores as prose (names, notes, stored AI sentences) stays a string in the seed.

---

## 4. Data model & API

- B7 K3 (day-adjustment ledger) needed no new message keys; it uses the five K1 keys below. Its only resources change is the `planned_skip` `KAPACITAS` reason migration.
- B7 K1 added five `CAPACITY_*` error keys (stale proposal, move onto an occupied day, move to another week, day already started, adjustment not undoable) to both `messages_hu.properties` and `messages_en.properties`; the K1 brief reason line is server-written Hungarian ([`capacity.md`](capacity.md)).

- **Table:** `app_user.language varchar(2) NOT NULL DEFAULT 'hu'`, `ck_app_user_language CHECK (language IN ('hu','en'))` — `backend/src/main/resources/db/changelog/1.1.0/script/202610111200_mezo-n4wf5.11_app_user_language.sql`. Every existing account is `hu`.
- **Contract:** [`api/feature/auth/auth.yml`](../../api/feature/auth/auth.yml) — `Language` enum (`hu` | `en`); `MeResponse.language` (required); `RegisterRequest.language` (optional, default `hu`); `PUT /api/auth/me/language` `{ language }` → `MeResponse` (400 `VALIDATION_INVALID_VALUE` for anything else). DTOs are generated.
- **Entity / repository:** `AppUserEntity.language`; `AppUserRepository.updateLanguage(id, language)` (targeted `@Modifying`, like `updateAccount`). `AuthService.updateLanguage` / `register` normalise through `UserLanguage.normalize`.
- **FE:** `authApi.updateLanguage`, `authApi.register` (always sends `language: getLang()`), `useLanguageSetting()` → `{ lang, setLanguage, pending }`; `Accept-Language` is set by `data/_client/api.ts` on `apiFetch` and `apiSse`.

---

## 5. Integrations

- **B1 touch-up (2026-11-11):** `backend/src/main/resources` gained B1 Liquibase changesets and the wearable calendar-day cap change; no message bundles or language resolution changed (verified).

- **Auth & account** ([`_platform-auth-security.md`](_platform-auth-security.md)). *Contract:* `me.language` is the account value of the resolution order; `LanguageProvider` is the only place that aligns the store with it (and it remounts nothing — `LanguageBoundary` does). Registration sends the resolved language.
- **Design system / kit** ([`_platform-design-system.md`](_platform-design-system.md)). *Contract:* the Folyadék kit's own strings (`kit` catalog), the frame (`frame` catalog) and `FrameProvider` titles read the catalog; a kit piece takes text as props and owns only its fixed words (Back, Close, …). `memberLabel` / `memberMeta` give the team field names.
- **Settings** ([`settings.md`](settings.md)). *Contract:* the Nyelv block is the one writer of the preference (`useLanguageSetting`); the Settings pages read the `settings` catalog.
- **Companion / every LLM call** ([`companion.md`](companion.md) §5.3). *Contract:* the `CompanionLlm` port adapter (`SpringAiCompanionLlm`) applies the directive from `UserLanguage.current()`; call sites change nothing.
- **Error contract** ([`_platform-api-backend.md`](_platform-api-backend.md)). *Contract:* `SystemMessage.code` is stable; `message` text follows the user's language through `UserMessages`.
- **Words are read on the screen before a slice ships.** F5's runtime pass rewrote 55 client sentences and aligned the server bundle with the client's words (a meal window is a „window", never a „slot"; salt has an „allowance"; stack zones are „Before / After training"). The server keeps the value prefixes `Pre-workout` / `Post-workout` in both languages because the client keys on them (`logic/mealContext.ts`). The frame's `TopTabs` brings the active tab into view — English tab names are longer than the row at 320 px.
- **Notifications** ([`_platform-notifications.md`](_platform-notifications.md)). Push and feed copy written server-side or by the client schedule writer is still Hungarian — N3. Persisted text is rendered once (see §3).
- **Docs / skills:** the `/folyadek` skill's *Language* section and the bible §2.5 (English copy) point here for the recipe.

---

## 6. How to use it (consume)

```tsx
import { useM, plural } from '@/shared/i18n'
import { fmtDate, fmtNum } from '@/shared/lib/format'

function SetsDone({ n, day }: { n: number; day: Date }) {
  const M = useM()                                   // re-renders on a switch
  return <p>{M.frame.returnBar.setsDone(n)} · {fmtDate(day, 'monthDay')} · {fmtNum(78.6)}</p>
}
```

```ts
// outside React (label maps, logic): read when called, never at import
import { m } from '@/shared/i18n'
export const domainName = (d: NavDomain) => (m().frame.domains as Record<string, string>)[d.id] ?? d.name
```

- Reading the language itself: `useLang()` / `getLang()`; switching: only `useLanguageSetting().setLanguage` (it also writes the server) — never call `setLang` from a feature.
- Server side, a sentence for the acting user: inject `UserMessages` and call `text("SOME_KEY", arg)`; add the key to **both** bundles.
- A backend job that has a user id but no request: `userLanguage.of(userId)`.

---

## 7. How to extend it — how a slice translates its area

1. **Prototype first.** Write the English next to the Hungarian with `F.L(hu, en)` (the kit's frame words go in `FR_EN`), by the bible §2.5 — written, not converted. The owner approves it on the Artifact with the look. Toggle with the side-panel checkbox „English (angol szöveg)" or `?lang=en`.
2. **Add the catalog area.** `messages/<area>.hu.ts` (move the literals out of the components verbatim — Hungarian must stay word for word identical), `messages/<area>.en.ts` typed `Shape<typeof areaHu>`, and register both in `messages/index.ts` (`Messages` type + `catalogs`). Slots become function leaves; plurals use `plural`; one sentence is one message.
3. **Wire the components.** `const M = useM()`; label maps and logic files become lookups on `m()`; text that was cached (memo, state, query data) either carries the language in its key or is stored as data and rendered at render time. Text hides in `aria-label`s, placeholders, `title`s, toasts, chart axes, error maps and mock fixtures — grep for all of it.
4. **Format through `format.ts`.** Replace `hu-HU`, `toLocale*`, private month arrays and `new Intl.*` with `fmtDate` / `fmtNum` / `fmtGrouped` / `fmtInt` (add a style there if one is missing); delete the file's line from the ratchet allowlist.
5. **Server sentences.** Move the domain's rule-based sentences into both bundles with arguments and render them with `UserMessages` (persisted text: once, as written). Keep `code`s stable.
6. **Extend the guards** (below): add the directories to `TRANSLATED`, shrink the allowlists, add the routes to the English layout spec.
7. **Tests.** Existing Hungarian assertions stay (never mass-rewrite); add English cases (`*.en.test.tsx`) and a runtime-switch case where state is cached. Run the FE suite in both data modes (`CI=true`, mock and `VITE_USE_MOCK=false`), the affected layout specs, backend focused tests + `ArchitectureTest`, `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs`.
8. **Runtime pass in both languages** at 390 and 320 px, reduced motion: no Hungarian word on any route, state or sheet of the slice; read one real AI answer per AI surface in each language.

### A whole domain in one slice — the client pattern (set by Fuel, `mezo-n4wf5.5`)

F5 translated a domain of about 130 source files with nine parallel builders. What made that possible, and what every later domain slice repeats:

- **One catalog pair per build area, plus `-kozos` and `-logika`.** Each area owns `messages/<domain>-<area>.{hu,en}.ts` (Fuel: `fuel-mai`, `fuel-log`, `fuel-etkezes`, `fuel-tanulas`, `fuel-kieg`, `fuel-trendek`, `fuel-kamra`, `fuel-recept`, `fuel-beallitas`) and may only ADD keys to its own. Two shared files belong to the foundation step and to nobody else: `<domain>-kozos` (the words of the domain-shared pieces — macro names, units, tags) and `<domain>-logika` (every label map and sentence builder of the logic files several areas read). All pairs are planted empty and registered in `messages/index.ts` BEFORE the builders start, so nobody touches the index. A logic file never reads an area catalog (the „Ablakon kívül" key started in `fuel-mai` and was moved to `fuel-logika`).
- **Logic label maps are getter-backed objects read at call time.** An exported constant that used to hold Hungarian strings keeps its name and shape, but each label is a getter over `m()`: `const option = (id) => ({ id, get label() { return roleLabel(id) } })` (`logic/recipeRole.ts` `ROLE_OPTIONS`; the same for `MEAL_REASONS[i].label`, `MEAL_ROLE_LABEL`, `RECIPE_SLOT_FACE[x].label`, `CONFIDENCE_WORD`, `SAVED_ONLY`, `DAY_STATUS`, `STACK_ZONE_LABEL`, `ZONE_LABELS`). Importers and their Hungarian tests do not change; the rule that remains is the N1.3 one — read the label at render, never copy it into a module constant, a memo or state. `features/fuel/logic/fuelLogika.en.test.ts` reads every map in English.
- **Flipping the guard for a whole feature directory.** `'features/fuel/'` went into `TRANSLATED` in the integration step, together with the files outside the folder the slice converted (`shared/ui/DayNavigator.tsx`, `shared/ui/DatePicker.tsx`, `data/fuel/{stackZones,fuelConfig,pantryPickables,fuelHooks}.ts`, `data/notification/notificationScheduleWriter.ts`, `features/me/logic/buildTdeeBreakdown.ts`). **The allowlist rule for such a flip: only needles that are compared against STORED or user-typed text may stay** — never a word the screen prints. Fuel has five entries, each a matching needle: the slot words a stored meal title may carry (`buildDayPlan`), the tokens looked for in stored pattern titles (`fuelPatternRefs`), `'fehérje'` and `'stimulánsmentes'` matched against product names (`matchMealsToStack`, `projectStackDay`), and the row label the backend stored in a score envelope (`mealQualityTruth`). A dead file with Hungarian literals is deleted with a zero-importer proof, not allowlisted and not translated for nothing.
- **A stored server envelope can be in either language — never key logic on a server-written label.** A meal's score envelope is rendered once, in the account language of that moment, and stays as written (§3). After a switch the same account holds Hungarian and English envelopes side by side. `logic/mealContext.ts` derived the meal role from the context dimension's row labelled `Szerep`; an English envelope calls the row `Role`, so the role silently became „standard" for every English meal. It now accepts both (`ROLE_ROW_LABELS`), as `mealQualityTruth.DENSITY_ROW_LABELS` does. Preferred order: match an id or enum on the wire; where the wire has only a label, accept the label in every language the server can write and pin it with a test per language.
- **The mock returns the real shape** — see *Mock mode* in §3.
- **One `*.en.test.tsx` per page family** (English render + one runtime switch on the same node), Hungarian assertions untouched; the English layout spec gets the domain's hub with its English tab names.

### The guards

| Guard | File | A slice… |
|---|---|---|
| Catalog completeness | `shared/i18n/catalog.completeness.test.ts` | does nothing: it walks every registered area — same keys, same leaf kind, same arity, no empty English leaf (the walker is itself tested against a broken twin) |
| No hard-coded Hungarian | `shared/i18n/hardcodedHungarian.guard.test.ts` | adds its directories to `TRANSLATED` (relative to `src/`, a directory ends in `/`); moves every hit into the catalog; deletes the `ALLOWLIST` entries it made obsolete. The guard fails on an allowlist entry that no longer matches anything (rot check) and on one pointing outside `TRANSLATED`. It tokenises source (comments, quote strings, template chunks, regex literals, JSX text) and flags any accented Hungarian letter |
| Formatting ratchet | `shared/lib/format.ratchet.test.ts` | removes the lines of the files it converted; the list is asserted sorted and may only shrink |
| Backend bundle parity | `backend/src/test/.../techcore/message/MessageBundleParityTest.java` | adds keys to both bundles or the test fails; a value with a `{n}` placeholder may not hold a lone apostrophe (`MessageFormat` would swallow it and the placeholders), checked in both bundles |
| Leaf imports | `shared/lib/i18nLeafImports.guard.test.ts` | does nothing: `format.ts`, `dates.ts`, `huNum.ts`, `huText.ts` may import only `@/shared/i18n/lang` or `/plural`, never the barrel (the scan is itself tested on every import form) |
| English layout | `frontend/tests/layout/language-en.spec.ts` | adds its routes: no sideways scroll, one-line bottom-bar labels, whole top-tab words, no wrapped button at 390 and 320 px; every check asserts a non-empty set first (a layout check over an empty set passes) |

---

## 8. Testing

**Frontend** (both data modes must stay green):
- `shared/i18n/lang.test.tsx` — resolution order, cache, `alignLang`/`announceLang`. `LanguageProvider.test.tsx` — children render once with a known account language (no flip); the provider alone remounts nothing; the device cache is written when the account language equals the store and left alone while it is unknown; with the boundary: a render-time portal stays attached across a switch, every unmount precedes every mount, and a host above the boundary stays mounted with the portal landing in that live node. `app/providers/AppProviders.language.test.tsx` mounts the real provider stack (`AppProviders`): the intro plays once (also when the switch comes while it is still playing), and a failed save shows the toast in the rolled-back language, asserted on the rendered toast.
- `data/auth/languageHooks.test.tsx` — optimistic switch, rollback on 500 and on a network error, the in-flight write not overwritten by a stale account value, two quick taps (a late answer never flips the app back; both fail → back to the start with one toast; first lands, second fails → back to what the server holds); `afterEach` awaits `client.isMutating() === 0` so a leaked write cannot reach a later case. `data/auth/authMock.test.ts` — the mock account follows the cache.
- `shared/lib/format.test.ts` (+ `huFormat.characterization.test.ts`) — both languages, the time-zone case run per zone, `isoDay` following a zone change; `format.ratchet.test.ts`; `i18nLeafImports.guard.test.ts`. `shared/ui/ToastProvider.test.tsx` — the close label follows the language.
- `app/frame.en.test.tsx`, `app/TitleBar.en.test.tsx`, `shared/ui/folyadek/kit.i18n.test.tsx`, `features/settings/pages/SettingsPages.en.test.tsx`, `features/me/pages/BeallitasokPage.language.test.tsx`, `features/me/pages/NotificationsPage.en.test.tsx` — English rendering plus a runtime switch on one DOM node.
- Fuel (F5): `features/fuel/pages/{FuelMaiPage,FuelLog,FuelEtkezes,LearningPage,FuelStackPages,FuelTrendekPage,FuelKamraPages,RecipePages,FuelSettingsPages}.en.test.tsx` (one per page family), `features/fuel/logic/fuelLogika.en.test.ts` (the getter-backed label maps), `logic/mealContext.test.ts` (the role is read from a `Szerep` and from a `Role` envelope), `shared/ui/DatePicker.test.tsx` (English month / weekday words).
- Layout: `tests/layout/language-en.spec.ts` (hubs and Settings at 390/320, the switch pressed in Settings, `/fuel/settings` save bar after a switch, and the startup intro NOT replaying on a switch — that case deliberately does not seed the splash skip), `tests/layout/settings-language.spec.ts` (the Nyelv block).

**Backend:** `feature/auth/LanguageIT` (register with a language, the PUT, `me.language`, an English error for an English account, `Accept-Language` for an unauthenticated request), `techcore/message/MessageBundleParityTest`, `feature/companion/llm/OutputLanguageDirectiveTest` and `SpringAiCompanionLlmLanguageTest` (directive appended once, on the turn context when present, absent for `hu`, exempt slugs (including `admin_replay`) and the audio overload untouched, a null slug safe, the audited prompt equals the sent one). Focused tests miss ArchUnit and the codemap — run `ArchitectureTest` and `node scripts/gen-codemap.mjs` too.

**Backend, domain sentences (Fuel, `mezo-n4wf5.5`):** `techcore/message/UserMessagesTest` (`fixed`, `pinned`, numbers as strings), `feature/nutrition/service/MealScoringLanguageTest` (exact Hungarian and English sentences, same numbers in both, no Hungarian letter in an English envelope), `feature/fuel/service/FuelPlacementLanguageTest` (rule reasons in both languages, every rule key present, the two neutral prompts), `feature/recipe/service/RecipeLanguageTest`, `feature/meal/service/MealPromptLanguageTest`, `PantrySuggestionServiceTest` (English reason), and `feature/fuel/FuelLanguageIT` (an English account's meal envelope and stack reason over HTTP, kept as written after a switch, re-score in the owner's language).

**Commands:** `cd frontend && CI=true pnpm test` and `CI=true VITE_USE_MOCK=false pnpm test` (file filters after `--` are ignored; unset `VITE_USE_MOCK` means mock mode), `pnpm test:layout`, `pnpm build`; `cd backend && ./mvnw test -Dmezo.test.use-testcontainers=true`.

---

## 9. Decisions, gotchas & deferred

- **Everyday cards (`mezo-r36n9.417`).** Twelve more `CHAT_ACTION_*` keys in both catalogues (nothing found, several found, another unit, from Apple Health, a medicine, the Rutin owns the style, …).
- **Plan cards (`mezo-r36n9.414`).** What a plan is missing (no running Rutin, no picked recipes, a full chain, too fast a loss, an excluded food) is a `CHAT_ACTION_*` or `MENU_WEEK_CHANGED` key in both catalogues; Boop reads the text and says it in his own words.
- **Chat action cards (`mezo-r36n9.407`).** Their refusals are `CHAT_ACTION_*` keys in both catalogues; the phone maps the two undo codes itself.
- **Web-only generator switches off (2026-11-19, `mezo-r36n9.97.8`).** `application.yml` sets `mezo.feature.{feed-reactions,team-chat,team-edition}.enabled` and `mezo.techcore.cron.{feed,challenge,weekly-suggestion,setup-check}-job.enabled` to false; the test profile keeps its own values and kept-code ITs opt back in per class.
- **`application.yml` trimmed (2026-11-19, `mezo-r36n9.97.4`).** The web-only `mezo.admin.*`, `mezo.telemetry.*` blocks and the tutorial / admin / screen-telemetry switches left with their areas; nothing about language settings changed.
- **XP-world keys out (2026-11-19, `mezo-r36n9.97.5`).** The `mezo.{progression,quest,activity,gamification}.*` blocks, their switches, the `quest-job` cron switch and `mezo.lifegoal.xp-per-hit` left `application.yml`; the `QUEST_*`/`ACTIVITY_*`/`GAMIFICATION_*` keys left both message bundles (parity kept). Nothing about language settings changed.
- **Web push keys out (2026-11-19, `mezo-r36n9.97.7`).** `mezo.webpush.*`, `mezo.notification.*` (all but `feed`) and the `notification` / `notification-dispatch-job` switches left `application.yml`; the team chat's quiet window moved to `mezo.character.team-chat.quiet-hours`; `WEBPUSH_KEY_INVALID`/`WEBPUSH_SIGN_FAILED`/`WEBPUSH_ENCRYPT_FAILED`/`NOTIFICATION_UNKNOWN_CATEGORY` left both message bundles (parity kept). Nothing about language settings changed.
- **Web screens retired 2026-11-19 (#52, mezo-r36n9.97.3).** The web app was switched off; the frontend paths this doc used to list are in git history.
- **`backend/src/main/resources` gained `static/exercises/`** (2026-11-19, `mezo-r36n9.97.1`) — binary demo stills only; no message bundles or language keys changed.

**Decisions:** typed catalog over a library (react-i18next typed keys are costly at this size, react-intl has no key safety, Lingui/Paraglide add a build step for two languages); Hungarian as a bundle, not a base file; directive appended, never prepended; English-only locale `en-GB` for day-first, 24-hour output; the Hungarian output of `format.ts` stays hand-rolled so it is byte-for-byte the old text.

**Gotchas and traps:**
- **Unaccented Hungarian is invisible to the hard-coded-Hungarian guard** („Vissza", „Mai", „Terv", „Fuel" have no accent). Completeness and review cover those; the guard is an accent detector. A second false negative: a `//` inside JSX text hides the rest of its line from the comment stripper.
- **`pageIndex` labels fall back.** `app/pageIndex.ts` (the Hungarian page inventory, 117 routes) is allowlisted wholesale (a test pins its exports to data only); `pageLabel()` swaps in catalog names for the 23 translated pages and every other label shows Hungarian in English mode until its slice. Delete the allowlist entry when the inventory moves into the catalog.
- **Still Hungarian but reachable from Settings:** `GoalSettingsPage`, the gym / sport / biometric / sleep-goal / change-password sheets, the learned-profile card, `VoiceField`, the kalauz text, the admin pages behind Settings rows. (Fuel settings, the meal windows and the energy-breakdown sheet became bilingual in F5.) Converting another feature's component ad hoc from a Settings link is refused (bible F2.12): list it, the owning slice converts it.
- **Still Hungarian in English mode inside Fuel after F5** (each belongs to another slice or is stored text — do not convert ad hoc, bible F2.12): the kalauz guides of the Fuel routes (`features/tutorial/registry/fuel.ts`); the page-index hints and the labels of Fuel pages without an English name (the „all pages" map); the quick-log tiles of `QuickLogSurface` (F8); `FeedbackChips` under the meal / recipe score („Segített / Nem talált", insights domain); `RecoveryDurationRow` („Meddig tarthat?" + its chips) and the kímélő toasts in the meal-skip sheet (train domain, N2); `VoiceField` (the dictation tile's label, F8); `NOVA_META` (`data/nova.ts`, read by other domains too); the Settings shell around the two Fuel settings pages (F8); stored names and prose (meal / recipe / pantry / supplement / brand names, tags, notes, already-written AI headlines and placement reasons); notifications and the seeded catalogs (pantry master catalog, supplement references) — N3.
- **A stored server label is not an id.** See the `Szerep` / `Role` case in §7: any client logic that recognises a server-written row by its label must accept every language the server can write.
- **English short month and ICU.** `stamp.ts` in the notification logic formats an English short month through `Intl` directly; ICU can render „Sept". Route such formats through `format.ts`, which builds month names from parts and slices them.
- **The LLM can drift back to Hungarian** until the prompts and the context are translated (N3). Verify with a real answer; do not assert it in a test.
- **History is never translated.** Old AI messages, memories, summaries, the user's journal and names stay as written; there is no language marker on stored AI text yet (N3). Persisted server text is rendered once.
- **Portals and the remount.** Any code that resolves a portal target during render with `document.querySelector('.phone-screen')` is sensitive to a keyed remount; the two-phase `LanguageBoundary` is what keeps it correct. Do not "simplify" it back to a single `key`, and do not narrow the remount without fixing the memo rule first.
- **A remount boundary resets everything with app-root lifetime beneath it.** Placed at the app root it replayed the startup splash on every switch and wiped a just-shown toast. List what lives under a boundary before placing or moving it (table in §3); no spec noticed the splash because every spec seeds the splash skip.
- **Time zone.** A cached `Intl.DateTimeFormat` keeps the zone it was created in; `isoDay` is built from the date's own parts for that reason. Do not reintroduce a module-level formatter for a machine format.
- **`Msg` / `memberLabel` read `m()` (non-hook)** and rely on the boundary's remount (they sit below it); prefer `useM()` in the component, and never use them above the boundary.
- **Hungarian copy changes shipped with N1** (prototype is the build target): Settings hub row „Nyelv, kalauzok, fiók, jelszó"; `/settings/general` intro „Ugyanaz a világ. A saját nyelveden és szokásaiddal."
- **Deferred (minor, from review):** `UserMessages.text` reads the actor's language once per message (a composer that renders many takes `pinned()`); `UserLanguage.current()` is one `findById` per LLM call; `NOTIFICATION_CATEGORY_META.label/description` are dead duplicates of the catalog; `Lines`/`Marked` (catalog text renderers) live in `features/settings` and are imported by `features/me`; `frame.tag` / `frame.kicker` uppercase English literals; some short English server texts lack the next step their Hungarian twin has; `AUTH_ACCOUNT_DISABLED` English adds a sentence with no Hungarian counterpart.
- **Later slices:** N2 (Nap, Edzés, Edzés közben into both languages; owner approves the "Gentle mode" term), N3 (prompts, team voice, notifications, built-in catalogs, cross-language memory recall, a language marker on stored AI text), F6–F8 bilingual from the first line (F5 Fuel is done), F9 the full English audit and removal of the Settings note.

---

## 10. Key files

**Frontend core** (`frontend/src/shared/i18n/`):
- `lang.ts` — the store: `Lang`, `getLang`/`setLang`/`subscribe`/`useLang`, `resolveInitialLang`, `deviceLang`, `alignLang`/`announceLang`, `LANG_KEY = 'mezo-lang'`.
- `LanguageProvider.tsx` — account alignment before children; remounts nothing. `LanguageBoundary.tsx` — the two-phase keyed remount inside each shell, with the reviewed above / below list in its header. `LoadingFallback.tsx` — the Suspense fallback that re-renders in the current language.
- `index.ts` — `m()`, `useM()`, re-exports. `shape.ts` — `Shape<T>`. `plural.ts` — `plural(n, forms)`.
- `messages/{index,frame.hu,frame.en,kit.hu,kit.en,settings.hu,settings.en}.ts` — the catalogs; `messages/fuel-{kozos,logika,mai,log,etkezes,tanulas,kieg,trendek,kamra,recept,beallitas}.{hu,en}.ts` — Fuel's eleven areas (F5).
- `catalog.completeness.test.ts`, `hardcodedHungarian.guard.test.ts`, `lang.test.tsx`, `LanguageProvider.test.tsx` — the guards and core tests; `frontend/src/shared/lib/i18nLeafImports.guard.test.ts` — the leaf-import guard.
- `frontend/src/shared/lib/format.ts` (+ `format.test.ts`, `format.f5.test.ts`, `format.ratchet.test.ts`), `shared/lib/dates.ts`, `shared/lib/huNum.ts`, `shared/lib/huText.ts` — formatting and grammar helpers.

**Frontend data / UI:**
- `frontend/src/data/auth/languageHooks.ts` — `useLanguageSetting()`; `data/_client/saveFailedToast.ts` — `emitSaveFailedToast`, `OWN_ERROR_TOAST`; `app/providers/AppProviders.tsx` — the app-root provider stack; `authApi.ts` (`updateLanguage`, `register`); `authMock.ts` (language getter); `data/_client/api.ts` (`Accept-Language`).
- `frontend/src/app/navModel.ts` — `domainName`, `tabLabel`, `tabTitle`, `pageLabel`, `frameDate`; `app/pageIndex.ts`; `app/FloatingReturnLayer.tsx`.
- `frontend/src/shared/ui/folyadek/Msg.tsx` — `memberLabel`, `memberMeta`.
- `frontend/src/features/me/pages/BeallitasokPage.tsx` — the Nyelv block; `frontend/src/app/AppLayout.tsx`, `frontend/src/features/admin/AdminLayout.tsx` — where the boundary is mounted.
- `frontend/tests/layout/language-en.spec.ts`, `frontend/tests/layout/settings-language.spec.ts`.

**Backend:**
- `backend/src/main/java/io/mrkuhne/mezo/feature/auth/service/UserLanguage.java` — the account language lookup.
- `backend/src/main/java/io/mrkuhne/mezo/techcore/message/UserMessages.java` — message resolution for the acting user / `Accept-Language`; `pinned()`, `fixed(language)`, `language()` for domain composers.
- `backend/src/main/java/io/mrkuhne/mezo/techcore/configuration/MessageSourceConfiguration.java` — the `MessageSource` bean.
- `backend/src/main/java/io/mrkuhne/mezo/feature/companion/llm/OutputLanguageDirective.java`, `SpringAiCompanionLlm.java` — the directive and where it is applied.
- `backend/src/main/java/io/mrkuhne/mezo/techcore/exception/GlobalExceptionHandler.java` — resolves through `UserMessages`.
- `backend/src/main/resources/messages_hu.properties`, `messages_en.properties` — the bundles.
- `backend/src/main/resources/db/changelog/1.1.0/script/202610111200_mezo-n4wf5.11_app_user_language.sql`; `api/feature/auth/auth.yml`.
- Tests: `backend/src/test/java/io/mrkuhne/mezo/feature/auth/LanguageIT.java`, `…/techcore/message/MessageBundleParityTest.java`, `…/feature/companion/llm/OutputLanguageDirectiveTest.java`, `…/SpringAiCompanionLlmLanguageTest.java`.

**Fuel (F5) reference files:** `frontend/src/features/fuel/logic/{recipeRole,mealSkips,mealContext,mealQualityTruth}.ts` (getter-backed maps; the two-language label sets), `frontend/src/features/fuel/logic/fuelLogika.en.test.ts`, `frontend/src/features/fuel/pages/*.en.test.tsx`, `frontend/src/shared/ui/{DayNavigator,DatePicker}.tsx`.

**Design / process:** [`docs/superpowers/specs/2026-10-11-nyelv-alap-design.md`](../superpowers/specs/2026-10-11-nyelv-alap-design.md), [`docs/superpowers/plans/2026-10-11-nyelv-alap.md`](../superpowers/plans/2026-10-11-nyelv-alap.md), style bible §2.5 and the N1 lessons in its appendix, `docs/design_2.0/prototypes/vilagos/HANDOFF.md`, `.claude/skills/folyadek/SKILL.md`.
