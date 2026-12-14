# Boop — értesítések a csengő mögött (design)

bd: `mezo-r36n9.460` · epic `mezo-r36n9` · 2026-12-14 · status: owner-approved approach, spec for review

## Intent and why

The owner did not know next week's menu was ready to approve. The app has several to-dos like this that only
surface if he happens to look in the right place. **A bell on every tab shows how many to-dos wait for him; tapping
it opens a sheet with one card per to-do, each with one button that takes him where it is done.**

The look and interaction were first shown in the throwaway Atlas spike (`spike/atlas-grafit` 450309502,
`ios/Boop/Shell/AtlasInbox.swift`, hard-coded sample list); the owner pasted its description as the request. This
builds the real thing **in the current app on `main`** (owner, 2026-12-14: „mehet a mostani appba most”), from real
signals. The Atlas re-skin (`mezo-r36n9.421`) later only restyles it.

## Owner decisions (2026-12-14, this session)

1. **Where:** the current app now, not wait for Atlas.
2. **Weigh-in card:** not a fixed weekday — it appears only when this week is short of the weigh-ins the weekly
   learning needs (≥ 2 weigh-in days, `minWeighInDays`). Owner: „ja, elfogadom az ajánlást”.
3. **Phone notifications:** the bell, **plus** a phone notification for the two that matter when the app is closed:
   next week's menu ready, and the evening before a needed weigh-in. Closing the week and the evening check-in stay
   bell-only. Owner: „mehet”.
4. **How:** the phone builds the list from what it already loads; phone notifications are local, scheduled by the
   phone (server push is not configured: no `mezo-apns` secret, 0 registered devices). Owner: „mehet”.

## Goals

- Bell with a count on all four tabs (Ma, Napló, Edzés, Test), top-right of each tab's header.
- Sheet: header „N dolog vár rád” (or the empty state), one card per open to-do, „Később”, „Mind olvasott”,
  „Korábban”.
- Each card's button lands on the exact place: menu → Étel, next week's menu (where „Jóváhagyom” is); A heted →
  Napló's „A heted” page; evening check-in → Napló (opening the Este flow is the builder's call if cheap); weigh-in →
  Súly room.
- Cards come from live state and **disappear by themselves** when the to-do is done anywhere in the app.
- Two local phone notifications (menu ready, weigh-in needed), cancelled when no longer true.

## Non-goals

- No server change, no new endpoint, no server push (APNs stays off).
- No new settings screen. No weekly weigh-in day setting.
- No app-icon badge (HIG: a badge must stay in sync with every source; not asked for). Builder may revisit.
- Not the Atlas header; the current headers get a bell, nothing else in them changes.
- No other to-do types in this round (the list is open for later ones).

## Anti-goals

- A count that never goes to zero (badge fatigue) — done to-dos must leave the count at once.
- A card pointing at something already done (stale menu card after approval).
- Duplicate or noisy notifications: at most one per to-do per day, none for bell-only to-dos.
- Emoji, „Mezo”, or any health value (weight number) in a card or notification.

## The four to-dos (+ „Korábban”)

Every to-do has a stable id that includes its period, so „Később” / read state for one week never hides the next.

