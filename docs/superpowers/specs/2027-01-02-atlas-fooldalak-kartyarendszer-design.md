# Atlas: one card system on Ma, Étel, Napló and Edzés — design

Date: 2027-01-02 · Epic: `mezo-r36n9` · Issue: `mezo-r36n9.620` · Decision: #TBD ·
Size: **large** (two OKs: this spec; the look together with the plan) · Status: **OK 1 given on 2027-01-02; the spike and the plan are next (OK 2 and 3 together)**

**Decided at OK 1 (owner, 2027-01-02, verbatim, his answer to „Melyik fotószabállyal készüljön a próba a négy
oldalról?”):** „Mindig egy fotós kártya — Jóváhagyod a listát; minden oldalon naponta áll egy fotós kártya”. So the
content list of §6 is approved, and the photo rule is **variant P2** of §5.6: every tab always carries one photo card,
the invitation when there is one, otherwise the tab's standing door. Wherever this document says "under variant P2" or
"if he picks variant P2", that is now what is built; variant P1 is kept only as the record of what was not chosen.
Question 1 of §14.2 is answered; canon change 2 of §8.2 has his word.

Recon: `docs/superpowers/research/fooldalak-kartyarendszer/recon-2027-01-02.json` (verified inventory of every element
of the four tabs, the kit map, the history of decisions, prior art). Nothing in this document was built or run: every
height and page length below is computed from paddings and type sizes and is checked in the spike (§12).

## 1. Intent and why

**His words (2027-01-02, with eight Oura stills):** „nagyon tetszik, hogy náluk koherens az összes kártya ahogy görgetem
stílusban meg kb méretben is. tetszik, hogy egy egységes design van rajta és nagyon clean az elrendezés. ezt szeretném,
ha magunknál is megcsinálnánk - de tartsuk meg a saját appunk stílusjegyeit. illetve szerintem a stock fotó használat
nagyon sokat ad hozzá. a Ma oldalt az Étel és a Napló és az Edzés oldalt is meg kéne csinálni, mert úgy érzem, hogy most
picit össze-vissza vannak egymás után dobálva az elemek.”

**On photos, the same day:** „Csak a hívogató kártyákra — Fotó a teendőre hívó kártyákon, az oldalak teteje rajzolt táj
marad”.

**What he sees today** (stills of the four tabs at five scroll depths, and the recon):

- **Ma:** every card has the shared head, but the cards are short and all the same grey; the movement question can push
  the three rings off the drawn landscape; the day's course stands under a bare title, outside any card.
- **Étel:** the first three blocks (energy panel, macros, three rings) have no head, then headed cards follow; two
  half-width door tiles break the run; small caps labels appear only here; the page is the longest of the four.
- **Napló:** no card has a head; a head-only door card sits between the carousel and the two lists; a loose grey
  sentence hangs under the last list.
- **Edzés:** the same half-width pair splits the block from the load; card heights jump (a 92 pt bar card, 104 pt dials,
  an eight-row muscle card, a head-only card).
- **Across the tabs:** gaps of 10, 12 and 28 pt; card paddings of 0, 12, 16, 18 and 20 pt; three gaps under a head (6 to
  18 pt); four title sizes; a clock time written four ways; six call sites ask for a tinted card and get clear glass,
  because a tint without `lead: true` does nothing (`PCSurfaces.swift:118`).

**A second reason, the same day (16:00, in `mezo-r36n9.612`, about the new Atlas page):** „na ez nagyon hot, tetszik!
alatta viszont a listázás nem jó - nézd meg a Főoldalak egységes kártyarendszer munkametet kérlek és az alapján
pimpeljük fel.” So the body of the Atlas page under its map is rebuilt by that session from this card system (§5,
§8.1, §9.1). The grammar therefore has to live in the shared kit and this document has to stay its one source.

**Success.** Scrolling any of the four tabs he sees one kind of card: the same head, one thing under it, at most one
button, on one left edge, in a few named heights (a row, a low card, a high card, a tall card of rows). Each tab runs in
the same default order, with the per-tab facts he fixed earlier named (§5.3). The drawn landscape, the figure, the clay
icons and the glass stay exactly Atlas, and no ring, dial or bar gets smaller. A card that calls him to act carries a
darkened photo with one button; how often a tab shows a photo is his question at this OK (§14.2, variants P1 and P2 of
§5.6). No function, route or data field is lost, and no tab turns into a list of rows.

## 2. Goals, non-goals, anti-goals

**Goals**

- G1 **One card.** Every block under the lead of a main tab is the one card, a row of it, or one of two named
  exceptions that he decided earlier (the two free carousels).
- G2 **About one size.** Four named heights (a row; a low, a high and a tall card), one row height, one padding, two
  gaps. The heights are targets for the ordinary day, not a cage: only the two logs and „A heted terhelése” are free,
  and the few cards §5.2 lists are out of step and not padded. No ring, dial or bar changes size.
- G3 **One default order.** Lead, glance, what asks for him now, how today stands, the week and the programme, then
  doors and the log at the foot. Where a tab differs because of something he fixed earlier, §5.3 names it.
- G4 **Photos where he asked for them.** On cards that call him to do or open something (variant P1, his words);
  whether each tab also keeps one standing photo card (variant P2) is his question at this OK (§14.2). The card is
  complete without its photo.
- G5 **Parity.** Every control, input, route and data field stays in front or one tap away, every small graphic a row
  carries today stays, and every proposed drop is listed for him (§6, §12).
- G6 **The grammar lives in the shared kit**, so subpages, the pending work (§9) and the body of the Atlas page, which
  `mezo-r36n9.612` rebuilds from it on his word (§1, §9.1), take it without a redesign.

**Non-goals**

- Subpages, sheets, the capture flows, the workout player, the block builder and the Test tab. Test becomes „Atlas” in
  `mezo-r36n9.612`, and that session builds the body under its map from this card system (§9.1); until then it is the
  one tab that differs.
- New data, new AI behaviour, server changes. This is an iOS-only change.
- Rebuilding the four leads. They were approved on 2026-12-31 (#348, #356) and only move onto the shared edge (§4,
  my call).
- Changing the size of any ring, dial or bar (§4, my call 6).
- Solving every unclear label of the four tabs. They are listed per tab in §6; only those the card system touches are
  changed, and the rest are named to him and become their own small issues (§12).
- Renaming „Kaja-pontszám” on Napló: `mezo-r36n9.612` owns Napló's rows (§6.3).

**Anti-goals** (a failure even if it works)

- A copy of Oura: its assets, texts, exact layout, its serif headline, its circles behind icons.
- A photo at the top of a tab or beside another picture. A photo on a standing door depends on his answer to the photo
  question (§14.2): under variant P1 it is a failure, under variant P2 exactly one standing door per tab carries one,
  and never a second.
- Pages that become „csupa szöveg és lista” because cards were turned into rows. The same day he rejected an overview
  made only of rows and door cards („nincs dashboard feeling csak sorok és kártyák”, `mezo-r36n9.612`), so turning
  doors into rows must not make any of the four tabs a list (§5.3, „The list risk”).
- A first cut that shows less than today without saying so („most sokkal kevesebb van rajta”).
- Uniformity that hides rank: a card that needs him today must not look like one that is fine.

## 3. Constraints

The recorded decisions that bind this work. Numbers are rows of
`docs/superpowers/research/boop-standalone/14-decisions.md`; lines are `docs/IZLES.md`.

| # | Constraint | Source |
|---|---|---|
| 1 | **Photos, verbatim:** „Csak a hívogató kártyákra — Fotó a teendőre hívó kártyákon, az oldalak teteje rajzolt táj marad”. A photo only on a card that calls him to do or open something, darkened, with one button. Tab tops keep the drawn landscape and the figure. No recognisable person, brand or artwork; bundled; pre-graded to one tone; the card is correct with no photo. Recipe photos and his own meal photos keep their places. | owner, 2027-01-02, #TBD; replaces part of #219 (line 45) |
| 2 | **Card colour is chosen in the spike** from two variants: A, every card a soft light of its subject's hue; B, the canon as it is. | owner, 2027-01-02, #TBD |
| 3 | Cards run the full width of the screen, content on the 20 pt margin. | #311, line 92 |
| 4 | One card head inside the card: small bare clay icon on the card's left edge, name, one short coloured state, everything under it on the same edge. A title above stays only over a carousel, a row of separate cards or a form. | #341, #345, #354, lines 100–103 |
| 5 | A card is rather taller than crowded („inkább magasabb, mint zsúfolt … Oura kártyák is nagyobbak”), so nothing is made smaller to fit a height. No box in a box. At most one wide quiet button at the foot. | #327, line 106; #341 |
| 6 | A carousel stands alone, never inside a card. | #142, line 32 |
| 7 | One quiet purpose line where the name does not say what the card gives; none under the rings of Ma and Étel. | #354, lines 78, 104 |
| 8 | No filler, nothing twice, no grey label under a number, no category title the content gives away. | #292, lines 15–25 |
| 9 | The order is always kcal, szénhidrát, fehérje, zsír. | 2026-12-22, line 86 |
| 10 | **Ma:** the lead has no card and stands in the landscape; the three rings are bare; no Étel or Mozgás card; the day's course is always out at the bottom; habits are the streak card; the movement card has no icon, one quiet button, an X. | #327, #339, #348, lines 97–99, 109 |
| 11 | **Étel:** goals and factors before the logged meals; meals as rows on one card, no log time; only what matters from goals and factors; he found the page too long. | #278, lines 25, 73 |
| 12 | **Napló:** the „Mai négy” scene and the „A napod átlaga” carousel; no training; read-only summary rows have no title. | #222, #276, #356 |
| 13 | **Edzés:** the day deck; a Sport page door by „A heti terv”; the two-sentence line of „A heted terhelése” is his own. | #270, #354 |
| 14 | No week strip on a main tab. | #267, line 69 |
| 15 | What is not ready waits in its own place with the real rule's counter; never a countdown. | #318, line 96 |
| 16 | A card opens by zooming, a row and a button push sideways; swipe back everywhere. | #232, line 12 |
| 17 | Never emoji, never „Mezo” in a visible string, always dark. | `CLAUDE.md`, kanon §1a |
| 18 | Raised glass is tapped, pressed glass is only read. | kanon §2.1 |
| 19 | A canon rule changes only on his explicit word. | kanon §9 |
| 20 | An overview made only of rows and door cards is not enough for him: „nincs dashboard feeling csak sorok és kártyák”. Turning doors into rows must not make any of the four tabs a list. | owner, 2027-01-02, `mezo-r36n9.612`; `docs/IZLES.md` on `origin/feat/atlas-kozpont` |
| 21 | Napló's body data are compact rows, not large cards: „a tömör sorok jobban tetszenek”. | owner, 2027-01-02, `mezo-r36n9.612`; the same file |
| 22 | At most two pieces of work in progress, counting work that waits on him. | `CLAUDE.md`; it sets the work order of §9.1 |

Scope: the four main tabs only. After this spec he gets a simulator spike of all four tabs in one round, then the
plan; the build merges tab by tab. The kit, Edzés and Étel are built first; the build of the Ma and Napló slices starts
only after `mezo-r36n9.612` has merged (§9.1).

## 4. Approaches

Three designs were written independently from the same recon and scored by three independent judges (the owner's
taste; parity and buildability; coherence of the scroll). The taste and parity lenses weigh more than elegance.

**A. „Szigorú modul”: one card, five forms (picked).** Every block is one module (head, exactly one measure, at most
one quiet button) in one size band; what is too small to carry a measure is a row on a tray; what calls him to act is
the same module on a photo. Photos only on real invitations, with still-life subjects (the picture direction was reopened later: he picks one of three, §7). Trade-off: the heaviest kit
work, and in its original form it rebuilt all four leads, turned the Napló carousel into one card and proposed eight
drops in one round. Ranked first on taste (6.5) and coherence (7), second on parity (6).

**B. „Egy váz”: keep the compositions, remove the one-offs.** The approved leads, rings, shelf and trays stay; only the
roughly ten irregularities go (head-less blocks, half-width pairs, loose texts, six paddings). Best parity (7) and the
smallest build. Trade-off: it does not deliver „kb méretben is”, and it puts photos on standing doors (Szakértők,
Receptek, Egyedi edzés), which breaks his word of today. Last on taste (4.5) and coherence (4.5).

**C. „Ütem”: one head, four card forms, a page with a beat.** Cards in two height steps, door trays, one photo card as
the breathing point of a tab, a fixed order by need. Trade-off: it hides the energy numbers behind an uncued tap, puts
a sentence under Étel's rings and makes the Rutin card a row on Ma. Second on taste (5) and coherence (6), last on
parity (4.5).

**Picked: A, repaired.** It is the only one that answers both halves of his sentence („stílusban meg kb méretben is”)
and follows the photo decision to the letter. What the judges found wrong in it is repaired from B and C:

| From | Graft |
|---|---|
| B | The four approved leads keep their composition (my call, below). |
| B, C | Napló's „A napod átlaga” stays the free carousel he chose (#222). |
| B, C | A capture that waits for his answer stays a full card with one button; only a still-analysing one is a row. |
| B, C | Colour B is the literal canon: no tinted card under the bare lead. |
| C | Height steps instead of one minimum, so the scroll has a beat (low and high; a rows card is the tall step, §5.2). |
| C | The invitation is head, one sentence, one button; the freed height goes to the picture. |
| C | Fixed order, never re-sorted by data; a bone of the final height for every late card and row. |
| C | A debug assert for a tint passed without `lead: true`; downsampled photo decode; a luminance check per photo. |
| B | One state-colour rule; a failed save in red under its own row; a lint against hand-built card surfaces in the four tab folders; the 45 pt minimum head block. |

Not taken from B: one name („Napi pontszám”) for the food score on both tabs (no rename on Napló in this work, §6.3),
and one glass surface for read-only cards (kanon §2.1 is binding and nobody asked to change it).

**Where the judges disagreed, and my calls**

1. **The leads.** Coherence wanted one lead skeleton on four tabs; parity and taste found that every rebuilt lead broke
   something two days after he approved it (Étel lost its numbers panel, Napló gained a headline that repeats the bead
   and the button, Edzés gained a facts line and a worded button). **My call: the four leads keep their approved
   content and composition; they share only the frame** (the 20 pt edge, the type roles, the same loading, problem and
   empty faces, a loading face that reserves the lead's height). His complaint is about the cards he scrolls, not the
   tops.
2. **Egészség's state.** Two judges wanted a word („Figyelmet kér”) because the canon says a state is never a second
   copy of the ring's number; one wanted „1 érték eltér” kept because of his own complaint („mi a 9 érték?”, line
   107). **My call: „1 érték eltér” stays.** It is today's text, it is the only visible word that says the ring counts
   values, and it does not repeat the ring (the ring shows 8 / 9).
3. **Heads on Napló's lists.** The session lead saw „no card has a head” as a fault; the taste judge cited line 21
   („nincs kategóriacím, amit a tartalom úgyis elárul”). **My call: Napló's lists stay head-less row trays.** They get
   the shared row geometry instead. The group names belong to `mezo-r36n9.612`, which re-sorts that page (§9).
