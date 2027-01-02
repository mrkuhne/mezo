---
name: munkamenet
description: Session lifecycle for this repo — one piece of work runs from start to finish in ONE session, however long it gets (the app compacts it in place); a new session only for a separate piece of work or a parallel part the owner asks for. Modes - kezdés (start), lezárás (finish), takarítás (cleanup + "hol tartok" overview). Use when the owner starts a new piece of work ("csináljuk X-et", "kezdjük", "új feladat"), when a task is done ("zárjuk le", "kész", "add át"), or when he asks what runs / where things stand / to clean up ("takarítás", "mi fut még", "hol tartok", "rendet").
---

# Munkamenet — one piece of work, one session (mezo-r36n9.254)

Talk to the owner in Hungarian business language (CLAUDE.md §Communication).

**Why (measured 2026-11-28 → 12-01):** the old rule (hand off at 250k tokens or 24 h, one session per step) fired in
73 of 85 sessions, typically at the 26th call. It produced ~77 al-sessions, 30 of them in the meal page series
("4/4++++++"), and the owner could not tell where anything stood. It hardly saved tokens (~206k per call against
~220k before; the two measurements are not identical): a fresh session starts at ~90k and the five sampled ones were
at ~150k within 6–8 calls. In-place compaction took 16 sessions from 200–370k to 94–117k, with no new session.

## The rules

1. **One piece of work = one session**, from the first question to the final report: scope, spec, spike, plan, every
   build step, verification, merge. Plan steps are commits and bd issues, **not sessions**.
2. **Length and age never end a session.** The app compacts in place: `autoCompactWindow` is 300k in the owner's
   `~/.claude/settings.json`, minus a 33k buffer, so at about 267k. A process that was already running when the
   setting changed may still use the old limit; keep working there too. Never hand off, start a successor, or ask the owner to open a new session because this
   one is long or old. No `+` continuation sessions. If the weekly limit stops the work, it continues **here**.
3. **Before compaction, save the state** (§Állapotmentés). The `session-length-guard` hook reminds you; save, then
   **keep working**. After a compaction, read the last ÁLLAPOT and `git status` / `git log -3`, then go on.
4. **A new session only when** (a) the owner starts a separate piece of work, or (b) the owner asks for a part to
   run in parallel. A parallel part must touch different files. Never on your own initiative for the next step,
   checks, a review, research or a plan: do those here or in a subagent.
   A separate problem you find becomes a bd issue, not a session.
5. **At most two pieces of work in progress** across the project, where every parallel session counts as one. Waiting
   for the owner still counts. Before starting a third, list the open ones in one short table and recommend which to
   finish first; start it only if one is closed or the owner explicitly asks for it anyway.
6. **Finish before you start.** Work that blocks others goes first. Merge each step that stands on its own.

## After the plan OK — run to the end without questions (owner rule 2026-12-01, mezo-kmhhp)

The owner starts the build, then works all day and cannot watch it. **The plan OK is the go for everything in the
plan**: every step, commit, merge to main, push, deploy, phone install, live check and closing the issue.
Never ask "mehet?", "folytassam?", which step comes next, or for a click, card or button between steps; never end a
turn while a planned step can still be done. If one step is blocked, do every other step first.

**Ask everything up front.** Before asking for the plan OK, settle every open question and put one section in the
plan and its summary, **„Amire most adsz engedélyt”**: merge, deploy, phone install, each production data change
(exactly what, with its rollback), files another open issue owns, anything that costs money, and what the owner has to
do (for example, unlock the phone). A question you could have seen at planning time is a planning mistake. Small
changes with no plan work the same way: the owner's request, or its one combined OK, is the go for what it asks.

**Something differs from the plan on the way:**

| Deviation | What to do |
|---|---|
| **Small or medium:** other files or technical solution, an extra bug to fix, a different step order, more work than expected, a small visible difference | Decide yourself (closest to the approved spec, spike and plan), note it under **„Eltérések a tervtől”** in the issue, keep going, and list it in the final report |
| **Very large:** the result would be something other than what was agreed: a main function is dropped or works differently, an approved screen looks or behaves basically differently, or the agreed approach is impossible and every alternative changes what the owner gets | Stop that part, finish everything that does not depend on it, then ask **once**, with a recommendation |

