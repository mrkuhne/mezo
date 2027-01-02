# Project Instructions for AI Agents

This file provides Claude-specific instructions for this project.

> **Core house rules live in [`AGENTS.md`](AGENTS.md)** — beads, git workflow, session
> completion, non-interactive shell discipline, docs mandate, architecture, build & test,
> backend conventions. Reading it is MANDATORY at session start; everything there
> applies to Claude sessions in full.

<!-- BEGIN BEADS INTEGRATION v:1 profile:minimal hash:ca08a54f -->
## Beads Issue Tracker

This project uses **bd (beads)** for issue tracking. Run `bd prime` to see full workflow context and commands.

### Quick Reference

```bash
bd ready              # Find available work
bd show <id>          # View issue details
bd update <id> --claim  # Claim work
bd close <id>         # Complete work
```

### Rules

- Use `bd` for ALL task tracking — do NOT use TodoWrite, TaskCreate, or markdown TODO lists
- Run `bd prime` for detailed command reference and session close protocol
- Use `bd remember` for persistent knowledge — do NOT use MEMORY.md files

## Git Workflow

**"No-wait, net stays"** (owner decision 2026-09-18) — canonical rules in [`AGENTS.md`](AGENTS.md) §Git Workflow:

- One bd issue + one `feat/<topic>` branch per change. Run the **local gates** for what you changed (backend focused tests and/or iOS `xcodebuild test` — the 128 GB machine can run the full suite with `-Dmezo.test.use-testcontainers=true` when warranted) → `git pull --rebase` main → merge **locally with `--no-ff`** → `git push` main → delete the branch. **No self-PR, no waiting for CI before merge.** From a worktree: `git checkout --detach origin/main && git merge --no-ff <branch> && git push origin HEAD:main`.
- **The safety net:** `ci.yml` still runs on every push to main. Don't wait for it — but **a red main outranks everything**: fix it before any new work. Check `gh run list --branch main --limit 1` at session start.
- **Optional pre-merge cloud check** for risky changes (migrations, API contract, cross-cutting refactors): the old self-PR + `gh workflow run premerge.yml -f pr=<n>` flow remains available.
- Conventional commit subjects carrying the driving bd id: `feat(api): ... (mezo-ej0)`.

### Parallel sessions and merging (owner, 2026-12-25, `mezo-r36n9.531`)

Several sessions land on main on the same day; these keep them from colliding.

- **Fetch right before merging.** If main moved, bring the branch up to date first (rebase it on `origin/main`), then
  rerun the tests the incoming changes touch, and regenerate `docs/CODEMAP.md` if it changed on either side.
- **No decision number until the final rebase.** While working, write `#TBD` wherever the decisions log
  (`14-decisions.md`) number would go, in the log, commits, docs and the bd issue; take the next free number only
  after the last fetch, just before the merge.
- **Confirm where you are before any `git checkout` or `git switch`:** `git rev-parse --show-toplevel` and
  `git branch --show-current`. Never switch the branch of a worktree another session owns.
- **The final report states three things separately:** what is merged to main, what is deployed (server), and what
  is installed on the phone; for each one that is missing, who does it.

## Session Completion

**Work is NOT complete until `git push` succeeds — never leave work stranded locally.** Before ending a session:

1. File bd issues for remaining work; close/update finished ones
2. Run quality gates if code changed (backend: `./mvnw clean test`; iOS: `xcodebuild test` per `ios/README.md`)
3. **Refresh the off-machine tracker backup** — `.beads/issues.jsonl` is the ONLY copy of the
   tracker outside this machine (the Dolt DB is gitignored), and **nothing maintains it
   automatically**: the beads pre-commit hook leaves it byte-identical. It silently drifted 429
   records / 115 open issues behind the DB (mezo-m2au).
   ```bash
   node scripts/check-beads-backup.mjs --fix   # then commit the result
   ```
   It cannot be a CI gate — the runner has no Dolt DB — so it belongs here.
4. Push everything (if push fails, resolve and retry until it succeeds):
   ```bash
   git pull --rebase && bd dolt push && git push
   git status  # MUST show "up to date with origin"
   ```
