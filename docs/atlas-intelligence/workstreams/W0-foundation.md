# W0 — Foundation (`feature/atlas/core`)

Program: bd `mezo-r36n9.420`. Read first: [`../ATLAS-INTELLIGENCE-ARCHITECTURE.md`](../ATLAS-INTELLIGENCE-ARCHITECTURE.md)
(§1–§3, §5), [`../audit/A-ai-platform.md`](../audit/A-ai-platform.md) §4–§6, and the house standards in
`docs/references/` (`java_package_structure`, `spring_patterns`, `configuration_conventions`, `error_handling`,
`liquibase_conventions`, `testing_standards`, `integration_test_framework`, `api_contract_conventions`,
`security_conventions`). They are mandatory.

## Goal
The shared building blocks every other Atlas workstream uses. Seven workstreams start from your commit, so the
signatures below are a contract: implement them exactly; add what you need *around* them, do not rename them.

## You own
- `backend/src/main/java/io/mrkuhne/mezo/feature/atlas/core/**` and its tests under `backend/src/test/java/.../feature/atlas/core/**`
- `api/feature/atlas/atlas-common.yml` (add the paths and schemas listed below; keep the existing schemas unchanged)
- the atlas block of `backend/src/main/resources/application.yml`, `FeaturesConfiguration`, the Liquibase master entry,
  `ResetDatabase`, `src/test/resources/application.properties` (atlas lines only), message keys for your error codes
- one small addition to `FakeCompanionLlm` (the `[fake-atlas:` sentinel below)

Do not touch: anything under `ios/`, `docs/superpowers/research/boop-arculat/`, `feature/chataction/**`,
`TurnPlanner`, `ConversationTurnService`, or any other existing feature's behaviour. Do not regenerate
`docs/CODEMAP.md` (the lead does).

## Package layout (ArchUnit enforces stereotype packages)
```
feature/atlas/core/
  config/      AtlasProperties, AtlasTaskClass, AtlasTier
  evidence/    EvidenceRefs, EvidenceBag
  stats/       AtlasStats, Baseline, UncertaintyRules
  block/       AtlasBlockRequest, AtlasBlockResult, AtlasResolveContext, AtlasBlockResolver,
               AtlasBlockPayloads, AtlasComposition
  text/        UntrustedContent, AtlasTextGuard
  inference/   AtlasInferenceRequest, AtlasInferenceResult, AtlasInferenceStats
  service/     AtlasBlockComposer, AtlasBlockValidator, AtlasInference, AtlasEventService,
               AtlasPreferenceService, AtlasDataUseService, AtlasLanguage
  entity/      AtlasEventEntity, AtlasPreferenceEntity
  repository/  AtlasEventRepository, AtlasPreferenceRepository
  controller/  AtlasCoreController (implements the generated AtlasCoreApi)
  listener/    AtlasEventListener
```

## 1. Switches and properties
`FeaturesConfiguration` constants (key = `mezo.feature.<name>.enabled`), all declared in `application.yml` with a comment:

| Constant | Key name | yml default |
|---|---|---|
| `ATLAS_CORE_SWITCH` | `atlas-core` | true |
| `ATLAS_VIEW_SWITCH` | `atlas-view` | true |
| `ATLAS_LIVING_SWITCH` | `atlas-living` | true |
| `ATLAS_DASHBOARD_SWITCH` | `atlas-dashboard` | true |
| `ATLAS_INTERACTION_SWITCH` | `atlas-interaction` | true |
| `ATLAS_TWIN_SWITCH` | `atlas-twin` | true |
| `ATLAS_DISCOVERY_SWITCH` | `atlas-discovery` | true |
| `ATLAS_EXPERIMENT_SWITCH` | `atlas-experiment` | true |
| `ATLAS_AGENT_PLAN_SWITCH` | `atlas-agent-plan` | true |
| `ATLAS_SAFETY_GUARD_SWITCH` | `atlas-safety-guard` | true |
| `ATLAS_IMPORT_SWITCH` | `atlas-import` | false (makes model calls) |
| `ATLAS_MOVEMENT_SWITCH` | `atlas-movement` | false (makes model calls, privacy) |
| `ATLAS_REVIEW_SWITCH` | `atlas-review` | true |
| `ATLAS_NARRATION_SWITCH` | `atlas-narration` | false (model-written wording for reviews and discoveries) |

