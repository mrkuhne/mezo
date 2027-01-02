# mezo — Infrastructure Runbook

Operational reference for the live mezo deployment: what runs where, how to reach it,
how to log in, day-to-day operations, troubleshooting, and recovery.

- **Why this design:** [ADR 0001](../decisions/0001-deploy-on-k3s-argocd-learning-track.md)
- **Architecture details & current facts:** [deployment-k3s-argocd.md](deployment-k3s-argocd.md)
- **Manifests:** [`k8s/`](../../k8s/) · **GitOps app:** [`argocd/application.yaml`](../../argocd/application.yaml)

> **No secret values are stored in this doc.** Where a password is needed, the
> retrieval command is given. Real secrets live only in the cluster (as Sealed
> Secrets in git, decrypted by the controller).

---

## 1. What is running

One Hetzner VPS (CX33, 8 GB, x86, Ubuntu 26.04, Nuremberg, public IP `46.225.112.172`)
running **k3s** `v1.35.5+k3s1` (single node, control-plane + workload). k3s bundles
**Traefik** (ingress) and **local-path** (storage).

| Namespace | What | Notes |
|---|---|---|
| `mezo` | the app: `postgres` (StatefulSet, image `pgvector/pgvector:pg16` since 2026-07-03 — companion V2.1), `backend` (Deployment — **Phase-3 companion LIVE since 2026-07-04**: `GEMINI_API_KEY` in the `mezo-app` SealedSecret, nightly crons 02:20/02:40 + Sun 03:00), `pgadmin` (Deployment), `postgres-exporter` (Deployment) | the product |
| `kube-system` | k3s core (Traefik, CoreDNS, metrics-server, local-path) + **sealed-secrets controller** | platform |
| `cert-manager` | cert-manager (Let's Encrypt certs) | public HTTPS |
| `argocd` | ArgoCD (GitOps controller + UI) | deploys `k8s/` from git |
| `tailscale` | Tailscale operator + per-service proxy pods | private admin access |
| `monitoring` | VictoriaMetrics k8s-stack: vmsingle/vmagent (metrics), vlsingle/vlagent (logs), vmalert + alertmanager (→ Telegram, **pending** — blackhole until the token is sealed, §4), Grafana | observability, ADR 0037 |

**Images** (private, on GitHub Container Registry, pulled with the `ghcr-pull` secret):
`ghcr.io/mrkuhne/mezo-backend` — tag in `k8s/backend/deployment.yaml`. (The web app's
`mezo-frontend` image is no longer built or deployed since 2026-11-19, #52.)

---

## 2. How it works (request flows)

**Public API** — `https://46.225.112.172.sslip.io/` (used by the iPhone app)
```
client ─DNS(sslip.io→46.225.112.172)→ :443 ─→ Traefik ─Ingress "mezo"→
    /api/*       → backend Service :8090 (Spring Boot) ─→ postgres Service :5432
    /exercises/* → backend Service :8090 (exercise stills, static)
    /            → 404 (the web app was retired 2026-11-19, #52)
TLS: Let's Encrypt cert in Secret "mezo-tls", issued/renewed by cert-manager (HTTP-01).
```

**Private admin** — `https://pgadmin.tail8ce56d.ts.net`, `https://argocd.tail8ce56d.ts.net`
```
browser (on tailnet) ─MagicDNS→ Tailscale (WireGuard, encrypted) ─→
    operator proxy pod (ns tailscale) ─→ pgadmin Service :80  /  argocd-server Service :80
TLS: real *.ts.net cert provisioned by the Tailscale operator.
```
Never exposed to the public internet — only reachable from your Tailscale devices.
`argocd-server` runs `--insecure` so the Tailscale proxy terminates TLS (no redirect loop).

**GitOps deploy**
```
edit k8s/ in git → git push → ArgoCD (auto-sync: prune + selfHeal) → cluster
```

---

## 3. Access & logins

### URLs

| What | URL | Reachability |
|---|---|---|
| mezo app | https://46.225.112.172.sslip.io/ | public |
| pgAdmin | https://pgadmin.tail8ce56d.ts.net | tailnet only |
| ArgoCD | https://argocd.tail8ce56d.ts.net | tailnet only |
| Grafana | https://grafana.tail8ce56d.ts.net | tailnet only |

To use the tailnet URLs from a new device: install Tailscale, log in as `dkmusicscore@gmail.com`.

### Logins (usernames here; fetch passwords with the commands below)

| Service | Username | Password — fetch with |
|---|---|---|
| mezo app | `owner@mezo.local` | the owner logs in through the app's own login screen (`MEZO_OWNER_PASSWORD` — not baked into the frontend build since `mezo-qw37` S1; other accounts self-register with an owner-minted invite code) |
| pgAdmin UI | `dkmusicscore@gmail.com` | `kubectl get secret pgadmin-auth -n mezo -o jsonpath='{.data.PGADMIN_DEFAULT_PASSWORD}' \| base64 -d` |
| pgAdmin → DB server "mezo (k8s)" | `mezo` | `kubectl get secret mezo-db -n mezo -o jsonpath='{.data.POSTGRES_PASSWORD}' \| base64 -d` |
| ArgoCD UI | `admin` | `kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath='{.data.password}' \| base64 -d` |
| Grafana | `admin` | `kubectl get secret -n monitoring grafana-admin -o jsonpath='{.data.admin-password}' \| base64 -d` |

(Always `export KUBECONFIG=~/.kube/mezo-k3s.yaml` first.)

### Shell / cluster access

```bash
# kubectl (over Tailscale, context "mezo")
export KUBECONFIG=~/.kube/mezo-k3s.yaml
kubectl get pods -A

# SSH to the server (dedicated key; deploy user has passwordless sudo)
ssh -i ~/.ssh/id_mezo_hetzner deploy@100.75.51.113     # tailnet IP
ssh -i ~/.ssh/id_mezo_hetzner deploy@46.225.112.172    # public IP
```

### Tailnet devices

| Device | Tailscale IP | Role |
|---|---|---|
| `mezo-k3s` | `100.75.51.113` | the server (k8s API on :6443) |
| `gbsn0180` | `100.68.26.113` | admin Mac |
| `pgadmin` / `argocd` | (operator-assigned) | the admin-UI proxies |

---

## 4. Common operations

### Check status / logs
```bash
export KUBECONFIG=~/.kube/mezo-k3s.yaml
kubectl get pods -n mezo
kubectl logs -n mezo deploy/backend --tail=50
kubectl logs -n mezo deploy/backend -f          # follow
kubectl describe pod -n mezo <pod>              # why a pod is unhealthy
kubectl top pods -n mezo                        # CPU/RAM
```
Or open the ArgoCD UI for a live topology + health view.

**Readable logs (mezo-r36n9.359).** The pod writes ECS JSON (VictoriaLogs/Grafana and the
`LogErrorBurst` alert read it), which is unreadable raw. `node scripts/logs.mjs` prints it as
`time LEVEL logger  message` lines with stack traces indented — `-f` follows, `--since=1h` and other
kubectl-logs flags pass through, `--level=WARN` hides INFO, `-` formats stdin. Log-level policy: an
answered 4xx (`SystemRuntimeErrorException` with a 4xx status, e.g. "no active season yet") is one
`WARN` line naming where it was raised, no stack trace; 5xx / unhandled stays `ERROR` with a stack
trace cut to the leading frames + our own code (`techcore/logging/AppFramesStackTracePrinter`).

### Disk & image GC (mezo-ibxy)

The node has ONE disk (74.8 GiB) shared by the OS, containerd image layers and every
`local-path` PVC. On 2026-09-06 it sat at **82 % used (59 GiB) with 599 images / ~50 GiB of
orphaned containerd layers** from 170+ release tags (content store 24 GiB + overlayfs 30 GiB)
plus a 1.8 GiB journal; the kubelet now evicts at 10 % free (`eviction-hard`), i.e. 90 % used. Two guards now exist:

1. **Kubelet GC thresholds** in `/etc/rancher/k3s/config.yaml` (`kubelet-arg`:
   `image-gc-high-threshold=70`, `image-gc-low-threshold=60`,
   `eviction-hard=nodefs.available<10%,imagefs.available<10%`). Host-side, NOT in git —
   re-apply on a rebuild. Verify with the kubelet `configz` call below.
2. **journald** capped at 500 M (`/etc/systemd/journald.conf.d/mezo.conf`). Host-side, NOT in git —
   re-apply on a rebuild.

Check disk (no SSH needed):
```bash
NODE=$(kubectl get node -o name | cut -d/ -f2)
kubectl get --raw "/api/v1/nodes/$NODE/proxy/stats/summary" | python3 -c "
import sys,json;s=json.load(sys.stdin)['node'];f=s['fs'];i=s['runtime']['imageFs']
print('nodefs %.1f/%.1f GiB, imagefs %.1f GiB' % (f['usedBytes']/2**30,f['capacityBytes']/2**30,i['usedBytes']/2**30))"
kubectl get --raw "/api/v1/nodes/$NODE/proxy/configz" | python3 -c "
import sys,json;k=json.load(sys.stdin)['kubeletconfig'];print(k['imageGCHighThresholdPercent'],k['imageGCLowThresholdPercent'],k['evictionHard'])"
```
Manual prune: `ssh … 'sudo crictl rmi --prune'` (run it twice — the first pass times out on
some layers and finishes asynchronously; `overlayfs` shrinks a minute later).
Baseline after cleanup (2026-09-06): **nodefs 9.1/74.8 GiB, imagefs 3.5 GiB, 19 images**
(before: 58.2/74.8 GiB, imagefs 29.1 GiB). The `NodeDiskPressure` alert (§Observability)
fires below 15 % free.

### Observability (mezo-ibxy)

VictoriaMetrics k8s-stack (`monitoring` namespace, [ADR 0037](../decisions/0037-observability-stack-victoriametrics.md)):
`vmsingle-vm` (metrics, :8428), `vlsingle-vm` (logs, :9428), `vmagent-vm` (:8429, metrics scrape),
`vlagent` (log shipping), `vmalert-vm` (:8080, metric rules) + a second VMAlert `logs`
(LogsQL rules, `k8s/monitoring/vmalert-logs.yaml`), `vmalertmanager-vm` (:9093), `vm-grafana`.

Host-side pieces (NOT in git, re-apply on a rebuild): `/etc/rancher/k3s/config.yaml` kubelet
GC args (see *Disk & image GC*) and `/var/lib/rancher/k3s/server/manifests/traefik-config.yaml`
(HelmChartConfig turning on Traefik's Prometheus port 9100):

```yaml
apiVersion: helm.cattle.io/v1
kind: HelmChartConfig
metadata:
  name: traefik
  namespace: kube-system
spec:
  valuesContent: |-
    metrics:
      prometheus:
        entryPoint: metrics
        addRoutersLabels: true
        addServicesLabels: true
        addEntryPointsLabels: true
    ports:
      metrics:
        port: 9100
        expose:
          default: false
```

**Merge/branch note:** The `monitoring` Application is hand-applied and its values source
tracks a git ref. After any branch work on `k8s/monitoring/values.yaml`: merge to main, then
`kubectl apply -f argocd/monitoring-application.yaml` and confirm `kubectl get app monitoring -n
argocd` is Synced/Healthy **before** deleting the branch — otherwise repo-server cannot resolve
the ref and the stack becomes unmanaged.

**Check scrape targets:**
```bash
kubectl port-forward -n monitoring svc/vmagent-vm 8429:8429
# open http://localhost:8429/targets
```

**Check alert rules:**
```bash
kubectl port-forward -n monitoring svc/vmalert-vm 8080:8080
curl -s http://localhost:8080/api/v1/rules | jq .
```

**Daily health report (mezo-r36n9.385):** `scripts/napi-jelentes/` builds the 09:00 „Napi állapot” PDF from
read-only DB queries and LogsQL through the service proxy
(`kubectl get --raw /api/v1/namespaces/monitoring/services/vlsingle-vm:9428/proxy/select/logsql/query?query=…`) —
handy for ad-hoc LogsQL without a port-forward. See its README.

**Query logs (Grafana Explore, datasource "VictoriaLogs (DS)"):** vlagent ships the ECS
JSON body as `_msg`, so every LogsQL query needs `| unpack_json` before filtering on a JSON
field, e.g.:
```
kubernetes.container_name:backend | unpack_json | filter log.level:ERROR
```

**Silence an alert (Alertmanager UI):**
```bash
kubectl port-forward -n monitoring svc/vmalertmanager-vm 9093:9093
# open http://localhost:9093 → Silences → New Silence
```

**Rotate/enable the Telegram token:** `alertmanager-config` currently seals a `blackhole`
receiver — no alert has ever left the cluster. To wire real delivery: create a bot with
@BotFather, get the chat id, fill `bot_token`/`chat_id` into a copy of
`k8s/monitoring/secret.example-alertmanager.yaml`, then
```bash
kubectl create secret generic alertmanager-config -n monitoring \
  --from-file=alertmanager.yaml=<filled-in-file> --dry-run=client -o yaml \
  | kubeseal --controller-name sealed-secrets-controller --controller-namespace kube-system \
      --format yaml > k8s/monitoring/sealedsecret-alertmanager.yaml
git add k8s/monitoring/sealedsecret-alertmanager.yaml && git commit && git push   # ArgoCD applies it
```

**Memory budget:** `kubectl top pods -n monitoring` — expected ≤ 1.3 GiB total across the stack
(see the per-component limits in `k8s/monitoring/values.yaml`).

See also *Disk & image GC* above — the `NodeDiskPressure` alert is fed by this stack.

### Memory health (Atlas 5.1, `mezo-r36n9.485.16`)

The server checks Atlas's memory every hour (`MemoryHealthService`, switch `MEZO_ATLAS_MEMORY_HEALTH`) and stores the
verdict in `memory_health_check` (keys and numbers, never text). **The alert that leaves the cluster** is
`.github/workflows/memory-watch.yml`: every hour (an open alert is reminded at most every six hours) it asks `GET /api/companion/memory/health/status` and opens one
`memory-health` GitHub issue when the check is red, older than three hours, or the server does not answer; the next
good answer closes it. The repository is public: the script posts signal keys only.

**Who starts it** (`mezo-r36n9.485.45`). GitHub's scheduler does not start this repository's schedules reliably: the
hourly cron did not fire once in its first eleven hours (2026-12-27) and the weekly `ghcr-retention` starts 5 to 15
hours late. So the admin Mac dispatches the workflow every hour at :37: launchd agent `com.mezo.memory-watch` →
`~/.local/share/mezo-memory-watch/memory-watch-dispatch.sh` (a copy of `scripts/memory-watch-dispatch.sh`; it skips
the slot when any run started in the last 50 minutes, and runs on wake when the Mac slept). The check itself still
runs on GitHub, so the alert is opened by the workflow's bot and reaches the owner as a notification. The workflow's
own cron stays as the second line for the days the Mac is off. Install on a new Mac, and again after the script
changes: `scripts/install-memory-watch-agent.sh` (needs `gh` signed in). Check: `launchctl print
gui/$(id -u)/com.mezo.memory-watch`, log `/tmp/com.mezo.memory-watch.log`, and
`gh run list --workflow memory-watch.yml --limit 5` must show a run in the last two hours while the Mac is awake.
Remove: `launchctl bootout gui/$(id -u)/com.mezo.memory-watch` and delete its plist in `~/Library/LaunchAgents/`.

```bash
# the last checks (status, canary, which signals fired)
kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -c "select checked_at, status, canary_ok, canary_ms, fallbacks,
  (select string_agg(x->>'key', ',') from jsonb_array_elements(signals) x where (x->>'fired')::boolean) fired
  from memory_health_check order by checked_at desc limit 12"
# rehearse the alert path without a fault (prints what it would do)
gh workflow run memory-watch.yml -f dry_run=true -f simulate=red
```

| Signal | Level | What it means | First thing to do |
|---|---|---|---|
| `embed_canary` | red | two hourly test embeddings in a row got no answer from the embedding provider | `llm_log_history` where `feature='memory_health'`: read `error_code` / `error_class`; check the provider key and billing (this is the 2026-10-21 outage) |
| `embed_errors` | red | 3+ real embedding calls failed in 24 h and none succeeded since; on a quiet day it ends once the probe answered twice in a row and the last failure is over 2 h old (what the failures lost stays red as `vectors_missing` / `writes_lost`) | the same rows for `feature in ('embed_memory','companion_recall')` |
| `vectors_missing` | red | an active memory older than 2 h has no ready vector of the served generation | `MemoryReembeddingJob` (hourly, `MEZO_MEMORY_REEMBEDDING_ENABLED`) should fill it; if not, look at its log |
| `writes_lost` | red | a chat turn or daily summary older than 26 h has no `memory_item`; a turn the writer never remembers (deleted conversation, „ne jegyezd meg”, learning pause, empty answer: the shared `MemorySourceVisibilitySql` rule) is not counted | the nightly self-heal in `DailySummaryJob` did not repair it: read the backend log around the turn for `MemoryProjectionListener` |
| `jobs_dead` | red | a `memory_job` was abandoned (7 days) or is unfinished after 3 h | `select kind, status, attempts, last_error from memory_job where status <> 'done'`; `MemoryJobRecoveryJob` must be running |
| `background_silent` | red | no `memory_synthesis_state` row was written for 48 h | the nightly synthesis (01:20) did not run: backend log, `MEZO_ATLAS_SYNTHESIS` |
| `generation_mismatch` | red | `MEZO_MEMORY_EMBEDDING_VERSION` is not the generation the thresholds were measured on | an embedding model change: re-measure (`AtlasVectorRecorderIT` + `AtlasThresholdsTest`), then set `mezo.companion.memory-health.measured-embedding-version` |
| `retrieval_partial` | yellow | over 20 % of 10+ recalls in 7 days lost a retriever | `memory_retrieval_run.retriever_trace` shows which one timed out; the budget is 200 ms where someone waits (chat, similar days), 2 s elsewhere, also for the same searches while Atlas writes a message of its own (`MEZO_MEMORY_BACKGROUND_RETRIEVER_TIMEOUT_MS`). `lexical` in the chat: `MEZO_ATLAS_BOUNDED_WORD_SEARCH` keeps its cost fixed (`mezo-r36n9.485.50`) |
| `retrieval_fallback` | yellow | a chat recall failed and the answer used the facts only | backend log: „Unified memory retrieval failed” |
| `recall_embed_slow` | yellow | the question's embedding after a 5-minute pause has a 7-day p50 above 500 ms; only recalls someone waits for (background ones log `recall_embed_background`) | the warm-up of 4.4 (`RecallWarmUp`) is not reaching the provider in time |
| `used_share` | yellow | under 5 % of the memories shown to 10+ checked answers were used (30 days) | recall quality: compare with the eval rows before changing anything |
| `attribution_failed` | yellow | over 20 % of the „which memory did the answer use” checks failed | `ai_message.recalled_memories->>'attribution'`, `AnswerAttribution` log |
| `unlabelled` | yellow | 5+ memories older than 2 h have no sensitivity label | the labeller (`MemoryLabeller`, on the job-recovery tick) |
| `long_conversation` | yellow | a conversation reached 60 messages or 70 000 characters | the trigger of the deferred compaction slice `mezo-r36n9.485.14`: plan it |
| `quiet` | info | days since the last chat question | nothing: quiet is not a fault |

**The token.** `MEZO_MEMORY_HEALTH_TOKEN` lives in the SealedSecret `mezo-memory-health`
(`k8s/backend/sealedsecret-memory-health.yaml`) and in the repository secret `MEMORY_HEALTH_TOKEN`. To rotate: generate a
new value, seal it into that file, `gh secret set MEMORY_HEALTH_TOKEN`, push; the watcher's next run must be green.
The limits of the rules are constants in `MemoryHealthRules`; the cluster's own rules `MemoryHealthRed` and
`MemoryHealthSilent` deliver only once alertmanager has a receiver (above).

### Deploy a manifest change (the normal path)
Edit a file under `k8s/`, then:
```bash
git add k8s/... && git commit -m "..." && git push
# ArgoCD picks it up automatically (within ~3 min, or refresh in the UI for instant)
```
Do **not** `kubectl apply` for things under `k8s/` — ArgoCD owns them (selfHeal reverts drift).

### Ship a new image version
```bash
# backend
cd backend && ./mvnw -B clean package -DskipTests
docker buildx build --platform linux/amd64 -t ghcr.io/mrkuhne/mezo-backend:0.0.2 backend --push
# then bump the image tag in k8s/backend/deployment.yaml and:
git commit -am "deploy backend 0.0.2" && git push     # ArgoCD rolls it out
```
GHCR login if needed: `gh auth token | docker login ghcr.io -u mrkuhne --password-stdin`.

**Since `mezo-qw37` S1 (multi-user accounts):** the frontend build no longer bakes in owner credentials — `VITE_OWNER_EMAIL`/`VITE_OWNER_PASSWORD` are gone. The owner (and every other account) authenticates through the app's own login screen at runtime. What matters at deploy time instead: `MEZO_AUTH_STRICT=true` is set on the backend Deployment, which means the pod **refuses to start** unless `MEZO_OWNER_PASSWORD` and `MEZO_JWT_SECRET` are both set to real, non-default values in the `mezo-app` Secret — see [`_platform-auth-security.md`](../features/_platform-auth-security.md) §4/§9 and the Secrets table below. If you see the backend pod crash-looping right after a rebuild, check `kubectl logs -n mezo deploy/backend` for `AuthStartupGuard`'s `INTERNAL_ERROR` first — it names the offending key.
Always build `--platform linux/amd64` (Mac is arm64, the server is amd64).

### Scale a service
Edit `replicas` in `k8s/<svc>/deployment.yaml`, commit, push.

### Restart a workload
```bash
kubectl rollout restart deployment/backend -n mezo
```

### Add or rotate a secret (Sealed Secrets)
See [k8s/README.md](../../k8s/README.md) → "Secrets". In short: `kubectl create secret ...
--dry-run=client -o yaml | kubeseal ... > k8s/.../sealedsecret.yaml`, commit, push.

### Inspect the database
Open pgAdmin (URL above) → server "mezo (k8s)" → Databases → mezo → Schemas → public → Tables.
Or directly: `kubectl exec -n mezo postgres-0 -it -- psql -U mezo -d mezo`.

---

## 5. Troubleshooting

| Symptom | Check |
|---|---|
| App 5xx / down | `kubectl get pods -n mezo`; `kubectl logs -n mezo deploy/backend` |
| Pod `CrashLoopBackOff` | `kubectl logs` + `kubectl describe pod` (look at events + last log lines) |
| Pod `ImagePullBackOff` | `ghcr-pull` secret valid? GHCR token expired? re-seal/rotate |
| Public HTTPS cert problems | `kubectl get certificate -n mezo`; `kubectl logs -n cert-manager deploy/cert-manager` |
| Can't reach `*.ts.net` admin URLs | Tailscale running on your device? `kubectl get pods -n tailscale`; `kubectl logs -n tailscale deploy/operator` |
| ArgoCD shows OutOfSync/Degraded | open ArgoCD UI; `kubectl get application mezo -n argocd -o yaml`; hard-refresh |
| Sealed secret not applying | `kubectl get sealedsecret -n mezo` (STATUS column); controller logs in kube-system |
| DB connection errors from backend | `SPRING_DATASOURCE_URL` points to `postgres:5432`; `kubectl exec postgres-0 -- pg_isready` |
| Memory not learning from chats (Atlas `durable-jobs` on) | stuck jobs: `kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -c "select kind, status, attempts, last_error, count(*) from memory_job where status <> 'done' group by 1,2,3,4"` — `abandoned` = 5 failed attempts (backend log line "Memory job … abandoned"); `pending` older than a few minutes = the recovery sweep is not running |
| A day's summary looks out of date (Atlas `background-synthesis` on) | what the last night did: backend log lines "Summary refresh for user … written, … rewritten, … stocked, … retired" and "Ended-fact sweep"; the ledger: `kubectl exec -n mezo postgres-0 -- psql -U mezo -d mezo -c "select step, count(*), max(done_at) from memory_synthesis_state group by 1"`; days still without a digest: `... -c "select count(*) from daily_summary where input_digest is null and not is_deleted"`. At most 5 older days are rewritten a night; the rest follow on the next nights |
| Telegram alert "BackendDown" | `kubectl get pods -n mezo`; management port probe: `kubectl exec deploy/backend -- wget -qO- localhost:8081/actuator/health` |
| No data in Grafana | vmagent targets page; `kubectl get vmservicescrape -A`; operator logs `kubectl logs -n monitoring deploy/vm-victoria-metrics-operator` |
| `monitoring` app OutOfSync on CRDs | must be ServerSideApply (never Replace); hard-refresh the app |

---

## 6. Backups & disaster recovery

**Recoverable from git** (`k8s/` + `argocd/`): all manifests and the *encrypted* secrets.
A fresh cluster can be rebuilt by re-bootstrapping ArgoCD pointed at this repo.

**NOT in git — must be backed up / re-createable:**
- **Postgres data** — ✅ **automated since 2026-07-05** (`mezo-osj`, [ADR 0009](../decisions/0009-postgres-backup-cronjob-plus-mac-pull.md)), two independent layers:
  1. **On-cluster:** the `postgres-backup` CronJob (`k8s/postgres/backup-cronjob.yaml`) runs
     nightly at 03:30 (Europe/Budapest): `pg_dump -Fc` onto the dedicated `postgres-backup`
     PVC, 14-day rotation. Check it: `kubectl get cronjob,job -n mezo`; list dumps:
     `kubectl exec -n mezo postgres-0 -- ls /backups` won't work (separate PVC) — instead
     read the last Job's log: `kubectl logs -n mezo job/<newest postgres-backup-...>`.
     Manual run: `kubectl create job -n mezo --from=cronjob/postgres-backup pg-backup-manual`.
  2. **Offsite (admin Mac):** `scripts/backup-live-db.sh` (launchd agent
     `com.mezo.db-backup`, hourly at :15 until that day's dump exists, runs on wake if the Mac
     slept through it; `mezo-b4s1y`) streams a
     fresh dump over Tailscale into `~/MrKuhne/mezo-live-backups/` (30-copy rotation) and
     refreshes the sealed-secrets sealing-key export. Log: `/tmp/com.mezo.db-backup.log`.
     **The agent lives on one Mac, not in the cluster:** on a new admin Mac, and after every
     change to `backup-live-db.sh`, run `scripts/install-db-backup-agent.sh` (it copies the
     script to `~/.local/share/mezo-backup/`, writes the plist and loads it). Check it:
     `launchctl print gui/$(id -u)/com.mezo.db-backup`. It was missing from 2026-07-13 to
     2026-12-25 after a machine change (`mezo-m3kd5`).
     **The dump is checksum-verified:** a plain `kubectl exec ... > file` silently drops the end
     of a large stream when the remote command exits (exit code 0), so the pod sends the SHA-256
     of what it wrote and waits until this side has the same bytes; three attempts, then `FAIL`.
     The nightly maintenance task on the Mac (`atlas-ejszakai`) rehearses a restore of the newest
     dump and fails when it is older than 48 h.
  **Restore** (custom-format dump): copy a dump into the pod and
  `kubectl exec -i -n mezo postgres-0 -- pg_restore -U mezo -d mezo --clean --if-exists < mezo-<date>.dump`
  (or `createdb` a fresh target first). Plain-SQL era dumps (pre-2026-07-05) restore with `psql`.

**Postgres image-swap note (2026-07-03, companion V2.1):** the StatefulSet image moved
`postgres:16` → `pgvector/pgvector:pg16` (same PG16 major — the PVC data is reused as-is; only
the extension binaries are new). The pgvector image's glibc is older than the previous image's,
so Postgres warned about a **collation version mismatch**; fixed once with
`ALTER DATABASE mezo REFRESH COLLATION VERSION;` + `REINDEX DATABASE mezo;` (and the same
`REFRESH` on `postgres`/`template1`). Repeat those two commands if the image lineage ever
changes again and the warning reappears.
- **Sealed-secrets sealing key** — `kubectl get secret -n kube-system -l sealedsecrets.bitnami.com/sealed-secrets-key -o yaml`.
  Back this up, or old SealedSecrets become undecryptable after a cluster rebuild.
- **Tailscale OAuth client** — revocable/re-creatable in the Tailscale admin console.
- **GHCR images** — rebuildable from source.

**Rebuild outline:** new VPS → harden + Tailscale (step 0) → k3s (step 1) → install
sealed-secrets controller + restore its key → cert-manager + ArgoCD + Tailscale operator
→ apply `argocd/application.yaml` → apply `argocd/monitoring-application.yaml` →
re-create host files (kubelet GC, Traefik HelmChartConfig) → ArgoCD reconciles everything →
restore Postgres dump.

---

## 7. Costs

| Item | Cost |
|---|---|
| Hetzner CX33 VPS | ~EUR 8.46 / month |
| k3s, ArgoCD, cert-manager, sealed-secrets, Tailscale (≤100 devices), GHCR | free |
| Domain | none (using sslip.io + *.ts.net) |
