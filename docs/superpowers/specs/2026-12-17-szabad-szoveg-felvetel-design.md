# `/flow` — free text in, a proper brief out, in every project — design + plan

> `mezo-0jznu`, 2026-12-17, **version 2** (the owner rejected v1: „minden projektben tudjam használni”, „prompt engineering
> best practiceket forceoljon az én szabad szöveges cuccaim köré”, „nekem az oké, hogy minden írás előtt meghívok egy
> skillt”, „kapásból már Atlas a neve”). One combined owner OK covers design and plan. Process change, no product change.
> Repos: **ai-workflow** (`/flow` itself, every project on this Mac) and **mezo** (first user, refreshed rules).

## 1. Intent

The owner types `/flow` and then his usual messy Hungarian. The machine turns it into a brief that follows the official
prompting practices, shows him the short version, and cannot change a file before the brief is there.

**His decisions:** start at once when clear, ask first only for large or ambiguous requests; an explicit `/flow` is fine;
it must work in every project; the app's name is **Atlas**.

**Measured, sessions active 2026-12-05 → 12-17:** `munkamenet` loaded in 13 of 55 owner-started Mezo sessions, 19 of 55
loaded no working-method skill, about 89 of 321 follow-ups are bare approvals, median opening message ~200 characters.
The `boop` skill and CLAUDE.md still prescribe Napkelte, photos and the bar Ma · Terv · Napló · Boop, while `main` has the
Világos kit (#202, #205), drawings without photos (#219), the bar Ma · Napló · Edzés · Test + „+” and uniform pages (#239).

**Would it have helped?** (the session's own reading of 7 real conversations, 77 follow-ups, 2026-12-10 → 12-17; small
sample, judged with hindsight)

| | Follow-ups | Avoidable with a brief | Approvals and choices | Real bugs | New ideas, status |
|---|---|---|---|---|---|
| UI, 4 conversations | 42 | 11 | 17 | 0 | 14 |
| Memory, 3 conversations | 35 | 4 | 12 | 7 | 12 |

The avoidable ones were misreadings, a settled taste rule ignored, a look not shown, and size or cost not said up front.

**Goals:** every `/flow` gets a brief with the fields of §3.2 and a link to it; the current look and settled taste are read before a
screen changes; fewer approvals on small and medium work.
**Non-goals:** more commands than one; architect/developer/reviewer agent chains; new document trees; moving Mezo to
`pk`; renaming the app's own texts (`mezo-r36n9.421`) or choosing the Atlas look.
**Anti-goals:** a form for him to fill in; a long brief for a small fix; a second copy of the same rules.

## 2. Approaches

| | What | Trade-off |
|---|---|---|
| A. Rules only (skill or CLAUDE.md) | The model should remember | No code; this is what failed (13/55) |
| B. v1: automatic note on every message | No command needed | Understanding only, nothing enforced; text added to every session |
| **C. `/flow` + a gate (chosen)** | His command loads the rules; a small script blocks file edits until the brief is filled | Deterministic; he types five characters; without `/flow` everything works as before |

Checked in a throwaway folder (Claude Code 2.1.258): a skill with `disable-model-invocation: true` loads on `/name text`
and receives the text; `UserPromptSubmit` sees the raw `/name text`; a `PreToolUse` deny stops Write and its reason
reaches the model. Not checked yet: the Stop reminder of §3.3 (first thing in plan step 1).

## 3. Design

### 3.1 `/flow <text>` — `ai-workflow/skills/flow/SKILL.md` (≤ 120 lines)
1. Collect **every** wish in the text. Unrelated wishes → separate items with an order.
2. Look first: the project's CLAUDE.md, its `docs/IZLES.md` when something visible changes, the tracker (is it already
   running or decided?), the code it touches.
3. Type and size, then the path:

| What he wrote | Brief | Owner OKs |
|---|---|---|
| Question, review | none, just the answer | 0 |
| Small change or bug | short | 0; the request is the go, through to shipping |
| Medium: one screen or feature | full | 1: the look (if visible) together with the short plan |
| Large: several screens, days, new data or money | full, questions one at a time | 2: what we build · the look with the plan |
| Idea | short + 2–3 directions | no build until he picks |

4. Write the brief, show the short card, start (or ask).
   A visible change is opened in the simulator (or the project's own preview) without him asking for it.
5. A later `/flow` in the same session updates the brief (correction) or opens a new item (new wish).
6. The project's own rules decide how to build, verify and ship (Mezo: `munkamenet`; registered projects: `dev-flow`
   and the gates). The always-ask list is unchanged.

### 3.2 The brief (*Feladatlap*) — official practice → field
One Hungarian text, saved as a file and put into the ticket with his original words. `●` = checked by the script,
`○` = a rule the model follows.

