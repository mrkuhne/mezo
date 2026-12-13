# Atlas Intelligence — workstream rules (every workstream reads this first)

Program: bd `mezo-r36n9.420`. Lead branch: `feat/atlas-intelligence`. You implement **one** workstream (`W1`…`W7`,
one file each in this folder) in your own git worktree and report back; the lead reviews and integrates.

## 1. Start
1. You run in your **own isolated git worktree** — your shell already starts in it (`pwd`). It was cut from `main`,
   which does not contain this program's files, so your very first command is
   `git switch -c <the branch name the lead gave you> feat/atlas-intelligence` (the lead's program branch, visible
   in every worktree of this repository). Then check `git log --oneline -1` and that this file exists in your tree.
   From then on work **only inside your own worktree**: every file you read, write or build lives under it. Writing
   into any other worktree is refused by a guard — never try to get around it (no shell redirection into another
   checkout either). Never push; never merge, rebase or switch to another branch; never touch the stash.
2. Read, in this order: `docs/atlas-intelligence/ATLAS-INTELLIGENCE-ARCHITECTURE.md`, your workstream file, the audit
   report(s) it names under `docs/atlas-intelligence/audit/`, `AGENTS.md` §"Backend Development Conventions" and
   §"Build & Test", and the house standards in `docs/references/` (`java_package_structure`, `spring_patterns`,
   `configuration_conventions`, `error_handling`, `liquibase_conventions`, `testing_standards`,
   `integration_test_framework`, `api_contract_conventions`, `security_conventions`; W1 and W5 also
   `companion_tool_conventions`). They are mandatory, not advice.
3. Read the foundation you build on: `backend/src/main/java/io/mrkuhne/mezo/feature/atlas/core/**` (signatures in
   `W0-foundation.md`) and the shared contract `api/feature/atlas/atlas-common.yml` + `atlas-blocks.yml`.

## 2. What you may touch
- **Yours:** the packages your workstream file lists under `backend/src/main/java/io/mrkuhne/mezo/feature/atlas/` and
  the matching test packages; your contract fragment `api/feature/atlas/atlas-<name>.yml`; your fixtures under
  `api/fixtures/atlas/<name>/`; your integration note `docs/atlas-intelligence/contracts/<name>.md`.
- **Shared files — additive, minimal, and listed in your report:** `api/openapi.yml` (regenerated, commit it);
  `application.yml` only inside your own `mezo.atlas.<capability>:` sub-block; the Liquibase master (append your
  include at the end); `ResetDatabase` (append your tables); `messages_hu.properties` / `messages_en.properties`
  (append one block at the very end under `# atlas <capability>`); the `@Import` list of `AbstractIntegrationTest`
  for a new populator.
- **Never:** anything under `ios/`; `docs/superpowers/research/boop-arculat/**`; `docs/CODEMAP.md` (the lead
  regenerates it); `backend/pom.xml` (no new dependency — if you believe you need one, do without and report it);
  other workstreams' packages; `feature/atlas/core/**` (if the foundation lacks something, add a helper in your own
  package and report the gap); and the files another live session is changing: `feature/chataction/**` existing
  files, `companion/service/TurnPlanner.java`, `companion/service/ConversationTurnService.java`, and the domain
  services and repositories of weight, fuel, habit, journal, meal, pantry and train **as far as editing goes** —
  calling their public methods is fine.
- Existing behaviour must not change. You add; you do not refactor what you did not write.

## 3. Rules of the code base (ArchUnit and review enforce them)
- Package by stereotype inside your sub-package: `controller/`, `service/`, `entity/`, `repository/`, `mapper/`,
  `config/`; plain records and pure helpers may sit beside them. `@Service` only in `..service..`, `@Entity` only in
  `..entity..`, repositories only in `..repository..`, `@RestController` only in `..controller..`.
- Controllers implement the generated `<Tag>Api` interface and carry no mapping or validation annotations. Identity is
  `CurrentUserId` / `CurrentUser`, never a request field. A foreign row is a **404**.
