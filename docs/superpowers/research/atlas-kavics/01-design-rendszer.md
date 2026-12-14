# ATLAS · Kavics — creative direction, design system and information architecture

> Working spec of the experiment (branch `design/atlas-kavics`, baseline `origin/main` `ebdd02570`, issue
> `mezo-r36n9.435`). Every implementer reads this file first. Brief: [00-megbizas.md](00-megbizas.md).
> Functional truth: the code and the audit reports; this file decides how it looks and where it lives.

## 1. The reference, read

Two pictures: a calm meditation home (off-white ground, one bold greeting, a hero card with a soft matte still life,
four pastel tiles with thin line icons, a ring, a quote card) and the „CALM / KIT” interface study (ivory ground,
sage / moss / mist / ivory / sand, soft relief cards, wide-tracked light caps, numbered labels, sage pill buttons,
a groove progress bar, a pressed segment). Why it works:

1. **One hue does all the acting.** Sage means „this is active / yours to press”. State is never ambiguous.
2. **Pastel tints sort, they do not shout.** A tile's tint names its family; the saturated ink of the same hue draws the icon.
3. **Hierarchy without borders.** Three ink levels, big size steps, generous air. No hairline grids.
4. **Relief is the affordance.** Raised things can be pressed, grooves hold a value, flat things are read.
5. **One natural object per screen** gives warmth; everything else is quiet.
6. **Editorial order.** Wide-tracked caps and index numbers tell the eye where to go next.

## 2. The ATLAS answer: „Kavics” (pebble)

A river pebble: matte, warm, worn smooth, pleasant in the hand. ATLAS is dense where the reference is empty, so the
system keeps the calm at the Glance layer and lets density appear only on request.

- **Signature 1 — the one-line header:** the Atlas pebble + `ATLAS` in light, wide-tracked caps, then only a
  calendar button and a settings button. No page title, no date or subtitle line (owner, 2026-12-13: *„A headed
  legyen nagyon rövid egy sor kb app név naptár ikon és beállítások és egybol jöjjön alatta a tartalom vagy nap
  választó”*). The bottom bar says where you are; VoiceOver hears „ATLAS, <oldal>”.
- **Signature 2 — relief as a rule:** `raised` = tappable, `flat` = read-only, `well` (pressed in) = holds a value
  (ring grooves, tracks, inputs, the selected tab). No exception; this is how a first-time user knows what reacts.
- **Signature 3 — numbered section labels:** `01 · A MAI NAPOD` in tracked caps, the number in the page's hue. They
  give reading order and are the only „chrome” between blocks.
- **Signature 4 — inlaid gauges:** every ring / bar is a groove pressed into the paper with the value inlaid.
- **Signature 5 — five hues, one family:** Ma sage · Étel honey · Napló mist blue · Edzés clay · Test lavender, all
  at the same low saturation. Sage is also the brand / action colour everywhere.
- **Signature 6 — the text diet** (owner, 2026-12-14, on the five main pages): *„tüntessük el a szövegeket, amiket
  fölöslegesen írunk, ahol lehet vizuálisan guage, progress, szín mondjuk el az érték irányát, mércéjét. meg ha
  valami egyértelmű nem kell kiírni, lehet gombokat használni pl mentés helyett pipa”*. So: a sentence that restates
  a number goes; a title over the obvious goes (section labels stay, ≤ 2 words); the scale is drawn — `KVRing(band:)`
  paints the good zone into the groove, `KVTrack(target:)` notches the target; state and direction are colour (the
  hue when fine, brick when off) and `KVTrend` arrows; the obvious acts are icon buttons (`KVRoundButton`, filled
  sage when `primary`): ✓ Megvan / Mentés, ▶ Indítás, + Rögzítem, → Megnézem / Tovább, ↻ Újra, ✕ Elvetem.
  Content stays (Atlas's message, names, the user's own lines). Every removed word is still spoken by VoiceOver.
  Result: about 33–58 % fewer visible words per page (Ma −33 %, Étel −46 %, Napló −45 %, Edzés −58 %, Test −42 %;
  before-shots `kepek/<page>/elotte-*.jpg`).
- **One still life per page head** (matte ceramic + a sage sprig, generated once, ≤ 1 USD in total), nothing else
  decorative. All icons and charts are native vectors.

Never: emoji, the word „Mezo”, glow effects, gradients as decoration, a card inside a card, a carousel inside a card.

## 3. Tokens (code: `ios/Boop/Kavics/Kit/KVTokens.swift`)

