# Repository public → private: switch plan (mezo-r36n9.236)

> **Status: DECLINED on 2026-11-30.** The owner decided the repository stays public („maradjon nyilvános"). Nothing
> here was carried out, and no step is approved. Kept for reference only. If the question comes back, recheck the facts
> and prices, and get a new owner decision first. In the steps, **[OK]** marked what would have needed its own owner
> OK, and **[owner]** marked the owner's own steps.

**Goal:** `mrkuhne/mezo` becomes private, deploys keep working, and Actions cannot produce a surprise bill.

## 1. Facts (read-only checks, 2026-11-30)

| Topic | Result | Status |
|---|---|---|
| ArgoCD source | **Two** apps read the HTTPS URL: `mezo` and `monitoring` (values ref). Both must move. | verified |
| `repo-mezo` can read a private repo | A public repo can be read without a credential, so "Synced" proves nothing. The Secret has not changed since 2026-06-14. Token type, scope and expiry were not read. | **unknown** |
| GitHub SSH host keys in ArgoCD | Present for `github.com` and `[ssh.github.com]:443` (ArgoCD v3.4.3). | verified |
| Cluster can reach GitHub over SSH | Not tried. Step 1 shows it. | **unknown** |
| `ghcr-pull` works | The node pulled the new `mezo-backend:3.54.4` today at 11:31Z (11.3 s). The pod's pull secret is `ghcr-pull`; its service account has none. Node-level registry config was not checked. | works today; attribution strong, not absolute |
| `ghcr-pull` expiry | Secret unchanged since 2026-06-14, expiry not visible. | **unknown** |
| Container package visibility | Signed-out package pages return 404; a public control package returns 200. GitHub docs: a linked package inherits access, "but not the visibility". | not publicly visible; owner confirms in step 0 |
| git and `bd dolt push` | Both already use SSH. | verified; re-test after the switch |
| Artifacts / cache | 12 MB / 270 MB (Free: 500 MB / 10 GB). Container storage is currently free. | verified |
| Account plan, payment method, budgets, other repos' usage | The machine cannot see these. | **unknown**, step 0 |

### Usage

Per-job durations, each rounded up to a minute, reruns included. Retired web jobs are left out.

| Minutes | 7 days (Nov 23–29) | 7-day pace × 30/7 | Last 30 days (Oct 31–Nov 29) |
|---|---|---|---|
| ci `test-backend` | 6,216 | 26,640 | 12,109 |
| ci lint + lint-k8s + contract-drift | 710 | 3,043 | 1,538 |
| deploy | 329 | 1,410 | ~830 (estimate) |
| deploy-watch (1 min/run, from the run count and an earlier sample) | 231 | 990 | ~502 |
| **Total** | **7,486** | **~32,080** | **~14,980** |

- The 7-day job data covers all 232 ci runs, and 221 of 231 deploy runs; the other 10 returned no jobs, and 10 deploy
  runs that week were cancelled. The 30-day ci data covers 500 of 503 runs. Deploy jobs were read for 340 of 502 runs
  (573 min) because the GitHub API started refusing connections; the rest is scaled up.
- Not in the totals: premerge (2 runs in 30 days) and ghcr-retention (4).
- The earlier ~34,500 estimate matches a busy week. The real last 30 days were less than half of that. **Last week's
  pace is the planning worst case.**

### Prices and limits

- GitHub docs: Linux 2-core $0.006/min, `ubuntu-slim` (1-core) $0.002/min, rounded up per job. Included per month:
  **$12 Free, $18 Pro**, for the whole account. Larger runners are not available on Free or Pro.
- Without a payment method, Actions **stops** when the allowance runs out, **deploys included**. With one, only a
  budget with "Stop usage when budget limit is reached" stops it, and that also stops deploys. A budget counts from
  its creation date. Default budget, $0 budget behaviour and the Pro price: not found.
- Self-hosted runners are listed as free. GitHub postponed its planned $0.002/min fee with no new date found. Recheck
  before step 4. At last week's ci pace (~29,700 min) that fee would be about $59/month.
- **Private `ubuntu-latest` has 2 CPU / 8 GB, public has 4 CPU / 16 GB.** By the measurement noted in `ci.yml`, a fork
  peaks at ~3.5 GB plus ~1 GB for Postgres. Two forks need ~9 GB, so **today's `forks=2` is not expected to fit**.
  With `forks=1`, expect roughly 1.5–2× the time (assumption, not tested). The longest job so far took 69 min.

## 2. Options

Monthly cost, shown as *last 30 days / last week's pace*. Allowance = Free ($12), with no other usage on the account.

| Option | Cost | Trade-off |
|---|---|---|
| **A. ci on an isolated Linux VM on the dev Mac; deploy stays on GitHub (recommended)** | Runner: no GitHub fee. Deploy + deploy-watch: ~$8 / ~$14.4 on 2-core, or **~$3.5 / ~$6** with the light jobs on `ubuntu-slim` | Mac off → ci waits; **deploys still run**. Uses Mac CPU and memory. |
| B. Same split, but on a separate rented server | A + ~€16 (8 vCPU / 16 GB, excl. VAT and IPv4). One secondary source; confirm before ordering. | Always on and x86, kept apart from the Mac and production. One more machine to patch. |
| C. Everything on GitHub, fewer jobs (backend suite weekly or on demand) | Without the suite: ~$17 / ~$33, **still over $12**. A weekly suite adds ~$2 (assumes ~90 min). | A broken backend can go unnoticed for days. More cuts needed before deploys are safe. |
| D. Pay for today's usage | After the allowance: ~$78 / ~$181 before slowdown; **~$114–151 / ~$261–340** at 1.5–2× | `forks=1` still needed. A spending cap can stop deploys. |

- **Production server as runner: rejected.** It has 8 GB, 80% already in use, and CI must not share a machine with
  production.
- **Why A:** it takes ~93% of last week's minutes off GitHub and keeps the full safety net. Work is pushed from this
  Mac, so the Mac is on at those times. If the Mac is often off, or CI slows it down, choose B; the steps are the same.

### Runner rules (A and B)

- **Never registered while the repo is public.** Repo-level runner, unique label `mezo-ci`, used by `ci.yml` only.
- Its own VM (4–6 CPU, 16 GB) with its own Docker. Docker Desktop's VM has only 7.7 GB. No shared Mac folders, no host
  Docker socket, not on Tailscale, and no access to the cluster or the local network.
- No kubeconfig, SSH keys or personal tokens in the VM. Runner credentials are entered by the owner.
- Use just-in-time (one-job) runners, each in a clean VM. GitHub warns that reused hardware can still leak data. Who
  can create each runner, and where that credential lives, must be designed and OK'd in step 4: **never inside the
  VM**. A persistent runner is weaker and would need the owner's separate OK.
- GitHub warns that anyone with read access may compromise a runner through a PR. Check collaborators and apps first.
- With no runner online, jobs wait, then **fail after 24 hours**. One runner takes one job at a time. Last week's ci
  would keep it busy about 69% of the time at today's speed, so bursts will queue.
- On the Mac the VM is ARM64. GitHub supports this, but one docs page calls it a public preview. The suite is untested
  there, and `lint-k8s` downloads an amd64 binary and needs Helm, so it must be adapted.

## 3. Steps

### Step 0 — owner checks **[owner]** (nothing changes)
1. GitHub → Settings → Billing: plan, whether a payment method exists (yes/no), Actions budgets and whether they stop
   usage, and this month's usage across all repositories.
2. Profile → Packages → `mezo-backend`: is it **Private**? Is this repo listed with access?
3. Settings → Developer settings → tokens: expiry and scope of the one used for image pulls. If it isn't clear which
   one that is, the answer is "unknown". Don't open or copy a token.
4. Repository → Settings → Collaborators and GitHub Apps: who has access, and does any tool rely on public access?

**Gate:** the allowance left covers the planned deploy cost, and the package is private. If the image-pull token's
expiry is unknown or near, the owner replaces it first, as a separate change **[OK]**.

### Step 1 — prove ArgoCD access while the repo is still public **[owner] + [OK]**
A **read-only deploy key over SSH** covers one repo, and GitHub documents no expiry for it. GitHub's SSH access always
needs a key, so a successful test proves the key works **before** the switch.
1. **[owner]** In the owner's own Terminal, create a dedicated key: `ssh-keygen -t ed25519 -N '' -f ~/.ssh/mezo-argocd`.
2. **[owner]** Repository → Settings → Deploy keys → add the `.pub` file. Leave **"Allow write access" off**.
3. **[owner]** ArgoCD → Settings → Repositories → Connect Repo via SSH: `git@github.com:mrkuhne/mezo.git`, paste the
   private key. Leave host-key checking on. The status must be **Successful**.
   If port 22 is blocked, use `ssh://git@ssh.github.com:443/mrkuhne/mezo.git` here and in item 4.
4. **[OK]** Set that URL in `argocd/application.yaml` and `argocd/monitoring-application.yaml`. Compare with
   `kubectl diff`, merge, then `kubectl apply` both. (`argocd/` is outside the path ArgoCD syncs, so a merge alone
   does nothing.)
5. Push a new harmless commit. Both apps must show the SSH URL and be Synced and Healthy with no errors. `mezo` must
   show the **new commit**; for `monitoring`, check the Git entry in `status.sync.revisions`.
6. Update the runbook and deployment doc, including how to recreate the key when rebuilding the server.
   **[owner]** then deletes both local key files. Keep `repo-mezo` until step 6.

**Undo:** re-apply the HTTPS URLs. This works only **while the repo is public**.

### Step 2 — make CI movable while still public **[OK]**
1. In all four `ci.yml` jobs: `runs-on: ${{ vars.CI_RUNNER || 'ubuntu-latest' }}`. Keep the job names and
   `require-checks.sh`. With no variable set, nothing changes. Adapt `lint-k8s` for ARM64 and Helm.
2. Try `ubuntu-slim` for deploy `version` and `release` and for `deploy-watch`. `build-backend` stays on
   `ubuntu-latest`. Check `git`, `gh`, `jq`, run times and a real release.
3. Run the backend suite in the VM with `forks=2`, **with no runner registered**. Record time and peak memory.

**Gate:** ci and one backend release are green, and the suite passes in the VM. If `ubuntu-slim` doesn't work, 2-core
deploys cost ~$14.4 at last week's pace, **more than Free includes**. Don't switch until the owner picks a fix.

### Step 3 — switch at a quiet time **[owner] + [OK]**
1. Agree a pause in pushes with the other sessions. Wait for running ci and deploy jobs. Main must be green, and both
   ArgoCD apps Synced and Healthy.
2. **[owner]** If there is a payment method, set an agreed Actions budget with "Stop usage" on. Don't rely on $0 until
   its behaviour is confirmed. If there is none, Actions stops at the allowance.
3. **[OK]** Set the repository variable `CI_RUNNER=mezo-ci`. No such runner exists yet, so new ci jobs wait and use no
   paid minutes.
4. **[owner]** Repository → Settings → Danger Zone → Change visibility → **Private**. This erases stars and watchers.
   Copies people already have are not removed.

### Step 4 — attach the runner, only once the repo is private **[owner] + [OK]**
1. Confirm `gh repo view mrkuhne/mezo --json visibility` says `PRIVATE`.
2. Recheck the self-hosted fee, then start the approved runner setup. Jobs left waiting for 24 hours fail.

### Step 5 — checks after the switch (all must pass before pushes resume)

| Check | Pass when |
|---|---|
| Privacy | The repo page returns 404 when signed out, and an HTTPS git read **with stored logins turned off** fails. |
| git | `git fetch` works, and so does a normal push of a small real commit. |
| Tracker | Review what will be published, then `bd dolt push` succeeds. |
| CI | All four jobs ran on `mezo-ci` and passed. The backend job **ran the suite** and didn't skip it. |
| Deploy | A backend release (a real change, or `force_backend` **[OK]**) passes `version`, `build-backend` and `release`; `deploy-watch` passes. |
| ArgoCD | Both apps Synced and Healthy with no errors. `mezo` is on the **new release commit**, and `monitoring`'s Git revision is from **after the switch**. An old "Synced" doesn't count. |
| Image pull | Pod events show the **new** tag was downloaded (`Pulled`, not "already present"), and the new backend pod is Ready. |
| Package | It is still private, and the signed-out page returns 404. |
| Cost | Check Billing after 1 day, 3 days and 7 days. Only deploy, deploy-watch, premerge and ghcr-retention may use GitHub runners. |

### Step 6 — tidy up after 7 good days **[owner] + [OK]**
Remove the old `repo-mezo` credential from ArgoCD. The owner deletes its GitHub token **only if nothing else uses it**;
it could also be the image-pull token. Update the CI and infrastructure docs, plus an ADR.

## 4. Rollback: fix forward, public is the last resort

Going public again exposes the history again. If ArgoCD loses access, new releases stop but running pods keep serving.
If image pulls fail, a pod that needs an image the node doesn't have cannot start, so fix that first.

| Problem | Response |
|---|---|
| ArgoCD can't read the repo | Reconnect the deploy key **[owner]**. The HTTPS URL would need a credential proven to read the private repo. |
| Image pull fails | Replace the `ghcr-pull` credential **[owner] + [OK]**. Don't delete the running pod. |
| Runner down | Deploys continue. Get it back within 24 hours, or use B. **Don't just delete `CI_RUNNER`:** that moves the suite to the paid 8 GB runner. First agree on `forks=1` and the cost **[OK]**. |
| Actions blocked by the allowance or a budget | The owner decides on the limit or plan. Until then, releases wait. |
| Last resort: public again **[owner] + [OK]** | 1. Stop ci jobs. 2. **Unregister every self-hosted runner and confirm the count is 0.** 3. Delete `CI_RUNNER`. 4. Only then change visibility. |

## 5. *Kész, ha…* (for the switch itself, after the OK)

- [ ] Step 0 answers recorded without secrets, and every gate passed
- [ ] Both ArgoCD apps synced a new commit over SSH **before** the switch
- [ ] No self-hosted runner was ever registered while the repo was public
- [ ] Every step 5 check passed, with evidence in bd
- [ ] First 7 days of billing within the agreed limit
- [ ] Runbook, deployment doc, CI docs and ADR updated; codemap and doc lint clean
- [ ] Owner got a Hungarian report. App screens, spike, parity and phone install: not applicable (no app change)

## Sources (read 2026-11-30)

- [Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions) ·
  [runner prices](https://docs.github.com/en/billing/reference/actions-runner-pricing) ·
  [budgets](https://docs.github.com/en/billing/how-tos/set-up-budgets) ·
  [Packages billing](https://docs.github.com/en/billing/concepts/product-billing/github-packages)
- [hosted runners](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) ·
  [self-hosted runners](https://docs.github.com/en/actions/reference/runners/self-hosted-runners) ·
  [runner security](https://docs.github.com/en/actions/reference/security/secure-use) ·
  [postponed fee](https://github.blog/changelog/2025-12-16-coming-soon-simpler-pricing-and-a-better-experience-for-github-actions/)
- [visibility](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/managing-repository-settings/setting-repository-visibility) ·
  [package access](https://docs.github.com/en/packages/learn-github-packages/configuring-a-packages-access-control-and-visibility) ·
  [deploy keys](https://docs.github.com/en/authentication/connecting-to-github-with-ssh/managing-deploy-keys) ·
  [ArgoCD private repos](https://argo-cd.readthedocs.io/en/stable/user-guide/private-repositories/) (from examples; step 1 tests it)
- Server price, secondary: [Northflank](https://northflank.com/blog/hetzner-cloud-server-price-increases)
