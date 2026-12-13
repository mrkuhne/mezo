# Atlas Intelligence — what the Fényasztal design must leave room for

> Source: `docs/atlas-intelligence/ATLAS-INTELLIGENCE-FRONTEND-CONTRACTS.md` on `origin/feat/atlas-intelligence`
> (mezo-r36n9.420, unmerged, "no iOS code, no assets and no design have been written"). Read 2026-12-13 by a
> read-only subagent; this is its condensed report. **Nothing here is implemented in this experiment and no contract
> is touched** — these are design slots only.

## Surfaces the contracts define, and where they land in Fényasztal

| Surface (contract) | Belongs | What it needs from the look | Slot in Fényasztal |
|---|---|---|---|
| Adaptive Dashboard (`AtlasDashboardDecision`): `modules{id,visible,core}`, `sectionOrder`, `highlightedModules`, one `primaryCta`, `rationale[]` | **Ma** | Module ids = today's Ma sections (problem, message, learning, day, habits, routine, experts, timeline); default order until a decision arrives; core modules never hidden; never reorder because of a highlight; one CTA that *offers*, never performs; „Miért látom ezt?" disclosure with the opt-out beside it | Ma's wall is already ordered by data (`maSections`) → the order can come from the decision; a highlighted module = `FAPanelStyle.active`; the CTA = one `.faPrimary` button in the Atlas üzenete panel; the rationale = a disclosure row under it |
| Living Interface (`AtlasLivingState`): `visualMood`, `motionIntensity`, `attentionLevel`, `primaryContext`, `progress.share`, `nextEvent` | global look + **Ma** | Drives mood and motion tokens, one contextual affordance, a quiet day-completion indicator; unknown = neutral calm, never "bad news"; never a raw state word | The stage: hologram motion speed (`FAStage`), the ring portal as the day-completion ring, the glow strength; all fall back to today's calm idle |
| Typed chat answers (`MessageResponse.atlas`, 19 block types), agent plan cards, action previews | **chat** (the dock's „Kérdezd Atlastól") | Blocks as panels with `fallbackText`; uncertainty chip when not `low`; sources behind a disclosure | `FAPanel` + `FAChip` + `FACheckRow` are the block frames; the chat itself is not rebuilt in this experiment |
| „Show me" sheet (`POST /api/atlas/views`) | Ma (inferred) | Skeletons, metric picker with greyed metrics | A door tile on Ma or the rail |
| Discoveries, Personal Experiments, Digital Twin | not placed by the contract | Lists with verdict actions, disclaimer, `allowedActions` only | Door tiles (Ma / Test) leading to pushed pages; statistical cards = `FAPanel` with the exploratory chip |
| Review storyboard (`AtlasReview`) | Napló (inferred) | Scenes in order, never an error screen for an empty period | Sits where „A heted" is today (door + row) |
| Movement analysis (flag OFF), Import proposal (flag OFF) | Edzés / Étel (inferred) | Entry hidden when the switch is off | A door tile that exists only when the flag is on |
| Interaction contexts (tap a chart point / insight → discuss, analyze, compare …) | any panel | A small labelled choice of intents; pressed state on the tapped element | Long-press / secondary action on a panel head (the `arrow` place) |
| Atlas events (quiet cues: `discovery_new`, `review_ready` …) | dock / doors | A badge or a highlight; optional | `FATile(lit:)`, a dot on a dock tab or on the Atlas mark |

## Rules a look must obey (quoted from the contracts)

- Never recompute or reword numbers client-side; show `formatted`. A gap stays a gap; a dash is not zero.
- Unknown field / string / block type / module id → ignore or show the element's own `fallbackText`; never fail.
- Show the uncertainty note as given when the level is not `low`; never invent confidence.
- Evidence is "association, not a cause"; no causal, medical or treatment wording; `survivesCorrection: false` =
  exploratory, never a finding.
- Never offer to bypass `safety.allowed: false`; nothing is written before a separate confirm; plan cards are not
  confirmable offline; say which steps are reversible before the tap.
- Every slot degrades to plain text / the default order when the feature is off, unknown or offline.
- Flags (`mezo.feature.<name>.enabled`): atlas-core, -view, -living, -dashboard, -interaction, -twin, -discovery,
  -experiment, -agent-plan, -safety-guard, -review **on**; atlas-import, -movement, -narration **off**. How the
  client reads them is not specified.
- Voice input and proactive push messages: **not specified** by the contracts (so the dock's microphone stays what
  it is today: a way into the chat).

## One naming conflict to settle (owner)

The contracts say (§6) "the companion is Boop"; this experiment's brief says ATLAS (formerly Boop). The rebuilt
surfaces say **Atlas**; server-written texts still say whatever the server sends.
