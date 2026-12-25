# Éjszakai karbantartás — nightly maintenance on the owner's Mac

One scheduled task of the Claude desktop app, `atlas-ejszakai`, every night at 00:43 (Europe/Budapest). It does what is due:
backup rehearsal, security updates, clean-up, iPhone app tests, or a flaky server test. It works on
`claude/ejszakai-*` branches only; the owner decides what is merged.

| File | What it is |
|---|---|
| `feladat.md` | The task's prompt: limits, what is due when, each job |
| `mentes-proba.sh` | Restores the newest offsite dump into a throwaway, network-less container and checks it (counts only) |

## Install or update (a Claude desktop session on the Mac, in this repo)

1. Create the **local** scheduled task `atlas-ejszakai`: daily 00:43, folder = this repo, permission mode set so that file
   edits do not prompt. If it exists, update it; never make a second one.
2. Copy `feladat.md` to `~/.claude/scheduled-tasks/atlas-ejszakai/SKILL.md` and `mentes-proba.sh` beside it, executable.
3. Run `mentes-proba.sh` once and show the owner its last line.
4. The owner clicks **Run now** once and picks "always allow" on the prompts. A daytime run stops at the time check, so
   other prompts can still appear on the first nights: an unanswered one holds that run until it is answered.
5. The owner turns on **Keep computer awake** (Settings > Desktop app). The lid stays open, the Mac on power, the app
   running. A missed night is made up the next night.
