# Free text → a well-understood task ("Így értettem") — design + plan

> `mezo-0jznu`, 2026-12-17. One combined owner OK covers the design and the plan (process change, no product change).
> Two repos: **ai-workflow** (shared part, every project) and **mezo** (first user, refreshed rules).

## 1. Intent

The owner writes short, messy Hungarian free text and wants to keep doing so. The machine must turn it into a proper
task **every time**, with no command or template to remember.

**Owner decision (2026-12-17):** start at once when the request is clear; ask first only when it is large or ambiguous
(„Induljon, ha egyértelmű”). He handed over the how.

**Measured, sessions active 2026-12-05 → 12-17** (transcripts, forks counted separately):

| Finding | Number |
|---|---|
| Owner-started Mezo sessions where `munkamenet` loaded | 13 of 55 |
| … that loaded none of munkamenet / brainstorming / boop / atlas-memoria | 19 of 55 |
| Follow-up messages that are bare approvals (pattern match, approximate) | 89 of 321 |
| Opening message, median length | ~200 characters |

Rules that contradict the app on `main`: the `boop` skill and CLAUDE.md prescribe Napkelte, photos on cards and the bar
Ma · Terv · Napló · Boop. Reality: the Világos kit (`VK*`, dark by default, light switchable: #202, #205), drawings and
no photos (#219), bar Ma · Napló · Edzés · Test + „+” + „Kérdezd Boopot”, uniform pages (#239), one transition (#232).

**Goals:** (1) a visible „Így értettem” at the start of every new piece of work; (2) the machine sees the current look
and the settled taste before touching a screen; (3) fewer approvals on small and medium work.
**Non-goals:** new commands, a long rewritten prompt, architect/developer/reviewer agents, new document trees, moving
Mezo to `pk`, choosing the Atlas look.
**Anti-goals:** a form to fill in; ceremony on small fixes; a card on every reply; a second copy of the same rules.

## 2. Approaches

| | What | Trade-off |
|---|---|---|
| A. Better skill descriptions | Reword `munkamenet` so it triggers more often | Cheapest, but still depends on the model choosing it; that is what failed |
| B. Rule in CLAUDE.md only | Always in context | No code, but a rule among ~500 lines; today's CLAUDE.md already names the frame and it was skipped |
| **C. Hook + one short rules file (chosen)** | A `UserPromptSubmit` hook puts a short note next to the owner's message; the rules live in one file | Deterministic trigger, small token cost, one more script to maintain (tested like the existing ones) |

## 3. Design

### 3.1 The hook — `ai-workflow/hooks/flow-intake.mjs`
Runs on every `UserPromptSubmit` (field `prompt`, checked in Claude Code 2.1.258). Never blocks; any error → silent exit 0.

| Message | What the hook adds |
|---|---|
| First owner message of the session | The note (≤ 900 characters): the owner writes free text; the intake rules are in `felvetel.md`; `docs/IZLES.md` exists (only if it does); the project's own session skill, if any |
| Later message, ≥ 80 characters | One line (≤ 250 characters): a new wish gets „Így értettem”, a correction or an answer does not |
| Short answer, slash command, harness event, brief from another session, subagent | Nothing |

Harness blocks (`<task-notification>`, `<system-reminder>` …) are stripped first; what remains is judged. The note is
worded as facts, not commands. Type and size are judged by the model, not by the hook.

### 3.2 The rules — `ai-workflow/skills/dev-flow/felvetel.md` (≤ 90 lines, the only copy)
1. **Collect every wish** in the message; never drop one. Several unrelated wishes → several items, with an order.
2. **Look before answering:** is it already running or ticketed; which decision already covers it; `docs/IZLES.md` when
   something visible changes.
3. **Type and size → path:**

| What he wrote | Card | Owner OKs |
|---|---|---|
| Question, review („szerinted…”, „nézd meg”) | none, just the answer | 0 |
| Small change or bug | 2–3 lines, then start | 0; the request is the go, through to shipping |
| Medium: one screen or feature | full card, then start; asks only about real gaps | 1: the look (if visible) together with the short plan |
| Large: several screens, days of work, new data or money | full card, questions one at a time | 2: what we build · the look together with the plan |
| Idea („ötleteljünk”) | card + 2–3 directions | no build until he picks |

4. **The card:** *Így értettem* · *Marad* (what must not change) · *Az én ötletem* (only the machine's additions) ·
   *Kész, ha* · *Kérdésem* (only a real gap). At most 6 lines, business Hungarian.
5. **A real gap** = the answer changes what he gets, costs money or cannot be undone. Anything else: decide, and say so
   under *Az én ötletem*.
6. **His words go verbatim into the ticket**, with the card under them.
7. **Mid-work:** a correction → do it. A new wish → „Felvettem: …” in one line and a ticket; finish the current work first.
8. **Taste grows:** a rejection that holds elsewhere too → one dated line in `docs/IZLES.md` with his words, same work.

The always-ask list and „run to the end” rules are unchanged.

### 3.3 The taste page — `mezo/docs/IZLES.md` (≤ 70 lines, Hungarian)
*Így néz ki most az app* (look, bar, page types, name) · *Mindig* · *Soha* · *Szövegek* · *Még nyitott* (the Atlas look:
candidates are being compared, so `main`'s look applies until he picks). Every line carries its decision number. It
replaces the look descriptions in the skills, so there is one place to keep current. Other projects get theirs the first
time he rejects something.

### 3.4 Refreshed Mezo rules
- `boop` skill, CLAUDE.md, AGENTS.md line 66, playbook, `ios/README.md`: outdated look, photo and bar text → pointer to
  `docs/IZLES.md`. Safety, ownership, environment and shipping rules stay word for word.
- `munkamenet` *Kezdés* and the OK table, CLAUDE.md *Owner gates*: the table in §3.2.
- Retired skills `folyadek`, `csapatfal`, `verify` are removed (epics closed or web-only; git history keeps them).
  `emlekezet` and `kihagyas` stay, because their epics still have open work.

## 4. Prior art
- Hooks docs (code.claude.com/docs/en/hooks): `UserPromptSubmit` fires on every prompt, `additionalContext` ≤ 10,000
  characters, factual wording advised. **Adopted.**
- Community tests put skill self-activation at about 20% (scottspence.com, dev.to; seen only as search summaries). Fits 13/55.
- Spec Kit, BMAD, Kiro critiques (martinfowler.com, dev.to; search summaries): overhead on small tasks, too many
  commands, stale specs. **Avoided:** size-dependent path, no commands, no new spec tree.
- No official source found for rewriting free text into a long prompt. **Rejected.**

## 5. Codebase terrain
Mapped by the session itself, no investigator run. Installer: `ai-workflow/flow/install-flow.sh` (backs up, idempotent).
Hook tests: `apps/projektkoveto/test/hook.test.js`. Existing hooks: `session-length-guard`, `pk-session-start`,
`pk-flow-guard`. Traps: `~/.claude/CLAUDE.md` is generated (edit the source); other sessions are running, so only
sessions started afterwards are sure to get the hook; several docs mention the retired skills by name.

## 6. Plan
1. **Hook, test first** (ai-workflow branch `feat/felvetel`): tests for each row of §3.1 plus broken input; then the script.
2. **`felvetel.md`**, the pointer in `dev-flow/SKILL.md`, four lines in `flow/CLAUDE.md`; installer registers the hook once.
3. **Mezo:** `docs/IZLES.md` from decisions #177–#259 and the code on `main`; then §3.4.
4. **Trial:** 8 of his real opening messages (2 bugs, 2 small, 2 medium, 1 large, 1 question), headless, read-only,
   cheap model; fix and repeat only what failed.
5. **Ship:** merge and push both repos, install, check in a fresh session, close `mezo-0jznu`, tracker backup.
   A follow-up ticket repeats the §1 count about two weeks later.

### Kész, ha…
- [ ] Hook tests green, with short answers, slash commands, harness events and subagents adding nothing.
- [ ] Trial: 7 of 7 work requests open with the right card, the question gets a plain answer, no small one waits for an OK.
- [ ] No rule on `main` prescribes Napkelte, photos or the old bar as current (grep output).
- [ ] `docs/IZLES.md` ≤ 70 lines, each line with a decision number or a code reference.
- [ ] Installer run twice: one hook entry, earlier hooks intact, `settings.json` valid, backup present.
- [ ] `node scripts/lint-docs.mjs`: no error and no new stale document compared with `main` (7 stale before this work).
- [ ] Both repos pushed; a fresh session shows the note.

### Amire most adsz engedélyt
- One new automatic step in the global Claude settings on this Mac (backup kept; undo = remove that entry).
- Merge and push to `main` in ai-workflow and mezo.
- Removing the three retired skills.
- Fewer approval points, as in §3.2.

Not touched: the app, the server, production data, the phone, the Atlas designs. No new spending outside the subscription.
