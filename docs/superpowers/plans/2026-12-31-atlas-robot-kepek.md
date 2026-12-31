# Atlas, the small robot — the whole picture set (plan, `mezo-r36n9.611`)

Status: **waits for the owner's look + plan OK** (2026-12-31). Branch `spike/atlas-alak-proba` holds the proof round;
the build happens on a fresh `feat/atlas-robot` cut from main (the proof pictures and the `-pcCast` switch stay behind).

## What changes for the owner

The figure on every screen is no longer a man or a woman who mirrors the user, but **Atlas himself**: the small round
porcelain robot with the woven ring on his chest. He serves, watches, does it with the user, looks at the user, or
reacts to an answer. The scene list he approved: `docs/superpowers/research/atlas-porcelan/08-atlas-robot-jelenetek.md`
(102 scenes: 63 + 32 check-in + 7 full-screen). Proof stills: `docs/superpowers/research/atlas-porcelan/screens/p1/`.

## Amire most adsz engedélyt

- **Picture budget: at most 5.00 USD.** Spent so far on all pictures: 13.11 USD; with this at most 18.11
  (`TOTAL_CAP` and `TOTAL_TARGET` in `fal.mjs` rise to 18.12 / 18.1133, quoting his OK).
- **Removing the 203 man / woman pictures from the app** once Atlas's set is in (they stay in git history).
- **Rewriting the character rule**: `kanon.md` §6, `kepek.md`, `docs/IZLES.md` (porcelain figure rejected; the figure
  is Atlas, one for everyone), decision `#TBD` in `14-decisions.md`.
- **Merge to main and install on his phone.** No server change, no deploy, no production data change.
- From him: the phone unlocked for the install.

## Steps (each one is a commit; the first two merge together, nothing ships half human, half robot)

1. **Runner.** `scripts/atlas.py` gets every scene of the list as one line (action, eyes, framing), drawn from the
   identity picture `pc-fig-atlas-lap` alone; rounds of about 15 pictures (`a1`…`a7`), each with its own cap.
2. **Pictures.** Generate round by round; look at every picture enlarged (eyes on a target, the ring present, four
   fingers, no clothes, nothing floating, no reflection in the visor); redo what fails; cut with `cut.sh` /
   resize the full-screen ones. Catalog names lose the sex: `pc-fig-<scene>`, `pc-ind-<scene>`.
3. **App.** `PCFigure.name` and `PCShowPage.name` return the one picture; `pcFigureSex` no longer picks a picture (the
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

- [ ] All 102 scenes exist as Atlas, each looked at enlarged; the ring on every one.
- [ ] No screen shows a man or a woman any more; the profile's sex still drives the base need.
- [ ] Every screen that had a figure still has one (parity with `07-karakterkepek.md` §2); the screens that had none
      still have none.
- [ ] Largest text size and smallest iPhone: no truncation, the figure steps aside; VoiceOver does not read the figure.
- [ ] `xcodebuild test` for BoopKit and Boop green; `gen-codemap`; `lint-docs` 0 errors.
- [ ] Spent ≤ 5.00 USD; ledger and MANIFEST updated.
- [ ] `kanon.md` §6, `kepek.md`, `docs/IZLES.md`, decision number, feature doc, roadmap.
- [ ] Merged to main, installed on the phone, walked through. The app's picture folder is smaller than today (95 MB).

## Known risks

- One picture in eight needed a redo in the proof (a body that ended in the air). 25 % redo is in the budget.
- The check-in's 32 pictures ask for fine differences in the eyes only; if they read alike, a prop carries the meaning
  (the list already names one for most).
- Another session may add a scene picture meanwhile (`/atepites`): fetch before the merge, redo that scene as Atlas.