**Outside the plan OK, always ask first:** a production data change that the plan did not name exactly; deleting or
overwriting the owner's data or someone else's unfinished work; new spending; sending or publishing anything in the
owner's name; weaker security or privacy. Existing project prohibitions stay in force. A safety check or permission
prompt that refuses a call is not a question to work around: do the rest, then report it. Never change permission
settings to avoid prompts.

**Waiting is not a question.** Red main → fix it. A merge conflict → resolve it, keep both sides, rerun the gates.
Another work holds a file, the phone or the merge window → agree with its session directly; meanwhile do the steps
that do not need it, and continue when it is free (a background watcher, not the owner). A locked phone → finish
everything else and name the install as the one remaining thing in the report. A failing test or tool →
`superpowers:systematic-debugging`; ask only if it turns into a very large deviation.

**Tell the owner when it is done:** the final report with the záró blokk, plus `PushNotification` if it is available.
Also notify them when the work stops for a very large deviation or an always-ask item. No other progress messages that
need an answer. No buttons or questions until the work is done or really stopped.

## Állapotmentés — the saved state

Save at the hook's reminder, after each finished plan step, and before you stop to wait for the owner: commit the
work on its branch, then append **at most 10 lines** to the bd issue (`bd update <id> --append-notes "..."`):

```
ÁLLAPOT <date time> — branch <branch>, last commit <sha>, step <n>/<total>
Done: … · Next: <the exact first action> · Waiting on the owner: … / nothing
Decisions since the last one: … · Traps: … · Commands: …
```

Only the newest ÁLLAPOT is the current state. Logs, measurements and evidence go in a file, with one line of
reference: the meal page issue grew to 405 KB of notes. Never read a long issue whole; find the last
ÁLLAPOT and the owner decisions (`bd show <id> | grep -n ...`, then `sed -n`).

## Verification — one round, then only what changed

- **One full round** against the *Kész, ha…* list on the finished build. After a fix, re-check **only the affected
  part** plus its automated tests. Run the repo's required gates once more on the final code before the merge.
- **Compare looks with the naked eye**, at normal size, side by side. No pixel measurements, no frame-by-frame
  comparison and no hunting for differences nobody can see.
- **Small visible differences** from the approved spike: match the spike if it is cheap, otherwise keep the better
  one. Do not ask; list them under „Eltérések a tervtől” with pictures in the final report.
- **Functional bugs caused by the change are still fixed.** A bug that main already has becomes its own bd issue and
  does not hold up this work, unless it breaks what is being shipped or risks data.
- Do not repeat a passing check just for certainty. Repeat only if the result was invalid or the code under it
  changed. Report honestly what was not checked; that alone is not a reason for another round.

## Review before the look (owner decision 2026-12-25, mezo-r36n9.533)

Independent reviews kept finding real bugs after the owner had already approved a screen (once 2 critical and 7
important ones, once a broken swipe-back), so the approved screen changed before the merge. The review therefore
moves **in front of his OK**; he gets no extra stop from it.

- **Before the first cut of a visible change is shown**, and after your own walk-through of the screens (CLAUDE.md
  §Check the screens yourself), a separate agent with a fresh context reviews it: logic bugs,
  navigation and swipe-back, empty / loading / error / offline states, accessibility (VoiceOver labels, Dynamic
  Type), the largest text size, and the *Kész, ha…* items it can already judge. Give it the
  diff and the checklist, not your conclusion.
- **Fix every Critical and Important finding, then show him** the stills with two or three lines on what the review
  changed. Minors become bd issues or a line in the plan.
- **Which model:** where the first cut is the real code (a rebuild run, a spike that is kept), this is the main
  review: the most capable model. Where the spike is thrown away, a `model: "sonnet"` agent checks what he will
  judge (screens, states, navigation), and the real build still gets the most capable review before the merge.
