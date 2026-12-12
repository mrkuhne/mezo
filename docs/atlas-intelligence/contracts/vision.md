# Atlas vision — integration note (W6, bd mezo-r36n9.420)

Two contracts, both in `api/feature/atlas/atlas-vision.yml`. Both are **off by default** (`mezo.feature.atlas-import.enabled`,
`mezo.feature.atlas-movement.enabled`); with a switch off its endpoints do not exist (404), so the client asks the
feature flags of the build before it shows the entry point.

---

## 1. Import proposal

### Contract name
`AtlasImportProposal` (tag `AtlasImport`).

### Schema version
`schemaVersion: 1`. Additive changes only; every discriminator (`kind`, `status`, `target`, field `key`, `problem`,
warning `code`, outcome) is a plain string — render an unknown value with its text, never crash.

### Where it is served
| Call | Purpose |
|---|---|
| `POST /api/atlas/imports` (multipart `file`, optional `hint`, `note`) | upload, read, return a persisted proposal (201) |
| `GET /api/atlas/imports?status=` / `GET /api/atlas/imports/{id}` | list / one |
| `PUT /api/atlas/imports/{id}/fields` (array of `{id, originalValue?, originalUnit?, measuredOn?, include?}`) | the owner's corrections |
| `POST /api/atlas/imports/{id}/confirm` | the **only** call that writes; idempotent |
| `POST /api/atlas/imports/{id}/undo` | takes back what the confirm wrote, where unchanged |
| `POST /api/atlas/imports/{id}/discard` | throws a draft or failed proposal away |
| block request kinds `import_preview`, `import_preview_sources` (`{id}`) | the fields as a `data_table`, the sources as a `source_list` |

Event `import_confirmed` (type of the atlas event log) is recorded on confirm, payload `{kind, written}` — no values.

### Types
`AtlasImportProposal`, `AtlasImportField`, `AtlasImportFieldPatch`, `AtlasImportSource`, `AtlasImportDuplicate`,
`AtlasImportWarning`, `AtlasImportList`, `AtlasImportResult`, `AtlasImportOutcome` (+ the shared `AtlasUncertainty`,
`AtlasEvidenceRef`).

Kinds: `measurement_table`, `meal_photo`, `nutrition_label`, `recipe`, `sleep_screenshot`, `unsupported`.
Statuses: `draft`, `confirmed`, `undone`, `discarded`, `failed`.

**What is writable in this version** (`field.writable`): the metric key **`weight`** (body weight, written to the weigh-in
log in kg). Everything else is **preview-only**: it is read, normalised and shown, never written:
`body_fat_pct`, `resting_hr`, `steps`, `energy_kcal`, `sleep_h`, `waist_cm` (known metrics without an import-safe domain
write service), every `other:<label>` key (lab values, bank statements: there is no domain for them), and every
`draft:*` key of the nutrition label, recipe and sleep screenshot kinds. `meal_photo` produces no fields at all: it is
not importable here; the warning `use_meal_screen` carries `screen: "food"`. The nutrition label, recipe and sleep
screenshot kinds call the existing draft services (which are write-free) and show their draft as preview-only fields
with the confidence those validators compute (warning `preview_only`, `screen` names the screen to save it on).

Units normalised in code: kg / lb / st / g / oz (mass), cm / in / m / mm (length), kcal / kJ, ml / l / dl / cl / fl oz,
bpm, %, hours / minutes, steps. The original value and unit are always kept. An unknown unit for a known metric is
`problem: unknown_unit` (not importable); an unlabelled value gets the metric's unit with `confidence` lowered.
Dates: ISO, `yyyy.MM.dd.`, `dd.MM.yyyy`, `dd/MM/yyyy`, `MM/dd/yyyy` (only when unambiguous; an ambiguous slash date is
read day-first, `confidence` lowered by 0.25, warning `ambiguous_date`), month names in Hungarian and English. A date
after today is `problem: future_date`; an undated row is `problem: undated`: neither is written until the owner fixes it.

Confidence is computed by code: parsed table 0.9, model-read 0.6 (+0.15 only when the value literally occurs in the quote
it was read from), a draft service's own score; lowered for an out-of-range value (-0.3), an inferred unit (-0.15), an
ambiguous date (-0.25). `needsReview` when confidence <= 0.6 or a `problem` is set. A field the owner edited has
`confidenceSource: owner`, confidence 1.0.

