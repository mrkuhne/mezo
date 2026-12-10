# Rutin — the macro split step (étrend-stílus)

Issue `mezo-r36n9.339` · parent spec `2026-12-09-boop-rutin-design.md` · owner request and answers 2026-12-10.

## Intent

The Rutin wizard sets the kcal but not how the kcal splits into protein, carbohydrate and fat. The owner wants
to choose that split as a diet style. Boop recommends the style that fits his gym, his sports and his goal. Each
option has a short description and a gram preview for his own day. The weekly menu then follows the split. When
his recipes do not fit the chosen style, Boop writes the missing ones for him to approve.

## Owner decisions (2026-12-10)

- **A new numbered step** in the wizard; the Rutin becomes 21 steps.
- **The Carbon / MacroFactor direction:** protein is fixed first, from his goal and training. The style decides how
  the rest is shared between carbohydrate and fat. A custom ratio is one bounded control, never three free
  percentages.
- **The recommendation** is computed by rules from sports-nutrition guidance. Boop writes in its own voice why
  the recommendation fits him.
- **Keto is not recommended to someone with intense sport.** If he picks it anyway, a warning shows.
- **The Rutin is the only place to set the split.** The Étel room shows it read-only, with „A Rutinban módosítod”.
- **When few recipes fit, Boop fills the gap** (owner's pick over „the menu makes do with his recipes”).
- **The options are the realistic, common and important ones**, not a fixed list he gave. Keto was an example.
  The option set below is the session's call.

## Goals / non-goals / anti-goals

- **Goals:**
  - pick a style in under 30 seconds, with the recommendation preselected;
  - every number on the screen is his own: his kcal, his weight;
  - the menu and the Étel day targets follow the split from the Rutin's first day;
  - Boop-written recipes fill the meals where fewer than two of his recipes fit.
- **Non-goals:**
  - meal timing of macros, beyond the existing pre-session carb preference;
  - net carbs versus fibre accounting;
  - micronutrients (they already live in „Célok és korlátok”);
  - a weekly menu card outside the wizard that asks Boop for new recipes. That is follow-up work.
- **Anti-goals:**
  - a split that silently breaks the fat floor or the protein floor;
  - keto as the preselected pick for an athlete;
  - a step that needs the network before anything shows.

## The options (session's call)

| Id (server) | Name on screen | What it is | Who it suits (card text) |
|---|---|---|---|
| `balanced` | Kiegyensúlyozott | Protein from his goal; the rest about half carbohydrate, half fat (fat ≈ 30 % kcal) | „A legtöbb embernek; könnyű tartani.” |
| `high_protein` | Magas fehérje | Protein in the upper band (+0.3 g/kg, at most 2.6 g/kg), fat ≈ 25 % | „Fogyás és izomépítés: jobban telít, izmot véd.” |
| `high_carb` | Sportolói | Fat ≈ 20 % (never under the floor), carbohydrate the rest | „Sok sport, hosszú vagy kemény edzések: több üzemanyag.” |
| `low_carb` | Kevesebb szénhidrát | Fat ≈ 40 %, carbohydrate ≈ 25 % | „Ha a sok szénhidrát nem esik jól, vagy ülő a napod.” |
| `keto` | Keto | Carbohydrate at most 50 g a day, fat the rest | „Nagyon kevés szénhidrát. Intenzív sporthoz nem ajánlott.” |
| `custom` | Egyéni | Protein g/kg stepper (1.6–2.6) plus one carbohydrate ↔ fat control (fat 20–45 % of kcal) | „Te állítod be.” |

- The server's existing `low_fat` stays readable. A Rutin opened in modify mode shows it as Egyéni with fat 20 %.
- **Protein base by goal:**
  - fogyás 2.2 g/kg;
  - tartás 1.8 g/kg;
  - izomépítés 2.0 g/kg;
  - formálás 2.2 g/kg.
- **Protein adjustments:** +0.2 with 3 or more gym days a week, and −0.2 when he has sport but no gym. The
  result stays within 1.6–2.6 g/kg, using the engine's existing lean-mass path.
- **Every style respects the fat floor** of 0.6 g/kg.

## The recommendation rule

The rule is pure and lives on the server. Its inputs are the draft's goal, gym days, sport sessions and their
intensity, and the weekly sport minutes. It checks in this order and stops at the first match:

1. intense or endurance sport on 3 or more days a week, or more than 300 sport minutes a week → **Sportolói**;
2. goal fogyás or formálás, with gym days → **Magas fehérje**;
3. goal izomépítés with 4 or more gym days → **Magas fehérje**;
4. anything else → **Kiegyensúlyozott**.

- Keto and Kevesebb szénhidrát are never the recommendation. They exist for his own preference.
- The rule returns reason codes. The „miért” sentence is built from them in Boop's voice, with no LLM cost, so it
  shows at once. Example: „Hetente 4 edzésnapod van és fogysz — a több fehérje megvédi az izmodat.”

## The screen (step „Milyen arányban eszel?”)

- **Place:** directly before „Így oszlik el a heted”, so the day-by-day view already shows the chosen split.
- **Header and hero:**
  - the header is „Étel” / „Milyen arányban eszel?” / „Boop ajánl egyet a sportjaid és a célod alapján.”;
  - the hero is the selected style's plate: a drawn plate split into three tinted segments for protein,
    carbohydrate and fat (the Étel look, #187), with the grams for his average day next to it.
- **The options:** a vertical stack of selectable cards, which wrap at the largest text sizes. Each card shows:
  - the name;
  - „· ajánlott” on the recommended one;
  - the one-line text;
  - a three-segment bar plus „F 160 g · Sz 250 g · Zs 70 g” for his average day.
- **The recommended card** is preselected and has the „miért” line under it.
- **Keto with intense sport:** an amber line on the card, „Az intenzív sportjaidhoz kevés lehet az üzemanyag.”
- **Egyéni** expands in place: a protein stepper in g/kg and a carbohydrate ↔ fat slider. The grams update live.
  Both controls are adjustable with VoiceOver and show their values as text.
- **Speed:** the numbers are computed locally from the step's inputs and show at once. They are refreshed from
  the server preview when it answers. Offline, the local numbers stay.

## Data and server

- **Storage:**
  - `diet_settings` stays the one store. It gains:
    - the presets `high_protein` and `keto`;
    - a nullable `protein_gkg_x10`, which overrides the tier.
  - Liquibase adds the new column; the preset ids fit the existing varchar(16).
- **Goal engine:**
  - protein comes from `protein_gkg_x10` when it is set;
  - fat share per preset;
  - for `keto`: carbohydrate = min(remainder, 50 g) and fat takes the rest;
  - the 0.6 g/kg fat floor applies everywhere.
  - `DayTargetProjector` puts kcal deltas into fat instead of carbohydrate for keto, and does not let the cycle
    modes push carbohydrate over the cap.
- **Draft:**
  - `SeasonDraftJson.Rutin` gains `macroStyle`, `proteinGkgX10` and `fatPctX10` (custom only).
  - The Rutin preview passes these as draft preferences, through the existing `calculate(…, draftPreferences)`
    overload, so the preview's day grams follow the choice.
  - The preview also returns `macroRecommendation`: the style, the reason codes, and the grams per style for the
    average day.
- **Approve:** `approveRutin` writes the diet settings through `SeasonFoodPort`, in the same transaction and before
  the goal is evaluated. A modify that did not touch the step writes nothing („touched” gating, as with meals).
- **Menu:** `MenuPlanner` adds a macro-ratio term to candidate scoring: the distance of a recipe's carbohydrate
  and fat share from the window's target. Keto also hard-filters recipes whose carbohydrate exceeds the window's
  share of the 50 g. It reports a per-meal coverage count of fitting recipes.

## Boop fills the gap

- **Trigger:** in the wizard's Receptek step, any meal type where fewer than two of his allowed recipes fit the
  chosen style shows a card. Example: „A Keto-hoz kevés a recepted: reggeli 0, vacsora 1. Boop írjon hozzá?”
- **One tap** asks for up to 2 recipes per short meal, at most 6 in all. Each request goes through the existing
  recipe workshop AI. The prompt carries:
  - the meal;
  - the window's kcal and grams;
  - the style;
  - his sensitivities and food rules;
  - his pantry items.
- **Review:** the results show as cards with drawn food, macros and the ingredients. He keeps or drops each one.
  Kept recipes are saved as his recipes and added to the Rutin's allowed list. Nothing is saved without his tap.
- **Cost:** a few cents per fill.
- **Failure:** offline or an AI failure shows a quiet line. The wizard still continues.

## States and bar

- **Loading:** local numbers right away.
- **Offline:** local numbers, with the menu fill unavailable.
- **Error:** the server preview fails silently back to the local numbers.
- **Accessibility:** Dynamic Type at AX sizes, VoiceOver labels with the grams, reduced motion for the plate
  animation.
- **Never:** emoji or the word „Mezo” on screen.
- **Smallest width:** cards stack with no truncation.
- **Saved drafts:** a half-done Rutin saved before this change reopens on the same page. The step index migrates,
  because the new step is inserted before „Így oszlik el a heted”.

## Approaches

1. **Extend diet settings plus the engine (chosen).** One store, and the Étel room and every target follow it.
   The cost is engine work for keto and the protein override.
2. **A separate split kept only in the Rutin draft.** Faster, but two truths: the Étel targets would disagree with
   the Rutin.
3. **Client-only maths.** Rejected: the numbers would differ from the server's targets.

## Prior art

- Carbon Diet Coach: style cards; protein first; carbohydrate and fat sliders within style bounds.
  https://intercom.help/carbon-diet-coach/en/articles/14005628-how-carbon-sets-your-macros
- MacroFactor: balanced default, one carbohydrate/fat slider, custom grams.
  https://help.macrofactorapp.com/en/articles/93-balanced-macro-program
- ISSN protein position stand: 1.4–2.0 g/kg, up to 2.3–3.1 g/kg when cutting lean.
  https://pubmed.ncbi.nlm.nih.gov/28642676/
- ACSM/AND/DC 2016: carbohydrate scales with training load, fat at least 20 % of kcal.
  https://pubmed.ncbi.nlm.nih.gov/26917108/
- Apple HIG on sliders and pickers: horizontal sliders with the value shown; selection cards that wrap.

## Codebase terrain

- **Wizard:**
  - `BoopCore/Rutin/RutinFlow.swift` holds the step enum and `numbered`;
  - `ios/Boop/Rutin/RutinSteps.swift` holds the step frame, the hero and body switches, and the copy table;
  - copy from `RTHatas` / `RTHatasHero`;
  - the draft is in `RutinDraft.swift`, which needs a version migration for the step index.
- **Server:**
  - `feature/nutrition` `DietSettingsEntity`, `DietSettingsService`;
  - `feature/goal/engine` `GoalEngineProperties.Diet`, `GoalEvaluationService` (protein, fat, carbohydrate);
  - `DayTargetProjector`;
  - `feature/season` `SeasonGoalAdapter` preview (today it passes no draft preferences), `SeasonApiService.approveRutin`,
    `SeasonFoodPort`/`Adapter`, `MenuPlanner`.
- **AI recipes:** `POST /api/recipe/workshop/turn` returns a full structured draft; it is stateless and persists
  nothing.
- **Second writer to retire:** `ios/Boop/Etel/DietSettings.swift`.
- **Traps:**
  - the step index in saved drafts;
  - the hard-coded „20 steps” in a test, the docs and the handbook;
  - ArchUnit ports between season, nutrition and goal;
  - the iOS contract check.

## Left to the builder

The exact plate drawing, the card spacing, and the amber warning tint, all inside the Étel look. The AI prompt
wording. The fit tolerance for a recipe to count as „fitting”: within 10 percentage points of the window's
carbohydrate share, and within the keto cap.

## Calls made after the builder check (session's)

- **Order of the maths:** protein floor 1.6 g/kg → fat floor 0.6 g/kg → protein above the floor → fat at the style's
  share (never under the floor) → carbohydrate is the remainder, never below 0. When carbohydrate is squeezed (under
  2 g/kg, or keto at low kcal), a quiet „szűk” line explains it. Card grams always show the clamped numbers.
- `low_carb` is fat 40 % with carbohydrate as the remainder; `balanced` is fat 30 %.
- The custom slider's lower end is max(20 %, the fat floor as a share of kcal), computed live.
- Protein g/kg is per kg of body weight on screen; the engine's existing lean-mass path stays inside.
- **"Intense sport"** is the sports step's hard intensity, or the endurance sport type. It is defined once on the
  server and used both for the recommendation and the keto warning.
- **Keto's 50 g cap is per day.** It is never a weekly average, and the cycle modes cannot exceed it.
- **"Average day"** is the weekly mean of the day targets.
- **Without a Rutin:** the Étel room shows the current style read-only, with a link that opens the Rutin wizard.
  Existing presets stay valid; `low_fat` shows as Egyéni.
- **Modify mode** opens on his stored style, not on the recommendation. An untouched step writes nothing.
- **Saved drafts:** the draft version is bumped and the step index migrated (+1 from „Így oszlik el a heted”
  onwards). A missing style means "the recommendation".
- **The Boop recipe fill** runs once per visit to the Receptek step, with at most 6 AI calls. The plan names this
  spend in „Amire most adsz engedélyt”.
- The step counter shows 21.
