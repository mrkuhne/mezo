---
title: Boop RPG — native iOS app (the valley)
type: feature-domain
status: in-progress
updated: 2026-12-03
tags: [ios, rpg, world, valley, swiftui, demo-mode, notifications, edzes, sport, suly, alvas, energia, etel, naplo, boop]
key_files:
  - ios/Rpg
  - ios/RpgKit/Sources
  - ios/RpgTests
  - ios/RpgLive
  - ios/RpgWidgets
  - ios/Rpg.xcodeproj
related: [boop-ios, train, fuel, dayclose, _platform-auth-security]
---

# Boop RPG — native iOS app (the valley) — Feature Documentation

> **iPhone app (`ios/Rpg`, scheme `Rpg`)** · app ✅ built in nine steps and merged to `main` (2026-12-03) · **not yet installed on the phone, account not connected** (demo mode with invented data) · game layer (XP, quests) 🟣 later, own plan · backend: none (same server as Boop, no change)

## 1. Summary

**Boop RPG** is a *separate copy* of the Boop iPhone app (fork commit `b86e1a6ed`, decision #184; Boop itself is untouched) whose home is a living pixel-art valley instead of Boop's ring of orbs. Six areas are complete copies of Boop's: **Edzés, Sport, Súly, Alvás, Energia, Étel**. Everything outside them shows one line, „… a Boop appban van." (decision #182). It is the base the game layer (XP, quests, characters' voices) will be built on; that layer is **not** in this version.

- **Layers:** iOS only. No server, API or data change; `ios/Boop*`, `backend/`, `api/` are not touched.
- **Same server and account as Boop, but not connected yet** — connecting needs its own owner yes. Until then `RpgMode.accountConnected == false`, every room reads the preview transports (invented data) and `NetworkGuard` blocks real network clients (§3).
- **Status:** the nine build steps are on `main`: frame `e9ecdb326`, world `fcc20b804`, Edzés `395156912`, Sport `9c07a57e6`, Súly `9b00cc567`, Alvás `8b7cde7f9`, Energia `1bfce44db`, Étel `a7eca9302`, Napló `8b8e19147` (epic `mezo-r36n9.247.2`). Step 10 (whole-app check, docs, phone install) follows; the account step is separate.
- **Driving docs:** spec [`2026-12-01-rpg-hat-terulet-design.md`](../superpowers/specs/2026-12-01-rpg-hat-terulet-design.md), plan [`2026-12-03-rpg-hat-terulet.md`](../superpowers/plans/2026-12-03-rpg-hat-terulet.md) (its *Eltérések a tervtől* section lists what each step actually did). Boop's own doc: [`boop-ios.md`](boop-ios.md).

## 2. User-facing behavior

**The valley („Völgy")** is the one home page (`WorldHome`): a pixel-art map under the real sky. A tap on a place opens its scene; a tap on a character, in the valley or in a scene, opens that character's area (#174); no four-tab bar, the settings button sits on the valley.

| Place | Area | Character |
|---|---|---|
| Vaskohó | Edzés | Vilma |
| Homokpálya | Sport | Mocor |
| Kantin / Piac | Étel | Béni |
| Otthon | Alvás | Szunya |
| Kert | Energia, plus a **Napló** card (catch up a missed check-in or workout) | Derű |
| Hajnaltorony | Súly | Ambrus |
| Tábortűz | Boop's chat | Boop |
| Csillagvizsgáló | scope icon + sign on the hillside; a tap shows a Boop line (no owner, #169) | — |

Also on the valley: the **„A völgy lakói"** list (the six keepers, one row per area), the Tábortűz card, the city field and the notifications main switch in the settings.

- **Living scenes:** every place is layered art in neutral light driven by the clock's hour, weather, light blocked by furniture and people, idle and walk frames. The real sunrise/sunset of the owner's city is remapped onto the scene's 6:30/18:30 keys (`SceneClock.sceneHour`; polar day/night falls back to the clock). Scenes pause when not seen, reduced motion shows one still picture, Low Power Mode lowers the frame rate.
- **Weather:** a city field in the valley settings (`CityField`); no request before it is filled; failures fall back to „no weather" silently; credit line shown.
- **The six areas** are line-identical copies of Boop's rooms (Étel line-identical in every file) with the area bar (tabs, badges, last item „Boop" opening the chat); Edzés, Étel, Sport, Súly remember their tab, Alvás and Energia reopen on Ma. Workout player, rest, special sets, swap, briefing, minimise, Lock Screen card, ceremony and every start/finish/restore route are there.
- **„+" quick log:** Étkezés card (Fotó, Szöveg, Vonalkód, Recept, Kamra, Ital), Víz, Kiegészítők, Edzés indítása, Sport, Súly, Check-in, Alvás, Emlékeztető. The **Napló** and **Kiadás** entries show „… a Boop appban van." There is no jump to Boop (Boop registers no URL scheme).
- **Napló catch-up (Kert → Napló card):** `NapokTab` with `NaploCatchUp` only — the day detail drops the closed-day card and journal lines, the list drops the rating word, the catch-up block drops „Lezárom a napot" and hides itself when nothing is left to catch up; the gym catch-up ends with a toast.
- **Outside the six areas** (Évad, Átrendezés, Forma, Pénz, Levél, the Nap page, evening close, one-line journal, weekly review): „… a Boop appban van."
- **Chat:** Boop's chat page as it is (#174). Characters' profiles and voices wait for the game layer (#197).
- **Notifications are off** until the main switch in the valley settings is turned on (#173): iOS permission is asked only then, turning it on re-plans at once, reminder rows and the Emlékeztetők page say that nothing rings while it is off. The workout's rest-end signal and Lock Screen card always work. **No evening-close reminder** and no weekly-review reminder are scheduled (their pages live in Boop); no remote push is registered.
- **Uploads (spec §5.6):** the RPG app uploads **nothing** to Apple Health's server mirror (no Health samples, no calendar) and sends **no watch snapshot** with a check-in (the „AZ ÓRÁD EKKOR" row is left out when absent). It still shows the sleep/pulse values Boop sent.
- **Demo mode:** the phone build is a Debug build with invented data; demo check-ins still show invented watch values (preview environment only). The chat and anything needing the server's AI cannot be walked through before the account is connected.

## 3. Architecture & data flow

```
RpgHome (valley, Frame/) → WorldDoor / RpgRouteTable → room (copied area view) → store (RpgCore) → APIClient
                                                              └ preview transport while demo / test
```

- **Fork:** `ios/Rpg` (app), `ios/RpgKit` = BoopKit with modules renamed **RpgAPI, RpgCore, RpgShared**, design module **RpgDesign** (Boop's design module renamed, re-skinned with the kor-4 kit: ground colour, card glass, primary/secondary pill, sky screen), plus **RpgWorld** (own SwiftPM module: art, Metal shader `Living.metal`, kit, valley, cast). The app only sees `WorldHome`, `LivingState`, `WorldDoor`, `SunTimes` — kor-4 names (`Section`, `Ring`, `C`…) clash with SwiftUI. `ios/RpgLive` + `ios/RpgWidgets` carry the Lock Screen card only.
- **Identity:** bundles `io.mrkuhne.rpg`, `io.mrkuhne.rpg.widgets`, `io.mrkuhne.rpg.tests`; display name „Boop RPG" (working name); own entitlements and Keychain group (sign-in, device id, widget snapshot never shared with Boop); no App Group, no URL scheme, no push entitlement. Usage strings name „Boop RPG".
- **Frame host** (`ios/Rpg/Frame/RpgHome.swift`, `RpgRouteTable.swift`, `RpgRoutes.swift`): one root builds the per-user stores as Boop's `RootView.updateLink` does; places, characters, „+" and notifications open rooms directly (no `NapView`/`MaiView` drill-down). The brief/Health gate is gone (spec §4.6): rooms open without a brief, without Health, offline. Alvás and Energia still open through the Nap host (`NapView`); in demo the brief is always there. Kept as data sources: `EvadStore`, `RitmusEnvironment`, `ReminderHub`, `RitmusRouter`, `MorningStore`; `PenzStore`/`LevelStore` cut (RpgCore keeps the Pénz models, unused).
- **Safety (spec §5.7):** `RpgMode` (`ios/RpgKit/Sources/RpgCore/RpgMode.swift`): `demo = !accountConnected`, `testing` detects XCTest. `NetworkGuard.blocked` is the one switch every real client asks (API transport, Health and background clients, weather); a blocked request fails as „offline". Weather in demo is allowed (owner's own city), tests never reach the network (`WeatherStore.allowed`).
- **One queue owner per app:** background reminder actions write into the live app's queue when it runs for the same folder (`HeadlessContext.Parts.outbox`), else into a keep-only queue sent later. `.251`: each started workout's template day is kept on the phone (`WorkoutRefTemplates`), a refused start holds its workout's writes.
- **Carry-over rule (spec §5.5):** function changes in Boop's six areas are carried at the start of each area's step; look-only changes (e.g. the Étel colour series) are never carried.

## 4. Data model & API

No new contract. `ios/RpgKit/Sources/RpgAPI/openapi.yaml` is a copy of Boop's (`ios/scripts/sync-openapi.sh` regenerates); later contract changes are carried like any other. Persistent data is Boop's per-user cache/outbox (`ServerCache`, trimmed to 30 days at launch, `.266`), the workout files (`workout.json`) and the Keychain items under the RPG access group. Valley settings (city, notification main switch) are local only. Generated client: `BoopAPI.swift`.

## 5. Integrations

- **Boop (`boop-ios.md`):** same server, same account, separate Keychain, queue and caches. Boop stays the only Health uploader (§2 *Uploads*); the RPG app shows what Boop sent. Doors that leave the six areas show „… a Boop appban van."
- **Backend:** the existing `boop`, `train`, `fuel`, `sleep`/`wearable`, `dayclose` endpoints through the same OpenAPI client ([`train.md`](train.md), [`fuel.md`](fuel.md), [`dayclose.md`](dayclose.md)); nothing new.
- **Open-Meteo** geocoder + forecast for the valley weather (city only, no account data).
- **iOS:** HealthKit read, EventKit (Energia), camera (meal photo, barcode), microphone/speech, local notifications and AlarmKit (behind the switch), Live Activities (always).

## 6. How to use it (consume)

Not a library. To run: open `ios/Rpg.xcodeproj`, scheme `Rpg`, Debug on a simulator or the phone (demo mode, invented data). Phone install follows `ios/scripts/install-on-phone.sh` (an RPG copy, Debug build). DEBUG preview switches are Boop's (`-previewHome …`). Connecting the account = flipping `RpgMode.accountConnected` in its own step with the owner's yes, never before `.249` and `.251` stay fixed.

## 7. How to extend it

1. A new place/door: art + scene in `RpgWorld` (`LivingScenes.swift`, `Valley.swift`, `Cast.swift`), a `WorldDoor` and a route in `Frame/RpgRouteTable.swift`; extend `RouteTableTests`.
2. An area change from Boop: list Boop's commits since the copy point for that area, carry function changes only (§3), keep the area's file line-identical where possible.
3. Anything that talks to a server must go through `NetworkGuard`; anything that would upload Health or calendar data is a decision (spec §5.6), not a copy.
4. The game layer (XP, quests, character voices) gets its own spec and plan.

## 8. Testing

- `ios/RpgTests` (bundle `io.mrkuhne.rpg.tests`): per-area suites copied and adapted from Boop (e.g. `EdzesStoreTests`, `EtelRoomReloadTests`, `EnergiaRoundTests`, `EtelRpgTextTests`), plus RPG-specific `Frame/FrameTests`, `World/RouteTableTests` (Napló door, Évad/Forma/Pénz/Levél, evening close, weekly review), `World/NotificationSwitchTests`, `World/WeatherStoreTests`, `NoHealthUploadTests` (no Health upload path reached from background wake-up or the connect flow).
- `ios/RpgKit/Tests/{RpgCoreTests,RpgSharedTests,RpgWorldTests}` for the kit modules.
- Commands: `xcodebuild test -project ios/Rpg.xcodeproj -scheme Rpg -destination 'platform=iOS Simulator,name=<iPhone>'`; kit: `swift test` in `ios/RpgKit` (or per `ios/README.md`). Tests never reach a real server or the weather service.
- Baseline Boop failures recorded, not copied as defects: BoopKit `SportTests.anOfflineLogIsSentOnceOnReconnect`, app `EtelStoreTests.alarmTickOnAnEarlierDayFilesItThereAndLeavesTodaysRing`.

## 9. Decisions, gotchas & deferred

- **Decisions:** #166 Kantin recipe for scenes; #167 nothing the six areas show may disappear; #169 no Csillagvizsgáló owner; #172 invented data while building; #173 notifications off until the main switch; #174 character tap opens its area; #182 outside the six areas = „in Boop"; #183/#196 defects fixed in the copy; #184 separate copy; #197 character voices later.
- **Known gaps / not verified:** the app is not installed on the phone yet; live proof of the Súly weigh-in re-read needs the connected account (demo keeps no new weigh-in; chain checked in code); reduced-motion scenes were not switchable on the simulator, to be checked on the phone; at the largest text the Sport Ma „A napod" labels overlap, the Hét load-card header breaks mid-word, area-bar labels shorten, Energia/Súly stats truncate — all copied from Boop, tracked in `mezo-r36n9.283`; the raised „+" stays over rooms (spike hid it) — a small visible difference for the owner; the Check-in tab's „morning"/„midday" slip exists in Boop too.
- **Deferred:** game layer (XP, quests, characters' voices); account connection (own yes); Boop changes after the copy point collected in one carry-over issue; Notion sync at series end.

## 10. Key files

- **App:** `ios/Rpg/Frame/` (`RpgHome`, `RpgRouteTable`, `RpgRoutes`), `ios/Rpg/World/Sky/WeatherStore.swift`, `ios/Rpg/Settings/` (`CityField`, `NotificationSwitch`), `ios/Rpg/Naplo/` (`NaploCatchUp`, `NapokTab`), `ios/Rpg/{Edzes,Sport,Suly,Nap,Etel,Ritmus,Capture,BoopChat,Emlekeztetok}/`, `ios/Rpg/App/BackgroundSyncHost.swift`, `ios/Rpg/BoopApp.swift`.
- **Kit:** `ios/RpgKit/Sources/RpgWorld/` (`Valley.swift`, `Cast.swift`, `Living/`, `Sky/SunTimes.swift`, `Art/`), `ios/RpgKit/Sources/RpgDesign/`, `ios/RpgKit/Sources/RpgCore/RpgMode.swift`, `ios/RpgKit/Sources/RpgAPI/openapi.yaml`.
- **Extensions:** `ios/RpgLive/`, `ios/RpgWidgets/`; project `ios/Rpg.xcodeproj`.
- **Tests:** `ios/RpgTests/`, `ios/RpgKit/Tests/`.
- **Docs:** [spec](../superpowers/specs/2026-12-01-rpg-hat-terulet-design.md), [plan](../superpowers/plans/2026-12-03-rpg-hat-terulet.md), [`boop-ios.md`](boop-ios.md), handbook `docs/boop-handbook/01-alapok/rpg-app.md`.