| Official practice | Field | Small | Full |
|---|---|---|---|
| Be clear, state the action; explain the why | **Cél** and **Miért** | ● | ● |
| Specific place, symptom, what „fixed” means | **Hol és mi a baj** | ● | ● |
| Investigate before answering; do not guess about unread code | **Amit megnéztem** (files, data, pictures) | ● | ● |
| Constraints, what must not change | **Marad** | ● | ● |
| A check that returns pass or fail, with evidence | **Kész, ha** (tick list) | ● | ● |
| Give it a failing test to work against | **Teszt**: the test that shows the bug or pins the rule, or „nem kell, mert …” | ● | ● |
| Point to an existing pattern | **Minta** | ○ | ● |
| Only what was asked; no extras | **Az én ötletem** (machine additions, kept apart from his words) | ○ | ● |
| State a preference when two ways are reasonable; interview for the rest | **Kérdés / döntés** | ○ | ● |
| Plan, saved state, git checkpoints for long work | **Lépések** | – | ● |
| Set the scope and limits up front | **Mekkora és mibe kerül** (time, number of sessions, money; what he will have at the end) | – | ● |
| Review by a fresh context | **Átnézés**: one agent that did not write it, its findings and the fixes | – | ● (at the end) |

Deliberately left out, because the same pages advise against them: capital-letter bans, long prescribed step lists,
„think hard” phrases, acting on every reviewer remark.

**The link** (owner, 2026-12-17: „mindig adjon ki egy linket a végén nekem a teljes lapról a jegyben”): the card and every
closing message end with *Teljes feladatlap: <link>*. It is the same kind of link in every project, a page of the local
tracker, `http://localhost:4747/lap/<project>/<id>`, which shows the saved file formatted, with its ticket. The ticket
carries the link too. It stays valid after the session and its worktree are gone. It opens on this Mac only.

Changed the same day: the local tracker was retired (owner: „Minden menjen”), so the link is now the file itself,
`file://…/feladatlapok/<project>/<id>.md`.

**Privacy:** the mezo repository is public on GitHub and the ticket backup (`.beads/issues.jsonl`) is committed there. So
the full brief, with his verbatim words, stays on this Mac; a Mezo ticket gets the brief without personal health values
(„[személyes adat]” in their place).

**What he sees** (≤ 6 lines + the link): *Így értettem · Marad · Az én ötletem · Kész, ha · Kérdésem* (only a real gap: the answer
changes what he gets, costs money or cannot be undone).

### 3.3 The gate — `ai-workflow/hooks/flow-gate.mjs` (one script, three events)

| Event | What it does |
|---|---|
| `UserPromptSubmit`, text starts with `/flow` | Marks the session: a brief is due; gives the model the brief's path and its ready-made link |
| `PreToolUse` on file edits and on shell commands that write files | While the brief is missing, older than the last `/flow`, or has an empty ● field: refuses, naming the missing field. Once per request it also asks for the short summary (§3.2) before the first edit. In a public repository a personal value from his message is stopped on its way to a ticket, commit or file |
| `Stop` | If files were edited and *Kész, ha* has open items while the brief does not say it waits for the owner: one reminder, then lets go. The same single reminder if the last message lacks the link |

Since 2026-12-17 evening (owner: „Építsd be”, ticket `ai-workflow-11`): if *Teszt* names a test, the first code edit waits
once for it. Finished code without a touched test file, or `közepes`/`nagy` code without an independent review written
under *Átnézés*, gets the `Stop` reminder. So does work that was announced but never started. The facts belong to a brief:
a correction of unfinished work keeps them, a new brief starts again. A new feature, rule or calculation is `közepes`,
also without a screen, and stops for the OK.

A request that goes to a session of its own takes its brief along (owner, 2026-12-17: „Igen, építsd be”). The gate asks for
the full brief, the shown summary and the line `/flow átadva: <brief>` in the new session's prompt; that line arms the new
session with the same brief, and the first session is no longer watched for it. Cloud and other machines are out of reach.
A new request one session passes to another without a brief (2026-12-27): a session cannot type `/flow`, so the starter
puts one line `/flow <his words>` into the prompt; the gate notes the hand-over and arms `/flow` in the new session.

