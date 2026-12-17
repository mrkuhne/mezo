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
4. **Sync the owner's Notion "Boop" space** if this session finishes a work series that changed the product (see
   §The owner's Notion "Boop" space): `node scripts/boop-notion-sync.mjs check` must exit 0. Not after each step.
5. Push everything (if push fails, resolve and retry until it succeeds):
   ```bash
   git pull --rebase && bd dolt push && git push
   git status  # MUST show "up to date with origin"
   ```
6. Save the state in the bd issue if work remains; it continues in the same session (munkamenet §Állapotmentés)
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
- **Subagents on the cheap model by default.** Pass `model: "sonnet"` for implementers, spec checks, lookups,
  Notion sync and recon (`researcher`/`investigator` are pinned to sonnet). Use the most capable model only for the
  final fresh-context review and genuinely design-heavy work. Prefer doing a handful of reads yourself over a subagent.
- **Notion: once per series, one at a time.** Edit the sources as you go; the session that finishes the work pushes
  once through the `boop-notion-sync` worker, under the script's lock — never Notion MCP calls in the main session
  (`boop-notion` skill §2).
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

## The owner's Notion "Boop" space — his single source of truth (MANDATORY, every session)

> Owner decision 2026-11-12 (`mezo-r36n9.29`): **the Notion "Boop" space is the owner's single source of truth**
> for the product — what is being built, what is done, what is planned, how and why every feature works, every
> decision, every release. He reads only that. It applies to **every session**, not only `/atlas` ones.

The space (root page id in `docs/boop-handbook/_notion-state.json`) has five parts, all in Hungarian business
language: **Jegyek** (Jira-like board of every work item), **Kézikönyv** (every section / feature / small feature:
what it does, how, why, settings, data tables, what comes next, what is left out), **Döntések**, **Kiadások**, and
**Szerverfunkciók** (the rebuild tracker: every backend feature per domain with its iPhone-app status, source
`docs/boop-handbook/_funkciok.json` — when a slice brings a server feature into the app, flip its `app` there).

**How it stays true.** Notion is written by the machine from the repo, one way: tickets from **bd** (+ Hungarian
overlay `docs/boop-handbook/_jegyek.json`, state via `allapot:<slug>` labels), everything else from
`docs/boop-handbook/` (handbook pages, `_dontesek.json`, `_kiadasok.json`), pushed with
`scripts/boop-notion-sync.mjs` through the Notion tools. Procedure: the **`boop-notion` skill**. Never hand-edit
Notion rows — edit the source, then sync (a manual edit is overwritten by the next sync).

**The rule — any session that changes the product** (iPhone/Watch app, the backend or AI it uses, its data, its
plan, its look) keeps the space true **in the same session**:
1. **Start:** no sync. Notion may lag while a work series runs; whoever finishes next pushes everything pending
   (`takarítás` catches leftovers).
2. **Every work item is a bd issue under epic `mezo-r36n9`** with a row in `_jegyek.json` (Hungarian title,
   *mit kapsz*, your session name) — so it is on the board. Claim → *Épül*; review / waiting for deploy / waiting
   on the owner → `bd label add <id> allapot:ellenorzes|elesitesre-var|var-rad`.
3. **Owner decision** → a row in `_dontesek.json` (and, for the app, `docs/superpowers/research/boop-standalone/14-decisions.md`).
4. **A feature added, changed or cut** → its page under `docs/boop-handbook/NN-terulet/` (format in that folder's
   README) — the handbook must describe the product as it is on `main`.
5. **Merge to main the owner can feel** → a row in `_kiadasok.json` (key = merge commit short sha).
   A server feature reaching the app (or a new backend feature) → update its row in `_funkciok.json`.
6. **At the end of the series, before you report:** sync once through the `boop-notion-sync` worker (`check` exits 0),
   commit and push `_notion-state.json`, `unlock` (`boop-notion` §2). Do not sync after each step.
   No Notion tools in the session → say so in the report and file a `notion-sync` bd issue under the epic; never
   skip silently.

Privacy: no personal health values in Notion, ever (examples are invented and marked „például”).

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
good. Visual iteration happens **in Xcode + the iOS Simulator** (a throwaway spike, the owner's OK before it is built),
never in HTML artifacts. Product spec `docs/superpowers/specs/2026-11-11-boop-standalone-design.md`; data/backend
background `docs/superpowers/specs/2026-11-09-boop-ios-v1-design.md`; the slice map, parallel-session rules and
environment facts live in the `atlas` skill.

## Owner gates for a change he will see

How many OKs depends on the size (owner, 2026-12-17, `mezo-0jznu`; the same table as in `/flow`):

| Size | Owner OKs |
|---|---|
| Question, review | 0 |
| Small change or bug | 0: the request is the go, through to shipping |
| One screen or feature | 1: the look (simulator spike, if visible) together with the short plan |
| Several screens, days of work, new data or money | 2: what we build (spec) · the look together with the plan |

1. **What we build:** `superpowers:brainstorming` with `brainstorm-recon` for large work; questions one at a time, only
   about real gaps, in Hungarian business language (§Communication). Specs land in `docs/superpowers/specs/`.
2. **The look:** a simulator spike, checked against `docs/IZLES.md` first, the only place for visual iteration.
3. **The plan:** `superpowers:writing-plans`, in `docs/superpowers/plans/`, with the *Kész, ha…* checklist below; for a
   medium change a short plan in the brief is enough.

**The last OK (the request itself for small work) is the go for everything in it — run to the end without questions** (owner rule 2026-12-01,
mezo-kmhhp; the owner works during the day and cannot watch): build → gates → review → merge → push → deploy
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
  states, smallest iPhone width, reduced motion; never emoji, never "Mezo" in a visible string.
- **Parity:** every control and data field of each touched screen still present; no behaviour
  change outside the spec.
- **Gates:** backend focused ITs + `ArchitectureTest` (`-Dmezo.test.use-testcontainers=true`) if
  the backend changed; `xcodebuild test` for BoopKit and Boop if iOS changed;
  `node scripts/gen-codemap.mjs`; `node scripts/lint-docs.mjs` 0 errors / 0 stale.
- **Docs:** `docs/features/boop-ios.md` and the touched backend feature doc; the feature-index row;
  a dated milestone entry when a slice ships; the Boop handbook page (§Notion).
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
