# Atlas digital twin — integration note

## Contract name
Atlas twin (`AtlasTwin`, tag `AtlasTwin`, fragment `api/feature/atlas/atlas-twin.yml`). It is the owner's transparent view of **what Atlas knows and assumes** about him. It is a read model over the stores that already exist (facts, person facts, people, patterns, experiments, memories, measured baselines, character claims, capacity patterns, the settings texts). It is never a simulation and never a validated prediction; every response carries a `disclaimer` and the client must show it where the twin is shown.

## Schema version
`schemaVersion: 1` on `AtlasTwin`. Additive changes keep the number.

## Where it is served
- `GET /api/atlas/twin?category=&q=&limit=&offset=` — the overview (`limit` 1..200, default 50).
- `GET /api/atlas/twin/nodes/{kind}/{id}` — one node with evidence, usage, history and related nodes.
- `POST /api/atlas/twin/nodes/{kind}/{id}/confirm`, `/reject` (optional body `{reason}`), `/correct` (body `{text}`) — answer a node; returns the node as the owning store now holds it.
- `DELETE /api/atlas/twin/nodes/{kind}/{id}` — 204.
- `GET | PUT /api/atlas/twin/data-use` — which data domains Atlas may use; PUT changes only the named domains.

`{kind}` is the text before the colon of a node id (`fact`, `pattern`, `memory`, `person`, `experiment`, `metric`, `claim`, `capacity`, `preference`); `{id}` the rest.

## Types
`AtlasTwin`, `AtlasTwinCategorySummary`, `AtlasTwinNode`, `AtlasTwinEdge`, `AtlasTwinNodeDetail`, `AtlasTwinEvidenceItem`, `AtlasTwinUsage`, `AtlasTwinHistoryItem`, `AtlasTwinRelated`, `AtlasTwinRejectRequest`, `AtlasTwinCorrectRequest`, `AtlasTwinDataUse`, `AtlasTwinDataUseDomain`, `AtlasTwinDataUseUpdate`; shared with the core: `AtlasProvenance`, `AtlasUncertainty`, `AtlasEvidenceRef`.

Every node has exactly one `category`: `stated_fact`, `measured`, `preference`, `computed`, `hypothesis`, `statistical_observation`, `confirmed_insight`, `retired`. A retired node carries `retiredReason` (the stored reason, never invented). `allowedActions` lists exactly the actions that will succeed; any other action answers 409 `ATLAS_TWIN_ACTION_UNSUPPORTED`. `revocable` is true when the node can be deleted or rejected. Absent data stays absent: no `confidence`, `uncertainty.coverage`, `validUntil` or `updatedAt` is made up. `provenance.confidence` is only ever a stored number; where a store keeps a word (person facts) it is `confidenceLevel`.

**Preference classifier.** A fact belongs to `preference` when its text states a taste or habit of liking (hu/en markers such as "szereti", "kedveli", "imád", "likes", "prefers", "favourite"); everything else the owner stated is `stated_fact`. The rule is plain text-marker matching in `PreferenceClassifier`, deterministic and model-free. Person facts of kind preference are preferences too.

**Reject reason.** No store keeps a free-text reject reason. The `reason` is validated (at most 300 characters, else 400 `ATLAS_TWIN_TEXT_INVALID`) and passed on only where a store takes one; otherwise it is dropped. Do not promise the owner that the reason is remembered.

**Data use.** `GET data-use` lists the domains (sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents) with `allowed` and `affects` (the Atlas capabilities that read the domain, e.g. `twin`). A switched-off domain hides the nodes that came from it: they are not listed, not counted, and a direct read answers 404. The summary says so per category: `withheld: true` and `withheldDomains`. Unknown domain: 400 `ATLAS_DATA_USE_DOMAIN_UNKNOWN`, nothing changes.

**Known limitation.** The data-use switches reach the twin and the Atlas features built on the core service. They do **not** yet reach the existing chat context assembly (the older companion path); that path was deliberately left untouched. Do not tell the owner that switching a domain off removes it from every chat answer.

### Added during integration

- **Personal experiments are twin items.** Every experiment of the Atlas experiment store is a read-only
  `experiment:<uuid>` node (no allowed actions; its actions live on the experiment endpoints): running → `hypothesis`,
  completed → `statistical_observation`, completed with decision `keep` → `confirmed_insight`, aborted or dropped →
  `retired`. Its evidence references are the experiment itself and, when it tested a discovery, `pattern:<uuid>`. The
  list carries no verdict sentence; the node detail does.
- **A twin item as an answer block.** Block request kind `twin_node` with `{ kind, id }` returns one `insight` block
  (basis `stated`, `measured`, `statistical` or `model_text` from the item's provenance) with the item's evidence.
  Refusals: `missing_reference`, `not_found` (unknown, another owner's, or a switched-off data domain), `retired`,
  `no_data`.

## Example responses
Fixtures in `api/fixtures/atlas/twin/`: `twin-overview.json`, `node-detail-hypothesis.json`, `node-detail-measured.json`, `node-detail-retired.json`, `data-use.json`, `twin-domain-withheld.json`.

## Mock fixtures
The same six files; `AtlasTwinFixturesTest` deserialises each strictly into the generated DTOs, so they cannot drift from the contract. Text in them is marked "például" (invented).

## Loading state
Show the last cached overview at once and refresh behind it. A node detail loads on open; evidence and usage may be empty lists while it loads.

## Error state
401 not signed in. 404 the node does not exist for this owner (or its domain is switched off). 409 action not allowed for this node. 400 invalid input (unknown category, paging out of range, text empty or too long, unknown data-use domain). Errors use the standard `requestError` body with the code named above.

## Empty state
A new owner gets `nodes: []`, `total: 0` and eight summary entries with count 0. Show what Atlas learns from and invite logging; never show example nodes as if they were his.

## Permission state
A category with `withheld: true` means the owner switched a domain off; say which one (`withheldDomains`) and link to the data-use settings. A withheld node cannot be opened.

## Offline / fallback state
Read-only from cache. The four actions and the data-use change need the network; do not queue them silently, because the node may have changed meanwhile.

## Compatibility rules
Unknown `category`, `kind`, `origin`, `relation` or `sourceStore` values must be shown generically, not crash. New categories and fields are additive. Node ids are stable and may be stored as references.

## Security requirements
Everything is per owner; another owner's node is always 404. Actions go through the owning feature's service and keep its rules (for example a forgotten fact is also vetoed so it is not learned again). No model call is made by the twin. No personal values in logs.

## UX integration suggestion
Group by category with the summary as tabs; show provenance source and confirmation as plain words, uncertainty as a level with its reasons, retired items in a separate quiet list with their reason. Offer exactly the actions in `allowedActions`. Make the data-use list reachable from the twin header.