| Id | Shows when (all existing signals unless noted) | Card text (Hungarian, final copy the builder's call) | Button → place | Phone |
|---|---|---|---|---|
| `menu-<weekStart>` | `EvadStore.overview.menu.status == "proposed"` and the menu day reached, before next Monday — reuse `evadMenuCandidate` (`BoopCore/Evad/EvadMenuLogic.swift`) | Kész a jövő heti menü · „Nézd át, cserélj, hagyd jóvá.” | „Megnézem a menüt” → `openScreen("menu")` (Étel, next week's menu) | yes |
| `heted-<monday>` | `AHetedStore.cardOpen` (`BoopKit/AHeted/AHetedStore.swift`) | Lezárhatod a hetet | → `.aHeted` page | no |
| `este-<date>` | today ≥ 18:00 and the Este moment not done (`DayFour.build` / ledger check-ins + close, `BoopKit/Ritmus/DayFour.swift`) | Nyitva az esti bejelentkezés | → Napló tab | no |
| `meres-<date>` | **new pure rule:** Wed–Sat, from 18:00, distinct weigh-in days this Mon–Sun week < `minWeighInDays` (2, from the weekly learning card; fall back to 2) | Holnap reggel mérj · „A heti tanuláshoz még kell egy mérés.” | „Megnyitom a súlyt” → `openScreen("suly")` | yes |

**„Korábban”** (quiet rows, no button or a quiet one): to-dos handled in the last 14 days, plus
`lista-<weekStart>` — „Kész a bevásárlólista” when next week's menu is `approved` (→ `openScreen("lista")`). An item
moves to Korábban when its signal turns false after it was shown, or when he taps its button.

## Count, read, later

- **Count on the bell = open to-dos not set aside** (`Később` until the next day 00:00). „Mind olvasott” only
  removes the „new” dot of each card; it does not change the count (the count is what waits, not what is unread).
  *(Spike had count = unread; changed per prior-art: HIG badge = actionable count, stale-count risk.)* Display caps
  at „9+”.
- Persist per account only small state: `seen` ids, `laterUntil[id]`, `handled[id] = date` (for Korábban),
  in the per-account directory like `aheted-flags.json` (or per-user UserDefaults keys like `TDNudge`). Prune > 14
  days.
- Recompute on app foreground, on tab appear and when the sheet opens; no polling, no work at launch beyond what
  already loads.

## Phone notifications (local)

- Reuse the existing local-notification plumbing (`ReminderCenter` / the `WallNotifier` scheduling protocol), its
  permission flow, and an id prefix of its own (`csengo-`).
- **Menu:** scheduled weekly for the season's `menuDay` + `menuTime` + 30 min (Boop zone), id `csengo-menu-<weekStart>`;
  cancelled when the app sees that week `approved`. Text: „Kész a jövő heti menü” · „Nézd át, és hagyd jóvá.” Tap →
  the menu (same deep-link as the card). The wall's existing Sunday-evening „last chance” ring for the same card may
  stay (it is a different moment); builder makes sure the two never fire within the same hour.
- **Weigh-in:** when the rule holds for tonight, schedule today 20:00 (or now + 1 min if later and before 22:00),
  id `csengo-meres-<date>`; cancel when a weigh-in for this week arrives (Apple Health sync or manual). Tap → Súly.
- Respect notifications being off in the app's settings (`NotificationSwitch`) and the system permission.

## Look (simulator spike → owner OK before the build)

Current Világos look, not Atlas. Bell: `bell` symbol (or the kit's `ikon-bell`) at the trailing edge of each tab
header (Ma: before the account button; Napló, Edzés, Test: new trailing control), small filled count circle,
44 pt target. Sheet: the kit's sheet style (`VKSheet`), title „Értesítések”, the spike's card shape (area, title, one
sentence, time, a filled primary button on the first card and quiet ones on the rest, „Később”), „Mind olvasott” in
the top bar, „Korábban” section. Empty state: „Most semmi nem vár rád.”

## Accessibility and performance

- Bell: label „Értesítések”, value „3 teendő” / „nincs teendő”; the visual count hidden from VoiceOver.
- Cards fully readable at the largest Dynamic Type sizes; header still fits on the smallest iPhone width (bell may
  drop below the title row at accessibility sizes, as the Atlas header does).
- Reduced motion: no animated count.
- Deriving is pure and cheap; data comes from stores that already load (`EvadStore`, `AHetedStore`, ledger, Súly).
  Where a store is only loaded by Ma (`EvadStore` via `MaPage`), the builder loads it lazily from the shell too, from
  the cache first.

## Approaches considered

1. **Phone derives from live state, local notifications — chosen.** No server change, ~2 days. Menu notification is
   time-based (menu day + 30 min), so a failed generation could ring early; the menu page then shows its „készül”
   state.
2. **Server derives + real push.** Exact „ready” moment, works with the app never opened; needs an Apple push key from
   the owner's developer account and 1–2 more days. Rejected for now; can be layered on later.
3. **Stored events (GitHub-style inbox).** Needs reconciliation and goes stale (approved menu still listed). Rejected.

## Calls made after the builder check (session's own, listed to the owner)

1. **Menu notification source.** `menuDay`/`menuTime` and the week's status come from the last cached overview
   (`ServerCache`). Never loaded → nothing scheduled. Scheduled for week W unless the last-known status of W is
   `approved`; it may ring before generation finished (accepted with approach 1).
2. **No background refresh.** Notifications are (re)scheduled whenever the app runs (launch, foreground, the relevant
   store changing). The weigh-in notification is pre-scheduled for the coming Wed–Sat 20:00 slots that the
   last-known data needs; every app open recalculates and cancels. Consequence: if he weighs on the scale and does not
   open the app, one unneeded reminder can come that evening. No `BGAppRefresh` in this round.
3. **One clock:** the phone's calendar and clock govern every gate (18:00, Wed–Sat, the week, `Később` expiry); the
   owner's phone is in the Boop zone. Weigh-in days = distinct dates in the Súly logs (Apple Health and manual) of
   the current Mon–Sun week; `minWeighInDays` from the weekly learning card when loaded, else 2 (extract a shared
   constant if needed).
4. **Loading:** a shell-level model reads the existing stores (`EvadStore`, `AHetedStore`, the Ritmus ledger, Súly)
   cache-first; the shell triggers their existing `load()` on appear/foreground if Ma has not. No new endpoint.
5. **Korábban** records a to-do only if the app saw it open at least once (at any recompute); a to-do that opened and
   closed while the app was never running simply never appears. Acceptable.
6. **Wall ring:** `WallNotifier` is not changed. If the menu notification would fire within an hour of the wall's
   own ring for the same week, the new one is skipped.
7. **Ma header width:** the spike shows it on the smallest iPhone; at accessibility sizes the bell may wrap.

## Left to the builder

File layout (suggested: pure rules in `BoopCore`/`BoopKit` `Csengo/` with unit tests; the sheet and bell in
`ios/Boop/Csengo/`; wiring in `VilagosShell` like `onHeted`), exact copy, the weigh-in data source (the Súly store's
logs for the current week), whether „Korábban” rows keep a quiet button, the Este flow shortcut.

## Prior art (recon 2026-12-14)

Apple HIG: a badge counts actionable/unread items and must be cleared as soon as they are handled; don't add alerts on
top of every badge. GitHub inbox: stored events with Done/Saved — too heavy for 3–6 to-dos, but bounded history
(„Korábban”) is useful. Derive-from-state with per-period ids + small snooze/seen state is the fit. iOS 26 may not read
badge values on its own: set `accessibilityValue` explicitly.

## Codebase terrain (recon 2026-12-14)

- Tabs: `ios/Boop/Shell/VilagosShell.swift` (Ma, Napló, Edzés, Test + „+”; `openScreen` routes `menu`, `lista`,
  `suly`, `a_heted`). Headers: `Ma/MaPage.swift:161` (calendar · date · account), `Naplo/NaploPage.swift:178`,
  `Test/TestPage.swift:180`, `EdzesFul/EdzesFulView.swift:94` — trailing side free except Ma.
- `Kezdolap/KezdolapView.swift:239` holds the old bell (`NKTitleRow`, „soon” toast) but is unreferenced dead code.
- Signals: `evadMenuCandidate`, `AHetedStore.cardOpen`, `DayFour.build`, weekly learning `minWeighInDays`
  (`Testadatok/HetiTanulasPage.swift:206`). Weigh-in rhythm: none exists (confirmed; real data shows irregular days).
- Notifications: `Nap/WallNotifier.swift` (two-a-day cap, pure fire-time rule), `Emlekeztetok/ReminderScheduler`.
- Traps: `ios/Rpg*` duplicates — edit only `ios/Boop` / `ios/BoopKit`. `EvadStore` loads only when Ma appears and
  Rutin is on. `DayFour` uses the phone clock, the server menu time uses the Boop zone.
