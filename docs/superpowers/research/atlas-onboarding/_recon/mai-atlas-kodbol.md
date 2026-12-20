<!-- Raw recon report of the investigator sub-agent (sonnet), 2026-12-19, from the code at main 5e448e5bf, mezo-r36n9.421.18. Model output; the claims the report leans on were re-checked by hand, see ../01-felfedezo.md. -->

## Recon report: first-run onboarding of the iPhone app (code on this checkout)

Method: CODEMAP has no iOS onboarding block (only the backend auth endpoints, lines 93-97), so I navigated from the file layout in `ios/`. I read no feature docs and did not check docs for staleness; everything below comes from code. All paths are under `/Users/mrkuhne/Applications/Personal/Mezo/mezo/.claude/worktrees/onboarding-atalakitas-06a93b/ios/`.

### 1. RTWizard (Rutin wizard)
Pages come from `RutinStep.flow`, `BoopKit/Sources/BoopCore/Rutin/RutinFlow.swift:7-8`. There are 28 pages: 22 numbered steps plus intro, 3 interstitials, a loader and a finale. Content is in `Boop/Rutin/RutinSteps.swift` (wizard `:19`, step meta `:259-281`) and `Boop/Rutin/RutinMotion.swift` (intro `:207`, interstitials `:252`, loader `:586`, finale `:647`).

With `startAt: nil` the wizard opens on `RutinStep.resume(index: draft.step)` (`RutinSteps.swift:44`). A fresh draft opens on the intro. A draft saved on this device resumes at its own step.

Ordered pages:
- **0 Intro**: "Építsük fel együtt". Footnote "Kb. 8–10 perc · bármikor félbehagyhatod". Buttons "Kezdjük" and top-right "Most nem" (leaves). No back button.
- **1 Rólad** ("Hogy állsz most?"): read-only rows for Nem, Születési dátum, Magasság, Súly (trend) and Testzsír, each tappable to edit. These are prefilled from the onboarding profile. Blocked with "Add meg a nemed, a születési dátumod és a magasságod — ezekből számolom." if incomplete.
- **Interstitial "Már ismerlek egy kicsit"**: Tovább only, no back.
- **2 Cél** ("Merre tartasz?"): goal (Fogyás / Tartás / Lean bulk / Izomépítés), Tempó and Időtartam sliders (4–8 hét).
- **3 Életmód** ("Milyen egy napod?"): A munkád (Ülő / Vegyes / Fizikai) and a steps-per-day slider. This saves activity level and steps to the profile when you leave the step.
- **4 Edzés** ("Mennyit edzel?"): session length 45/60/75/90 minutes.
- **5 Sport** ("Sportolsz mellette?"): hard-coded to "Röplabda" (volleyball) with an on/off switch, times per week, duration and intensity. A "+ Másik sport" button only toggles the text "Futás hozzáadva — ugyanígy állíthatod". It is fake.
- **6 Mikor edzel** (gym days and volleyball days): can be blocked by a non-mild warning, or by "Nem tudom még — Boop, javasolj".
- **7 Hangsúly**: muscle tiers.
- **8 Program**: picks one of the candidate splits. The recommended one is preselected, and "Tovább" creates a template on the server.
- **9-11 Mezociklus / Napok / Izmok**: the block builder page, with its own back button.
- **12 Arány** (diet style), **13 Hatás** (how the food follows the week), **14 Étkezés** (meals per day 3–6).
- **Interstitial "Az izom a konyhában épül"** sits before step 14.
- **15 Célok és korlátok**: exclusions plus daily goals and upper limits.
- **16 Kiegészítők**: supplements, including free-text name and dose.
- **17 Receptek**: pick recipes; "Boop írjon hozzá" and "Írj nekem új recepteket" start the AI recipe workshop.
- **18 Kamra**: pantry checklist that feeds AI recipes.
- **19 Menü**: preview of the first week's menu.
- **Interstitial "Az izom alvás közben nő"**.
- **20 Alvás**: sleep amount plus a wake or bedtime anchor.
- **21 Láncaid** (only if Szokások is on): Így jó / Átírom / Most kihagyom.
- **22 Jóváhagyás**: summary. The button reads "Jóváhagyom — ma indul" or "Jóváhagyom — hétfőn indul". Offline it is blocked with "Ehhez internet kell…".
- **Loader "Építem a Rutinod"**: about 7–8 s of purely scripted animation, `RutinMotion.swift:636-639`.
- **Finale "Kész a Rutinod"**: confetti, then a tick list (Kalóriacél beállítva, Edzésblokk kész…, Alvásigény beállítva…) and the button "Irány a Ma".