### Example responses
`api/fixtures/atlas/vision/`: `weight-table-csv-proposal.json`, `scale-app-screenshot-proposal.json`,
`mixed-units-proposal.json`, `duplicate-source-proposal.json`, `lab-report-preview-only.json`, `confirmed.json`,
`undone-partially.json`.

### Mock fixtures
The same files; they deserialise strictly into the generated DTOs in `AtlasVisionFixturesTest`.

### Loading state
`POST` of a document reads it synchronously: a table is instant, an image takes one model call (seconds). Show a
determinate-less progress state with the file name; the response is the whole proposal. There is no polling.

### Error state
All non-2xx are a `SystemMessageList`. `400` unreadable/empty file, bad hint, unknown field id; `403`
`ATLAS_IMPORT_DATA_USE_OFF` (the owner switched the documents data use off in Atlas settings — every import call);
`404` foreign or missing proposal; `409` `ATLAS_IMPORT_EXPIRED` / `ATLAS_IMPORT_NOT_EDITABLE` / `ATLAS_IMPORT_NOT_CONFIRMABLE` /
`ATLAS_IMPORT_NOTHING_TO_WRITE` / `ATLAS_IMPORT_NOT_UNDOABLE` / `ATLAS_IMPORT_NOT_DISCARDABLE`; `413` file too large; `415`
type not allowed; `429` model budget. A document that could not be read is **not** an error: it is a proposal with
`status: failed` and a warning (`model_unavailable`, `model_answer_invalid`) — offer "try again" / "discard".

### Empty state
`status: draft` with `fields: []` and a warning `nothing_found` or `unsupported_file`. Say so in plain words and offer
discard; never show an empty confirm button (`importable` is false).

### Permission state
`403 ATLAS_IMPORT_DATA_USE_OFF`: explain that documents are switched off for Atlas and link to the data-use settings
(`PUT` of the atlas data-use preference, domain `documents`).

### Offline / fallback state
Nothing is queued: upload needs the network. A proposal that was loaded stays readable from the cache; confirm / undo /
discard need the network and are idempotent, so a retry after a timeout is safe. A draft expires (`expiresAt`, 7 days);
an expired draft answers `409 ATLAS_IMPORT_EXPIRED` on edit and confirm and `importable: false`.

### Compatibility rules
Additive only; unknown strings render by their text; `include` and `writable` are separate: a field is written only when
`include && writable && problem == null && measuredOn != null`. The file types accepted are JPEG, PNG, HEIC, PDF, XLSX,
CSV, TXT; **HEIC** passes validation but the model provider may not accept it, so the app should send JPEG (iOS
converts on pick). Images/scans: 5 MB, XLSX/CSV/TXT: 10 MB, PDF: 20 MB.

### Security requirements
* Whatever the document says is data. The reading call has no tools, carries `UntrustedContent.RULE`, its answer schema
  is `{cells:[{label,value,unit,date,quote}]}` with **no action field** (an extra property fails the strict parse and the
  proposal becomes `failed`), and the code validates every cell. Confidence is never the model's claim.
* **Nothing is written before the owner's separate, authenticated `confirm` call.** The upload only creates a draft.
* The file bytes are never stored (only SHA-256, name, type, size, and the read fields); the three vision slugs are
  logged without payload.
* Confirm runs under a row lock and a write ledger (`field id -> written weigh-in id`): a second confirm writes nothing.
* **Weight store limitation (for the lead):** `WeightLogService.log(...)` takes no `source` / `external_id`, so imported
  weigh-ins are stored as ordinary manual rows (note "Imported entry") and are **not marked as imported** in the weight
  table. To mark them the weight service would need `log(owner, request, source, externalId)` writing
  `source='import'` and `external_id='import:<proposalId>:<fieldId>'` (the unique index on `(created_by, external_id)`
  would then also make a write idempotent in the store itself). Undo only removes a row that is still a manual row on
  the written date with the written value (`WeightLogService.find` / `delete`, then the active goal is recomputed); a
  row the owner corrected in place (`correct`) or that Apple Health owns is kept and reported as `kept_changed`.
* Duplicates: the same SHA-256 already confirmed by this owner -> `duplicates[].kind = same_source`, every field
  `include: false`; a live weigh-in of the same day within 0.1 kg (any source) -> `duplicateOf` and `include: false`.