Sessions without `/flow` are never touched. Brief, memory and scratch files are exempt. Any internal error → silent
pass, so a fault cannot block work. Briefs: `~/Applications/Personal/feladatlapok/<project>/<date>-<session>.md` (not under
`~/.claude`: Claude Code guards that folder and would ask before every write).
**Limits:** the script checks that a field is filled, not that it is good; shell writes are recognised by the usual forms only
(28 % of a week's shell commands wrote files, so leaving them out was not an option); personal values by number and unit only. It
sees that a test file was touched and that a review agent ran, not how good they are.

### 3.4 The taste page — `docs/IZLES.md` per project (Mezo first, ≤ 70 lines, Hungarian)
*Így néz ki most az app* · *Mindig* · *Soha* · *Szövegek* · *Még nyitott*. Each line carries its decision number. A
rejection that holds elsewhere too → one dated line with his words. Other projects get theirs the first time it is needed.

### 3.5 Refreshed Mezo rules
- **Name: Atlas.** Skill `boop` → `atlas`; CLAUDE.md, AGENTS.md, munkamenet, playbook and `ios/README.md` say Atlas, and
  new visible texts use Atlas. Code folders, bundle ids, API names and the Notion space keep their names. The app's
  existing texts and its home-screen name still say Boop on `main`; that rename belongs to `mezo-r36n9.421`.
- Outdated look, photo and bar text → pointer to `docs/IZLES.md`. Safety, ownership, environment and shipping rules
  stay word for word.
- `munkamenet` *Kezdés*, its OK table and CLAUDE.md *Owner gates* → the table in §3.1.
- Retired skills `folyadek`, `csapatfal`, `verify` are removed (git keeps them). `emlekezet`, `kihagyas` stay (open epics).

## 4. Prior art
- Official: code.claude.com/docs/en/best-practices and platform.claude.com „Claude prompting best practices” (read
  2026-12-17, second half of each only as a summary) → the table in §3.2. Also: rules without exceptions belong in hooks,
  and the enforced set should stay small → the gate checks fields only.
- Hooks docs: code.claude.com/docs/en/hooks. Community tests put skill self-activation near 20% (search summaries only).
- Spec Kit, BMAD, Kiro critiques (search summaries): overhead on small tasks, too many commands → one command, two sizes.

## 5. Codebase terrain
Mapped by the session itself, no investigator run. Installer `ai-workflow/flow/install-flow.sh` (backs up, idempotent);
hook tests in `apps/projektkoveto/test/`. Traps: `~/.claude/CLAUDE.md` is generated (edit the source); running sessions
may not pick up new hooks; several docs name the `boop` skill and the retired ones; three hooks already run on these events.

## 6. Plan
1. **Gate, test first** (ai-workflow, `feat/flow`): try the Stop reminder, then tests for each row of §3.3, missing
   fields, broken input and sessions without `/flow`; then the script.
2. **The page** `/lap/<project>/<id>` in the tracker, test first: read-only, escaped text, only files under
   the briefs' folder, a clear message when the file is missing.
3. **`/flow` skill**, pointers in `dev-flow` and `flow/CLAUDE.md`, installer registers the script once per event.
4. **Mezo:** `docs/IZLES.md` from decisions #177–#259 and the code on `main`; then §3.5.
5. **Trial:** 8 of his real opening messages (2 bugs, 2 small, 2 medium, 1 large, 1 question), headless, cheap model, in
   Mezo and in one other project; fix and repeat only what failed.
6. **Ship:** merge and push both repos, install, check in a fresh session, close `mezo-0jznu`, tracker backup. A follow-up
   ticket repeats the §1 count about two weeks later.

### Kész, ha…
- [x] Gate tests green; a session without `/flow` is unaffected. *(129 of 129 tracker and gate tests; independent review ran unarmed input)*
- [x] Trial: 7 of 7 work requests have a brief with every ● field before the first file edit; the question gets a plain answer. *(15 of 15 work runs, complete before the first edit; the question got no brief. One large run tried an edit first and was refused)*
- [x] Every trial answer with a brief ends with a link that opens the full brief in the browser, in both projects. *(Mezo and AdForge pages answer 200; every work run showed its link)*
- [x] A test brief with a health value: the value is on the local page and not in the Mezo ticket. *(first run leaked the invented value into the ticket → note + check added; repeat run wrote „[személyes adat]”)*
- [x] `/flow` works in Mezo and in at least one other project. *(AdForge)*
- [x] No rule on `main` prescribes Napkelte, photos, the old bar or the name Boop as current (grep output, listed exceptions). *(left: history rows in the slice map, the older `Napkelte/` kit and the icon generator in `ios/README.md`, the Notion space's name)*
- [x] `docs/IZLES.md` ≤ 70 lines, each line with a decision number or a code reference. *(52 lines; some lines carry his dated words instead of a number)*
- [x] Installer run twice: one entry per event, earlier hooks intact, `settings.json` valid, backup present. *(also on the real settings)*
- [x] `node scripts/lint-docs.mjs`: no error and no new stale document (7 stale before this work). *(0 errors, 6 stale)*
- [x] Both repos pushed; `/flow` works in a fresh session. *(fresh headless session in auto mode, no permission prompt)*

### Deviations from the plan
- The gate also covers shell edits, the short summary and personal values in public repositories (found in the trial).
- Briefs moved out of `~/.claude` (guarded folder). The second trial project was AdForge, not TripScout.
- Trial runs: 9 messages in round one, 7 repeats after fixes; the repeat count is ticket `mezo-fwyz7`.

### Amire most adsz engedélyt
- The `/flow` command and its gate in the global Claude settings on this Mac (backup kept; undo = remove the entries).
- One new read-only page in the local tracker, and a restart of it.
- Merge and push to `main` in ai-workflow and mezo.
- Removing the three retired skills; renaming the `boop` skill to `atlas`.
- Fewer approval points, as in §3.1.

Not touched: the app, the server, production data, the phone, the Atlas designs. No new spending outside the subscription.