Navigation:
- Every numbered step has a back chevron ("Vissza"), a "Rutin · n / 22" label, a progress bar and an X ("Félbehagyom", `RutinSteps.swift:290-297`).
- The X shows the dialog "Félbehagyod?" with the message "Ott folytatod, ahol abbahagytad." The draft is saved on every change (`RutinModel.swift:11`). Leaving goes on to the hello screen.
- The intro and interstitials have no back.
- Only the Láncaid step has an explicit skip. The other steps are skippable only by tapping through the defaults.

Server calls:
- **No generative-AI call in the plan itself.** `POST /api/seasons/draft/preview` (`RutinClient.swift:13`) re-runs about 450 ms after each change. It saves nothing.
- **Approve**: `POST /api/seasons/rutin`, one transaction, with one retry on a stale fingerprint (`RutinClient.swift:18-36`).
- **Best effort after approve** (`RutinFoodModel.swift:244-278`): supplements go to the pantry and protocol, and `evad.generateMenu(weekStart:)` runs only if recipes were picked.
- **Food reads**: sensitivity, kajaDay, recipes, fuelSettings.
- **Template creation**: at step 8 via `intake.createTemplate`.
- **Profile writes**: profile and activity saves through `TestadatokStore.saveProfile`.
- **AI**: only the recipe workshop (steps 17-18, `RTFill` and `RTWorkshopButton`) is generative.
- **Local only**: the draft lives in `rutin-draft.json`.

Minimum taps: 27 (every page except the auto-advancing loader), then about 8 s of loader. A system notification prompt can appear on top (see 3).

Dead ends and bugs:
- **Step 8 offline**: if the program candidates fail to load, "Tovább" does nothing and shows no error, because `makeTemplate()` has a silent `guard` (`RutinSteps.swift:115`).
- **Hard-coded owner-specific content for a new user**:
  - Interstitial facts "Sovány tömeg 67,6 kg", "Testzsír 17 %" and "Alapigény 450 p" (`RutinMotion.swift:298,302`).
  - "30 napos átlagod: 8 740" (`RutinSteps.swift:600`).
  - Loader lines "Felső–alsó, 8 hét, 32 edzés" and "28 étkezés a kedvenceidből" (`RutinMotion.swift:590,592`).
- **Typo**: "Nasi" in the recipe filter (`:1244`).

### 2. TDWizard (`Boop/Testadatok/TDWizard.swift`)
It is used in onboarding only when the Rutin is off, `first: 4` (`OnboardingFlow.swift:75-77`).
- **Steps 1-3**: 1 Üdv ("Állítsuk be együtt"), 2 Alapadatok (Nem / Születési dátum / Magasság), 3 Mérlegelés (Mai súly és testzsír). These are skipped in onboarding because `ProfileStep` and `WeightStep` already asked 2-3.
- **From step 4**: 4 Életmód, 5 Cél ("Merre tartasz?"), 6 Tempó (skipped for Tartás), 7 Alvás ("Mikor kelsz?" or "Mikor fekszel le?"), 8 Összegzés ("Mentés").
- **Chrome**: back button, progress dots ("Beállítás · n / m") and a "Kilépek" X.
- **Overlap with the Rutin wizard**: sex, birth date, height, weight and body fat (onboarding, then Rutin step 1 again), activity level and steps (Rutin 3 = TD 4), goal and tempo (Rutin 2 = TD 5-6), sleep anchor (Rutin 20 = TD 7).

### 3. Permissions: when each is asked
- **Notifications** (`UNUserNotificationCenter.requestAuthorization([.alert,.sound])`, not provisional) has a single call site, `Boop/Nap/BedtimeReminder.swift:61`. It is reached through `center.request()` from:
  - **Habit chain reminders** (`Boop/Szokasok/SzokasReminders.swift:34`): Rutin approve → `applyLancaid` → `SzokasReminders.refresh(askPermission: true)` (`RutinSteps.swift:150`). This puts the system dialog **inside onboarding**, over the finale, with no priming screen. It fires only if the Láncaid step was not skipped and chains exist. Also fired by `SzokasVarazslo.swift:199` and `SzokasokRoom.swift:259`.
  - **Daily-loop check-in reminders** (`Boop/Ritmus/RitmusReminders.swift:85`, gated at `RootView.swift:428`): after the first saved check-in or close.
  - **Custom Emlékeztetők** (`ReminderScheduler.swift:150`): after an edit.