5. Save the state in the bd issue if work remains; it continues in the same session (munkamenet §Állapotmentés)
<!-- END BEADS INTEGRATION -->

## Token diet (owner decision 2026-11-26, mezo-hsc75 — MANDATORY, every session)

Every API call re-reads the whole conversation, and subagents were 50–60 % of the big sessions. The first answer was
to hand off at 250k tokens or 24 h. Measured 2026-11-28 → 12-01, that hardly saved anything (~206k per call against
~220k; not identical measurements), opened ~77 al-sessions, and the owner lost track. **Owner decision 2026-12-01
(mezo-r36n9.254) replaced it:**

- **One piece of work = one session, from start to finish** (the `munkamenet` skill: *kezdés*, *lezárás*,
  *takarítás*). Plan steps are commits and issues, not sessions. Length and age are never a reason to hand off or to
  start a session: no `+` sessions, no session per step, no fő/al split. A new session only for a separate piece of
  work, or for a parallel part the owner asks for.
- **Compaction happens in place**, at about 267k tokens (`autoCompactWindow` 300k minus a 33k buffer, in the owner's
  `~/.claude/settings.json`, outside the repo). The `session-length-guard` hook (`scripts/hooks/`, from ~220k) only
  reminds you to save the state: commit, append an ÁLLAPOT of at most 10 lines to the bd issue, **keep working in the
  same session**. After a compaction, read the last ÁLLAPOT first. Generic copy for every other project (owner's
  machine, outside the repo): `~/.claude/skills/dev-flow` + `~/.claude/hooks/session-length-guard.mjs` (the same
  script; re-copy it when the repo script changes; it is skipped where a project has its own).
- **At most two pieces of work in progress** (munkamenet rule 5). Finish what blocks others first.
- **One full verification round**, then only the part a fix touched. Nothing invisible to the naked eye is measured,
  small visible differences are decided by the session and listed at the end, and functional bugs are still fixed
  (munkamenet §Verification).
- **Záró blokk** only when the work is done or the session waits for the owner.
- **Subagents on the cheap model by default.** Pass `model: "sonnet"` for implementers, spec checks, lookups
  and recon (`researcher`/`investigator` are pinned to sonnet). Use the most capable model only for the
  fresh-context review (before the look OK where there is one, otherwise before the merge) and genuinely
  design-heavy work. Prefer doing a handful of reads yourself over a subagent.
- **Read narrowly.** `sed -n`/`grep` the lines you need; don't cat large files or logs; pipe long build/test output
  through `tail`/`grep`. Persistent bd memories are no longer injected at start — search them with
  `bd memories <keyword>` before working on an area.

## Communication with the user (MANDATORY, every session)

The repo owner is a **non-engineer product owner**. He decides *what* the product should do,
not *how* the code does it. Technically-phrased questions repeatedly forced him to ask
"explain it like I'm a child" — so this is the default, not a fallback.

**Whenever you ask him to decide something, or explain a trade-off, a blocker, a plan or a
result:**

- **Write in Hungarian.** He writes in Hungarian; answer and ask in Hungarian.
- **Business language, zero jargon.** No identifiers, file paths, config keys, class names,
  API names, or version strings in the question itself. Say "hangfelismerés" instead of
  `SpeechRecognitionAdapter`, "olcsó modell" instead of `chat-model`. If a technical term is
  genuinely unavoidable, translate it in the same sentence.
- **Structure every decision the same way:**
  1. **A helyzet** — one or two sentences of plain context.
  2. **A gond** — what is actually wrong, in consequence terms ("ez nem fog működni, mert…").
  3. **A lehetőségek** — a small table: option name in everyday words · *Amit csinálunk* ·
     *Mi az ára* (cost/risk in user-visible terms: money, speed, effort, what breaks).
  4. **Az ajánlásom** — say which one you would pick and why, in one sentence. Always
     recommend; never leave him to weigh raw options alone.
- **Two or three options maximum.** Cost must be expressed as impact he can feel (a feature
  stops working, it takes longer, it costs more), not as "4 call sites must change".