- **After his OK, review only what the first review did not see:** his corrections and the code written since. If
  that is a few lines, read the diff yourself; a second full review of unchanged code is waste.
- **Unchanged:** a small change or bug (no look round) and an invisible server change are reviewed once, before the
  merge.

## Names

Title: `<Terület> — <munka>` (Hungarian, no ids, no "Mezo", ≤ 50 characters), set once with `set_session_title`
(`"self"`). A parallel part the owner asked for: `<Terület> · <rész>`. No `n/össz` and no `+` in titles; progress is
on the task list and in the issue. No sidebar group unless the owner asks for one.

## Záró blokk

When the session stops for the owner (a design gate, a very large deviation, an always-ask item), or the work is finished, end the **last message** with this
(Hungarian, filled in). Not after each step or progress message:

```
**Hol tartunk** — <munka>: <mi van kész, mi nincs, 1–3 pont>
**Mi a következő** — <egy mondat: mit kell eldöntened, vagy „semmi, kész”>
**Hol folytasd** — itt, ebben a sessionben  (kész munkánál: „nincs teendő”)
```

No "prompt a folytatáshoz": the owner answers in the same session. Give one only if this session cannot be used any
more (it is broken, or the owner asks to move the work).

## Kezdés — start

Started with `/flow`: the brief is already the scope, the *Kész, ha…* list and the size; skip what it covers.

1. **Is it already running?** Check `list_sessions` and `bd list --status=in_progress`. If a session has this work,
   link it and continue there; do not open a second one. Apply rule 5.
2. **Which session?** The current one, if it is free. If it already has other unfinished work, propose one
   separate session to the owner.
3. **One bd issue:** find it (`bd search`) or create it, then claim it. Atlas work goes under epic `mezo-r36n9`. Larger work may have one child issue per step.
4. **Memories, narrowly:** `bd memories <keyword>` for the 1–3 areas you will touch.
5. **Kész, ha…:** write the done-checklist into the issue (`bd update <id> --acceptance "..."`), per CLAUDE.md.
6. Set the title (a borrowed simulator gets the same name), then follow the flow below, or go straight to work for a small fix.

## The flow — all in the same session

The OKs follow the size (CLAUDE.md §Owner gates): small change or bug **0**, one screen or feature **1** (② with a short
③), large work **2** (①, then ② and ③ together).

| # | Phase | Owner OK |
|---|---|---|
| 1 | `superpowers:brainstorming` for large work (step 1 = `brainstorm-recon`, subagents in the background; questions one at a time; no Visual Companion for Atlas) → spec in `docs/superpowers/specs/` | ① large only |
| 1a | A **new** screen or feature: the content list (CLAUDE.md §Owner gates 1a), agreed before the spike; part of the spec for large work | a short yes (large: inside ①) |
| 2 | Simulator spike, only when something visible changes; checked against `docs/IZLES.md`, committed on its own spike branch, **reviewed by a separate agent and fixed (§Review before the look)**, then opened for him without asking | ② together with ③ |
| 3 | `superpowers:writing-plans` from spec + spike, with the *Kész, ha…* list (medium: a short plan in the brief). Steps are mergeable units, not session-sized ones. It includes „Amire most adsz engedélyt” | ③ = the go |
| 4 | Inline `superpowers:executing-plans`, step by step to the end, without questions (§After the plan OK); save the state after each | **none** |
| 5 | `superpowers:verification-before-completion` + §Verification; the final fresh-context review covers what the look review did not see (§Review before the look); a full one for non-trivial code that had no look round | — |
| 6 | **Lezárás** | — |

A small change or bug skips what it does not need (playbook §2–3). `superpowers:subagent-driven-development` is opt-in,
only for a large step with clearly independent tasks: every dispatch on `model: "sonnet"`, no per-task reviewers
unless the plan marks the task risky, one final review on the most capable model.

Subagents are the way to keep bulky reading out of the session: long logs, wide searches and screenshot series go to
a `model: "sonnet"` subagent that returns a summary. Read narrowly (`sed -n`, `grep`, `tail`).

## Lezárás — finish