- The system prompt is skipped in DEBUG previews (`BedtimeReminder.swift:56`).
- **AlarmKit** (`AlarmScheduling.swift:65`) is asked when an "alarm"-strength reminder is saved (`ReminderScheduler.swift:141`) or at `Edzes/RestEndSheet.swift:74`. Its purpose text is in `Boop-Info.plist:7`.
- **Remote push**: `registerForRemoteNotifications` runs at every sign-in and launch (`App/BoopAppDelegate.swift:21,33`) without asking for alert permission. The only server push adapter I found is `MealDraftReadyPushAdapter`; I did not verify others.
- **Microphone and speech** are asked on the first voice-journal recording (`VoiceJournal.swift:144-147`, `:188`).
- **Camera** (`Etel/PhotoCapture.swift`) is asked on first use through the system picker. The photo library goes through `PhotosPicker`, with no permission prompt.
- **Location**: none. CoreMotion is used only for orb decoration, with no prompt.
- **Priming**: only Health and calendar (`PermissionsStep`, which you already read). Notification, microphone and camera have none.

### 4. HealthKit and purpose strings
**Read types** (`HealthKitReader.swift:21-34`): steps, walking and running distance, active and resting energy, exercise minutes, time in daylight, heart rate, resting heart rate, walking average heart rate, heart-rate variability, one-minute heart-rate recovery, respiratory rate, blood oxygen, sleeping wrist temperature, VO2 max, sleeping breathing disturbances, body weight, body fat, lean mass, sleep analysis, mindful sessions, state of mind (mood) and workouts. Read-only, no write.

**Purpose strings** are in `Boop.xcodeproj/project.pbxproj:227-231` (the same lines repeat in the second build config) and `Boop-Info.plist:7`:
- Health: "A Boop az alvásodból, a mozgásodból, a pulzusodból, a testsúlyodból és a hangulatodból mondja meg, milyen napod lesz."
- Calendar: "A Boop a naptáradból látja, mennyi időd marad edzésre és evésre."
- Camera: "A Boop a kamerával lefotózza az étkezésedet, a termék címkéjét vagy a vonalkódját, hogy ki tudja számolni, mit ettél. A képet a Boop elemzi, és a naplódban marad."
- Microphone: "A Boop a hangodat csak arra használja, hogy leírja, amit mondasz."
- Speech: "A Boop a telefonon írja le, amit mondasz, hogy a napod mellé kerüljön."
- AlarmKit: "A Boop az általad beállított ébresztőket így tudja megszólaltatni, akkor is, ha le van zárva a telefon."
- All of these say "Boop", and so do the system dialogs. There is no notification string (none is needed).

**Backfill**: 60 days (`HealthSync.swift:82`; heart rate 14 days, `:83`). It sends `ingestSleepNights`, `ingestDailyMetrics`, `ingestWorkouts`, `ingestHealthSamples` and `replaceCalendarDays` (the calendar covers 60 days back plus 8 ahead). The generated client does not show me the exact URL paths.

**After "Most kihagyom"**: `HealthLink.connected` stays false and there is no later nag. The way back is the empty card on Ma, "Még üres a napod" with the button "Összekötöm" (`Nap/NapView.swift:324`), shown only while there is no morning brief:
- Old shell: `Boop/Ma/MaPage.swift:70`.
- Porcelán shell: `Boop/Porcelan/Ma/PMaPage.swift:66`.
- `ConnectCard` itself is used in `Nap/NapView.swift:126,146,188`. `Test/TestPage.swift` also hosts a connect cover.
- Once a brief exists the card disappears.

### 5. Session and OnboardingModel
**Session** (`BoopKit/Sources/BoopCore/Session.swift:26`) has states loading, signedOut, offline, needsOnboarding(Me) and ready(Me).
- `needsOnboarding` is decided by the server's `/me` field `onboarded` (`:148-149`). On the backend that is `onboarded_at != null`, set by `POST /api/auth/onboarding-complete` (`AuthService.java:173`).
- `markOnboarded()` (`:88`) just re-reads `/me`.

**OnboardingModel.start()** (`OnboardingModel.swift:23-38`):
- It calls `GET biometric profile`. If `sex` is null, the step is profile.
- Otherwise it calls `GET weight logs`. If the list is empty, the step is weight; if not, it calls `finish()` (onboarding-complete) and goes straight to finishing.
- A profile error shows the failed screen "Most nem érem el az adataidat." with "Újra próbálom". It never falls back to the form. 401 signs the user out.
- Saves: profile via `upsertBiometricProfile`, weight via `logWeight`, which retries without double-logging.
- There is no activity-level default in this model. In the Rutin and TD wizards it comes from the profile, falling back to Mixed.