| Token | Light | Dark |
|---|---|---|
| `KV.ground` | `#F4EFE8` ivory | `#161A17` moss charcoal |
| `KV.surfaceHi` / `surfaceLo` (raised gradient) | `#FCF9F5` / `#F2ECE4` | `#232924` / `#1C211D` |
| `KV.well` | `#E9E2D8` | `#0F120F` |
| `KV.ink` / `ink2` / `ink3` | `#1F2622` / `#56605A` / `#636C66` | `#ECE7DF` / `#B4B6AE` / `#8C9189` |
| `KV.hairline` | black 7 % | white 9 % |
| `KV.sand` (neutral track) | `#D9CFC2` | `#2C322D` |

Hues (`KVHue`): each has `strong` (fills), `soft` (secondary fills), `tint` (tile ground), `ink` (text / icons on ground).

| Hue | strong | soft | tint (light) | ink (light) | used for |
|---|---|---|---|---|---|
| `sage` | `#5F7563` | `#A7B8A7` | `#E3EAE1` | `#46594A` | brand, actions, Ma, Regeneráció, „jó” |
| `honey` | `#C49A4A` | `#E2C88F` | `#F4E8CC` | `#7A5A1C` | Étel |
| `mist` | `#6F8FA6` | `#AFC3D1` | `#E1EAF0` | `#456379` | Napló, közérzet |
| `clay` | `#C07F5E` | `#E0B49C` | `#F5E3D8` | `#8A4E30` | Edzés, Terhelés |
| `lavender` | `#8B82B5` | `#BDB6D8` | `#E9E6F3` | `#5B5190` | Test, Alvás |
| `brick` | `#B8604F` | `#DFA89C` | `#F6E2DD` | `#9A4435` | „rosszabb”, hiba, kimaradt |

Dark: `tint` = strong at 16 % over the ground, `ink` = the soft value. Macros: protein clay, carbs honey, fat mist.

**Type** — Manrope (bundled variable font), Dynamic Type through `relativeTo`:
`display` 34 semibold · `title` 26 semibold · `headline` 19 semibold · `body` 16 regular · `bodyStrong` 16 semibold ·
`callout` 14 medium · `caption` 12.5 medium · `label` 11 semibold, tracking 1.6, uppercase · `wordmark` 12.5 light,
tracking 4 · numbers: `numXL` 44 semibold · `numL` 30 semibold · `numM` 20 semibold, all monospaced digits.

**Shape and space** — radius: card 28 · tile 22 · control 16 · chip capsule. Page margin 20. Grid 4: 4 · 8 · 12 · 16 ·
20 · 28 · 40. Between sections 28, inside a card 16–20. Touch targets ≥ 44 × 44.

**Motion** (`KVMotion`) — `micro` snappy 0.16 s (press, toggle) · `component` smooth 0.26 s (expand, chip, tab well) ·
`nav` spring response 0.38 damping 0.86 (bar morph, header, sheets) · `settle` spring response 0.55 damping 0.82
(gauges fill, numbers) · stagger 0.04 s per item, at most 6 items. Reduce Motion: every move becomes a 0.2 s fade.
Haptics: light impact on press of raised controls, `selection` on tab / day change, `success` on a save.

## 4. Components (code: `ios/Boop/Kavics/Kit/`)

`KVRaised` / `.kvRaised(radius:tint:)`, `.kvWell(radius:)`, `.kvFlat`; `KVSectionLabel(index:title:hue:trailing:)`;
`KVPillButton(.primary|.secondary|.quiet)`; `KVRoundButton(symbol:)`; `KVChip`; `KVRing` (inlaid ring gauge),
`KVTrack` (inlaid track), `KVPills` (pill row), `KVSparkline` (line + personal band), `KVMiniBars`;
`KVTile` (tinted tile: icon, title, value, sub); `KVFact`, `KVRow`; `KVExpander` (progressive disclosure);
`KVEmpty`, `KVNotice` (offline / error line), `KVBone` / `KVSkeletonCard`; `KVHeroArt(name:)`; `KVAtlasMark`.
Page frame: `KVPage(head:onPickDay:onWeek:onCalendar:onToday:trailing:) { content }` — owns the scroll view, the
one-line sticky header, the week strip, the bottom clearance and reports scroll direction to the bar.

## 5. Shell

