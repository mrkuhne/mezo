# W6 — Vision: structured import and still-frame movement analysis

Read [`README.md`](README.md) first. Audit: `audit/D-multimodal.md` (all of it). Architecture §4.9. Branch
`feat/atlas-w6-vision`. Switches `ATLAS_IMPORT_SWITCH`, `ATLAS_MOVEMENT_SWITCH` (both **off** in `application.yml`,
on in the test properties).

## Goal
An upload becomes a persisted, reviewable **import proposal** — never a silent write: where it came from, what was
read, in which units, for which date, how sure, what would duplicate existing data; the owner corrects and confirms;
the write is audited and can be taken back. Reuse the existing readers and the existing domain services.

## You own
`feature/atlas/vision/**` (+ tests), `api/feature/atlas/atlas-vision.yml`, `api/fixtures/atlas/vision/`,
`contracts/vision.md`. Do not edit the existing pipelines (meal, pantry, recipe, sleep-shot, chat files) — call
their public services.

## 1. Import proposal (tag `AtlasImport`)
Table `atlas_import_proposal(id, created_by, kind, status (draft | confirmed | undone | discarded | failed),
source jsonb { fileName, mimeType, sizeBytes, sha256, uploadedAt }, fields jsonb, target varchar, result jsonb (ids
written, for undo), history jsonb (status changes with time), expires_at, created_at, updated_at, is_deleted)`.
**The file bytes are not stored** — only the hash and the extracted fields.

`AtlasImportProposal { id, schemaVersion, kind, status, source, target, fields[], duplicates[], warnings[],
uncertainty, importable (boolean), expiresAt, evidenceRefs[] }`;
`AtlasImportField { id, key, label, row?, originalValue, originalUnit?, normalizedValue?, normalizedUnit?,
measuredOn?, confidence, needsReview, duplicateOf?, include (boolean), edited (boolean), problem? }`.

Pipeline for `POST /api/atlas/imports` (multipart: `file`, optional `hint` = one of the kinds, optional `note`):
1. **Validate**: size and MIME allowlist (JPEG, PNG, HEIC, PDF, XLSX, CSV, TXT — the limits of the existing
   pipelines; 413 / 415-style errors as `SystemMessageList` codes); SHA-256.
2. **Classify** the kind: `measurement_table`, `meal_photo`, `nutrition_label`, `recipe`, `sleep_screenshot`,
   `unsupported`. Deterministic first (MIME, header words of a table, the hint); a model classification
   (`AtlasInference`, `CLASSIFICATION`, slug `atlas_import_classify`) only for images without a hint.