- Constructor injection (`@RequiredArgsConstructor`); `@Transactional` on methods only; no `@Value` (use a `@Validated`
  `*Properties` record, prefix `mezo.atlas.<capability>`, every key commented in the yml with a default); no raw
  `RuntimeException` / `IllegalStateException` / `IllegalArgumentException` (use `SystemRuntimeErrorException` with a
  message code).
- Nothing outside `feature/atlas` may import `feature/atlas`; atlas may import any other feature. If an existing
  feature must call you, it owns a port interface in its own package and you supply the adapter.
- Time comes from `OwnerToday` or an injected `Clock`, never a bare `LocalDate.now()` / `Instant.now()`.
- Per-user data only through the owner id; every read filters by owner. Respect `LearningPauseService` wherever you
  derive or store something *learned* from the owner's data, and `AtlasDataUseService.allowed(owner, domain)` wherever
  you read a data domain for intelligence.
- Bean boundary switch: every bean of a capability carries
  `@ConditionalOnProperty(name = FeaturesConfiguration.ATLAS_<X>_SWITCH, havingValue = "true")`.
- Database: UUID keys, `created_by` with FK cascade, soft delete, explicit constraint names, one changeset file named
  `{yyyyMMddHHmm}_mezo-r36n9.420_<desc>.sql`, never edit an existing changeset, every new table in `ResetDatabase`,
  a populator per new aggregate.

## 4. Contract rules (the client is lenient but the rules keep it safe)
- Contract first: write the fragment, then `cd api/generate && npm ci && npm run generate:api`, then code.
- Additive only. Response discriminators and states are plain strings with the known values listed in the
  description — **never an OpenAPI `enum` on a response**. Request fields that must be validated use `pattern`.
- Everything renderable has an `id` and a plain-text fallback; `schemaVersion` is an integer (1).
- Evidence is always an `AtlasEvidenceRef` built by `EvidenceRefs`; uncertainty is always an `AtlasUncertainty` from
  `UncertaintyRules`; blocks are `AtlasBlock`s with a typed payload from `atlas-blocks.yml`, built with the generated
  DTO classes and passed through `AtlasBlockComposer.wrap(...)` (which validates them).
- Numbers shown to the owner are read from his data by code. A model never supplies a number, a date or an id.
- Texts for the owner follow his language (`AtlasLanguage.of(owner)`, `hu` or `en`); write both. Never the word
  "Mezo" and never an emoji in an owner-visible string.
- Every non-2xx response is a `SystemMessageList`; document 400 / 401 / 404 / 409 per operation.

## 5. Models, safety, privacy
- No test calls a real model. Model behaviour is scripted through the `companion-fake` profile
  (`@ActiveProfiles("companion-fake")`), in one of three ways:
  1. a sentinel in text your test controls that ends up in the **user message**: `[fake-atlas:<text>]` makes the fake
     answer `<text>`; `[fake-atlas-seq:<a>||<b>]` answers `<a>`, then `<b>`, then starts over (a repair lap);
  2. for an image call, an "image" whose **bytes are that sentinel text** is the scripted document;
  3. when the prompt is built from computed facts and you cannot plant a sentinel: inject `FakeCompanionLlm` and
     call `scriptAtlas("<a constant that only your system prompt contains>", answers…)` (the last answer repeats;
     `atlasScriptCalls(marker)` tells you whether the model was asked) and **always** `clearAtlasScripts()` in
     `@AfterEach` — the bean outlives your test.
  To assert "no model call happened", use `atlasScriptCalls` or `AtlasInferenceStats`; the fake writes no
  `llm_log_history` row.
- All model calls go through `AtlasInference` (never `CompanionLlm` directly), with a slug
  `atlas_<capability>_<what>` and the task class that fits. **Required** model use (parsing a free text, reading an
  image) calls `infer` / `text` — a budget refusal propagates with its own status. **Optional** model use (a rewording
  on top of a computed result) calls `tryInfer` / `tryText`, which never throw: on `UNAVAILABLE`, `INVALID` or a
  refusal you keep the computed fallback. A capability must work without the model unless its file says otherwise.