**Resume point and kill mid-onboarding (important)**:
- `completeOnboarding` is called **before** Connect, Rutin and hello (`OnboardingModel.swift:68-74`). The server flag flips there.
- `markOnboarded` only reloads `/me`, after hello plus 2.4 s (`OnboardingFlow.swift:92-94`).
- If the app is killed during Connect or the Rutin wizard, the next launch sees `onboarded = true` and goes straight to the shell. Connect and the Rutin are never offered again except through the Ma cards.
- Rutin: the Ma card shows "Folytasd (n / 22)", from the saved local draft. The draft is device-local.
- Health: the "Összekötöm" empty card.
- A kill during profile or weight resumes correctly.

**Splash and OfflineView** (`RootView.swift:485-514`):
- Splash is only the Boop dot, with no text.
- OfflineView shows "Nem érem el a szervert." and "A belépésed megvan, csak most nem jön válasz. Nézd meg a netet, és próbáld újra." with the button "Újra próbálom".
- Hello screen (`OnboardingFlow.swift:122-139`): "Minden megvan" / "Szia, Boop vagyok" / "Innentől én viszem a reggeleidet." / "Holnap reggeltől én kezdem a napod: az alvásodból, a naptáradból és a tervedből mondom meg, mire figyelj…". It is auto-timed, with no button, and it says this even if Health was skipped.

### 6. The first minutes on Ma
The default shell is the **old one**: Porcelán is off by default (`PCLook.swift:15-16`, `PorcelanShell.swift:19`) and is switched on through the Fiók sheet's "Új kinézet" row.

The page structure is identical in both shells, driven by `maSections` (`Ma/MaSections.swift:11-23`). Without a brief, the brief-gated blocks (Boop message, day carousel, timeline) are absent. What shows:
- **Score dials** with no values. The old shell uses a "nodata" hero (`MaPage.swift:162`), the Porcelán shell `PCDial` with nil values (`PMaPage.swift:191`).
- **Rutin card** (`RutinMaCard`, `Rutin/RutinHub.swift:113-137`):
  - After approving: "Rutin · indul: …" / "Hamarosan indul a Rutinod", or the running scene.
  - After leaving the wizard: "Rutin · félbehagyva" / "Folytasd (n / 22)".
  - Never started: "Építsük fel a Rutinod" / "Kb. 10 perc, és mindent beállítok…".
- **Szokások card** (once the habit store has a snapshot), the **Szakértők row**, and the **Heti tanulás / Testadatok nudge card** (only if the TD card exists).
- **Empty card** (`NapEmptyState`, `BoopCore/NapEmptyState.swift`, copy in `Nap/NapView.swift:321-346`). It depends on connection state:
  - **(b) Health skipped**: "Még üres a napod — Kösd össze az Egészséget és a naptárat, és holnap reggeltől én viszem a napodat." with "Összekötöm".
  - **(a) Connected**: "Olvasom az elmúlt 60 napot" while syncing. Then, with fewer than 14 nights, "Még ismerkedem a ritmusoddal — Minden éjszakával pontosabb leszek…". A brand-new user without watch data lands here for about two weeks. If the calendar has no rows: "Már csak a naptárad hiányzik". Otherwise: "Holnap reggel jön az első üzenetem".
- There is no checklist or "first steps" card and no tour.

**Chat on day one**: there is no first message from the companion. The empty chat says "Ismerem a napjaidat. Miről beszéljünk?", plus suggested questions and a greeting (`BoopChat/BoopTabView.swift:371-373`). That is untrue for a new user. The composer prompt is "Kérdezd Boopot…" (old) or "Kérdezz Atlastól…" (Porcelán).

**Check-ins**: nothing proactively opens one. The first check-in is reached from the Napló "Mai négy" (moments 06:30, 10:00, 14:30, 20:00) or by notification, and the notifications only exist after permission is granted. Defaults (`BoopReminderSettings.swift:17-23`):
- Check-in notifications are on: morning 7:30, noon 12:30, afternoon 16:00 ("Reggeli / Déli / Délutáni kitöltés", body "Mennyi energia van benned most? · 6 kérdés, fél perc").
- The evening close is on, 75 minutes before the bedtime target (21:30 fallback).
- The bedtime reminder is **off** (opt-in).
- Habit chain reminders are on (`HabitReminders.swift:22-23`: morningOn and eveningOn true), at wake+10 and bed−60.
- All of these are scheduled only after the notification permission is granted. That first happens at the Rutin's Láncaid approve, or after the first saved check-in.
- I found no weekly-review notification and no morning-briefing notification. The brief appears in-app from "tomorrow morning".