In `src/test/resources/application.properties` set **all** of them to `true` so atlas ITs share the default context.

`AtlasProperties` (`@Validated` record, prefix `mezo.atlas`) with nested records; every key commented in the yml and
given one empty, commented sub-block per capability (`view:`, `living:`, `dashboard:`, `interaction:`, `twin:`,
`discovery:`, `experiment:`, `agent:`, `safety:`, `vision:`, `review:`) so later workstreams add keys in their own
region. Core keys:
```yaml
mezo:
  atlas:
    routing:
      tiers: { EXTRACTION: CHEAP, CLASSIFICATION: CHEAP, INTENT_ROUTING: CHEAP, STRUCTURED_PARSING: CHEAP,
               SUMMARIZATION: CHEAP, MULTIMODAL: CHEAP, COMPLEX_REASONING: SMART, AGENT_PLANNING: SMART,
               LONG_CONTEXT: SMART, PERSONAL_SYNTHESIS: SMART }
    inference:
      max-repair-attempts: 1        # one repair lap after a malformed or invalid structured answer
      max-response-chars: 60000     # a longer raw answer is rejected unparsed
    uncertainty:
      min-sample: 8                 # below this many observations the level is "insufficient"
      low-coverage: 0.5             # below this share of days with data the level is at least "high"
      solid-sample: 21              # at or above this (and coverage >= solid-coverage) the level is "low"
      solid-coverage: 0.8
    blocks:
      max-per-response: 12
      max-text-chars: 1200
    events:
      max-page: 100
```
Each workstream owns its own `<Capability>Properties` record (prefix `mezo.atlas.<capability>`) in its own package;
`AtlasProperties` holds only the core keys above.

## 2. Evidence
```java
public final class EvidenceRefs {              // builds the generated api.dto.AtlasEvidenceRef
    public static AtlasEvidenceRef metric(MetricKey key, LocalDate from, LocalDate to, String label);   // id metric:<KEY>:<from>..<to>
    public static AtlasEvidenceRef measurement(String kind, UUID id, String label);                     // id measurement:<kind>:<uuid>
    public static AtlasEvidenceRef pattern(UUID id, String label);
    public static AtlasEvidenceRef experiment(UUID id, String label);
    public static AtlasEvidenceRef memory(UUID id, String label);
    public static AtlasEvidenceRef fact(UUID id, String label);
    public static AtlasEvidenceRef person(UUID id, String label);
    public static AtlasEvidenceRef review(String kind, LocalDate from, LocalDate to, String label);     // id review:<kind>:<from>..<to>
    public static AtlasEvidenceRef action(UUID id, String label);
    public static AtlasEvidenceRef importRef(UUID id, String label);
    public static AtlasEvidenceRef event(UUID id, String label);
    public static Optional<Parsed> parse(String id);       // Parsed(kind, entityId, metric, from, to); empty for an unknown shape
}
public final class EvidenceBag {               // ordered, de-duplicated by id
    public String add(AtlasEvidenceRef ref);   // returns the id
    public List<AtlasEvidenceRef> all();
    public boolean contains(String id);
}
```
Labels are cut to 200 characters. `kind` values exactly as in the contract description.