### UX integration suggestion
Semantic only: a review list of the proposal's fields grouped by the date; show original and normalised value together;
mark `needsReview`, `problem` and `duplicateOf` fields so they cannot be missed; let the owner edit value, unit and date
and toggle `include`; a single explicit "write these" action calls confirm and then offers undo using the per-field
outcomes; preview-only fields are explained, not hidden.

---

## 2. Movement analysis (stills)

### Contract name
`AtlasMovementAnalysis` (tag `AtlasMovement`).

### Schema version
`schemaVersion: 1`.

### Where it is served
`POST /api/atlas/movement-analyses` — multipart: `frames` (3 to 12 JPEG parts, in order), `exercise` (plain text, at most
80 characters), `consent` (must be `true`), optional `frameTimesMs` (comma separated integers, strictly increasing, one
per frame, e.g. `0,400,900`) and `view` (`front`, `side`, `back`).

### Types
`AtlasMovementAnalysis`, `AtlasMovementPhase`, `AtlasMovementObservation`.

### Example responses
`movement-supported.json`, `movement-unsupported.json` in `api/fixtures/atlas/vision/`.

### Mock fixtures
The same two files.

### Loading state
One model call (seconds). The client shows progress; there is no polling and nothing is stored on the server.

### Error state
`400` consent missing or `false` (`ATLAS_MOVEMENT_CONSENT_REQUIRED`, field `consent`), a frame that is not a JPEG, is empty or
over the size limit (`ATLAS_MOVEMENT_FRAME_INVALID`); `401`; `403 ATLAS_MOVEMENT_DATA_USE_OFF` (training data use off);
`429 ATLAS_MOVEMENT_DAILY_CAP` (5 per owner per day, counted in memory, resets on restart) or the model budget.

### Empty state
`supported: false` with `unsupportedReasons` (`too_few_frames`, `too_many_frames`, `unknown_exercise`,
`frame_times_mismatch`, `frame_times_not_increasing`, `model_unavailable`, `model_answer_invalid`, `no_usable_observation`).
No model call happens for a request that is unsupported by validation, and it does not count against the daily cap.
`limitations` and `disclaimer` are always present.

### Permission state
Explicit consent per request (`consent=true`) plus the training data-use switch.

### Offline / fallback state
Not available offline; the client may keep its sampled stills until the call succeeds, then drop them.

### Compatibility rules
`observations[].confidence` is only `low` or `moderate`; `basis` is `visible`; `phases[].frameIndexes` are zero-based
indexes into the frames that were sent. `limitations` always includes: stills cannot show speed, load or pain; this is not
a biomechanical measurement; this is not a medical opinion.

### Security requirements
The video never leaves the phone and nothing is stored (stateless). Frames and the exercise name are data (fenced, the
call has no tools). After the model answers, code drops every observation that states a joint angle, a force, a load number,
an injury, pain or a diagnosis term (bilingual list in `mezo.atlas.vision.movement.banned-terms`), clamps the confidence,
and discards phase indexes outside the sent frames. The call is logged without its payload (`atlas_movement_analysis`).

### UX integration suggestion
Show the observations as plain statements tied to their phase with the limitations and disclaimer next to them; never as a
score, a grade or a correction order.

### Client-side sampling the server needs
Sample **6 to 8 stills** (minimum 3, maximum 12) from the clip, as JPEG, long side about 768 px (each under 2 MB; the
limit is `max-frame-bytes`): one just before the movement starts, the lowest or end-range point, the top or lock-out,
and 2-3 evenly spaced between, in order. Send `frameTimesMs` (ms from the clip start) when known. Strip location
metadata. Show the consent text before the first send and send `consent=true` only after the owner agreed.

### Remaining provider requirements for true video input
1. A video-capable model verified against the provider's current documentation (the repository only proves image input;
   `gpt-5.6-luna` / `gemini-2.5-*` video acceptance through Spring AI is **not verified**).
2. Server-side decoding (ffmpeg or equivalent, not in the image today) **or** direct provider upload, with the pod memory
   and CPU limits revisited (1 GiB heap today).
3. Storage with a retention rule if the clip is ever kept (there is no object storage; Postgres bytea is wrong for video);
   the default must stay ephemeral.
4. Explicit consent copy for a special-category input (a video of the owner's body), covering the provider that receives it.
5. The payload-free logging rule extended to any new slug.