### 7. Sign-in
- **Methods**: e-mail and password only. I found no Sign in with Apple, passkeys, forgot-password, Face ID or biometric lock. The backend has `change-password`, but the iOS app never calls it.
- **Invite code**: sent with `/register` (`Session.swift:124-134`). There is no pre-validation endpoint, so errors appear only after submit.
- **Errors** (`BoopCore/APIErrorText.swift:24-33`):
  - badCredentials: "Hibás e-mail cím vagy jelszó."
  - inviteInvalid: "Ez a meghívókód nem érvényes, vagy már felhasználták."
  - emailTaken: "Ezzel az e-mail címmel már van fiók. Lépj be inkább."
  - offline: "Nem érem el a szervert. Nézd meg a netet, és próbáld újra."
  - server: "Valami félrement a szerveren. Próbáld újra pár perc múlva."
  - field errors: the server text.
- **Account deletion**: none. The Fiók sheet (`Shell/AccountSheet.swift`) has only Mit tud rólam, Kinézet, Új kinézet and Kijelentkezem.
- **Welcome screen**: no pre-sign-in welcome or promise. `AuthFlow` shows a "boop" wordmark, "Jó újra látni" and "Lépj be a Boop-fiókoddal." (`AuthFlow.swift:7`), even for a new registrant. After expiry it shows "Lejárt a belépésed. Lépj be újra – minden adatod megvan."

### 8. DEBUG switches and tests
- **Launch arguments**: `-preview onboarding|shell` (`Session.swift:92`), `-previewStep weight|hello|connect|wizard|<else = profile>` (`OnboardingFlow.swift:27-34`), `-register` (`AuthFlow.swift:32`), `-previewRutin` (`RootView.swift:65`), `-porcelan YES` (`README.md:112`), `-holdLoading YES`, `-previewNoBrief` (`PreviewTransport.swift:82`). There is no previewStep for the Rutin wizard, and the Rutin has its own `previewRutin` root.
- **Tests**:
  - `BoopKit/Tests/.../OnboardingModelTests`, `SessionTests`, `APIErrorTextTests`.
  - `BoopTests/AuthFormTests`, `BoopTests/ConnectCopyTests`.
  - `HealthSyncTests`, `NapEmptyStateTests`.
  - `RutinModelTests`, `RutinTests`, `RutinCloseTests`, `TestadatokPathTests`.
- Nothing visible covers kill-mid-onboarding or the notification priming path.

### 9. Count on the default path (Rutin on)
- **Register**: 4 fields (invite, e-mail, password, name).
- **Profile**: 3 inputs. **Weight**: 1.
- **Connect**: 2 screens (permissions, backfill) plus Apple's own Health and calendar sheets.
- **Rutin**: 28 pages, 27 taps, roughly 35-45 individual inputs, plus the system notification prompt.
- **Hello**: about 3 s, automatic.
- **Total**: about 38 screens from first launch to Ma, and about 45-55 inputs and decisions.
- **Asked more than once**:
  - Sex, birth date, height and weight: onboarding, then Rutin step 1 again (editable).
  - Goal, tempo, activity level and sleep anchor: Rutin and TDWizard, which is shown only when the Rutin is off.
  - Meals per day: Rutin only.

### Flags (first-time-user dead ends and the old name)
- **Dead ends**:
  - The Connect and Rutin flow cannot be resumed after a kill. The server flag is set before them.
  - A silent "Tovább" at Rutin step 8 when the candidates fail to load.
  - Hard-coded demo numbers and "Röplabda" in the Rutin for a stranger.
  - The Ma "learning" state for about 14 nights.
  - The hello screen promises a morning start even when Health was skipped.
  - No account deletion and no password reset.
  - The notification dialog surprises the user at the end of the Rutin, with no priming.
- **"Boop" in visible strings**:
  - Sign-in: "Boop" (eyebrow), "boop" (wordmark), "Lépj be a Boop-fiókoddal."
  - Hello: "Szia, Boop vagyok".
  - Backfill and Permissions hints: "Egészség app › Megosztás › Appok › Boop", "Beállítások › Boop › Naptárak".
  - Rutin wizard: "Boop hipertrófiás, vagyis izomépítő edzést ad.", "Boop ajánl egyet…", "Nem tudom még — Boop, javasolj", "Boop írjon hozzá", "Boop recepteket ír…", "Boop ajánlása", "Boop választ receptet", "a szaggatott helyre Boop választ", "…a menü, a receptek és Boop javaslatai ezt kerülik", "nem Boop ajánlásaként".
  - Chat: "Kérdezd Boopot…" (old shell only).
  - All Info.plist purpose strings.
  - TDWizard has no visible "Boop" except via `VKBoopDot`.
  - The product is meant to be called "Atlas".
- **Staleness**: I did not check docs against code, so there are no flags.