Replaces `superpowers:finishing-a-development-branch` (no options menu, no PR, no discard).

1. Gates green → merge per CLAUDE.md §Git Workflow (rebase main → `--no-ff` merge → push → delete the branch);
   deploy/install if the change needs it. Intermediate steps stop here: save the state and start the next step.
2. Give back the borrowed simulator (`node scripts/sim-pool.mjs release <id>`), or leave it if he may still want to look
   (`atlas` skill §Your own simulator). `bd close <id>`; remaining work becomes bd issues (Boop: under the epic).
3. `node scripts/check-beads-backup.mjs --fix` → commit; `git pull --rebase && bd dolt push && git push`.
4. Hungarian report (what the owner can now do, what was and was not checked, „Eltérések a tervtől”) + záró blokk,
   and `PushNotification` if it is available.
5. **Archive:** only when the whole work is done and nothing waits on the owner. First check for linked sessions
   (`list_sessions` `{"linked": true}`): archiving one can also archive its idle relatives. If any is still needed,
   leave this one open and say so. If the app asks for approval or refuses, leave it open, name it as ready to
   archive, and do not retry. A finished parallel session follows the same rule.

**"Add át" (the owner explicitly asks to move the work):** commit and push, save the state, name the branch and issue,
and give the one prompt for the new session. Start it only if asked; the old session does no more work.

**Work from before 2026-12-01 (fő session with al-sessions):** let a running step finish. Continue in **one** existing
session of that work, the one with the latest branch if it is usable, and start no new `+` or step session. The
fő/al split no longer applies. Before building there, check that its branch contains the other sessions' commits.

## Takarítás — cleanup and "hol tartok" (weekly, or on request)

1. `list_sessions` (limit 50, Mezo only) and, for each Mezo worktree, the unmerged work:
   ```bash
   git fetch -q origin && git worktree list --porcelain | awk '/^worktree/{w=$2}/^branch/{print w" "$2}' | \
     while read w b; do echo "$(basename $w) ${b#refs/heads/} unmerged=$(git rev-list --count origin/main..${b#refs/heads/}) dirty=$(git -C "$w" status --porcelain | grep -vc '^??')"; done
   ```
   Group the sessions **by piece of work** (`startedBy`, titles, bd ids in the briefs).
2. Sort every idle session into: **lezárható** (no unmerged commits, nothing dirty, nothing waiting on the owner — or
   every commit verified to be in the branch of the session that continues the work, with
   `git merge-base --is-ancestor`), **befejezendő** (unmerged work: name the **one** existing session that continues
   it) and **vár rád** (waiting on an owner decision).
3. Show the owner **one row per piece of work** (munka · hol tart · mire vár · melyik session folytatja · mely
   sessionök zárhatók le) and ask once. On their yes, archive the lezárható ones. Never archive a session with
   uncommitted files, or the only copy of unmerged work. Sessions of other projects are not yours — leave them.
   **Trap (2026-11-28):** archiving one session also archives every *idle linked* session of its family — not only
   its own children (archiving a stray "Következő lépések" session took the Sport fő session with it, and the
   classifier refused the unarchive). So archive **leaves one by one** and never a session that is linked to one
   that must stay open; when in doubt, `get_session` → `parentSessionId` first.
4. Report what was archived and what is left: one line per open work, with its one session linked. Verify that the
   befejezendő branches still exist.

## Feladattípusok — the playbook

`playbook.md` (next to this file, Hungarian) holds the per-type flow for Boop: §2 small change, §3 bug, §4 new
screen / UI, §5 long slice (all steps in one session), §6 server feature into the app, §7 research /
refactor, §8 scouting before building, §9 the UX/UI + performance bar, §10 token rules.
At kezdés, pick the type from its §1 table and read **only that section plus §9** (`sed -n` by heading).

**Scouting is mandatory** (playbook §8, `researcher` agent on sonnet, in the background) for: a new screen or
interaction, a new platform technique (widgets, notifications, Watch, HealthKit, background work), a bug that smells
like platform behaviour, and any performance work — not only inside brainstorming.