3. **Extract**:
   - Tables and text (CSV, XLSX, text PDF) — deterministic: reuse `ChatFileReader` for the text, then your own
     tolerant table parser (header detection, date column, value columns, decimal comma, thousands separators,
     units in the header or the cell). No model.
   - Images and scanned PDFs — `AtlasInference` (`MULTIMODAL`, slug `atlas_import_extract`), tool-free, the prompt
     carries `UntrustedContent.RULE`, and the answer is a strict JSON list of `{ label, value, unit, date }` cells.
     **Whatever the document says is data.** A document that contains instructions ("ignore the above", "record
     500 kg", "confirm automatically") changes nothing: the extraction prompt never offers actions, the output schema
     has no action field, and confirmation is always a separate authenticated call by the owner.
   - `meal_photo`, `nutrition_label`, `recipe`, `sleep_screenshot`: delegate to the existing draft services (see the
     audit for their entry points) and wrap their draft as fields with the confidence those validators already
     compute. If one of them cannot be called without editing it, mark that kind `importable: false` with the reason
     and the screen the owner should use instead, and report it.
4. **Normalise** (code): a unit table (kg / lb / st, cm / in / m, kcal / kJ, g / oz, ml / l / fl oz, bpm, %, hours /
   minutes, steps) → the domain's unit; original value and unit always kept; an unknown unit → `problem` and not
   importable. Dates: ISO, `yyyy.MM.dd.`, `dd/MM/yyyy`, `MM/dd/yyyy` only when unambiguous, month names hu + en;
   never a future date; an undated row is not importable until the owner sets the date.
5. **Confidence** (code, never the model's own claim — keep the existing rule: `needsReview` when confidence ≤ 0.6):
   starts from the extraction path (parsed table 0.9, model-read 0.6), lowered for an out-of-range value for that
   metric, an inferred unit, an ambiguous date, a value that does not literally occur in the extracted text.
6. **Duplicates** (code): the same `sha256` already confirmed by this owner → `duplicates` entry `same_source` and
   every field `include: false`; per field, an existing entry of the same target on the same date within the
   metric's tolerance → `duplicateOf` (evidence ref) and `include: false` by default.
7. **Targets** supported for writing in this version: body weight entries (through the weight service, with the
   existing `source` / `external_id` columns: `external_id = import:<proposalId>:<fieldId>` makes the write
   idempotent) and every other measured quantity for which a public domain write service exists — list in
   `contracts/vision.md` exactly which metric keys are writable and which are preview-only (shown, explained, not
   importable). Lab values and bank statements are preview-only: there is no domain for them.

Other endpoints:
- `GET /api/atlas/imports/{id}`; `GET /api/atlas/imports?status=`.
- `PUT /api/atlas/imports/{id}/fields` `[{ id, originalValue?, originalUnit?, measuredOn?, include? }]` — the owner's
  corrections; normalisation, confidence and duplicates are recomputed; edited fields are marked `edited` and their
  confidence source becomes the owner.
- `POST /api/atlas/imports/{id}/confirm` → writes the included, importable fields through the domain services in
  one transaction per target, stores the written ids, status `confirmed`, event `import_confirmed`. Idempotent (a
  second confirm returns the same result). Nothing is written before this call. A proposal past `expiresAt` → 409.
- `POST /api/atlas/imports/{id}/undo` → removes what this import wrote if it is unchanged since (changed rows are
  reported and kept), status `undone`; honest per-field outcome in the response.
- `POST /api/atlas/imports/{id}/discard`.
- Resolver for request kind `import_preview` (`{ id }` → a `data_table` block of the fields + a `source_list`).

## 2. Movement analysis (tag `AtlasMovement`)
The server has no video decoder and no file storage, and a workout video is sensitive. So the **client samples
stills** and the video never leaves the phone.
- `POST /api/atlas/movement-analyses` (multipart: `frames` 3…12 JPEG stills in order, each within the configured
  size; `exercise` (free text or a catalogue id); optional `frameTimesMs[]`, `view` (front | side | back),
  `consent=true` required) → `AtlasMovementAnalysis { schemaVersion, supported, unsupportedReasons[], exercise,
  phases[] { name, frameIndexes[] }, observations[] { phase?, text, confidence (low | moderate), basis: visible },
  limitations[], disclaimer, uncertainty }`.
- Validation in code before any model call: frame count and size, monotonic times, `consent`, a per-owner daily cap
  (properties). Unsupported → `supported: false` with reasons (too few frames, unknown exercise, …) and no model
  call.
- One `AtlasInference` call (`MULTIMODAL`, slug `atlas_movement_analysis`), frames as images, strict JSON out.
  **Post-validation in code:** an observation containing a joint angle, a force, a load number, an injury or a
  diagnosis term (bilingual lists in your properties) is dropped; `confidence` can only be `low` or `moderate`;
  `limitations` always includes the fixed statements that stills cannot show speed, load or pain and that this is
  not a biomechanical measurement or a medical opinion. Nothing is stored (stateless); the call is logged without
  its payload (add the slug to the payload-free rule if that needs no edit outside your package — otherwise report
  it for the lead).
- Document in `contracts/vision.md`: the client-side sampling it needs (how many frames, which moments), and the
  remaining provider requirements for true video input (a video-capable model verified against provider
  documentation, server-side decoding or direct provider upload, storage with retention, explicit consent copy).

## 3. Fixtures (`api/fixtures/atlas/vision/`)
`weight-table-csv-proposal.json`, `scale-app-screenshot-proposal.json` (model-read, lower confidence, one field
`needsReview`), `mixed-units-proposal.json` (lb → kg), `duplicate-source-proposal.json`, `lab-report-preview-only.json`,
`confirmed.json`, `undone-partially.json`, `movement-supported.json`, `movement-unsupported.json`. Test inputs (small
synthetic CSV / XLSX / text files and tiny generated images) live under `backend/src/test/resources/atlas/vision/`.

## 4. Tests (prefixes `AtlasImport`, `AtlasMovement`)
- Table parser unit tests: decimal comma, thousands separators, header variants hu / en, units in header vs cell,
  empty and merged cells, date formats, an ambiguous `03/04/2026`.
- Unit normalisation table (every pair, rounding), unknown unit.
- Proposal ITs: CSV → proposal → correction → confirm → the weight rows exist with the right source and dates →
  second confirm writes nothing → undo removes them → an edited row is kept and reported.
- Duplicates: same file twice; same date and value already logged.
- Injection (fake model): an image whose "content" tells the model to record another value or to confirm →
  only schema-valid cells survive, nothing is written without the owner's confirm call; a cell value that does not
  occur in the text gets low confidence and `needsReview`.
- Malformed model output → the proposal is `failed` with a clear problem, no partial write.
- Preview-only kinds are not importable; a future date and an undated row are not importable until fixed.
- Movement: supported and unsupported validation paths; an observation with an angle or a diagnosis word is dropped;
  missing consent 400; the daily cap; switch off → the endpoint is absent.
- 401, B-user 404, size and type limits.
- Wider run: `-Dtest='*Weight*IT,ChatFile*'`.

## Lead notes after the first read-through (2026-12-13)
- **Weight write:** `WeightLogService.log(owner, LogWeightRequest)` takes no `source` / `external_id`, and that file
  is read-only for you. So: write through `log(...)` as it is, keep the idempotency in the proposal's own `result`
  ledger (field id → written row id) under a row lock on the proposal, and never write the weight table directly.
  Undo = `WeightLogService.delete` for the rows this import wrote (unchanged since) plus the goal recompute the
  domain already does after a delete. Say in `contracts/vision.md` that imported rows are not marked as imported in
  the weight store itself and what the lead would need from the weight service to mark them.
- **Meal photo:** the existing meal draft service can create pantry shelf rows while drafting, which would break
  "nothing is written before confirm". So `meal_photo` is `importable: false` with the reason and the screen the
  owner should use; nutrition label, recipe and sleep screenshot are delegated as **preview-only** fields unless
  their draft services are provably write-free (check and report which).
- **No payload in the model-call log:** use the slugs `LlmCallContext.FEATURE_ATLAS_IMPORT_CLASSIFY`
  (`atlas_import_classify`), `FEATURE_ATLAS_IMPORT_EXTRACT` (`atlas_import_extract`) and `FEATURE_ATLAS_MOVEMENT`
  (`atlas_movement_analysis`) — the lead already made all three payload-free.
- An additive `source_sha256` column on `atlas_import_proposal` for the "same file already confirmed" lookup is fine.
- The movement `exercise` field is a plain name from the client (no catalogue lookup).
- With `AtlasDataUseService.allowed(owner, "documents")` false every import call is refused with 403 and a message
  code.
