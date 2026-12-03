# Boop Edzés — add and watch a technique video during a workout

> bd `mezo-r36n9.234` · epic `mezo-r36n9` · 2026-11-30 · owner decisions #148–#152 · **approved by
> the owner 2026-11-30**, including the §9 design calls · **spike look, card B and Instagram on the sheet approved
> 2026-12-01** (#179, #181, §7.1) · medium change (phone + one contract field) · plan `2026-12-01-boop-technika-video.md` approved 2026-12-02 (#185) · next: build on a green main, after `mezo-r36n9.235` and `.240.9`

## 1. Intent — why

The owner: „Edzés közben tudjak technika videót hozzáadni". The server can store one video link per catalog exercise,
but no screen in the app shows or edits it, and the Technika sheet sends him to the retired web app. 16 exercises
already have a video (12 Instagram, 4 YouTube; a full count, 2026-11-30). His reason beyond that sentence was not asked.

## 2. Goals · non-goals · anti-goals

**Goals**
- Add, watch, replace and remove a video link from the Technika sheet, during a workout and from the block's days.
- Reach an existing video in one tap from the exercise card.
- Never affect the running workout: sets, entered values and the rest timer carry on.

**Non-goals:** own recordings or uploads; offline video; more than one video per exercise; video on the rest, closing,
swap or briefing screens; videos in history; other sites; search inside Boop; server-side link checking.

**Anti-goals:** a video that starts by itself; Boop asking for or handling an Instagram/YouTube password; controls drawn
over the YouTube player; a link saved to the wrong exercise because two names match; a dead end when a video won't play.

## 3. Owner decisions

| # | Decision | Words |
|---|---|---|
| 148 | Links only; own recordings are out of scope | „Csak link" |
| 149 | YouTube and Instagram both play inside Boop; opening outside stays as a fallback | „Mindkettő bent" |
| 150 | One tap from the exercise card when there is a video; everything is managed on the Technika sheet | „Kártya + Technika lap" |
| 151 | The same sheet also opens from the exercise settings in Edzés → Blokk → Napok | „A blokkban is" |
| 152 | Both play on the Technika sheet itself; the spike shows Instagram both ways | „Mindkettő a lapon" |
| 179 | The spike's look (§7.1), with card B: the exercise photo is the video button | button „Igen, mindegyik" |
| 181 | Instagram stays on the sheet; the full-screen window is not built | same answer |

For #149 the recommendation was to open Instagram outside. The owner was told that Instagram may ask for a login, not
start, or break later. Everything else the owner can feel is listed in §9 and was
approved with this spec („Jóváhagyom").

## 4. Prior art

The recon agent did not read every source in full. The level of evidence is stated for each item.

- **YouTube, read:** [required minimum functionality](https://developers.google.com/youtube/terms/required-minimum-functionality)
  and the [IFrame API](https://developers.google.com/youtube/iframe_api_reference). In-app playback uses the IFrame
  player in `WKWebView`, which must identify the app (Referer, set through an HTTPS base URL built from the app id).
  Without that it fails with error 153. Minimum 200×200; nothing may cover the player. Errors: 2 bad id, 5 player,
  100 removed/private, 101/150 embedding disabled. **Adopted**, with our controls outside the player. Shorts are not
  mentioned in those pages, so the spike tests them.
- **Instagram, search snippet only:** a [Meta post of 2026-06-15](https://developers.facebook.com/blog/post/2026/06/15/tokenless-access-to-meta-oembed-apis/)
  says public oEmbed needs no token; older docs say it does. oEmbed returns HTML, not a video file. **Not relied on.**
  Not tested when this was written; on the owner's phone a public reel and post played on the sheet without a login
  (§7.1). There is no known reliable
  way to tell a private or removed post apart.
- **Pasting, search snippet only:** SwiftUI [`PasteButton`](https://developer.apple.com/documentation/swiftui/pastebutton).
  **Adopted** next to a text field; Boop never reads the clipboard by itself. Whether iOS still asks in some cases is
  unverified.
- **Gym apps, search snippets only:** [Hevy](https://help.hevyapp.com/hc/en-us/articles/35700328894103) supports media on
  custom exercises. No evidence was found for Strong, Fitbod or RP. Nothing is copied.
- **Rejected:** own recordings (#148); extracting video files from either site; an in-app browser for both (§6).
- **Unverified, so tested on a phone:** what playback does to music, and YouTube oEmbed status codes (not used).

## 5. Design

### 5.1 Which exercise the video belongs to

A video belongs to a **catalog exercise**, so it follows the exercise across days and blocks. The catalog is shared:
a change is also seen by the other account. Only an OWNER can change a built-in exercise's video; a user-made exercise
can be changed by its author or an OWNER. `mediaEditable` already tells the phone which applies.

- **Match by catalog id only, for showing and writing videos.** Never by name. The stills keep today's name lookup when
  there is no id, so nothing disappears.
- Add optional `catalogId` to the `TodayExercise` contract and the phone's types. **`mezo-r36n9.235` needs the same
  field** (its §5.8); whichever builds first adds it, and the other reuses it.
- `SessionExercise` gains optional `catalogId` and `videoURL`, so a saved workout knows its video offline. Both are
  optional so an older `workout.json` still restores; on restore, missing ids are filled from today's plan by exercise
  **row id**. Every way an exercise enters the session sets the id, including **both** swap paths
  (`swap(_:forId:name:muscle:)` takes no catalog id today). A swap never keeps the old exercise's video.
- **No catalog id:** the sheet shows the stills/note and „Ehhez a gyakorlathoz nem menthető videó.", with no add
  control and no card button. All 37 exercises in the owner's active block have an id. 30 of the 316 stored exercise
  rows across all users and plans do not; whether the player can meet one was not determined.
- **Shown link, in order:** the last successful save in this run → the loaded catalog → the copy from today's plan or
  the saved workout. A **null** in a higher source counts as „no video"; it does not fall through to an older link.
- `EdzesStore.loadCatalog` marks itself loaded **before** its request, so one failure blocks every retry. Set it only
  on success. After a save, replace that row in `catalog` and update matching session rows from the response.

### 5.2 Links

A pure `TechniqueVideoLink` parser in `BoopCore` accepts the shapes the server accepts, plus YouTube links where `v=`
isn't the first parameter. It returns the provider, id and an **https** link:

| Pasted | Saved |
|---|---|
| YouTube watch, `youtu.be`, embed, live | `https://www.youtube.com/watch?v=<id>`, plus a valid start time (`t`/`start`) |
| YouTube Shorts | `https://www.youtube.com/shorts/<id>`, plus a valid start time |
| Instagram reel(s), post, tv | `https://www.instagram.com/<reel\|p\|tv>/<id>/` |

Tracking parameters (such as `si` and `igsh`) are dropped. Anything else stays unsaved, with a sentence under the field:
„Ez nem YouTube- vagy Instagram-videó linkje." Instagram **share** links (`instagram.com/share/…`) match the server's
pattern, but the last part may not be the post's id. They are not accepted as a post. The sheet says „Ez megosztási
link. Nyisd meg, és onnan másold ki a bejegyzés linkjét." The spike checks which link the Instagram app's copy action
gives; if it's the share form, the plan must handle it and the owner is told. The server pattern stays as it is. Already saved links are
parsed the same way; one that cannot be parsed is not embedded but stays openable outside, replaceable and removable.

### 5.3 The Technika sheet

One shared sheet, opened from the player's card button, the player's „…" menu and the block's exercise settings. From
top to bottom: rest line (player only, while resting) · video · its actions · stills · note. The „Videót a weben tudsz
hozzárakni" line goes; „A képek a gyakorlattárból jönnek." stays when there are stills. In the block there is no
session note, so that part is hidden.

Text sketch (the spike settles the look):

```
 FEKVENYOMÁS
 Technika                       Pihenő 1:24
 ┌───────────────────────────────┐
 │        ▶  YouTube-videó         │   starts on tap
 └───────────────────────────────┘
 Megnyitás kint · Csere · Törlés
 [ Kiinduló ]  [ Végpont ]
 Jegyzet …
```

- **Add / replace:** „Videó hozzáadása" or „Csere" opens an inline field with a paste button, „Mentés" and „Mégse".
  Pasting only fills the field; **nothing is saved without a tap on „Mentés"**. The old video stays until the save
  succeeds. There is no separate preview before saving.
- **Remove:** „Törlés" sends null. After success the sheet offers „Visszavonom" until it closes; that saves the old link
  again. If undo fails, the offer stays with the error.
- **While saving:** the controls are locked and the sheet stays usable. A second tap sends nothing. If the sheet is
  closed, the request finishes and updates the store, but shows nothing on another exercise.
- **The card button** is the exercise's own photo on the lifting screen (58 pt, card B, #179), with a small white play
  badge at its bottom right corner. The badge and the tap appear only when there is a video link; otherwise the photo
  is as today. No control and no line of the name moves.
  It opens the sheet and does **not** start playback. VoiceOver: „Technikavideó megnyitása". Tap area ≥ 44 pt.
- **Read-only:** when `mediaEditable` is false, the video can be watched but not changed. While the catalog is
  unknown, editing is off, but a known link still plays.

### 5.4 Playback

- **Nothing from YouTube or Instagram loads until the owner taps play.** Before that the sheet shows our own card with
  the provider's name, with no remote thumbnail. At most one web view exists. Closing the sheet, replacing or removing
  the video stops playback and releases it. Boop sends no account or workout data to either site; they get what any
  embedded page gets (such as the IP address and the app identity YouTube requires), and may set cookies.
- **YouTube:** the official IFrame player, inline, at a compliant size, with its own controls and nothing over it. It
  starts **muted** and at the saved start time; sound is turned on with YouTube's controls.
- **Instagram:** the post's embed on the sheet. Boop cannot control its sound or layout. **No login happens in the
  embedded view:** a login page is blocked and the sheet offers opening outside. Links that leave the embedded player
  or post open outside, and only after a tap.
- **Fallback, not picked (#181), so not built:** Instagram opens full screen in Apple's in-app browser
  (`SFSafariViewController`), presented from the Technika sheet. Any login there is between the owner and Instagram;
  Boop can't see it. Closing it returns to the sheet. It worked on the phone too (§7.1), so it is the known way back if
  Instagram changes; using it then needs a new owner decision.
- **„Megnyitás kint"** is always there for a saved link: it opens the provider's app if iOS routes the link there,
  otherwise the browser.

### 5.5 The running workout and the rest timer

- The sheet only reads the session; it never changes its step, sets or entered values. The card and sheet belong to
  one exercise id. If the workout moves on while the sheet is open, the sheet stays on its own exercise.
- The rest is stored as an end time, so it keeps counting while the sheet is open, in the background and after the app
  is killed. The sheet covers the player's timer, so it shows its own line, „Pihenő 1:24", from the same end time,
  including rests inside a technique set. At zero it says „Lejárt a pihenő", and the video keeps playing until he
  closes it. This line is never on top of the player.
- The rest-end notification/alarm and the Live Activity stay exactly as they are, including their foreground
  behaviour and permissions. The alarm is not armed while the app is in the foreground. The build checks on a phone
  what is heard when the rest ends over a video; a new sound needs the owner's decision.
- Going outside, locking the phone or a call must not change the workout. Returning must not restart the video by
  itself. Boop does not set its own audio session for this; if playback stops music even when muted, or music doesn't
  resume, the owner is told at the spike.

### 5.6 Outside the workout

`DayEditSettingsSheet` (Edzés → Blokk → Napok → an exercise) gets a „Technika" row that switches to the same sheet,
using the row's exact `catalogId`. A video saves at once; it is **not part of the block draft**, so it doesn't mark
the plan as changed, isn't undone by discarding the draft and needs no „Mentés" of the block. It must also work when
the day is locked by a running workout: the lock protects the plan, and a video doesn't change it. Closing the sheet
returns to the day with the unsaved edits intact.

### 5.7 States

| State | What the owner sees |
|---|---|
| No video | „Még nincs technikavideó" and „Videó hozzáadása" (if it can be changed) |
| Link known | Our card with „YouTube-videó" or „Instagram-videó" and a play button |
| Catalog loading | A known link works at once. Otherwise a loading row for the video; the stills/note don't wait |
| Catalog failed | A known link still works. Otherwise „Nem tudtam betölteni a videó adatait" and „Újra"; never „nincs videó" |
| Player loading | Progress in the player's place. If it isn't ready after 10 s: „Lassan töltődik" with „Újra" and „Megnyitás kint"; loading continues |
| Offline | The link, stills (if cached) and note stay. „A videóhoz internet kell." Play can be retried. Saving fails at once, the typed link stays, and nothing is queued |
| YouTube 100 | „Ez a videó már nem elérhető, vagy privát." + replace / open outside |
| YouTube 101/150 | „Ezt a videót csak a YouTube-on lehet megnézni." + open outside |
| YouTube 2 / 5 / 153 / other | „Nem sikerült lejátszani." + „Újra" / open outside. 153 is our bug, not a bad link |
| Instagram won't show | „Ha nem indul el, nyisd meg kint." It's always under the post, because Boop can't reliably tell why it fails; it never says the post was deleted |
| Save 400 / 403 / 404 | Not accepted link / „Ennek a gyakorlatnak a videóját nem módosíthatod." / „Ez a gyakorlat már nincs a közös listában." The old video stays |
| Save: other error, timeout | „Nem tudtam elmenteni. Próbáld újra." If it's unclear whether it arrived, reload the catalog before showing the result. 401 uses the app's existing sign-in handling |

A failed player **never** removes or changes the saved link. Saving is online-only, as with an exercise swap: no outbox
kind. Two devices: the last save wins.

### 5.8 Contract and client

The server behaviour, validation and database stay the same; no migration. The only server change is mapping the
existing catalog id to `TodayExercise.catalogId`. `PUT /api/train/exercises/{catalogId}/video` sends
`{"videoUrl": "<link>"}` or an **explicit** `{"videoUrl": null}`, because an encoder that drops nil would send `{}`.
The existing endpoint is expected to treat a missing value as a removal too, so a bug here could delete a video. The
response's `ExerciseCatalogItem` is the new truth. Use `RawJSONClient` or add the operation to the generator filter;
the plan picks one and covers the 400, 403 and 404 mappings. `PreviewTransport` gets the operation and every state in §7.

## 6. Approaches

| Approach | Trade-off | Outcome |
|---|---|---|
| **Both on the sheet:** YouTube IFrame + Instagram embed | Everything in one place, with the stills and the note. Instagram is the most uncertain | **Picked** (#152) |
| YouTube on the sheet, Instagram full screen in an in-app browser | More room for Instagram, but two behaviours, and it covers the workout | Shown in the spike, not picked (#181) |
| Both full screen in an in-app browser | Simplest and consistent, but shows YouTube's whole page and covers the workout | Not picked |

## 7. What the simulator spike must show

A throwaway spike with invented, real-looking content, on its own branch and in its own file. `mezo-r36n9.235`'s
throwaway spike (`spike/boop-napi-rekord`) is left alone:

1. the lifting card with and without the button, with a long name, at the smallest iPhone width;
2. the sheet with no video, a YouTube video, an Instagram video, while adding/replacing (including a wrong link) and
   after removing (undo), each with and without stills;
3. the rest line counting, then „Lejárt a pihenő", above the video;
4. loading, catalog error, offline, YouTube unavailable / embedding disabled, save error, read-only and no catalog id;
5. the block's settings row and the sheet opened from it;
6. the largest Dynamic Type size, VoiceOver order and labels, and reduced motion.

**On the owner's phone, before the spike is approved** (the simulator can't settle these): public YouTube watch and
Shorts links; public Instagram reel and post links **on the sheet and in the full-screen window**, without a login;
the link that Instagram's copy action gives; music before, during and after (muted and with sound); lock/unlock;
opening outside and returning. Use invented or public test links, not the owner's saved ones. A phone install is
exclusive and must use the existing bundle id. If the phone check can't run, say so; the Instagram choice stays open
and the build doesn't start. A spike must not save to production.

### 7.1 Spike and phone results (2026-12-01)

Throwaway branch `spike/boop-technika-video` (code as tested on the phone: `dbfcfafd9`, file
`ios/Boop/Edzes/TechnikaVideoSpike.swift`). **Never merge it:** there `BoopApp` starts only the spike, and the widget,
Live Activity and alarm intents do nothing. Pictures (invented content) are in
[`assets/technika-video/`](assets/technika-video/): `1-kartya` (no video, A, B with a long name, B with a short name),
`2-technika-lap`, `3-piheno-blokk-lejatszas`, `4-allapotok`, `5-mentes-jogok`, `6-legnagyobb-betu`. The sheets show the
kit's empty photo, not real stills. Some pictures were taken before a later small fix (a replace now keeps „Megnyitás
kint"; the rest line wraps at the largest text).

**Approved look.** Card **B**, because at 375 pt card A (a separate 44 pt button) turned a three-line name into five
lines and pushed „Kész" down, while B moved nothing. The sheet: a rest line (rounded box, timer mark, mono time), one
hero card with our own poster (painted landscape, white play button, provider name, „Némítva indul" for YouTube) and
its actions as quiet capsules, then the stills and the note. The editor opens inside the same card; errors go under
the field. In the block's settings a „Technika" card („Videó és képek", then the provider) switches to the sheet,
which gets a „Beállítások" way back.

| Check | Result |
|---|---|
| Phone: YouTube watch, start at 20 s, Shorts; starts muted, sound can be turned on | Owner reported good |
| Phone: public Instagram reel and post, on the sheet **and** full screen, without a login | Owner reported good |
| Phone: music before, during and after | Owner reported good. **What the music did was not recorded** |
| Phone: lock and unlock; opening outside and returning | Owner reported good |
| Phone: 30 s rest running out over a playing video | Owner reported good |
| Phone: which link form Instagram's copy gives | **Not recorded** (no text or picture came back). The spike plays only post-form links, so the pasted links that played had that form |
| Phone: owner's data after the normal app went back | Owner confirmed it is there |
| Simulator: states of §7 items 1–5 at 375 pt; YouTube watch and Shorts played on the sheet; the rest line reached „Lejárt a pihenő"; a block edit (8→9) survived the sheet and back | Observed. Stills on/off only compared for no video and YouTube |
| Simulator: largest text on the card, the sheet (video, rest, wrong link) and the block settings | Observed, other states not |
| VoiceOver heard; reduced motion honoured; poor signal | **Not checked** (labels are in the spike; VoiceOver was offered on the phone) |

„Owner reported good" is one button, „Minden jó volt", which the owner had been told covers the first six phone items.
It came without details, a log or pictures. The build must check the not-recorded and not-checked rows again (§10).
At the largest text, long exercise names break mid-word (the copied player head does this without the button too) and
the block's steppers are crowded (the app's existing stepper); both are outside this spec.

**How the spike did it, not owner decisions:** YouTube through the IFrame API with an `https://io.mrkuhne.boop` base
URL and `origin`; Instagram through its `/embed/` page in an iframe; a fresh non-persistent web store per player, so no
login carries over; navigation to Instagram, Facebook or Google sign-in pages cancelled; 520 pt height for Shorts,
Instagram's own reported height between 300 and 1100 pt. The plan may choose differently within §5.4.

**Restore:** the phone has the saved build of `c9cc40591` (with `.232`/`.233`), not current main, because
`mezo-r36n9.240` forbids a phone install until `.240.4` is settled. Its profile expires 2026-12-04, 10:42 UTC.

## 8. Codebase terrain

Affected: `train` (contract + today mapping) and Boop Edzés (player, store, block page). Line numbers are from
`a0ec3e6c2`. The items marked † come from the recon agent and were not re-checked.

| Area | Where |
|---|---|
| Endpoint, rights, null | `api/feature/train/train.yml:1198` (operation), `:4939` (pattern); `ExerciseCatalogService.setVideo`, `mediaEditableOrThrow` |
| Today mapping | `TodayExercise` in `train.yml` (~`:5290`); `WorkoutService.java:272-346`†; the video is looked up live by `CatalogMediaResolver`† |
| Player | `ios/Boop/Edzes/WorkoutPlayer.swift`: exercise card `:236`, sheet presentation `:175`, `PlayerSheet` ~`:892`, menu `:1043`, `techniqueSheet` ~`:1211` |
| Session | `BoopCore/Train/WorkoutSession.swift`: `SessionExercise` `:94`, built at `:246` and `:647`, swaps `:518`, `:554` |
| Catalog and models | `EdzesStore.loadCatalog` (~`:555`), `swapExercise` `:166`; `TrainModels.swift:168`, `:500`; `TrainClient.swift:194`, `:299` |
| Block | `EdzesTerv/BlockBuilderPage.swift:105` (sheet), `:1112` (row tap); `DayEditSheets.swift:44`, `:99`; `BlockDraft.swift:141` (`catalogId`) |
| Client | `PlanTransport.swift` (`RawJSONClient`); `openapi-generator-config.yaml` (allow-list)†; `Connect/PreviewTransport.swift` |
| Rest | `Edzes/RestEndSignal.swift` (foreground handling ~`:69-101`); `WorkoutSession.restEndsAt`† |

**Patterns to follow:** `NKSheetFrame`, `workoutCard`, `NKGlyph`, `frameProbe`; online-only writes that return a
sentence (`swapExercise`); `openURL`, already used in Pénz. A search of `ios/` Swift, plist and project files found no
`WKWebView`, `SFSafariViewController`, `AVPlayer`, `VideoPlayer` or `PasteButton`, so the web view is new here.
Deployment target: iOS 26.0.

**Traps**
- Anything shown over the player must be presented from the player; the room can't present while its cover is up†.
  The block's settings sheet should switch to the Technika sheet instead of stacking on it.
- Saved workouts must still restore, so new `SessionExercise` fields are optional and covered by a decode test.
- Contract changes need `openapi.yaml` synced and `scripts/check-ios-contract.mjs` (it covers raw calls too)†. Backend
  changes need `ArchitectureTest` and the code map. A generic `send` can pick the `Data` overload†.
- The app's CI/simulator tests must not depend on YouTube or Instagram; the player sits behind a stub.

**Overlap with other work**
- **`mezo-r36n9.235`** (spec and look approved and merged, not built yet): the same `TodayExercise.catalogId` field. Both change
  `WorkoutPlayer.swift` (they: verdict card and Rekordok; here: the exercise card, the menu entry and the Technika
  sheet, next to Rekordok) and likely `TrainModels.swift`, `TrainClient.swift`, `EdzesStore.swift`, the contract files
  and the `WorkoutService.java` today mapping. **Build them one after the other.** The second rebases and reuses the
  field. Follow `mezo-r36n9.235`'s approved
  look (its §5.9) on shared screens.
- **`mezo-r36n9.113`** is still in progress and lists `BlockBuilderPage.swift` in its Owns. Clear this before building
  §5.6. If that blocks, the in-workout part may ship first; the ticket stays open until the block part ships too.
- **`mezo-r36n9.232` and `.233`** are on main and awaiting the owner's phone check. Leave their behaviour alone, and
  re-test their flows when the shared player changes.

## 9. Design calls the owner can feel — part of the approval

1. One video per exercise, the same on every day and in every block. The other account sees changes too.
2. A video starts only on a tap. YouTube starts muted; Instagram's sound is up to Instagram.
3. No Instagram login on the Technika sheet: if it asks for one, the owner opens the video outside.
4. The sheet shows the rest counting down. When it ends, the video keeps playing and no new sound is added.
5. Saving needs internet and a tap on „Mentés". Pasting alone doesn't save.
6. Removing is immediate, with no confirmation; „Visszavonom" is available until the sheet closes.
7. In the block, a video saves at once and is separate from the plan's own „Mentés".
8. An exercise without a catalog link can't have a video; Boop doesn't guess by name.
9. The video can't be watched offline.

## 10. Acceptance — what must be shown to work

- Parser: every accepted shape; parameter order; start time; stripped tracking; wrong host, wrong scheme, look-alike
  host (`youtube.com.example.com`), bad id, share link, blank text. Every accepted result matches the server pattern.
- Identity: duplicate names, a swap through both paths, a missing id, an older saved workout, a restored workout, and a
  null in a higher source. A PUT always uses the catalog id, never the exercise row id.
- Store and client: add, replace, explicit null, undo, each error in §5.7, double tap, closing while saving, a failed
  catalog load that succeeds on retry, and every open screen updated after a save.
- Backend: `TodayExercise.catalogId` for a linked, unlinked, swapped-in and running-workout exercise. The existing
  video tests (owner, author, other user, null, bad link) still pass, or any missing ones are added.
- Session: opening, playing and closing a video changes no set, entered value, step or rest end time, and no
  notification or alarm. This also holds at the end of a rest, across technique rests, and after backgrounding, a kill
  and a relaunch.
- Block: unsaved edits survive opening the sheet; saving a video doesn't mark the draft as changed or get undone by
  discarding it; it works on a locked day.
- Playback on a phone: each case from §7, on Wi-Fi and on poor or no signal; nothing loads before a tap; closing
  stops the sound and releases the web view; login pages are blocked on the sheet; opening outside works for both.
- UX/UI and performance: every state in §5.7; smallest width; largest text; VoiceOver; Reduced Motion; no web view at
  app launch or while lifting; smooth opening of the sheet (Instruments if it isn't). No emoji and no „Mezo" in
  visible text. Every existing control and data field on the touched screens is still there, except the web line.
- Gates and shipping: focused backend ITs + `ArchitectureTest`, BoopKit and Boop tests, contract and docs checks,
  the code map, feature docs and handbook page; then deploy, phone install and live check per `CLAUDE.md`.

## 11. Left to the builder

The glyph and spacing (within the approved spike), the web view wrapper and how it identifies the app to YouTube, the
generated or raw client, file and type names, and test structure. Anything that changes §3, §5.7 or §9 goes back to
the owner.