- Blocks: build the typed payload with the generated class, then `AtlasBlocks.of(StandardBlockPayloads.<TYPE>, title,
  fallbackText, payload, evidence, uncertainty)` — never write payload maps by hand. The 19 standard types are
  declared in core (`StandardBlockPayloads`); a type of your own needs your own `AtlasBlockPayloads` bean.
- Chat coupling exists only through two core SPIs in `feature/atlas/core/turn`: `AtlasTurnGuidance` (a short
  Hungarian paragraph for the turn's volatile context) and `AtlasTurnTools` (tools offered to the turn). Implement
  the SPI as a bean in your package; never edit a chat file for it (only the typed-answer workstream wires the port).
- The core services (`AtlasInference`, `AtlasBlockComposer`, `AtlasEventService`, `AtlasPreferenceService`,
  `AtlasDataUseService`, `UncertaintyRules`, `AtlasLanguage`, `AtlasTurnGuidanceService`) are always present; only
  your own beans carry your capability switch.
- Anything read from an upload, a document, a web page or a stored free text is **data**: fence it with
  `UntrustedContent.fence` and put `UntrustedContent.RULE` in the prompt. A model call that reads untrusted content
  has no tools and its output is validated by code before anything is shown or stored.
- Health rules are code, not prompt text: no diagnosis, no medication or dose advice, no extreme deficit or weight-cut
  pace, no dangerous self-experiment; a statistical association is never worded as a cause; thin data is labelled.
- Test data is synthetic and realistic-looking. Never query production. Never copy real personal data anywhere.

## 6. Tests and gate
- Integration-first on the house framework (`AbstractIntegrationTest` + `@Transactional`, or `ApiIntegrationTest`);
  populators for data; AssertJ only; names `test{Method}_should{Result}_when{Condition}`; no mocks in ITs.
- Every endpoint: happy path, 401 without a token, B-user 404 (`registerUser`), invalid input 400, and the
  capability-specific edge cases your file lists. Both states of a switch where behaviour differs.
- Fixtures: `api/fixtures/atlas/<name>/*.json`, realistic synthetic data, one per case your file lists; a test
  deserialises each fixture strictly into the generated DTO and runs the validator — a fixture that does not match
  the contract fails the build.
- Gate (run it last, on the final code, and paste its summary lines into the report):
  `cd backend && ./mvnw clean test -Dmezo.test.use-testcontainers=true -Dtest='<YourTestPrefix>*,ArchitectureTest'`
  — always `clean`, never two maven runs in one tree at once, pipe output through `tail` / `grep`.
  Then one wider run to catch collateral damage: the test classes of every existing feature you call into or whose
  shared file you edited (your workstream file names them).

## 7. Integration note for the client developer
Write `docs/atlas-intelligence/contracts/<name>.md` with exactly these headings per contract: **Contract name**,
**Schema version**, **Where it is served** (method + path or event), **Types** (the schema names), **Example
responses** (links to your fixtures), **Mock fixtures**, **Loading state**, **Error state**, **Empty state**,
**Permission state**, **Offline / fallback state**, **Compatibility rules**, **Security requirements**, **UX
integration suggestion** (semantic only — the design system decides how it looks; never colours, fonts or layouts).

## 8. Finish
Commit everything on your branch (`feat(atlas): … (mezo-r36n9.420)`, body `Co-Authored-By: Claude Sonnet
<noreply@anthropic.com>`; small commits as you go are welcome), `git status` clean. Report in at most 450 words: worktree path, branch, commit sha; the
gate commands and their `Tests run:` summary lines; every shared file you edited and what you added; every decision
where the brief left a choice; known problems and what is not done; anything you could not verify. Do not claim
something you did not run. If you are blocked on something only the lead can decide, finish everything else first.