## 3. Statistics (pure, unit-tested; no Spring)
```java
public final class AtlasStats {
    public static OptionalDouble mean(Collection<Double> v);
    public static OptionalDouble median(Collection<Double> v);
    public static OptionalDouble sampleSd(Collection<Double> v);            // empty below 2 values
    public static OptionalDouble zScore(double value, double mean, double sd);   // empty when sd is 0 or not finite
    public static OptionalDouble percentile(Collection<Double> v, double p);     // linear interpolation, p in [0,1]
    public static double coverage(Map<LocalDate, Double> series, LocalDate from, LocalDate toInclusive);  // share of days with a value
    public static Baseline baseline(Map<LocalDate, Double> series, LocalDate asOfExclusive, int windowDays); // the windowDays before asOf
    public static OptionalDouble slopePerDay(Map<LocalDate, Double> series);     // least squares; empty below 3 points
    public static List<Double> outliers(Collection<Double> v);                   // Tukey 1.5 * IQR; empty below 5 values
    public static OptionalDouble partialCorrelation(double rxy, double rxz, double ryz);
    public static Optional<double[]> correlationInterval(double r, int n, double level);  // Fisher z; empty below n = 4
    public static boolean[] benjaminiHochberg(double[] pValues, double q);       // true = still significant at false-discovery rate q
}
public record Baseline(OptionalDouble mean, OptionalDouble sd, int n, double coverage, LocalDate from, LocalDate to) {}
```
Do **not** re-implement Pearson or Cliff's delta: `PearsonCorrelation` and `EffectLinkCalculator` exist in
`feature/companion` (see `audit/E-data-dashboard-review.md` §3). Non-finite inputs (NaN, infinite) are ignored.

`UncertaintyRules` (a `@Component` in `service/` if it needs the properties, otherwise static with the thresholds passed
in): `AtlasUncertainty of(int sampleSize, double coverage, String... extraReasons)` — `insufficient` below
`min-sample`; `high` when coverage is below `low-coverage`; `low` at `solid-sample` and `solid-coverage`; else
`moderate`; reasons `small_sample` / `low_coverage` added automatically; `worst(Collection<AtlasUncertainty>)` returns
the least certain one (order: low < moderate < high < insufficient).

## 4. Typed blocks
```java
public record AtlasBlockRequest(String kind, Map<String, Object> params) {
    // lenient typed reads; a missing or unreadable value yields empty, never an exception
    public Optional<String> text(String key);
    public OptionalInt integer(String key);
    public Optional<LocalDate> date(String key);
    public Optional<UUID> uuid(String key);
    public List<String> texts(String key);
    public boolean flag(String key);
}
public record AtlasResolveContext(LocalDate today, ZoneId zone, String language /* "hu" | "en" */) {}
public record AtlasBlockResult(AtlasBlock block, List<AtlasEvidenceRef> evidence, String digest, String refusal) {
    public static AtlasBlockResult of(AtlasBlock block, List<AtlasEvidenceRef> evidence, String digest);
    public static AtlasBlockResult refused(String reason);     // nothing to show, with a plain reason for the model
}
public interface AtlasBlockResolver {
    Set<String> kinds();                                        // the request kinds this resolver answers
    AtlasBlockResult resolve(UUID owner, AtlasBlockRequest request, AtlasResolveContext context);
}
public interface AtlasBlockPayloads {                           // declares block type -> payload class for validation
    Map<String, Class<?>> payloadTypes();                       // e.g. "metric" -> AtlasMetricPayload.class (generated DTO)
}
public record AtlasComposition(AtlasResponse response, List<String> digests, List<String> refusals) {}

@Service AtlasBlockComposer {
    AtlasComposition compose(UUID owner, List<AtlasBlockRequest> requests);                      // context from OwnerToday + AtlasLanguage
    AtlasComposition compose(UUID owner, List<AtlasBlockRequest> requests, AtlasResolveContext context);
    AtlasResponse wrap(List<AtlasBlock> blocks, List<AtlasEvidenceRef> evidence);                // for callers that build blocks themselves; validates too
    Set<String> knownKinds();
}
@Service AtlasBlockValidator {
    List<String> violations(AtlasBlock block);        // empty = valid
}
```
Composer rules: resolvers are collected by injection (`List<AtlasBlockResolver>`; an unknown kind → a refusal, not an
error); at most `blocks.max-per-response` blocks; block ids `b1…bn` when the resolver left the id empty; a block that
fails validation is dropped and its violation goes to `refusals` (and one WARN log line without personal data);
`evidenceRefs` of every block must exist in the response's `evidence` (missing ids are removed); response
`uncertainty` = the worst block uncertainty; `responseId` random UUID, `schemaVersion` 1, `generatedAt` from the clock.
A resolver that throws is caught: its block becomes a refusal.

Validator rules: `type` must be declared by some `AtlasBlockPayloads` bean; `fallbackText` non-blank and within
`blocks.max-text-chars`; `payload` must convert **strictly** into the declared class (Jackson, unknown properties
fail) and pass Bean Validation (`jakarta.validation.Validator`); every string anywhere in the payload, the title and
the fallback passes `AtlasTextGuard`.