- **Tabs:** Ma · Étel · Napló · Edzés · Test (`VKTab` gains `etel`). The system `TabView` stays (it keeps visited
  tabs alive: the workout player and page state depend on it); its bar is hidden and the Kavics bar is drawn inside
  each tab's stack root, so every pushed page covers it natively.
- **Bar, one row:** open = `[ five tabs in one raised capsule ][ ATLAS ][ + ]`; scrolling down folds it to
  `[ active tab icon ][ Kérdezd Atlastól … mic ][ + ]`. A tap on the icon or scrolling up opens it again. The
  selected tab sits in a sage-tinted well that slides between tabs. The morph is one interruptible spring.
- **Header:** ONE sticky row of 54 pt — `ATLAS` · (a „Ma” chip when another day is shown) · calendar (carrying the
  short date when the day is not today) · settings (the account sheet: fiók, kinézet, értesítések). Directly under
  it the shared week strip with the page's own marks, then the content. Scrolling only adds a hairline under the
  row; no title ever appears.
- **Selected day** is shared between the five pages where the page's own rules allow it (`KVShell.day`).
- **„+”** opens the existing capture layer; **ATLAS** opens the existing chat (pushed on the tab's stack).

## 6. Information architecture (Glance → Explore → Deep)

Every existing block stays reachable; this is where each one lives now.

**Ma** — „Mit kell ma tudnom?” Glance: the daily message as the hero (headline, two lines, „Beszéljük meg”, „A
tegnapodról”) · the three inlaid dials Terhelés / Regeneráció / Alvás (each opens its score page) · „Most jön” (the
next habit step with „Megvan” / „Rögzítem”). Explore: „A mai napod” as a bento of three tinted tiles (Étel → Étel
tab, Mozgás → Edzés tab with „Indítás”, Egészségfigyelő → Test tab) · A heted / Heti tanulás · Szokások chains ·
Rutin · Szakértők. Deep: the day's timeline (first rows + expander).

**Étel** (was the pushed Kaja page) — „Hogyan táplálkozom?” Glance: day score dial + energy (eaten / budget) + the
three macros · the six capture tiles (Fotó · Szöveg · Vonalkód · Recept · Kamra · Ital) · pending job cards.
Explore: the meal timeline by hour · Minőség and Vércukorhatás tiles (→ score page) · Célok · Nettó energia · weekly
menu and shopping list (only with a running Rutin) · search door (Receptek · Szokásos · Kamra). Deep: the glucose
curve · the quality factors list (→ factor page).

**Napló** — „Hogyan vagyok?” Glance: the four check-ins as one arc of four pebbles with the open one as the call to
action · the journal field with today's lines. Explore: „A napod átlaga” as a 2 × 2 bento (Energia · Hangulat ·
Feszültség · Test) · Kézi rögzítés tiles (Víz · Koffein · Alkohol · Kiegészítők · Sport) · A heted row · „Atlas a
napról” on past days. Deep: the Automatikus rows.

**Edzés** — „Mit edzek, hogy fejlődöm?” Glance: today's workout card in all its variants with its one primary
action. Explore: Mezociklus card or the Rutin builder · Egyedi edzés / Egyedi sport · „A heted”: Kardió and Izom
load dials + Sport a héten. Deep: Izmok terhelése (eight groups).

**Test** — „Mit mondanak a testem adatai?” Glance: the Egészségfigyelő verdict as the hero (N / M normál, the
out-of-range chips). Explore: Alvás · Súly · Testadatok as three raised scenes with their actions · the setup nudge.
Deep: the nine metrics as a two-column grid of trend tiles in three numbered groups (each opens a metric page built
from the series the tile already has).

Moves compared with today: Kaja page → the Étel tab (Ma keeps a summary tile that opens it) · Ma's three-slide
carousel → a bento · Napló averages carousel → a bento · Test's three metric carousels → a grid · the health watch
is the Test hero · every page gets the same week strip (Ma had none).

## 7. Rules for implementers

1. Feed new views from the SAME stores, models, builders and action closures; copy state / task glue verbatim when a
   page fuses state and view. No new business rule, no invented number, no hard-coded sample data.
2. Use only `KV*` tokens and components in new views; no literal colours, no system fonts, no `VK*` visuals.
3. Presentations (sheets, covers, dialogs) stay at page level, outside the scroll content.
4. Keep every accessibility label / hint of the block you replace; controls ≥ 44 pt; text scales with Dynamic Type.
5. Keep zoom ids equal on source and destination (`ShellPage.*`), keep the DEBUG review flags working.
6. One hero per page; a section that is read-only is flat, not raised.
