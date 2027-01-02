# Atlas, the small robot — the whole picture set (plan, `mezo-r36n9.611`)

Status: **waits for the owner's look + plan OK** (updated 2027-01-02 after the research, the second proof and the motion
trial: helper role, face without a mouth, two small motions, new budget). Branch `spike/atlas-alak-proba` holds the proof round;
the build happens on a fresh `feat/atlas-robot` cut from main (the proof pictures and the `-pcCast` switch stay behind).

## What changes for the owner

The figure on every screen is no longer a man or a woman who mirrors the user, but **Atlas himself**: the small round
porcelain robot with the woven ring on his chest. **He helps, he does not do the activity** (owner: „most a robot guggol
vagy fut ami szerintem furcsa”): he prepares, hands over, holds, measures, counts, celebrates and is there; the day is
shown by the equipment. Face: two round warm eyes, **no mouth** (owner, 2027-01-02: „mehetünk az A-val”). He **blinks**
on every scene, and on the scenes where he speaks to the user **the ring on his chest lights up softly** now and then
(owner: „legyen olyan ahol picit ragyog az atlasz logó … képekből … két féle animáció”); both come from still pictures,
no video. The scene list, rewritten to this rule: `docs/superpowers/research/atlas-porcelan/08-atlas-robot-jelenetek.md`
(102 scenes: 63 + 32 check-in + 7 full-screen). Research: `09-atlas-robot-kutatas.md`. Proof stills and the motion clip
(`atlas-mozgas.gif`): `docs/superpowers/research/atlas-porcelan/screens/p1/`.

## Amire most adsz engedélyt

- **Picture budget: at most 9.00 USD**: about 5 for the 102 scenes (one in three redone) and about 4 for the motion
  stills (a closed-eyes still for every scene, a lit-ring still for about 20). Spent so far on all pictures: 13.44 USD;
  with this at most 22.44 (`TOTAL_CAP` and `TOTAL_TARGET` in `fal.mjs` rise by exactly 9.00, quoting his OK). The ring
  glowing on every scene would be about 3 USD more; no motion at all about 4 less.
- **Removing the 203 man / woman pictures from the app** once Atlas's set is in (they stay in git history).
- **Rewriting the character rule**: `kanon.md` §6, `kepek.md`, `docs/IZLES.md` (porcelain figure rejected; the figure
  is Atlas, one for everyone), decision `#TBD` in `14-decisions.md`.
- **Merge to main and install on his phone.** No server change, no deploy, no production data change.
- From him: the phone unlocked for the install.

## Steps (each one is a commit; the first two merge together, nothing ships half human, half robot)

1. **Runner.** `scripts/atlas.py` gets every scene of the list as one line (action, eyes, framing), drawn from the
   identity picture `pc-fig-atlas-lap` alone, with the body locked wide and short-legged and one prop per scene; rounds of about 15 pictures (`a1`…`a7`), each with its own cap.
2. **Pictures.** Generate round by round; look at every picture enlarged (eyes on a target, the ring present, four
   fingers, no clothes, nothing floating, no reflection in the visor); redo what fails; cut with `cut.sh` /
   resize the full-screen ones. Catalog names lose the sex: `pc-fig-<scene>`, `pc-ind-<scene>`.
   **Motion stills** from each accepted picture (`atlas-set.py motion <tag> pislog|ragyog <key>`, then `atlas-cut.py`: the base picture's own
   matte, only the visor or the ring kept): `<name>-pislog` for every scene, `<name>-ragyog` where he speaks to the user
   (main pages, talk, celebration, full-screen openers). A still that moved anything else is redone or left out.
3. **App.** `PCFigureImage` (from the spike) draws every figure with the two motions: still under Reduce Motion, in Low
   Power Mode, in review stills and in the widgets; one task per visible figure, nothing at app launch.
   `PCFigure.name` and `PCShowPage.name` return the one picture; `pcFigureSex` no longer picks a picture (the
   profile's sex stays where it computes the base need); the sign-in page shows Atlas instead of the pair; the
   „Férfi vagy nő?” step's two people become two plain choices; the widget extension's downscaled copies are remade;
   `TrainScene` and `PCCheckinScene` keep their keys. Tests: `PCPictureTests`, `TrainSceneTests`, `PSportTextTests`.
4. **Old pictures out.** Delete the `-m` / `-f` / `-p` image sets; check that no name is left without a picture
   (`PCPictureTests` walks every scene key).
5. **Walk-through** in the simulator: every screen of `07-karakterkepek.md` §2, the smallest iPhone, the largest text
   size (the figure steps aside), VoiceOver (figure hidden), the check-in's three thirds, the widgets.
6. **Books and shipping**: the docs above, `docs/features/boop-ios.md`, `MANIFEST.md`, `07-karakterkepek.md`, roadmap
   entry; gates; fresh-context review of the code diff; merge; install; walk the phone.

## Kész, ha…

- [ ] All 102 scenes exist as Atlas in the helper role, each looked at enlarged; the ring on every one; no mouth.
- [ ] He blinks on every scene and the ring lights up on the agreed ones, nothing else moves; still under Reduce
      Motion and Low Power Mode; scrolling the heaviest page (Ma) stays smooth.
- [ ] No screen shows a man or a woman any more; the profile's sex still drives the base need.
- [ ] Every screen that had a figure still has one (parity with `07-karakterkepek.md` §2); the screens that had none
      still have none.
- [ ] Largest text size and smallest iPhone: no truncation, the figure steps aside; VoiceOver does not read the figure.
- [ ] `xcodebuild test` for BoopKit and Boop green; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Spent ≤ 9.00 USD; ledger and MANIFEST updated.
- [ ] `kanon.md` §6, `kepek.md`, `docs/IZLES.md`, decision number, feature doc, roadmap.
- [ ] Merged to main, installed on the phone, walked through. The app's picture folder is smaller than today (95 MB).

## Known risks

- One picture in eight needed a redo in the proof (a body that ended in the air). 25 % redo is in the budget.
- In whole-body pictures he came out lankier, and a large object behind him was cut in half: the description locks
  the proportions and each scene has one prop, in his hand or right beside him.
- The motion stills were right first time on the one scene tried. Where the model moves more than the eyes or the
  ring, the cut keeps only that part; if the part itself is wrong after one redo, that scene stays still.
- The check-in's 32 pictures ask for fine differences in the eyes only; if they read alike, a prop carries the meaning
  (the list already names one for most).
- Another session may add a scene picture meanwhile (`/atepites`): fetch before the merge, redo that scene as Atlas.
