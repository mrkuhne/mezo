# W3 — Digital twin (what Atlas knows, assumes and measured)

Read [`README.md`](README.md) first. Audit: `audit/B-personal-intelligence.md` (all of it; §5.1 and §5.2 are your
map). Architecture §4.5. Branch `feat/atlas-w3-twin`. Switch `ATLAS_TWIN_SWITCH`.

## Goal
One transparent, explorable read model over the **existing** knowledge stores, with the owner's controls routed to
the services that own each item. No new knowledge store. It is presented as "what Atlas knows and assumes about you",
never as a simulation of the body or a validated prediction.

## You own
`feature/atlas/twin/**` (+ tests), `api/feature/atlas/atlas-twin.yml`, `api/fixtures/atlas/twin/`,
`contracts/twin.md`.

## 1. The read model
An assembler service (not a table) that maps every item to an `AtlasTwinNode`:
`{ id, kind, category, label, detail?, provenance (AtlasProvenance), uncertainty?, evidenceRefs[], revocable,
allowedActions[], sourceStore, updatedAt? }` where
- `id` = the evidence-ref id of the item (`fact:<uuid>`, `pattern:<uuid>`, `memory:<uuid>`, `person:<uuid>`,
  `experiment:<uuid>`, `metric:<KEY>` for a measured baseline) — the same ids discoveries, blocks and reviews use;
- `category` separates what the brief demands — exactly one of: `stated_fact`, `measured`, `preference`, `computed`,
  `hypothesis`, `statistical_observation`, `confirmed_insight`, `retired`;
- `provenance.source` follows the common vocabulary; fill `createdAt`, `updatedAt`, `validUntil`, `confidence`,
  `confirmation` **only from fields the store really has** (the audit's field matrix says which; absent stays absent —
  never invent a confidence);
- `allowedActions` ⊆ `confirm, reject, correct, delete` and lists only what the owning store supports today;
  `revocable` is true only when `delete` or `reject` is really possible.

Sources to assemble (see audit §5.1 for tables, services and status vocabularies): stated facts and preferences
(`knowledge_fact`, person facts, companion preferences); measured baselines (a compact set of `MetricKey`s with the
owner's own 28-day baseline from `MetricSeriesService` + `AtlasStats.baseline`, sample size and coverage);
computed traits (capacity patterns, flags); hypotheses and statistical observations (`pattern` by kind and status,
with r / n / p where stored); confirmed insights (`pattern` confirmed, promoted facts, active claims); retired items
(each store's rejected / muted / superseded / archived states, with the stored reason); people; memory items.
Edges: the existing `knowledge_edge` rows (kind, weight, evidence, last reinforced) through `GraphService`, plus
derived links that already exist as columns (pattern → promoted fact, experiment → source pattern, fact → person).
An item the owner hid or deleted in its store never reappears.

Honour `AtlasDataUseService`: a category whose domain is switched off is listed as `{ category, withheld: true }`
in the summary and its nodes are not returned.

## 2. Endpoints (tag `AtlasTwin`)
- `GET /api/atlas/twin?category=&q=&limit=&offset=` → `AtlasTwin { schemaVersion, disclaimer, summary[] (count per
  category, withheld flag), nodes[], edges[], generatedAt }`. `disclaimer` is the fixed bilingual sentence that this is
  Atlas's working picture built from the owner's logs and statements, not a medical model.
- `GET /api/atlas/twin/nodes/{kind}/{id}` → `AtlasTwinNodeDetail { node, evidence[] (what it rests on: source
  record, date, quote or numbers — reuse the existing evidence read path, `ObservationEvidenceItem` re-read at read
  time), usage? (where it reached a prompt, when the store records it), history[] (status changes the store keeps),
  related[] }` — this is the answer to "where does this conclusion come from".
- `POST /api/atlas/twin/nodes/{kind}/{id}/confirm`, `…/reject` (optional `reason`), `…/correct` (body `{ text }`),
  `DELETE /api/atlas/twin/nodes/{kind}/{id}` → the updated node (or 204 for delete). Each calls the owning service's
  existing method (fact edit / mute / delete, pattern decision, memory deletion, person-fact edit …). An action the
  store does not support → 409 with a message code; a foreign or missing item → 404. Deleting a memory item must
  remove it from retrieval the way the store's own deletion does (do not bypass its service).
- `GET | PUT /api/atlas/twin/data-use` → `{ domains: [{ domain, label, allowed, affects[] }] }` over
  `AtlasDataUseService` (`affects` = which capabilities read that domain). Switching a domain off is honoured by the
  typed answers, discoveries, experiments and reviews; document in `contracts/twin.md` what it does **not** yet
  reach (the existing chat context assembly — report this as a known limitation, do not edit the chat path).

## 3. Fixtures (`api/fixtures/atlas/twin/`)
`twin-overview.json` (all eight categories present), `node-detail-hypothesis.json`, `node-detail-measured.json`,
`node-detail-retired.json`, `data-use.json`, `twin-domain-withheld.json`.

## 4. Tests (prefix `AtlasTwin`)
- Assembler IT with populators for each store: every category appears with the right provenance; absent fields stay
  absent; retired items carry their reason; a soft-deleted item is not listed; edges only between listed nodes.
- Each action per kind: confirm / reject / correct / delete change the **owning** store (assert through that store's
  own read), unsupported action 409, the node's `allowedActions` matches what really works (parameterised: every
  advertised action succeeds, every non-advertised one is 409).
- Evidence detail for a pattern, a fact from chat, a promoted insight.
- Data-use round trip; a withheld domain hides its nodes; unknown domain 400.
- 401 and B-user 404 on every endpoint; B-user can never read or change A's node by id.
- Wider run: `-Dtest='*Pattern*IT,*KnowledgeFact*IT,*Graph*IT,*Memory*IT,*People*IT'` (you call into them).

## Lead notes after the first read-through (2026-12-13)
- **Removing a memory:** the lead added `MemoryItemFeedbackService.suppress(UUID userId, UUID memoryItemId)` (public,
  transactional; suppresses every chunk of the same source and stamps it as the user's decision; foreign or missing
  id → 404). Use it for the delete of a `memory:` node — do not repeat that logic.
- Stored fact categories are only `train | fuel | health | life`: the `preference` node category is **derived** by a
  small classifier in your package (document its rule in `contracts/twin.md`).
- `knowledge_fact` has no `updated_at` and no confidence; `person_fact.confidence` is `low | medium | high` — expose
  what exists (a level word), never invent a number.
- None of the owning stores keeps a free-text reject reason: validate the optional `reason`, pass it on where the
  store's own method takes one, otherwise drop it and say so in `contracts/twin.md`.
- `ProactiveExperimentService.decide` only handles `proposed` rows; graph nodes are keyed by `source_kind` of
  `pattern`, `knowledge_fact` or `person` — map edge ends back to twin ids through that.
- This workstream needs no new table (no Liquibase, `ResetDatabase` or populator change) unless you find a real need.