- **Short.** A decision fits on one screen. Detail belongs in the plan/spec, not in the question.
- Keep full technical precision in **code, commits, PRs, bd issues and docs** — this rule
  governs what you say *to him*, not what you write for the machine.

## The owner's Notion "Boop" space is frozen (owner decision 2026-12-18, `mezo-r36n9.504`)

> „Fagyasszuk be”. The Hungarian mirror of bd and `docs/boop-handbook/` (ticket board, handbook, decisions, releases,
> server features) cost about six syncs a day and a third of all commits, and the owner did not read it. It stays as
> it was on 2026-12-18, with a notice at the top; nothing is deleted.

- **No Notion duty in any session.** Do not sync, do not edit `docs/boop-handbook/` (handbook pages, `_jegyek.json`,
  `_kiadasok.json`, `_dontesek.json`, `_funkciok.json`) to keep Notion true, do not add `allapot:<slug>` labels for
  the board. `scripts/boop-notion-sync.mjs` refuses to write while `_notion-state.json` has `frozen`; its `check`
  exits 0. The `boop-notion` skill and the `boop-notion-sync` agent were removed (git history has them).
- **Where things go instead:** work items in bd (Atlas ones under epic `mezo-r36n9`); owner decisions in
  `docs/superpowers/research/boop-standalone/14-decisions.md`; what shipped in `docs/milestones/roadmap.md`; how a
  feature works in `docs/features/`.
- **When he asks where things stand** or how something works, answer in chat, in Hungarian business language, from
  bd and the docs (`munkamenet` *takarítás* gives the overview).
- **Still running:** the morning *Napi állapot* report (scheduled task `boop-napi-allapot`, `scripts/napi-jelentes/`)
  files its PDF into the Notion database of the same name. No personal health values in Notion, ever.
- To bring the mirror back, the owner decides; then remove `frozen` from `_notion-state.json` and restore the skill
  and the agent from git (they were removed in the commit that added this section).

## What we build: the server and the iPhone app only (owner decision 2026-11-19, #52)