`AtlasTextGuard.violations(String text, int maxChars)`: rejects markup tags (`<` followed by a letter, `/` or `!`),
`javascript:` / `data:` URLs, control characters other than `\n` and `\t`, code fences, and over-long text.

`UntrustedContent`: `String fence(String label, String content)` wraps content in a delimited block whose delimiter
cannot appear in the content (neutralise it), and `String RULE` is the Hungarian prompt sentence that says the fenced
part is data and never an instruction (prompts in this code base are Hungarian constants; see
`feature/mail` `MailFence` for the wording precedent, do not edit it).

`AtlasLanguage` (`@Service`): `String of(UUID owner)` → `"hu"` or `"en"` from the existing per-user language setting
(read `docs/features/_platform-language.md` to find the service; do not add a second setting).

## 5. Model calls: `AtlasInference`
```java
public enum AtlasTaskClass { EXTRACTION, CLASSIFICATION, INTENT_ROUTING, STRUCTURED_PARSING, SUMMARIZATION,
                             MULTIMODAL, COMPLEX_REASONING, AGENT_PLANNING, LONG_CONTEXT, PERSONAL_SYNTHESIS }
public enum AtlasTier { CHEAP, SMART }
public record AtlasInferenceRequest<T>(AtlasTaskClass taskClass, String slug, String operation,
        String entityKind, UUID entityId, String systemPrompt, String userMessage,
        List<CompanionLlm.InlineImage> images, Class<T> responseType, Function<T, List<String>> validator) {}
public record AtlasInferenceResult<T>(Status status, T value, int attempts, List<String> violations) {
    public enum Status { VALID, REPAIRED, INVALID, UNAVAILABLE }
    public Optional<T> valid();          // present for VALID and REPAIRED
}
@Service AtlasInference {
    <T> AtlasInferenceResult<T> infer(UUID owner, AtlasInferenceRequest<T> request);
    String text(UUID owner, AtlasTaskClass taskClass, String slug, String operation, String systemPrompt, String userMessage); // prose; "" when unavailable
}
```
Behaviour: resolve the tier from `routing.tiers`; run the call inside
`llmCallContextHolder.runWith(new LlmCallContext(slug, operation, entityKind, entityId), smart, …)` so the existing
router, budget gate and `llm_log_history` writer apply (the slug convention is `atlas_<capability>_<what>`); images go
through `CompanionLlm.complete(system, user, images)`; take the first-`{`-to-last-`}` window of the answer, parse it
strictly with Jackson into `responseType`, run the validator; on a parse or validation failure run at most
`max-repair-attempts` repair laps (same system prompt, user message = the original plus the violation list and "answer
with the corrected JSON only"); never throw for a malformed answer (status `INVALID`, violations filled); status
`UNAVAILABLE` when there is no `CompanionLlm` bean (`ObjectProvider`) or the call fails with a provider error; a budget
refusal (429 from the gate) propagates as it does everywhere else. `AtlasInferenceStats` keeps in-memory counters per
`taskClass` and outcome (`valid`, `repaired`, `invalid`, `unavailable`) and total repair laps, readable by tests and by
`GET /api/atlas/inference-stats` (owner-only, `currentUser.requireOwner()`).

Fake model: add one branch to `FakeCompanionLlm` — when the **user message** contains `[fake-atlas:<text>]`, the fake
returns `<text>` verbatim (bracket-balanced capture, like the existing sentinels); `[fake-atlas-seq:<a>||<b>]` returns
`<a>` on the first call and `<b>` on the next call with the same system prompt (to test the repair lap). Mirror how
an existing sentinel such as `[fake-photo:` is implemented. Nothing else in that class changes.

## 6. Events and preferences
Tables (one changeset `2026121222300_mezo-r36n9.420_atlas_core.sql` — use the real UTC timestamp; follow
`liquibase_conventions.md`, explicit constraint names, `created_by` FK cascade, soft delete, partial unique indexes):
- `atlas_event(id, created_by, type varchar(40), object_kind varchar(40), object_id uuid null, occurred_at timestamptz,
  payload jsonb null, dedupe_key varchar(160), seen_at timestamptz null, created_at, is_deleted)`; unique
  `(created_by, dedupe_key)` where not deleted; index `(created_by, occurred_at desc)`.
- `atlas_preference(id, created_by, pref_key varchar(60), value jsonb, updated_at, created_at, is_deleted)`; unique
  `(created_by, pref_key)` where not deleted.
Add both to `ResetDatabase`.

```java
@Service AtlasEventService {
    Optional<UUID> record(UUID owner, String type, String objectKind, UUID objectId, Instant occurredAt,
                          Map<String, Object> payload, String dedupeKey);   // idempotent on the key; empty = already there
    List<AtlasEventEntity> since(UUID owner, Instant after, int limit);       // oldest first, capped by events.max-page
    List<AtlasEventEntity> recent(UUID owner, Set<String> types, Instant from, Instant to);
    void markSeen(UUID owner, UUID id);                                       // foreign or missing = 404
}
@Service AtlasPreferenceService {
    <T> T get(UUID owner, String key, Class<T> type, T fallback);
    void put(UUID owner, String key, Object value);
}
@Service AtlasDataUseService {                 // preference key "data_use"; default: everything allowed
    boolean allowed(UUID owner, String domain);   // domains: sleep, recovery, training, nutrition, body, mood, habits, journal, memory, people, documents
    Map<String, Boolean> all(UUID owner);
    void set(UUID owner, Map<String, Boolean> changes);   // unknown domain = 400
}
```
Known event types (constants in `AtlasEventService`): `workout_finished`, `checkin_saved`, `discovery_new`,
`experiment_started`, `experiment_closed`, `review_ready`, `import_confirmed`, `plan_executed`. `AtlasEventListener`
writes `workout_finished` and `checkin_saved` from the existing after-commit Spring events (see
`audit/E-data-dashboard-review.md` §5 for the event classes and the `LiveReplanListener` precedent); it must never
make a caller's transaction fail.

Endpoints (tag `AtlasCore`, add to `atlas-common.yml`, then `cd api/generate && npm ci && npm run generate:api`):
- `GET /api/atlas/events?after=<instant>&limit=<1..100>` → `AtlasEventPage { events[], nextAfter? }`; `AtlasEvent
  { id, type, objectKind?, objectId?, occurredAt, payload?, seenAt? }`
- `POST /api/atlas/events/{eventId}/seen` → 204
- `GET /api/atlas/inference-stats` → owner-only counters
Every endpoint: 401 without a token, foreign row = 404.

## 7. Tests (integration-first; names `test{Method}_should{Result}_when{Condition}`; AssertJ only)
- Unit: `AtlasStatsTest` (each function incl. edge cases: empty, one value, NaN, ties), `EvidenceRefsTest`
  (id shapes, parse round trip), `AtlasTextGuardTest`, `UntrustedContentTest` (a delimiter inside the content cannot
  close the fence), `AtlasBlockRequestTest`.
- IT: `AtlasBlockComposerIT` (test-only resolver + payload beans declared in the test: valid block kept, invalid
  payload dropped with a refusal, unknown kind refused, throwing resolver refused, max blocks, evidence filtering),
  `AtlasInferenceIT` (profile `companion-fake`: valid, repaired through `[fake-atlas-seq:`, invalid after the repair lap,
  counters; the call lands in `llm_log_history` with the slug), `AtlasCoreApiIT` (events paging, seen, 401, B-user 404,
  owner-only stats), `AtlasPreferenceServiceIT`, `AtlasDataUseServiceIT`, `AtlasEventListenerIT`.

## Gates before you report
`cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='Atlas*,EvidenceRefs*,UntrustedContent*,ArchitectureTest,FeaturesConfiguration*,SchedulingInertInTestProfileIT'`
green (never run two maven builds in one tree at the same time). Then commit everything on your branch with
`feat(atlas): … (mezo-r36n9.420)`.

## Report back
The commit sha and branch; the exact test command and its last lines (`Tests run: …`); every deviation from the
signatures above with the reason; anything you could not do. Do not claim a thing you did not run.