4. **Étel's three rings.** One judge listed the head „Mai értékelés” as a new category title. **My call: the rings get
   that head**, because it is the app's own word for them (today's sentence under them says „megnyílik a mai
   értékelés”), it carries a state that is only spoken today, and it gives the loose sentence a home as the card's wait
   line (#318; §6.2 row 7). Fallback for the look: a head-less strip, as on Ma.
5. **Keresés.** The winner made it a round icon button in the lead; two judges named that a change of his placement
   (#305) and of line 78. **My call: Keresés keeps its name and its sentence and becomes the first row of the door
   tray**, with „Receptek” still directly under it. The spike also shows it kept high (§12).
6. **The size of dials.** One judge praised one 64 pt size; another warned against size riders. **My call: no ring,
   dial or bar changes size in this work.** Ma's bare rings stay 62 pt, Étel's three rings 84 pt, the two load dials
   104 pt, the block's week bars 92 pt, Egészség's ring and the habit chain's ring 64 pt, all as today. Why: his own
   line pulls against shrinking („inkább magasabb, mint zsúfolt … Oura kártyák is nagyobbak”, line 106), the sizes are
   part of looks he approved, and nobody asked for smaller ones. The cost: a dial-row card is in the high step and
   „A heted terhelése” is free (§5.2); the common height comes from the head, the padding and the gaps, not from the
   graphics.
7. **A large value on three cards (the session lead's call; it reverses an earlier ruling of this round, which had
   removed the value).** The session lead looked at the owner's eight Oura stills again: every card he praised carries
   one large number or headline under its head („77”, „103 active calories”, „90”), and his complaint about today's Ma
   is that the cards are short and all alike. Keeping the state small in the head left the running Rutin card at about
   107 pt, under the low step. **The call: the three sibling cards (Ma's running Rutin, Edzés's block and „A heti
   terv”) show their state as a Value**: one large number with its unit and meaning on the same baseline, and one thin
   strip directly under it (§5.1). On these three the head carries no state, so nothing stands twice. It changes the
   approved Rutin card of #293 in form only and needs his word at the look (§8.2 row 15).

## 5. The card system

### 5.1 The one card

Kit part `PCModule` (new). Full width, radius `PC.tileRadius` 20, padding 20 on all four sides, everything on the
20 pt left edge. Slots, top to bottom, fixed order:

| Slot | What | Rule |
|---|---|---|
| **Head** (always) | the existing `PCCardHead`: clay icon 22 pt, bare, on the left edge; the name; under it an optional state | The state is optional: a name may stand alone, centred on the icon (as on „A heted terhelése” today). On a card whose measure is a Value the head carries no state: the value says it, and a state returns there only for a second fact. A new state is at most four words; a state that exists today keeps its words and wraps, never cut (so do today's spoken words where they are written out: Heti menü's row states, §6.2 row 13). End control, one of: chevron (the whole card opens somewhere) · chevron down / up (opens in place) · X (can be put away) · nothing. Minimum head block 45 pt. |
| **Line** (optional) | one quiet sentence from `PAbout`: the purpose line | 10 pt under the head. Only where the name does not say what the card gives, only in a state where it is true. Two sentences only on „A heted terhelése”. A card that is not ready yet carries its wait line here instead (#318: the real rule's counter, never a countdown; „Mai értékelés” on a locked day). |
| **Measure** (exactly one) | see below | 16 pt under the head or the line. The one card that may stand without a measure is „A heti terv” in a week with no training (§5.2, §6.4 row 4). |
| **Foot** (at most one) | one wide quiet button (`PCQuietButton`, 50 pt, label centred), or on a rows card one row „Mind a(z) N …” | 16 pt under the measure. A filled button never stands on a card: the tab's one filled button is in the lead. The one named exception is Edzés with no lead (§6.4 row 6). |

**The five kinds of measure.** A strip is not a kind of its own: a strip stands only under a value.

| Kind | What it is | Used by |
|---|---|---|
| Value | one number in `PCFont.number(34)` with its unit and its meaning on the same baseline in `PCFont.body`, `PC.ink2` (number, unit and meaning in one line; never a grey caption under it). Optionally ONE thin strip directly under it, at today's size: the weeks' road, the week bars, seven day marks. The head of a value card carries no state | the running Rutin („7. hét” with the programme's length), the block („3. hét” with „8 hetes blokk”), A heti terv („4 / 6 edzés kész”; its strip shows while the card is closed) |
| Sentence | one whole sentence that grows and is never cut. `PCFont.group` (Outfit 21) only for a short sentence written for this slot; a sentence that is an existing purpose line or comes from data is set in `PCFont.body` | in Outfit 21: Fejezd be a láncaid, a planned Rutin's start day, a problem face · in body: an invitation (photo and plain form), a waiting capture |
| Ring | one woven ring at today's size (64 pt) with one line beside it | Egészség, the habit chain (with the flame, or the quiet restart symbol in its place, and the seven beads) |
| Dial row | two to four equal dials at today's sizes (84 pt on „Mai értékelés”, 104 pt on „A heted terhelése”), the name under each, one verdict word only where the dial has a target band; each dial may be its own door | Mai értékelés, A heted terhelése |
| Rows | one to four rows in front; all rows only on the two logs he fixed (A nap menete, Mai étkezések) | Az első lépéseid, Emlékeztetők, Minőségi tényezők, Étel-célok, Izmok terhelése |

Siblings are built the same (#292 rule 7): the running Rutin on Ma, the running block on Edzés and „A heti terv” are
each a head with the name alone, a Value, and one thin strip under it (§4, call 7). These three are the only cards that
carry a large number; on every other card a count stays the head's state.

**The one card with its own head.** „Mozgást észleltem” keeps the form he approved (#339, line 99; kanon §10 „the
movement card keeps its own form”): where the head stands, a coloured line with the day and the clock times and the X
at its end, no icon; the day line with one facts row as its measure; one quiet button. It takes the card's padding,
edge, gaps and foot. No other card on the four tabs has its own head.

**A row** is a head standing alone: icon 22 pt on the same edge (or a tick ring in the icon's place: Emlékeztetők),
the name, and under the name the state in the subject's hue. The purpose line (`PC.ink2`) stands as the second line
only while there is no state; VoiceOver reads both. The end zone holds a value, and then at most one control (round
button, stepper) or a chevron; a row that can be put away also carries an X. A count that is a value („3 / 12” on
Bevásárlólista) stands in the end zone, not in the state. Two more optional slots keep every small graphic that rows
carry today:

- **A leading mark larger than 22 pt**, in the icon's place: the 46 pt meal score seal, the 44 pt muscle map. The
  hairline then starts at the text, and all rows of one tray share one leading width.
- **One small trailing graphic before the value** (the 48 pt factor bar, the 40 pt dials on Lépés and Kaja-pontszám,
  the Stressz arrow), **or a thin bar under the row's text** (the 7 pt goal bar, the ten-segment muscle bar, the
  6 pt moving progress line of a capture that is being analysed).

Nothing a row shows today is dropped outside the five drops listed for the owner (§6, §12) and the purpose line of a
door row while its state shows (§8.2 row 6; VoiceOver still reads it). Minimum height 56 pt (about 72 with a second
line; log rows 44). Rows stand on a tray with hairlines that start at the text (52 pt with the
22 pt icon).

**What the end of a row or head says.** A right chevron means „this opens a page”; a chevron down or up means „this
opens in place”. A row that opens a log sheet ends in a round „+” mark instead of a chevron (Egyedi sport, §6.4 row 9).
Four places keep today's chevron although they do not push a page, because changing them is outside this work: the
block card (it opens the mezociklus cover), the opened day rows of „A heti terv” (they pick a day), Napló's
Kiegészítők and Sport rows (they open a quick-log panel; `mezo-r36n9.612` owns those rows), and the Egészség card (it
goes to the Test tab until `mezo-r36n9.612` gives it its own page).

**The tap rule** (one, for every card):

1. A chevron in the head: the whole card is one button and opens that page.
2. Rows or dials that open their own pages: each is its own target; the head opens the card's page only when it has a
   chevron of its own (Minőségi tényezők), otherwise the head does nothing (Mai étkezések, Mai értékelés).
3. The foot button does its own act and is always a separate target.
4. Nothing tappable on the card: it is only read.

**The surface rule** follows kanon §2.1 unchanged: raised glass when anything on the card can be tapped, pressed glass
when nothing can.

**Never on a card:** a second measure, a second button, a filled button, a box in a box, a carousel, a tracked
uppercase label, a grey caption under a number, a photo (invitation form only), the Atlas mark, a number the graphic
already shows.

### 5.2 The forms and their heights

Five forms, and two exceptions he decided earlier.

| Form | What | Height at the default text size (393 pt wide phone, computed) |
|---|---|---|
| **1. Lead** | the tab's approved lead, bare in its drawn landscape; one per tab | its natural height (on Ma about 270 to 335 pt, by what the day holds). Only the loading face reserves a height: that of the lead last shown (cached per tab), else the full form |
| **2. Glance strip** | three or four equal measures with no head, 12 pt under the lead; at most one per tab | about 116 pt on Étel; Ma's rings as today (about 130 pt) |
| **3. Card** (`PCModule`) | §5.1 | **low step 132 to 164** (head + ring, a value over a thin strip, or a foot button alone) · **high step 212 to 248** (a measure with a foot button or a purpose line; a value over the 92 pt week bars; a dial row of three 84 pt rings) · **tall step, up to about 340** (a rows card: its height is bounded by its row count, at most four rows in front and a foot row) · free: the two logs and „A heted terhelése” (two sentences and two 104 pt dials) |
| **4. Row tray** | head-less tray of one to five rows, 6 pt tray padding | 56 pt per row (72 with a second line) |
| **5. Invitation** | the card on a photo (§5.6); at most one photo per tab | the tall step: at least 280 pt |
| Exception: free carousel | only Napló's „A napod átlaga” (#222) and Edzés's day deck on a sport day | as today |

So a block has one of four named heights: **row, low, high, tall**. The steps are targets for the ordinary day, not a
cage (the session lead's ruling): low 132 to 164, high 212 to 248, tall up to about 340 (rows cards, invitations). The
two steps low and high bind the cards whose measure is a value, a ring, a sentence or a dial row; a rows card and the
invitation are the tall step. A card he opens in place (the seven days of „A heti terv”, all eight muscles) grows as
far as its rows.

Computed with today's graphic sizes, and checked in the spike (§12). A value line is about 41 pt high
(`PCFont.number(34)`), and its strip stands 10 pt under it:

- the running Rutin card on Ma (head, value, the 6 pt weeks' road) is about 158 pt: the low step. With the state small
  in the head it was about 107 pt, under the low step (§4, call 7);
- the block on Edzés (head, value, the 92 pt strip of week bars, which already holds the week numbers) is about
  244 pt: the high step;
- the closed „A heti terv” (head, value, seven marks, foot button) is about 231 pt: the high step. In a week with no
  training (head and foot button alone) it is about 151 pt: the low step;
- „Mai értékelés” (head and three 84 pt rings with their names) is about 215 to 235 pt: the high step.

**Out of step, and ruled to stay so.** Height comes from the slots, so these cards are neither padded nor cut to fit.
This is the one list of them; §12 and §13 point here.

| Card | Computed height | Where it falls |
|---|---|---|
| The plain invitation (§5.6) | about 190 to 230 pt, depending on the sentence's lines | between the low and the high step while the sentence is one or two lines |
| A waiting capture card (§6.2 row 5) | about 190 to 211 pt (a one- or two-line sentence) | between the low and the high step |
| „Mai értékelés” while its wait line shows (§6.2 row 7) | about 250 to 270 pt | just above the high step |
| A rows card with four rows and a purpose line (Minőségi tényezők on a day with a score) | about 355 to 370 pt | a little above the tall step |
| The planned Rutin card (head and a one-line sentence, §6.1 row 16) | about 128 pt | just under the low step; not on the ordinary day |

No headed card is under 132 pt on the ordinary day.

Rules of the forms:

- **Height comes from the slots, never from padding or truncation, and never from shrinking a graphic.** There is no
  forced minimum. A block with no measure is a row, never a short card, unless it keeps a foot button or a toggle
  („A heti terv” in a week with no training). At larger text sizes a card grows freely.
- **The lead frame.** Each tab keeps its approved composition (§6). Shared: all text and buttons start at 20 pt
  (today 18, 20 and 22), the headline is `PCFont.display(28, .semibold)`, the big number is `PCFont.number(54)`, and
  the figure (or, for a profile without a sex, the clay object) stands on the right and leaves at accessibility sizes.
  The loaded lead has its natural height; nothing is reserved above the glance on a short day. With Reduce Transparency
  the lead is the page's one tinted raised card, as today. After any change the builder checks that the words still
  stand on the hills and not on the sky (kanon §2.2; the landscape's rise of 186 pt and its mask are fixed).
- **The glance strip** is bare where the landscape stands behind it (Ma). Otherwise it stands on one head-less pane,
  and kanon §2.1 decides which: **raised** when its measures open pages (Ma with Reduce Transparency, as today),
  **pressed** when it is only read (Étel's macros, whose lead ends in its numbers panel; Ma on a past day, where the
  rings are read-only, as today).
- **A lone row tray** always joins the group above it at 12 pt; it never stands alone between two 28 pt gaps.
- **Accessibility sizes:** the head stacks (kit behaviour), a ring stands above its line, a dial row wraps (2 x 2; a
  pair stacks, as the load dials do today), the glance strip becomes 2 x 2 or stacks, rows wrap, the figure and the
  photo leave.

### 5.3 Rhythm

- **Two gaps.** 12 pt (`PC.gap`): lead to strip, and between cards of one group. 28 pt (`PC.groupGap`): between groups,
  and from the strip to the first group. The loose 10 pt goes. No group titles: proximity groups.
- **One padding.** 20 pt on every side of every card and invitation (12, 16, 18 and 0-with-own-insets go). Inside: head
  to purpose line 10; head or purpose line to measure 16; a value to its strip 10; measure to foot 16; name to state 3
  (kit).
- **The default order down a tab, by time horizon; on each tab fixed and never re-sorted by data:**
  1. Lead: the answer and the one main action.
  2. Glance strip.
  3. „Most”: what asks him to do something today (a notice, a question, things that wait, inputs).
  4. „Ma”: how the day stands (state cards, read and open).
  5. „Tovább”: the week and the programme.
  6. Doors (one tray) and the log, at the foot.
- **Where a tab differs from the default, and why.** The default is not one identical order on four tabs:
  - **Ma** follows it; the log („A nap menete”) is last (#327).
  - **Étel:** the log („Mai étkezések”) stands before the door tray, and the doors are last. He fixed goals and factors
    before the logged meals (#278); the doors moved to the foot in this work.
  - **Napló** keeps the order he approved (#222, #356): the lead with its inputs, the carousel, the manual rows, the
    automatic rows. So „how the day stands” comes before some of what he enters, until `mezo-r36n9.612` re-sorts the
    page.
  - **Edzés** has no „Most” or „Ma” group under the lead, because the lead is today. Its groups are the plan („A heti
    terv”, the block or its invitation), the load („A heted terhelése”, „Izmok terhelése”) and the doors.
- **At most four groups after the lead**, at most three cards in a group on an ordinary day (conditional cards may add).
- **Rank below the lead.** A card that needs him today differs from one that is fine in two ways and no others: it
  stands in „Most”, directly under the glance; and its state word is in the warning colour when something is wrong. A
  foot button is not a sign of rank: it also stands on „A heti terv”, „Mai étkezések”, „Izmok terhelése” and on
  invitations. A card with nothing to show folds to one row (its head and state) and keeps its place.
- **The list risk.** Where doors became rows, the page must still read as cards and not as a list (constraint 20):
  Étel's five-row door tray, which follows a run of row cards; Edzés's two rows at the foot; Ma's Szakértők row; and
  Napló, which has no headed card at all (§6.3). What holds the page is the lead, the glance, the cards with a graphic
  (rings, dials, bars) and, when it shows, the photo card. The spike must show each of these places, and the session
  lead names them to him.
- **Late arrivals move nothing** (kanon §10 „Late card moves nothing”). A conditional card or row whose existence is
  known from the cache keeps its slot as a bone of its final height while it loads (Egészség on Ma, the week rows of
  Étel's door tray, the block's slot on Edzés: §6.4 row 6 says which bone stands there). What replaces a bone stands in
  the bone's slot. One that is only known after the server answers comes in below what is on screen, never above a
  button under his finger.
- **Length.** The first screen is the lead, the strip and the head of the first card. On an ordinary day **without an
  invitation** no tab may be longer than it is today on the same day; the targets are about 2.5 screens for Ma, Napló
  and Edzés and about 3 for Étel. This is above the „egy-két képernyő” of IZLES line 25 (#292 rule 9); the pages are
  that long today, this work does not shorten them, and that is named to him with the lengths (§12). A day with an
  invitation is longer by the invitation (at least 280 pt where a card of
  130 to 145 pt stood): such days are reported separately with their real length and named in the message to him (§12).
  Under variant P2 (§5.6) a tab carries a photo card on every day its invitation or its standing door shows, where a
  row of about 72 pt stood: the comparison is then made with that card counted as its row, and the real length is
  reported the same way.

### 5.4 Type roles

Existing tokens only; no new size.

| Role | Token | Note |
|---|---|---|
| Head name, row title | `PCCalm.says` | rows stop using `PCFont.bodyStrong`, so a row reads as a head |
| Head state, a row's state | `PCCalm.state`, colour by §5.5 | optional on a card's head |
| Purpose line, a row's second line | `PCFont.footnote`, `PC.ink2` | a wait line is `PCWaitLine`'s own (kit, unchanged); the one exception is „Mai értékelés”, whose wait line is today's sentence in `PCFont.footnote`, `PC.ink2`, with no counter drawn |
| Lead headline · lead number | `PCFont.display(28, .semibold)` · `PCFont.number(54)` with its unit in `PCFont.display(18)` | Edzés moves from 25 to 28 only if the longest session name still fits two lines on the smallest iPhone |
| Big value on a card | `PCFont.number(34)` for the number; its unit and meaning on the same baseline in `PCFont.body`, `PC.ink2` | only on the three value cards (the running Rutin, the block, A heti terv; §5.1). A size in use today (the Súly and Testadatok pages). On every other card a count is the head's state |
| Short sentence as a measure | `PCFont.group` (Outfit 21) | only a sentence written for that slot (a problem face, „Fejezd be a láncaid”, a planned Rutin's start day); it grows, never cut; replaces the 21 pt titles inside cards |
| An invitation's sentence (photo and plain form) · a sentence from data (a waiting capture's line) | `PCFont.body`, ink · `PCFont.body`, `PC.ink2` | the existing purpose line or today's own text; no line limit: it grows, never cut |
| Line beside a ring | `PCCalm.says` | |
| Name under a dial or a glance measure · verdict word | `PCFont.bodyStrong` · `PCCalm.state` | |
| Row value and every clock time | `PCFont.body` medium, monospaced digits, `PC.ink2` | one way to write a time (today four) |
| Caption (week numbers, scale ends) | `PCFont.label`, `PC.ink3` | nothing else is caption-sized |
| Button | `PCQuietButton`'s own | label centred; a leading title only when it carries a trailing value („Következik: …”) |

An empty value is written one way (today five): „–” with the VoiceOver text „nincs adat”; a locked score says „még
zárva”. Where another form is visible today, the „–” is an **új** text (§6.2 row 9, §6.3 row 6).

### 5.5 Colour: the two variants of the spike

**The state word, in both variants.** It wears the subject's hue (`hue.text`). It turns to `PC.worseText` only when
something is wrong or waits on him past its time (no net, failed, over a limit, a value off). „Fine” is said by the
word, never by green. Green and red stay where line 30 puts them: on bars and marks that move toward a goal or a limit.

**Which hue** (five hues, never a sixth; the subject decides, never the tab or the time of day):

| Hue | Subjects |
|---|---|
| teal (`.recovery`) | Regeneráció, Egészség, Szokások, Fejezd be a láncaid, Emlékeztetők, Az első lépéseid, Rutin |
| honey (`.food`) | everything about food, Heti tanulás |
| blue (`.sky`) | check-in, the journal, A napod átlaga, A heted, Szakértők |
| rose (`.load`) | training, load, movement, muscles |
| violet (`.lavender`) | Alvás |

The hue of the Tested rows on Napló is set by `mezo-r36n9.612`.

**Variant B: the canon as it is (kanon §2.3).** Since #348 the lead has no pane, so the page's one coloured element is
its drawn landscape. No card below it is tinted; every card is clear glass; colour lives in rings, bars, icons and the
state word. With Reduce Transparency the lead becomes the one tinted raised card, as today. The six dead `tint:`
arguments are removed, and `PCTile` and `PCWell` assert in debug builds when a tint arrives without `lead: true`.
(The winner's idea of naming one tinted mid-page card per tab is dropped: it would be a second focal point under the
lead and a new rule.)

**Variant A: a soft light of the subject's hue on every headed card.** Exact rule:

- One static radial gradient under the glass shine, clipped to the card: centre on the card's top-left corner (the
  head icon), fixed radius 280 pt on every card, `hue.strong` at opacity 0.18 in the centre, 0.06 at half radius, 0 at
  the edge (honey 0.13, it is lighter). Painted once; nothing animates. No tinted edge, no second glow.
- **Lit:** every card with a head and one subject, raised or pressed (the light belongs to the subject, not to the
  surface).
- **Never lit:** the lead, the glance strip, head-less row trays, the free carousels' cards, a photo invitation (its
  picture is graded to one tone and takes no hue wash), and a card whose rows belong to several subjects (A nap
  menete).
- The hairline, the smoke, the shine, text colours and row hairlines do not change. The lower half of every card and
  every seam between cards stays neutral glass.
- **Reduce Transparency or Increase Contrast:** variant A is off and the page is variant B (solid clear panes, the lead
  tinted). A page of solid tinted cards would be the loudest thing in the app.
- Contrast: the light is weaker than the lead's full tint (0.20 to 0.08), whose measured floor is ink 11 : 1 and
  secondary text 4.9 : 1; the spike confirms it on honey, the lightest hue.

| Tab | Variant A: what is lit in which hue | Variant B |
|---|---|---|
| Ma | Mozgást észleltem rose · Az első lépéseid, the habit chain and its plain invitation, Fejezd be a láncaid, Emlékeztetők, Egészség, Rutin (running, planned, and its plain invitation) teal · the plain form of A heted blue, of Heti tanulás honey · A nap menete none (its rows belong to several subjects) · later Alvás violet, if `mezo-r36n9.612` brings it as a card (§9.1) | all clear |
| Étel | Mai értékelés, Minőségi tényezők, Étel-célok, Mai étkezések, a waiting capture card, the plain form of Heti menü honey; the three dials keep their own hues | all clear |
| Napló | nothing, now and after `mezo-r36n9.612`: it has no headed card, and its Tested group is two rows | all clear |
| Edzés | A heti terv, the block or the plain Rutin invitation, A heted terhelése, Izmok terhelése rose | all clear |

Said plainly when it is shown: on Étel and Edzés variant A is one colour down the whole page, over a ground that
already glows in that hue; on Napló A and B look the same, now and after `mezo-r36n9.612`. Ma is where the variety
shows. Spike switch: launch argument `-pcCardLight A|B`.

### 5.6 The invitation card

**What it is.** A card that calls him to do or open something, with one button. The same head, the same edge, the same
button as every card, so it reads as one of the family and not as an advert.

**Anatomy** (padding 20, top to bottom):

1. **Head:** clay icon 22 pt, the name, a state that says how much or how long („Kb. 10 perc”; on A heted today's
   „N kérdés vár · idő”, which wraps and is never cut). End: an
   X only where the card can be put away today. On a photo the state word is white (`PC.ink`), not the hue.
2. **Free picture zone: at least 96 pt** at the default text size, never under 64 pt at larger sizes (the card grows
   instead). Nothing is drawn here.
3. **One sentence:** the card's existing purpose line in `PCFont.body`, ink, with no line limit: it grows, never cut.
   No separate headline: the head already names the thing.
4. **Button** (16 pt under): one `PCQuietButton`, 50 pt, label centred, with an on-photo fill (smoke `0C1420` at 0.42
   under white 0.14). The whole card does the same as the button: one action, one haptic.

**Height:** the tall step, at least 280 pt at the default size (the Oura cards he pointed at are about 290 pt with
nearly half the card free). It grows with the text; the photo crops (`scaledToFill`, clipped to radius 20). Never a
fixed height that cuts text. Edge: the cards' 0.6 pt hairline. The photo runs to both screen edges through the
padding-free wide path (`PCWideCard`, inset 0), not through `PCTile(padding: 0)`, which would leave it 4 pt inside
each edge.

**Scrim** (drawn, static, the same on every card): vertical black 0.15 at the top, 0.30 at 45 %, 0.72 at the bottom;
plus black 0.35 to 0 over the top 72 pt behind the head. Target: every text at 4.5 : 1 or better on the lightest pixel
under it, checked per asset by a test (§7). The figures are calculated, not measured; the spike tunes them once.

**Dismiss:** an X top right, 44 pt target, only where the card can be put away today (Heti tanulás). Whether every
invitation gets one is his question with the spike (§14.2, question 2); a standing photo card never carries one.

**The plain form, correct by itself:** a normal card with the same head, the same sentence in the same `PCFont.body`
as its measure (not the 21 pt sentence of §5.4: the purpose lines run to about 96 characters) and the same button;
about 190 to 230 pt at the default size, depending on the sentence's lines (§5.2), and growing with the text. Used
when the file is missing, with Reduce Transparency, with Increase Contrast, at accessibility text sizes, for an
invitation that has no picture (the empty Szokások card), and for every invitation beyond the tab's one photo.

**Rules that hold in both variants below:**

- **At most one photo per tab at a time.** When two qualify, the time-bound one gets the photo; the other shows in the
  plain form in its own slot. Two photo cards therefore never stand in a row.
- **A photo card has a glass card or tray above it and below it** (Napló's last-on-page door under P2, while it still
  stands on Napló, is the one open exception, named below). It never stands directly under the lead or the
  glance strip, never next to the drawn landscape, a free carousel or another picture, and every card keeps its own
  fixed slot. If on some day its slot would be the first under the lead or the glance, it shows in the plain form.
- **One chooser per tab** decides from cached state which card holds the photo, so nothing is laid out twice.

**How often a photo shows: two variants, and his answer at this OK decides (§14.2, question 1).** Both are buildable
from the same card; the difference is the chooser's rule and the number of pictures.

**Variant P1, „Csak amikor teendő van”** (his decision as he worded it). A photo stands only on a card that calls him
to do or open something.

| Tab | Priority for the one photo | Slot |
|---|---|---|
| Ma | 1 A heted (the past week is open) · 2 Heti tanulás · 3 Rutin: none, half-done or ended. The empty Szokások invitation is always the plain form: no picture is sourced for it (§7) | the weekly cards at the end of „Most”, after the habit chain; Rutin in „Tovább”; Szokások in the habit slot |
| Étel | Heti menü while this week has no menu or it waits for his approval | between Étel-célok and Mai étkezések |
| Napló | none. `mezo-r36n9.612` brings its Tested group as two rows (§9.1), so no invitation is planned here; the reserved picture of §7 has no slot until that work asks for one | – |
| Edzés | „Építsük fel a Rutinod” while no block runs | the block's slot: the second card, under „A heti terv” (§6.4 row 6) |

How often he sees one under P1 (estimates from the state rules, not yet counted; counted before the spike): on Ma the
weekly card stands from the week's close until he has gone through it, so about one to three days a week; with no
running Rutin the Rutin invitation stands every day. On Étel, only while the weekly menu waits. On Edzés, only between
two blocks. On Napló, never. On an ordinary mid-week day with a running Rutin no tab shows a photo.

**Variant P2, „Minden oldalon mindig egy fotós kártya”** (the session lead's recommendation: he said the photos add a
lot, and P1 shows him almost none on his own phone). Each tab that has a standing door shows one photo card whenever
its invitation or its standing door is on the page (not on a past day of Ma, not in the cases where the plain form or
the row is used). While the tab has an invitation, that card holds the photo, exactly as in P1. Otherwise the tab's one
standing door stands as the photo card, in the door's own place, so nothing above or below it is re-ordered:

| Tab | The standing door that carries the photo when no invitation does | Where it stands | What leaves, so nothing stands twice |
|---|---|---|---|
| Ma | Szakértők | in „Tovább”, under the Rutin card | its row |
| Étel | Receptek | in the doors at the foot, directly under the Keresés row (#305 kept) | its row; the tray continues under the card with Kamra, Heti menü, Bevásárlólista |
| Napló | A heted, only until `mezo-r36n9.612` moves it to the Atlas page; after that none | last on the page, under the automatic rows | its row |
| Edzés | Egyedi edzés | at the foot, above the Egyedi sport row | its row |

- The card is the same `PCInviteCard`: head (the door's icon and name, its state when it has one), the free picture
  zone, the door's existing purpose line as the sentence, one button whose label is the act, and no X. The button
  label is one new string per door, written for the spike and marked **új** on its still; he approves it at the look.
- **It opens exactly as that door opens today:** Szakértők zooms (today a card with a zoom source); A heted on Napló (while it is still
  there), Receptek and Egyedi edzés push their page, as those three doors do today. The whole card does the same as its button.
- While an invitation holds the tab's photo, the standing door is its ordinary row again. The chooser decides both from
  the same cached state, so the tray is laid out once.
- **With no photo the standing door falls back to its row, not to a plain card:** with Reduce Transparency, with
  Increase Contrast, at accessibility text sizes and with the file missing. A door has nothing to call for, so the
  taller plain form would only add length.
- The picture list grows by one picture per standing door, in the direction he picks (§7): three, and a fourth only
  while „A heted” still stands on Napló. The card is then not always a call to act: under P2 a photo no longer says
  „something waits for you”; the state word and the place in „Most” say that (§5.3).
- **Said honestly about Napló.** „A heted” is Napló's only standing door, and `mezo-r36n9.612` moves it to the Atlas
  page. After that Napló has no standing door and therefore no photo under either variant; no other row of Napló is
  made a photo card. Until then the card is last on the page, with nothing under it, and that is named to him.

**VoiceOver:** the photo is hidden; order head, sentence, button, X. **Opening does not change (parity):** an
invitation that opens a page zooms open like every card, and the zoom's source shape uses `radius: PC.tileRadius`,
because the photo is clipped (A heted, Heti tanulás, Heti menü). The Rutin invitations (none, half-done, ended), on Ma
and on Edzés, open the wizard as a full-screen cover as today, and the empty Szokások invitation starts the chain
wizard as today. A standing photo card of variant P2 opens as its door opens today (above).

### 5.7 States, in the same grammar

| State | Form | Rule |
|---|---|---|
| **Loading** | the lead's loading face (bones in its slots, its tint under Reduce Transparency; it reserves the height of the lead last shown, cached per tab, else the full form) and a bone of the final height for each fixed card | bones replace today's skeletons, whose 104 and 150 pt blocks match no card; the loaded lead has its natural height |
| **Waiting** (#318) | the card itself, pressed: its own icon quiet, its name, `PCWaitLine` as the measure (two lines when the rule has two conditions), one sentence | `PCWaitTile` as it is; never a countdown; a page never writes its own „még tanulom…” line |
| **Partly waiting** (#318) | the card keeps its graphic and carries its wait line in the line slot under the head, with no state in the head while it shows | only „Mai értékelés” on a locked day (§6.2 row 7): the dials stay doors, and today's sentence, which says what is still missing („Rögzíts még N kcal-t…”), waits in its own place; no have / need counter is drawn (§5.4) |
| **Empty** | the card folds to one row: head and state („Még nem rögzítettél ma”), in its place | an empty card is never a tall blank |
| **Problem on a card** | state word in the warning colour, one sentence as the measure, foot button „Újra” | a failed save of a row speaks in red under that row |
| **Problem on the page** | lead's problem face (bare, the existing sentence, quiet „Újra”), or, when the page still shows a cached day, one notice row directly under the glance | replaces the rose raised card on Ma, the inset warm patch, and Étel's pressed card with a round button |
| **Lead with nothing yet** | lead's empty face: the state's title as headline, its sentence, one button when the state has one | replaces the pressed well that carries a main button (a pressed surface is never tapped) |

## 6. The content list

One table per tab: every element of the recon inventory exactly once, in the new order. **R** is the element's number
in the recon inventory. Sorting: *kiemelt* (the one lead) · *elöl* · *ajtó mögött* · *elhagynám*. Texts marked **új**
are new or reworded visible strings and are shown marked in the spike.

### 6.1 Ma (18 elements)

| # | Element | Sorting | Form | What changes | For the owner |
|---|---|---|---|---|---|
| 1 | Atlas üzenete (R1) | kiemelt | Lead, bare in the dusk landscape | Content unchanged: the raised pill („Új üzenet” / „Atlas üzenete”), the headline, the line, the quiet button „Következik: …” with its time, or the same words as a plain grey line when nothing can be started (stays), the figure. The button moves from 22 to the 20 pt edge. The lead has its natural height. | Az oldal teteje marad, ahogy megszeretted: Atlas üzenete a rajzolt tájban, alatta a következő teendőd egy gombbal. |
| 2 | Loading skeleton (R2) | elöl | Lead, loading face | Bones follow the lead's slots and take its tint under Reduce Transparency. The face reserves the height of the lead last shown on this tab (cached), else the full form. | Amíg tölt a nap, ugyanott állnak a halvány csíkok, ahol utána a szöveg lesz, így semmi nem ugrik el. |
| 3 | Problem lead (R3): „Nincs net — amint visszajön, betöltöm a napot.” / „Most nem érem el Atlast.” / „Ezt a napot most nem érem el.” | elöl | Lead, problem face | Was a rose raised card with a filled button. Now the bare lead with the same sentence and a quiet „Újra”. | Ha nincs net, ugyanott és ugyanolyan formában szól, mint máskor az üzenet, egy „Újra” gombbal. |
| 4 | Empty state (R4), seven titles from „Még üres a napod” to „Holnap reggel jön az első üzenetem” | elöl | Lead, empty face | Was a pressed well with a main button. Now the bare lead: title, sentence, one button („Összekötöm” / „Újra próbálom”); „N éjszakát láttam eddig.” as the wait line. Texts unchanged. | Amíg nincs mit mutatni, a tetején egy mondat mondja meg, mi hiányzik, és ha kell, egy gombbal pótolhatod. |
| 5 | Terhelés · Regeneráció · Alvás (R6) | elöl | Glance strip, three bare 62 pt rings, each opening its page. With Reduce Transparency: on one raised head-less pane, as today. Past day: on one pressed pane, read-only, as today | Always directly under the lead; today the movement card can push them off the landscape. Size unchanged. | A három karika mindig közvetlenül az üzenet alatt áll a tájban, semmi nem tolja lejjebb. |
| 6 | Problem banner (R7): „Nem frissült — nincs net.” / „Nem frissült.”; with a message but no brief the long sentences of row 3 | elöl | Notice row (row tray of one), first in „Most” | Was an inset warm patch whose text started at 36 pt. Now a full-width row on the shared edge: no-net mark, the sentence in the warning colour (the long sentences wrap; they stay), a round retry button spoken „Újra”. | Ha nem frissült a nap, egy keskeny sor szól róla a karikák alatt, a végén az újrapróbálás gombjával. |
| 7 | Mozgást észleltem (R5) | elöl | Card with its own head (#339, #341): the one such card (§5.1) | Moves under the rings. No icon; the coloured line „Ma · 7:10–7:55” stands where the head stands, the X at its end. Measure: the day line with its one facts row (kcal, minutes, pulse). Foot: „Logolom a mozgást” as the shared quiet button (today a hand-made capsule). | A mozgásról kérdező kártya ugyanaz marad, csak a karikák alá kerül, a többi teendő mellé. |
| 8 | Az első lépéseid (R8) | elöl | Card, rows (three or four): the tall step | The 21 pt title inside the card becomes the shared head with the state „1 / 3 kész” (**új**); the 40 pt discs become bare icons on the edge; each row still ends in its chevron or its green tick. Needs its own clay icon. | Az első napok teendői ugyanolyan fejléces kártyán állnak, mint a többi, soronként egy lépéssel. |
| 9 | Habit chain card (R12) | elöl | Card: ring + line + foot. Empty: invitation, always in the plain form (no picture is sourced for it). Unread day: one row | The streak card of #327 stays: the 64 pt ring, the flame with „12 nap”, the seven beads, the states („Még előtted”, „Folyamatban”, „Később dől el”, „Mostanra kész”, or the chain's own line when complete), the offline mark, the error line as the problem sentence. The restart arrow is not a control: it is the quiet symbol that stands in the flame's place when the streak is 0 and a best streak exists; it stays in the measure beside the ring, and the head keeps its chevron (head and ring open the Szokások room). Foot „Következik: Fehérjés reggeli” (**új** wording, today „Most jön:”) with its tick or plus mark, or the same words as plain text when there is nothing to tap (stays). The state is always teal (today rose in the morning, violet in the evening). **Empty:** head „Szokások”, state „Építsd fel a reggeli láncod”, sentence: the existing purpose line, button „Összerakom” (**új**; the card has no button label today), which starts the chain wizard as the whole card does today; the offline mark and the error line stay. | A szokáslánc kártyája marad a körrel, a lánggal és a hét pöttyeivel, alul a most következő szokással. |
| 10 | Fejezd be a láncaid (R13) | elöl | Card: sentence + foot | Own icon (today the clipboard of the card above). The head's state stays („N szokás még hiányzik” / „Minden szokás bent van”). One sentence that says what the button does (**új**): „A Rutinod többi szokásláncát egy érintéssel létrehozom.” Foot „Befejezem” („Befejezem…” while it runs), as today. | Ha a Rutinodból még hiányzik szokáslánc, ez a kártya egy mondatban megmondja, mit hoz létre a gomb. |
| 11 | Emlékeztetők (R14) | elöl | Card, rows (up to three), foot row „Mind a(z) N mai”: the tall step | The state stays („Mind kész” / „N vár még ma”). The tick ring moves onto the shared edge, in the icon's place (§5.1); paddings even (today 20 above, 6 or 12 below); the time is the row's end value, in the one time style (**új** as a look: today large and white). The red line with „Beállítások” stays when it cannot ring. | A mai emlékeztetők egy kártyán, legfeljebb három sorban; a többi egy érintésre van. |
| 12 | Nézd át a múlt heted, A heted variant (R9) | elöl | Invitation, Ma's first choice for the photo | Head „A heted” (**új** as a head; the page's own name; today „Nézd át a múlt heted”). The state keeps today's words: „N kérdés vár · idő” or „Elolvasod két perc alatt”; it wraps, never cut, and nothing is dropped from it. Sentence: the existing purpose line; button „Átnézem” (**új**). Was a 140 pt head-only card with a tint that never showed. Opens the A heted page with a zoom, as today. The weekly slot (this row and row 13) moves below the habit chain and Emlékeztetők (today above them). | A múlt heted átnézésére fotós kártya hív egy gombbal. |
| 13 | Nézd át a múlt heted, Heti tanulás variant (R10) | elöl | Invitation with its X; it never shows together with #12 | Head „Heti tanulás” (**új** as a head; today „Nézd át a múlt heted”), state: the week's dates; the existing purpose line; button „Megnézem” (**új**). The head's name now tells the two apart. | A heti kalóriatanulás ugyanilyen hívogató kártya, a sarkában X-szel el is teheted. |
| 14 | Egészség (R11) | elöl | Card: ring + line; waiting: pressed with the counter; unread day: one row | Content unchanged („Rendben” / „1 érték eltér”, the 64 pt ring, one sentence, the gap states). First card of „Ma”: it moves below the habit chain and Emlékeztetők (today above them). While the day loads it keeps its place as a bone. Its chevron keeps going to the Test tab, as today, until `mezo-r36n9.612` gives it its own page (§5.1). | Az Egészség kártya marad: egy kör és egy mondat arról, mi tér el a szokásostól. |
| 15 | Running Rutin (R15) | elöl | Card: value over a strip (the low step) | The approved card of #293 changes in form only, and that needs his word at the look (§8.2 row 15). „7. hét” moves from the head's state to the card's value, large, with its meaning on the same baseline: the programme's length in today's spoken words („a 12-ből”; **új** as visible text: today the length is only spoken; the suffix must follow the number, -ból or -ből, where today's spoken string has it fixed). The weeks' road stands directly under the value as its strip, at today's size. The head is the Rutin's name alone with its chevron: the value says the week, nothing twice. It is built like its siblings on Edzés, the block and „A heti terv”. About 158 pt (§5.2; about 107 pt today). | A futó Rutinod kártyáján nagy számmal áll, hányadik hétnél tartasz és hány hétből, alatta a hetek csíkja. |
| 16 | Rutin card (R16): „Építsük fel a Rutinod” / „Folytasd (n / N)” / „Hamarosan indul a Rutinod” / „Jöhet a következő Rutin” | elöl | None, half-done, ended: invitation (photo when no weekly card shows). Planned: card with the start day as its sentence | None, half-done, ended: the head keeps today's title and state („Kb. 10 perc”, „Félbehagyva”, „Véget ért”); sentence: the existing purpose line; button „Kezdjük” / „Folytatom” / „Összerakom az újat” (**új**) for what the whole card does today. Planned: the head is the title alone (no state); the start day moves from the state into one sentence (**új**), e.g. „Január 5-én indul.” (today a bare date as the head's state, „jan. 5.”), so the date does not stand twice. It opens as today: the invitation opens the Rutin wizard as a full-screen cover, the planned card opens the Rutin page. The dead tint and the never-drawn kcal branch go. | Ha nincs futó Rutinod, fotós kártya hív az építésére; ha már készül vagy hamarosan indul, sima kártya mondja meg. |
| 17 | Szakértők (R17) | elöl | Row, joined to the Rutin card's group. Under variant P2 it is Ma's standing photo card while no invitation holds the photo (§5.6) | A head-only card becomes a row: icon, „Szakértők”, chevron; under the name its state when something waits („Ma N dolog vár rád”), otherwise the existing purpose line (VoiceOver reads both). The error line stays, in the warning colour under the row. Opens by pushing, not by zooming. One of the places where a door became a row (§5.3, the list risk). | A Szakértők ajtaja keskeny sor lesz a kártyák alatt: ha van állapota, az áll a neve alatt, különben a magyarázó mondat. Ha minden oldalra állandó fotós kártyát kérsz, a Ma oldalon a Szakértők lesz az, amikor más kártya nem viszi a képet. |
| 18 | A nap menete (R18) | elöl | Card, rows, pressed; all rows out (#327) | The bare title and the bare rows become one card with the shared head: the name alone, with the clay clock icon of the existing set (`pc-ico-clock`; no card head on the four tabs wears it). A row: the mark on the shared edge, 22 pt (today a 36 pt seat); the title with its one fact as the quiet second part of the title line where it exists („Alvás · 6 óra 11 perc”, „Ebéd · 640 kcal”); the clock time as the end value in the one time style (today a leading 44 pt column). Rows stay 44 pt; a planned row's title stays dimmed. „6 ó 11 p” becomes „6 óra 11 perc” (**új**). On a past day the empty text no longer says „Ma” (**új**: „Erre a napra nincs bejegyzés.”). | A nap menete végig kint marad az oldal alján, csak most egy kártyán, fejléccel, mint a többi. |

**First screen:** header, Atlas's message with the next thing, the three rings, and the head of the first card of
„Most” (on an ordinary day the habit chain). **Past day:** lead, rings on a pressed pane (read-only), notice row,
A nap menete.

**Sorting in numbers:** 1 kiemelt, 17 elöl, nothing behind a door, nothing dropped.

**Duplicates and unclear labels found**

- Alvás stands three times (the ring, Egészség's sentence, the first row of A nap menete); `mezo-r36n9.612` would add a
  fourth. §9 says which one leads.
- The next thing stands in the lead's button and again as a row of A nap menete (kept: the log stays out by #327). Two
  words for it, „Következik:” and „Most jön:”; proposed „Következik:” on both.
- „Nézd át a múlt heted” is one title for two different things; the same page is „A heted · dátum” on Napló. Proposed:
  the head is „A heted” wherever that page opens, and „Heti tanulás” for the other.
- The habit card and „Fejezd be a láncaid” share one icon; „láncaid” and „Befejezem” do not say what gets created.
- „6 ó 11 p”: abbreviations outside the allowed units (fixed). „Később dől el” does not say what is decided later:
  not solved by the card system, named to him, its own small issue (§12).
- Rutin building is invited with two wordings („Építsük fel a Rutinod” on Ma, „Építsd fel a Rutinod” on Edzés);
  proposed „Építsük fel a Rutinod” on both.
- A reminder's time is large and white while the same clock in A nap menete is small and grey: the one time style
  fixes it.
- The list risk (§5.3): Szakértők becomes a row under the Rutin card. Ma still has four cards with a graphic (the
  rings, the habit ring, Egészség's ring, the weeks' road); the spike shows whether the foot of the page reads as
  cards.

```
 [ header ]
 ~~~ landscape ~~~~~~~~~~~~~~~~~~~~~
  (Új üzenet)                figure
  Headline, two lines
  one line
  [ Következik: Csirkés rizs 12:30 >]
   ( o )     ( o )     ( o )           glance
 ------------------------------------  28
 | Szokáslánc      Folyamatban    > |
 | (ring) láng 12 nap  . . . . . . .|  Most
 | [        Következik: …         ] |
 |----------------------------------|  12
 | Emlékeztetők   2 vár még ma    > |
 |----------------------------------|  12
 | A heted   3 kérdés vár · idő     |  on the photo
 |#### free picture zone ###########|
 | one sentence                     |
 | [           Átnézem            ] |
 ------------------------------------  28
 | Egészség   1 érték eltér       > |  Ma
 | (ring) one sentence              |
 ------------------------------------  28
 | Rutin neve                     > |  Tovább
 | 7. hét  a 12-ből                 |  the value
 | ========----------------         |  its strip: the weeks' road
 | Szakértők                      > |  row, 12
 ------------------------------------  28
 | A nap menete                     |  log
 | o Alvás · 6 óra 11 perc    6:40  |  (all rows)
```

In the sketches a head is drawn on one line to save room: the state („Folyamatban”, „1 érték eltér”) stands under the
name, as in `PCCardHead`. A value card's head has no state: its value stands large under the head.

### 6.2 Étel (13 elements)

| # | Element | Sorting | Form | What changes | For the owner |
|---|---|---|---|---|---|
| 1 | Energy hero (R1) | kiemelt | Lead: the big eaten kcal in the fields landscape, its numbers panel kept (kanon §2.2) | The number, „/ cél kcal”, the figure, the stale line and the panel's bar with Maradt · Égetett · Nettó stay in front; over the goal „Túl” in warm red stands in the place of „Maradt”, as today. The text moves from 18 to 20 pt (the lead passes its own inset, §8.1); the three labels lose the tracked capitals (**új** as a look). **Proposed to drop:** the −1500 … +1500 net scale under the numbers (it repeats the Nettó number beside it and has no key). The stale day keeps all three numbers. | Felül a mai kalóriád áll nagyban, alatta a sáv és a három szám: mennyi maradt, mennyit égettél, mennyi a nettó. |
| 2 | State face: loading skeleton (R12) | elöl | Lead, loading face + strip bone + two card bones of the final heights | Today's 104 and 150 pt bones match no card on the page. The loading face reserves the height of the lead last shown, else the full form. | Betöltés közben a halvány helykitöltők pont akkorák, mint ami a helyükre jön. |
| 3 | State face: error (R13): „Nincs net, és ez a nap még nincs elmentve.” / „Most nem tudom betölteni a napot.” | elöl | Lead, problem face (the same as on Ma) | Was a pressed card with a round button; now the sentence and a quiet „Újra”. | Ha nem tölt be a nap, ugyanúgy szól, mint a Ma oldalon: egy mondat és egy „Újra” gomb. |
| 4 | Fehérje / Szénhidrát / Zsír (R2) | elöl | Glance strip on a head-less pressed pane (read only) | Order Szénhidrát · Fehérje · Zsír (line 86; today protein leads). Per macro: icon and name, „196 / 260 g”, a 7 pt bar in the macro's hue; the names are no longer coloured. Was a raised tile that did nothing on tap. | A három makró a kalória alatt áll a kért sorrendben: szénhidrát, fehérje, zsír. |
| 5 | Background capture cards (R3) | elöl | **Waits on him: a card.** Name: the draft's title (else the text he typed, else „Fotó az étkezésről” / „Étkezés”, as today). State, in today's words: „Kész · jóváhagyásra vár” / „Nem sikerült” (warning colour) / „A fotó még a telefonon van”, followed by the capture time in the one time style, as today's head shows it. Measure: one sentence, the explaining line. Today it is shown only when it failed and otherwise only spoken, so on a ready card and on a photo that waits it is **új** as visible text („6 tétel · 512 kcal · egynél nem vagyok biztos”, „Az étkezés elmentve, a fotó feltöltése még hátravan.”). Foot button „Megnézem” / „Újra” / „Fotó feltöltése”. X („Elvetem”, it confirms) where it has one today: ready and failed. **Still working: a row** on one tray. Name: the title; second line „Atlas elemzi” / „A telefonon van”; end value: the capture time; the 6 pt moving progress line stays as the row's thin bar while it is being analysed (still under Reduce Motion) | First under the strip. The shared head replaces the own build (today a state label with the title in 21 pt under it); nothing moves out of sight; the tint that never showed goes. Every action stays. The capture's states keep today's words, so „Kész · jóváhagyásra vár” and „A fotó még a telefonon van” wrap where they must. | Ami a jóváhagyásodra vár, kártya marad egy gombbal; ami még készül, keskeny sor a tetején. |
| 6 | Napi pontszám · Minőség · Vércukorhatás (R4) | elöl | Card, dial row of three 84 pt rings (size unchanged; the high step), each dial its own door | The head-less tile gets the shared head „Mai értékelés” (other days „A nap értékelése”, both **új**), with the day's word as the state (**új** as visible text: today only spoken); no state while the wait line of row 7 shows. Its icon is the clay medal of the existing set (`pc-ico-medal`), not the sparkles of „Minőségi tényezők” under it. No sentence explains the rings (line 104). | A három étkezési karika fejléces kártyát kap, mint a többi; mindegyik karika a saját oldalát nyitja, és ugyanakkorák, mint eddig. |
| 7 | Readings note (R5): „Rögzíts még N kcal-t, és megnyílik a mai értékelés.” and three more | elöl | The wait line of „Mai értékelés” (#318), in the card's line slot, while the day is locked or has no score | The loose grey text under the tile moves into the card. It is not a purpose line: it is what #318 asks for, the thing that is not ready waiting in its own place with the real rule's counter (the kcal still needed), so line 104 (no explaining line under the rings) is kept as written. While it shows, the head has no state: a word like „Még zárva” would say it twice. The sibling sentences stay („Kevés volt a rögzítés ezen a napon az értékeléshez.” on a locked past day). **Proposed to drop in one state:** on a day with nothing logged the line is not shown here, because „Mai étkezések” says „Még nem rögzítettél ma” (today the sentence stands twice; the same on a past day). Needs his word at the look. | Az a mondat, hogy mennyi kell még az értékeléshez, bekerül a karikák kártyájába. |
| 8 | Minőségi tényezők (R9) | elöl | Card, up to four rows (the tall step); the head opens the whole list, each row its factor | Moves directly under the score it explains. A row: icon on the edge (today a 38 pt seat), the name, the 48 pt bar as the small graphic before the value (stays), the signed points „+12 pont” / „−4 pont” (**új**) in green or red, chevron. The head's state („Ma semmi nem vitt el pontot” / „Aznap semmi nem vitt el pontot”) and the purpose line („Innen látod, mi emelte és mi rontotta a nap pontszámát.”, only on a day with a score) stay. **Proposed to drop:** the two small labels „Legtöbbet adta” / „Legtöbbet elvitt” (the sign and the colour say it; VoiceOver keeps the words). With no data: one row. | A pontszámot emelő és rontó tényezők közvetlenül a karikák alá kerülnek, a két kis felirat nélkül. |
| 9 | Étel-célok (R8) | elöl | Card, up to three rows (the tall step); one row when every goal is fine or there is no data | Content unchanged („2 figyelmet kér, 4 rendben”, the purpose line). A row: the name, „saját cél” where it applies, „value / goal unit” as the end value (red over a limit), and the 7 pt bar as the thin bar under the row's text (stays). A goal without data shows „–” (**új**: today „nincs adat”; §5.4). Folding to a row shortens the page on a good day. | Az étel-célokból továbbra is csak az látszik, ami figyelmet kér; ha minden rendben, egy sorra húzódik össze. |
| 10 | Mai étkezések / Étkezések (R10) | elöl | Card, rows, all meals of the day (a log, #278); foot button „Étkezés rögzítése” as today | A row: the 46 pt score seal with its spark as the leading mark (stays; „–” on a plain disc without a score), the name, the values with their clay macro icons, chevron. The values follow his order: kcal, szénhidrát, fehérje, zsír (today protein first, kcal last). Whether the foot button stays beside the shared „+” is his question (§14.2, question 3); the spike shows it, and it goes only on his word. Empty: one row. | A rögzített étkezések egy kártyán, soronként; a kalória áll elöl. |
| 11 | Keresés (R6) | elöl | First row of the door tray | The full-width card becomes a row with its sentence as the second line („Receptek, ételek és a kamrád egy helyen. Amit megtalálsz, egy érintéssel rögzíted.”). „Receptek” stays directly under it (#305). Opens by pushing. | A keresés az oldal alján, az ajtók sorában áll, ugyanazzal a mondattal. |
| 12 | Receptek \| Kamra (R7) | elöl | Two rows of the door tray. Under variant P2 Receptek is Étel's standing photo card while Heti menü does not hold the photo (§5.6) | The two inset half-width tiles (text at 36 pt, no chevron) become two full-width rows on the shared edge with their lines („Amiket főzni szoktál”, „Az elmentett ételeid”) and a chevron. When only one of the two exists, the tray has that one row (today a full-width card of its own). | A Receptek és a Kamra két teljes szélességű sor lesz, nem két fél kártya. Ha minden oldalra állandó fotós kártyát kérsz, az Étel oldalon a Receptek lesz az, amikor a heti menü nem viszi a képet. |
| 13 | Heti menü / Bevásárlólista (R11) | elöl | Two rows of the door tray. While the week has no menu or it waits for his approval, Heti menü is the tab's invitation instead and its row leaves the tray (four rows): it stands in one place | Their own tray and hand-made heads merge into the one door tray. The menu's state, today a bare glyph with the words only spoken, is written out under the name from today's spoken words (**új** as visible text): „E hét · még nincs menü” / „E hét · jóváhagyásra vár” / „E hét · jóváhagyva” (or „Jövő hét · …”), „Válaszd ki a recepteket hozzá”, and in the warning colour „Most nem tudom betölteni”. Heti menü's purpose line („A receptjeidből, a napi kalóriádhoz igazítva”) is spoken only while its state shows, which is always: it is no longer visible on the row (§8.2 row 6). Bevásárlólista keeps its „3 / 12” count as the end value; its purpose line is the second line. Late rows keep bones. The chooser decides the invitation and the tray from the same cached menu state, so the tray is laid out once. As invitation: head „Heti menü”, state „Még nincs menü” / „Jóváhagyásra vár” (**új**), the existing purpose line, button „Összeállítom” / „Átnézem” (**új**). | A heti menü és a bevásárlólista a lenti ajtók közé kerül; ha a menü rád vár, fotós kártya hív rá. |

**First screen:** header, the eaten kcal with its three numbers, the three macros, and the head of the first card.
**Order below:** captures that wait · Mai értékelés · Minőségi tényezők · Étel-célok · (Heti menü as invitation) · Mai
étkezések · the door tray (Keresés, Receptek, Kamra, Heti menü, Bevásárlólista; Heti menü's row is not in the tray
while its invitation stands).

**Sorting in numbers:** 1 kiemelt, 12 elöl, nothing behind a door. Three proposed drops of shown content: the net
scale, the two factor labels, the repeated empty-day sentence. One control waits for his answer: „Étkezés rögzítése”.

**Duplicates and unclear labels found**

- The macro order breaks line 86 in two places (the macro block starts with Fehérje, the meal rows end with kcal).
  Fixed.
- Vércukorhatás stands as a ring („1 kiugrás”) and again as a factor row; Só stands in Étel-célok and in the factors.
- „Minőség”, „Minőségi tényezők” and „Napi pontszám”: the factors explain the score but are named after Minőség. The
  same score is „Kaja-pontszám” on Napló. A known duplicate that this work does not solve: no rename here
  (`mezo-r36n9.612` owns Napló's rows, and among Lépés, Kardió and Stressz „Napi pontszám” would read as a score of the
  whole day). Named to him, its own small issue (§12).
- „Nettó” and „Égetett” are not explained anywhere; the net scale has no key. The scale is proposed to go; the two
  labels are not solved by the card system, are named to him and become their own small issue (§12).
- Three ways to log a meal on one screen: „Étkezés rögzítése”, Keresés („egy érintéssel rögzíted”) and the „+” of the
  bottom bar. On Súly he dropped a log button for this reason (line 18).
- „saját cél” on a goal row is the only action-coloured word inside a card, and does not say whose goal it replaces.
  Not solved here; named to him, its own small issue (§12).
- The list risk (§5.3): Étel has the longest run of row cards (factors, goals, meals), and it now ends in a five-row
  door tray. The three-ring card above and the photo card, when it shows, are what break it; the spike must show
  whether that is enough, and the session lead names it to him (§12).

```
 ~~~ landscape ~~~~~~~~~~~~~~~~~~~~~
  1 820  / 2 400 kcal        figure
 [ ====------  Maradt Égetett Nettó ]
 ( Szénhidrát   Fehérje    Zsír    )   glance, pressed
 ------------------------------------  28
 | Mai értékelés   (the day's word) |
 |   (O)      (O)      (O)          |  Ma, 84 pt rings
 |----------------------------------|  12
 | Minőségi tényezők              > |
 |  + + − −  rows                   |
 |----------------------------------|  12
 | Étel-célok  2 figyelmet kér    > |
 ------------------------------------  28
 | Mai étkezések    rows            |
 | [      Étkezés rögzítése       ] |
 ------------------------------------  28
 | Keresés · Receptek · Kamra ·     |  doors
 | Heti menü · Bevásárlólista       |
```

### 6.3 Napló (9 elements)

Napló gets the lightest touch, on purpose: its lead and carousel were approved as they are (#222, #356), and
`mezo-r36n9.612` re-sorts the page and adds its Tested group as two rows (§9.1). What is done here is what that work
keeps.

**Said plainly.** After both works Napló is a lead, a carousel and row trays, with no headed card and no photo under
either photo variant: once `mezo-r36n9.612` has moved „A heted” to the Atlas page, Napló has no standing door (§5.6).
It is the tab where the anti-goal „csupa szöveg és lista” is most at risk, and the same day he said of
another overview that rows and door cards are not enough („nincs dashboard feeling csak sorok és kártyák”). The spike
must show Napló as it will stand after `mezo-r36n9.612` (§12), and the session lead names this to him with the stills.

| # | Element | Sorting | Form | What changes | For the owner |
|---|---|---|---|---|---|
| 1 | The day's four check-ins (R1) | kiemelt | Lead, as approved: the four beads, the purpose line, the button row, in the valley landscape; a done bead opens its answers as a pressed card under it | Content and composition unchanged. The button row stays whole: the teal „Check-in reggel / délben / délután / este” while a moment is open, otherwise the round „+” („Új bejelentkezés”); before it the round catch-up arrow when a moment was missed, with its menu of the missed moments when there are several; on a past day the arrow alone, full width, reading „Pótlás”. Shared edge; the answers card gets radius 20 and the module's padding. The next check-in's time is written one way (**új**: today three forms, „10:00-tól”, „14:30 után”, „18:00-tól”; proposed „14:30-tól” everywhere). | A Napló teteje marad: a négy napszak köre, alatta a bejelentkezés gombja. |
| 2 | Loading placeholder (R9) | elöl | Lead, loading face + bones of the final heights; the A heted row works meanwhile | The clay book on a plinth with mixed-width bones becomes the shared loading face. VoiceOver „Töltöm a naplódat” stays. | Betöltés közben ugyanott állnak a halvány helykitöltők, ahol utána a tartalom lesz. |
| 3 | Writing well (R2): „Mi történt?”, the save check, „Másik napra”, the day's lines, „Hozzáírás” | elöl | The lead's second block in the landscape, as approved (#356) | Unchanged but the edge (18 to 20 pt). The failed-save sentence stays in red under the field. | A naplóíró mező és a mai soraid ugyanott maradnak, a figura mellett. |
| 4 | The closed day's evening summary, past day (R3) | elöl | Pressed row tray, no title (#276) | Rows take the shared row geometry; content unchanged (A nap mérlege, A nap célja, Energia este, Atlas céljai, the quoted line, or in its place „Hangfelvétel · szöveggé alakítom, amint lesz net”). | Múlt napon az esti zárás összefoglalója ugyanott áll, ugyanazokkal a sorokkal. |
| 5 | A napod átlaga (R4) | elöl | Free carousel under its title, as he chose (#222) | Cards take the module's padding and edge; content unchanged (the average, the trend arrow, the four moment dials, the footnote when there is a trend). Hangulat needs its own clay icon. | A napi átlagaid lapozható kártyái maradnak, ahogy választottad. |
| 6 | Manual rows (R6): Víz, Koffein, Alkohol, Kiegészítők, Sport | elöl | Row tray, head-less (each row says what it is) | Content and controls unchanged („+” 200 ml, the two steppers, the two doors); rows take the shared geometry and the one chevron; empty values become „–” (**új**: today „nincs adat”, „0 perc”, „– csésze”; the same on the automatic rows and on Étel-célok, §5.4). Kiegészítők and Sport keep their chevron although they open a quick-log panel, not a page: `mezo-r36n9.612` owns these rows (§5.1). | Amit kézzel írsz be (víz, kávé, alkohol, kiegészítők, sport), egy közös dobozban marad, soronként, ugyanazokkal a gombokkal. |
| 7 | Feedback line (R7): „Víz +200 ml” / „Most nem sikerült elmenteni — próbáld újra.” | elhagynám (the echo) · elöl (the failure) | No block of its own | **Proposed to drop:** „Víz +200 ml”, which repeats what the Víz row just showed and pushes the two lists 56 pt apart. The failure sentence stays, in red, under the row that failed. | A „Víz +200 ml” szürke sort elhagynám, mert a sor száma úgyis változik; ha nem sikerül a mentés, a sor alatt pirossal szól. |
| 8 | Automatic rows (R8): Lépés, Kardió, Stressz, Kaja-pontszám | elöl | Pressed row tray (read only) that opens with its one line | The sentence that hangs loose under the list moves inside, above the first row („Ezeket nem kell beírnod: a méréseidből és a bejegyzéseidből gyűlnek.”). All four rows stay with their small graphics before the value: the 40 pt dial on Lépés and on Kaja-pontszám, the coloured arrow on Stressz. „Kaja-pontszám” keeps its name: no rename in this work. | Ami magától gyűlik, egy közös dobozban marad, soronként; a magyarázó mondat bekerül a sorok fölé. |
| 9 | A heted · dátum (R5) | elöl | Row tray of one, joined to the tray above, last on the page. Under variant P2 it is Napló's standing photo card, but only until `mezo-r36n9.612` moves it to the Atlas page; after that Napló has no standing door and no photo under either variant (§5.6) | The head-only card with a tint that never showed becomes a row: „A heted · dec. 21. – dec. 27.”, chevron; under the name its state („Lezárva” / „2 / 5 lépés kész”), or, while no step is done and there is no state, the existing purpose line (VoiceOver reads both). No photo here under variant P1. | A heted ajtaja keskeny sor lesz a Napló alján: ha van állapota, az áll a neve alatt, különben a magyarázó mondat. Ha minden oldalra állandó fotós kártyát kérsz, a Naplón ez lesz az, de csak amíg A heted át nem kerül az Atlas oldalra; utána a Naplón nincs fotó. |

**First screen:** header, the four beads with the check-in button, the writing field with the figure.

**Sorting in numbers:** 1 kiemelt, 7 elöl, 1 partly dropped (the success echo of the feedback line), nothing behind a
door.

**Duplicates and unclear labels found**

- One answer, two names, three places: „Feszültség” (average), „Stressz” (row) and the stress item of the check-in
  answers. Kardió's minutes and the Sport row describe the same sessions. Both rows stay here: `mezo-r36n9.612` keeps
  them and owns that decision.
- Energia is an average card and, on a past day, the „Energia este” row; Lépés is in the check-in's watch cells and in
  the Lépés row.
- The trend arrow of A napod átlaga needs a sentence to be read („A bejelentkezéseidből. A nyíl az előző hét napodhoz
  hasonlít.”): a chart with a legend, and its first half is not a whole sentence. Kept, because he approved the line on
  2026-12-31; named for the look.
- Empty values are written five ways („–”, „nincs adat”, „0 perc”, „– csésze”, „még zárva”). Fixed.
- On an older day the water „+” still works while the coffee and alcohol steppers are gone. Left as it is and named
  here: changing it would change a control.
- A done Este bead invites a tap and can open nothing.
- „Kaja-pontszám” here and „Napi pontszám” on Étel are one score with two names: a known duplicate this work does not
  solve (§6.2), named to him, its own small issue.
- Honest weakness, and the list risk of §5.3 at its strongest: Napló has no headed card and will have none after
  `mezo-r36n9.612` either (its Tested group is two rows), so it looks the least like the other three tabs. What holds
  it is the lead with its four beads and the carousel with its dials.

```
 ~~~ landscape ~~~~~~~~~~~~~~~~~~~~~
  (Reggel) (Délben) (Délután) (Este)
  purpose line
  (<)  [      Check-in délben     ]
  [ Mi történt?            ] figure
  (ok) (naptár)
 ------------------------------------  28
  A napod átlaga
  [ card ][ card ][ card ]  . . .      carousel
 ------------------------------------  28
 | Víz            800 ml / 2,5 l (+)|
 | Koffein · Alkohol · Kiegészítők  |  tray
 | Sport                          > |
 ------------------------------------  28
 | Ezeket nem kell beírnod: …       |
 | Lépés · Kardió · Stressz ·       |  tray, pressed
 | Kaja-pontszám                    |
 | A heted · dec. 21. – 27.       > |  row, 12
```

### 6.4 Edzés (9 elements)

| # | Element | Sorting | Form | What changes | For the owner |
|---|---|---|---|---|---|
| 1 | Day card, training (R1): the session name, „Pihenőnap”, „Ma nincs edzés”, „Most nem érem el”, „Edzés megvolt” | kiemelt | Lead, as approved: title, the pill „3. hét · 1. nap” and, on an odd day, the label pill beside it (a make-up day, a past or future day, no plan, not reachable), the line, the bar while a workout runs, the filled round 56 pt play („Indítás” / „Folytatom” / „Megnézem a mai eredményt”) and up to three quiet round buttons („Másik nap”, „Aznapi mozgás”, the take-back) | Content and composition unchanged; the edge moves from 18 to 20 pt. A rest day has no filled button, only the quiet ones. All three round actions fit beside the play on the smallest iPhone as today. | Az Edzés teteje marad: a mai edzésed neve a tájban, a kerek Indítás gombbal. |
| 2 | Sport card for the shown day (R2) | elöl | A further page of the lead's deck (free carousel with dots), as today | Unchanged: the sport's name with its chevron (opens the Sport page), „Megvolt, rögzítem”; once it is logged, the pressed green 56 pt check that is not a button stands in the button's place; on a sport-only day the card also carries the day's quiet round actions. The tap takes the shared press feedback. Several sports on one day are several pages. | Sportos napon a sport a tetején lapozható második oldal marad. |
| 3 | Hero skeleton (R3) | elöl | Lead, loading face | Same edge as the loaded lead, and the height of the lead last shown (else the full form), so the title does not shift. VoiceOver „Töltöm a mai edzésedet” stays. | Betöltés közben ugyanott áll a helykitöltő, ahol utána az edzés neve lesz. |
| 4 | A heti terv (R7) | elöl | Card: value over a strip (closed: the high step); the seven rows open in place; foot button „A sport oldala” (#270) | „4 / 6 edzés kész” moves from the head's state to the card's value: the count large, „edzés kész” on the same baseline (today's words; the form needs his word at the look, §8.2 row 15). The head is the name alone with its toggle. **Closed**, the value's strip is seven read-only day marks, the habit card's seven beads. They follow the gym plan only, because the value above them counts „edzés”: done, planned, missed, rest. Sport is not in the marks; it stays in the opened rows and is spoken. They do not pick a day, so no week picker returns (#267). **Open**, the marks hide (nothing twice), the value stays, and the seven day rows stand as today: the day's name („Ma · 10.”, „Kedd · 8.”, the shown day in the action colour), the blue sport mark when the day has sport (filled when done, red when missed), the gym state symbol (green check, rose circle, red x, grey dash) and the chevron; a row picks that day, as today. **A week with no training:** the head alone with its toggle, no value, no state and no marks, and the foot button (about 151 pt, the low step); this state is in the builder's walk (§12). Fallback for the look: the value without the marks. Closed it is about 231 pt (§5.2). | A heti terv kártyáján nagy számmal áll, hány edzés van kész a hétből, alatta zárva is látszik a hét hét napja; a napok sora egy érintésre nyílik, mint eddig. |
| 5 | Mezociklus block (R4, the block's own name) | elöl | Card: value over a strip (the high step) | Content and sizes unchanged; the form changes and needs his word at the look (§8.2 row 15). „3. hét” moves from the head's state to the card's value, large, with „8 hetes blokk” as its meaning on the same baseline (today's words). The head is the block's name alone with its chevron. The strip directly under the value is the week bars as today: one 92 pt bar per week with its number and, in an A–B block, its letter. The A or B letter stays as today: where today's head state carries it in the place of „8 hetes blokk” (`PEdzesParts.swift:24`), the value's meaning carries it. It is built like its siblings, Ma's running Rutin and „A heti terv”: a head with the name alone, a value and one strip. It opens the mezociklus cover, as today. While the block data loads, a bone stands here (row 6 says which). About 244 pt (§5.2). | A blokkod kártyáján nagy számmal áll, hányadik hétnél tartasz, alatta a hetek oszlopai; a kártya a heti terv alá kerül. |
| 6 | Építsd fel a Rutinod (R4, the alternative to the block card) | elöl | Invitation, Edzés's one photo, **in the block's slot**: the second card, under „A heti terv”. When there is no lead (no block and no plan for the day; the session lead confirmed „no lead” as the condition), „A heti terv” still stands first and this card second; it is then the plain form with today's filled button, because no lead carries the page's filled button. On a day whose lead has no filled button of its own (a rest day) its button is quiet, where today's is filled: a visible change, named to him (§8.2 row 12, §12) | Head „Építsük fel a Rutinod” (**új** here: Ma's wording), state „Most nincs futó blokkod”, the existing purpose line, button „Kezdjük” (**új**; today „Rutin építése”). It opens the Rutin wizard as a full-screen cover (or the mezociklus list while there is no Rutin hub), as today. The bone and the card that replaces it share the one slot, so nothing between them moves. Whether a block exists is read from the cache: a known block → the block's bone; known no block → the invitation's bone; nothing cached (first run) → the whole page is bones. | Ha nincs futó blokkod, fotós kártya hív a Rutin építésére egy gombbal. |
| 7 | A heted terhelése (R6) | elöl | Card: dial row of two 104 pt dials (size unchanged; free height); calibrating: pressed, one wait line per dial | His two-sentence line stays. Kardió then Izom as today, the number inside, the target band outside the ring, the verdict word under each („Alacsony” / „Optimális” / „Magas”). Calibrating keeps both counters and „Három hét után a saját szokásos terhelésedhez mérlek.” Before data arrives a bone, not two dials reading 0. | A heti terhelés kártyája marad a magyarázatával és a két körrel, ugyanakkora méretben. |
| 8 | Izmok terhelése (R8) | elöl · ajtó mögött (four of the eight muscles) | Card, rows in two columns (one column at accessibility sizes): the four most loaded in front, foot row „Mind a nyolc izom” (**új**) opens the rest in place | Eight rows in front become four and one tap. A row: the 44 pt muscle map as the leading mark (male profile only, as today), the name, the percent as the end value, the ten-segment bar as the thin bar under the row's text; all stay. The head's state only when empty („Ezen a héten még nincs terhelés”) and the purpose line only when the rows come from the recovery answer, as today. **Proposed to drop:** the rose / blue split inside one bar (no key; line 89 „egy sáv egy szín”); the gym and sport share stay spoken. Empty: one row. | Az izmok kártyáján elöl a négy legjobban terhelt izom áll, a többi egy érintésre nyílik le. |
| 9 | Egyedi edzés \| Egyedi sport (R5) | elöl | Row tray of two, last on the page. Under variant P2 Egyedi edzés is Edzés's standing photo card while no invitation holds the photo (§5.6) | The two inset half-width tiles become two full-width rows with their lines („Saját edzés a terveden kívül”, „Futás, röplabda, bármi más”). How they open does not change: „Egyedi edzés” pushes its page and ends in a chevron; „Egyedi sport” opens the sport log sheet and ends in a round „+” mark instead of a chevron. | Az egyedi edzés és az egyedi sport két teljes szélességű sor lesz az oldal alján. Ha minden oldalra állandó fotós kártyát kérsz, az Edzés oldalon az Egyedi edzés lesz az, amikor más kártya nem viszi a képet. |

**First screen:** header, today's workout in the landscape, and „A heti terv” with its large count and the week's
seven marks. Edzés has no glance strip: it has no three equal measures.

**Order below:** A heti terv · the block, or in the same slot the Rutin invitation when no block runs · A heted
terhelése · Izmok terhelése · the two doors. With no lead the page opens with „A heti terv”; the Rutin card under it
is the plain form with the filled button. On a rest day, whose lead has no filled button, the Rutin invitation's button
is quiet (row 6).

**Sorting in numbers:** 1 kiemelt, 8 elöl; behind a door (one tap, in place): four of the eight muscles; one proposed
drop: the two-colour split of the muscle bar.

**Duplicates and unclear labels found**

- „3. hét” stands in the lead's pill and again as the block card's value: named here, kept.
- Three neighbouring names are nearly the same: „A heted terhelése”, „A heti terv”, „Izmok terhelése”; „A heted” is
  also the weekly review. Not solved by the card system, and no rename is proposed here; named to him, its own small
  issue (§12).
- Three words for the programme on one page: Rutin (the button), blokk („Most nincs futó blokkod”) and the
  mezociklus's name; the build card and the block card wear one icon.
- The load dials show a bare number („1640”, „1400”) with no unit. Not solved by the card system; named to him, its
  own small issue (§12).
- „Egyedi sport” logs a sport (the same sheet as the sport card's tick); its name does not say so. The „+” mark at the
  row's end now shows that it records; the name is not solved here, is named to him and becomes its own small issue.
- A muscle row shows one amount twice (the percent and the ten-segment bar); what the percent measures is said only
  when the purpose line shows. The muscle maps exist only for a male profile.
- The chevron means four things on this page today (opens a page, opens in place, opens a cover, opens a sheet). After
  this work: right for a page, down for in place, a „+” mark for the log sheet. Kept as today and named in §5.1: the
  block card's chevron (a cover) and the chevron of an opened day row (it picks the day).
- The list risk (§5.3): the two Egyedi doors are two rows at the foot. Edzés keeps three cards with a graphic above
  them (the week bars, the two dials, the muscle rows with their maps).

```
 ~~~ landscape ~~~~~~~~~~~~~~~~~~~~~
  Vállak és hát               figure
  (3. hét · 1. nap)
  (>)  (<>)
 ------------------------------------  28
 | A heti terv                    v |
 | 4 / 6 edzés kész                 |  the plan: the value
 | o o o o . . .   (seven marks)    |  its strip
 | [        A sport oldala        ] |
 |----------------------------------|  12
 | Hypertrophy · Ősz              > |  the block, or in this
 | 3. hét  8 hetes blokk            |  slot the Rutin invitation:
 | # # # . . . . .   (week bars)    |  the value, its strip
 ------------------------------------  28
 | A heted terhelése                |
 | two sentences                    |  the load
 |    (O)          (O)              |  104 pt dials
 |----------------------------------|  12
 | Izmok terhelése                  |
 | 4 rows   [ Mind a nyolc izom v ] |
 ------------------------------------  28
 | Egyedi edzés                   > |  doors
 | Egyedi sport                 (+) |
```

## 7. Photos

**The list.** Four files in this work, and one subject reserved. The subjects below are those of direction (a), the
still life; they are examples until he has picked the picture direction (below). Apart from „A heted”, which the spike
needs in all three directions, nothing is sourced for good before his pick.

| Key | Card | Tab | Subject in direction (a), the still life |
|---|---|---|---|
| `pc-invite-het` | A heted | Ma | Seven smooth river stones in a row on dark slate, low side light |
| `pc-invite-tanulas` | Heti tanulás | Ma | A plain glazed bowl and a wooden spoon on a dark table, side light; nothing branded |
| `pc-invite-rutin` | Rutin: „Építsük fel a Rutinod”, „Folytasd”, „Jöhet a következő Rutin” | Ma and Edzés (the same invitation, the same picture: my call) | An open paper week planner with empty columns and a pencil on a wooden table, window light; no legible writing |
| `pc-invite-menu` | Heti menü (no menu this week, or it waits for approval) | Étel | Raw vegetables and herbs on a wooden board seen from above on a dark table; no packaging, no labels |
| reserved, not made here | a body-data nudge, if `mezo-r36n9.612` asks for one; Napló has no slot for it today (§5.6, §9.1) | – | A cloth measuring tape coiled on plain linen, soft daylight |

**Not sourced: a picture for the empty Szokások invitation.** It is always the plain form (§6.1 row 9): the Rutin
invitation stands above it in the priority on every day without a running Rutin, and its own slot is usually the first
under the glance, where a photo never stands. A picture, a licence row and a contrast test for a state that almost
never shows are not worth it.

**If he picks variant P2 (§5.6, §14.2 question 1), the list grows by one picture per standing door**, in the direction
he picks: Szakértők (Ma), Receptek (Étel), Egyedi edzés (Edzés), and a fourth for „A heted” as Napló's door only while
it still stands on Napló (after `mezo-r36n9.612` has moved it, Napló has no standing door and no photo, §5.6). Nothing
is sourced for them before his answer; on the spike's photo sheet they carry stand-in pictures of direction (a), marked
as stand-ins.

**Art direction. Not settled: he picks it in the spike.** What he did was point at Oura stills and say that stock
photos add a lot. The session lead looked at those eight stills again: they show photographs of people without a face
(hands on a knee, a torso) and of hills at dusk, not still lifes. So no direction is assumed, and the spike shows
„A heted” in three directions side by side, in one grade:

- **(a) a still life** (the subjects of the list above);
- **(b) a close nature detail with no horizon** (leaves, water, stone);
- **(c) a person without a recognisable face, in motion or at rest** (hands, a back, feet).

He picks the direction with the photos question of the spike, and only then is the final set sourced. For the spike
only „A heted” is sourced in full, in all three directions (licence row, grade and contrast test for each). The other
three invitations stand on the photo sheet (§12) with stand-in pictures of direction (a), marked as stand-ins in the
caption, and get their real picture after his pick. A stand-in picture never ships.

**The one hard rule is the licence rule**, and it holds in every direction: no recognisable person (no face, no tattoo
or other identifying mark), no brand, logo, packaging, legible writing, artwork or recognisable product design. A
faceless body part is allowed in direction (c), and only there.

What else holds in every direction, so the set reads as the app's own and not as stock:

- **Subjects:** one subject per picture, seen close.
- **A note for directions (a) and (b):** no horizon and no hill, so that no photographed hill stands beside the drawn
  landscape. „Never a landscape” is our inference from #219 („rajzokkal maradunk”: a photographed hill beside a drawn
  one is the clash he retired), not his word; it stays only as this note.
- **Light:** one soft side light (for a still life, from a window). No flash, no neon, no coloured gels.
- **One grade, baked into the file:** saturation about 55 %, mean luminance 0.28 or less, shadows pulled to the ground
  ink `121A26`, highlights toward warm porcelain. The recipe's values are recorded beside the manifest so a later photo
  can match.
- **Composition:** the subject in the upper right two thirds; the lower left calm and dark, where the sentence and the
  button stand.

**Sourcing and licence manifest.** Free-licence stock only (the Unsplash, Pexels and Pixabay licences), chosen so that
nothing in the frame needs a model or property release (the licence rule above; in direction (c) only a body part that
identifies nobody), because those licences give no such warranty. Machine-made
pictures are not used in this set: their commercial terms were not researched, and a machine-made picture cannot be
copyrighted (US Copyright Office, 2025-01). Paid stock would be new spending and is an always-ask item (§14.2,
question 4). The
manifest is one table, `ios/BoopKit/PHOTO-LICENCES.md` (outside `Sources/`, so it is not bundled):

| Column | Content |
|---|---|
| file | the asset key |
| URL | the picture's page at the source |
| author | as the source names them |
| downloaded | date |
| licence | name and the URL of its text as it stood that day |
| changes | crop and grade applied |

A unit test fails when an imageset of the catalog has no row in the manifest.

**Size and format budget** (calculated, confirmed in the spike):

- 1320 x 1040 px, HEIC: the widest iPhone is 440 pt at 3x, and 1040 px covers a card that has grown to about 345 pt, so
  nothing is upscaled at the large non-accessibility text sizes.
- At most 300 KB a file: 1.2 MB for the four, at most 2.4 MB if variant P2 adds up to four. The app's catalog is
  92 MB today.
- Decoded with ImageIO, downsampled to the card's pixel size, off the main thread, once; kept in an `NSCache` of at most
  two pictures (about 5.5 MB each decoded). Nothing animates.
- **Acceptance per asset, as a test:** after the scrim, the lightest pixel under the head zone and under the sentence
  and button zone gives white text at least 4.5 : 1.

**Where the files live.** A new catalog `ios/BoopKit/Sources/BoopDesign/Resources/Invites.xcassets` (the package
already processes `Resources/`). The old `Photos.xcassets` (`p-hegy`, `p-konyha`, retired with #219) is not reused and
not touched.

## 8. Shared-kit work and canon changes

### 8.1 Kit parts

All paths under `ios/BoopKit/Sources/BoopDesign/Porcelan/` unless noted. New parts are new files, so they do not
collide with the open work (§9). These parts land first, before any tab: the session of `mezo-r36n9.612` builds the
body of the Atlas page from them (§9.1), and this table with §5 is the one description of the module it reads.

| Part | File | What |
|---|---|---|
| `PCModule` | `PCModule.swift` (new) | The one container: surface by the rule of §5.1, `PCCardHead` (or, for the movement card alone, its own head passed in), the line slot (purpose line or wait line), a measure slot, an optional foot, the tap rule through `PCPress`, one combined VoiceOver element with the button separate. Padding 20, gaps 10 / 16 / 16. Replaces the hand-built `PCTile { PCCardHead … }` stacks and Ma's `PMaDoorTile`; `PCCalmCard` becomes a thin wrapper over it. |
| Measure parts | `PCModule.swift` | `PCValueLine` (one number in `PCFont.number(34)`, its unit and meaning on the same baseline in `PCFont.body`, `PC.ink2`; one optional strip slot 10 pt under it, which takes the existing graphic at today's size: the weeks' road, the week bars, `PCDayMarks`; value and strip are one VoiceOver sentence), `PCRingLine` (the 64 pt ring + one line), `PCDialRow` (2 to 4 dials at the size passed in: 84 pt on Étel, 104 pt on Edzés, both as today; optional verdict word, each optionally a button, wrapping at accessibility sizes), `PCDayMarks` (seven read-only marks). A strip is never a measure by itself: it stands only in `PCValueLine`'s strip slot. A sentence is a text in the role of §5.4. Only `PCValueLine` draws a large number, and only the three value cards use it (§5.1). |
| `PCRowTray`, `PCRow` | `PCRowTray.swift` (new) | A row with the head's geometry (icon 22 on the 20 pt edge, gap 10, name in `PCCalm.says`, the state or the purpose line under it, end zone with a value and a chevron, a „+” mark or one control), min 56 (log rows 44), hairline from the text, an optional opening line. Two optional slots (§5.1): `leading:` a mark larger than 22 pt (the tray then uses one leading width for all its rows), and either `graphic:` one small view before the value or `bar:` a thin view under the row's text. The leading slot also takes a tick ring in the icon's place (Emlékeztetők). Replaces `PMealDoorRow`, `PEtelWeekDoors.row`, `PNaploRow`, `PNaploWellList` and, on the four tabs, `PCShelfRow` (whose chevron becomes `PCQuietChevron`). |
| `PCLeadFrame`, `PCGlanceStrip` | `PCLead.swift` (new) | The frame of a bare lead: the 20 pt edge, the figure slot (figure or clay object), and the loading, problem and empty faces; the loading face reserves the height of the lead last shown (cached per tab), else the full form; reads `pcOnLandscape`. The strip: three or four equal measures, bare, or on one head-less pane that is raised when its measures are tapped and pressed when they are only read. A new file. |
| `PCSceneCard` | `PCScene.swift` (owned by `mezo-r36n9.611`) | One added parameter, `inset`, with today's default (18, `PC.tilePadding`); the scene-card leads of Étel, Napló and Edzés pass 20. Ma's lead is not a scene card: it moves its button from 22 to 20 in its own file. No other call site changes, so no subpage moves (the part has 24 uses outside the four tab folders). Agreed with the session of `mezo-r36n9.611` before the edit. |
| `PCInviteCard`, `PCPhoto` | `PCInvite.swift` (new) | §5.6: the photo through `PCWideCard` with inset 0, the fixed scrim, the on-photo button fill, the optional X, the plain fallback with the same body-size sentence, the downsampled decode and cache. |
| `PCCardHead` | `PCCalm.swift` | The state stays optional. `End` gains `.toggle(open:)` and `.close`; minimum head block 45 pt. `PCQuietButton` gains the on-photo fill; one alignment rule (centred; leading only with a trailing value). |
| Surfaces | `PCSurfaces.swift`, `PCGlass.swift` | `PCRaised`, `PCPressed` and `PCGlassPane` gain `light: PCHue?` (variant A). `PCTile` and `PCWell` assert in debug builds on a tint without `lead: true`. |
| Tokens | `PCTokens.swift` | `PC.cardPadding` 20 (the one card padding), `headGap` 16, `aboutGap` 10, `rowMinHeight` 56, `logRowMinHeight` 44, `inviteMinHeight` 280, `inviteFreeZone` 96. No dial or bar size token: those sizes stay where they are today. `PC.gap` 12 and `PC.groupGap` 28 keep their values and get their meaning. Additive only. |
| Page | `PCChrome.swift` | `PCGroup { }`, a stack with `PC.gap`, so a page declares its groups and the 28 pt stack stays the page's. |
| Waiting | `PCWait.swift` | No change of behaviour; bone presets for the three card steps (low, high, tall), the invitation and a row. |
| App side | `ios/Boop/Porcelan/Keret/PInvite.swift` (new) | One pure chooser per tab, unit-tested, reading cached state only: which card holds the tab's photo (the priority list of variant P1, or the standing door of variant P2, by his answer), Heti menü's one place (invitation or tray row), and which bone stands in the block's slot on Edzés. |
| Texts | `ios/Boop/Porcelan/PAbout.swift` | The strings marked **új** in §6; under variant P2 also one button label per standing door (§5.6). |
| Assets | `Resources/Invites.xcassets`, `ios/BoopKit/PHOTO-LICENCES.md` | §7: four pictures, or up to eight under variant P2, in the direction he picks. |
| Icons | `.claude/skills/atepites/kepek.md` (the picture budget) | From the existing clay set, each worn by no other card head on the four tabs: the medal (`pc-ico-medal`) for „Mai értékelés”, so it does not repeat the sparkles of „Minőségi tényezők” under it (#292 rule 8); the clock (`pc-ico-clock`) for „A nap menete”. Needed, not in the set: footsteps (Az első lépéseid), a face (Hangulat), an own icon for „Fejezd be a láncaid”. The spike may show a stand-in and says so on the still; a stand-in never ships. |
| Lint | `scripts/lint-ios-cards.mjs` (new) | Fails on a hand-built card surface (`.background { PCRaised`, `PCTile(padding:`, a literal card padding) inside `Porcelan/Ma`, `Etel`, `Naplo`, `Edzes`. Its allow-list names what keeps its own surface by this spec: the four leads and the cards of the two free carousels. |
| Cleanup | six call sites | The dead `tint:` arguments: `Ma/PMaLegacyCards.swift:63`, `Ma/PMaWeekCards.swift:21`, `Naplo/PNaploParts.swift:44`, `:297`, `:542`, `Etel/PEtelParts.swift:352`. |

### 8.2 Canon changes to write back

Each is written into `kanon.md` and `docs/IZLES.md` in the same change that builds it, with the decision number taken
at the final rebase.

| # | Change | Where | Standing |
|---|---|---|---|
| 1 | A photo is allowed on invitation cards; tops and heads stay drawn. On a photo card the text stands on the picture, over the card's own scrim: the one pattern where „text never on the picture” does not hold, and that rule gets this exception written in. New pattern row „Invitation card” (`PCInviteCard`), the art direction and the manifest. | IZLES line 45 (#219) and line 109; kanon §2.2, §6 („text never on the picture”), §7, new §10 row | **follows from his decision of 2027-01-02** (a darkened photo with one button); he sees text on a picture for the first time in the spike |
| 2 | Only if he picks variant P2: one standing door per tab also carries a photo while no invitation does. | the same places as row 1 | **needs the owner's word** (his answer to question 1 of §14.2; it widens his decision of the same day) |
| 3 | If he picks variant A: every headed card carries a soft light of its subject's hue. | kanon §2.3 | **needs the owner's word** (his pick in the spike) |
| 4 | If he picks variant B: one added line, that since #348 the landscape is the page's one coloured element and no card below it is tinted; the debug assert. | kanon §2.3 | follows from #348; no rule changes |
| 5 | The card head row grows into the module: one measure of five kinds (value, sentence, ring, dial row, rows), one foot, the named heights (row, low, high, tall), „a row is a head standing alone” with its two graphic slots, the tap rule, what the end of a row says (chevron, „+” mark). New rows „Module”, „Row tray”, „Glance strip”, „Lead frame”. Said honestly: a dial row of three rings inside a headed card („Mai értékelés”) loosens the canon's „under the head at most one ring with one line”, so this is more than an extension. | kanon §10 „Card head”; IZLES #341, #345 | **needs the owner's word** (the look OK) |
| 6 | On a main tab a door is a full-width row on a tray, not a head-only card or a half-width tile; its state stands under the name, its purpose line only while there is no state; it opens by pushing. This reverses the small-tile case of #311 and „az ajtókártyákon elég a cím”. On Étel, Keresés, Receptek and Kamra stand in the door tray at the foot, Receptek still directly under Keresés (#305). | IZLES lines 79, 103; #311's „rows of small tiles”; #305; line 12 (#232) | **needs the owner's word** |
| 7 | Groups: 12 pt inside, 28 pt between, at most four after the lead, the default order of §5.3 with its per-tab facts. No group has a head: „group heads only from three groups up” is not used on the four tabs, proximity groups instead. | kanon §2.7, §4, §5.5 | **needs the owner's word** (the look OK) |
| 8 | Ma: the movement card stands under the rings; A nap menete stands on one pressed card with the shared head, its time at the row's end; the stale notice is a row; the problem and empty leads are faces of the bare lead. | IZLES #327, #339; kanon §10 | **needs the owner's word** |
| 9 | The logged meal's values read kcal, szénhidrát, fehérje, zsír; the macro block reads Szénhidrát, Fehérje, Zsír. The canon row's text is stale. | kanon §10 „List of logged items”; IZLES line 73 | follows from his decision of 2026-12-22 (line 86) |
| 10 | „One + in the head” of the meals card is corrected to what is built: the foot button, or none, by his answer. | kanon §10 „List of logged items” | **needs the owner's word** (§14.2, question 3) |
| 11 | Étel's macros are a head-less pressed strip (read only); Étel's three rings get the head „Mai értékelés” and, on a locked day, carry the wait line of #318 („Rögzíts még N kcal-t…”) with no state in the head. Line 104 is kept as written: no line explains the rings; what stands there is the wait line, in the sense of line 96; the sentence says what is still missing, not what is there, and no have / need counter is drawn (§5.4). A capture that waits on him is the shared card, one that is still working is a row. | kanon §2.1; IZLES lines 96, 104; #318 | **needs the owner's word** |
| 12 | Edzés: the closed „A heti terv” shows seven read-only day marks of the gym plan; Izmok shows four muscles and opens the rest in place; „Egyedi sport” ends in a „+” mark; on a day whose lead has no filled button (a rest day) the button of the card that invites him to build a Rutin is quiet, where today's is filled (§6.4 row 6). | IZLES line 69 (#267) is not reversed: nothing picks a day | **needs the owner's word** |
| 13 | The state word wears the subject's hue and turns to the warning colour only for a problem; the habit chain's state is always teal. | kanon §10 „Card head” | **needs the owner's word** (small) |
| 14 | The five proposed drops of shown content (§6): three on Étel (the net scale, the two factor labels, the repeated empty sentence), one on Napló (the „Víz +200 ml” echo), one on Edzés (the bar's colour split). | `docs/IZLES.md` | **needs the owner's word** at the look |
| 15 | Three sibling cards show their state as a large value with one thin strip under it, and their head carries the name alone: Ma's running Rutin („7. hét” with the programme's length), Edzés's block („3. hét” with „8 hetes blokk”) and „A heti terv” („4 / 6 edzés kész”). It changes the approved Rutin card of #293 in form only: the same one unit („7. hét” and the weeks' road), now large. New pattern part „Value” in the „Module” row. | kanon §10 („Card head”, „Week of a run as a road”); IZLES line 52 (#293) | **needs the owner's word** at the look |

**Named as unchanged**, because the winning design had changed them: the raised pill on Ma's lead and Edzés's week pill
(kanon §10 „Message on the lead card”); Étel's numbers panel (kanon §2.2); the Sport page door by „A heti terv”
(#270); Napló's lead and carousel (#222, #356); read-only summary rows without a title (#276); the waiting slot (#318);
every ring, dial and bar size (Ma's 62 pt rings, Étel's 84 pt rings, the 104 pt load dials, the 92 pt week bars);
raised glass for what is tapped and pressed glass for what is only read (kanon §2.1); the name „Kaja-pontszám” on
Napló; the movement card's own head; centred labels on quiet buttons.

## 9. How the pending work fits

### 9.1 `mezo-r36n9.612` (Test becomes „Atlas”; in its look round 3 on 2027-01-02)

Its spec and plan are on `origin/feat/atlas-kozpont`:
`docs/superpowers/specs/2026-12-31-atlas-kozpont-design.md` (§5.4 to §5.6, §6.3),
`docs/superpowers/plans/2026-12-31-atlas-kozpont.md`; his two decisions of 2027-01-02 are in that branch's
`docs/IZLES.md`.

| What it brings | How this grammar takes it |
|---|---|
| **The body of the Atlas page, under its map.** His words on 2027-01-02, 16:00: „na ez nagyon hot, tetszik! alatta viszont a listázás nem jó - nézd meg a Főoldalak egységes kártyarendszer munkametet kérlek és az alapján pimpeljük fel.” | That session rebuilds the list under the map **from this card system**. It reads §5 and §8.1; the kit parts of §8.1 land first; this spec stays the one source for the module, so a change to the module is made here and not in that work. His line from the same round binds both works: „nincs dashboard feeling csak sorok és kártyák” (constraint 20). |
| **Sleep on Ma.** The Alvás ring's page becomes the one sleep page. | If it also wants a card on Ma: a card in the „Ma” group before Egészség, violet, the head with the name alone, measure = a Value: last night's length as the value and the stepped night as its strip (a strip stands only under a value, §5.1), chevron to the page. It does not repeat the score: the ring in the glance strip is the one place the sleep score leads. Egészség's sentence names sleep only when sleep is the value that is off. It would be a fourth value card: the „only three” of §5.1, §5.4, §8.1 and §13 holds for this work, and that work changes it here, in this spec, if it brings the card. |
| **Egészség becomes a permanent door**, drawn on a past day too. | The same card (ring + line); it joins the past-day list of §6.1. |
| **Napló's Tested group:** Súly and Testadatok és célok. **He chose compact rows** on 2027-01-02: „a tömör sorok jobban tetszenek”. | One tray with two rows, between the journal and the manual rows, in the shared row of §5.1 (the state under the name, the value at the end). No headed card, no invitation and no photo comes to Napló from it, so variant A lights nothing there and the reserved picture of §7 has no slot. That work maps its fields to the row's slots. |
| **„A heted” leaves Napló** for the Atlas page. | Here it is only a row, so nothing is built on it. Under variant P2 it is also Napló's standing photo door, but only while it stands on Napló: once it has left, Napló has no standing door and therefore no photo under either variant (§5.6). |
| **It keeps Stressz, Kardió and Kaja-pontszám** and names the groups „Amit rögzítesz”, „Amit a nap hozott”, „Tested”. | This work drops none of those rows and renames none: „Kaja-pontszám” keeps its name, and the two names of the one score stay a known duplicate (§6.2). If he approves the group names, that work places them; this work adds no group head (§8.2 row 7). |
| **The tab's name and bar.** | Not touched here. |

**Work order** (`CLAUDE.md`: at most two pieces of work in progress, counting work that waits on him). `.612` and
`mezo-r36n9.607.1` both change Ma, and `.612` also changes Napló. So:

1. **The kit, Edzés and Étel are built first.** They overlap with no open work.
2. **The spike shows all four tabs in one round.** Ma and Napló are cut from the tip of `.612`'s branch as it stands
   that day (Alvás and Egészség as that work has them, the Tested rows, „A heted” where that work has put it), so he
   approves each page once and not twice.
3. **The build of the Ma and Napló slices starts only after `.612` has merged.**

**Shared files** (`PMaPage.swift`, `PMaBParts.swift`, `PNaploPage.swift`, `PCChrome.swift`, `PCLandscape.swift`,
`PCTokens.swift`): the kit parts here are new files and additive tokens, so the kit can land while `.612` is open.

### 9.2 `mezo-r36n9.607.1` (the Párom card on Ma; waits for his OK)

A card in the „Ma” group after Egészség: head, one measure, at most one button. If it invites (nobody is connected
yet), it is an invitation in the plain form and joins Ma's priority list after Rutin; a picture for it would be that
work's own, outside this work's four. Shared files: `PMaPage.swift`, `PCTokens.swift`. The Ma slice of this work is
built after `.612` has merged (§9.1) and is agreed with the session of `.607.1` before `PMaPage.swift` is touched.

### 9.3 `mezo-r36n9.593` (A–B weeks; merged as #357)

The block card keeps what it shipped: in an A–B block the week's letter stands where „8 hetes blokk” stands otherwise
(today in the head's state, „3. hét · most az A hét”; here as the value's meaning, §6.4 row 5) and in the spoken label.
The bars stay 92 pt. „A heti terv” shows the week being looked at.
`PEdzesParts.swift` is already on main.

### 9.4 Others

`mezo-r36n9.611` (the character trial) owns `PCScene.swift` and `PCStep.swift`. The only edit there is one added
parameter on `PCSceneCard`, `inset`, with today's default of 18; the scene-card leads of Étel, Napló and Edzés pass 20
and no other call site changes, so no subpage moves (§8.1). Ma's lead is not a scene card and moves its button from 22
to 20 in its own file. It is agreed with that session first and done last or through it. The figure slot
of the lead frame takes whatever figure that trial settles.

## 10. Prior art

| Pattern | Source | Adopted? | Why |
|---|---|---|---|
| A tab with one job, a short prioritised feed | Oura's three-tab redesign, https://ouraring.com/blog/new-oura-app-experience/ | adopted as the order rule of §5.3 | it is the „clean” he names |
| Fixed card slots (icon, title, state, chevron; one headline or number; one chart or button) in three sizes | synthesis from his eight stills; Oura documents no such rule | adopted as the module, in a row and three card steps; its one large number or headline under the head is adopted as the Value measure, on three sibling cards only (§4, call 7) | it is the coherence he names, and every card he praised carries one large number under its head; it is a reading of screenshots, not a documented system |
| Colour by domain, with the state also in words | Oura's 2025 refresh, https://www.androidpolice.com/oura-redesigned-app-brings-new-health-tracking-powers/ | variant A, for him to pick | the same source says that refresh moved away from cards: one secondary source |
| Hierarchy through layout and grouping, no decorative borders | WWDC25 design session, https://developer.apple.com/videos/play/wwdc2025/356/ | adopted (two gaps, no group titles) | |
| Standard materials for content cards; 35 % dimming under clear glass over bright media | HIG Materials, https://developer.apple.com/design/human-interface-guidelines/materials | adopted as the invitation's own drawn scrim | Porcelán's pane is see-through without blur, so the photo card needs its own shade |
| Same-kind items as uniform rows in one container, cards for mixed summaries | NN/g, https://www.nngroup.com/articles/cards-component/ ; Oura's Timeline | adopted (row trays, the logs) | |
| Pre-graded photo, bottom-weighted scrim, a near-solid fallback for Reduce Transparency and Increase Contrast, height that grows with the text | HIG Accessibility, https://developer.apple.com/design/human-interface-guidelines/accessibility | adopted (§5.6) | the scrim figures are a calculation (white text needs about 54 % black over a white pixel for 4.5 : 1) |
| A written imagery standard | an Oura art-director listing, read as a search summary only, https://jobs.femtechinsider.com/posts/4316873009-oura-principal-art-director-product-fixed-term/ | adopted as §7's written rules (the licence rule, the light, the grade); the direction itself is his pick among three | weak source; the idea stands by itself |
| Faceless, logo-free bundled set with a per-image manifest | https://unsplash.com/license , https://unsplash.com/terms , https://www.pexels.com/license/ , https://pixabay.com/en/service/terms/ | adopted as the licence rule of §7: no recognisable person, a faceless body part only in direction (c) | free licences give no release warranty |
| Machine-made pictures | https://copyright.gov/newsnet/2025/1060.html | rejected for this set | not copyrightable; generator terms not researched |
| Thumbnail decode off the main thread | https://developer.apple.com/documentation/uikit/uiimage/preparingthumbnail(of:) | adopted (ImageIO downsample) | avoids full-size decodes while scrolling |
| Oura's photo at the top of Today, its serif headlines, the disc behind its icons, its uniform tight gap | his stills | rejected | the tops stay drawn by his word; the clay icon stands bare (#341); copying trade dress is a legal risk (WHOOP v. Bevel, secondary reporting: https://the5krunner.com/2026/04/04/whoop-sues-bevel/) |

## 11. Codebase terrain

Paths under `ios/`. The line numbers are the recon's, from this branch.

| Tab | Files | Tests that assert today's page |
|---|---|---|
| Ma | `Boop/Porcelan/Ma/PMaPage.swift`, `PMaAtlasCard.swift`, `PMaNext.swift`, `PMaMozgasCard.swift`, `PMaFirstSteps.swift`, `PMaWeekCards.swift`, `PMaBParts.swift`, `PMaLegacyCards.swift`, `PMaParts.swift`; `Boop/Porcelan/Emlekeztetok/PEmlekeztetoSheets.swift`, `PEmlekeztetoRows.swift`; `Boop/Ma/MaSections.swift` | 15, among them `MaSectionsTests`, `PMaNextTests`, `ElsoLepesekTests`, `ReminderPresentationTests`, `SzakertokMaCardTests`, `DayTimelineTests`, `RutinTests` |
| Étel | `Boop/Porcelan/Etel/PEtelPage.swift`, `PEtelParts.swift`, `PEtelMealShelf.swift`; `Boop/Porcelan/EtelRogzites/PMealParts.swift` (`PMealDoorRow`); `Boop/Kaja/KajaPage.swift`, `KajaFocus.swift`, `KajaJobCards.swift` | 8, among them `KajaFocusTests`, `PAboutTests`, `PCPictureTests` |
| Napló | `Boop/Porcelan/Naplo/PNaploPage.swift`, `PNaploParts.swift`, `PNaploPastDay.swift`; `Boop/Naplo/NaploRows.swift`, `NaploDayAverages.swift` | 9, among them `NaploDayAveragesTests`, `PNaploEveningTests`, `NaploNumbersTests`, `NaploCatchUpsTests` |
| Edzés | `Boop/Porcelan/Edzes/PEdzesView.swift`, `PEdzesParts.swift`, `PEdzesText.swift`; `Boop/Edzes/EdzesRoom.swift`; `Boop/EdzesFul/EdzesFulBuilder.swift` | 6, among them `PEdzesTextTests`, `EdzesFulBuilderTests`, `EdzesFulWeekPlanTests`, `WaitPlacesTests` |
| All | `Boop/Porcelan/PorcelanShell.swift`, `Boop/Porcelan/PAbout.swift`; `BoopKit/Sources/BoopDesign/Porcelan/PCCalm.swift`, `PCSurfaces.swift`, `PCGlass.swift`, `PCWide.swift`, `PCChrome.swift`, `PCTokens.swift`, `PCScene.swift`, `PCLandscape.swift`, `PCWait.swift` | `PAboutTests`, `PCWideTests`, `PCLandscapeTests`, `PCRimTests` |

**Patterns to follow**

- Full width comes from `PCWideCard` / `.pcCard(padding:)` / `.pcWide()`; the shell turns it on for the whole tab
  (`PorcelanShell.swift:116`). A new part widens through these, never by negative padding.
- Every tappable part goes through `PCPress` or `PCPlain` (the haptics lint fails otherwise).
- Every card text lives in `PAbout.swift`, one voice; a line shows only in a state where it is true (its helper
  functions do this today).
- What shows is decided in plain functions with tests (`MaSections`, `KajaFocus`, `EdzesFulBuilder`); the invitation
  chooser follows that.
- Launch arguments drive stills: `-pcDay`, `-pcDemo`, `-pcStill`, `-pcScrollY`, `-pcSlide YES`, `-previewWait YES`.

**Known traps**

1. `PCTile` drops a tint without `lead: true` (`PCSurfaces.swift:118`): the six dead call sites of §8.1.
2. `PCTile(padding: 0)` still insets its content 4 pt from each screen edge; a photo must use `PCWideCard` with inset 0.
3. `PCTile` does not clip. A clipped photo card needs `radius: PC.tileRadius` as its zoom source.
4. The glass pane is see-through and has no blur: text on a photo is only safe over the card's own scrim.
5. The landscape is tied to the lead's top (rise 186 pt, fixed mask, it ends about 454 pt below the lead's top on Ma).
   Anything that changes what stands between the lead and the strip moves where words meet the sky.
6. `pcOnLandscape` changes how parts inside the lead draw; a part moved out of the lead loses it, one moved in gains it.
7. `PCSceneCard` pads 18, `PCCalm.padding` is 20: the 2 pt step at the top of Étel, Napló and Edzés. The part has 24
   uses outside the four tab folders, so the padding is not changed for all: it gets an `inset` parameter with today's
   default, and only the scene-card leads of Étel, Napló and Edzés pass 20; Ma's lead is not a scene card and moves its
   button from 22 to 20 in its own file (§8.1, §9.4).
8. A profile without a sex has no figure; the clay object stands in. Every lead face must place it.
9. Edzés draws no day card when there is no block and no plan for the day: today the page then opens with the Rutin
   card; in this design „A heti terv” stands above it (§6.4 row 6: the plain form with today's filled button). Today
   that card's button is filled whenever the lead has no filled button of its own (`hasPrimary`, `PEdzesParts.swift`),
   which includes a rest day with a lead. In this design it is filled only when there is no lead at all (the session
   lead confirmed „no lead” as the condition); on a day whose lead has no filled button the invitation carries the
   quiet button, a visible change from today that is named at the look (§8.2 row 12, and the Edzés line of the message
   in §12).
10. Edzés's three quiet round actions are independent (`PEdzesView.swift:251-256`); all three can show beside the play.
11. Étel can be opened as a pushed page with its own back button; the page body must not assume the tab header.
12. Accessibility sizes reshape parts (the head stacks, carousels show one page); check each new part there.
13. Pictures for food belong to `EtelRoom`; the invitation photos are a separate, bundled path.
14. `ios/RpgKit` and `ios/Rpg` hold a copy of the kit: not edited here. Old-kit `NK*` views are not reused.
15. The layout tests assert today's sections and order; they change with each tab, in the same commit.
16. The kit's stale comments describe other layouts (`PEtelMealShelf.swift:8-9`, `PEtelPage.swift:7-11`); correct them.

## 12. The spike

The first cut on the branch is the spike (throwaway quality, real data shapes, real-looking content, never his own
data). Before he sees it, the builder walks every screen by eye on the smallest iPhone at the largest text size
(`CLAUDE.md`), and a separate agent reviews it (logic, navigation and swipe-back, states, accessibility); every
Critical and Important finding is fixed first.

**All four tabs in one round.** Edzés and Étel are cut from this branch. Ma and Napló are cut from the tip of
`mezo-r36n9.612`'s branch as it stands that day, so he sees each page with that work's content already on it and
approves it once (§9.1). The spike is built on his answer to question 1 of §14.2 (variant P1 or P2), which he gives
with OK 1.

**What he is shown** (sheets of stills, and the build in the simulator on the iPhone 17 Pro Max at the default text
size):

| Sheet | Content |
|---|---|
| One per tab (four) | Ma, Étel, Napló, Edzés on an ordinary day, before and after side by side, the new and reworded texts marked |
| Colour (one) | variant A and variant B side by side (launch argument `-pcCardLight`, value A or B) |
| Photo (one) | the four invitations (A heted, Heti tanulás, Rutin, Heti menü), each on a photo and in its plain form. „A heted” stands in the three picture directions side by side, in one grade (§7): (a) a still life, (b) a close nature detail with no horizon, (c) a person without a recognisable face. The other three invitations carry stand-in pictures of direction (a), marked as stand-ins in the caption. Under variant P2 also the standing door cards (Szakértők, Receptek, Egyedi edzés; A heted on Napló only if it still stands there), with stand-in pictures of direction (a) marked the same way and their new button labels marked **új** |
| Optional | Étel with Keresés kept high (one row under the macros); „A heti terv” without the seven marks |

**What is the builder's own walk and the reviewer's, and is not sent to him unless something is wrong:**

- Sizes: iPhone SE and iPhone 17 Pro Max, default and the largest text size, for every tab.
- States, per tab: the first days (most cards waiting, `-previewWait YES`), a past day, loading, no net; Étel with a
  capture that waits for him and one still working; Edzés on a rest day, on a sport day, with no block, with no lead,
  and in a week with no training („A heti terv” as its head and its foot button).
- Settings: Reduce Transparency and Increase Contrast on Ma and Étel; Reduce Motion.
- Ma's first screen and Edzés's scroll with the figure and the photo on screen together.
- The list risk of §5.3: the foot of Étel (the five-row door tray), the foot of Edzés (the two rows), Ma's Szakértők
  row, and the whole of Napló as it stands after `.612`. The session lead names these to him with the tab sheets.

**Pass numbers the builder checks before showing it** (any miss is fixed or named on the still):

- On the smallest iPhone the first screen holds the lead, the strip and the head of the first card, on every tab.
- Length: the ordinary seeded day **without an invitation** is compared with today's page on the same day, and no tab
  is longer; Étel is at most about three screens. Days with an invitation (and, under variant P2, the standing photo
  card) are reported separately with their real length and named in the message to him.
- On the ordinary seeded day every headed card is in the low, high or tall step except those listed in §5.2; nothing
  is half-width; no card is under 132 pt.
- No ring, dial or bar is smaller than today (62, 64, 84, 104 and 92 pt).
- At the largest text size: no truncation, no mid-word break, no overlapping buttons, the photo and the figure gone.
- Every sourced photo passes the 4.5 : 1 check; `-pcSlide YES` on a tab change and a day change shows no hitch with
  photos and lights on.
- A still that shows a stand-in icon or a stand-in picture says so in its caption.

**What it must let him decide, in one answer:**

1. Colour: A or B.
2. The new arrangement of each tab, including the changes marked „needs the owner's word” in §8.2 (among them the
   large value on the three sibling cards, row 15).
3. The five proposed drops and the one move behind a door (the message below).
4. The picture direction, one of three: the still life, the close nature detail, or the person without a recognisable
   face.
5. The texts marked **új**.

With the same answer he is asked the three questions of §14.2 that go with the spike (the X on photo cards, „Étkezés
rögzítése”, paid pictures).

**The message that goes with the stills** (draft, in his language). The bracketed parts (under „Ami máshová került”,
„Hosszabb napok” and „Fotó”) depend on his answer to question 1 of §14.2, which he gives before the spike; each is
resolved to its one sentence or removed before the message is sent, and no bracket goes out:

> **Mit látsz.** A négy főoldal ugyanabból az egy kártyából épül: fent kis ikon, a név és alatta egy rövid állapot,
> alatta egy dolog (egy nagy szám, egy kör, egy mondat vagy pár sor), legalul legfeljebb egy halvány gomb. Az oldalak
> tetejének elrendezése nem változott (ami ott szöveg vagy skála változik, lent felsorolom), és egyik karika, kör vagy
> oszlop sem lett kisebb. Ami kisebb lett: az emlékeztetők órája (kisebb és halványabb, mint eddig), és a sorok ikonjai
> mögül eltűnt a korong (az első lépéseknél, a nap meneténél és az étkezési tényezőknél).
>
> **Nagy szám három kártyán.** A futó Rutin, a blokk és a heti terv kártyáján az állapot mostantól nagy számként áll a
> név alatt („7. hét”, „3. hét”, „4 / 6 edzés kész”), alatta egy vékony csíkkal; ezeken a név alatt nincs külön állapot.
>
> | Oldal | Kiemelt | Elöl | Ajtó mögött | Elhagynám |
> |---|---|---|---|---|
> | Ma | Atlas üzenete | minden más, ami ma is ott van | semmi | semmi |
> | Étel | a mai kalória | minden más | semmi | a nettó skála a három szám alatt (a Nettó szám marad) · a „Legtöbbet adta” és „Legtöbbet elvitt” kis felirat (a plusz és a mínusz megmondja) · üres napon a kétszer kiírt „Még nem rögzítettél ma” egyike |
> | Napló | a négy bejelentkezés | minden más | semmi | a „Víz +200 ml” szürke sor (a vizes sor száma úgyis változik) |
> | Edzés | a mai edzés | minden más | a nyolc izomból négy, egy érintéssel lenyílik | az izmok sávjának kétszínű bontása (nincs hozzá magyarázat) |
>
> **Ami máshová került.**
> - Étel: a Keresés, a Receptek és a Kamra az oldal aljára, az ajtók közé; a pontszám tényezői közvetlenül a három
>   karika alá; az a mondat, hogy mennyi kell még az értékeléshez, a három karika kártyájába került, a karikák fölé (a
>   karikák alá továbbra sem írok magyarázatot).
> - Ma: a mozgásról kérdező kártya a három karika alá; az Egészség kártyája és a heti átnézésre hívó kártya a
>   szokáslánc és az emlékeztetők alá került; a Szakértők keskeny sor lett a Rutin kártyája alatt.
> - Napló: A heted keskeny sor lett az oldal alján (amíg át nem kerül az Atlas oldalra).
> - Edzés: a heti terv közvetlenül a mai edzés alá; az Egyedi edzés és az Egyedi sport két sorként az oldal aljára;
>   pihenőnapon a Rutin építésére hívó kártya gombja halvány, nem kitöltött.
>
> [Ha minden oldalon van fotós kártya: a Szakértők, a Receptek és az Egyedi edzés fotós kártyaként áll, és csak akkor
> keskeny sor, amikor más kártya viszi a képet; mindegyiken egy új gombfelirat van. A Naplón A heted is ilyen kártya,
> amíg át nem kerül az Atlas oldalra; utána a Naplón nincs fotó.]
>
> **Fél kártyából sor.** A Receptek és a Kamra, illetve az Egyedi edzés és az Egyedi sport eddig két-két fél
> szélességű kártya volt; most teljes szélességű sorok. Ez megfordítja, amit korábban az egymás melletti kis kártyákról
> kértél, és amit az ajtókártyákról mondtál („elég a cím”), ezért erre külön kérem az igenedet. A Szakértők, A heted és
> a Heti menü sorában az állapot és a magyarázó mondat közül egyszerre csak az egyik látszik. Nézd meg azt is, nem
> lett-e ettől valamelyik oldal alja túl listás, főleg az Ételé és a Naplóé.
>
> **Új vagy átírt szövegek** (a képeken megjelölve):
> - Ma: „1 / 3 kész” az első lépéseknél · „Következik: …” a szokásláncon (eddig „Most jön:”) · „Összerakom” az üres
>   Szokások kártyán · „A Rutinod többi szokásláncát egy érintéssel létrehozom.” · a két heti kártya neve „A heted” és
>   „Heti tanulás” (eddig mindkettő „Nézd át a múlt heted”) · gombok: „Átnézem”, „Megnézem”, „Kezdjük”, „Folytatom”,
>   „Összerakom az újat” · a futó Rutin kártyáján látszik, hány hétből tart („7. hét a 12-ből”; a hossz eddig csak
>   felolvasva volt) · a hamarosan induló Rutin kártyáján a kezdőnap egy mondatban áll („Január 5-én indul.”; eddig
>   csak a dátum állt a név alatt) · „6 óra 11 perc” (eddig „6 ó 11 p”) · múlt napon „Erre a napra nincs bejegyzés.”
> - Étel: a három karika kártyájának neve „Mai értékelés”, más napon „A nap értékelése” · a három karika kártyáján
>   látszik a nap értékelő szava (eddig csak felolvasva volt) · a tényezőknél „+12 pont” és „−4 pont” · a
>   jóváhagyásodra váró rögzítés kártyáján már látszik a rövid összefoglaló is (eddig csak felolvasva volt), és a
>   feltöltésre váró fotónál is · a heti menü állapota ki van írva (a sorban „E hét · még nincs menü”, „E hét · jóváhagyásra vár”,
>   „E hét · jóváhagyva”, jövő hétre ugyanígy; a hívogató kártyán röviden „Még nincs menü”, „Jóváhagyásra vár”;
>   továbbá „Válaszd ki a recepteket hozzá”, „Most nem tudom betölteni”), gombjai „Összeállítom” és „Átnézem” ·
>   a „Maradt”, „Égetett”, „Nettó” felirat már nem csupa nagybetű.
> - Napló: a következő bejelentkezés ideje egyféleképp („14:30-tól”).
> - Edzés: „Építsük fel a Rutinod” (eddig itt „Építsd fel a Rutinod”), gombja „Kezdjük” · „Mind a nyolc izom”.
> - Mindenhol: az óra-perc egyféle betűvel és színnel áll (eddig négyféle volt) · ahol nincs adat, mindenhol egy
>   gondolatjel áll (a Naplón és az étel-céloknál is).
>
> **Amit ez a munka nem old meg.** Pár felirat továbbra sem mondja meg magától, mit jelent: „Nettó”, „Égetett”, a heti
> terhelés mértékegység nélküli számai, „Egyedi sport”, „saját cél”, „Később dől el”, a három hasonló név az Edzésen
> („A heted terhelése”, „A heti terv”, „Izmok terhelése”), és az, hogy ugyanaz a pontszám az Ételnél „Napi pontszám”,
> a Naplón „Kaja-pontszám”. Mindegyikre külön kis feladatot veszek fel.
>
> **Hosszabb napok.** Az oldalak ma is hosszabbak egy-két képernyőnél, és ez a munka nem rövidíti őket: a Ma, a Napló
> és az Edzés nagyjából két és fél képernyő, az Étel nagyjából három. [Ha csak a teendőre hívó kártyán van fotó: egy
> átlagos napon egyik oldal sem hosszabb, mint eddig; amikor fotós kártya áll az oldalon, az oldal annyival hosszabb,
> amennyivel a fotós kártya magasabb a régi kis kártyánál.] [Ha minden oldalon van fotós kártya: a Ma, az Étel és az
> Edzés minden nap egy fotós kártyányival hosszabb.] A képek mellé odaírom a pontos hosszakat.
>
> **Fotó.** [A válaszod szerint: vagy „csak a teendőre hívó kártyán van kép: a múlt hét átnézése, a heti tanulás, a
> Rutin építése, a heti menü”, vagy „minden oldalon mindig van egy fotós kártya”.] A múlt heti átnézés kártyáját három
> képiránnyal mutatom, ugyanabban a tónusban: egy tárgyfotóval, egy közeli természetfotóval, és egy olyan képpel, amin
> arc nélkül látszik egy ember (kéz, hát vagy láb), mozgás közben vagy pihenve. Amelyiket választod, olyan lesz a többi
> kép is; a másik három hívogató kártyán addig tárgyfotós próbakép áll, a képen megjelölve.
>
> **Amit tőled kérek, egy válaszban:** A vagy B szín · jó-e így a négy oldal, benne a három nagy számos kártya ·
> mehet-e, amit elhagynék · melyik képirány a háromból · jók-e az új szövegek. És három rövid kérdés: legyen-e X
> minden hívogató kártyán · maradjon-e az „Étkezés rögzítése” gomb · mi legyen, ha egy témához nincs jó ingyenes kép.

## 13. Kész, ha…

Written into the bd issue before the build. Every item is ticked with evidence (a still, a test run, a command's
output).

**UX/UI and performance**

- [ ] Every block under the lead of the four tabs is built from `PCModule`, `PCRowTray`, `PCGlanceStrip` or
      `PCInviteCard`, or is one of the two free carousels; `node scripts/lint-ios-cards.mjs` passes with only the
      leads and the two carousels on its allow-list.
- [ ] One card padding (20), two page gaps (12, 28) and one left edge on the four tabs; the six dead tints are gone and
      the debug assert is in.
- [ ] On the ordinary seeded day every headed card is in the low, the high or the tall step, except the two logs,
      „A heted terhelése” and the cards listed in §5.2; nothing is half-width; no card is under 132 pt.
- [ ] The three sibling cards (Ma's running Rutin, Edzés's block, „A heti terv”) carry a Value with one thin strip
      under it and the name alone in the head; the Rutin card is in the low step, the block and the closed „A heti
      terv” in the high step; no other card carries a large number.
- [ ] No ring, dial or bar is smaller than before the work (Ma's rings 62 pt, the habit and Egészség rings 64 pt,
      Étel's rings 84 pt, the load dials 104 pt, the week bars 92 pt).
- [ ] The largest text size on the smallest iPhone: every changed screen walked, no truncation or mid-word break, the
      figure and the photo leave, dial rows wrap.
- [ ] VoiceOver: a label on every touched control; reading order head, purpose line, measure, button on a card; head,
      sentence, button, X on an invitation; the photo hidden; values that are only spoken today are still spoken.
- [ ] Reduce Transparency, Increase Contrast and Reduce Motion: the plain invitation, variant B, the tinted lead; Ma's
      rings on a raised pane, Étel's macros and a past day's rings on a pressed one; no new motion.
- [ ] `-pcSlide YES` on a tab change and a day change on Étel (the heaviest page) with photos and lights: smooth; the
      first open of each tab is not slower than today; photos decode off the main thread; no work added at launch.
- [ ] Cached content shows at once; a late card or row moves nothing under the finger.

**What the owner sees**

- [ ] Each screen of the approved spike, in the colour variant he picked.
- [ ] Empty, loading, waiting, problem and offline states of every card; the first days; a past day.
- [ ] Photos as he answered question 1 of §14.2: under P1 only on invitations, under P2 one photo card per tab wherever
      its invitation or standing door shows (Napló has none once „A heted” has left it). In both: at most one photo per
      tab, never directly under the landscape or the glance, never two in a row; each card correct without its photo;
      under P2 a standing door without its photo is its row.
- [ ] The pictures are in the direction he picked out of the three: four (up to eight under P2), each with its row in
      the licence manifest and its contrast test, and each passing the licence rule of §7 (no recognisable person,
      brand, logo, packaging, legible writing, artwork or recognisable product design); none for the empty Szokások
      card; no stand-in picture ships.
- [ ] Never emoji, never „Mezo”; every new string is one he approved at the look; no stand-in icon ships.

**Parity**

- [ ] Every row of §6 ticked against the recon inventory (Ma 18, Étel 13, Napló 9, Edzés 9): each control, input and
      route works, each data field is in front or one tap away.
- [ ] Every small graphic a row carried before is still on it: the meal score seal, the muscle map and its ten-segment
      bar, the factor bar, the goal bar, the dials on Lépés and Kaja-pontszám, the Stressz arrow, the moving progress
      line of a capture.
- [ ] Only what he agreed to at the look is dropped, out of the five proposals of §6; everything else is restored.
- [ ] Everything opens the same place in the same way (page, cover, sheet) as before; only a door that became a row
      pushes instead of zooming (§8.2 row 6). Cards that open a page zoom, rows push, the Rutin invitations open the
      wizard as a full-screen cover, „Egyedi sport” opens its log sheet. Under P2 a standing photo card opens exactly
      as its door opens today (Szakértők zooms; A heted on Napló, Receptek and Egyedi edzés push their page). Swipe back from
      every page a card, a row or an invitation opens.
- [ ] No behaviour change outside this spec; Test and every subpage look and work as before (the scene card's inset
      is 20 only on the scene-card leads of Étel, Napló and Edzés; Ma's lead moved its button from 22 to 20 in its own
      file).

**Gates**

- [ ] `xcodebuild test` for BoopKit and Boop, including the changed page tests (Ma 15, Étel 8, Napló 9, Edzés 6) and
      the new ones: module slots and height steps, the row with its two graphic slots, the invitation's fallback
      rules, the per-tab chooser (the photo under P1 or P2, Heti menü's one place, the bone in the block's slot), the
      manifest test, the contrast test per photo.
- [ ] `node scripts/lint-ios-haptics.mjs`, `node scripts/gen-codemap.mjs`, `node scripts/lint-docs.mjs` (0 errors,
      0 stale).

**Docs**

- [ ] `kanon.md` and `docs/IZLES.md` carry the changes of §8.2 he agreed to, with the decision number.
- [ ] `docs/features/boop-ios.md`, the feature-index row, `.claude/skills/atepites/kepek.md` (the new icons),
      `ios/BoopKit/PHOTO-LICENCES.md`, a dated entry in `docs/milestones/roadmap.md` per merged tab, the decision row
      in `14-decisions.md`.

**Shipped**

- [ ] Merged to main tab by tab: the kit first, then Edzés and Étel; Ma and Napló only after `mezo-r36n9.612` has
      merged. Main green, the app installed on his phone and walked through on all four tabs. No backend change, so no
      deploy.
- [ ] The unclear labels this work does not solve are filed as their own small issues (§12).

## 14. Left to the builder, and open questions for the owner

### 14.1 Left to the builder

- Type and file names beyond §8.1; whether `PCModule` wraps `PCCalmCard` or replaces it.
- The exact values of the scrim, the on-photo button fill and variant A's light, tuned once in the spike within the
  rules of §5.5 and §5.6.
- The order of the tab slices within the ruling of §9.1: kit · Edzés · Étel (no open overlap); Ma and Napló are built
  only after `mezo-r36n9.612` has merged, and their spike stills are cut from the tip of that branch.
- Whether Edzés's lead title reaches 28 pt (only if the longest session name fits two lines on the smallest iPhone).
- The bones' exact heights; which late rows need a reserved slot.
- The wording of the **új** strings within the house voice (one sentence, Atlas speaks, no jargon); he approves them
  at the look. Under variant P2 this includes one button label per standing door.
- Counting, from the real state rules, on how many days a week each tab would show a photo under P1, before the
  spike, so the message carries counted numbers and not estimates.
- Whether „Most nincs futó blokkod” may say „Rutin”: only if the condition really is „no Rutin”.
- Filing one small issue for each unclear label this work does not solve (§12).

### 14.2 Questions only he can answer

Each comes with a recommendation.

**Asked now, with OK 1**, because the answer changes what is built (the chooser's rule, how many pictures are sourced,
whether Napló gets a picture at all). The spec is written so that both answers are buildable (§5.6, variants P1 and
P2).

Note for the session lead, not part of the question and not sent with it: the doors are examples he may change; and
Napló's only standing door is „A heted”, which `mezo-r36n9.612` moves to the Atlas page, so after that work Napló has
no photo under either answer (§5.6). The question says so in its cost column.

1. **Milyen gyakran láss fotót?**
   *A helyzet:* azt kérted, hogy fotó csak a teendőre hívó kártyán legyen.
   *A gond:* így a saját telefonodon alig látnál képet, pedig azt mondtad, a fotó sokat ad hozzá. Egy átlagos hét
   közepén, futó Rutin mellett egyik oldalon sincs fotó. Becslés, pontosan még nem számoltuk ki:

   | Oldal | Mikor látnál fotót, ha marad a szabály |
   |---|---|
   | Ma | hetente nagyjából egy-három napon |
   | Étel | csak amíg a heti menü rád vár |
   | Edzés | csak két edzésblokk között |
   | Napló | soha |

   | Lehetőség | Amit kapsz | Mi az ára |
   |---|---|---|
   | Csak amikor teendő van | Marad, ahogy döntöttél: kép csak azon a kártyán áll, ami hív valamire. Ha képet látsz, az mindig azt jelenti, hogy valami vár rád. | Ritkán látsz képet: a fenti táblázat szerint, a Naplón soha. Négy képet kell beszerezni. |
   | Minden oldalon mindig egy fotós kártya | Minden nap látsz képet: az oldalon mindig áll egy fotós kártya. Ha van teendő, az viszi a képet; ha nincs, az oldal egyik állandó ajtaja (a Ma oldalon a Szakértők, az Ételnél a Receptek, az Edzésnél az Egyedi edzés). | Az állandó fotós kártya nem mindig teendőre hív, így a kép már nem jelenti azt, hogy valami vár rád. Nagyjából négy képpel több kell. Minden oldal egy kártyával hosszabb. A Naplón az Atlas oldal munkája után nem lesz fotós kártya, mert A heted, ami ott a képet vinné, átkerül az Atlas oldalra. |

   *Az ajánlásom:* a második, mert azt mondtad, a fotó sokat ad hozzá, az első mellett viszont a saját telefonodon
   szinte sosem látnád.

**Asked with the spike.** Questions 2 and 4 do not block it: the spike is built on the recommended answer. Question 3
is the exception: the recommendation is to drop the button, yet the spike still shows it, so he sees what would go, and
it goes only on his word.

2. **A hívogató kártya eltehető legyen?** Ma csak a heti kalóriatanulás kártyáját lehet X-szel eltenni. A többi
   hívogató kártya addig marad, amíg meg nem csinálod, amire hív. Lehetőségek: *mindegyiken legyen X* (ami zavar,
   eltűnik, de az appnak meg kell jegyeznie, mit tettél el és meddig) · *marad, ahogy ma* (kevesebb munka, de a Rutin
   építésére hívó kártya minden nap ott lesz, amíg nincs Rutinod). Ajánlásom: marad, ahogy ma.
3. **Kell-e az „Étkezés rögzítése” gomb az Étel oldalon, ha ott a „+”?** A Súlynál ugyanezért vetted ki a rögzítés
   gombját. Lehetőségek: *marad* a rögzített étkezések kártyája alján · *elhagyjuk*, és a „+” rögzít. Ajánlásom:
   elhagyjuk; a próbán még ott lesz, hogy lásd.
4. **Ha az ingyenes képek között nem találok elég jót valamelyik témához:** vegyünk fizetős képet (képenként néhány
   ezer forint, ez új kiadás), vagy az a kártya maradjon addig kép nélkül? Ajánlásom: maradjon kép nélkül, amíg nincs
   jó ingyenes kép.

**With the spike, in the same answer** (§12): colour A or B · the four tabs, with the large value on the three sibling
cards · the five drops · the picture direction (a still life, a close nature detail, or a person without a
recognisable face) · the new texts.