> **The web app is retired** (decision #52, 2026-11-19; frozen since #48, 2026-11-17). Only the
> iPhone app (**Atlas**, `ios/`) and the server (`backend/`) are built. The old web code is
> recoverable from git history.

The retired web canon (Folyadék bible, `docs/design_2.0/prototypes/**`, the living-prototype
Artifacts and `_link-status.mjs`) is history — read it only to recover what a web screen did.

### Atlas — the native iOS app (epic `mezo-r36n9`, driver skill `/atlas`)

**Atlas** is the app's name (owner, 2026-12-17; before that Boop). Code folders, bundle ids, API names, the Notion space
and older documents keep the old name; new visible texts say Atlas, never "Mezo". **What it looks like and what he likes is
in [`docs/IZLES.md`](docs/IZLES.md): read it before any visible change**, and add a line when he rejects something for
good. **The only look is Atlas · Porcelán** (owner, 2026-12-18; the old look was removed on 2026-12-27, #328): its rules are
in `.claude/skills/atepites/kanon.md`. An area still hidden is rebuilt with the `/atepites` skill before it comes back;
there the first cut on the branch is the spike, and one OK covers look and plan. Visual iteration happens **in Xcode + the iOS Simulator** (a throwaway spike, the owner's OK before it is built),
never in HTML artifacts. Product spec `docs/superpowers/specs/2026-11-11-boop-standalone-design.md`; data/backend
background `docs/superpowers/specs/2026-11-09-boop-ios-v1-design.md`; the slice map, parallel-session rules and
environment facts live in the `atlas` skill.

### The first version of a screen (owner, 2026-12-25, `mezo-r36n9.531`)

First versions kept coming back for the same reasons (Szakértők, Rutin, Heti tanulás, Testadatok, the workout player).
Apply these **before** the owner sees anything; the quotes and the full list are in `docs/IZLES.md`.

- **One hero element**, and only what he needs in order to act. Everything else goes behind an info button or onto a
  detail page: still reachable (parity), not in front.
- **No filler text, no duplicated data, no unexplained abbreviation or label, no near-duplicate options.**
- **One unit or progress format per card**, and sections that are visibly distinct from each other.
- **Before showing it, remove whatever does not support a decision or an action.**

### Check the screens yourself before showing them or starting the review (owner, 2026-12-25, `mezo-r36n9.531`)

Small-screen truncation, broken layouts at the largest text size and a swipe-back bug were found late, some after the
look was already approved. So before asking for the look OK, and before the independent review, walk every changed
screen in the simulator:

- on the **iPhone 17 Pro Max**, at the default and at the **largest text size** (the only iPhone we build for and check;
  owner, 2027-01-02: „a kicsi sem kell most, vegyük ki. optimalizáljunk iphone 17 pro maxra”): truncation, mid-word breaks, broken charts,
  background bands;
- **VoiceOver labels** on every touched control;
- **swipe-back** from every pushed page, and the **empty state**.

This is part of building the first version, not a second verification round (munkamenet §Verification still holds):
look with the naked eye, fix what is broken, no measuring.

**Leave your simulator ready for him** (owner, 2027-01-02: „a végén mindig visszateszi simulatorba nekem azt”; „a
szimulator neve mindig vegye fel a munkamenet nevét”). Always before showing him anything or ending a turn: attach the
simulator panel to your own borrowed iPhone 17 Pro Max, which carries this session's title, at the default text size, with
the app open on the screen he should look at, and name that simulator in the message. Borrowing: `atlas` skill §Your own
simulator.

## Owner gates for a change he will see

How many OKs depends on the size (owner, 2026-12-17, `mezo-0jznu`; the same table as in `/flow`):

| Size | Owner OKs |
|---|---|
| Question, review | 0 |
| Small change or bug | 0: the request is the go, through to shipping |
| One screen or feature | 1: the look (simulator spike, if visible) together with the short plan; a **new** screen first gets a short yes to its content list (step 1a) |
| Several screens, days of work, new data or money | 2: what we build (spec) · the look together with the plan |

1. **What we build:** `superpowers:brainstorming` with `brainstorm-recon` for large work; questions one at a time, only
   about real gaps, in Hungarian business language (§Communication). Specs land in `docs/superpowers/specs/`.
   **1a. The content list, for a new screen or feature** (owner, 2026-12-25, `mezo-r36n9.533`): before any spike, list
   every piece of information and every action the screen will hold and mark each *kiemelt* (the one lead) · *elöl* ·
   *ajtó mögött* (an info button or its own page) · *elhagynám*, with one plain sentence each; name duplicates and
   unclear labels. He answers once, then the spike is built from the agreed list. For large work the list is part of
   the spec, so it adds no stop. The Porcelán rebuild keeps its own sorting, shown with the first cut (`/atepites`).
2. **The look:** a simulator spike, checked against `docs/IZLES.md` first, the only place for visual iteration.
   **A separate agent reviews it before he sees it** (owner, 2026-12-25, `mezo-r36n9.533`): logic, navigation and
   swipe-back, empty / loading / error states, accessibility, the largest text size. Fix every
   Critical and Important finding first; the stills come with a short note of what the review changed. His OK then
   covers a reviewed version (`munkamenet` §Review before the look).
3. **The plan:** `superpowers:writing-plans`, in `docs/superpowers/plans/`, with the *Kész, ha…* checklist below; for a
   medium change a short plan in the brief is enough.

**The last OK (the request itself for small work) is the go for everything in it — run to the end without questions** (owner rule 2026-12-01,
mezo-kmhhp; the owner works during the day and cannot watch): build → gates → review of what the look review did not
see → merge → push → deploy
(backend) → install on the phone → live check → Hungarian report + notification. No "mehet?", click, card
or button between steps. Ask every question before the plan OK; the plan lists „Amire most adsz engedélyt” (merge,
deploy, install, each exact production data change, files another issue owns). Decide small and medium deviations
yourself and list them in the final report. Stop only for a **very large** deviation (the owner would get
something other than what was agreed) or an always-ask item, after finishing everything that does not depend on it.
Definitions, the always-ask list and waiting rules: `munkamenet` §After the plan OK. An invisible server change
skips the spike.

### *Kész, ha…* — the done-checklist (agentic loop)

Before writing code, write the checklist into the bd issue (`bd update <id> --acceptance "..."`) and
the plan; every item is checkable with evidence. It always covers:

- **UX/UI + performance bar** (playbook §9): Dynamic Type at the largest sizes and VoiceOver labels on every
  touched control; smooth scroll/animation on the heaviest touched screen (Instruments when it is list- or
  chart-heavy); cached content shows instantly, fresh data loads behind it; no heavy work at app launch.
- **What the owner sees:** each screen of the approved spike, empty / loading / error / offline
  states, the largest text size, reduced motion; never emoji, never "Mezo" in a visible string.
- **Parity:** every control, input and route of each touched screen still works, and every data field is still
  **reachable**: in front or one tap away, not necessarily on the first screen (owner, 2026-12-21, #292). A shown
  data field or text may be dropped only when the owner agreed to it at the look OK. No behaviour change outside the
  spec. For a rebuild run: `.claude/skills/atepites/elso-valtozat.md`.
- **Gates:** backend focused ITs + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`) if
  the backend changed; `xcodebuild test` for BoopKit and Boop if iOS changed;
  `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- **Docs:** `docs/features/boop-ios.md` and the touched backend feature doc; the feature-index row;
  a dated milestone entry when a slice ships.
- **Shipped:** merged to main, `deploy` green for that commit and the version live (backend), the
  production DB showing the expected rows when data is involved, the app installed on the phone
  and walked through.

Then loop: build → check every item → fix → re-check. Tick only with evidence
(`superpowers:verification-before-completion`); never report done with an unticked item.

## Production database access (standing permission)

You can query the live database yourself at any time — no need for the owner to remind you or
to fetch data for you. Use it to understand real data before designing, to check a bug against
reality, and to verify a deploy. Details: [`docs/infrastructure/deployment-k3s-argocd.md`](docs/infrastructure/deployment-k3s-argocd.md)
§Current deployment and [`docs/infrastructure/runbook.md`](docs/infrastructure/runbook.md) §Inspect the database.

```bash
export KUBECONFIG=~/.kube/mezo-k3s.yaml   # context `mezo`, over Tailscale
kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -c "SELECT ..."
```

- No `-it` (non-interactive shell). pgAdmin is at `https://pgadmin.tail8ce56d.ts.net`; the app
  itself at `https://46.225.112.172.sslip.io/`.
- **Reads are free; writes are not.** `SELECT` needs no permission. Any `INSERT`/`UPDATE`/
  `DELETE`/DDL against production needs the owner's explicit OK for that specific change; an approved plan that
  names the exact change is that OK (explain it per §Communication); schema changes go through Liquibase, never by hand.
- It is the owner's real personal data: pull only what the task needs, and never copy it into
  commits, docs, prototypes or artifacts — prototypes use real-*looking* content.

## Claude-specific notes

- Superpowers process skills drive the workflow inside the **`munkamenet` frame**: kezdés →
  brainstorming (+ `brainstorm-recon`, no Visual Companion for Atlas) → spec → spike
  (when visible) → writing-plans, with the OKs of §Owner gates → inline `executing-plans` (subagent-driven only opt-in for
  large independent plans: sonnet dispatches, no per-task reviewers, one final most-capable
  review) → verification-before-completion → lezárás. **If `finishing-a-development-branch`
  triggers, follow munkamenet lezárás instead** — no PR, no discard menu, local `--no-ff` merge.
  The `knowledge-base` skill is the operating manual for `docs/features/` + `docs/research/`.
- In this repo, brainstorming's step 1 ("Explore project context") means invoking the
  `brainstorm-recon` skill: it dispatches the `researcher` and `investigator` sub-agents
  in parallel and feeds the mandatory *Prior art* / *Codebase terrain* spec sections.
- The Hermes local-LLM flow mirrors this workflow via `agents/hermes/skills/`
  (see `AGENTS.md` §Hermes Agent Specifics and
  [`docs/infrastructure/local-llm-hermes-lmstudio.md`](docs/infrastructure/local-llm-hermes-lmstudio.md)).
  Slices escalated from Hermes arrive as bd comments on the driving issue.
